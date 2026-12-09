--!strict
-- Harbor saves (design.md §4): each player's run day, last harbor, items, fish logbook, raft layout, relic,
-- and the run's random event (Player attributes "EventKind" / "EventDay", RandomEventService).
--
-- Every crew has its own day count: Player attributes "RunDay" (1..TOTAL_DAYS) and "Act". Each night the
-- server survives adds 1 to every crew's day (crewmates follow their leader's day). When a crew's day
-- reaches a multiple of ACT_LENGTH_DAYS the crew is at a harbor: every member is saved at once and gets
-- Remotes.SaveNotice:FireClient(player, "Harbor", day, nextAct). The run is also saved on leave, on server
-- close and every SAVE_AUTOSAVE_SECONDS, so nothing is lost mid-Act.
--
-- Storage: one DataStore key per player ("u_<UserId>") with a session lock, so two servers never
-- write the same save. In Studio, when DataStores are not available (unpublished place / no API access),
-- saves live in server memory only and a warning is printed.
-- TODO(brother): design.md says ProfileStore. It is not in the repo (no package manager set up), so this is
-- a small DataStore + session-lock version of the same idea. Swap ProfileStore in later if you want; keep the API.
--
-- Replicated state (read it on clients): Player attributes "RunDay", "Act", "LastHarborDay", "DataLoaded".
-- Remotes.SaveNotice is server -> client only: ("Loaded", isNewSave) and ("Harbor", day, nextAct).
--
-- Server API for other services:
--   SaveService.IsLoaded(player): boolean
--   SaveService.GetRunDay(player): number
--   SaveService.SaveNow(player): boolean          -- yields
--   SaveService.HarborReached: RBXScriptSignal    -- (player, day, nextAct)

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DATA_VERSION = 1

export type SaveData = {
	Version: number,
	RunDay: number,
	LastHarborDay: number,
	Items: { [string]: number },
	Logbook: { [string]: number },
	Raft: { any }?,
	Relic: string?,
	EventKind: string?, -- the random event this run already had (RandomEventService)
	EventDay: number?,
}

type Profile = {
	Data: SaveData,
	Leads: boolean, -- last known: does this player lead their crew (their raft is the crew raft)?
}

local SaveService = {}

local harborEvent = Instance.new("BindableEvent")
SaveService.HarborReached = harborEvent.Event

local noticeEvent: RemoteEvent
local profiles: { [Player]: Profile } = {}
local releasing: { [number]: boolean } = {} -- UserId -> final save still running
local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)
local dataStore: DataStore? = nil
local memoryStore: { [string]: any }? = nil -- Studio fallback
local storeReady = false

-- Other services, required late so no service requires SaveService back at load time.
local function service(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		return require(module) :: any
	end
	return nil
end

local function actOf(day: number): number
	return math.floor((day - 1) / Config.ACT_LENGTH_DAYS) + 1
end

local function isCount(v: any): boolean
	return typeof(v) == "number" and v == v and v >= 0 and v % 1 == 0 and v < math.huge
end

local function newData(): SaveData
	return { Version = DATA_VERSION, RunDay = 1, LastHarborDay = 0, Items = {}, Logbook = {}, Raft = nil, Relic = nil }
end

local function cleanCounts(src: any): { [string]: number }
	local out: { [string]: number } = {}
	if typeof(src) == "table" then
		for k, v in src do
			if typeof(k) == "string" and isCount(v) then
				out[k] = v
			end
		end
	end
	return out
end

-- Saved data can be old or broken: keep only what makes sense.
local function clean(raw: any): SaveData
	local data = newData()
	if typeof(raw) ~= "table" then
		return data
	end
	if isCount(raw.RunDay) and raw.RunDay >= 1 then
		data.RunDay = math.min(raw.RunDay, Config.TOTAL_DAYS)
	end
	if isCount(raw.LastHarborDay) then
		data.LastHarborDay = math.min(raw.LastHarborDay, data.RunDay)
	end
	data.Items = cleanCounts(raw.Items)
	data.Logbook = cleanCounts(raw.Logbook)
	if typeof(raw.Raft) == "table" then
		data.Raft = raw.Raft -- RaftService.LoadLayout checks every entry
	end
	if typeof(raw.Relic) == "string" then
		data.Relic = raw.Relic
	end
	if typeof(raw.EventKind) == "string" and Config.EVENT_KINDS[raw.EventKind] and isCount(raw.EventDay) and raw.EventDay >= 1 then
		data.EventKind = raw.EventKind
		data.EventDay = raw.EventDay
	end
	return data
end

local function deepCopy(t: any): any
	if typeof(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = deepCopy(v)
	end
	return out
end

-- One UpdateAsync with retries. transform(old) returns the new record, or nil to leave it unchanged.
local function update(key: string, transform: (any) -> any): boolean
	local mem = memoryStore
	if mem then
		local result = transform(deepCopy(mem[key]))
		if result ~= nil then
			mem[key] = deepCopy(result)
		end
		return true
	end
	local ds = dataStore
	if not ds then
		return false
	end
	local pause = Config.SAVE_RETRY_WAIT
	for attempt = 1, Config.SAVE_RETRIES do
		local ok, err = pcall(function()
			ds:UpdateAsync(key, transform)
		end)
		if ok then
			return true
		end
		warn(`[SaveService] {key} attempt {attempt} failed: {err}`)
		if attempt < Config.SAVE_RETRIES then
			task.wait(pause)
			pause *= 2
		end
	end
	return false
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

local function lockedByOther(record: any): boolean
	local session = if typeof(record) == "table" then record.Session else nil
	return typeof(session) == "table"
		and session.JobId ~= jobId
		and typeof(session.Time) == "number"
		and os.time() - session.Time < Config.SAVE_SESSION_LOCK_SECONDS
end

-- Reads the save and takes the session lock. Returns (data, isNew), or nil if the store failed.
local function loadRecord(userId: number): (SaveData?, boolean)
	for attempt = 1, Config.SAVE_LOCK_WAIT_TRIES + 1 do
		local takeOver = attempt > Config.SAVE_LOCK_WAIT_TRIES
		local loaded: any = nil
		local blocked = false
		local ok = update(keyOf(userId), function(old: any)
			if not takeOver and lockedByOther(old) then
				blocked = true
				return nil
			end
			local record = if typeof(old) == "table" then old else {}
			loaded = record.Data
			record.Session = { JobId = jobId, Time = os.time() }
			return record
		end)
		if not ok then
			return nil, false
		end
		if not blocked then
			if takeOver then
				warn(`[SaveService] took over the session lock for {userId}`)
			end
			return clean(loaded), loaded == nil
		end
		task.wait(Config.SAVE_RETRY_WAIT) -- another server is still saving this player: give it time
	end
	return nil, false
end

local function writeRecord(userId: number, data: SaveData, release: boolean): boolean
	local written = false
	local ok = update(keyOf(userId), function(old: any)
		if lockedByOther(old) then
			written = false
			return nil -- another server owns this save now: never overwrite it
		end
		local record = if typeof(old) == "table" then old else {}
		record.Data = deepCopy(data)
		record.Session = if release then nil else { JobId = jobId, Time = os.time() }
		written = true
		return record
	end)
	return ok and written
end

local function setDayAttributes(player: Player, data: SaveData)
	player:SetAttribute("RunDay", data.RunDay)
	player:SetAttribute("Act", actOf(data.RunDay))
	player:SetAttribute("LastHarborDay", data.LastHarborDay)
end

local function leadsOwnCrew(player: Player): boolean?
	local CrewService = service("CrewService")
	local crew = if CrewService then CrewService.GetCrewOf(player) else nil
	if not crew then
		return nil -- unknown (e.g. already taken out of the crew while leaving)
	end
	return crew.Leader == player
end

-- Copies the live game state into the profile.
local function collect(player: Player, profile: Profile)
	local data = profile.Data
	local leads = leadsOwnCrew(player)
	if leads ~= nil then
		profile.Leads = leads
	end
	local Inventory = service("InventoryService")
	if Inventory then
		local ok, items = pcall(Inventory.GetAll, player)
		if ok and typeof(items) == "table" then
			data.Items = items
		end
	end
	local Fishing = service("FishingService")
	if Fishing then
		local ok, book = pcall(Fishing.GetLogbook, player)
		if ok and typeof(book) == "table" then
			data.Logbook = book
		end
	end
	-- Only the leader's raft is the crew raft. A crewmate keeps the raft saved from when they last led one.
	local Raft = service("RaftService")
	if Raft and profile.Leads then
		local ok, layout = pcall(Raft.GetLayout, player)
		if ok and typeof(layout) == "table" and #layout > 0 then -- empty = raft already gone: keep the last copy
			data.Raft = layout
		end
	end
	local eventKind = player:GetAttribute("EventKind")
	local eventDay = player:GetAttribute("EventDay")
	if typeof(eventKind) == "string" and typeof(eventDay) == "number" then
		data.EventKind = eventKind
		data.EventDay = eventDay
	else
		data.EventKind = nil
		data.EventDay = nil
	end
end

local function apply(player: Player, data: SaveData)
	setDayAttributes(player, data)
	player:SetAttribute("EventKind", data.EventKind)
	player:SetAttribute("EventDay", data.EventDay)
	local Inventory = service("InventoryService")
	if Inventory then
		pcall(Inventory.SetAll, player, data.Items)
	end
	local Fishing = service("FishingService")
	if Fishing then
		pcall(Fishing.SetLogbook, player, data.Logbook)
	end
	local layout = data.Raft
	local Raft = service("RaftService")
	if layout and #layout > 0 and Raft then
		-- RaftService builds the raft on join; wait for it (up to ~10 s).
		for _ = 1, 40 do
			if Raft.GetRaftOf(player) or player.Parent == nil then
				break
			end
			task.wait(0.25)
		end
		if player.Parent and Raft.GetRaftOf(player) and leadsOwnCrew(player) ~= false then
			pcall(Raft.LoadLayout, player, layout)
		end
	end
end

local function onPlayerAdded(player: Player)
	if profiles[player] or player:GetAttribute("DataLoaded") ~= nil then
		return -- PlayerAdded and the Start() loop can both see a new player
	end
	player:SetAttribute("DataLoaded", false)
	while not storeReady or releasing[player.UserId] do
		task.wait(0.1) -- store check still running, or this player's last save (same server) not done
	end
	if player.Parent == nil then
		return
	end
	local data, isNew = loadRecord(player.UserId)
	if not data then
		-- Could not load: play on, but never save over the real data.
		warn(`[SaveService] could not load {player.UserId}; this session will not be saved`)
		setDayAttributes(player, newData())
		return
	end
	if player.Parent == nil then
		writeRecord(player.UserId, data, true) -- left while loading: just release the lock
		return
	end
	local profile: Profile = { Data = data, Leads = true }
	profiles[player] = profile
	apply(player, data)
	player:SetAttribute("DataLoaded", true)
	noticeEvent:FireClient(player, "Loaded", isNew)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	profiles[player] = nil
	releasing[player.UserId] = true
	collect(player, profile)
	writeRecord(player.UserId, profile.Data, true)
	releasing[player.UserId] = nil
end

-- A crewmate sails at their leader's day while in that crew.
-- TODO(brother): design.md §6 open question. Joining a crew that is far ahead also moves your saved day
-- there; matchmaking crews by Act would stop that.
local function syncToLeader(player: Player)
	local profile = profiles[player]
	local CrewService = service("CrewService")
	local crew = if CrewService then CrewService.GetCrewOf(player) else nil
	if not profile or not crew then
		return
	end
	profile.Leads = crew.Leader == player
	local leaderProfile = profiles[crew.Leader]
	if crew.Leader ~= player and leaderProfile then
		profile.Data.RunDay = leaderProfile.Data.RunDay
		profile.Data.LastHarborDay = leaderProfile.Data.LastHarborDay
		setDayAttributes(player, profile.Data)
	end
end

local function harbor(player: Player, profile: Profile, day: number)
	profile.Data.LastHarborDay = day
	setDayAttributes(player, profile.Data)
	local nextAct = actOf(day + 1)
	task.spawn(function()
		collect(player, profile)
		writeRecord(player.UserId, profile.Data, false)
	end)
	noticeEvent:FireClient(player, "Harbor", day, nextAct)
	harborEvent:Fire(player, day, nextAct)
end

-- One night survived: every crew's day goes up by 1.
local function onNightEnded()
	local CrewService = service("CrewService")
	local done: { [Player]: boolean } = {}
	for player, profile in profiles do
		if done[player] then
			continue
		end
		local crew = if CrewService then CrewService.GetCrewOf(player) else nil
		local leader: Player = if crew then crew.Leader else player
		local leaderProfile = profiles[leader] or profile
		local members: { Player } = if crew then crew.Members else { player }
		if leaderProfile.Data.RunDay >= Config.TOTAL_DAYS then
			-- TODO(brother): Last City ending (Stage 2). Until then the day stays at TOTAL_DAYS.
			for _, member in members do
				done[member] = true
			end
			continue
		end
		local day = leaderProfile.Data.RunDay + 1
		for _, member in members do
			local p = profiles[member]
			if p and not done[member] then
				done[member] = true
				p.Data.RunDay = day
				setDayAttributes(member, p.Data)
				if day % Config.ACT_LENGTH_DAYS == 0 then
					harbor(member, p, day)
				end
			end
		end
	end
end

function SaveService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function SaveService.GetRunDay(player: Player): number
	local profile = profiles[player]
	return if profile then profile.Data.RunDay else 1
end

function SaveService.SaveNow(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	collect(player, profile)
	return writeRecord(player.UserId, profile.Data, false)
end

-- Studio only: a BindableFunction for playtests (a command-bar require gets a separate module copy).
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "SaveServiceDebug"
	hook.OnInvoke = function(action: string, player: Player?, value: any): any
		if action == "NightEnded" then
			onNightEnded()
			return true
		elseif action == "SetDay" and player and profiles[player] and isCount(value) and value >= 1 then
			profiles[player].Data.RunDay = value
			setDayAttributes(player, profiles[player].Data)
			return true
		elseif action == "Save" and player then
			return SaveService.SaveNow(player)
		elseif action == "Peek" and player then
			return if memoryStore then deepCopy(memoryStore[keyOf(player.UserId)]) else "datastore"
		elseif action == "Rejoin" and player then
			-- Like leave + join on this server: final save, forget the profile, load again from the store.
			onPlayerRemoving(player)
			player:SetAttribute("DataLoaded", nil)
			onPlayerAdded(player)
			return player:GetAttribute("DataLoaded")
		elseif action == "Reload" and player then
			-- Drops the live profile WITHOUT saving and loads the stored one (proves loading works).
			profiles[player] = nil
			player:SetAttribute("DataLoaded", nil)
			onPlayerAdded(player)
			return player:GetAttribute("DataLoaded")
		elseif action == "PokeLock" and player and memoryStore then
			-- Pretends another server holds this save right now.
			local record = memoryStore[keyOf(player.UserId)] or {}
			record.Session = { JobId = "other-server", Time = os.time() }
			memoryStore[keyOf(player.UserId)] = record
			return true
		elseif action == "Corrupt" and player and memoryStore then
			memoryStore[keyOf(player.UserId)] = { Data = value }
			return true
		end
		return nil
	end
	hook.Parent = ServerStorage
end

function SaveService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	noticeEvent = Instance.new("RemoteEvent")
	noticeEvent.Name = "SaveNotice" -- server -> client only; the server never listens to it
	noticeEvent.Parent = remotes
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
end

function SaveService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	local DayCycleService = service("DayCycleService")
	if DayCycleService then
		DayCycleService.NightEnded:Connect(onNightEnded)
	end
	local CrewService = service("CrewService")
	if CrewService then
		CrewService.CrewChanged:Connect(syncToLeader)
	end

	game:BindToClose(function()
		local running = 0
		for player, profile in profiles do
			running += 1
			task.spawn(function()
				collect(player, profile)
				writeRecord(player.UserId, profile.Data, true)
				running -= 1
			end)
		end
		local deadline = os.clock() + 25
		while running > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	-- Find out if DataStores work here (yields, so it runs after the connections above).
	local ok, err = pcall(function()
		local ds = DataStoreService:GetDataStore(Config.SAVE_STORE_NAME)
		ds:GetAsync("probe")
		dataStore = ds
	end)
	if not ok then
		if RunService:IsStudio() then
			warn(`[SaveService] DataStores not available in this Studio session ({err}); saves are kept in memory only`)
			memoryStore = {}
		else
			-- Live server: keep the DataStore and let every load/save retry.
			warn(`[SaveService] DataStore check failed: {err}`)
			dataStore = DataStoreService:GetDataStore(Config.SAVE_STORE_NAME)
		end
	end
	storeReady = true

	task.spawn(function()
		while true do
			task.wait(Config.SAVE_AUTOSAVE_SECONDS)
			for player, profile in profiles do
				task.spawn(function()
					collect(player, profile)
					writeRecord(player.UserId, profile.Data, false)
				end)
			end
		end
	end)
end

return SaveService
