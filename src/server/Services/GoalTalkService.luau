--!strict
-- People on the way (A-AI 2026-12-12; boss "Yes, build it"; lines: Config.GOAL_TALK, docs/voice-lines-goal.md).
-- The server decides who says what and when; clients only play the line (GoalTalk.client: recorded take or TTS,
-- 3D from the speaker's head, an 8-word caption).
--   1. A freed helper reaches the raft (CampService.Freed): one exchange about your goal, picked at random. The kid's
--      line is said by whoever freed them.
--   2. Radio calls by the crew's day (player "RunDay"): Captain Lou, Juno, Mom (Config.GOAL_TALK.Radio).
--   3. People in the town of each raft, standing on a roof where people waited out the flood:
--      Talkers (what they think happened), Traders (one of your items for a true tip, pinned on your map),
--      Warners (say what is coming tonight as you pass; only when it really is: raid days, the storm rolled at dawn).
-- Remote: Remotes.GoalTalk
--   server -> client: ("Say", lineId, at: BasePart?, opts { g: "F"|"M"|"N", cast: string?, who: string? })
--                     ("Offer", npc: Model, icon: string)          -- show Give / Bye
--   client -> server: ("Talk"?) none; ("Give", npc: Model)          -- the server checks reach, item, once a day
-- Server API: GoalTalkService.Say(players, lineId, at?, opts?) -> seconds the line takes

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local RaidDays = require(Shared:WaitForChild("RaidDays"))
local StoryWords = require(Shared:WaitForChild("StoryWords"))
local LinePicker = require(Shared:WaitForChild("LinePicker")) -- a shuffle bag: no line twice in a row (a/npc-voices)

local Services = script.Parent
local ActorService = require(Services:WaitForChild("ActorService")) :: any
local CampService = require(Services:WaitForChild("CampService")) :: any
local CrewService = require(Services:WaitForChild("CrewService")) :: any
local InventoryService = require(Services:WaitForChild("InventoryService")) :: any
local PlaceService = require(Services:WaitForChild("PlaceService")) :: any
local RaftService = require(Services:WaitForChild("RaftService")) :: any
local NpcBaseService = require(Services:WaitForChild("NpcBaseService")) :: any
local SolidService = require(Services:WaitForChild("SolidService")) :: any

local G = Config.GOAL_TALK :: any
local GoalTalkService = {}

local remote: RemoteEvent
local rng = Random.new()
local folder: Folder
local peopleOf: { [Model]: { Model } } = {}
local partialOf: { [Model]: boolean? } = {} -- only the NPC-base people so far (the roofs were not there yet)
local saidToday: { [string]: number } = {} -- "<userId>:<npc>:<what>" -> RunDay it was said / traded

-- a line from one of G's bags (KnownLines, AgainLines, ThanksLines, NoLines) for this player and person
local function bagLine(player: Player, person: any, bag: string, fallback: string): string
	local lines = G[bag]
	local id = LinePicker.Pick(player, `{bag}:{person.Name}`, lines)
	return if id and G.Lines[id] then id else fallback
end

local function dayOf(player: Player): number
	local d = player:GetAttribute("RunDay")
	return if typeof(d) == "number" then d else 1
end

local function lineSeconds(id: string): number
	local line = G.Lines[id]
	if not line then
		return 0
	end
	local words = #string.split(line.Say, " ")
	return words / G.WordsPerSecond + G.Gap
end

function GoalTalkService.Say(players: { Player }, id: string, at: BasePart?, opts: { [string]: any }?): number
	if not G.Enabled or not G.Lines[id] then
		return 0
	end
	for _, p in players do
		if p.Parent then
			remote:FireClient(p, "Say", id, at, opts or {})
		end
	end
	return lineSeconds(id)
end

local function crewOf(player: Player?): { Player }
	if not player then
		return {}
	end
	local ok, list = pcall(CrewService.GetMembers, player)
	return if ok and type(list) == "table" and #list > 0 then list else { player }
end

local function head(m: Instance?): BasePart?
	local h = m and m:FindFirstChild("Head", true)
	return if h and h:IsA("BasePart") then h else nil
end

-- 1. A freed helper on the raft: one exchange (told / find out / already know / doubt) -------------------------------
local function onFreed(raft: Model, who: any, by: Player?, crew: Model)
	local key = G.Helpers[who.Name]
	if not key or not by then
		return
	end
	task.wait(G.RescueDelay)
	local npc = crew:FindFirstChild("Helper") :: Model?
	if not (npc and raft.Parent) then
		return
	end
	local listeners = crewOf(by)
	local helperCast = "Helper_" .. string.gsub(who.Name, "[^%w]", "")
	for _, id in G.Exchanges[rng:NextInteger(1, #G.Exchanges)] do
		if not (npc.Parent and raft.Parent) then
			return
		end
		local isKid = G.Lines[id].Cast == "Player"
		local at = if isKid then head(by.Character) else head(npc)
		if not isKid then
			CampService.Pose(npc, "Talk")
		end
		local secs = GoalTalkService.Say(listeners, id, at, {
			g = StoryWords.Of(by),
			cast = if isKid then nil else helperCast,
			take = if isKid then nil else id .. "_" .. key, -- the helper's own recorded take (CINEMA.Voice)
			who = if isKid then by.DisplayName else who.Name,
		})
		task.wait(secs)
	end
	if npc.Parent then
		CampService.Pose(npc, "Idle")
	end
end

-- 2. Radio calls by day ----------------------------------------------------------------------------------------------
local function watchDay(player: Player)
	player:GetAttributeChangedSignal("RunDay"):Connect(function()
		local id = G.Radio[dayOf(player)]
		if id and player:GetAttribute("InLobby") ~= true then
			local day = dayOf(player)
			task.delay(G.RadioDelay, function()
				if player.Parent and dayOf(player) == day then
					GoalTalkService.Say({ player }, id, nil, { g = StoryWords.Of(player) })
				end
			end)
		end
	end)
end

-- 3. People in the town ----------------------------------------------------------------------------------------------
local function playersOn(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") ~= true and RaftService.GetPlayRaft(p) == raft then
			table.insert(list, p)
		end
	end
	return list
end

-- the highest roof of a place (its loot spot whose top is highest), where someone would wait for rescue
local function roofOf(raft: Model, placeName: string): Vector3?
	local best: Vector3? = nil
	for _, spot in PlaceService.SpotsFor(raft) do
		if spot:GetAttribute("Place") == placeName then
			local top = spot.Position + Vector3.new(0, spot.Size.Y / 2, 0)
			if not best or top.Y > (best :: Vector3).Y then
				best = top
			end
		end
	end
	return best
end

local function faceTo(npc: Model, player: Player)
	local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	local them = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and them then
		local flat = Vector3.new(them.Position.X, root.Position.Y, them.Position.Z)
		if (flat - root.Position).Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, flat)
		end
	end
end

local busy: { [Model]: boolean } = {}
local function speak(npc: Model, person: any, players: { Player }, id: string, faceWho: Player?)
	if faceWho then
		faceTo(npc, faceWho)
	end
	CampService.Pose(npc, "Talk")
	busy[npc] = true
	local secs = GoalTalkService.Say(players, id, head(npc), { g = if faceWho then StoryWords.Of(faceWho) else "N", cast = person.Voice, who = person.Name })
	task.delay(secs, function()
		busy[npc] = nil
		if npc.Parent then
			CampService.Pose(npc, "Idle")
		end
	end)
	return secs
end

-- what a warner says today (only what is really coming)
local function warning(person: any, raft: Model, player: Player): string?
	local day = dayOf(player)
	if person.Warns == "Raiders" then
		return if RaidDays.Night(day) == "Raiders" then "wn_tony_raid" else "wn_any_mom"
	elseif person.Warns == "Storm" then
		if raft:GetAttribute("StormTonight") == true then
			return "wn_deb_storm"
		end
		return if RaidDays.Night(day) == nil then "wn_deb_calm" else "wn_any_mom"
	end
	return nil
end

local function pinAt(raft: Model, at: Vector3, icon: string)
	local p = Instance.new("Part")
	p.Name = "TipPin"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(at)
	p:SetAttribute("Icon", icon)
	p:SetAttribute("RaftName", raft.Name)
	CollectionService:AddTag(p, "MapPin")
	p.Parent = folder
	task.delay(G.TipPinSeconds, function()
		p:Destroy()
	end)
end

-- a true tip for this raft right now; returns the line id (nil = nothing true to tell)
local function tip(person: any, raft: Model, player: Player): string?
	for _, kind in person.Tips do
		if kind == "Night" then
			if RaidDays.Night(dayOf(player)) ~= nil or raft:GetAttribute("StormTonight") == true then
				return "tr_marcus_night"
			end
		elseif kind == "Loot" then
			local open = {}
			for _, spot in PlaceService.SpotsFor(raft) do
				if spot:GetAttribute("Looted") ~= true and spot.Parent then
					table.insert(open, spot)
				end
			end
			if #open > 0 then
				local spot = open[rng:NextInteger(1, #open)]
				pinAt(raft, spot.Position + Vector3.new(0, spot.Size.Y / 2, 0), G.LootIcon)
				return if person.Name == "Pearl" then "tr_pearl_loot" else "tr_marcus_loot"
			end
		end
	end
	return nil
end

local function haveItem(player: Player, need: string): boolean
	if need == "Fish" then
		for name in Config.FISH_TYPES do
			if InventoryService.Get(player, name) > 0 then
				return true
			end
		end
		return false
	end
	return InventoryService.Get(player, need) > 0
end

local function takeItem(player: Player, need: string): boolean
	if need == "Fish" then
		local smallest, food = nil, math.huge
		for name, info in Config.FISH_TYPES do
			if InventoryService.Get(player, name) > 0 and (info.Food or 0) < food then
				smallest, food = name, info.Food or 0
			end
		end
		return smallest ~= nil and InventoryService.Remove(player, smallest, 1)
	end
	return InventoryService.Remove(player, need, 1)
end

local function onTalk(npc: Model, person: any, raft: Model, player: Player)
	if busy[npc] or RaftService.GetPlayRaft(player) ~= raft then
		return
	end
	local key = `{player.UserId}:{person.Name}`
	if person.Kind == "Talker" then
		-- their story once, in order; after that a short "I know you" line (no replay of the whole story)
		local n = (npc:GetAttribute("Said_" .. player.UserId) or 0) :: number
		npc:SetAttribute("Said_" .. player.UserId, n + 1)
		local id = if n < #person.Lines then person.Lines[n + 1] else bagLine(player, person, "KnownLines", person.Lines[#person.Lines])
		speak(npc, person, { player }, id, player)
	elseif person.Kind == "Warner" then
		local id = warning(person, raft, player)
		if id then
			saidToday[key .. ":warn"] = dayOf(player)
			speak(npc, person, { player }, id, player)
		end
	elseif person.Kind == "Trader" then
		if saidToday[key .. ":trade"] == dayOf(player) then
			speak(npc, person, { player }, bagLine(player, person, "ThanksLines", "tr_thanks_mom"), player)
			return
		end
		-- the full ask once a day; asked already today: a short "back again?"
		local asked = saidToday[key .. ":ask"] == dayOf(player)
		saidToday[key .. ":ask"] = dayOf(player)
		speak(npc, person, { player }, if asked then bagLine(player, person, "AgainLines", person.Ask) else person.Ask, player)
		remote:FireClient(player, "Offer", npc, person.Icon)
	end
end

local function onGive(player: Player, npc: any)
	-- not blocked while the trader is still asking: a kid taps Give mid-line (test 2026-12-13: Give was dropped)
	if typeof(npc) ~= "Instance" or not npc:IsA("Model") or npc.Parent ~= folder then
		return
	end
	local name = npc:GetAttribute("Person")
	local person
	for _, p in G.People do
		if p.Name == name then
			person = p
		end
	end
	local raft = RaftService.GetPlayRaft(player)
	local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (person and person.Kind == "Trader" and raft and npc:GetAttribute("RaftName") == raft.Name and root and me) then
		return
	end
	if (root.Position - me.Position).Magnitude > G.TradeDistance then
		return
	end
	local key = `{player.UserId}:{person.Name}:trade`
	if saidToday[key] == dayOf(player) then
		return
	end
	if not haveItem(player, person.Wants) then
		speak(npc, person, { player }, bagLine(player, person, "NoLines", "tr_no"), player)
		return
	end
	local id = tip(person, raft, player)
	if not id then
		speak(npc, person, { player }, bagLine(player, person, "ThanksLines", "tr_thanks_mom"), player) -- nothing true to tell: keep your item
		return
	end
	if not takeItem(player, person.Wants) then
		return
	end
	saidToday[key] = dayOf(player)
	local secs = speak(npc, person, { player }, id, player)
	task.delay(secs, function()
		if npc.Parent and not busy[npc] then
			speak(npc, person, { player }, bagLine(player, person, "ThanksLines", "tr_thanks_mom"), player)
		end
	end)
end

local function makePerson(raft: Model, person: any): Model?
	-- a person with a base (Config.NPC_BASES People) stands there, not on the place's roof
	local at = NpcBaseService.SpotFor(raft, person.Name) or roofOf(raft, person.Place)
	if not at then
		return nil
	end
	local npc = ActorService.Get(person.Look) :: Model?
	if not npc then
		return nil
	end
	npc.Name = "Person_" .. string.gsub(person.Name, "[^%w]", "")
	npc:SetAttribute("Person", person.Name)
	npc:SetAttribute("RaftName", raft.Name)
	npc:SetAttribute("VoiceCast", person.Voice)
	local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = npc:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) then
		npc:Destroy()
		return nil
	end
	root.Anchored = true
	humanoid.DisplayName = person.Name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.NameDisplayDistance = 40
	local town = Places.TownOf(raft) or Vector3.zero
	local look = Vector3.new(town.X, at.Y, town.Z) -- facing the middle of town, where rafts come from
	if (look - at).Magnitude < 1 then
		look = at + Vector3.new(0, 0, -1)
	end
	npc:PivotTo(CFrame.lookAt(at + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0), look))
	-- feet on the real roof or deck under the spot (boss 2026-12-14: "some npcs were in air if on top of roof"): the
	-- loot spot's top is its building's box top (antennas, chimneys, a 4-stud minimum), not the roof you see
	if not SolidService.StandOn(npc, at, { raft = raft }) then
		npc:Destroy()
		return nil
	end
	SolidService.KeepStanding(npc, { raft = raft })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TalkPrompt"
	prompt.ActionText = if person.Kind == "Trader" then "Trade" else "Talk"
	prompt.ObjectText = person.Name
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = G.PromptDistance
	-- people stand on a roof's loot spot, whose Search prompt is E/X: talking is F/Y and always shows beside it
	-- (the game shows one prompt at a time otherwise; test 2026-12-13 found Pearl's Trade hidden by the Search)
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		onTalk(npc, person, raft, player)
	end)
	npc.Parent = folder
	CampService.Pose(npc, "Idle")
	return npc
end

local function clearPeople(raft: Instance)
	for _, npc in peopleOf[raft :: Model] or {} do
		npc:Destroy()
	end
	peopleOf[raft :: Model] = nil
	partialOf[raft :: Model] = nil
end

local function placePeople(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	-- people at an NPC base don't need the town's roofs: they come first, the rest once the roofs are there
	local hasSpots = #PlaceService.SpotsFor(raft) > 0
	if peopleOf[raft] and not (partialOf[raft] and hasSpots) then
		return
	end
	clearPeople(raft)
	local list = {}
	peopleOf[raft] = list
	partialOf[raft] = not hasSpots or nil
	for _, person in G.People do
		if not hasSpots and not NpcBaseService.SpotFor(raft, person.Name) then
			continue
		end
		local ok, npc = pcall(makePerson, raft, person)
		if ok and npc then
			table.insert(list, npc)
		end
	end
	if partialOf[raft] then -- the roofs come a moment later: the rest of the people then
		task.spawn(function()
			while partialOf[raft] and peopleOf[raft] == list and raft.Parent do
				task.wait(5)
				if #PlaceService.SpotsFor(raft) > 0 and peopleOf[raft] == list then
					placePeople(raft)
					return
				end
			end
		end)
	end
end

-- warners speak as you pass, once a day each
local function warnLoop()
	while true do
		task.wait(1)
		if workspace:GetAttribute("IsNight") ~= true then
			for raft, list in peopleOf do
				for _, npc in list do
					local name = npc:GetAttribute("Person")
					local person
					for _, p in G.People do
						if p.Name == name and p.Kind == "Warner" then
							person = p
						end
					end
					local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
					if person and root and not busy[npc] then
						for _, player in playersOn(raft) do
							local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
							local key = `{player.UserId}:{person.Name}:warn`
							if me and saidToday[key] ~= dayOf(player) and (me.Position - root.Position).Magnitude < G.WarnRange then
								local id = warning(person, raft, player)
								-- the plain "be careful" (nothing real coming) only the first time you pass them; real
								-- warnings (storm, raiders, a calm night) every day (a/npc-voices)
								if id == "wn_any_mom" then
									if LinePicker.Seen(player, "careful:" .. person.Name) then
										saidToday[key] = dayOf(player)
										id = nil
									else
										LinePicker.Mark(player, "careful:" .. person.Name)
									end
								end
								if id then
									saidToday[key] = dayOf(player)
									speak(npc, person, { player }, id, player)
									break
								end
							end
						end
					end
				end
			end
		end
	end
end

function GoalTalkService.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = Instance.new("RemoteEvent")
	remote.Name = "GoalTalk"
	remote.Parent = remotes
	folder = Instance.new("Folder")
	folder.Name = "People"
	folder.Parent = workspace
end

function GoalTalkService.Start()
	if not G.Enabled then
		return
	end
	CampService.Freed:Connect(function(raft, who, by, crew)
		task.spawn(onFreed, raft, who, by, crew)
	end)
	remote.OnServerEvent:Connect(function(player, what, npc)
		if what == "Give" then
			onGive(player, npc)
		end
	end)
	for _, p in Players:GetPlayers() do
		watchDay(p)
	end
	Players.PlayerAdded:Connect(watchDay)
	Players.PlayerRemoving:Connect(function(p)
		for k in saidToday do
			if string.sub(k, 1, #tostring(p.UserId) + 1) == p.UserId .. ":" then
				saidToday[k] = nil
			end
		end
	end)
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		-- the town's loot spots appear a moment after the raft gets its origin (PlaceService)
		task.delay(3, placePeople, raft)
		raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
			clearPeople(raft)
			task.delay(3, placePeople, raft)
		end)
	end
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
	rafts.ChildAdded:Connect(onRaft)
	rafts.ChildRemoved:Connect(clearPeople)
	task.spawn(warnLoop)
end

return GoalTalkService
