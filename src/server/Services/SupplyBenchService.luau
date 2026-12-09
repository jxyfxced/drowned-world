--!strict
-- The crew's stations (brother A, 2026-12-09, like the hits: workbench, shredder, campfire).
--   Core floor (cell 0,0): Workbench + Shredder.
--   Hearth floor (Config.RAFT_HEARTH_CELL, a fixed starter piece): the Campfire; later crafted stations go there too.
-- Workbench: prompt "Craft" opens the Craft panel (client only); CraftingService treats the core as the bench.
-- Shredder: prompt "Shred junk" turns every Junk in your bag into crafting materials (Config.SHRED_*) in the crew's
--   store (raft attributes "Store_<Item>"). Crafting at the bench pays from your bag first, then the store.
-- Campfire: keep it lit. Fuel ("FireFuel", 0..FIRE_MAX_FUEL) burns down, faster at night. "Add wood" takes 1 Plank
--   (store first, then bag). Everything fed counts towards the next level ("FireFed"); "FireLevel" 1..6 never goes
--   down. The bench crafts recipes up to the fire's level while it burns; when it is out, only level 1.
-- The server makes every decision: prompts are server ProximityPrompts; the client never sends a store or fire value.
--
-- Server API:
--   SupplyBenchService.Count(raft, item): number
--   SupplyBenchService.Take(raft, item, n): boolean        -- all or nothing
--   SupplyBenchService.FireTier(raft): number               -- crafting level the bench gives right now

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local SupplyBenchService = {}

local STORE = "Store_"
local rng = Random.new()
local lastUse: { [Player]: number } = {}
type Station = {
	raft: Model,
	core: BasePart?,
	hearth: BasePart?,
	storeBoard: TextLabel?,
	fireBoard: TextLabel?,
	fire: Fire?,
	light: PointLight?,
	flame: BasePart?,
	sparks: ParticleEmitter?,
}
local stations: { [Model]: Station } = {}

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

local function addToStore(raft: Model, item: string, n: number)
	raft:SetAttribute(STORE .. item, math.min(Config.SUPPLY_STORE_MAX, SupplyBenchService.Count(raft, item) + n))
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

local function refresh(st: Station)
	local raft = st.raft
	if st.storeBoard then
		local items = {}
		for _, item in Config.SUPPLY_MATERIALS do
			table.insert(items, `{EMOJI[item] or item} {SupplyBenchService.Count(raft, item)}`)
		end
		st.storeBoard.Text = table.concat(items, "   ")
	end
	if st.fireBoard and st.fire and st.light and st.flame then
		local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
		local level = (raft:GetAttribute("FireLevel") :: number?) or 1
		local fed = (raft:GetAttribute("FireFed") :: number?) or 0
		local nextNeed = Config.FIRE_LEVEL_FED[level + 1]
		local bars = math.clamp(math.ceil(fuel / Config.FIRE_MAX_FUEL * 5), 0, 5)
		local line = if fuel > 0 then `🔥 Lv {level}  {string.rep("▮", bars)}{string.rep("▯", 5 - bars)}` else `🔥 Lv {level}  OUT!`
		if nextNeed then
			line ..= `\n⬆ {math.max(0, math.ceil((nextNeed - fed) / Config.FIRE_FUEL_PER_PLANK))} 🟫`
		end
		st.fireBoard.Text = line
		local lit = fuel > 0
		st.fire.Enabled = lit
		st.light.Enabled = lit
		st.fire.Size = 3 + level * 1.2
		st.fire.Heat = 6 + level * 2
		st.flame.Transparency = if lit then 0.2 else 1
	end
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

-- Station looks (B-AI): swap a station's block parts for its Studio AI mesh (Config.STATION_MESHES). The blocks
-- stay (made invisible) because they hold the prompts, colliders, fire and boards. Loads once per station kind;
-- if the mesh does not load, the blocks stay visible.
local meshTemplates: { [string]: MeshPart | false } = {}
local function dress(key: string, base: CFrame, floor: BasePart)
	local look = Config.STATION_MESHES[key]
	if not look or look.Mesh == "" then
		return
	end
	task.spawn(function()
		if meshTemplates[key] == nil then
			local ok, result = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if ok and result then
				local t = result :: MeshPart
				if look.Texture ~= "" then
					t.TextureID = look.Texture
				end
				t.Anchored = true
				t.CanCollide = false
				t.CanTouch = false
				t.CanQuery = false
				meshTemplates[key] = t
			else
				warn("[SupplyBench] mesh for " .. key .. " did not load, keeping the blocks:", result)
				meshTemplates[key] = false
			end
		end
		local template = meshTemplates[key]
		if not template or not floor.Parent then
			return
		end
		local mesh = template:Clone()
		mesh.Name = key .. "Mesh"
		mesh.Size = look.Size
		local height = if look.Tilt ~= 0 then look.Size.Z else look.Size.Y
		mesh.CFrame = base
			* CFrame.new(0, height / 2 + look.Lift, 0)
			* CFrame.Angles(0, math.rad(look.Yaw), 0)
			* CFrame.Angles(math.rad(look.Tilt), 0, 0)
		mesh.Parent = floor
		for _, child in floor:GetChildren() do
			if child:IsA("BasePart") and table.find(look.Hide, child.Name) then
				child.Transparency = 1
			end
		end
	end)
end

local function prompt(parent: Instance, name: string, action: string, object: string): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = Config.SUPPLY_PROMPT_DISTANCE
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

local function board(adornee: BasePart, height: number, size: Vector2): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "StationBoard"
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 60
	gui.Adornee = adornee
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
	gui.Parent = adornee
	return label
end

-- The player stands near this station on their own crew's raft, and is not spamming.
local function canUse(player: Player, raft: Model, at: BasePart): boolean
	local now = os.clock()
	if now - (lastUse[player] or 0) < Config.SUPPLY_USE_COOLDOWN then
		return false
	end
	if RaftService.GetPlayRaft(player) ~= raft then
		return false
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or (root.Position - at.Position).Magnitude > Config.SUPPLY_PROMPT_DISTANCE + 4 then
		return false
	end
	lastUse[player] = now
	return true
end

local function pickShredOutput(): string
	local total = 0
	for _, w in Config.SHRED_OUTPUT do
		total += w
	end
	local roll = rng:NextNumber(0, total)
	for item, w in Config.SHRED_OUTPUT do
		roll -= w
		if roll <= 0 then
			return item
		end
	end
	return "Plank"
end

local function shred(player: Player, st: Station, body: BasePart)
	if not canUse(player, st.raft, body) then
		return
	end
	local junk = InventoryService.Get(player, "Junk")
	if junk <= 0 or not InventoryService.Remove(player, "Junk", junk) then
		return
	end
	for _ = 1, junk * Config.SHRED_PER_JUNK do
		addToStore(st.raft, pickShredOutput(), 1)
	end
	if st.sparks then
		st.sparks:Emit(math.min(40, 8 * junk))
	end
	refresh(st)
end

local function addWood(player: Player, st: Station, at: BasePart)
	if not canUse(player, st.raft, at) then
		return
	end
	local raft = st.raft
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
	refresh(st)
end

local function stationFor(raft: Model): Station
	local st = stations[raft]
	if not st then
		st = { raft = raft }
		stations[raft] = st
	end
	return st :: Station
end

-- Core floor: Workbench (left) + Shredder (right), along the back so the spawn spot in front stays free.
-- A new core = a new raft or a new run: the store and the fire start over.
local function setUpCore(raft: Model, core: BasePart)
	for _, item in Config.SUPPLY_MATERIALS do
		raft:SetAttribute(STORE .. item, 0)
	end
	raft:SetAttribute("FireFuel", Config.FIRE_START_FUEL)
	raft:SetAttribute("FireFed", 0)
	raft:SetAttribute("FireLevel", 1)
	local st = stationFor(raft)
	st.core = core

	local cell = core.Size.X
	local top = core.CFrame * CFrame.new(0, core.Size.Y / 2, -cell * 0.22)
	local wood = Color3.fromRGB(120, 78, 44)
	-- Workbench: a thick top on four legs, a saw and a hammer on it.
	local benchCf = top * CFrame.new(-cell * 0.22, 0, 0)
	local benchTop = part("Workbench", Vector3.new(4.6, 0.6, 2.6), benchCf * CFrame.new(0, 2.9, 0), Color3.fromRGB(176, 112, 58), Enum.Material.WoodPlanks, core)
	benchTop.CanCollide = true
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part("BenchLeg", Vector3.new(0.5, 2.6, 0.5), benchCf * CFrame.new(sx * 1.9, 1.3, sz * 0.95), wood, Enum.Material.Wood, core)
		end
	end
	part("Saw", Vector3.new(1.8, 0.1, 0.7), benchCf * CFrame.new(-0.8, 3.25, 0.2) * CFrame.Angles(0, math.rad(20), 0), Color3.fromRGB(210, 220, 230), Enum.Material.Metal, core)
	part("SawHandle", Vector3.new(0.5, 0.3, 0.5), benchCf * CFrame.new(0.2, 3.3, 0.55), Color3.fromRGB(220, 60, 50), Enum.Material.SmoothPlastic, core)
	part("Hammer", Vector3.new(0.3, 0.3, 1.4), benchCf * CFrame.new(1.2, 3.35, -0.2), wood, Enum.Material.Wood, core)
	part("HammerHead", Vector3.new(0.8, 0.4, 0.4), benchCf * CFrame.new(1.2, 3.4, -0.9), Color3.fromRGB(90, 95, 105), Enum.Material.Metal, core)
	-- The client opens the Craft panel when this prompt fires (CraftPanel.client.luau); the server has nothing to do.
	prompt(benchTop, "CraftPrompt", "Craft", "Workbench")
	dress("Workbench", benchCf, core)

	-- Shredder: a yellow box with a dark hopper on top, black stripes, a chute, sparks when it runs.
	local shredCf = top * CFrame.new(cell * 0.24, 0, 0)
	local body = part("Shredder", Vector3.new(3.2, 3, 3.2), shredCf * CFrame.new(0, 1.5, 0), Color3.fromRGB(222, 160, 34), Enum.Material.Metal, core)
	body.CanCollide = true
	part("ShredStripe", Vector3.new(3.3, 0.5, 3.3), shredCf * CFrame.new(0, 0.6, 0), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic, core)
	part("Hopper", Vector3.new(3.8, 0.8, 3.8), shredCf * CFrame.new(0, 3.4, 0), Color3.fromRGB(70, 75, 85), Enum.Material.DiamondPlate, core)
	part("HopperMouth", Vector3.new(2.6, 0.1, 2.6), shredCf * CFrame.new(0, 3.82, 0), Color3.fromRGB(15, 15, 18), Enum.Material.SmoothPlastic, core)
	part("Chute", Vector3.new(1.6, 0.3, 1.4), shredCf * CFrame.new(0, 1.2, 2.1) * CFrame.Angles(math.rad(-25), 0, 0), Color3.fromRGB(70, 75, 85), Enum.Material.Metal, core)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.4, 0.8)
	sparks.Speed = NumberRange.new(6, 12)
	sparks.SpreadAngle = Vector2.new(40, 40)
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), Color3.fromRGB(200, 130, 60))
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = body
	st.sparks = sparks
	st.storeBoard = board(body, 5.6, Vector2.new(220, 40))
	dress("Shredder", shredCf, core)
	local shredPrompt = prompt(body, "ShredPrompt", "Shred junk", "Shredder")
	shredPrompt.Triggered:Connect(function(player)
		shred(player, st, body)
	end)
	refresh(st)
end

-- Hearth floor: the Campfire in the middle (space around it for later crafted stations).
local function setUpHearth(raft: Model, hearth: BasePart)
	local st = stationFor(raft)
	st.hearth = hearth
	local pitCf = hearth.CFrame * CFrame.new(0, hearth.Size.Y / 2, 0)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		part("FireStone", Vector3.new(1.1, 0.9, 1.1), pitCf * CFrame.new(math.cos(a) * 2.3, 0.45, math.sin(a) * 2.3), Color3.fromRGB(150, 150, 160), Enum.Material.Slate, hearth)
	end
	for _, yaw in { 35, -40, 95 } do
		part("FireLog", Vector3.new(3.4, 0.7, 0.7), pitCf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(yaw), 0), Color3.fromRGB(110, 66, 34), Enum.Material.Wood, hearth)
	end
	local flame = part("FireCore", Vector3.new(1.4, 1.6, 1.4), pitCf * CFrame.new(0, 1.3, 0), Color3.fromRGB(255, 150, 40), Enum.Material.Neon, hearth)
	flame.Shape = Enum.PartType.Ball
	local fire = Instance.new("Fire")
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 80)
	light.Range = 26
	light.Brightness = 1.8
	light.Parent = flame
	-- A small stack of firewood beside the pit shows where the wood goes.
	for i = 0, 2 do
		part("Firewood", Vector3.new(2.4, 0.6, 0.6), pitCf * CFrame.new(-4, 0.3 + i * 0.55, 2.6 + (i % 2) * 0.3), Color3.fromRGB(150, 96, 52), Enum.Material.Wood, hearth)
	end
	st.flame, st.fire, st.light = flame, fire, light
	dress("Campfire", pitCf, hearth)
	st.fireBoard = board(flame, 5, Vector2.new(170, 64))
	local woodPrompt = prompt(flame, "FirePrompt", "Add wood", "Campfire")
	woodPrompt.Triggered:Connect(function(player)
		addWood(player, st, flame)
	end)
	refresh(st)
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local function onChild(child: Instance)
		if not child:IsA("BasePart") then
			return
		end
		local pieceType = child:GetAttribute("PieceType")
		if pieceType == "Core" then
			task.defer(setUpCore, raft, child)
		elseif pieceType == "Hearth" then
			task.defer(setUpHearth, raft, child)
		end
	end
	raft.ChildAdded:Connect(onChild)
	for _, child in raft:GetChildren() do
		onChild(child)
	end
	raft.AncestryChanged:Connect(function()
		if not raft.Parent then
			stations[raft] = nil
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
		for raft, st in stations do
			if not raft.Parent then
				stations[raft] = nil
				continue
			end
			local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
			if fuel > 0 and st.hearth and st.hearth.Parent then
				raft:SetAttribute("FireFuel", math.max(0, fuel - burn))
			end
			refresh(st)
		end
		-- Store counts for the Craft panel of players standing at their bench (display only).
		for _, player in Players:GetPlayers() do
			local raft = RaftService.GetPlayRaft(player)
			local st = raft and stations[raft]
			local core = st and st.core
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local near = core ~= nil and root ~= nil and root:IsA("BasePart") and (root.Position - core.Position).Magnitude <= Config.CRAFT_BENCH_REACH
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
