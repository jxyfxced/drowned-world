--!strict
-- Lifetime stats, daily quests, badges, codes and settings (A-AI 2026-12-09, lobby v2; design.md §4c).
-- Saved in SaveData.Progress (SaveService.GetProgress). Config QUESTS / QUESTS_PER_DAY / BADGES / CODES.
--
-- Stats (lifetime) and today's quest progress count the same things:
--   Fish     a fish caught (player attribute "Fish_<Fish>" going up, FishingService's logbook)
--   Nights   a night survived at sea (DayCycleService.NightEnded, players not on the Dock)
--   Monsters a mimic beaten (MimicService.MimicKilled)
--   Places   a new place your crew found (your raft's "PlacesFound" going up)
--   Shellback / BigSal / Iggy  a boss beaten by your crew (raft "Beat_Boss1" / "Beat_BigSal" / "Beat_Iggy")
--   Minutes  (lifetime only) a minute at sea, off the Dock; quiet: no push, the next push carries it
--   Day      (quests only) the highest run day today
-- Badges also read BestDay and Wins (SaveService attributes).
--
-- Remotes.Progress:
--   client -> server: ("Advent") = open today's calendar door | ("Claim", questId) | ("Code", text) | ("Setting", "Music"|"Sounds"|"HideButtons"|"FirstPerson"|"Scenes", on) |
--                     ("Setting", "StoryVoice", "F"|"M"|"N"|"") ("" = guess from the avatar; StoryVoiceService) | ("Hello")
--   server -> client: ("State", state) after any change; ("Badge", badgeId) when one is earned;
--                     ("Code", ok, pearlsOrReason); ("Advent", door, tickets) when a door opens
--   state = { Day, Quests = { {Id, Icon, Text, Goal, Pearls, Have, Claimed} }, Badges = { [id] = true },
--             Stats = {...}, Music, Sounds }
-- The server decides everything: a client only asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SaveService = require(script.Parent:WaitForChild("SaveService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local CrewService = require(script.Parent:WaitForChild("CrewService"))
local CraftingService = require(script.Parent:WaitForChild("CraftingService"))

local ProgressService = {}

type Progress = SaveService.Progress

local remote: RemoteEvent
local lastAsk: { [Player]: number } = {}
local fishSeen: { [Player]: { [string]: number } } = {}
local raftSeen: { [Player]: { raft: Model?, places: number, boss: { [string]: boolean }, saved: number, crew: boolean } } = {}

-- UTC day number: quests change at midnight UTC for everyone.
local function today(): number
	return math.floor(os.time() / 86400)
end

-- Today's quests: QUESTS_PER_DAY picks from the pool, the same in every server (seeded by the day).
local function questsOf(day: number): { any }
	local pool = table.clone(Config.QUESTS)
	local rng = Random.new(day * 7919)
	local out = {}
	while #out < Config.QUESTS_PER_DAY and #pool > 0 do
		local i = rng:NextInteger(1, #pool)
		local q = table.remove(pool, i)
		-- one quest per stat, so one catch never ticks two quests
		local dup = false
		for _, o in out do
			if o.Stat == q.Stat then
				dup = true
			end
		end
		if not dup then
			table.insert(out, q)
		end
	end
	return out
end

local function freshDay(pr: Progress)
	local d = today()
	if pr.QuestDay ~= d then
		pr.QuestDay = d
		table.clear(pr.Quest)
		table.clear(pr.Claimed)
	end
end

-- Christmas calendar: is December on (UTC), how many doors are opened this year, can the next one open today?
local function adventOf(pr: Progress): any
	local A = Config.ADVENT
	local now = os.date("!*t")
	if pr.AdventYear ~= now.year then
		pr.AdventYear, pr.AdventOpened, pr.AdventDay = now.year, 0, 0
	end
	local on = now.month == A.Month
	local ready = on and pr.AdventOpened < math.min(#A.Tickets, now.day) and pr.AdventDay ~= today()
	return { On = on, Opened = pr.AdventOpened, Ready = ready, Date = now.day }
end

local function stateOf(player: Player, pr: Progress): any
	freshDay(pr)
	local quests = {}
	for _, q in questsOf(pr.QuestDay) do
		table.insert(quests, {
			Id = q.Id,
			Icon = q.Icon,
			Text = q.Text,
			Goal = q.Goal,
			Pearls = q.Pearls,
			Have = math.min(pr.Quest[q.Stat] or 0, q.Goal),
			Claimed = pr.Claimed[q.Id] == true,
		})
	end
	local stats = table.clone(pr.Stats)
	stats.BestDay = tonumber(player:GetAttribute("BestDay")) or 0
	stats.Wins = tonumber(player:GetAttribute("Wins")) or 0
	stats.Pearls = tonumber(player:GetAttribute("Pearls")) or 0
	local nBadges = 0
	for _ in pr.Badges do
		nBadges += 1
	end
	stats.Badges = nBadges
	stats.Bosses = (pr.Stats.Shellback or 0) + (pr.Stats.BigSal or 0) + (pr.Stats.Iggy or 0) + (pr.Stats.BigLid or 0)
		+ (pr.Stats.Fin or 0) + (pr.Stats.Neon or 0) + (pr.Stats.BigYellow or 0) + (pr.Stats.Santa or 0)
	return {
		Day = pr.QuestDay,
		Quests = quests,
		Badges = table.clone(pr.Badges),
		Stats = stats,
		Music = pr.Music,
		Sounds = pr.Sounds,
		Advent = adventOf(pr),
	}
end

local function push(player: Player)
	local pr = SaveService.GetProgress(player)
	if pr and player.Parent == Players then
		local state = stateOf(player, pr)
		remote:FireClient(player, "State", state)
		local ready = 0
		for _, q in state.Quests do
			if q.Have >= q.Goal and not q.Claimed then
				ready += 1
			end
		end
		player:SetAttribute("QuestsReady", ready) -- the Quests button glows (LobbyHud)
		for _, k in { "Fish", "Monsters", "Nights", "Places" } do -- class level-up quests (JobLook.Quest) read these
			player:SetAttribute("Stat_" .. k, pr.Stats[k] or 0)
		end
	end
end

local function statValue(player: Player, pr: Progress, stat: string): number
	if stat == "BestDay" or stat == "Wins" then
		return tonumber(player:GetAttribute(stat)) or 0
	end
	return pr.Stats[stat] or 0
end

local function checkBadges(player: Player, pr: Progress): boolean
	local any = false
	for _, b in Config.BADGES do
		if not pr.Badges[b.Id] and statValue(player, pr, b.Stat) >= b.Goal then
			pr.Badges[b.Id] = true
			any = true
			remote:FireClient(player, "Badge", b.Id)
		end
	end
	return any
end

-- Count `n` of `stat` for the player: lifetime stats + today's quests, then badges.
function ProgressService.Add(player: Player, stat: string, n: number?)
	local pr = SaveService.GetProgress(player)
	if not pr then
		return
	end
	local amount = n or 1
	if amount <= 0 then
		return
	end
	freshDay(pr)
	if stat ~= "Day" then
		pr.Stats[stat] = (pr.Stats[stat] or 0) + amount
	end
	pr.Quest[stat] = (pr.Quest[stat] or 0) + amount
	checkBadges(player, pr)
	push(player)
end

local function setDay(player: Player, day: number)
	local pr = SaveService.GetProgress(player)
	if not pr then
		return
	end
	freshDay(pr)
	if day > (pr.Quest.Day or 0) then
		pr.Quest.Day = day
		push(player)
	end
	-- challenge badge "Lone Sailor": day 10 with nobody else in your crew
	if day >= 10 and (pr.Stats.Solo10 or 0) == 0 and #CrewService.GetMembers(player) <= 1 then
		ProgressService.Add(player, "Solo10", 1)
	end
end

local function okToAsk(player: Player): boolean
	local now = os.clock()
	if now - (lastAsk[player] or 0) < 0.4 then
		return false
	end
	lastAsk[player] = now
	return true
end

local function onRequest(player: Player, action: any, a: any, b: any)
	if typeof(action) ~= "string" or not okToAsk(player) then
		return
	end
	local pr = SaveService.GetProgress(player)
	if not pr then
		return
	end
	freshDay(pr)
	if action == "Hello" then
		push(player)
	elseif action == "Claim" and typeof(a) == "string" then
		-- Claim only on the Dock (the board is there), only a finished quest of today, only once.
		if player:GetAttribute("InLobby") ~= true then
			return
		end
		for _, q in questsOf(pr.QuestDay) do
			if q.Id == a and not pr.Claimed[q.Id] and (pr.Quest[q.Stat] or 0) >= q.Goal then
				pr.Claimed[q.Id] = true
				SaveService.AddPearls(player, q.Pearls)
				push(player)
				return
			end
		end
	elseif action == "Advent" then
		-- Open the next calendar door: December only, one a day, never more doors than today's date.
		local adv = adventOf(pr)
		if adv.Ready then
			pr.AdventOpened += 1
			pr.AdventDay = today()
			local tickets = Config.ADVENT.Tickets[pr.AdventOpened]
			SaveService.AddPearls(player, tickets)
			remote:FireClient(player, "Advent", pr.AdventOpened, tickets)
			push(player)
		end
	elseif action == "Code" and typeof(a) == "string" and #a <= 40 then
		local code = string.upper((string.gsub(a, "%s", "")))
		local pearls = Config.CODES[code]
		if not pearls then
			remote:FireClient(player, "Code", false, "Not a code")
		elseif pr.Codes[code] then
			remote:FireClient(player, "Code", false, "Used already")
		else
			pr.Codes[code] = true
			SaveService.AddPearls(player, pearls)
			remote:FireClient(player, "Code", true, pearls)
			push(player)
		end
	elseif action == "Setting" and (a == "Music" or a == "Sounds" or a == "HideButtons" or a == "FirstPerson" or a == "Scenes") and typeof(b) == "boolean" then
		if a == "Music" then
			pr.Music = b
		elseif a == "Sounds" then
			pr.Sounds = b
		elseif a == "FirstPerson" then
			pr.FirstPerson = b
		elseif a == "Scenes" then
			pr.Scenes = b
		else
			pr.HideButtons = b
		end
		player:SetAttribute("Set" .. a, b)
		push(player)
	elseif action == "Setting" and a == "StoryVoice" and (b == "F" or b == "M" or b == "N" or b == "") then
		pr.StoryVoice = b
		player:SetAttribute("SetStoryVoice", b) -- StoryVoiceService turns it into StoryVoice
	elseif action == "PinBadge" and typeof(a) == "string" then
		if a == "" then
			(pr :: any).PinnedBadge = ""
			player:SetAttribute("PinnedBadge", "")
			push(player)
		elseif pr.Badges[a] == true then
			(pr :: any).PinnedBadge = a
			player:SetAttribute("PinnedBadge", a)
			push(player)
		end
	end
end

-- Fish: the logbook attribute "Fish_<Fish>" goes up by one per catch. Values set while loading only seed.
local function onAttribute(player: Player, name: string)
	if string.sub(name, 1, 5) ~= "Fish_" then
		if name == "RunDay" and player:GetAttribute("InLobby") ~= true then
			setDay(player, tonumber(player:GetAttribute("RunDay")) or 0)
		elseif name == "BestDay" or name == "Wins" then
			local pr = SaveService.GetProgress(player)
			if pr and checkBadges(player, pr) then
				push(player)
			end
		end
		return
	end
	local seen = fishSeen[player]
	if not seen then
		return
	end
	local v = tonumber(player:GetAttribute(name)) or 0
	local before = seen[name]
	seen[name] = v
	if before ~= nil and player:GetAttribute("DataLoaded") == true and v > before then
		ProgressService.Add(player, "Fish", v - before)
	end
end

local function onPlayerAdded(player: Player)
	fishSeen[player] = {}
	for name, v in player:GetAttributes() do
		if string.sub(name, 1, 5) == "Fish_" then
			fishSeen[player][name] = tonumber(v) or 0
		end
	end
	player.AttributeChanged:Connect(function(name)
		onAttribute(player, name)
	end)
	local function loaded()
		if player:GetAttribute("DataLoaded") ~= true then
			return
		end
		-- the logbook is loaded by now: seed what's there so it isn't counted as new catches
		for name, v in player:GetAttributes() do
			if string.sub(name, 1, 5) == "Fish_" then
				fishSeen[player][name] = tonumber(v) or 0
			end
		end
		local pr = SaveService.GetProgress(player)
		if pr then
			player:SetAttribute("SetMusic", pr.Music)
			player:SetAttribute("SetSounds", pr.Sounds)
			player:SetAttribute("SetHideButtons", pr.HideButtons)
			player:SetAttribute("SetFirstPerson", pr.FirstPerson)
			player:SetAttribute("SetScenes", pr.Scenes) -- nil / true = on (Downed.client, CameraView.client)
			player:SetAttribute("SetStoryVoice", pr.StoryVoice)
			local pin = (pr :: any).PinnedBadge
			player:SetAttribute("PinnedBadge", if typeof(pin) == "string" and pr.Badges[pin] == true then pin else "")
			checkBadges(player, pr)
		end
		push(player)
	end
	player:GetAttributeChangedSignal("DataLoaded"):Connect(loaded)
	loaded()
end

-- Places and bosses are raft attributes: check each player's raft every 2 s; a rise counts for the crew on it.
local BOSS_STAT = { Beat_Boss1 = "Shellback", Beat_BigSal = "BigSal", Beat_Iggy = "Iggy", Beat_BigLid = "BigLid", Beat_Fin = "Fin", Beat_Neon = "Neon", Beat_BigYellow = "BigYellow", Beat_Santa = "Santa" }
local function savedOn(raft: Instance): number
	local n = 0
	for name, v in raft:GetAttributes() do
		if v == true and string.sub(name, 1, 6) == "Saved_" then
			n += 1
		end
	end
	return n
end
local function pollRafts()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InLobby") == true or player:GetAttribute("DataLoaded") ~= true then
			raftSeen[player] = nil
			continue
		end
		local ok, raft = pcall(RaftService.GetPlayRaft, player)
		if not ok or not raft then
			continue
		end
		local places = tonumber(raft:GetAttribute("PlacesFound")) or 0
		local seen = raftSeen[player]
		if not seen or seen.raft ~= raft then
			-- first look at this raft: what's already found doesn't count again
			local boss = {}
			for attr in BOSS_STAT do
				boss[attr] = raft:GetAttribute(attr) == true
			end
			raftSeen[player] = { raft = raft, places = places, boss = boss, saved = savedOn(raft), crew = false }
			continue
		end
		-- helpers rescued onto this raft (CampService sets Saved_<name>), and a first sail with a friend
		local saved = savedOn(raft)
		if saved > seen.saved then
			ProgressService.Add(player, "Rescues", saved - seen.saved)
			seen.saved = saved
		end
		if not seen.crew and #CrewService.GetMembers(player) >= 2 then
			seen.crew = true
			ProgressService.Add(player, "CrewSails", 1)
		end
		if places > seen.places then
			ProgressService.Add(player, "Places", places - seen.places)
			seen.places = places
		end
		for attr, stat in BOSS_STAT do
			if raft:GetAttribute(attr) == true and not seen.boss[attr] then
				seen.boss[attr] = true
				ProgressService.Add(player, stat, 1)
			end
		end
	end
end

function ProgressService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Progress"
	remote.Parent = remotes
end

function ProgressService.Start()
	remote.OnServerEvent:Connect(onRequest)
	CraftingService.Crafted:Connect(function(player: Player, _recipe: string, amount: number)
		ProgressService.Add(player, "Crafts", amount)
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastAsk[p] = nil
		fishSeen[p] = nil
		raftSeen[p] = nil
	end)
	local Mimic = require(script.Parent:WaitForChild("MimicService")) :: any
	if Mimic.MimicKilled then
		Mimic.MimicKilled:Connect(function(player: any)
			if typeof(player) == "Instance" and player:IsA("Player") then
				ProgressService.Add(player, "Monsters", 1)
			end
		end)
	end
	-- Time at sea (career page): one minute for each player in a run, saved with the rest.
	task.spawn(function()
		while true do
			task.wait(60)
			for _, p in Players:GetPlayers() do
				local pr = SaveService.GetProgress(p)
				if pr and p:GetAttribute("InLobby") ~= true and p:GetAttribute("DataLoaded") == true then
					pr.Stats.Minutes = (pr.Stats.Minutes or 0) + 1
				end
			end
		end
	end)
	local DayCycle = require(script.Parent:WaitForChild("DayCycleService")) :: any
	if DayCycle.NightEnded then
		DayCycle.NightEnded:Connect(function()
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("InLobby") ~= true and p:GetAttribute("DataLoaded") == true then
					ProgressService.Add(p, "Nights", 1)
				end
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(2)
			pollRafts()
		end
	end)
end

-- Studio only: playtest hook (ServerStorage.ProgressServiceDebug:Invoke("Add", player, stat, n) / ("State", player)).
if game:GetService("RunService"):IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "ProgressServiceDebug"
	hook.OnInvoke = function(action: string, player: Player, a: any, b: any): any
		if action == "Add" then
			ProgressService.Add(player, a, b)
		end
		local pr = SaveService.GetProgress(player)
		return if pr then stateOf(player, pr) else nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

return ProgressService
