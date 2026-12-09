--!strict
-- Harbor saves (design.md §4): each player's run day, last harbor, items, fish logbook, raft layout, relic,
-- the run's random event (Player attributes "EventKind" / "EventDay", RandomEventService), ship's log,
-- pet, story progress ("StoryAct", so the intro plays once) and the starter objective step.
--
-- Every crew has its own day count: Player attributes "RunDay" (1..TOTAL_DAYS) and "Act". Each night the
-- server survives adds 1 to every crew's day (crewmates follow their leader's day). When a crew's day
-- reaches a multiple of ACT_LENGTH_DAYS the crew is at a harbor: every member is saved at once and gets
-- Remotes.SaveNotice:FireClient(player, "Harbor", day, nextAct). The run is also saved on leave, on server
-- close and every SAVE_AUTOSAVE_SECONDS, so nothing is lost mid-Act.
--
-- Storage: ProfileStore (src/server/Packages, Apache-2.0), one profile per player, key "u_<UserId>", with its
-- session lock: two servers never write the same save; if another server takes the save, this one kicks the
-- player with a "rejoin" message. A save found in the old store (Config.SAVE_OLD_STORE_NAME, the DataStore
-- version before ProfileStore) is copied in on the profile's first session. In Studio without DataStore access
-- ProfileStore keeps saves in memory (its mock store) and says so in the output.
--
-- Replicated state (read it on clients): Player attributes "RunDay", "Act", "LastHarborDay", "DataLoaded".
-- Remotes.SaveNotice is server -> client only: ("Loaded", isNewSave) and ("Harbor", day, nextAct).
--
-- Server API for other services:
--   SaveService.IsLoaded(player): boolean
--   SaveService.GetRunDay(player): number
--   SaveService.SaveNow(player): boolean          -- asks ProfileStore to save now; false if not loaded
--   SaveService.HarborReached: RBXScriptSignal    -- (player, day, nextAct)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ProfileStore = require(script.Parent.Parent:WaitForChild("Packages"):WaitForChild("ProfileStore")) :: any

local DATA_VERSION = 2
local MAX_LOG_TEXT = 120
local MAX_STORY_ACT = 6

export type LogEntry = { Day: number, Text: string }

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
	ShipsLog: { LogEntry },
	HasPet: boolean,
	StoryAct: number, -- 0 = intro not seen yet (StoryService)
	ObjectiveStep: number?, -- nil = never started (ObjectiveService works it out), 0 = finished
	Migrated: boolean?, -- old-store copy already checked
}

type Entry = {
	Data: SaveData,
	Leads: boolean, -- last known: does this player lead their crew (their raft is the crew raft)?
	Profile: any, -- the ProfileStore profile
	Closing: boolean, -- this server is ending the session itself (leave / rejoin test): no kick
}

local SaveService = {}

local harborEvent = Instance.new("BindableEvent")
SaveService.HarborReached = harborEvent.Event

local noticeEvent: RemoteEvent
local profiles: { [Player]: Entry } = {}
local loading: { [Player]: boolean } = {}
local store: any = nil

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
	return {
		Version = DATA_VERSION,
		RunDay = 1,
		LastHarborDay = 0,
		Items = {},
		Logbook = {},
		Raft = nil,
		Relic = nil,
		ShipsLog = {},
		HasPet = false,
		StoryAct = 0,
		ObjectiveStep = nil,
		Migrated = nil,
	}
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

local function cleanLog(src: any): { LogEntry }
	local out: { LogEntry } = {}
	if typeof(src) ~= "table" then
		return out
	end
	for _, e in ipairs(src) do
		if typeof(e) == "table" and isCount(e.Day) and e.Day >= 1 and typeof(e.Text) == "string" and e.Text ~= "" then
			table.insert(out, { Day = e.Day, Text = string.sub(e.Text, 1, MAX_LOG_TEXT) })
		end
	end
	while #out > Config.SHIPSLOG_MAX_ENTRIES do
		table.remove(out, 1)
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
	data.ShipsLog = cleanLog(raw.ShipsLog)
	data.HasPet = raw.HasPet == true
	if isCount(raw.StoryAct) then
		data.StoryAct = math.min(raw.StoryAct, MAX_STORY_ACT)
	elseif data.RunDay > 1 or data.LastHarborDay > 0 then
		data.StoryAct = 1 -- a save from before StoryAct was saved: the intro was already shown then
	end
	if isCount(raw.ObjectiveStep) then
		data.ObjectiveStep = raw.ObjectiveStep
	end
	data.Migrated = if raw.Migrated == true then true else nil
	return data
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- First session of a profile: copy a save from the pre-ProfileStore DataStore, if there is one.
local function oldSave(userId: number): any
	if ProfileStore.DataStoreState ~= "Access" then
		return nil
	end
	local ok, record = pcall(function()
		return DataStoreService:GetDataStore(Config.SAVE_OLD_STORE_NAME):GetAsync(keyOf(userId))
	end)
	if not ok then
		warn(`[SaveService] old save check failed for {userId}: {record}`)
		return nil
	end
	return if typeof(record) == "table" then record.Data else nil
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
local function collect(player: Player, profile: Entry)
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
	local Log = service("ShipsLogService")
	if Log then
		local ok, list = pcall(Log.GetEntries, player)
		-- Empty = the log may already be cleared for a leaving player: keep the last copy.
		if ok and typeof(list) == "table" and #list > 0 then
			data.ShipsLog = cleanLog(list)
		end
	end
	local Pet = service("PetService")
	if Pet then
		local ok, has = pcall(Pet.HasPet, player)
		if ok and has == true then
			data.HasPet = true -- a pet is never taken away in play; on leave PetService may remove it first
		end
	end
	local storyAct = player:GetAttribute("StoryAct")
	if isCount(storyAct) then
		data.StoryAct = math.min(storyAct :: number, MAX_STORY_ACT)
	end
	local step = player:GetAttribute("ObjectiveStep")
	if isCount(step) then
		data.ObjectiveStep = step :: number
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
	if data.StoryAct > 0 then
		player:SetAttribute("StoryAct", data.StoryAct) -- StoryService plays the intro only while this is below 1
	end
	if data.ObjectiveStep ~= nil then
		player:SetAttribute("ObjectiveStep", data.ObjectiveStep) -- ObjectiveService starts from it
	end
	local Log = service("ShipsLogService")
	if Log and Log.SetEntries then
		pcall(Log.SetEntries, player, data.ShipsLog)
	end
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
	local Pet = service("PetService")
	if data.HasPet and Pet and player.Parent then
		pcall(Pet.GivePet, player)
	end
end

local function onPlayerAdded(player: Player)
	if profiles[player] or loading[player] or player:GetAttribute("DataLoaded") ~= nil then
		return -- PlayerAdded and the Start() loop can both see a new player
	end
	loading[player] = true
	player:SetAttribute("DataLoaded", false)
	local profile = store:StartSessionAsync(keyOf(player.UserId), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	loading[player] = nil
	if not profile then
		if player.Parent == Players then
			-- Could not load: play on, but never save over the real data.
			warn(`[SaveService] could not load {player.UserId}; this session will not be saved`)
			setDayAttributes(player, newData())
		end
		return
	end
	if player.Parent ~= Players then
		profile:EndSession() -- left while loading
		return
	end
	profile:AddUserId(player.UserId) -- GDPR erasure requests find the save by UserId
	local isNew = profile.SessionLoadCount <= 1 and profile.Data.Migrated ~= true and (profile.Data.RunDay or 1) <= 1
	local raw = profile.Data
	if raw.Migrated ~= true then
		local old = oldSave(player.UserId)
		if old ~= nil then
			raw = old
			isNew = false
		end
	end
	local data = clean(raw)
	data.Migrated = true
	profile.Data = data -- Entry.Data and the profile share this table

	local entry: Entry = { Data = data, Leads = true, Profile = profile, Closing = false }
	profiles[player] = entry
	profile.OnSave:Connect(function()
		if profiles[player] == entry then
			collect(player, entry) -- copy the live game into the save right before ProfileStore writes it
		end
	end)
	profile.OnSessionEnd:Connect(function()
		if profiles[player] == entry then
			profiles[player] = nil
		end
		if not entry.Closing and player.Parent == Players then
			player:Kick("Your save was opened on another server. Please rejoin.")
		end
	end)
	apply(player, data)
	player:SetAttribute("DataLoaded", true)
	noticeEvent:FireClient(player, "Loaded", isNew)
end

local function onPlayerRemoving(player: Player)
	local entry = profiles[player]
	if not entry then
		return
	end
	collect(player, entry)
	profiles[player] = nil
	entry.Closing = true
	entry.Profile:EndSession() -- final save + releases the session lock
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

local function harbor(player: Player, profile: Entry, day: number)
	profile.Data.LastHarborDay = day
	setDayAttributes(player, profile.Data)
	local nextAct = actOf(day + 1)
	collect(player, profile)
	profile.Profile:Save()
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
	local entry = profiles[player]
	if not entry or not entry.Profile:IsActive() then
		return false
	end
	collect(player, entry)
	entry.Profile:Save()
	return true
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
			-- What the store holds now (a read without a session; mock store in Studio without API access).
			local stored = store:GetAsync(keyOf(player.UserId))
			return if stored then stored.Data else nil
		elseif action == "Rejoin" and player then
			-- Like leave + join on this server: final save + release, then a new session from the store.
			onPlayerRemoving(player)
			player:SetAttribute("DataLoaded", nil)
			onPlayerAdded(player)
			return player:GetAttribute("DataLoaded")
		elseif action == "Steal" and player then
			-- Pretends another server took this save: ends the session here (the player gets kicked).
			local entry = profiles[player]
			if entry then
				entry.Profile:EndSession()
				return true
			end
			return false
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
	ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Config.SAVE_AUTOSAVE_SECONDS)
	store = ProfileStore.New(Config.SAVE_PROFILE_STORE_NAME, newData())
	-- ProfileStore saves every session on server close by itself (its own BindToClose).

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
end

return SaveService
