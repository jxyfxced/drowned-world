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
--   InventoryService.Add(player, item, amount): number     -- returns how many were really added (cap)
--   InventoryService.Remove(player, item, amount): boolean -- all or nothing; false if not enough
--   InventoryService.GetAll(player): { [string]: number }  -- for SaveService
--   InventoryService.SetAll(player, items)                 -- for SaveService (load)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PREFIX = "Item_"

local InventoryService = {}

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

function InventoryService.Add(player: Player, item: string, amount: number): number
	if not isItemName(item) or not isCount(amount) then
		return 0
	end
	local have = InventoryService.Get(player, item)
	local new = math.min(have + amount, Config.INVENTORY_MAX_PER_ITEM)
	player:SetAttribute(PREFIX .. item, new)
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
	return true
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
	for name, value in items do
		if isItemName(name) and isCount(value) then
			player:SetAttribute(PREFIX .. name, math.min(value, Config.INVENTORY_MAX_PER_ITEM))
		end
	end
end

function InventoryService.Init() end

function InventoryService.Start() end

return InventoryService
