--!strict
-- Each player's items (planks, plastic, scrap, ...). Server only: clients read them.
--
-- Items are Player attributes "Item_<Name>" (whole numbers, 0..INVENTORY_MAX_PER_ITEM), so the
-- client HUD can show them with GetAttribute / GetAttributeChangedSignal.
-- Per-player for now. TODO(brother): crew storage (design.md §4 saves "storage" per crew) can sit on
-- top of this later (a storage piece on the raft that crewmates deposit into).
--
-- Server API for other services:
--   InventoryService.Get(player, item): number
--   InventoryService.Add(player, item, amount): number     -- returns how many were really added (cap, bag full = 0)
--   InventoryService.Remove(player, item, amount): boolean -- all or nothing; false if not enough
--   InventoryService.GetAll(player): { [string]: number }  -- for SaveService
--   InventoryService.SetAll(player, items)                 -- for SaveService (load)
--   InventoryService.HasRoom(player, item): boolean        -- false = a new kind and every bag slot is used
--   InventoryService.Slots(player): number                 -- bag slots (Config.BAG_SLOTS, or the best backpack held)
--   InventoryService.BestPack(player): number              -- index in Config.BAG_PACKS of the best pack held, 0 = none
--   InventoryService.SetRouter(kind, fn(player, item, amount) -> number)  -- kind "Grab" | "HandFood" (see below)
--
-- Item sections (Config.ITEM_SECTIONS, ItemInfo.Section; brother A 2026-12-11). The server keeps every item in its one
-- section: "Hand" items (tools, weapons, the hotbar build stacks) stay Item_ attributes because the hotbar reads them,
-- but take no bag slot and can't be dropped or given from the bag; a cooked meal goes to the hand's Food slot
-- (router "HandFood", FoodService); a "Grab" thing never enters the bag: it goes to the sack / hands / your feet
-- (router "Grab", CarryService.Stash). Add returns what the router took.
--
-- Bag slots (B-AI, Config "Bag slots + backpacks"): one slot per kind of item; backpacks take no slot. Add refuses a
-- new kind when the bag is full (returns 0) and sets Player attributes "BagFull" (item) + "BagFullCount" for the
-- client toast; "BagSlots" / "BagUsed" are kept up to date for the Bag panel.
-- Client request: Remotes.BagRequest:FireServer("Drop", item) throws that whole stack away (server checks the
-- name, that you hold it, a cooldown; a pack can't be dropped). Reply ("Drop", ok, reasonOrItem).
-- Give (B-AI, Config GIVE_ITEM): Remotes.BagRequest:FireServer("Give", item) hands 1 of that item to the nearest
-- living crewmate (same CrewId) within GIVE_ITEM.Range studs. Server checks the name, that you hold it, not a
-- pack/worn gear, a crewmate close by, room in their bag, a cooldown. Reply ("Give", ok, reasonOrItem, toName);
-- the crewmate gets ("Got", item, fromName).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))

local PREFIX = "Item_"

local InventoryService = {}

local packIndex: { [string]: number } = {} -- pack item -> index in Config.BAG_PACKS
for i, pack in Config.BAG_PACKS do
	packIndex[pack.Item] = i
end
-- Weapons and armor are worn, not carried (docs/gear.md): like packs they take no slot and can't be thrown away.
local gear: { [string]: boolean } = {}
for _, list in { Config.GEAR_WEAPONS, Config.GEAR_ARMOR } :: { { any } } do
	for _, g in list do
		gear[g.Name] = true
	end
end
-- Coins (chests -> Hank's shop) and Air Tanks take no bag slot (like gear).
gear.Coins = true
gear.Medkit = true
gear.ScubaGear = true
gear.AirTank = true
gear.Slingshot = true -- kept like gear: no bag slot
gear.GullTraining = true
for name in (Config :: any).BAG_KEPT or {} do
	gear[name] = true
end
local routers: { [string]: (Player, string, number) -> number } = {}
-- A hotbar thing (tool, weapon, build stack): lives on the hotbar, not in a bag square.
local function onHotbar(item: string): boolean
	return ItemInfo.Section(item) == "Hand" and not (Config :: any).FOODS[item]
end
local requestEvent: RemoteEvent
local lastDrop: { [Player]: number } = {}
local lastGive: { [Player]: number } = {}

local function isItemName(item: any): boolean
	return typeof(item) == "string" and #item > 0 and #item <= 32 and item:match("^%a+$") ~= nil
end

local function isCount(n: any): boolean
	return typeof(n) == "number" and n == n and n % 1 == 0 and n > 0
end

function InventoryService.Get(player: Player, item: string): number
	local v = player:GetAttribute(PREFIX .. item)
	return if typeof(v) == "number" then v else 0
end

-- Kinds of item held that take a slot (packs don't).
local function used(player: Player): number
	local n = 0
	for name, value in player:GetAttributes() do
		if
			name:sub(1, #PREFIX) == PREFIX
			and typeof(value) == "number"
			and value > 0
			and not packIndex[name:sub(#PREFIX + 1)]
			and not gear[name:sub(#PREFIX + 1)]
			and ItemInfo.Section(name:sub(#PREFIX + 1)) ~= "Hand"
		then
			n += 1
		end
	end
	return n
end

function InventoryService.BestPack(player: Player): number
	local best = 0
	for item, i in packIndex do
		if i > best and InventoryService.Get(player, item) > 0 then
			best = i
		end
	end
	return best
end

-- Backpack slots grow with the level of your picked class (brother A 2026-12-10; Config.BACKPACK_LEVEL_SLOTS).
function InventoryService.Slots(player: Player): number
	local class = player:GetAttribute("Class")
	local level = if typeof(class) == "string" then player:GetAttribute("Job_" .. class) else nil
	local n = if typeof(level) == "number" and level >= 1 then Config.BACKPACK_LEVEL_SLOTS[math.min(level, #Config.BACKPACK_LEVEL_SLOTS)] else nil
	return math.max(n or Config.BAG_SLOTS, Config.BAG_SLOTS)
end

local function updateBag(player: Player)
	player:SetAttribute("BagSlots", InventoryService.Slots(player))
	player:SetAttribute("BagUsed", used(player))
end

function InventoryService.HasRoom(player: Player, item: string): boolean
	if not isItemName(item) then
		return false
	end
	return packIndex[item] ~= nil
		or gear[item] == true
		or ItemInfo.Section(item) == "Hand" -- on the hotbar: no bag slot
		or InventoryService.Get(player, item) > 0
		or used(player) < InventoryService.Slots(player)
end

function InventoryService.Add(player: Player, item: string, amount: number): number
	if not isItemName(item) or not isCount(amount) then
		return 0
	end
	local section = ItemInfo.Section(item)
	local grab = routers.Grab
	if section == "Grab" and grab then
		return grab(player, item, amount) -- carried, never in the bag
	end
	local handFood = routers.HandFood
	if section == "Hand" and (Config :: any).FOODS[item] and handFood then
		return handFood(player, item, amount) -- a cooked meal: the hand's Food slot
	end
	if not InventoryService.HasRoom(player, item) then
		player:SetAttribute("BagFull", item)
		player:SetAttribute("BagFullCount", ((player:GetAttribute("BagFullCount") :: number?) or 0) + 1)
		return 0
	end
	local have = InventoryService.Get(player, item)
	local new = math.min(have + amount, Config.INVENTORY_MAX_PER_ITEM)
	player:SetAttribute(PREFIX .. item, new)
	if have == 0 then
		updateBag(player)
	end
	return new - have
end

function InventoryService.Remove(player: Player, item: string, amount: number): boolean
	if not isItemName(item) or not isCount(amount) then
		return false
	end
	local have = InventoryService.Get(player, item)
	if have < amount then
		return false
	end
	player:SetAttribute(PREFIX .. item, have - amount)
	if have == amount then
		updateBag(player)
	end
	return true
end

function InventoryService.SetRouter(kind: string, fn: (Player, string, number) -> number)
	routers[kind] = fn
end

function InventoryService.GetAll(player: Player): { [string]: number }
	local items = {}
	for name, value in player:GetAttributes() do
		if name:sub(1, #PREFIX) == PREFIX and typeof(value) == "number" and value > 0 then
			items[name:sub(#PREFIX + 1)] = value
		end
	end
	return items
end

function InventoryService.SetAll(player: Player, items: { [string]: number })
	for name in InventoryService.GetAll(player) do
		player:SetAttribute(PREFIX .. name, nil)
	end
	local renamed = (Config :: any).ITEM_RENAMED or {}
	for name, value in items do
		if isItemName(name) and isCount(value) then
			local now = renamed[name] or name -- a cut item (the Water Cannon) comes back as its replacement
			local had = player:GetAttribute(PREFIX .. now)
			local sum = value + (if typeof(had) == "number" then had else 0)
			player:SetAttribute(PREFIX .. now, math.min(sum, Config.INVENTORY_MAX_PER_ITEM))
		end
	end
	updateBag(player) -- a loaded bag keeps everything, even over its slots (new kinds wait for room)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The nearest living crewmate within GIVE_ITEM.Range of the giver, or nil.
local function nearestCrewmate(player: Player): Player?
	local crewId = player:GetAttribute("CrewId")
	local root = rootOf(player)
	if typeof(crewId) ~= "string" or not root then
		return nil
	end
	local best: Player? = nil
	local bestDist = Config.GIVE_ITEM.Range
	for _, other in Players:GetPlayers() do
		local otherRoot = if other ~= player and other:GetAttribute("CrewId") == crewId then rootOf(other) else nil
		if otherRoot then
			local d = (otherRoot.Position - root.Position).Magnitude
			if d <= bestDist then
				best, bestDist = other, d
			end
		end
	end
	return best
end

local function onGive(player: Player, item: any)
	local now = os.clock()
	if now - (lastGive[player] or 0) < Config.GIVE_ITEM.Cooldown then
		requestEvent:FireClient(player, "Give", false, "too fast")
		return
	end
	lastGive[player] = now
	if not isItemName(item) or InventoryService.Get(player, item) <= 0 then
		requestEvent:FireClient(player, "Give", false, "not in your bag")
		return
	end
	if packIndex[item] or gear[item] or onHotbar(item) then
		requestEvent:FireClient(player, "Give", false, "you can't give that")
		return
	end
	local mate = nearestCrewmate(player)
	if not mate then
		requestEvent:FireClient(player, "Give", false, "no crewmate close by")
		return
	end
	if not InventoryService.HasRoom(mate, item) or InventoryService.Get(mate, item) >= Config.INVENTORY_MAX_PER_ITEM then
		requestEvent:FireClient(player, "Give", false, `{mate.DisplayName}'s bag is full`)
		return
	end
	if not InventoryService.Remove(player, item, 1) then
		return
	end
	if InventoryService.Add(mate, item, 1) < 1 then
		InventoryService.Add(player, item, 1) -- should not happen (checked above): give it back
		requestEvent:FireClient(player, "Give", false, `{mate.DisplayName}'s bag is full`)
		return
	end
	requestEvent:FireClient(player, "Give", true, item, mate.DisplayName)
	requestEvent:FireClient(mate, "Got", item, player.DisplayName)
end

local function onRequest(player: Player, action: any, item: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action == "Give" then
		onGive(player, item)
		return
	end
	if action ~= "Drop" then
		return -- not a real action: ignore without a reply
	end
	local now = os.clock()
	if now - (lastDrop[player] or 0) < Config.BAG_DROP_COOLDOWN then
		requestEvent:FireClient(player, "Drop", false, "too fast")
		return
	end
	lastDrop[player] = now
	if not isItemName(item) or InventoryService.Get(player, item) <= 0 then
		requestEvent:FireClient(player, "Drop", false, "not in your bag")
		return
	end
	-- Boss 2026-12-11: coins, medkits, tanks, scuba, slingshot, weapons and armor can be dropped too (BAG_NO_DROP stays)
	if packIndex[item] or ((Config :: any).BAG_NO_DROP or {})[item] or item == "MissingBoard" or onHotbar(item) then -- the board: one per base, place it instead
		requestEvent:FireClient(player, "Drop", false, "keep your pack")
		return
	end
	local amount = InventoryService.Get(player, item)
	if not InventoryService.Remove(player, item, amount) then
		return
	end
	-- Boss 2026-12-11 "usable or dropped": the stack lands on the ground by you, to pick up again (BAG_DROP_LOOSE).
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if (Config :: any).BAG_DROP_LOOSE and root and root:IsA("BasePart") then
		local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
		local RaftService = require(script.Parent:WaitForChild("RaftService")) :: any
		local at = root.Position + root.CFrame.LookVector * 3
		local ok = pcall(CarryService.Spawn, RaftService.GetPlayRaft(player), item, amount, at)
		if not ok then
			InventoryService.Add(player, item, amount) -- could not lay it down: back in the bag
			requestEvent:FireClient(player, "Drop", false, "not in your bag")
			return
		end
	end
	requestEvent:FireClient(player, "Drop", true, item)
end

function InventoryService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "BagRequest"
	requestEvent.Parent = remotes
end

function InventoryService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
	local function watch(player: Player)
		updateBag(player)
		player.AttributeChanged:Connect(function(attr: string)
			if attr == "Class" or attr:sub(1, 4) == "Job_" then
				updateBag(player) -- a new class or class level = a bigger backpack
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastDrop[player] = nil
		lastGive[player] = nil
	end)
end

return InventoryService
