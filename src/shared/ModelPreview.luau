--!strict
-- ModelPreview: renders crisp 3D ViewportFrame thumbnails of our actual built 3D models
-- (all 13 modular raft stations, 8 companions, Military Tank, boats, tools/weapons, raft addons, and charms)
-- framed with dark outlines (UIStroke) and clean coastal studio lighting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local StationModels = require(Shared:WaitForChild("StationModels"))

local ModelPreview = {}

local V = Vector3.new
local RGB = Color3.fromRGB
local INK = RGB(26, 22, 20)

local function p(parent: Instance, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cf
	part.Color = col
	part.Material = mat or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

-- Build 3D companion matching CompanionFollower.client.luau
local function buildCompanion(id: string): Model?
	local def: { [string]: any }? = nil
	for _, c in Config.COMPANIONS or {} do
		if c.Id == id then
			def = c
			break
		end
	end
	if not def then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = id
	local c: Color3 = def.Color
	local a: Color3 = def.Accent
	local s = def.Shape
	local BLACK = RGB(22, 24, 30)
	local WHITE = Color3.new(1, 1, 1)

	if s == "Crab" then
		p(m, V(1.3, 0.72, 1.0), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, sx in { -0.78, 0.78 } do
			p(m, V(0.45, 0.42, 0.58), CFrame.new(sx, 0.08, -0.45), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
		for _, sx in { -0.32, 0.32 } do
			p(m, V(0.14, 0.32, 0.14), CFrame.new(sx, 0.46, -0.22), c)
			p(m, V(0.2, 0.2, 0.2), CFrame.new(sx, 0.62, -0.26), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Turtle" then
		p(m, V(1.25, 0.78, 1.45), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		p(m, V(0.56, 0.48, 0.56), CFrame.new(0, 0.1, -0.82), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, sx in { -0.68, 0.68 } do
			p(m, V(0.55, 0.16, 0.42), CFrame.new(sx, -0.15, -0.25) * CFrame.Angles(0, math.rad(sx > 0 and -20 or 20), 0), a)
		end
		for _, sx in { -0.18, 0.18 } do
			p(m, V(0.14, 0.14, 0.14), CFrame.new(sx, 0.18, -1.05), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Bird" then
		p(m, V(1.0, 0.95, 1.35), CFrame.new(), c, Enum.Material.Fabric, Enum.PartType.Ball)
		p(m, V(0.42, 0.44, 0.92), CFrame.new(0, 0.05, -0.95), a)
		for _, sx in { -0.65, 0.65 } do
			p(m, V(0.22, 0.52, 0.95), CFrame.new(sx, 0.08, 0.05) * CFrame.Angles(0, 0, math.rad(sx > 0 and -24 or 24)), c, Enum.Material.Fabric)
		end
		for _, sx in { -0.24, 0.24 } do
			p(m, V(0.14, 0.14, 0.14), CFrame.new(sx, 0.25, -0.56), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Shark" then
		p(m, V(0.95, 0.85, 1.8), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		p(m, V(0.72, 0.42, 1.35), CFrame.new(0, -0.24, -0.05), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		p(m, V(0.16, 0.62, 0.52), CFrame.new(0, 0.52, 0.1), c, nil, Enum.PartType.Wedge)
		p(m, V(0.16, 0.68, 0.52), CFrame.new(0, 0.05, 1.02), c, nil, Enum.PartType.Wedge)
		for _, sx in { -0.34, 0.34 } do
			p(m, V(0.16, 0.16, 0.16), CFrame.new(sx, 0.12, -0.68), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Jelly" then
		local bell = p(m, V(1.15, 0.95, 1.15), CFrame.new(0, 0.22, 0), c, Enum.Material.Neon, Enum.PartType.Ball)
		bell.Transparency = 0.2
		for _, off in { V(-0.32, -0.45, -0.2), V(0.32, -0.45, -0.2), V(0, -0.52, 0.28) } do
			p(m, V(0.14, 0.85, 0.14), CFrame.new(off), a, Enum.Material.Neon)
		end
	elseif s == "Blorp" then
		p(m, V(1.1, 1.05, 1.1), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		p(m, V(1.18, 0.58, 1.16), CFrame.new(0, 0.28, 0.08), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, sx in { -0.28, 0.28 } do
			p(m, V(0.28, 0.28, 0.18), CFrame.new(sx, 0.08, -0.52), WHITE, Enum.Material.Neon, Enum.PartType.Ball)
			p(m, V(0.14, 0.14, 0.1), CFrame.new(sx, 0.08, -0.6), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Golem" then
		p(m, V(1.05, 1.15, 0.95), CFrame.new(), c, Enum.Material.Rock)
		p(m, V(0.42, 0.52, 0.42), CFrame.new(0, 0.78, 0), a, Enum.Material.Neon)
		for _, sx in { -0.68, 0.68 } do
			p(m, V(0.36, 0.72, 0.36), CFrame.new(sx, -0.05, 0), c, Enum.Material.Rock)
		end
		for _, sx in { -0.24, 0.24 } do
			p(m, V(0.2, 0.16, 0.12), CFrame.new(sx, 0.2, -0.48), a, Enum.Material.Neon)
		end
	else
		p(m, V(0.85, 0.48, 1.35), CFrame.new(0, -0.25, -0.1), c, Enum.Material.Neon, Enum.PartType.Ball)
		p(m, V(1.05, 1.05, 1.05), CFrame.new(0, 0.24, 0.18), RGB(64, 42, 38), Enum.Material.Rock, Enum.PartType.Ball)
		p(m, V(1.12, 0.22, 1.12), CFrame.new(0, 0.24, 0.18), a, Enum.Material.Neon, Enum.PartType.Cylinder)
		for _, sx in { -0.22, 0.22 } do
			p(m, V(0.16, 0.16, 0.16), CFrame.new(sx, 0.05, -0.72), a, Enum.Material.Neon, Enum.PartType.Ball)
		end
	end
	return m
end

-- Build 3D Deepwell Salvage Sub (prefers imported ReplicatedStorage.Assets.SalvageSub if present)
local function buildSalvageSub(): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local imported = (assets and assets:FindFirstChild("SalvageSub")) or ReplicatedStorage:FindFirstChild("SalvageSub")
	if imported and (imported:IsA("Model") or imported:IsA("BasePart")) then
		local clone = imported:Clone()
		local wrap = Instance.new("Model")
		wrap.Name = "SalvageSub"
		if clone:IsA("Model") then
			for _, d in clone:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CastShadow = true
				elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then
					d:Destroy()
				end
			end
			clone.Parent = wrap
		else
			local bp = clone :: BasePart
			bp.Anchored = true
			bp.CanCollide = false
			bp.CastShadow = true
			bp.Parent = wrap
		end
		return wrap
	end

	local m = Instance.new("Model")
	m.Name = "SalvageSub"
	local YELLOW = RGB(238, 192, 42)
	local DARK_YELLOW = RGB(196, 148, 24)
	local STEEL = RGB(66, 76, 88)
	local DARK_STEEL = RGB(38, 44, 52)
	local GLASS = RGB(130, 225, 255)
	local LAMP = RGB(255, 240, 195)

	-- Pressure hull cylinder + tapered stern + glass bow dome
	p(m, V(5.8, 2.3, 2.3), CFrame.new(0, 1.35, 0.2) * CFrame.Angles(0, math.rad(90), 0), YELLOW, Enum.Material.Metal, Enum.PartType.Cylinder)
	local dome = p(m, V(2.15, 2.15, 2.15), CFrame.new(0, 1.35, -2.7), GLASS, Enum.Material.Glass, Enum.PartType.Ball)
	dome.Transparency = 0.28
	p(m, V(1.6, 1.8, 1.8), CFrame.new(0, 1.35, 3.2) * CFrame.Angles(0, math.rad(90), 0), DARK_YELLOW, Enum.Material.Metal, Enum.PartType.Cylinder)
	-- Side ballast tanks + diving planes
	for _, sx in { -1.25, 1.25 } do
		p(m, V(0.55, 0.9, 4.4), CFrame.new(sx, 0.95, 0.3), STEEL, Enum.Material.Metal)
		p(m, V(0.85, 0.14, 0.95), CFrame.new(sx * 1.45, 1.35, -1.6), DARK_STEEL, Enum.Material.Metal)
		p(m, V(0.32, 0.32, 0.45), CFrame.new(sx * 0.72, 1.05, -3.4), LAMP, Enum.Material.Neon)
	end
	-- Conning tower / sail + periscope + stern fin
	p(m, V(1.15, 1.35, 2.1), CFrame.new(0, 2.75, -0.2), YELLOW, Enum.Material.Metal)
	p(m, V(1.22, 0.22, 2.2), CFrame.new(0, 3.45, -0.2), DARK_STEEL, Enum.Material.Metal)
	p(m, V(0.18, 0.85, 0.18), CFrame.new(0, 3.95, -0.5), STEEL, Enum.Material.Metal)
	p(m, V(0.18, 1.3, 1.1), CFrame.new(0, 1.75, 3.7), DARK_STEEL, Enum.Material.Metal)
	p(m, V(1.3, 1.3, 0.28), CFrame.new(0, 1.35, 4.15), DARK_STEEL, Enum.Material.Metal)
	return m
end

-- Build 3D models for boats, tools, weapons, raft addons, and charms:
-- Prefers real uploaded 3D Blender PBR MeshParts in ReplicatedStorage.HeldPbr / BoatPbr before any fallback!
local function buildGeneric3D(id: string): Model?
	local heldFolder = ReplicatedStorage:FindFirstChild("HeldPbr")
	local realHeld = heldFolder and heldFolder:FindFirstChild(id)
	if realHeld and realHeld:IsA("BasePart") then
		local wrap = Instance.new("Model")
		wrap.Name = id
		local clone = realHeld:Clone()
		clone.Anchored = true
		clone.CanCollide = false
		clone.CFrame = CFrame.Angles(0, math.rad(25), math.rad(-22))
		clone.Parent = wrap
		return wrap
	end
	local boatFolder = ReplicatedStorage:FindFirstChild("BoatPbr")
	local realBoat = boatFolder and boatFolder:FindFirstChild(id)
	if realBoat and realBoat:IsA("BasePart") then
		local wrap = Instance.new("Model")
		wrap.Name = id
		local clone = realBoat:Clone()
		clone.Anchored = true
		clone.CanCollide = false
		clone.CFrame = CFrame.Angles(0, math.rad(145), 0)
		clone.Parent = wrap
		return wrap
	end

	local m = Instance.new("Model")
	m.Name = id
	local WOOD = RGB(168, 118, 72)
	local WOOD_DARK = RGB(102, 66, 38)
	local STEEL = RGB(158, 168, 180)
	local DARK_STEEL = RGB(58, 64, 74)
	local GOLD = RGB(248, 202, 62)
	local CYAN = RGB(68, 212, 245)
	local RED = RGB(214, 58, 52)
	local GREEN = RGB(64, 192, 108)
	local ORANGE = RGB(244, 138, 48)

	if id == "SalvageSub" then
		return buildSalvageSub()
	elseif id == "Dinghy" then
		p(m, V(2.8, 0.7, 5.2), CFrame.new(0, 0.35, 0), RGB(218, 72, 58), Enum.Material.SmoothPlastic)
		p(m, V(2.2, 0.4, 3.8), CFrame.new(0, 0.55, 0), WOOD, Enum.Material.WoodPlanks)
		p(m, V(0.8, 1.1, 0.8), CFrame.new(0, 0.85, 2.5), DARK_STEEL, Enum.Material.Metal)
		return m
	elseif id == "JetSki" then
		p(m, V(1.8, 0.85, 4.4), CFrame.new(0, 0.42, 0), CYAN, Enum.Material.SmoothPlastic)
		p(m, V(1.1, 0.45, 2.0), CFrame.new(0, 0.95, 0.4), DARK_STEEL, Enum.Material.Fabric)
		p(m, V(1.6, 0.2, 0.2), CFrame.new(0, 1.35, -0.8), GOLD, Enum.Material.Metal)
		return m
	elseif id == "Airboat" then
		p(m, V(3.2, 0.65, 5.4), CFrame.new(0, 0.32, 0), RGB(62, 134, 88), Enum.Material.Metal)
		p(m, V(2.6, 2.4, 0.35), CFrame.new(0, 1.85, 2.2), DARK_STEEL, Enum.Material.Metal)
		p(m, V(0.35, 2.1, 2.1), CFrame.new(0, 1.85, 2.0) * CFrame.Angles(0, math.rad(90), 0), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
		return m
	elseif id == "Floor" or id == "Reinforced" or id == "UpperDeck" then
		local col = if id == "Reinforced" then DARK_STEEL else WOOD
		local mat = if id == "Reinforced" then Enum.Material.DiamondPlate else Enum.Material.WoodPlanks
		p(m, V(4.2, 0.45, 4.2), CFrame.new(0, 0, 0), col, mat)
		if id == "Reinforced" then
			for _, sx in { -1.9, 1.9 } do
				p(m, V(0.35, 0.5, 4.3), CFrame.new(sx, 0.04, 0), GOLD, Enum.Material.Metal)
			end
		elseif id == "UpperDeck" then
			for _, sx in { -1.8, 1.8 } do
				for _, sz in { -1.8, 1.8 } do
					p(m, V(0.38, 2.2, 0.38), CFrame.new(sx, -1.1, sz), WOOD_DARK, Enum.Material.Wood)
				end
			end
		end
		return m
	elseif id == "Wall" or id == "MetalWall" or id == "Palisade" or id == "Gate" then
		local col = if id == "MetalWall" then STEEL else WOOD
		local mat = if id == "MetalWall" then Enum.Material.DiamondPlate else Enum.Material.WoodPlanks
		p(m, V(4.2, 3.2, 0.55), CFrame.new(0, 1.6, 0), col, mat)
		if id == "Gate" then
			p(m, V(1.8, 2.5, 0.7), CFrame.new(0, 1.3, 0), WOOD_DARK, Enum.Material.Wood)
			p(m, V(0.35, 0.35, 0.85), CFrame.new(0.55, 1.3, 0), GOLD, Enum.Material.Metal, Enum.PartType.Ball)
		end
		return m
	elseif id == "Stairs" then
		for i = 0, 4 do
			p(m, V(2.8, 0.35, 0.9), CFrame.new(0, i * 0.55, -i * 0.7), WOOD, Enum.Material.WoodPlanks)
		end
		return m
	elseif id == "Torch" or id == "Lantern" or id == "FlareLauncher" then
		p(m, V(0.42, 2.8, 0.42), CFrame.new(0, 1.4, 0), if id == "Torch" then WOOD_DARK else DARK_STEEL, Enum.Material.Wood)
		p(m, V(0.95, 1.05, 0.95), CFrame.new(0, 3.0, 0), if id == "FlareLauncher" then RED else ORANGE, Enum.Material.Neon, Enum.PartType.Ball)
		return m
	elseif id == "Grill" or id == "PrepBench" or id == "RainCatcher" or id == "Planter" or id == "CrabTrap" or id == "Magnet" or id == "Lookout" or id == "DeckPump" or id == "Flagpole" then
		if id == "Grill" then
			p(m, V(2.2, 0.8, 2.2), CFrame.new(0, 1.3, 0), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
			p(m, V(1.6, 0.4, 1.6), CFrame.new(0, 1.75, 0), ORANGE, Enum.Material.Neon, Enum.PartType.Ball)
		elseif id == "RainCatcher" then
			p(m, V(2.4, 2.4, 2.4), CFrame.new(0, 1.2, 0), WOOD, Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
			p(m, V(2.1, 0.25, 2.1), CFrame.new(0, 2.35, 0), CYAN, Enum.Material.Neon, Enum.PartType.Cylinder)
		elseif id == "Planter" then
			p(m, V(3.0, 1.0, 2.2), CFrame.new(0, 0.5, 0), WOOD, Enum.Material.WoodPlanks)
			p(m, V(1.8, 1.2, 1.4), CFrame.new(0, 1.4, 0), GREEN, Enum.Material.Grass, Enum.PartType.Ball)
		elseif id == "Magnet" then
			p(m, V(2.4, 2.4, 0.7), CFrame.new(0, 1.2, 0), RED, Enum.Material.Metal)
			p(m, V(1.2, 1.5, 0.8), CFrame.new(0, 1.6, 0), DARK_STEEL, Enum.Material.Metal)
			p(m, V(0.55, 0.6, 0.72), CFrame.new(-0.9, 2.2, 0), STEEL, Enum.Material.Metal)
			p(m, V(0.55, 0.6, 0.72), CFrame.new(0.9, 2.2, 0), STEEL, Enum.Material.Metal)
		elseif id == "Lookout" then
			for _, sx in { -1.1, 1.1 } do
				for _, sz in { -1.1, 1.1 } do
					p(m, V(0.32, 4.4, 0.32), CFrame.new(sx, 2.2, sz), WOOD_DARK, Enum.Material.Wood)
				end
			end
			p(m, V(3.0, 0.4, 3.0), CFrame.new(0, 4.4, 0), WOOD, Enum.Material.WoodPlanks)
		elseif id == "DeckPump" then
			p(m, V(2.2, 1.6, 1.8), CFrame.new(0, 0.8, 0), RED, Enum.Material.Metal)
			p(m, V(0.5, 0.5, 2.2), CFrame.new(0, 1.7, -1.0), CYAN, Enum.Material.Metal)
		elseif id == "Flagpole" then
			p(m, V(0.28, 4.8, 0.28), CFrame.new(0, 2.4, 0), STEEL, Enum.Material.Metal)
			p(m, V(2.2, 1.3, 0.14), CFrame.new(1.1, 4.0, 0), GOLD, Enum.Material.Fabric)
		else
			p(m, V(2.8, 1.4, 2.0), CFrame.new(0, 0.7, 0), WOOD, Enum.Material.WoodPlanks)
			p(m, V(2.2, 0.4, 1.5), CFrame.new(0, 1.55, 0), ORANGE, Enum.Material.SmoothPlastic)
		end
		return m
	elseif id == "Net" or id == "Crowbar" or id == "Axe" or id == "FishingRod" or id == "Spear" or id == "Machete" or id == "SalsWrench" or id == "BoatHook" then
		-- Angled 3D hand tool silhouette
		local tilt = CFrame.Angles(0, 0, math.rad(-32))
		p(m, V(0.28, 3.4, 0.28), tilt, if id == "Crowbar" or id == "SalsWrench" then RED else WOOD, Enum.Material.Wood)
		if id == "Net" then
			p(m, V(1.6, 1.4, 0.22), tilt * CFrame.new(0, 2.0, 0), CYAN, Enum.Material.Fabric)
			p(m, V(1.8, 0.2, 0.28), tilt * CFrame.new(0, 1.35, 0), STEEL, Enum.Material.Metal)
		elseif id == "Crowbar" or id == "SalsWrench" then
			p(m, V(1.0, 0.32, 0.32), tilt * CFrame.new(0.4, 1.65, 0), STEEL, Enum.Material.Metal)
		elseif id == "Axe" or id == "Machete" then
			p(m, V(1.25, 0.95, 0.2), tilt * CFrame.new(0.55, 1.35, 0), STEEL, Enum.Material.Metal)
		elseif id == "Spear" then
			p(m, V(0.55, 1.15, 0.22), tilt * CFrame.new(0, 2.0, 0), STEEL, Enum.Material.Metal, Enum.PartType.Wedge)
		else
			p(m, V(0.85, 0.25, 0.25), tilt * CFrame.new(0.45, 1.65, 0), GOLD, Enum.Material.Metal)
		end
		return m
	elseif id == "HarpoonGun" or id == "NailGun" or id == "Pistol" or id == "Shotgun" or id == "ScopedRifle" or id == "BlorpBlaster" or id == "Slingshot" then
		local bodyCol = if id == "BlorpBlaster" then RGB(54, 224, 212) elseif id == "NailGun" then GOLD else DARK_STEEL
		p(m, V(0.65, 0.75, 3.0), CFrame.new(0, 0.4, 0), bodyCol, Enum.Material.Metal)
		p(m, V(0.5, 1.1, 0.55), CFrame.new(0, -0.35, 0.85) * CFrame.Angles(math.rad(-18), 0, 0), WOOD_DARK, Enum.Material.Wood)
		if id == "BlorpBlaster" then
			p(m, V(0.85, 0.85, 0.8), CFrame.new(0, 0.5, -1.45), RGB(125, 255, 88), Enum.Material.Neon, Enum.PartType.Ball)
		elseif id == "ScopedRifle" then
			p(m, V(0.32, 0.32, 1.4), CFrame.new(0, 0.95, -0.2), STEEL, Enum.Material.Metal)
		end
		return m
	elseif id == "BigSack" or id == "Medkit" or id == "ScubaGear" or id == "AirTank" or id == "BarnacleArmor" or id == "LifeJacket" then
		if id == "Medkit" then
			p(m, V(2.4, 1.8, 1.1), CFrame.new(), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			p(m, V(0.42, 1.15, 1.18), CFrame.new(), RED, Enum.Material.Neon)
			p(m, V(1.15, 0.42, 1.18), CFrame.new(), RED, Enum.Material.Neon)
		elseif id == "LifeJacket" or id == "BarnacleArmor" then
			p(m, V(2.2, 2.2, 1.1), CFrame.new(), if id == "LifeJacket" then ORANGE else RGB(82, 148, 152), Enum.Material.Fabric)
		elseif id == "AirTank" or id == "ScubaGear" then
			p(m, V(1.1, 2.5, 1.1), CFrame.new(), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
			p(m, V(0.45, 0.45, 0.45), CFrame.new(0, 1.4, 0), DARK_STEEL, Enum.Material.Metal)
		else
			p(m, V(2.0, 2.2, 1.5), CFrame.new(), RGB(176, 134, 86), Enum.Material.Fabric, Enum.PartType.Ball)
			p(m, V(1.2, 0.45, 1.2), CFrame.new(0, 1.15, 0), GOLD, Enum.Material.Fabric)
		end
		return m
	elseif id == "Charm_Hook" or id == "Charm_Blade" or id == "Charm_Hearth" or id == "Charm_TurboFin" or id == "Charm_Rifle" or id == "Charm_Boat" then
		-- Gleaming 3D coastal charm talisman medallion with inner icon emblem
		local accent = if id == "Charm_Hook" then CYAN
			elseif id == "Charm_Blade" then RED
			elseif id == "Charm_Hearth" then ORANGE
			elseif id == "Charm_TurboFin" then RGB(72, 232, 198)
			elseif id == "Charm_Rifle" then RGB(196, 130, 255)
			else GOLD
		p(m, V(0.45, 2.5, 2.5), CFrame.Angles(0, math.rad(90), 0), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
		p(m, V(0.52, 1.85, 1.85), CFrame.Angles(0, math.rad(90), 0), accent, Enum.Material.Neon, Enum.PartType.Cylinder)
		p(m, V(0.65, 0.65, 0.65), CFrame.new(0, 1.4, 0), GOLD, Enum.Material.Metal, Enum.PartType.Ball)
		return m
	end

	m:Destroy()
	return nil
end

function ModelPreview.BuildModel(id: string): Model?
	if StationModels.IsStation(id) then
		local m = Instance.new("Model")
		m.Name = id
		local holder = Instance.new("Folder")
		holder.Parent = m
		StationModels.Build(holder, id, CFrame.new(), 5)
		for _, d in m:GetDescendants() do
			if d:IsA("ProximityPrompt") or d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		return m
	end
	local comp = buildCompanion(id)
	if comp then
		return comp
	end
	return buildGeneric3D(id)
end

function ModelPreview.Has(id: string): boolean
	if StationModels.IsStation(id) then
		return true
	end
	for _, c in Config.COMPANIONS or {} do
		if c.Id == id then
			return true
		end
	end
	local known = {
		SalvageSub = true, Dinghy = true, JetSki = true, Airboat = true,
		Floor = true, Reinforced = true, UpperDeck = true, Wall = true, MetalWall = true,
		Palisade = true, Gate = true, Stairs = true, Torch = true, Lantern = true,
		FlareLauncher = true, Grill = true, PrepBench = true, RainCatcher = true,
		Planter = true, CrabTrap = true, Magnet = true, Lookout = true, DeckPump = true,
		Flagpole = true, Net = true, Crowbar = true, Axe = true, FishingRod = true,
		Spear = true, Machete = true, SalsWrench = true, BoatHook = true,
		HarpoonGun = true, NailGun = true, Pistol = true, Shotgun = true,
		ScopedRifle = true, BlorpBlaster = true, Slingshot = true,
		BigSack = true, Medkit = true, ScubaGear = true, AirTank = true,
		BarnacleArmor = true, LifeJacket = true,
		Charm_Hook = true, Charm_Blade = true, Charm_Hearth = true,
		Charm_TurboFin = true, Charm_Rifle = true, Charm_Boat = true,
	}
	return known[id] == true
end

export type PreviewOpts = {
	Bg: Color3?,
	BgTransparency: number?,
	StrokeColor: Color3?,
	StrokeThickness: number?,
	CornerRadius: number?,
	YawDeg: number?,
	PitchDeg: number?,
}

function ModelPreview.Attach(parent: GuiObject, id: string, opts: PreviewOpts?): ViewportFrame?
	local existing = parent:FindFirstChild("ModelPreview3D")
	if existing then
		existing:Destroy()
	end
	local model = ModelPreview.BuildModel(id)
	if not model then
		return nil
	end

	local vp = Instance.new("ViewportFrame")
	vp.Name = "ModelPreview3D"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundColor3 = (opts and opts.Bg) or RGB(46, 84, 118)
	vp.BackgroundTransparency = if opts and opts.BgTransparency ~= nil then opts.BgTransparency elseif opts and opts.Bg == nil then 0.08 else 0
	vp.BorderSizePixel = 0
	vp.Ambient = RGB(236, 242, 248)
	vp.LightColor = RGB(255, 252, 242)
	vp.ZIndex = parent.ZIndex + 1
	vp.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, (opts and opts.CornerRadius) or 10)
	corner.Parent = vp

	local strokeThickness = if opts and opts.StrokeThickness ~= nil then opts.StrokeThickness else 2.5
	if strokeThickness > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Color = (opts and opts.StrokeColor) or INK
		stroke.Thickness = strokeThickness
		stroke.Parent = vp
	end

	-- Ensure every BasePart is visible and anchored inside the WorldModel
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("ProximityPrompt") or d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end

	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	model.Parent = wm

	local cf, size = model:GetBoundingBox()
	-- Recenter model cleanly at world origin so camera framing is always rock-solid
	model:PivotTo(CFrame.new(-cf.Position) * model:GetPivot())
	local cf2, size2 = model:GetBoundingBox()
	local center = cf2.Position
	local maxAxis = math.max(size2.X, size2.Y, size2.Z, 0.8)
	local radius = math.max(size2.Magnitude * 0.5, maxAxis * 0.65, 0.8)
	local yaw = math.rad((opts and opts.YawDeg) or 35)
	local pitch = math.rad((opts and opts.PitchDeg) or 22)
	local fov = 38
	-- Fill ~75% of the tile cleanly with bright front-3/4 studio lighting
	local dist = (radius / math.tan(math.rad(fov * 0.5))) * 0.82
	local camDir = V(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch)).Unit
	local camPos = center + camDir * dist
	vp.LightDirection = (center - camPos - V(0.25, 0.45, 0)).Unit

	local cam = Instance.new("Camera")
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(camPos, center)
	cam.Parent = vp
	vp.CurrentCamera = cam

	return vp
end

return ModelPreview
