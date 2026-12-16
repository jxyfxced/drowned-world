--!strict
-- Crafting bench tiers 1–2. Server decides every craft.
--
-- Recipes are Config.CRAFT_RECIPES. Tier 0 crafts by hand anywhere; tier 1 / 2 needs the player to stand
-- within Config.CRAFT_BENCH_REACH of a bench piece (RAFT_PIECES with BenchTier >= the recipe's tier) on the
-- raft they play on (RaftService.GetPlayRaft: crew raft, else own). Benches are raft pieces: craft the
-- Every raft core is a Supply Bench (SupplyBenchService): its tier = the campfire level while the fire burns, else 1.
-- Costs and outputs are InventoryService items ("Item_<Name>").
--
-- Client requests: ReplicatedStorage.Remotes.CraftRequest:FireServer("Craft", recipeName)
--   The server answers CraftRequest:FireClient(player, "Craft", ok, reasonOrRecipeName).
-- Player attribute "BenchTier" (0..2) = best bench in reach right now, refreshed by the server for the UI.
--
-- Server API:
--   CraftingService.GetBenchTier(player): number
--   CraftingService.Craft(player, recipeName): (boolean, string?)   -- same checks as a client request, minus cooldown
--   CraftingService.Crafted: RBXScriptSignal                         -- (player, recipeName, amount)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SupplyBenchService = require(script.Parent:WaitForChild("SupplyBenchService"))

type Recipe = { Name: string, Tier: number, RaftLevel: number?, Amount: number, Cost: { [string]: number } }

local CraftingService = {}

local requestEvent: RemoteEvent
local craftedEvent = Instance.new("BindableEvent")
CraftingService.Crafted = craftedEvent.Event -- (player, recipeName, amount) after every successful craft
local recipesByName: { [string]: Recipe } = {}
local lastRequest: { [Player]: number } = {}

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

function CraftingService.GetBenchTier(player: Player): number
	local root = getRoot(player)
	local raft = RaftService.GetPlayRaft(player)
	if not root or not raft then
		return 0
	end
	local best = 0
	for _, piece in raft:GetChildren() do
		local pieceType = piece:GetAttribute("PieceType")
		local info = if typeof(pieceType) == "string" then Config.RAFT_PIECES[pieceType] else nil
		local tier = info and (info :: any).BenchTier
		if pieceType == "Core" then
			tier = SupplyBenchService.FireTier(raft) -- the Supply Bench crafts up to the campfire's level while it burns
		end
		if typeof(tier) == "number" and tier > best and piece:IsA("BasePart") then
			if (piece.Position - root.Position).Magnitude <= Config.CRAFT_BENCH_REACH then
				best = tier
			end
		end
	end
	return best
end

function CraftingService.Craft(player: Player, recipeName: any): (boolean, string?)
	local recipe = if typeof(recipeName) == "string" then recipesByName[recipeName] else nil
	if not recipe then
		return false, "unknown recipe"
	end
	if player:GetAttribute("InLobby") == true then
		return false, "in lobby"
	end
	if not CanAct.Check(player) or not getRoot(player) then
		return false, "dead"
	end
	local isBoat = Config.BOATS[recipe.Name] ~= nil
	if isBoat and InventoryService.Get(player, recipe.Name) > 0 and player:GetAttribute(`BoatStolen_{recipe.Name}`) ~= true then
		return false, "you have one" -- one of each boat kind, unless it was stolen (BoatService, Config.BOAT_THEFT)
	end
	local benchTier = CraftingService.GetBenchTier(player)
	if recipe.Tier > 0 and benchTier < recipe.Tier then
		return false, if recipe.Tier == 1 then "go to the Supply Bench" else `campfire level {recipe.Tier} (keep it lit)`
	end
	if recipe.RaftLevel and recipe.RaftLevel > 1 then
		local r = RaftService.GetPlayRaft(player)
		local rLv = if r then (tonumber(r:GetAttribute("RaftLevel")) or 1) else 1
		if rLv < recipe.RaftLevel then
			return false, `need Raft Level {recipe.RaftLevel}`
		end
	end
	if recipe.Name == "SalvageSub" then
		local r = RaftService.GetPlayRaft(player)
		local parts = if r then (tonumber(r:GetAttribute("SubParts")) or 0) else 0
		if parts < 4 then
			return false, `need Sub parts ({parts}/4)`
		end
	end
	-- At a bench, the raft's Supply Chest pays what the bag can't (bag first).
	local chestRaft = if benchTier > 0 then RaftService.GetPlayRaft(player) else nil
	local function chestHas(item: string): number
		return if chestRaft then SupplyBenchService.Count(chestRaft, item) else 0
	end
	for item, n in recipe.Cost do
		if typeof(n) ~= "number" or n ~= n or n < 0 or n >= 1e6 then
			return false, "invalid cost"
		end
		if InventoryService.Get(player, item) + chestHas(item) < n then
			return false, `need {n} {item}`
		end
	end
	if InventoryService.Get(player, recipe.Name) + recipe.Amount > Config.INVENTORY_MAX_PER_ITEM then
		return false, "inventory full"
	end
	if not InventoryService.HasRoom(player, recipe.Name) then
		return false, "bag full" -- B-AI: a new kind needs a free bag slot (Config BAG_SLOTS)
	end
	-- Checked above and nothing yields in between, so every Remove succeeds.
	for item, n in recipe.Cost do
		local fromBag = math.min(n, InventoryService.Get(player, item))
		if fromBag > 0 then
			InventoryService.Remove(player, item, fromBag)
		end
		if n > fromBag and chestRaft then
			SupplyBenchService.Take(chestRaft, item, n - fromBag)
		end
	end
	InventoryService.Add(player, recipe.Name, recipe.Amount)
	if isBoat then
		player:SetAttribute(`BoatStolen_{recipe.Name}`, nil) -- made a new one: back to one of each
	end
	craftedEvent:Fire(player, recipe.Name, recipe.Amount)
	return true, recipe.Name
end

local function onRequest(player: Player, action: any, recipeName: any)
	if typeof(action) ~= "string" or action ~= "Craft" or typeof(recipeName) ~= "string" then
		return -- not a real action: ignore without a reply
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or not CanAct.Check(player) then
		return -- lobby, cutscene, down, or dead: hands off
	end
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < Config.CRAFT_REQUEST_COOLDOWN then
		requestEvent:FireClient(player, "Craft", false, "too fast")
		return
	end
	lastRequest[player] = now
	requestEvent:FireClient(player, "Craft", CraftingService.Craft(player, recipeName))
end

function CraftingService.Init()
	for _, entry in Config.CRAFT_RECIPES do
		local recipe = entry :: Recipe
		-- Item names are letters only (InventoryService); a bad name would take the cost and give nothing.
		if recipe.Name:match("^%a+$") and recipe.Amount >= 1 and recipe.Amount % 1 == 0 then
			recipesByName[recipe.Name] = recipe
		else
			warn(`[CraftingService] recipe "{recipe.Name}" skipped: name must be letters only, Amount a whole number >= 1`)
		end
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "CraftRequest"
	requestEvent.Parent = remotes
end

function CraftingService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
	while true do
		for _, player in Players:GetPlayers() do
			local tier = CraftingService.GetBenchTier(player)
			if player:GetAttribute("BenchTier") ~= tier then
				player:SetAttribute("BenchTier", tier)
			end
		end
		task.wait(Config.CRAFT_BENCH_SCAN_SECONDS)
	end
end

return CraftingService
