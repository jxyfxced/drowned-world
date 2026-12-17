--!strict
-- Saves (design.md §1, §4): EVERY SERVER IS A FRESH RUN. Joining a server starts you at day 1 on a starter raft
-- with empty pockets; the run (day, raft, items, random event, story chapter) lives only in this server.
-- ProfileStore keeps only what carries over between runs ("your treasures"): Pearls, best day reached, wins,
-- Fish Index (logbook), Ship's Log pages, pet, and whether the starter tutorial is done.
--
-- Every crew has its own day count: Player attributes "RunDay" (1..TOTAL_DAYS) and "Act". Each night the
-- server survives adds 1 to every crew's day (crewmates follow their leader's day) and pays every member
-- Pearls (PEARLS_PER_DAY × the dawn multiplier, SaveNotice "Dawn"). Every ACT_LENGTH_DAYS the crew is at a
-- harbor (SaveService.HarborReached; a safe stop, BossService starts the Act's boss). Beating the Act I boss
-- (BossService.BossBeaten, act 1) is a WIN: Wins +1, PEARLS_WIN_BONUS, and the captain picks KEEP GOING or
-- BACK TO DOCK (a new run at day 1 for the whole crew). Day TOTAL_DAYS = the Last City: PEARLS_ENDING_BONUS
-- and a new run. Leaving and rejoining the same server is handled by CrewService/RejoinService. Leaving a run alone
-- saves a snapshot that a quick comeback (Config.RESUME_SECONDS) can pick up: ResumeService.
--
-- Storage: ProfileStore (src/server/Packages, Apache-2.0), one profile per player, key "u_<UserId>", with its
-- session lock: two servers never write the same save; if another server takes the save, this one kicks the
-- player with a "rejoin" message. A save found in the old store (Config.SAVE_OLD_STORE_NAME) is copied in on
-- the profile's first session (only its treasures). In Studio without DataStore access ProfileStore keeps
-- saves in memory (its mock store) and says so in the output.
--
-- Replicated state (read it on clients): Player attributes "RunDay", "Act", "LastHarborDay", "DataLoaded",
-- "Pearls", "BestDay", "Wins".
-- Remotes.SaveNotice is server -> client only: ("Loaded", isNewSave), ("Harbor", day, nextAct),
--   ("Dawn", day, pearlsGained, multiplier), ("Win", day, pearlsGained, isCaptain), ("Ending", day, pearlsGained),
--   ("NewRun").
-- Remotes.RunChoice: client -> server ("Keep") | ("Dock"). The server only acts for a crew captain with an open
--   win choice (RUN_CHOICE_SECONDS after the win), with a cooldown; anything else is ignored.
--
-- Server API for other services:
--   SaveService.IsLoaded(player): boolean
--   SaveService.GetRunDay(player): number
--   SaveService.SaveNow(player): boolean          -- asks ProfileStore to save now; false if not loaded
--   SaveService.AddPearls(player, amount): number -- adds Pearls (saved), returns the new total
--   SaveService.EndRun(player): boolean           -- new run at day 1 for the player's whole crew (wipe-out etc.)
--   SaveService.GetResume / ClearResume(player), SetRun(player, day, harborDay) -- ResumeService (come back in time)
--   SaveService.HarborReached: RBXScriptSignal    -- (player, day, nextAct)
--   SaveService.RunReset: RBXScriptSignal         -- (leader, members) after a crew starts a new run

local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Cutscenes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cutscenes")) :: any
local ProfileStore = require(script.Parent.Parent:WaitForChild("Packages"):WaitForChild("ProfileStore")) :: any

local DATA_VERSION = 3 -- 3 = fresh run each server: only treasures are saved
local MAX_LOG_TEXT = 120

export type LogEntry = { Day: number, Text: string }

export type SaveData = {
	Version: number,
	Pearls: number,
	BestDay: number, -- highest day any run reached
	Wins: number, -- runs won (Act I boss beaten at day 100)
	Logbook: { [string]: number }, -- Fish Index
	ShipsLog: { LogEntry },
	HasPet: boolean,
	ObjectiveStep: number?, -- nil = never started (ObjectiveService works it out), 0 = finished
	Migrated: boolean?, -- old-store copy already checked
	Class: string?, -- crew job last picked on the Dock (Config.CLASSES Id); nil = Config.CLASS_DEFAULT
	Jobs: { [string]: number }, -- crew job Id -> level bought (1-3); JobsService (free jobs need no entry)
	FlagsBought: number, -- B-AI: how many Pearl flags (Config.RAFT_FLAG Designs with Price, in order) are owned
	Progress: Progress, -- lifetime stats, daily quests, badges, codes, settings (ProgressService)
	Resume: any?, -- the run you left alone, for Config.RESUME_SECONDS (ResumeService checks it before use)
}

export type Progress = {
	Stats: { [string]: number }, -- lifetime: Fish, Nights, Monsters, Places, Shellback, BigSal, Rescues, Crafts, Minutes ...
	QuestDay: number, -- UTC day number the quest progress below belongs to
	Quest: { [string]: number }, -- today's progress per stat
	Claimed: { [string]: boolean }, -- today's quests already claimed (Config.QUESTS Id)
	Badges: { [string]: boolean }, -- Config.BADGES Id -> earned
	Codes: { [string]: boolean }, -- Config.CODES used
	Music: boolean, -- settings
	Sounds: boolean,
	HideButtons: boolean, -- the side buttons are tucked away (UiTheme.HideTab)
	FirstPerson: boolean, -- camera setting: first person (false = third person, the default; CameraView.client)
	Scenes: boolean, -- "Scenes" setting: down / up moments seen from outside (true = the default; Downed.client)
	StoryVoice: string, -- the player's own pick for story words and voices: "F" | "M" | "N"; "" = guess from the avatar (StoryVoiceService)
	AdventYear: number, -- Christmas calendar (Config.ADVENT): the year of the doors below
	AdventOpened: number, -- doors opened that year
	AdventDay: number, -- UTC day number of the last door opened (one door a day)
	SeenFilm: boolean, -- watched the whole opening film once (StoryService: later runs get the 6 s "IntroShort")
	ChestDay: number, -- UTC day number the daily Diamond chest was last opened (DailyChestService); 0 = never
}

type Entry = {
	Data: SaveData,
	RunDay: number, -- this server's run only, never saved
	LastHarborDay: number,
	Leads: boolean, -- last known: does this player lead their crew?
	Profile: any, -- the ProfileStore profile
	Closing: boolean, -- this server is ending the session itself (leave / rejoin test): no kick
	ResumeTaken: boolean?, -- the leave snapshot was taken (TakeResume runs once, from whichever leave handler is first)
}

local SaveService = {}

local harborEvent = Instance.new("BindableEvent")
SaveService.HarborReached = harborEvent.Event
local resetEvent = Instance.new("BindableEvent")
SaveService.RunReset = resetEvent.Event

local noticeEvent: RemoteEvent
local choiceEvent: RemoteEvent
local winChoice: { [Player]: number } = {} -- captain -> os.clock() until which KEEP GOING / BACK TO DOCK is open
local lastChoice: { [Player]: number } = {}
local profiles: { [Player]: Entry } = {}
local loading: { [Player]: boolean } = {}
local store: any = nil

local function refreshFriendBonuses()
	local FB = Config.FRIEND_BONUS
	if not FB then
		return
	end
	local list = Players:GetPlayers()
	for _, p in list do
		local friends = 0
		for _, other in list do
			if other ~= p then
				local ok, isFriend = pcall(p.IsFriendsWith, p, other.UserId)
				if ok and isFriend then
					friends += 1
				end
			end
		end
		if p.Parent == Players then
			local mult = 1 + math.min(FB.MaxBonus, friends * FB.PerFriend)
			p:SetAttribute("FriendBonus", mult)
		end
	end
end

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
		Pearls = 0,
		BestDay = 0,
		Wins = 0,
		Logbook = {},
		ShipsLog = {},
		HasPet = false,
		ObjectiveStep = nil,
		Migrated = nil,
		Jobs = {},
		FlagsBought = 0,
		Progress = { Stats = {}, QuestDay = 0, Quest = {}, Claimed = {}, Badges = {}, Codes = {}, Music = true, Sounds = true, HideButtons = false, FirstPerson = false, Scenes = true, StoryVoice = "", AdventYear = 0, AdventOpened = 0, AdventDay = 0, SeenFilm = false, ChestDay = 0 },
	}
end

local function cleanFlags(src: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if typeof(src) == "table" then
		for k, v in src do
			if typeof(k) == "string" and v == true then
				out[k] = true
			end
		end
	end
	return out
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

-- Saved data can be old or broken: keep only what makes sense. Run fields of old saves (RunDay, Items, Raft,
-- Relic, EventKind, StoryAct) are dropped; an old RunDay still counts as the best day reached.
local function clean(raw: any): SaveData
	local data = newData()
	if typeof(raw) ~= "table" then
		return data
	end
	if isCount(raw.Pearls) then
		data.Pearls = raw.Pearls
	end
	if isCount(raw.Wins) then
		data.Wins = raw.Wins
	end
	local best = if isCount(raw.BestDay) then raw.BestDay else 0
	if isCount(raw.RunDay) then
		best = math.max(best, raw.RunDay)
	end
	data.BestDay = math.min(best, Config.TOTAL_DAYS)
	data.Logbook = cleanCounts(raw.Logbook)
	data.ShipsLog = cleanLog(raw.ShipsLog)
	data.HasPet = raw.HasPet == true
	if isCount(raw.ObjectiveStep) then
		data.ObjectiveStep = raw.ObjectiveStep
	end
	data.Migrated = if raw.Migrated == true then true else nil
	if typeof(raw.Resume) == "table" and isCount(raw.Resume.At) and os.time() - raw.Resume.At <= Config.RESUME_SECONDS then
		data.Resume = raw.Resume -- ResumeService checks every field before it uses one
	end
	data.Jobs = cleanCounts(raw.Jobs) -- JobsService clamps levels to the job's level count
	data.FlagsBought = if isCount(raw.FlagsBought) then raw.FlagsBought else 0 -- RaftService clamps it to the list
	for _, c in Config.CLASSES do
		if raw.Class == c.Id then
			data.Class = c.Id
		end
	end
	local pr = raw.Progress
	if typeof(pr) == "table" then
		data.Progress.Stats = cleanCounts(pr.Stats)
		data.Progress.QuestDay = if isCount(pr.QuestDay) then pr.QuestDay else 0
		data.Progress.Quest = cleanCounts(pr.Quest)
		data.Progress.Claimed = cleanFlags(pr.Claimed)
		data.Progress.Badges = cleanFlags(pr.Badges)
		data.Progress.Codes = cleanFlags(pr.Codes)
		data.Progress.Music = pr.Music ~= false
		data.Progress.Sounds = pr.Sounds ~= false
		data.Progress.HideButtons = pr.HideButtons == true
		data.Progress.FirstPerson = pr.FirstPerson == true
		data.Progress.Scenes = pr.Scenes ~= false
		data.Progress.StoryVoice = if pr.StoryVoice == "F" or pr.StoryVoice == "M" or pr.StoryVoice == "N" then pr.StoryVoice else ""
		data.Progress.AdventYear = if isCount(pr.AdventYear) then pr.AdventYear else 0
		data.Progress.AdventOpened = if isCount(pr.AdventOpened) then math.min(pr.AdventOpened, #Config.ADVENT.Tickets) else 0
		data.Progress.AdventDay = if isCount(pr.AdventDay) then pr.AdventDay else 0
		data.Progress.SeenFilm = pr.SeenFilm == true
		data.Progress.ChestDay = if isCount(pr.ChestDay) then pr.ChestDay else 0
	end
	return data
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- First session of a profile: copy a save from the pre-ProfileStore DataStore, if there is one.
-- Returns (old data or nil, checked): checked is false when the read failed, so the caller retries next join.
local function oldSave(userId: number): (any, boolean)
	if ProfileStore.DataStoreState ~= "Access" then
		return nil, true
	end
	local ok, record = pcall(function()
		return DataStoreService:GetDataStore(Config.SAVE_OLD_STORE_NAME):GetAsync(keyOf(userId))
	end)
	if not ok then
		warn(`[SaveService] old save check failed for {userId}: {record}`)
		return nil, false
	end
	return if typeof(record) == "table" then record.Data else nil, true
end

local function setDayAttributes(player: Player, entry: Entry)
	player:SetAttribute("RunDay", entry.RunDay)
	player:SetAttribute("Act", actOf(entry.RunDay))
	player:SetAttribute("LastHarborDay", entry.LastHarborDay)
end

local function refreshPasses(player: Player)
	local passes = (Config :: any).GAME_PASSES
	if not passes then
		return
	end
	for key, passId in passes do
		if typeof(passId) == "number" and passId > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
			end)
			if ok and owns then
				player:SetAttribute("Pass_" .. key, true)
			end
		end
	end
end

local function setTreasureAttributes(player: Player, data: SaveData)
	player:SetAttribute("Pearls", data.Pearls)
	player:SetAttribute("BestDay", data.BestDay)
	player:SetAttribute("Wins", data.Wins)
	player:SetAttribute("Class", data.Class or Config.CLASS_DEFAULT)
	player:SetAttribute("FlagsBought", data.FlagsBought)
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
	local Fishing = service("FishingService")
	if Fishing then
		local ok, book = pcall(Fishing.GetLogbook, player)
		if ok and typeof(book) == "table" then
			data.Logbook = book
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
	local step = player:GetAttribute("ObjectiveStep")
	if isCount(step) then
		data.ObjectiveStep = step :: number
	end
end

-- Puts the treasures on a joining player. The run itself starts fresh (day 1, starter raft, empty pockets).
local function apply(player: Player, entry: Entry)
	local data = entry.Data
	setDayAttributes(player, entry)
	setTreasureAttributes(player, data)
	if data.ObjectiveStep ~= nil then
		player:SetAttribute("ObjectiveStep", data.ObjectiveStep) -- ObjectiveService starts from it
	end
	local Log = service("ShipsLogService")
	if Log and Log.SetEntries then
		pcall(Log.SetEntries, player, data.ShipsLog)
	end
	local Fishing = service("FishingService")
	if Fishing then
		pcall(Fishing.SetLogbook, player, data.Logbook)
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
			player:SetAttribute("RunDay", 1)
			player:SetAttribute("Act", 1)
			player:SetAttribute("LastHarborDay", 0)
		end
		return
	end
	if player.Parent ~= Players then
		profile:EndSession() -- left while loading
		return
	end
	profile:AddUserId(player.UserId) -- GDPR erasure requests find the save by UserId
	local isNew = profile.SessionLoadCount <= 1 and profile.Data.Migrated ~= true
	local raw = profile.Data
	local migrated = true
	if raw.Migrated ~= true then
		local old, checked = oldSave(player.UserId)
		migrated = checked -- a failed read stays unmigrated so the old Pearls/Wins are copied next join
		if old ~= nil then
			raw = old
			isNew = false
		end
	end
	local data = clean(raw)
	data.Migrated = if migrated then true else nil
	profile.Data = data -- Entry.Data and the profile share this table

	local entry: Entry = { Data = data, RunDay = 1, LastHarborDay = 0, Leads = true, Profile = profile, Closing = false }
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
	apply(player, entry)
	task.spawn(refreshPasses, player)
	player:SetAttribute("DataLoaded", true)
	noticeEvent:FireClient(player, "Loaded", isNew)
end

-- Left a run alone (the server closes with you): keep a snapshot for a quick comeback (ResumeService).
-- Roblox does not promise an order for PlayerRemoving handlers, so every leave handler that clears what the snapshot
-- reads (SaveService, RaftService, CrewService) calls this first; it runs once per leave, whichever handler is first.
-- (Main.server also connects it, as before.)
function SaveService.TakeResume(player: Player)
	local entry = profiles[player]
	local Resume = service("ResumeService")
	if not entry or not Resume or entry.ResumeTaken then
		return
	end
	entry.ResumeTaken = true
	local ok, snap = pcall(Resume.Snapshot, player)
	if ok and snap then
		entry.Data.Resume = snap
	elseif not ok then
		warn("[SaveService] resume snapshot failed:", snap)
	end
end

local function onPlayerRemoving(player: Player)
	local entry = profiles[player]
	if not entry then
		return
	end
	SaveService.TakeResume(player) -- the run snapshot for a quick comeback, if no other leave handler took it yet
	collect(player, entry)
	profiles[player] = nil
	winChoice[player] = nil
	lastChoice[player] = nil
	entry.Closing = true
	entry.Profile:EndSession() -- final save + releases the session lock
end

-- A crewmate sails at their leader's day while in that crew (the day is never saved, so nothing is lost).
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
		profile.RunDay = leaderProfile.RunDay
		profile.LastHarborDay = leaderProfile.LastHarborDay
		setDayAttributes(player, profile)
	end
end

local function multiplierFor(day: number): number
	return math.clamp(math.floor(day / Config.PEARLS_MULT_EVERY_DAYS) + 1, 1, Config.PEARLS_MULT_MAX)
end

local function addPearls(player: Player, entry: Entry, amount: number): number
	if amount > 0 then
		local mult = if player:GetAttribute("Pass_DoublePearls") == true then 2 else 1
		entry.Data.Pearls += math.floor(amount) * mult
		player:SetAttribute("Pearls", entry.Data.Pearls)
	end
	return entry.Data.Pearls
end

-- Harbor: a safe stop. The run is not saved any more; the treasures are saved here anyway.
local function harbor(player: Player, profile: Entry, day: number)
	profile.LastHarborDay = day
	setDayAttributes(player, profile)
	local nextAct = actOf(day + 1)
	collect(player, profile)
	profile.Profile:Save()
	noticeEvent:FireClient(player, "Harbor", day, nextAct)
	harborEvent:Fire(player, day, nextAct)
end

-- A new run for the leader's whole crew: day 1, starter raft, empty pockets, full meters. Treasures stay.
local function resetCrew(leader: Player)
	local CrewService = service("CrewService")
	local crew = if CrewService then CrewService.GetCrewOf(leader) else nil
	local captain: Player = if crew then crew.Leader else leader
	local members: { Player } = if crew and #crew.Members > 0 then table.clone(crew.Members) else { leader }
	winChoice[captain] = nil
	local Recap = service("RecapService") -- the run recap card, before the day and raft go back to the start
	if Recap then
		pcall(Recap.Show, captain, members)
	end
	local Raft = service("RaftService")
	if Raft then
		pcall(Raft.ResetToStarter, captain)
	end
	local Inventory = service("InventoryService")
	for _, member in members do
		local entry = profiles[member]
		if entry then
			entry.RunDay = 1
			entry.LastHarborDay = 0
			setDayAttributes(member, entry)
		else
			member:SetAttribute("RunDay", 1)
			member:SetAttribute("Act", 1)
			member:SetAttribute("LastHarborDay", 0)
		end
		if Inventory then
			pcall(Inventory.SetAll, member, {})
		end
		member:SetAttribute("EventKind", nil) -- RandomEventService: a new run can have its event again
		member:SetAttribute("EventDay", nil)
		member:SetAttribute("Hunger", Config.MAX_HUNGER)
		member:SetAttribute("Thirst", Config.MAX_THIRST)
		local character = member.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = humanoid.MaxHealth
		end
		noticeEvent:FireClient(member, "NewRun")
	end
	resetEvent:Fire(captain, members)
end

-- One night survived: every crew's day goes up by 1 and every member gets their dawn Pearls.
local function onNightEnded()
	local CrewService = service("CrewService")
	local done: { [Player]: boolean } = {}
	local endings: { { leader: Player, members: { Player } } } = {}
	for player, profile in profiles do
		if done[player] then
			continue
		end
		if player:GetAttribute("InLobby") == true then
			done[player] = true -- still on the Dock: the voyage hasn't started
			continue
		end
		local crew = if CrewService then CrewService.GetCrewOf(player) else nil
		local leader: Player = if crew then crew.Leader else player
		local leaderProfile = profiles[leader] or profile
		local members: { Player } = if crew then crew.Members else { player }
		if leaderProfile.RunDay >= Config.TOTAL_DAYS then
			for _, member in members do
				done[member] = true -- already at the Last City: the new run starts in a moment
			end
			continue
		end
		local day = leaderProfile.RunDay + 1
		local mult = multiplierFor(day)
		local gained = Config.PEARLS_PER_DAY * mult
		local milestone = if Config.DAY_MILESTONES then Config.DAY_MILESTONES[day] else nil
		local Inv = if milestone then service("InventoryService") else nil
		local Raft = service("RaftService")
		if day >= 35 and Raft then
			local playRaft = Raft.GetPlayRaft(leader)
			if playRaft then
				pcall(Raft.GrantSubPart, playRaft, "SubCore", leader)
			end
		end
		for _, member in members do
			local p = profiles[member]
			if p and not done[member] then
				done[member] = true
				p.RunDay = day
				setDayAttributes(member, p)
				if day > p.Data.BestDay then
					p.Data.BestDay = day
					member:SetAttribute("BestDay", day)
				end
				local fb = tonumber(member:GetAttribute("FriendBonus")) or 1
				local memberPearls = if fb > 1 then math.max(gained, math.round(gained * fb)) else gained
				local shownPearls = if member:GetAttribute("Pass_DoublePearls") == true then memberPearls * 2 else memberPearls
				addPearls(member, p, memberPearls)
				noticeEvent:FireClient(member, "Dawn", day, shownPearls, mult)
				if milestone then
					if milestone.Pearls and milestone.Pearls > 0 then
						addPearls(member, p, milestone.Pearls)
					end
					if milestone.Coins and milestone.Coins > 0 and Inv then
						pcall(Inv.Add, member, "Coins", milestone.Coins)
					end
					noticeEvent:FireClient(member, "Milestone", day, milestone.Title, milestone.Sub)
				end
				if day >= Config.TOTAL_DAYS then
					addPearls(member, p, Config.PEARLS_ENDING_BONUS)
					p.Data.Wins += 1
					member:SetAttribute("Wins", p.Data.Wins)
					noticeEvent:FireClient(member, "Ending", day, Config.PEARLS_ENDING_BONUS)
					p.Profile:Save()
				elseif day % Config.ACT_LENGTH_DAYS == 0 then
					harbor(member, p, day)
				end
			end
		end
		if day >= Config.TOTAL_DAYS then
			table.insert(endings, { leader = leader, members = table.clone(members) })
		end
	end
	-- The Last City: that crew starts a new run after the ending card. Others in the server keep playing.
	-- TODO(brother): ending cutscene (Stage 2, story.md §4 Act V) before the reset.
	for _, ending in endings do
		task.delay(8, function()
			if ending.leader.Parent then
				resetCrew(ending.leader)
				return
			end
			-- The leader left during the ending card: reset through whoever leads the crew now, or the crew would sit
			-- at the last day forever (the dawn loop skips a crew whose leader is at TOTAL_DAYS).
			for _, member in ending.members do
				local entry = profiles[member]
				if member.Parent and entry and entry.RunDay >= Config.TOTAL_DAYS then
					resetCrew(member) -- resets the member's whole crew under its current leader
					return
				end
			end
		end)
	end
end

-- Act I boss beaten = the run is won ("YOU WIN! 100 DAYS"). Each fighter gets a win and the bonus; the
-- captain gets the KEEP GOING / BACK TO DOCK choice.
-- Only the day 100 boss (Config.BOSS_DAY100, Iggy Rex) wins the run; the mid-game Scoreboard does not.
local function onBossBeaten(_raft: Instance, _act: number, players: { Player }, bossId: string?)
	if bossId ~= Config.BOSS_DAY100 then
		return
	end
	local CrewService = service("CrewService")
	for _, member in players do
		local entry = profiles[member]
		if not entry or member.Parent == nil or entry.RunDay < Config.ACT_LENGTH_DAYS then
			continue
		end
		entry.Data.Wins += 1
		member:SetAttribute("Wins", entry.Data.Wins)
		addPearls(member, entry, Config.PEARLS_WIN_BONUS)
		entry.Profile:Save()
	end
	-- The card shows after the boss-win cutscene; the captain's choice opens with it.
	local def = (Config.BOSSES :: any)[bossId]
	local ok, length = pcall(Cutscenes.Length, if def and def.Win then def.Win else "BossWin1")
	task.delay(if ok and typeof(length) == "number" then length else 0, function()
		for _, member in players do
			local entry = profiles[member]
			if not entry or member.Parent == nil or entry.RunDay < Config.ACT_LENGTH_DAYS then
				continue
			end
			local crew = if CrewService then CrewService.GetCrewOf(member) else nil
			local isCaptain = crew == nil or crew.Leader == member
			if isCaptain then
				winChoice[member] = os.clock() + Config.RUN_CHOICE_SECONDS
			end
			noticeEvent:FireClient(member, "Win", entry.RunDay, Config.PEARLS_WIN_BONUS, isCaptain)
		end
	end)
end

-- Client: ("Keep") | ("Dock") after a win. Only the captain, only while the choice is open, with a cooldown.
local function onRunChoice(player: Player, choice: any)
	local now = os.clock()
	local last = lastChoice[player]
	if last and now - last < Config.RUN_CHOICE_COOLDOWN then
		return
	end
	lastChoice[player] = now
	if choice ~= "Keep" and choice ~= "Dock" then
		return
	end
	local openUntil = winChoice[player]
	if not openUntil or now > openUntil then
		return
	end
	winChoice[player] = nil
	local CrewService = service("CrewService")
	local crew = if CrewService then CrewService.GetCrewOf(player) else nil
	if crew and crew.Leader ~= player then
		return -- no longer the captain
	end
	-- A short cutscene for the whole crew either way (story.md "Then the stay or leave choice").
	local members: { Player } = if crew and #crew.Members > 0 then table.clone(crew.Members) else { player }
	local Cutscene = service("CutsceneService")
	local Story = service("StoryService")
	local anchor = if Story then Story.GetAnchor(player) else nil
	local id = if choice == "Dock" then "RunStay" else "RunLeave"
	local length = if Cutscene then Cutscene.Play(members, id, anchor) else nil
	if choice == "Dock" then
		-- Captain Lou tows you home: the run starts over and the crew stands on the Dock again.
		task.delay(if typeof(length) == "number" then length else 0, function()
			if player.Parent == nil then
				return
			end
			resetCrew(player)
			local Lobby = service("LobbyService")
			if Lobby then
				Lobby.ReturnToDock(members)
			end
		end)
	end
end

-- Crew job picked on the Dock (LobbyService checks it is a real Config.CLASSES Id). Saved with the profile.
function SaveService.SetClass(player: Player, id: string)
	local entry = profiles[player]
	if entry then
		entry.Data.Class = id
	end
	player:SetAttribute("Class", id)
end

-- The live crew-job levels table (JobsService changes it in place; saved with the profile). nil until loaded.
function SaveService.GetJobs(player: Player): { [string]: number }?
	local entry = profiles[player]
	return if entry then entry.Data.Jobs else nil
end

-- B-AI: Pearl flags owned (count, Config.RAFT_FLAG). nil until loaded. SetFlagsBought saves it + player attribute.
function SaveService.GetFlagsBought(player: Player): number?
	local entry = profiles[player]
	return if entry then entry.Data.FlagsBought else nil
end

function SaveService.SetFlagsBought(player: Player, count: number)
	local entry = profiles[player]
	if entry and isCount(count) then
		entry.Data.FlagsBought = count
		player:SetAttribute("FlagsBought", count)
	end
end

-- Take Pearls (Tickets) for a buy. false (nothing taken) if not loaded, a bad amount, or not enough.
function SaveService.SpendPearls(player: Player, amount: number): boolean
	local entry = profiles[player]
	if not entry or typeof(amount) ~= "number" or amount ~= amount or amount < 0 or amount == math.huge then
		return false
	end
	amount = math.floor(amount)
	if entry.Data.Pearls < amount then
		return false
	end
	entry.Data.Pearls -= amount
	player:SetAttribute("Pearls", entry.Data.Pearls)
	return true
end

-- The live progress table (ProgressService changes it in place; it is saved with the profile). nil until loaded.
function SaveService.GetProgress(player: Player): Progress?
	local entry = profiles[player]
	return if entry then entry.Data.Progress else nil
end

-- The run snapshot from the save (ResumeService), or nil.
function SaveService.GetResume(player: Player): any?
	local entry = profiles[player]
	return if entry then entry.Data.Resume else nil
end

function SaveService.ClearResume(player: Player)
	local entry = profiles[player]
	if entry then
		entry.Data.Resume = nil
	end
end

-- A resumed run (ResumeService): this player sails at that day again.
function SaveService.SetRun(player: Player, day: number, harborDay: number)
	local entry = profiles[player]
	if not entry or not isCount(day) or not isCount(harborDay) then
		return
	end
	entry.RunDay = math.clamp(day, 1, Config.TOTAL_DAYS)
	entry.LastHarborDay = math.min(harborDay, entry.RunDay)
	setDayAttributes(player, entry)
end

function SaveService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function SaveService.GetRunDay(player: Player): number
	local profile = profiles[player]
	return if profile then profile.RunDay else 1
end

function SaveService.AddPearls(player: Player, amount: number): number
	local entry = profiles[player]
	if not entry then
		return 0
	end
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return entry.Data.Pearls
	end
	return addPearls(player, entry, amount)
end

-- Wipe-out and similar: the player's crew starts again at day 1 (Pearls earned each dawn stay).
function SaveService.EndRun(player: Player): boolean
	if player.Parent == nil then
		return false
	end
	resetCrew(player)
	return true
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
			profiles[player].RunDay = value
			setDayAttributes(player, profiles[player])
			return true
		elseif action == "Win" and player then
			onBossBeaten(workspace, 1, { player })
			return player:GetAttribute("Pearls")
		elseif action == "Choice" and player then
			lastChoice[player] = nil
			onRunChoice(player, value)
			return player:GetAttribute("RunDay")
		elseif action == "EndRun" and player then
			return SaveService.EndRun(player)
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
	choiceEvent = Instance.new("RemoteEvent")
	choiceEvent.Name = "RunChoice" -- client -> server: ("Keep") | ("Dock") after a win
	choiceEvent.Parent = remotes
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
end

function SaveService.Start()
	ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Config.SAVE_AUTOSAVE_SECONDS)
	store = ProfileStore.New(Config.SAVE_PROFILE_STORE_NAME, newData())
	-- ProfileStore saves every session on server close by itself (its own BindToClose).

	Players.PlayerAdded:Connect(function(p: Player)
		task.spawn(onPlayerAdded, p)
		task.spawn(refreshFriendBonuses)
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		onPlayerRemoving(p)
		task.defer(refreshFriendBonuses)
	end)
	choiceEvent.OnServerEvent:Connect(onRunChoice)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	task.spawn(refreshFriendBonuses)

	local DayCycleService = service("DayCycleService")
	if DayCycleService then
		DayCycleService.NightEnded:Connect(onNightEnded)
	end
	local CrewService = service("CrewService")
	if CrewService then
		CrewService.CrewChanged:Connect(syncToLeader)
	end
	local BossService = service("BossService") -- requires SaveService itself; both modules are loaded by now
	if BossService and BossService.BossBeaten then
		BossService.BossBeaten:Connect(onBossBeaten)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		if not purchased then
			return
		end
		local passes = (Config :: any).GAME_PASSES
		if not passes then
			return
		end
		for key, id in passes do
			if id == passId then
				player:SetAttribute("Pass_" .. key, true)
			end
		end
	end)
end

return SaveService
