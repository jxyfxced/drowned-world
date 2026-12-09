--!strict
-- The Supply Bench on every raft's core (brother A, 2026-12-09): a Supply Chest and a Campfire beside the bench.
--
-- Supply Chest: walk up, press "Put in" -> every crafting material in your bag (Config.SUPPLY_MATERIALS) goes into
--   the raft's chest. The chest is shared by the crew. Crafting at the bench (CraftingService) pays from your bag
--   first, then from the chest. Contents = raft attributes "Store_<Item>".
-- Campfire: keep it lit. Fuel (raft attribute "FireFuel", 0..FIRE_MAX_FUEL) burns down over time, faster at night.
--   "Add wood" takes 1 Plank (chest first, then bag). Everything you feed counts towards the next level
--   ("FireFed"); "FireLevel" 1..6 never goes down. The bench crafts recipes up to the fire's level while it burns;
--   when it is out, only level 1 recipes (CraftingService.GetBenchTier).
-- The server makes every decision: prompts are server ProximityPrompts, no RemoteEvents.
--
-- Server API:
--   SupplyBenchService.Count(raft, item): number
--   SupplyBenchService.Take(raft, item, n): boolean        -- all or nothing
--   SupplyBenchService.FireTier(raft): number               -- crafting level the core bench gives right now

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local SupplyBenchService = {}

local STORE = "Store_"
local lastUse: { [Player]: number } = {}
type Bench = { raft: Model, core: BasePart, fire: Fire, light: PointLight, flame: BasePart, board: TextLabel, prompts: { ProximityPrompt } }
local benches: { [Model]: Bench } = {}

local function isMaterial(item: string): boolean
	return table.find(Config.SUPPLY_MATERIALS, item) ~= nil
end

function SupplyBenchService.Count(raft: Model, item: string): number
	local v = raft:GetAttribute(STORE .. item)
	return if typeof(v) == "number" then v else 0
end

function SupplyBenchService.Take(raft: Model, item: string, n: number): boolean
	local have = SupplyBenchService.Count(raft, item)
	if n <= 0 or have < n then
		return false
	end
	raft:SetAttribute(STORE .. item, have - n)
	return true
end

local function levelFor(fed: number): number
	local level = 1
	for i, need in Config.FIRE_LEVEL_FED do
		if fed >= need then
			level = i
		end
	end
	return level
end

function SupplyBenchService.FireTier(raft: Model): number
	local fuel = raft:GetAttribute("FireFuel")
	local level = raft:GetAttribute("FireLevel")
	if typeof(fuel) == "number" and fuel > 0 and typeof(level) == "number" then
		return level
	end
	return 1
end

-- Older emoji only: Roblox fonts do not draw newer ones (wood log, knot) in a billboard.
local EMOJI: { [string]: string } = { Plank = "🟫", Plastic = "🧴", Scrap = "🔩", Rope = "➰" }

local function refreshBoard(bench: Bench)
	local raft = bench.raft
	local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
	local level = (raft:GetAttribute("FireLevel") :: number?) or 1
	local fed = (raft:GetAttribute("FireFed") :: number?) or 0
	local nextNeed = Config.FIRE_LEVEL_FED[level + 1]
	local bars = math.clamp(math.ceil(fuel / Config.FIRE_MAX_FUEL * 5), 0, 5)
	local fireLine = if fuel > 0
		then `🔥 Lv {level}  {string.rep("▮", bars)}{string.rep("▯", 5 - bars)}`
		else `🔥 Lv {level}  OUT! Add wood`
	if nextNeed then
		fireLine ..= `   ⬆ {math.max(0, math.ceil((nextNeed - fed) / Config.FIRE_FUEL_PER_PLANK))} 🟫`
	end
	local items = {}
	for _, item in Config.SUPPLY_MATERIALS do
		table.insert(items, `{EMOJI[item] or item} {SupplyBenchService.Count(raft, item)}`)
	end
	bench.board.Text = fireLine .. "\n" .. table.concat(items, "   ")
	local lit = fuel > 0
	bench.fire.Enabled = lit
	bench.light.Enabled = lit
	bench.fire.Size = 3 + level * 1.2
	bench.fire.Heat = 6 + level * 2
	bench.flame.Transparency = if lit then 0.2 else 1
end

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function prompt(parent: Instance, action: string, object: string): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = Config.SUPPLY_PROMPT_DISTANCE
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

local function canUse(player: Player, bench: Bench): boolean
	local now = os.clock()
	if now - (lastUse[player] or 0) < Config.SUPPLY_USE_COOLDOWN then
		return false
	end
	if RaftService.GetPlayRaft(player) ~= bench.raft then
		return false -- only your own crew's bench
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or (root.Position - bench.core.Position).Magnitude > Config.CRAFT_BENCH_REACH + 4 then
		return false
	end
	lastUse[player] = now
	return true
end

local function putIn(player: Player, bench: Bench)
	if not canUse(player, bench) then
		return
	end
	for _, item in Config.SUPPLY_MATERIALS do
		local n = InventoryService.Get(player, item)
		local room = Config.SUPPLY_CHEST_MAX - SupplyBenchService.Count(bench.raft, item)
		local move = math.min(n, room)
		if move > 0 and InventoryService.Remove(player, item, move) then
			bench.raft:SetAttribute(STORE .. item, SupplyBenchService.Count(bench.raft, item) + move)
		end
	end
	refreshBoard(bench)
end

local function addWood(player: Player, bench: Bench)
	if not canUse(player, bench) then
		return
	end
	local raft = bench.raft
	local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
	if fuel >= Config.FIRE_MAX_FUEL then
		return
	end
	local paid = SupplyBenchService.Take(raft, "Plank", 1) or InventoryService.Remove(player, "Plank", 1)
	if not paid then
		return
	end
	raft:SetAttribute("FireFuel", math.min(Config.FIRE_MAX_FUEL, fuel + Config.FIRE_FUEL_PER_PLANK))
	local fed = ((raft:GetAttribute("FireFed") :: number?) or 0) + Config.FIRE_FUEL_PER_PLANK
	raft:SetAttribute("FireFed", fed)
	raft:SetAttribute("FireLevel", math.max((raft:GetAttribute("FireLevel") :: number?) or 1, levelFor(fed)))
	refreshBoard(bench)
end

-- Builds the chest, fire pit and board on a new core piece; a new core = a new raft or a new run: reset.
local function setUp(raft: Model, core: BasePart)
	local old = benches[raft]
	if old then
		for _, pp in old.prompts do
			pp:Destroy()
		end
	end
	for _, item in Config.SUPPLY_MATERIALS do
		raft:SetAttribute(STORE .. item, 0)
	end
	raft:SetAttribute("FireFuel", Config.FIRE_START_FUEL)
	raft:SetAttribute("FireFed", 0)
	raft:SetAttribute("FireLevel", 1)

	local top = core.CFrame * CFrame.new(0, core.Size.Y / 2, 0)
	local cell = core.Size.X
	-- Supply Chest: a crate at the left back corner.
	local chest = part("SupplyChest", Vector3.new(3.4, 2.4, 2.4), top * CFrame.new(-cell * 0.32, 1.2, cell * 0.32), Color3.fromRGB(176, 112, 58), Enum.Material.WoodPlanks, core)
	chest.CanCollide = true
	part("ChestLid", Vector3.new(3.6, 0.5, 2.6), chest.CFrame * CFrame.new(0, 1.45, 0), Color3.fromRGB(120, 72, 36), Enum.Material.Wood, core)
	part("ChestBand", Vector3.new(3.7, 0.4, 2.65), chest.CFrame * CFrame.new(0, 0.3, 0), Color3.fromRGB(255, 196, 64), Enum.Material.SmoothPlastic, core)
	-- Campfire: a ring of stones with logs and a flame at the right back corner.
	local pitCf = top * CFrame.new(cell * 0.32, 0, cell * 0.32)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		part("FireStone", Vector3.new(1, 0.8, 1), pitCf * CFrame.new(math.cos(a) * 1.9, 0.4, math.sin(a) * 1.9), Color3.fromRGB(150, 150, 160), Enum.Material.Slate, core)
	end
	part("FireLog", Vector3.new(3, 0.6, 0.6), pitCf * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, math.rad(35), 0), Color3.fromRGB(110, 66, 34), Enum.Material.Wood, core)
	part("FireLog", Vector3.new(3, 0.6, 0.6), pitCf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(-40), 0), Color3.fromRGB(110, 66, 34), Enum.Material.Wood, core)
	local flame = part("FireCore", Vector3.new(1.2, 1.4, 1.2), pitCf * CFrame.new(0, 1.2, 0), Color3.fromRGB(255, 150, 40), Enum.Material.Neon, core)
	flame.Shape = Enum.PartType.Ball
	local fire = Instance.new("Fire")
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 80)
	light.Range = 24
	light.Brightness = 1.6
	light.Parent = flame
	-- Board over the bench: fire level + fuel, then the chest's materials.
	local gui = Instance.new("BillboardGui")
	gui.Name = "SupplyBoard"
	gui.Size = UDim2.fromOffset(260, 64)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 9, 0) -- above a player standing at the bench
	gui.MaxDistance = 60
	gui.Adornee = core
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(20, 40, 60)
	label.BackgroundTransparency = 0.3
	label.TextColor3 = Color3.fromRGB(255, 240, 200)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	gui.Parent = core

	local bench: Bench = { raft = raft, core = core, fire = fire, light = light, flame = flame, board = label, prompts = {} }
	local chestPrompt = prompt(chest, "Put in", "Supply Chest")
	chestPrompt.Triggered:Connect(function(player)
		putIn(player, bench)
	end)
	local firePrompt = prompt(flame, "Add wood", "Campfire")
	firePrompt.Triggered:Connect(function(player)
		addWood(player, bench)
	end)
	bench.prompts = { chestPrompt, firePrompt }
	benches[raft] = bench
	refreshBoard(bench)
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local function onChild(child: Instance)
		if child:IsA("BasePart") and child:GetAttribute("PieceType") == "Core" then
			task.defer(setUp, raft, child)
		end
	end
	raft.ChildAdded:Connect(onChild)
	for _, child in raft:GetChildren() do
		onChild(child)
	end
	raft.AncestryChanged:Connect(function()
		if not raft.Parent then
			benches[raft] = nil
		end
	end)
end

function SupplyBenchService.Init() end

function SupplyBenchService.Start()
	local rafts = workspace:WaitForChild("Rafts")
	rafts.ChildAdded:Connect(watchRaft)
	for _, raft in rafts:GetChildren() do
		watchRaft(raft)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
	local tick = Config.FIRE_TICK_SECONDS
	while true do
		task.wait(tick)
		local night = workspace:GetAttribute("IsNight") == true
		local burn = Config.FIRE_BURN_PER_SECOND * tick * (if night then Config.FIRE_NIGHT_BURN_MULT else 1)
		for raft, bench in benches do
			if not bench.core.Parent then
				benches[raft] = nil
				continue
			end
			local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
			if fuel > 0 then
				raft:SetAttribute("FireFuel", math.max(0, fuel - burn))
			end
			refreshBoard(bench)
		end
		-- Chest counts for the craft panel of players standing at their bench (display only).
		for _, player in Players:GetPlayers() do
			local raft = RaftService.GetPlayRaft(player)
			local bench = raft and benches[raft]
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local near = bench ~= nil and root ~= nil and root:IsA("BasePart") and (root.Position - bench.core.Position).Magnitude <= Config.CRAFT_BENCH_REACH
			for _, item in Config.SUPPLY_MATERIALS do
				local n = if near and raft then SupplyBenchService.Count(raft, item) else 0
				if player:GetAttribute("Chest_" .. item) ~= n then
					player:SetAttribute("Chest_" .. item, n)
				end
			end
		end
	end
end

return SupplyBenchService
