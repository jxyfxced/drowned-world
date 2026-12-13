--!strict
-- Storm night (tasks.md row 88 extra 2, AI-picked, B-AI). Some nights a storm comes instead of the mimic night:
-- rain and lightning, and every WaveGap seconds a wave cracks one edge piece of the raft (never the core). The crew
-- holds the raft together with repairs. At dawn the storm ends: debris washes up, a rainbow shows (client) and the
-- dawn chest is bigger (DawnChestService reads the raft attribute "StormNight" when it drops the chest).
--
-- The server decides: when night falls (workspace IsNight -> true) each raft someone plays on rolls Config.STORM_NIGHT
-- .Chance if its crew is on RunDay >= FirstDay, the cooldown is over and no random event is running there.
-- A storm raft gets attribute "StormNight" = true; MimicService and AlienService skip such rafts that night.
-- Players on it get attribute "StormNight" = true (StormNight.client draws rain, dark tint, lightning, rainbow).
--
-- Remotes.StormNight is server -> client only: ("Bolt", position) / ("Rainbow", raftCore). Warning cues and wave splashes
-- reuse Remotes.RandomEvent ("Warn"/"Start"/"Wave"/"End", "Storm") so they look like A-AI's storm event.
--
-- Server API:
--   StormNightService.Begin(raft): boolean -- a storm on that raft now (tests; it ends at dawn)
--   StormNightService.IsStorm(raft): boolean
-- In Studio only: ServerStorage.StormNightDebug (BindableFunction) ("Begin", player) / ("End") / ("State", player).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RaidDays = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidDays"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light")) :: any
local DebrisService = require(script.Parent:WaitForChild("DebrisService")) :: any
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local RandomEventService = require(script.Parent:WaitForChild("RandomEventService")) :: any
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService")) :: any

local S = Config.STORM_NIGHT
local StormNightService = {}

local remote: RemoteEvent
local eventRemote: RemoteEvent? = nil -- A-AI's Remotes.RandomEvent (banners + splashes)
local storms: { [Model]: number } = {} -- raft -> token of its storm
local nightsSince: { [Model]: number } = {} -- raft -> nights since its last storm
local tokenCount = 0
local rng = Random.new()

local function seaRaft(player: Player): Model?
	if player:GetAttribute("InLobby") == true then
		return nil
	end
	return RaftService.GetPlayRaft(player)
end

local function playersOn(raft: Model): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if seaRaft(player) == raft then
			table.insert(list, player)
		end
	end
	return list
end

local function core(raft: Model): Vector3
	local ox = raft:GetAttribute("OriginX")
	local oz = raft:GetAttribute("OriginZ")
	return Vector3.new(if typeof(ox) == "number" then ox else 0, Config.RAFT_DECK_Y, if typeof(oz) == "number" then oz else 0)
end

local function tell(raft: Model, ...: any)
	local ev = eventRemote
	if not ev then
		return
	end
	for _, player in playersOn(raft) do
		ev:FireClient(player, ...)
	end
end

local function edgePiece(raft: Model): BasePart?
	local pieces = {}
	for _, child in Light.EdgePieces(raft) do
		if child:GetAttribute("PieceType") ~= "Core" then
			table.insert(pieces, child)
		end
	end
	return if #pieces > 0 then pieces[rng:NextInteger(1, #pieces)] else nil
end

local function wave(raft: Model)
	local piece = edgePiece(raft)
	if not piece then
		return
	end
	local gx, gz = piece:GetAttribute("GridX"), piece:GetAttribute("GridZ")
	if typeof(gx) == "number" and typeof(gz) == "number" then
		RaftService.Damage(raft, gx, gz, S.WaveDamage)
	end
	local c = core(raft)
	local out = Vector3.new(piece.Position.X - c.X, 0, piece.Position.Z - c.Z)
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.new(1, 0, 0)
	tell(raft, "Wave", piece.Position + out * (piece.Size.X / 2 + 1))
end

local function bolt(raft: Model)
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = rng:NextNumber(S.BoltDistance[1], S.BoltDistance[2])
	local at = core(raft) + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
	for _, player in playersOn(raft) do
		remote:FireClient(player, "Bolt", at)
	end
end

local function setPlayers(raft: Model, on: boolean)
	for _, player in Players:GetPlayers() do
		if on and seaRaft(player) == raft then
			player:SetAttribute("StormNight", true)
		elseif not on and player:GetAttribute("StormNight") == true and (seaRaft(player) == raft or seaRaft(player) == nil) then
			player:SetAttribute("StormNight", nil)
		end
	end
end

function StormNightService.IsStorm(raft: Model): boolean
	return storms[raft] ~= nil
end

function StormNightService.Begin(raft: Model): boolean
	if storms[raft] or not raft.Parent or #playersOn(raft) == 0 then
		return false
	end
	tokenCount += 1
	local token = tokenCount
	storms[raft] = token
	nightsSince[raft] = 0
	raft:SetAttribute("StormNight", true)
	for _, player in playersOn(raft) do
		ShipsLogService.AddEntry(player, "A storm night. Waves and lightning till dawn.")
	end
	tell(raft, "Warn", "Storm")
	task.spawn(function()
		task.wait(S.WarnSeconds)
		if storms[raft] ~= token then
			return
		end
		setPlayers(raft, true)
		tell(raft, "Start", "Storm", Config.NIGHT_SECONDS)
		-- Lightning hits the airstrip tower and lights the fuel tank: Scorchbill wakes (saved run flag,
		-- Config.FIRE_BOSSES.Scorchbill.AfterFlag; FireBossService draws the strike on the tower).
		raft:SetAttribute("Seen_TowerStrike", true)
		local nextWave = os.clock() + S.WaveGap
		local nextBolt = os.clock() + rng:NextNumber(1, 3)
		while storms[raft] == token and raft.Parent do
			task.wait(0.5)
			if storms[raft] ~= token then
				break
			end
			setPlayers(raft, true) -- joiners / rejoiners mid-storm
			local now = os.clock()
			if now >= nextWave then
				nextWave = now + S.WaveGap
				wave(raft)
			end
			if now >= nextBolt then
				nextBolt = now + rng:NextNumber(S.BoltGap[1], S.BoltGap[2])
				bolt(raft)
			end
		end
	end)
	return true
end

-- Dawn: the storm ends. The raft keeps "StormNight" a moment so DawnChestService's dawn drop sees it.
local function finish(raft: Model)
	if not storms[raft] then
		return
	end
	storms[raft] = nil
	if raft.Parent then
		raft:SetAttribute("Seen_Storm", true) -- saved run flag: Big Lid can show up now (Config.BIG_LID.AfterFlag)
		tell(raft, "End", "Storm")
		local c = core(raft)
		for _, player in playersOn(raft) do
			remote:FireClient(player, "Rainbow", c)
			ShipsLogService.AddEntry(player, "We held the raft through the storm. A rainbow at dawn.")
		end
		for _ = 1, S.WashUp do
			local angle = rng:NextNumber(0, math.pi * 2)
			local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:NextNumber(18, 36)
			pcall(DebrisService.Spawn, raft, nil, offset)
		end
	end
	setPlayers(raft, false)
	task.delay(3, function()
		if not storms[raft] and raft.Parent then
			raft:SetAttribute("StormNight", nil)
		end
	end)
end

local function leaderDay(raft: Model): number
	local best = 0
	for _, player in playersOn(raft) do
		local day = player:GetAttribute("RunDay")
		if typeof(day) == "number" and day > best then
			best = day
		end
	end
	return best
end

local function onNightChanged()
	if workspace:GetAttribute("IsNight") == true then
		if not S.Enabled then
			return
		end
		local seen: { [Model]: boolean } = {}
		for _, player in Players:GetPlayers() do
			local raft = seaRaft(player)
			if raft and raft.Parent and not seen[raft] then
				seen[raft] = true
				-- tonight was rolled at dawn ("StormTonight", so Deb the warner can tell you during the day: GoalTalkService)
				local tonight = raft:GetAttribute("StormTonight") == true
				raft:SetAttribute("StormTonight", nil)
				nightsSince[raft] = (nightsSince[raft] or S.CooldownNights) + 1
				if tonight and RaidDays.Night(leaderDay(raft)) == nil and RandomEventService.GetActive(raft) == nil then
					StormNightService.Begin(raft)
				end
			end
		end
	else
		local list = {}
		for raft in storms do
			table.insert(list, raft)
		end
		for _, raft in list do
			finish(raft)
		end
		-- dawn: roll tonight now (same rules as before: cooldown, first day, never on a raid night, S.Chance)
		if S.Enabled then
			local seen: { [Model]: boolean } = {}
			for _, player in Players:GetPlayers() do
				local raft = seaRaft(player)
				if raft and raft.Parent and not seen[raft] then
					seen[raft] = true
					local since = (nightsSince[raft] or S.CooldownNights) + 1
					local day = leaderDay(raft)
					raft:SetAttribute("StormTonight", since > S.CooldownNights and day >= S.FirstDay
						and RaidDays.Night(day) == nil and rng:NextNumber() < S.Chance)
				end
			end
		end
	end
end

local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "StormNightDebug"
	hook.OnInvoke = function(command: string, player: Player?): any
		local raft = if player then seaRaft(player) else nil
		if command == "Begin" and raft then
			return StormNightService.Begin(raft)
		elseif command == "End" then
			local list = {}
			for r in storms do
				table.insert(list, r)
			end
			for _, r in list do
				finish(r)
			end
			return #list > 0
		elseif command == "State" and raft then
			return { Storm = storms[raft] ~= nil, RaftAttr = raft:GetAttribute("StormNight"), Since = nightsSince[raft] }
		end
		return false
	end
	hook.Parent = ServerStorage
end

function StormNightService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "StormNight"
	remote.Parent = remotes
end

function StormNightService.Start()
	remote.OnServerEvent:Connect(function() end) -- server -> client only; anything a client sends is ignored
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("RandomEvent")
	eventRemote = if ev and ev:IsA("RemoteEvent") then ev else nil
	workspace:GetAttributeChangedSignal("IsNight"):Connect(onNightChanged)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
end

return StormNightService
