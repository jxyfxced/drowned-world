--!strict
-- Bottles between servers (ideas.md #15). Server decides everything.
--
-- Throw: a player picks one PRESET message (an index into Config.BOTTLE_MESSAGES; no free text, so no chat filter
-- or age check is needed), pays Config.BOTTLE_COST, cooldown BOTTLE_THROW_COOLDOWN. The bottle is signed only with
-- the sender crew's Act and day (Player attributes "Act" / "RunDay" from SaveService); no names, no user ids leave
-- this server. It goes into this server's pool and is published on MessagingService topic BOTTLE_TOPIC, where every
-- other server adds it to its own pool (a server ignores its own publishes).
-- Drift-in: every BOTTLE_SPAWN_INTERVAL s each raft rolls BOTTLE_SPAWN_CHANCE to get the oldest waiting bottle that
-- none of its players threw (DebrisService item "Bottle", Weight 0). With no player bottle waiting, it rolls
-- BOTTLE_OLD_CHANCE for an old pre-flood note (Config.BOTTLE_OLD_MESSAGES). A player bottle that drifts away
-- unread goes back into the pool.
-- Read: hooking the bottle (F) shows the note to the hooker and writes it in the ship's log. Not an inventory item.
-- Daily gift bottle (Config.DAILY_BOTTLE, kept idea 5): every dawn one gold glowing bottle per raft at sea; hooking it
-- gives its gift to the hooker and shows ("Read", "Gift", giftIndex, day).
-- Player attributes: BottlesThrown, BottlesFound (session counts).
--
-- Remotes.Bottle: client FireServer("Throw", index) -> ("Throw", ok, reason) with reason
--   "bad message" | "too soon" | "need <Item>" | "not loaded"; anything else is ignored (0.5 s spam guard).
-- Server -> client: ("Read", kind, index, act?, day?) with kind "Player" | "Old"; ("Thrown", index, cooldown).
--
-- Server API: BottleService.Throw(player, index) -> (boolean, string?), SpawnBottle(raft, entry?) -> BasePart?,
--   GetPoolSize() -> number, BottleRead signal (player, kind, index).

local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local DebrisService = require(script.Parent:WaitForChild("DebrisService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService"))

type Entry = {
	kind: string, -- "Player" | "Old" | "Gift" (the daily gift bottle: index = Config.DAILY_BOTTLE.Gifts)
	index: number,
	act: number?,
	day: number?,
	senderId: number?, -- only for bottles thrown on this server (never sent to other servers)
}

local BottleService = {}

local readEvent = Instance.new("BindableEvent")
BottleService.BottleRead = readEvent.Event

local bottleEvent: RemoteEvent
local pool: { Entry } = {}
local drifting: { [BasePart]: Entry } = {} -- bottle part -> its note
local driftRaft: { [BasePart]: Model } = {}
local lastThrow: { [Player]: number } = {}
local lastRequest: { [Player]: number } = {}
local rng = Random.new()

local function validIndex(value: any, list: { string }): number?
	if typeof(value) == "number" and value == math.floor(value) and value >= 1 and value <= #list then
		return value
	end
	return nil
end

local function cleanNumber(value: any, max: number): number?
	if typeof(value) == "number" and value == value and value >= 1 and value <= max then
		return math.floor(value)
	end
	return nil
end

local function addToPool(entry: Entry)
	table.insert(pool, entry)
	while #pool > Config.BOTTLE_POOL_MAX do
		table.remove(pool, 1)
	end
end

local function canAfford(player: Player): (boolean, string?)
	for item, amount in Config.BOTTLE_COST do
		if InventoryService.Get(player, item) < amount then
			return false, item
		end
	end
	return true, nil
end

function BottleService.Throw(player: Player, index: any): (boolean, string?)
	if not Config.BOTTLE_PLAYER_THROWS then
		return false, "off" -- brother A 2026-12-11: only story and tip bottles, no thrown ones
	end
	local i = validIndex(index, Config.BOTTLE_MESSAGES)
	if not i then
		return false, "bad message"
	end
	if player:GetAttribute("DataLoaded") == false then
		return false, "not loaded"
	end
	local now = os.clock()
	if now - (lastThrow[player] or -math.huge) < Config.BOTTLE_THROW_COOLDOWN then
		return false, "too soon"
	end
	local ok, missing = canAfford(player)
	if not ok then
		return false, `need {missing}`
	end
	for item, amount in Config.BOTTLE_COST do
		InventoryService.Remove(player, item, amount)
	end
	lastThrow[player] = now

	local act = cleanNumber(player:GetAttribute("Act"), 99)
	local day = cleanNumber(player:GetAttribute("RunDay"), 100000)
	addToPool({ kind = "Player", index = i, act = act, day = day, senderId = player.UserId })
	player:SetAttribute("BottlesThrown", ((player:GetAttribute("BottlesThrown") :: number?) or 0) + 1)
	ShipsLogService.AddEntry(player, `Threw a bottle into the sea: "{Config.BOTTLE_MESSAGES[i]}"`)

	-- Other servers: only numbers and this server's JobId (to skip our own echo). Never names or user ids.
	task.spawn(function()
		local sent, err = pcall(function()
			MessagingService:PublishAsync(Config.BOTTLE_TOPIC, { m = i, a = act, d = day, j = game.JobId })
		end)
		if not sent and not RunService:IsStudio() then
			warn("[BottleService] publish failed:", err)
		end
	end)
	return true, nil
end

local function onRemoteBottle(message: any)
	if not Config.BOTTLE_PLAYER_THROWS then
		return
	end
	local data = typeof(message) == "table" and message.Data
	if typeof(data) ~= "table" or data.j == game.JobId then
		return
	end
	local i = validIndex(data.m, Config.BOTTLE_MESSAGES)
	if not i then
		return
	end
	addToPool({ kind = "Player", index = i, act = cleanNumber(data.a, 99), day = cleanNumber(data.d, 100000) })
end

local function raftHasSender(raft: Model, senderId: number?): boolean
	if not senderId then
		return false
	end
	for _, player in Players:GetPlayers() do
		if player.UserId == senderId and RaftService.GetPlayRaft(player) == raft then
			return true
		end
	end
	return false
end

local function countOn(raft: Model): number
	local n = 0
	for part, r in driftRaft do
		if r == raft and part.Parent then
			n += 1
		end
	end
	return n
end

function BottleService.SpawnBottle(raft: Model, entry: Entry?): BasePart?
	if not raft.Parent or raft:GetAttribute("OriginX") == nil then
		return nil
	end
	local note: Entry = entry
		or { kind = "Old", index = rng:NextInteger(1, #Config.BOTTLE_OLD_MESSAGES) }
	local part = DebrisService.Spawn(raft, "Bottle")
	local cork = Instance.new("Part")
	cork.Name = "Cork"
	cork.Size = Vector3.new(0.45, 0.45, 0.4)
	cork.Color = Color3.fromRGB(160, 120, 80)
	cork.Material = Enum.Material.Wood
	cork.CanCollide = false
	cork.CanTouch = false
	cork.CanQuery = false
	cork.Massless = true
	cork.Anchored = false
	cork.CFrame = part.CFrame * CFrame.new(0, 0, part.Size.Z / 2) -- in the neck (+Z end of the bottle mesh)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part
	weld.Part1 = cork
	weld.Parent = cork
	cork.Parent = part
	part.Transparency = 0.25
	part:SetAttribute("BottleKind", note.kind) -- clients may show "old" vs "player" bottles differently
	drifting[part] = note
	driftRaft[part] = raft
	return part
end

-- The debris hook pulled in a bottle: show the note.
local function onBottleCaught(player: Player, _amount: number, part: BasePart): number
	local note = drifting[part]
	drifting[part] = nil
	driftRaft[part] = nil
	if not note then
		return 0
	end
	if note.kind == "Gift" then
		local gift = Config.DAILY_BOTTLE.Gifts[note.index]
		if not gift then
			return 0
		end
		InventoryService.Add(player, gift.Item, gift.Amount)
		bottleEvent:FireClient(player, "Read", "Gift", note.index, note.day)
		ShipsLogService.AddEntry(player, `Found the daily gift bottle: {gift.Amount} {gift.Item}.`)
		return 0
	end
	local text = if note.kind == "Old"
		then Config.BOTTLE_OLD_MESSAGES[note.index]
		else Config.BOTTLE_MESSAGES[note.index]
	if not text then
		return 0
	end
	bottleEvent:FireClient(player, "Read", note.kind, note.index, note.act, note.day)
	player:SetAttribute("BottlesFound", ((player:GetAttribute("BottlesFound") :: number?) or 0) + 1)
	local from = if note.kind == "Old"
		then "an old bottle from before the flood"
		else `a bottle from another raft (Act {note.act or "?"}, day {note.day or "?"})`
	ShipsLogService.AddEntry(player, `Found {from}: "{text}"`)
	readEvent:Fire(player, note.kind, note.index)
	return 0 -- not an inventory item
end

local function spawnTick()
	-- Player bottles that drifted away unread go back to the pool.
	for part, note in drifting do
		if not part.Parent then
			drifting[part] = nil
			driftRaft[part] = nil
			if note.kind == "Player" then
				addToPool(note)
			end
		end
	end
	for _, raft in workspace:WaitForChild("Rafts"):GetChildren() do
		if not raft:IsA("Model") or raft:GetAttribute("OriginX") == nil then
			continue
		end
		if countOn(raft) >= Config.BOTTLE_MAX_PER_RAFT then
			continue
		end
		local pick: number? = nil
		for i, note in pool do
			if not raftHasSender(raft, note.senderId) then
				pick = i
				break
			end
		end
		if pick then
			if rng:NextNumber() < Config.BOTTLE_SPAWN_CHANCE then
				BottleService.SpawnBottle(raft, table.remove(pool, pick))
			end
		elseif rng:NextNumber() < Config.BOTTLE_OLD_CHANCE then
			BottleService.SpawnBottle(raft, nil)
		end
	end
end

-- The daily gift bottle (Config.DAILY_BOTTLE): one for every raft somebody plays on, a little after dawn.
local function dailyGifts(day: number)
	local rafts: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InLobby") ~= true then
			local raft = RaftService.GetPlayRaft(player)
			if raft then
				rafts[raft] = true
			end
		end
	end
	for raft in rafts do
		local part = BottleService.SpawnBottle(raft, { kind = "Gift", index = rng:NextInteger(1, #Config.DAILY_BOTTLE.Gifts), day = day })
		if part then
			part:SetAttribute("BottleKind", "Gift")
			part.Color = Color3.fromRGB(255, 210, 90)
			require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mist")).Add(part, Color3.fromRGB(255, 220, 120), true)
		end
	end
end

function BottleService.GetPoolSize(): number
	return #pool
end

local function onRequest(player: Player, action: any, index: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < Config.BOTTLE_REQUEST_COOLDOWN then
		return
	end
	if action ~= "Throw" then
		return
	end
	lastRequest[player] = now
	local ok, reason = BottleService.Throw(player, index)
	bottleEvent:FireClient(player, "Throw", ok, reason)
	if ok then
		bottleEvent:FireClient(player, "Thrown", index, Config.BOTTLE_THROW_COOLDOWN)
	end
end

function BottleService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	bottleEvent = Instance.new("RemoteEvent")
	bottleEvent.Name = "Bottle"
	bottleEvent.Parent = remotes

	DebrisService.SetCatchHandler("Bottle", onBottleCaught)
end

-- Studio-only test hook: ServerStorage.BottleServiceDebug:Invoke("Spawn", player, kind?, index?) /
-- ("Pool") / ("Incoming", data) (pretend another server sent data) / ("ResetCooldown", player). Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "BottleServiceDebug"
	hook.OnInvoke = function(action: string, a: any, b: any, c: any): any
		if action == "Pool" then
			return #pool
		elseif action == "Incoming" then
			onRemoteBottle({ Data = a })
			return #pool
		end
		if typeof(a) ~= "Instance" or not a:IsA("Player") then
			return nil
		end
		if action == "Gift" then
			dailyGifts(1)
			return true
		end
		if action == "Spawn" then
			local raft = RaftService.GetPlayRaft(a)
			if not raft then
				return nil
			end
			local entry: Entry? = nil
			if b == "Player" then
				entry = { kind = "Player", index = c or 1, act = 2, day = 143 }
			end
			return BottleService.SpawnBottle(raft, entry)
		elseif action == "ResetCooldown" then
			lastThrow[a] = nil
			return true
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function BottleService.Start()
	bottleEvent.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastThrow[player] = nil
		lastRequest[player] = nil
	end)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(Config.BOTTLE_TOPIC, onRemoteBottle)
		end)
		if not ok and not RunService:IsStudio() then
			warn("[BottleService] subscribe failed (bottles stay on this server):", err)
		end
	end)
	if Config.DAILY_BOTTLE.Enabled then
		local DayCycleService = require(script.Parent:WaitForChild("DayCycleService")) :: any
		DayCycleService.NightEnded:Connect(function(day: number)
			task.delay(Config.DAILY_BOTTLE.DelaySeconds, dailyGifts, day)
		end)
	end
	while true do
		task.wait(Config.BOTTLE_SPAWN_INTERVAL)
		spawnTick()
	end
end

return BottleService
