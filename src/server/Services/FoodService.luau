--!strict
-- Food in your hand and what each food heals (brother A 2026-12-11, the way the hits do it). Config.FOODS.
--  * Food that needs no cooking (raw fish, tomatoes, bird meat, coconuts, beans) is eaten off the ground with a tap
--    (CarryService) or hooked out of the sea (SurvivalService).
--  * Cooked food (Config.FOODS[item].Cooked: fish stew, grilled fish) is picked up into your hand instead: the Food
--    slot on the hotbar (never the backpack or the sack). Pick the slot, then click / the big button to eat one.
--  * A fish in the backpack can be moved into your hand too ("Hold"), then eaten the same way.
--  * Every food gives back some health (Heal) on top of the hunger it fills.
-- Player attributes (display): "HandFood" = the food on top of your hand (item name), "HandFoodCount" = how many.
-- Remotes.Food client -> server: ("Eat") eat the top one | ("Hold", fishName) move 1 fish from the bag into your hand
--   | ("Use", item) eat or drink 1 of a bag item (DRINK_ITEMS, FLOAT_FOOD_ITEMS, BAG_FOOD_HUNGER).
--   server -> client: ("Ate", item) | ("Held", item) | ("Full").
-- Server API: FoodService.Eat(player, item, hunger), FoodService.ToHand(player, item, hunger) -> boolean,
--   FoodService.HealOf(item) -> number, FoodService.HandHas(player, items) -> string?,
--   FoodService.TakeFromHand(player, items) -> string? (removes the top meal whose item is in `items`; dogs). Your hand empties when you go back to the Dock or leave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))

local FoodService = {}

type Meal = { item: string, eat: number }
local hands: { [Player]: { Meal } } = {}
local lastEat: { [Player]: number } = {}
local foodEvent: RemoteEvent? = nil

local function show(player: Player)
	local list = hands[player] or {}
	local top = list[#list]
	player:SetAttribute("HandFood", if top then top.item else nil)
	player:SetAttribute("HandFoodCount", if #list > 0 then #list else nil)
end

function FoodService.HealOf(item: string): number
	local f = Config.FOODS[item]
	if f then
		return f.Heal
	end
	if (Config.FISH_TYPES :: any)[item] then
		return Config.FOOD_RAW_FISH_HEAL
	end
	return 0
end

-- Eat it now: hunger plus its heal.
function FoodService.Eat(player: Player, item: string, hunger: number)
	SurvivalService.Eat(player, hunger)
	local heal = FoodService.HealOf(item)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and heal > 0 and hum.Health > 0 and player:GetAttribute("Downed") == nil then
		hum.Health = math.min(hum.MaxHealth, hum.Health + heal)
	end
end

-- Into your hand; false when your hand is full.
function FoodService.ToHand(player: Player, item: string, hunger: number): boolean
	local list = hands[player] or {}
	if #list >= Config.FOOD_HAND_MAX then
		if foodEvent then
			foodEvent:FireClient(player, "Full")
		end
		return false
	end
	table.insert(list, { item = item, eat = hunger })
	hands[player] = list
	show(player)
	if foodEvent then
		foodEvent:FireClient(player, "Held", item)
	end
	return true
end

-- The top meal in your hand whose item is one of `items`, or nil.
function FoodService.HandHas(player: Player, items: { string }): string?
	local list = hands[player] or {}
	for i = #list, 1, -1 do
		if table.find(items, list[i].item) then
			return list[i].item
		end
	end
	return nil
end

-- Take that meal out of your hand (not eaten: given away, e.g. to a stray dog); its item name, or nil.
function FoodService.TakeFromHand(player: Player, items: { string }): string?
	local list = hands[player] or {}
	for i = #list, 1, -1 do
		local item = list[i].item
		if table.find(items, item) then
			table.remove(list, i)
			show(player)
			return item
		end
	end
	return nil
end

local function clear(player: Player)
	hands[player] = nil
	show(player)
end

local function onRequest(player: Player, action: any, arg: any)
	local now = os.clock()
	if now - (lastEat[player] or 0) < Config.FOOD_EAT_COOLDOWN then
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or player:GetAttribute("Downed") ~= nil then
		return
	end
	if action == "Eat" then
		local list = hands[player]
		local meal = list and table.remove(list)
		if not meal then
			return
		end
		lastEat[player] = now
		show(player)
		FoodService.Eat(player, meal.item, meal.eat)
		if foodEvent then
			foodEvent:FireClient(player, "Ate", meal.item)
		end
	elseif action == "Hold" then
		local fish = if typeof(arg) == "string" then (Config.FISH_TYPES :: any)[arg] else nil
		if not fish then
			return
		end
		lastEat[player] = now
		if #(hands[player] or {}) >= Config.FOOD_HAND_MAX then
			if foodEvent then
				foodEvent:FireClient(player, "Full")
			end
			return
		end
		if InventoryService.Remove(player, arg, 1) then
			FoodService.ToHand(player, arg, fish.Food)
		end
	elseif action == "Use" then
		-- Eat or drink 1 straight from the backpack (boss 2026-12-11: "everything in bag need to be usable").
		if typeof(arg) ~= "string" then
			return
		end
		local C = Config :: any
		if arg == "Medkit" then
			-- Boss 2026-12-11: a Medkit can be used by hand too (it still saves you by itself when you would fall)
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			-- never while down: it would heal you but leave you lying there (DownedService owns getting up)
			if not humanoid or humanoid.Health <= 0 or player:GetAttribute("Downed") ~= nil then
				return
			end
			local goal = humanoid.MaxHealth * C.MEDKIT_HEAL_TO / 100
			if humanoid.Health >= humanoid.MaxHealth * (C.MEDKIT_USE_BELOW or 100) / 100 or humanoid.Health >= goal then
				if foodEvent then
					foodEvent:FireClient(player, "Healthy")
				end
				return
			end
			lastEat[player] = now
			if InventoryService.Remove(player, "Medkit", 1) then
				humanoid.Health = goal
				player:SetAttribute("MedkitUsed", ((player:GetAttribute("MedkitUsed") :: number?) or 0) + 1)
				require(script.Parent:WaitForChild("MedkitService")).ShowUse(player)
				if foodEvent then
					foodEvent:FireClient(player, "Ate", arg)
				end
			end
			return
		end
		local drink = C.DRINK_ITEMS[arg]
		local floatFood = C.FLOAT_FOOD_ITEMS[arg]
		local hunger = if floatFood then floatFood.Hunger else (C.BAG_FOOD_HUNGER or {})[arg]
		if not drink and typeof(hunger) ~= "number" then
			return
		end
		lastEat[player] = now
		if not InventoryService.Remove(player, arg, 1) then
			return
		end
		if drink then
			SurvivalService.Drink(player, drink.Thirst)
		else
			FoodService.Eat(player, arg, hunger)
		end
		if foodEvent then
			foodEvent:FireClient(player, "Ate", arg)
		end
	end
end

function FoodService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local ev = Instance.new("RemoteEvent")
	ev.Name = "Food"
	ev.Parent = remotes
	foodEvent = ev
	ev.OnServerEvent:Connect(onRequest)
end

function FoodService.Start()
	-- A cooked meal is a Hand item (Config.ITEM_SECTIONS): anything that gives one (a helper's extra bowl, a reward) puts
	-- it in your hand's Food slot, never in the backpack. Returns how many fit (the hand holds FOOD_HAND_MAX).
	InventoryService.SetRouter("HandFood", function(player: Player, item: string, amount: number): number
		local hunger = ((Config :: any).BAG_FOOD_HUNGER or {})[item] or 0
		local n = 0
		for _ = 1, amount do
			if not FoodService.ToHand(player, item, hunger) then
				break
			end
			n += 1
		end
		return n
	end)
	local function watch(player: Player)
		player:GetAttributeChangedSignal("InLobby"):Connect(function()
			if player:GetAttribute("InLobby") == true then
				clear(player) -- a new run starts with empty hands
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		hands[player] = nil
		lastEat[player] = nil
	end)
end

return FoodService
