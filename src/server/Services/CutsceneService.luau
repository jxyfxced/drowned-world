--!strict
-- Cutscenes for a whole crew (story beats, boss intros). The server decides when one plays and who watches;
-- the client (Cutscene.client.luau) only shows it: camera shots, letterbox bars, captions, Skip button.
-- Shots are defined in ReplicatedStorage.Shared.Cutscenes, relative to an anchor CFrame the server picks.
--
-- Skip: a player's Skip ends the cutscene for that player only; the rest of the crew keeps watching.
-- The cutscene ends for everyone when its time is up (+ CUTSCENE_END_GRACE), or when the last watcher skips.
-- Player attribute "InCutscene" = cutscene id while that player is watching (nil otherwise): other systems can
-- use it (e.g. don't start a raid on someone in a cutscene).
--
-- Remotes.Cutscene:
--   server -> client: FireClient(player, "Play", id, anchor: CFrame, token: number)
--                     FireClient(player, "Stop", token)      -- time up, or the server stopped it
--   client -> server: FireServer("Skip", token)               -- token must be this player's running cutscene
-- Anything else a client sends is ignored.
--
-- Server API:
--   CutsceneService.Play(players: { Player }, id: string, anchor: CFrame?): number?
--       plays for these players (anchor defaults to the first player's crew raft / character); returns its token,
--       nil if the id is unknown or nobody can watch. A player already watching another cutscene is switched over.
--   CutsceneService.PlayForCrew(player, id, anchor?): number?   -- the whole crew of `player`
--   CutsceneService.Stop(token)
--   CutsceneService.IsWatching(player): boolean
--   CutsceneService.Ended: RBXScriptSignal   -- (token, id) once nobody watches any more

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Cutscenes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cutscenes"))
local CrewService = require(script.Parent:WaitForChild("CrewService")) :: any
local GearService = require(script.Parent:WaitForChild("GearService")) :: any

type Running = { id: string, watchers: { [Player]: boolean } }

local CutsceneService = {}

local endedEvent = Instance.new("BindableEvent")
CutsceneService.Ended = endedEvent.Event

local remote: RemoteEvent
local nextToken = 0
local running: { [number]: Running } = {}
local watching: { [Player]: number } = {} -- player -> token
local lastSkip: { [Player]: number } = {}

local function finishIfEmpty(token: number)
	local r = running[token]
	if r and next(r.watchers) == nil then
		running[token] = nil
		endedEvent:Fire(token, r.id)
	end
end

-- Takes one player out of whatever they are watching. tellClient: send "Stop" (not needed after a Skip).
local function release(player: Player, tellClient: boolean)
	local token = watching[player]
	if not token then
		return
	end
	watching[player] = nil
	if player.Parent then
		local was = player:GetAttribute("InCutscene")
		player:SetAttribute("InCutscene", nil)
		-- a moment to look around before monsters can hurt you; after the opening movie, time for the wake-up too
		GearService.MakeSafe(player, if was == "Intro" then Config.INTRO_SAFE_AFTER else Config.CUTSCENE_SAFE_AFTER)
		if tellClient then
			remote:FireClient(player, "Stop", token)
		end
	end
	local r = running[token]
	if r then
		r.watchers[player] = nil
		finishIfEmpty(token)
	end
end

local function defaultAnchor(player: Player): CFrame?
	local raft = CrewService.GetCrewRaft(player)
	if raft then
		return raft:GetPivot()
	end
	local character = player.Character
	if character then
		return character:GetPivot()
	end
	return nil
end

function CutsceneService.Play(players: { Player }, id: string, anchor: CFrame?): number?
	local length = Cutscenes.Length(id)
	if length <= 0 then
		warn(`[Cutscene] unknown cutscene "{id}"`)
		return nil
	end
	local viewers = {}
	for _, p in players do
		if typeof(p) == "Instance" and p:IsA("Player") and p.Parent == Players then
			table.insert(viewers, p)
		end
	end
	if #viewers == 0 then
		return nil
	end
	local where = anchor or defaultAnchor(viewers[1])
	if not where then
		return nil
	end

	-- a crew watching together: every screen starts at the same server moment, a breath from now (CUTSCENE_SYNC_DELAY)
	local startAt: number? = if #viewers > 1 then workspace:GetServerTimeNow() + Config.CUTSCENE_SYNC_DELAY else nil
	nextToken += 1
	local token = nextToken
	local r: Running = { id = id, watchers = {} }
	running[token] = r
	for _, p in viewers do
		release(p, true) -- switch over from any older cutscene
		r.watchers[p] = true
		watching[p] = token
		p:SetAttribute("InCutscene", id)
		remote:FireClient(p, "Play", id, where, token, startAt)
	end

	task.delay(length + Config.CUTSCENE_END_GRACE + (if startAt then Config.CUTSCENE_SYNC_DELAY else 0), function()
		CutsceneService.Stop(token)
	end)
	return token
end

function CutsceneService.PlayForCrew(player: Player, id: string, anchor: CFrame?): number?
	return CutsceneService.Play(CrewService.GetMembers(player), id, anchor)
end

function CutsceneService.Stop(token: number)
	local r = running[token]
	if not r then
		return
	end
	local list = {}
	for p in r.watchers do
		table.insert(list, p)
	end
	for _, p in list do
		release(p, true)
	end
	finishIfEmpty(token)
end

function CutsceneService.IsWatching(player: Player): boolean
	return watching[player] ~= nil
end

local function onRequest(player: Player, action: any, token: any)
	if action ~= "Skip" or typeof(token) ~= "number" then
		return
	end
	local now = os.clock()
	if now - (lastSkip[player] or -math.huge) < Config.CUTSCENE_SKIP_COOLDOWN then
		return
	end
	lastSkip[player] = now
	if watching[player] ~= token then
		return -- not the cutscene this player is watching (old, made up, or someone else's)
	end
	release(player, false)
end

function CutsceneService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Cutscene"
	remote.Parent = remotes
end

-- Studio-only test hook: ServerStorage.CutsceneServiceDebug:Invoke("Play", player, id?) -> token
-- / ("Crew", player, id?) -> token / ("Stop", token) / ("Watching", player) -> id? / ("Running") -> count.
-- Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "CutsceneServiceDebug"
	hook.OnInvoke = function(action: string, a: any, b: any): any
		if action == "Stop" then
			CutsceneService.Stop(a)
			return true
		elseif action == "Running" then
			local n = 0
			for _ in running do
				n += 1
			end
			return n
		end
		if typeof(a) ~= "Instance" or not a:IsA("Player") then
			return nil
		end
		if action == "Play" then
			return CutsceneService.Play({ a }, if typeof(b) == "string" then b else "Test")
		elseif action == "Crew" then
			return CutsceneService.PlayForCrew(a, if typeof(b) == "string" then b else "Test")
		elseif action == "Watching" then
			return a:GetAttribute("InCutscene")
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function CutsceneService.Start()
	remote.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		release(player, false)
		lastSkip[player] = nil
	end)
	if game:GetService("RunService"):IsStudio() then
		makeStudioDebugHook()
	end
end

return CutsceneService
