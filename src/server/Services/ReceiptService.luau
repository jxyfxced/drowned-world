--!strict
-- Robux purchases (boss 2026-12-14: "self revive is with robux too and do both"). The ONE
-- MarketplaceService.ProcessReceipt of the game lives here: Roblox allows only one callback, so any later Developer
-- Product goes in HANDLERS below, never in a second ProcessReceipt.
--   Self-revive (Config.SELF_REVIVE_PRODUCT_ID, the "Revive" tile on the downed screen, Downed.client): stands you
--   up if you are still down. If you are not (the timer ran out or a crewmate got you up while the purchase window was
--   open) the revive can't be given and Robux can't be refunded from the game, so you get
--   Config.SELF_REVIVE_FALLBACK_COINS instead of nothing; either way the purchase is granted.
-- A receipt for a player who is not in this server waits (NotProcessedYet): Roblox sends it again when they join.
-- Public: none.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DownedService = require(script.Parent:WaitForChild("DownedService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local ReceiptService = {}

-- Receipts already granted in this server (Roblox may call twice for one purchase before it hears back).
local granted: { [string]: boolean } = {}

local function selfRevive(player: Player)
	if not DownedService.SelfRevive(player) then
		InventoryService.Add(player, "Coins", Config.SELF_REVIVE_FALLBACK_COINS)
	end
end

local HANDLERS: { [number]: (Player) -> () } = {}

function ReceiptService.Init() end

function ReceiptService.Start()
	if Config.SELF_REVIVE_PRODUCT_ID ~= 0 then
		HANDLERS[Config.SELF_REVIVE_PRODUCT_ID] = selfRevive
	end
	MarketplaceService.ProcessReceipt = function(receipt: any): Enum.ProductPurchaseDecision
		if granted[receipt.PurchaseId] then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local handler = HANDLERS[receipt.ProductId]
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		-- not here yet, or the save not loaded yet (fallback coins would be lost): Roblox asks again later
		if not (handler and player) or player:GetAttribute("DataLoaded") ~= true then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, err = pcall(handler, player)
		if not ok then
			warn("[Receipt] grant failed:", receipt.ProductId, err)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		granted[receipt.PurchaseId] = true
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return ReceiptService
