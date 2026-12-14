--!strict
-- Story intro + one story beat per Act (ideas.md #4). The server decides when story plays; the client
-- (Story.client.luau) only shows it. Texts are in Config `-- Story`.
--
-- Intro: when a player's save loads ("DataLoaded" = true) on a fresh run (RunDay 1, LastHarborDay 0) and the
-- intro wasn't seen in this server ("StoryAct" < 1), the "Intro" cutscene plays for that player (waits up to
-- STORY_INTRO_WAIT s for a raft/character to point the camera at). Radio: when SaveService.HarborReached starts a
-- new Act, the "ActII".."ActV" cutscene plays for each crew together, and a line goes into the ship's log.
-- Cutscenes go through CutsceneService (shots in Shared/Cutscenes.luau, words in Config `-- Story`). If there is
-- nothing to point the camera at, the old intro panels / radio card (Remotes.Story) are the fallback.
-- Player attribute "StoryAct": the last Act whose broadcast this player heard (1 after the intro). Not saved:
-- every server is a fresh run and the story is the same for everyone (SaveService, design.md §1).
--
-- Remotes.Story:
--   server -> client: FireClient(player, "Intro")         -- fallback: Config.STORY_INTRO_PANELS
--                     FireClient(player, "Radio", act)    -- fallback: Config.STORY_RADIO[act] card
--   client -> server: FireServer("Replay")                -- see the intro again (STORY_REPLAY_COOLDOWN)
-- Anything else a client sends is ignored.
--
-- Server API:
--   StoryService.PlayIntro(player): boolean
--   StoryService.PlayRadio(player, act): boolean   -- false if there is no broadcast for that Act
--   StoryService.GetAnchor(player): CFrame?        -- crew raft (else character), -Z = east; used for story cameras

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SaveService = require(script.Parent:WaitForChild("SaveService")) :: any
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService")) :: any
local CrewService = require(script.Parent:WaitForChild("CrewService")) :: any
local CutsceneService = require(script.Parent:WaitForChild("CutsceneService")) :: any
local Cutscenes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cutscenes")) :: any

type Beat = { Title: string, Text: string, Log: string? }

local ROMAN = { "I", "II", "III", "IV", "V" }

local StoryService = {}

local storyEvent: RemoteEvent
local introPlayed: { [Player]: boolean } = {}
local lastReplay: { [Player]: number } = {}
local pendingIntro: { [any]: { Player } } = {} -- crew (or lone player) -> players waiting to watch the opening together
local pendingRadio: { [number]: { Player } } = {} -- act -> players who reached it this frame (played together)

local function count(value: any): number
	return if typeof(value) == "number" then value else 0
end

function StoryService.GetAnchor(player: Player): CFrame?
	local pos: Vector3? = nil
	local raft = CrewService.GetCrewRaft(player)
	if raft then
		pos = raft:GetPivot().Position
	elseif player.Character and player.Character.PrimaryPart then
		pos = player.Character:GetPivot().Position
	end
	if not pos then
		return nil
	end
	local current = Config.DEBRIS_CURRENT_DIRECTION :: Vector3
	local east = -Vector3.new(current.X, 0, current.Z).Unit
	return CFrame.lookAt(pos, pos + east)
end

-- Plays a story cutscene for these players around the first one's raft. False if it couldn't (no anchor / id).
local function playCutscene(players: { Player }, id: string): boolean
	local anchor = StoryService.GetAnchor(players[1])
	if not anchor then
		return false
	end
	return CutsceneService.Play(players, id, anchor) ~= nil
end

-- The opening film for a crew together (boss 2026-12-13: "the whole crew watches the opening film together"): one
-- cutscene round the crew's raft, started at the same moment on every screen (CutsceneService sync). The whole film
-- if anyone in the group hasn't seen it yet (a new crewmate needs the story), else the short one.
local function playIntroFor(group: { Player }): boolean
	local players: { Player } = {}
	for _, p in group do
		if p:IsDescendantOf(Players) then
			introPlayed[p] = true
			table.insert(players, p)
		end
	end
	if #players == 0 then
		return false
	end
	local function markSeen()
		for _, p in players do
			if count(p:GetAttribute("StoryAct")) < 1 then
				p:SetAttribute("StoryAct", 1)
			end
		end
	end
	-- test place only (tools/test.project.json sets it): no 40-second movie before every test
	if game:GetService("RunService"):IsStudio() and workspace:GetAttribute("TestSkipIntro") == true then
		markSeen()
		return true
	end
	-- The whole film once, then 6 seconds (Config.CUTSCENE_SKIP_HOLD note). Saved: Progress.SeenFilm.
	local firsts: { Player } = {}
	for _, p in players do
		local pr = SaveService.GetProgress(p)
		if not (pr and pr.SeenFilm == true) then
			table.insert(firsts, p)
		end
	end
	-- boss 2026-12-14: the whole film plays on every join; returning players just tap Skip (no hold)
	local id = if #firsts > 0 or Config.CUTSCENE_INTRO_EVERY_JOIN then "Intro" else "IntroShort"
	for _, p in firsts do
		p:SetAttribute("FilmFirst", true) -- Cutscene.client: Skip must be held (a stray tap can't lose the story)
		task.delay(Cutscenes.Length("Intro") + 5, function()
			if p.Parent == Players then
				p:SetAttribute("FilmFirst", nil)
			end
		end)
	end
	if playCutscene(players, id) then
		for _, p in players do
			local pr = SaveService.GetProgress(p)
			if pr then
				pr.SeenFilm = true
			end
		end
	else
		for _, p in firsts do
			storyEvent:FireClient(p, "Intro") -- fallback: panels
		end
	end
	markSeen()
	return true
end

function StoryService.PlayIntro(player: Player): boolean
	return playIntroFor({ player })
end

-- Everyone who reached `act` in the same frame: one cutscene per crew, so a crew watches together.
local function flushRadio(act: number)
	local list = pendingRadio[act]
	pendingRadio[act] = nil
	if not list then
		return
	end
	local groups: { [any]: { Player } } = {}
	for _, p in list do
		if p.Parent == Players then
			local key = CrewService.GetCrewOf(p) or p
			groups[key] = groups[key] or {}
			table.insert(groups[key], p)
		end
	end
	local id = "Act" .. (ROMAN[act] or "")
	for _, group in groups do
		if not playCutscene(group, id) then
			for _, p in group do
				storyEvent:FireClient(p, "Radio", act) -- fallback: radio card
			end
		end
	end
end

function StoryService.PlayRadio(player: Player, act: any): boolean
	if typeof(act) ~= "number" or not player:IsDescendantOf(Players) then
		return false
	end
	local beat = (Config.STORY_RADIO :: { [number]: Beat })[act]
	if not beat then
		return false
	end
	if not pendingRadio[act] then
		pendingRadio[act] = {}
		task.defer(flushRadio, act)
	end
	if not table.find(pendingRadio[act], player) then
		table.insert(pendingRadio[act], player)
	end
	player:SetAttribute("StoryAct", act)
	ShipsLogService.AddEntry(player, Config.STORY_LOG_PREFIX .. (beat.Log or beat.Title))
	return true
end

local function isFreshRun(player: Player): boolean
	return count(player:GetAttribute("RunDay")) <= 1 and count(player:GetAttribute("LastHarborDay")) == 0
end

local function onLoaded(player: Player)
	local everyJoin = Config.CUTSCENE_INTRO_EVERY_JOIN == true -- boss 2026-12-14: the film on every join, resumed runs too
	if introPlayed[player] or player:GetAttribute("DataLoaded") ~= true or (not everyJoin and not isFreshRun(player)) then
		return
	end
	if player:GetAttribute("InLobby") == true then
		return -- on the Dock: the intro plays when their boat leaves (InLobby -> false)
	end
	if not everyJoin and count(player:GetAttribute("StoryAct")) >= 1 then
		return -- intro already seen in this server
	end
	introPlayed[player] = true
	-- WakeBlink.client keeps the screen black (no wake-up) while the film is still coming (boss 2026-12-14)
	player:SetAttribute("FilmDue", true)
	local function filmGone(list: { Player })
		task.delay(3, function()
			for _, p in list do
				if p.Parent == Players then
					p:SetAttribute("FilmDue", nil)
				end
			end
		end)
	end
	-- Gather the crew: crewmates who sail off the Dock together all land here in the same moment; the first one
	-- opens a short window, the rest join it, then the film plays once for all of them.
	local crew = CrewService.GetCrewOf(player)
	local key: any = crew or player
	local batch = pendingIntro[key]
	if batch then
		table.insert(batch, player)
		return
	end
	batch = { player }
	pendingIntro[key] = batch
	task.spawn(function()
		task.wait(Config.STORY_INTRO_GATHER)
		pendingIntro[key] = nil
		-- the save can load before the character/raft exist: wait a little so the camera has something to show
		local waited = 0
		local function anyAnchor(): boolean
			for _, p in batch do
				if p.Parent == Players and StoryService.GetAnchor(p) then
					return true
				end
			end
			return false
		end
		while not anyAnchor() and waited < Config.STORY_INTRO_WAIT do
			waited += task.wait(0.25)
		end
		-- the Survive card on black comes first (IntroGoals.client, Config.INTRO_CARD): the film starts when it is done
		local cardEnd = 0
		for _, p in batch do
			local black = p.Parent == Players and p:GetAttribute("SailBlack")
			if typeof(black) == "number" then
				cardEnd = math.max(cardEnd, black + Config.INTRO_CARD.Seconds)
			end
		end
		local hold = cardEnd - workspace:GetServerTimeNow()
		if hold > 0 then
			task.wait(math.min(hold, Config.INTRO_CARD.Seconds))
		end
		local here: { Player } = {}
		for _, p in batch do
			if p.Parent == Players then
				-- the one with a raft first: the film is shot round it
				if StoryService.GetAnchor(p) then
					table.insert(here, 1, p)
				else
					table.insert(here, p)
				end
			end
		end
		filmGone(batch)
		if #here == 0 then
			return
		end
		playIntroFor(here)
		for _, p in here do
			if not isFreshRun(p) then
				continue -- resumed run: the log already has Mom's line
			end
			ShipsLogService.AddEntry(p, Config.STORY_LOG_PREFIX .. "Mom: \"Boats leave the Last City on day 100. Sail east!\"")
		end
	end)
end

local function onPlayerAdded(player: Player)
	player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
		onLoaded(player)
	end)
	player:GetAttributeChangedSignal("InLobby"):Connect(function()
		onLoaded(player)
	end)
	onLoaded(player)
end

local function onRequest(player: Player, action: any)
	if action ~= "Replay" then
		return
	end
	local now = os.clock()
	if now - (lastReplay[player] or -math.huge) < Config.STORY_REPLAY_COOLDOWN then
		return
	end
	lastReplay[player] = now
	if not playCutscene({ player }, "Intro") then
		storyEvent:FireClient(player, "Intro")
	end
end

function StoryService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	storyEvent = Instance.new("RemoteEvent")
	storyEvent.Name = "Story"
	storyEvent.Parent = remotes
end

-- Studio-only test hook: ServerStorage.StoryServiceDebug:Invoke("Intro", player) / ("Radio", player, act).
-- Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "StoryServiceDebug"
	hook.OnInvoke = function(action: string, player: any, act: any): any
		if typeof(player) ~= "Instance" or not player:IsA("Player") then
			return nil
		end
		if action == "Intro" then
			return StoryService.PlayIntro(player)
		elseif action == "Radio" then
			return StoryService.PlayRadio(player, act)
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function StoryService.Start()
	storyEvent.OnServerEvent:Connect(onRequest)
	SaveService.HarborReached:Connect(function(player: Player, _day: number, nextAct: number)
		StoryService.PlayRadio(player, nextAct)
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		introPlayed[player] = nil
		lastReplay[player] = nil
	end)
	if game:GetService("RunService"):IsStudio() then
		makeStudioDebugHook()
	end
end

return StoryService
