--!strict
-- The drowned town's streets and life on the sea floor round your crew's raft (brother A 2026-12-09: "city floor,
-- roads, sidewalks, everything ... underwater add wildlife / non-wildlife based on area in city"). Looks only,
-- client side. The terrain grid (Asphalt roads, Concrete sidewalks) is the server's (SeaService, Config.SEA_CITY);
-- here:
--   paint: double yellow lines down each road, white crosswalks at the crossings, curbs along the sidewalks;
--   street things on the corners: street lights (some knocked over), fire hydrants, mailboxes, stop signs, parked cars;
--   things that belong to the nearest place (a gas station has oil drums, the mall shopping carts, the school a bus...);
--   wildlife: fish schools that swim like real fish (FishSchools), crabs on the sidewalks, jellyfish drifting, starfish, seaweed.
-- A thing has a Studio AI mesh when Config.SEA_PROP_MESHES has one; else it is built from parts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LookRetry = require(Shared:WaitForChild("LookRetry"))
local Places = require(Shared:WaitForChild("Places"))
local FishSchools = require(script.Parent:WaitForChild("FishSchools"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local C = Config.SEA_CITY

local IS_TOUCH_MOBILE = UserInputService.TouchEnabled
	and not UserInputService.KeyboardEnabled
	and not UserInputService.GamepadEnabled
local MOBILE_SHARE = C.MobileShare or 0.55
local DESKTOP_PART_BUDGET = C.PartBudget or 4500
local MOBILE_PART_BUDGET = math.floor(DESKTOP_PART_BUDGET * MOBILE_SHARE)
local DESKTOP_ANIM_STEP = C.AnimStep or 0.12
local MOBILE_ANIM_STEP = C.MobileAnimStep or 0.25

local function isMobileOrLite(): boolean
	return workspace:GetAttribute("LiteMode") == true or IS_TOUCH_MOBILE
end

local partsBuilt = 0
local partBudget = DESKTOP_PART_BUDGET
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
-- Baseline ocean floor depth (Terrain is quantized in 4-stud voxels; cached per-XZ raycast keeps all props grounded!).
local BASE_FLOOR = SURFACE - (Config.LOOK_WATER_DEPTH or 40)
local FLOOR = BASE_FLOOR
local floorCache: { [string]: number } = {}
local floorRayParams = RaycastParams.new()
floorRayParams.FilterType = Enum.RaycastFilterType.Include
floorRayParams.FilterDescendantsInstances = { workspace.Terrain }
floorRayParams.IgnoreWater = true

local function floorAt(x: number, z: number): number
	local gx = math.floor(x / 4 + 0.5) * 4
	local gz = math.floor(z / 4 + 0.5) * 4
	local k = `{gx},{gz}`
	local cached = floorCache[k]
	if cached then
		return cached
	end
	local hit = workspace:Raycast(Vector3.new(gx, SURFACE + 16, gz), Vector3.new(0, -(Config.LOOK_WATER_DEPTH or 40) - 44, 0), floorRayParams)
	local y = if hit and hit.Material ~= Enum.Material.Water then hit.Position.Y else BASE_FLOOR
	floorCache[k] = y
	return y
end

local function measureFloor(origin: Vector3)
	table.clear(floorCache)
	FLOOR = BASE_FLOOR
	local sample = floorAt(origin.X, origin.Z)
	if sample < SURFACE - 18 and sample >= BASE_FLOOR - 12 then
		FLOOR = sample
	end
end

local view = Instance.new("Folder")
view.Name = "SeaFloorView"
view.Parent = workspace

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	partsBuilt += 1
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- Studio AI meshes (Config.SEA_PROP_MESHES[kind] = { Mesh, Texture, Size }): loaded once each.
local meshCache: { [string]: MeshPart | false } = {}
local function mesh(kind: string, parent: Instance, cf: CFrame): boolean
	local look = (Config.SEA_PROP_MESHES or {})[kind]
	if not look or look.Mesh == "" then
		return false
	end
	if meshCache[kind] == nil then
		local ok, m = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and m then
			if look.Texture ~= "" then
				m.TextureContent = Content.fromUri("rbxassetid://" .. look.Texture)
			end
			m.Anchored = true
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			m.CastShadow = false
			meshCache[kind] = m
		else
			meshCache[kind] = false
			LookRetry.Later("Sea" .. kind, function() -- try again later (a new asset can still be processing)
				if meshCache[kind] == false then
					meshCache[kind] = nil
				end
			end)
		end
	end
	local t = meshCache[kind]
	if not t then
		return false
	end
	local m = t:Clone()
	m.Size = look.Size
	m.CFrame = cf * CFrame.new(0, look.Size.Y / 2, 0)
	m.Parent = parent
	partsBuilt += 1
	return true
end

-- Things ------------------------------------------------------------------------------------------------------------
local ALGAE = Color3.fromRGB(70, 120, 80)
local function mossy(c: Color3, f: number?): Color3
	return c:Lerp(ALGAE, f or 0.2)
end

local RUST_COLORS = {
	Color3.fromRGB(142, 66, 46),
	Color3.fromRGB(72, 96, 118),
	Color3.fromRGB(168, 128, 56),
	Color3.fromRGB(132, 136, 132),
	Color3.fromRGB(68, 106, 86),
	Color3.fromRGB(122, 74, 62),
}

local builders: { [string]: (Instance, CFrame, Random) -> () } = {}

builders.Car = function(p, cf, rng)
	local kind = rng:NextInteger(1, 4) -- 1=Compact Sedan, 2=Rusty Pickup, 3=Flooded Van, 4=Coastal SUV
	local sc = rng:NextNumber(0.78, 1.32)
	local col = mossy(RUST_COLORS[rng:NextInteger(1, #RUST_COLORS)], rng:NextNumber(0.2, 0.42))
	local tilt = CFrame.Angles(math.rad(rng:NextNumber(-9, 9)), 0, math.rad(rng:NextNumber(-14, 14)))
	local c = cf * CFrame.new(0, -0.35 * sc, 0) * tilt
	local bodyMat = if rng:NextNumber() < 0.7 then Enum.Material.CorrodedMetal else Enum.Material.Metal
	local glass = Color3.fromRGB(78, 128, 142)

	if kind == 1 then -- Compact Sedan
		part(p, Vector3.new(5.4, 2.0, 10.8) * sc, c * CFrame.new(0, 1.7 * sc, 0), col, bodyMat, true)
		part(p, Vector3.new(4.8, 1.8, 5.4) * sc, c * CFrame.new(0, 3.5 * sc, 0.5 * sc), col, bodyMat)
		part(p, Vector3.new(4.9, 1.4, 0.2) * sc, c * CFrame.new(0, 3.5 * sc, -2.25 * sc), glass, Enum.Material.Glass)
	elseif kind == 2 then -- Rusty Pickup Truck with open flatbed
		part(p, Vector3.new(6.2, 2.3, 13.4) * sc, c * CFrame.new(0, 1.95 * sc, 0), col, bodyMat, true)
		part(p, Vector3.new(5.8, 2.4, 4.8) * sc, c * CFrame.new(0, 4.2 * sc, -1.6 * sc), col, bodyMat)
		part(p, Vector3.new(5.4, 1.7, 0.2) * sc, c * CFrame.new(0, 4.2 * sc, -4.05 * sc), glass, Enum.Material.Glass)
		part(p, Vector3.new(5.0, 0.9, 5.6) * sc, c * CFrame.new(0, 2.9 * sc, 3.6 * sc), Color3.fromRGB(76, 62, 50), Enum.Material.CorrodedMetal)
	elseif kind == 3 then -- Flooded Delivery Van
		part(p, Vector3.new(6.4, 4.8, 14.2) * sc, c * CFrame.new(0, 3.2 * sc, 0), col, bodyMat, true)
		part(p, Vector3.new(5.8, 1.8, 0.2) * sc, c * CFrame.new(0, 4.1 * sc, -7.15 * sc), glass, Enum.Material.Glass)
	else -- Wide Coastal SUV
		part(p, Vector3.new(6.5, 2.4, 12.6) * sc, c * CFrame.new(0, 2.0 * sc, 0), col, bodyMat, true)
		part(p, Vector3.new(6.0, 2.2, 7.6) * sc, c * CFrame.new(0, 4.2 * sc, 1.1 * sc), col, bodyMat)
		part(p, Vector3.new(5.6, 1.6, 0.2) * sc, c * CFrame.new(0, 4.2 * sc, -2.75 * sc), glass, Enum.Material.Glass)
	end
	local wheelZ = if kind >= 2 then 4.2 else 3.4
	local wheelX = if kind == 1 then 2.4 else 2.9
	for _, x in { -wheelX, wheelX } do
		for _, z in { -wheelZ, wheelZ } do
			local w = part(p, Vector3.new(0.95, 2.0, 2.0) * sc, c * CFrame.new(x * sc, 1.0 * sc, z * sc) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(28, 30, 34), Enum.Material.SmoothPlastic)
			w.Shape = Enum.PartType.Cylinder
		end
	end
end

builders.StreetLight = function(p, cf, rng)
	local fallen = rng:NextNumber() < 0.4
	local base = if fallen then cf * CFrame.Angles(math.rad(80), math.rad(rng:NextNumber(0, 360)), 0) else cf
	part(p, Vector3.new(0.7, 14, 0.7), base * CFrame.new(0, 7, 0), Color3.fromRGB(70, 80, 90), Enum.Material.Metal)
	part(p, Vector3.new(0.5, 0.5, 3.4), base * CFrame.new(0, 13.8, -1.5), Color3.fromRGB(70, 80, 90), Enum.Material.Metal)
	part(p, Vector3.new(1.4, 0.5, 1.4), base * CFrame.new(0, 13.5, -3), Color3.fromRGB(255, 220, 140), Enum.Material.Neon)
end

builders.Hydrant = function(p, cf)
	local red = Color3.fromRGB(224, 48, 38)
	local brass = Color3.fromRGB(218, 178, 74)
	-- base flange
	local base = part(p, Vector3.new(0.28, 1.8, 1.8), cf * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90)), red, Enum.Material.Metal)
	base.Shape = Enum.PartType.Cylinder
	-- main barrel
	local body = part(p, Vector3.new(2.3, 1.25, 1.25), cf * CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)), red, Enum.Material.Metal)
	body.Shape = Enum.PartType.Cylinder
	-- upper collar + dome + top pentagon nut
	local collar = part(p, Vector3.new(0.22, 1.5, 1.5), cf * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.rad(90)), red, Enum.Material.Metal)
	collar.Shape = Enum.PartType.Cylinder
	local dome = part(p, Vector3.new(1.2, 0.85, 1.2), cf * CFrame.new(0, 2.75, 0), red, Enum.Material.Metal)
	dome.Shape = Enum.PartType.Ball
	part(p, Vector3.new(0.32, 0.28, 0.32), cf * CFrame.new(0, 3.22, 0), brass, Enum.Material.Metal)
	-- twin side hose nozzles + front steamer nozzle with brass caps
	local sideNozzle = part(p, Vector3.new(1.9, 0.52, 0.52), cf * CFrame.new(0, 1.75, 0), red, Enum.Material.Metal)
	sideNozzle.Shape = Enum.PartType.Cylinder
	for _, sx in { -0.98, 0.98 } do
		local cap = part(p, Vector3.new(0.18, 0.58, 0.58), cf * CFrame.new(sx, 1.75, 0), brass, Enum.Material.Metal)
		cap.Shape = Enum.PartType.Cylinder
	end
	local frontNozzle = part(p, Vector3.new(0.65, 0.68, 0.68), cf * CFrame.new(0, 1.55, -0.7) * CFrame.Angles(0, math.rad(90), 0), brass, Enum.Material.Metal)
	frontNozzle.Shape = Enum.PartType.Cylinder
end

builders.Mailbox = function(p, cf)
	part(p, Vector3.new(0.4, 3.6, 0.4), cf * CFrame.new(0, 1.8, 0), Color3.fromRGB(90, 70, 50), Enum.Material.Wood)
	part(p, Vector3.new(1.4, 1.3, 2.4), cf * CFrame.new(0, 4.1, 0), Color3.fromRGB(60, 90, 160), Enum.Material.Metal)
	part(p, Vector3.new(0.15, 0.9, 0.4), cf * CFrame.new(0.78, 4.5, 0.6), Color3.fromRGB(220, 50, 40))
end

builders.StopSign = function(p, cf, rng)
	local lean = cf * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-25, 25)))
	part(p, Vector3.new(0.35, 8, 0.35), lean * CFrame.new(0, 4, 0), Color3.fromRGB(160, 160, 170), Enum.Material.Metal)
	local sign = part(p, Vector3.new(2.6, 2.6, 0.2), lean * CFrame.new(0, 8.4, 0), Color3.fromRGB(220, 40, 40))
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.Parent = sign
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "STOP"
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = g
end

builders.TrashCan = function(p, cf, rng)
	local tipped = rng:NextNumber() < 0.5
	local c = cf * (if tipped then CFrame.new(0, 0.9, 0) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(90)) * CFrame.new(0, -0.9, 0) else CFrame.new())
	local b = part(p, Vector3.new(3, 1.8, 1.8), c * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 130, 80), Enum.Material.Metal)
	b.Shape = Enum.PartType.Cylinder
end

builders.OilDrum = function(p, cf, rng)
	local b = part(p, Vector3.new(3.2, 2.2, 2.2), cf * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)), if rng:NextNumber() < 0.5 then Color3.fromRGB(40, 90, 170) else Color3.fromRGB(220, 70, 40), Enum.Material.Metal)
	b.Shape = Enum.PartType.Cylinder
end

builders.GasPump = function(p, cf)
	part(p, Vector3.new(2.4, 5.4, 1.6), cf * CFrame.new(0, 2.7, 0), Color3.fromRGB(230, 60, 50))
	part(p, Vector3.new(2, 1.4, 0.1), cf * CFrame.new(0, 4, -0.85), Color3.fromRGB(30, 40, 50), Enum.Material.Glass)
	part(p, Vector3.new(0.3, 2, 0.3), cf * CFrame.new(1.3, 2.4, 0), Color3.fromRGB(30, 30, 30))
end

builders.Cart = function(p, cf, rng)
	if mesh("Cart", p, cf) then
		return
	end
	local c = cf * CFrame.Angles(0, 0, if rng:NextNumber() < 0.4 then math.rad(90) else 0)
	part(p, Vector3.new(2.6, 2, 3.4), c * CFrame.new(0, 2.4, 0), Color3.fromRGB(190, 200, 210), Enum.Material.DiamondPlate).Transparency = 0.3
	part(p, Vector3.new(2.6, 0.2, 0.2), c * CFrame.new(0, 3.6, 1.9), Color3.fromRGB(220, 40, 40))
	for _, x in { -1.1, 1.1 } do
		for _, z in { -1.4, 1.4 } do
			part(p, Vector3.new(0.4, 1.4, 0.4), c * CFrame.new(x, 0.7, z), Color3.fromRGB(60, 60, 66))
		end
	end
end

builders.Bus = function(p, cf)
	if mesh("Bus", p, cf) then
		return
	end
	local y = mossy(Color3.fromRGB(250, 190, 30), 0.2)
	part(p, Vector3.new(8, 7, 30), cf * CFrame.new(0, 4.5, 0), y, Enum.Material.SmoothPlastic, true)
	part(p, Vector3.new(8.1, 0.6, 30.1), cf * CFrame.new(0, 3.2, 0), Color3.fromRGB(30, 30, 30))
	for i = -3, 3 do
		part(p, Vector3.new(8.15, 2, 2.6), cf * CFrame.new(0, 6, i * 3.8), Color3.fromRGB(110, 170, 210), Enum.Material.Glass)
	end
	-- the black destination strip over the windscreen, no "SCHOOL BUS" words (2026-12-11: a yellow bus is a school bus)
	part(p, Vector3.new(6, 1.2, 0.2), cf * CFrame.new(0, 7.6, -15.05), Color3.fromRGB(30, 30, 30))
end

builders.Locker = function(p, cf, rng)
	local lean = cf * CFrame.Angles(math.rad(if rng:NextNumber() < 0.5 then 80 else 0), 0, 0)
	part(p, Vector3.new(4.5, 6, 1.6), lean * CFrame.new(0, 3, 0), Color3.fromRGB(60, 110, 200), Enum.Material.Metal)
end

builders.PoolFloat = function(p, cf, rng)
	local cols = { Color3.fromRGB(255, 100, 160), Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 220, 230) }
	local ring = part(p, Vector3.new(0.9, 4, 4), cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), cols[rng:NextInteger(1, 3)])
	ring.Shape = Enum.PartType.Cylinder
	part(p, Vector3.new(1, 2, 2), cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 90, 120)).Shape = Enum.PartType.Cylinder
end

builders.GolfCart = function(p, cf)
	part(p, Vector3.new(4, 2, 7), cf * CFrame.new(0, 1.8, 0), Color3.fromRGB(240, 240, 235), Enum.Material.SmoothPlastic, true)
	part(p, Vector3.new(4.2, 0.3, 4), cf * CFrame.new(0, 5.6, 0.5), Color3.fromRGB(40, 140, 90))
	for _, x in { -1.8, 1.8 } do
		part(p, Vector3.new(0.25, 3, 0.25), cf * CFrame.new(x, 4, -1.2), Color3.fromRGB(60, 60, 66))
	end
	part(p, Vector3.new(0.2, 4, 0.2), cf * CFrame.new(4, 2, 3), Color3.fromRGB(240, 240, 240))
	part(p, Vector3.new(1.4, 0.9, 0.1), cf * CFrame.new(4.7, 3.6, 3), Color3.fromRGB(230, 40, 40))
end

builders.Boat = function(p, cf)
	if mesh("Boat", p, cf) then
		return
	end
	local hull = mossy(Color3.fromRGB(245, 245, 245), 0.25)
	part(p, Vector3.new(7, 3, 16), cf * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(25)), hull, Enum.Material.SmoothPlastic, true)
	part(p, Vector3.new(7.1, 0.6, 16.1), cf * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(40, 90, 170))
end

builders.Bench = function(p, cf)
	part(p, Vector3.new(6, 0.4, 1.8), cf * CFrame.new(0, 1.8, 0), Color3.fromRGB(150, 100, 60), Enum.Material.WoodPlanks)
	part(p, Vector3.new(6, 1.6, 0.3), cf * CFrame.new(0, 2.8, 0.8), Color3.fromRGB(150, 100, 60), Enum.Material.WoodPlanks)
	for _, x in { -2.6, 2.6 } do
		part(p, Vector3.new(0.3, 1.8, 1.8), cf * CFrame.new(x, 0.9, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
	end
end

builders.Planter = function(p, cf, rng)
	part(p, Vector3.new(3, 1.6, 3), cf * CFrame.new(0, 0.8, 0), Color3.fromRGB(190, 110, 70), Enum.Material.Brick)
	local bush = part(p, Vector3.new(3.4, 3, 3.4), cf * CFrame.new(0, 2.6, 0), Color3.fromRGB(60, 170, 90), Enum.Material.Grass)
	bush.Shape = Enum.PartType.Ball
	if rng:NextNumber() < 0.6 then
		local f = part(p, Vector3.new(0.8, 0.8, 0.8), cf * CFrame.new(0.8, 3.8, 0.4), Color3.fromRGB(255, 120, 170), Enum.Material.Neon)
		f.Shape = Enum.PartType.Ball
	end
end

builders.Bike = function(p, cf)
	local c = cf * CFrame.Angles(0, 0, math.rad(85))
	for _, z in { -1.6, 1.6 } do
		local w = part(p, Vector3.new(0.2, 2.4, 2.4), c * CFrame.new(0, 1.2, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(30, 30, 30))
		w.Shape = Enum.PartType.Cylinder
	end
	part(p, Vector3.new(0.3, 0.3, 3.4), c * CFrame.new(0, 1.8, 0), Color3.fromRGB(230, 70, 120), Enum.Material.Metal)
end

-- Life -----------------------------------------------------------------------------------------------------------------
type SwayPlant = {
	part: BasePart,
	anchorCF: CFrame,
	halfH: number,
	phase: number,
	amp: number,
}
local swayPlants: { SwayPlant } = {}
local biomeSwayPlants: { SwayPlant } = {}
local biomeKelpHooked: { [BasePart]: boolean } = {}

local function registerSway(list: { SwayPlant }, p: BasePart, baseCF: CFrame, h: number, amp: number)
	local pos = baseCF.Position
	table.insert(list, {
		part = p,
		anchorCF = baseCF * CFrame.new(0, -h * 0.5, 0),
		halfH = h * 0.5,
		phase = pos.X * 0.045 + pos.Z * 0.038,
		amp = amp,
	})
end

type Mover = { model: Instance, kind: string, centre: Vector3, r: number, speed: number, phase: number, parts: { BasePart }, offsets: { CFrame }, roles: { string }? }
local movers: { Mover } = {}

-- Fish schools: real-looking fish that swim on their own (FishLook / FishSchools; brother A 2026-12-11).
local function fishSchool(p: Instance, at: Vector3, rng: Random)
	FishSchools.Add(p, at, rng)
end

local function crab(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "Crab"
	local body = part(m, Vector3.new(1.8, 0.7, 1.3), CFrame.new(at + Vector3.new(0, 0.4, 0)), Color3.fromRGB(240, 90, 50))
	local parts, offsets, roles = { body }, { CFrame.new() }, { "Body" }
	for _, x in { -1, 1 } do
		local claw = part(m, Vector3.new(0.6, 0.5, 0.6), body.CFrame * CFrame.new(x * 1.1, 0.1, -0.8), Color3.fromRGB(250, 110, 60))
		claw.Shape = Enum.PartType.Ball
		table.insert(parts, claw)
		table.insert(offsets, CFrame.new(x * 1.1, 0.1, -0.8))
		table.insert(roles, "Claw")
		for i = -1, 1 do
			local leg = part(m, Vector3.new(0.9, 0.15, 0.15), body.CFrame * CFrame.new(x * 1.2, -0.2, i * 0.4), Color3.fromRGB(220, 80, 40))
			table.insert(parts, leg)
			table.insert(offsets, CFrame.new(x * 1.2, -0.2, i * 0.4))
			table.insert(roles, "Leg")
		end
		local eye = part(m, Vector3.new(0.25, 0.5, 0.25), body.CFrame * CFrame.new(x * 0.35, 0.5, -0.5), Color3.fromRGB(20, 20, 20))
		table.insert(parts, eye)
		table.insert(offsets, CFrame.new(x * 0.35, 0.5, -0.5))
		table.insert(roles, "Eye")
	end
	m.Parent = p
	table.insert(movers, { model = m, kind = "Crab", centre = at, r = rng:NextNumber(2, 5), speed = rng:NextNumber(0.4, 0.8), phase = rng:NextNumber(0, 6.28), parts = parts, offsets = offsets, roles = roles })
end

local function jelly(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "Jellyfish"
	local col = if rng:NextNumber() < 0.5 then Color3.fromRGB(255, 150, 220) else Color3.fromRGB(170, 160, 255)
	local bell = part(m, Vector3.new(2.6, 1.6, 2.6), CFrame.new(at), col, Enum.Material.Neon)
	bell.Shape = Enum.PartType.Ball
	bell.Transparency = 0.35
	local parts, offsets = { bell }, { CFrame.new() }
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		local t = part(m, Vector3.new(0.15, 2.6, 0.15), CFrame.new(at), col, Enum.Material.Neon)
		t.Transparency = 0.4
		table.insert(parts, t)
		table.insert(offsets, CFrame.new(math.cos(a) * 0.6, -1.6, math.sin(a) * 0.6))
	end
	m.Parent = p
	table.insert(movers, { model = m, kind = "Jelly", centre = at, r = 0, speed = rng:NextNumber(0.6, 1), phase = rng:NextNumber(0, 6.28), parts = parts, offsets = offsets })
end

local function starfish(p: Instance, at: Vector3, rng: Random)
	local col = if rng:NextNumber() < 0.5 then Color3.fromRGB(255, 140, 60) else Color3.fromRGB(240, 80, 120)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		part(p, Vector3.new(0.5, 0.25, 1.4), CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -0.6), col)
	end
end

local function seaweed(p: Instance, at: Vector3, rng: Random)
	-- Mix of Lush Emerald Ribbon Seagrass & Towering Amber-Gold Giant Kelp swaying in the ocean current
	local isGoldKelp = rng:NextNumber() < 0.50
	local maxHeadroom = math.max(4, (SURFACE - 3.5) - at.Y)
	for i = 1, rng:NextInteger(4, 6) do
		local rawH = if isGoldKelp then rng:NextNumber(15, 26) else rng:NextNumber(6, 13)
		local h = math.min(rawH, maxHeadroom)
		local off = Vector3.new(rng:NextNumber(-2.8, 2.8), 0, rng:NextNumber(-2.8, 2.8))
		local col = if isGoldKelp then (if i % 2 == 0 then Color3.fromRGB(204, 158, 42) else Color3.fromRGB(168, 128, 34)) else (if i % 2 == 0 then Color3.fromRGB(58, 178, 88) else Color3.fromRGB(44, 148, 76))
		local cf = CFrame.new(at + off + Vector3.new(0, h / 2, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), rng:NextNumber(0, 6.28), math.rad(rng:NextNumber(-8, 8)))
		local blade = part(p, Vector3.new(if isGoldKelp then 1.05 else 0.58, h, 0.28), cf, col, Enum.Material.Grass)
		registerSway(swayPlants, blade, cf, h, if isGoldKelp then 0.14 else 0.20)
	end
end

local function coralGarden(p: Instance, at: Vector3, rng: Random)
	-- Ridged Brain Coral mound + vibrant Pink Staghorn & Magenta-Teal Shelf Coral grounded cleanly onto seabed
	local brain = part(p, Vector3.new(3.2, 2.2, 3.0), CFrame.new(at + Vector3.new(0, 0.55, 0)), if rng:NextNumber() < 0.5 then Color3.fromRGB(56, 176, 154) else Color3.fromRGB(214, 168, 64), Enum.Material.Pebble, false)
	brain.Shape = Enum.PartType.Ball
	local col = if rng:NextNumber() < 0.4 then Color3.fromRGB(242, 104, 114) elseif rng:NextNumber() < 0.7 then Color3.fromRGB(218, 78, 154) else Color3.fromRGB(62, 204, 212)
	for b = 1, 3 do
		part(p, Vector3.new(0.85, rng:NextNumber(2.2, 4.4), 0.85), CFrame.new(at + Vector3.new(b * 1.1 - 2.2, 1.4, (b % 2) * 0.8)) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), b, rng:NextNumber(-0.35, 0.35)), col, Enum.Material.SmoothPlastic)
	end
end

local function algaePatch(p: Instance, at: Vector3, rng: Random)
	-- Lush emerald/teal benthic algae mat & billowing fronds anchored flush into the seabed
	local matCol = if rng:NextNumber() < 0.5 then Color3.fromRGB(48, 112, 68) else Color3.fromRGB(56, 134, 88)
	local pad = part(p, Vector3.new(rng:NextNumber(4.5, 7.5), 0.45, rng:NextNumber(4.0, 6.8)), CFrame.new(at + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), matCol, Enum.Material.Grass)
	pad.Shape = Enum.PartType.Cylinder
	local maxHeadroom = math.max(3, (SURFACE - 3.5) - at.Y)
	for i = 1, 3 do
		local h = math.min(rng:NextNumber(4.0, 8.5), maxHeadroom)
		local cf = CFrame.new(at + Vector3.new((i - 2.0) * 1.5, h * 0.46, rng:NextNumber(-1.2, 1.2))) * CFrame.Angles(rng:NextNumber(-0.16, 0.16), rng:NextNumber(0, 6.28), rng:NextNumber(-0.16, 0.16))
		local frond = part(p, Vector3.new(1.25, h, 0.35), cf, matCol, Enum.Material.Grass)
		registerSway(swayPlants, frond, cf, h, 0.18)
	end
end

local function seaLionSwim(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "SeaLionSwim"
	local coat = Color3.fromRGB(86, 70, 52)
	local belly = Color3.fromRGB(152, 126, 88)
	local body = part(m, Vector3.new(2.0, 1.8, 4.6), CFrame.new(at), coat, Enum.Material.SmoothPlastic)
	body.Shape = Enum.PartType.Ball
	local chest = part(m, Vector3.new(1.5, 1.2, 2.6), CFrame.new(at + Vector3.new(0, -0.3, -0.7)), belly, Enum.Material.SmoothPlastic)
	chest.Shape = Enum.PartType.Ball
	local head = part(m, Vector3.new(1.4, 1.4, 1.9), CFrame.new(at + Vector3.new(0, 0.7, -2.1)), coat, Enum.Material.SmoothPlastic)
	head.Shape = Enum.PartType.Ball
	local flL = part(m, Vector3.new(2.4, 0.22, 1.0), CFrame.new(at + Vector3.new(-1.4, -0.35, -0.7)), coat)
	local flR = part(m, Vector3.new(2.4, 0.22, 1.0), CFrame.new(at + Vector3.new(1.4, -0.35, -0.7)), coat)
	m.Parent = p
	table.insert(movers, {
		model = m,
		kind = "SeaLion",
		centre = at,
		r = rng:NextNumber(8, 16),
		speed = rng:NextNumber(0.35, 0.55),
		phase = rng:NextNumber(0, 6.28),
		parts = { body, chest, head, flL, flR },
		offsets = { CFrame.new(), CFrame.new(0, -0.3, -0.7), CFrame.new(0, 0.7, -2.1), CFrame.new(-1.4, -0.35, -0.7), CFrame.new(1.4, -0.35, -0.7) },
		roles = { "Body", "Chest", "Head", "FlipperL", "FlipperR" },
	})
end

local function mantaRay(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "MantaRay"
	local dark = Color3.fromRGB(42, 58, 76)
	local belly = Color3.fromRGB(218, 226, 232)
	local body = part(m, Vector3.new(2.6, 0.75, 4.2), CFrame.new(at), dark)
	body.Shape = Enum.PartType.Ball
	local under = part(m, Vector3.new(2.1, 0.4, 3.2), CFrame.new(at), belly)
	under.Shape = Enum.PartType.Ball
	local wingL = part(m, Vector3.new(3.8, 0.18, 2.2), CFrame.new(at), dark)
	local wingR = part(m, Vector3.new(3.8, 0.18, 2.2), CFrame.new(at), dark)
	local tail = part(m, Vector3.new(0.2, 0.2, 3.4), CFrame.new(at), dark)
	m.Parent = p
	table.insert(movers, {
		model = m,
		kind = "MantaRay",
		centre = at,
		r = rng:NextNumber(14, 24),
		speed = rng:NextNumber(0.22, 0.36),
		phase = rng:NextNumber(0, 6.28),
		parts = { body, under, wingL, wingR, tail },
		offsets = { CFrame.new(), CFrame.new(0, -0.25, 0), CFrame.new(-2.4, 0, 0.2), CFrame.new(2.4, 0, 0.2), CFrame.new(0, 0, 3.3) },
		roles = { "Body", "Under", "WingL", "WingR", "Tail" },
	})
end

local function seaTurtle(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "SeaTurtle"
	local shell = part(m, Vector3.new(2.4, 1.0, 2.8), CFrame.new(at), Color3.fromRGB(68, 108, 62), Enum.Material.Pebble)
	shell.Shape = Enum.PartType.Ball
	local head = part(m, Vector3.new(0.85, 0.75, 1.1), CFrame.new(at), Color3.fromRGB(92, 134, 78))
	head.Shape = Enum.PartType.Ball
	local flL = part(m, Vector3.new(1.8, 0.18, 0.8), CFrame.new(at), Color3.fromRGB(82, 122, 70))
	local flR = part(m, Vector3.new(1.8, 0.18, 0.8), CFrame.new(at), Color3.fromRGB(82, 122, 70))
	m.Parent = p
	table.insert(movers, {
		model = m,
		kind = "SeaTurtle",
		centre = at,
		r = rng:NextNumber(7, 13),
		speed = rng:NextNumber(0.20, 0.32),
		phase = rng:NextNumber(0, 6.28),
		parts = { shell, head, flL, flR },
		offsets = { CFrame.new(), CFrame.new(0, 0.1, -1.65), CFrame.new(-1.4, -0.1, -0.7), CFrame.new(1.4, -0.1, -0.7) },
		roles = { "Shell", "Head", "FlipperL", "FlipperR" },
	})
end

local function patrolShark(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "PatrolShark"
	local grey = Color3.fromRGB(82, 104, 118)
	local body = part(m, Vector3.new(2.0, 1.9, 6.4), CFrame.new(at), grey)
	body.Shape = Enum.PartType.Ball
	local fin = part(m, Vector3.new(0.28, 1.8, 1.3), CFrame.new(at), grey)
	local tail = part(m, Vector3.new(0.28, 2.0, 1.6), CFrame.new(at), grey)
	m.Parent = p
	table.insert(movers, {
		model = m,
		kind = "PatrolShark",
		centre = at,
		r = rng:NextNumber(18, 30),
		speed = rng:NextNumber(0.28, 0.42),
		phase = rng:NextNumber(0, 6.28),
		parts = { body, fin, tail },
		offsets = { CFrame.new(), CFrame.new(0, 1.25, -0.2), CFrame.new(0, 0.2, 3.3) },
		roles = { "Body", "Fin", "Tail" },
	})
end

local function underwaterMonster(p: Instance, at: Vector3, rng: Random)
	-- Bioluminescent Deepwell Deepling / Abyssal Angler patrolling Atlantis & deep sunken cities (client-only, zero lag)
	local m = Instance.new("Model")
	m.Name = "AbyssalMonster"
	local scale = Color3.fromRGB(36, 76, 86)
	local glowCol = if rng:NextNumber() < 0.5 then Color3.fromRGB(82, 238, 245) else Color3.fromRGB(255, 168, 72)
	local torso = part(m, Vector3.new(2.2, 2.6, 4.4), CFrame.new(at), scale)
	torso.Shape = Enum.PartType.Ball
	local head = part(m, Vector3.new(2.1, 2.0, 2.4), CFrame.new(at), scale)
	head.Shape = Enum.PartType.Ball
	local lure = part(m, Vector3.new(0.85, 0.85, 0.85), CFrame.new(at), glowCol, Enum.Material.Neon)
	lure.Shape = Enum.PartType.Ball
	local fin = part(m, Vector3.new(0.3, 2.2, 1.8), CFrame.new(at), scale)
	m.Parent = p
	table.insert(movers, {
		model = m,
		kind = "PatrolShark",
		centre = at,
		r = rng:NextNumber(12, 22),
		speed = rng:NextNumber(0.32, 0.48),
		phase = rng:NextNumber(0, 6.28),
		parts = { torso, head, lure, fin },
		offsets = { CFrame.new(), CFrame.new(0, 0.2, -2.4), CFrame.new(0, 1.4, -3.4), CFrame.new(0, 0.1, 2.8) },
		roles = { "Body", "Head", "Lure", "Tail" },
	})
end

local function bubbleVent(p: Instance, at: Vector3)
	local vent = part(p, Vector3.new(3.2, 0.8, 3.2), CFrame.new(at + Vector3.new(0, 0.3, 0)), Color3.fromRGB(68, 76, 72), Enum.Material.Rock)
	vent.Shape = Enum.PartType.Ball
	local emit = Instance.new("ParticleEmitter")
	emit.Color = ColorSequence.new(Color3.fromRGB(205, 245, 255))
	emit.Size = NumberSequence.new(0.22, 0.45)
	emit.Transparency = NumberSequence.new(0.2, 0.85)
	emit.Lifetime = NumberRange.new(3.5, 6.5)
	emit.Rate = 10
	emit.Speed = NumberRange.new(3.5, 6.0)
	emit.EmissionDirection = Enum.NormalId.Top
	emit.SpreadAngle = Vector2.new(12, 12)
	emit.Parent = vent
end

-- What each place leaves on the street round it (brother A: "based on area in city").
local AREA: { [string]: { things: { string }, life: { string } } } = {
	GasStation = { things = { "OilDrum", "OilDrum", "GasPump", "Car" }, life = { "Crab", "School" } },
	WaterPark = { things = { "PoolFloat", "PoolFloat", "Bench" }, life = { "Jelly", "Jelly", "School" } },
	MiniGolf = { things = { "GolfCart", "Planter", "Bench" }, life = { "Starfish", "Crab" } },
	Pier = { things = { "Boat", "Bench", "TrashCan" }, life = { "School", "School", "Jelly", "Starfish" } },
	Suburbs = { things = { "Car", "Mailbox", "Bike", "TrashCan" }, life = { "Crab", "Seaweed" } },
	PalmettoCourts = { things = { "Car", "Mailbox", "Bike" }, life = { "Crab", "Seaweed" } },
	BusYard = { things = { "Bus", "Bus", "Car" }, life = { "School", "Crab" } },
	Mall = { things = { "Cart", "Cart", "Cart", "Car", "Bench" }, life = { "School", "Jelly" } },
	School = { things = { "Bus", "Locker", "Locker", "Bike" }, life = { "School", "Crab" } },
	Gardens = { things = { "Planter", "Planter", "Bench" }, life = { "School", "Seaweed", "Seaweed", "Starfish" } },
}

local function mutantPuffer(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "MutantPuffer"
	local body = part(m, Vector3.new(1.7, 1.6, 1.9), CFrame.new(at), Color3.fromRGB(110, 235, 155), Enum.Material.SmoothPlastic)
	body.Shape = Enum.PartType.Ball
	local belly = part(m, Vector3.new(1.2, 0.7, 1.3), CFrame.new(at), Color3.fromRGB(196, 255, 148), Enum.Material.Neon)
	belly.Shape = Enum.PartType.Ball
	local finL = part(m, Vector3.new(0.75, 0.25, 0.55), CFrame.new(at), Color3.fromRGB(80, 195, 130), Enum.Material.SmoothPlastic)
	local finR = part(m, Vector3.new(0.75, 0.25, 0.55), CFrame.new(at), Color3.fromRGB(80, 195, 130), Enum.Material.SmoothPlastic)
	local tail = part(m, Vector3.new(0.35, 0.85, 0.65), CFrame.new(at), Color3.fromRGB(80, 195, 130), Enum.Material.SmoothPlastic)
	m.PrimaryPart = body
	m.Parent = p
	table.insert(movers, {
		model = m,
		kind = "MutantPuffer",
		centre = at,
		r = rng:NextNumber(4, 9),
		speed = rng:NextNumber(0.45, 0.85),
		phase = rng:NextNumber(0, 6.28),
		parts = { body, belly, finL, finR, tail },
		offsets = { CFrame.new(), CFrame.new(0, -0.35, -0.1), CFrame.new(-0.95, 0, -0.1), CFrame.new(0.95, 0, -0.1), CFrame.new(0, 0.05, 1.05) },
		roles = { "Body", "Glow", "WingL", "WingR", "Tail" },
	})
end

local function glowingSnapper(p: Instance, at: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "GlowingSnapper"
	local bodyCol = if rng:NextNumber() < 0.5 then Color3.fromRGB(58, 226, 206) else Color3.fromRGB(168, 245, 92)
	local body = part(m, Vector3.new(0.85, 1.15, 2.3), CFrame.new(at), Color3.fromRGB(48, 128, 146), Enum.Material.SmoothPlastic)
	body.Shape = Enum.PartType.Ball
	local crest = part(m, Vector3.new(0.28, 0.55, 1.5), CFrame.new(at), bodyCol, Enum.Material.Neon)
	local tail = part(m, Vector3.new(0.22, 0.95, 0.75), CFrame.new(at), bodyCol, Enum.Material.Neon)
	m.PrimaryPart = body
	m.Parent = p
	table.insert(movers, {
		model = m,
		kind = "GlowingSnapper",
		centre = at,
		r = rng:NextNumber(7, 15),
		speed = rng:NextNumber(0.55, 0.95),
		phase = rng:NextNumber(0, 6.28),
		parts = { body, crest, tail },
		offsets = { CFrame.new(), CFrame.new(0, 0.6, 0.1), CFrame.new(0, 0, 1.35) },
		roles = { "Body", "Crest", "Tail" },
	})
end

local function lifeAt(p: Instance, kind: string, at: Vector3, rng: Random)
	local groundY = floorAt(at.X, at.Z)
	local maxSwimY = SURFACE - 3.5
	local minSwimY = math.min(maxSwimY - 1, groundY + 3.5)
	local function swimPos(minOff: number, maxOff: number): Vector3
		local y = math.clamp(groundY + rng:NextNumber(minOff, maxOff), minSwimY, maxSwimY)
		return Vector3.new(at.X, y, at.Z)
	end
	local floorPos = Vector3.new(at.X, groundY, at.Z)

	if kind == "School" then
		fishSchool(p, swimPos(6, 22), rng)
	elseif kind == "Crab" then
		crab(p, floorPos, rng)
	elseif kind == "Jelly" then
		jelly(p, swimPos(10, 30), rng)
	elseif kind == "Starfish" then
		starfish(p, floorPos, rng)
	elseif kind == "Seaweed" then
		seaweed(p, floorPos - Vector3.new(0, 0.2, 0), rng)
	elseif kind == "Coral" then
		coralGarden(p, floorPos - Vector3.new(0, 0.2, 0), rng)
	elseif kind == "Algae" then
		algaePatch(p, floorPos, rng)
	elseif kind == "SeaLion" then
		seaLionSwim(p, swimPos(12, 26), rng)
	elseif kind == "MantaRay" then
		mantaRay(p, swimPos(8, 22), rng)
	elseif kind == "SeaTurtle" then
		seaTurtle(p, swimPos(12, 28), rng)
	elseif kind == "PatrolShark" then
		patrolShark(p, swimPos(14, 30), rng)
	elseif kind == "AbyssalMonster" then
		underwaterMonster(p, swimPos(6, 18), rng)
	elseif kind == "BubbleVent" then
		bubbleVent(p, floorPos)
	elseif kind == "MutantPuffer" then
		mutantPuffer(p, swimPos(5, 16), rng)
	elseif kind == "GlowingSnapper" then
		glowingSnapper(p, swimPos(5, 18), rng)
	end
end

-- Build ---------------------------------------------------------------------------------------------------------------
local function paintRoads(origin: Vector3, rng: Random, lite: boolean, radius: number)
	local B, R = C.Block, radius
	local half, walk = C.Road / 2, C.Road / 2 + C.Walk
	local y = FLOOR + 0.06
	local yellow = Color3.fromRGB(250, 200, 40)
	local k0x, k1x = math.floor((origin.X - R) / B), math.ceil((origin.X + R) / B)
	local k0z, k1z = math.floor((origin.Z - R) / B), math.ceil((origin.Z + R) / B)
	local paint = Instance.new("Folder")
	paint.Name = "Paint"
	paint.Parent = view
	for axis = 1, 2 do
		for k = if axis == 1 then k0x else k0z, if axis == 1 then k1x else k1z do
			local roadAt = k * B
			for seg = if axis == 1 then k0z else k0x, (if axis == 1 then k1z else k1x) - 1 do
				local a0, a1 = seg * B + walk, (seg + 1) * B - walk
				local mid, len = (a0 + a1) / 2, a1 - a0
				local midX = if axis == 1 then roadAt else mid
				local midZ = if axis == 1 then mid else roadAt
				local segFloor = floorAt(midX, midZ)
				if math.abs(segFloor - BASE_FLOOR) > 3.5 then
					continue -- skip raised plateaus, islands & Atlantis terraces so road lines never float or bury
				end
				y = segFloor + 0.08
				local function at(off: number, h: number): CFrame
					return if axis == 1 then CFrame.new(roadAt + off, y + h, mid) else CFrame.new(mid, y + h, roadAt + off) * CFrame.Angles(0, math.rad(90), 0)
				end
				-- Double yellow line and two curbs (one long part each: light for phones).
				part(paint, Vector3.new(0.35, 0.12, len), at(-0.4, 0), yellow, Enum.Material.SmoothPlastic)
				part(paint, Vector3.new(0.35, 0.12, len), at(0.4, 0), yellow, Enum.Material.SmoothPlastic)
				part(paint, Vector3.new(0.8, 0.9, len), at(-half - 0.4, 0.4), Color3.fromRGB(190, 190, 185), Enum.Material.Concrete, true)
				part(paint, Vector3.new(0.8, 0.9, len), at(half + 0.4, 0.4), Color3.fromRGB(190, 190, 185), Enum.Material.Concrete, true)
				-- Crosswalk stripes at the start of each block (fewer on mobile/LiteMode).
				local sMin, sMax = if lite then -1 else -2, if lite then 0 else 1
				for s = sMin, sMax do
					local off = (s + 0.5) * 5.2
					local stripe = if axis == 1 then CFrame.new(roadAt + off, y, a0 + 3) else CFrame.new(a0 + 3, y, roadAt + off)
					part(paint, if axis == 1 then Vector3.new(2.6, 0.12, 5) else Vector3.new(5, 0.12, 2.6), stripe, Color3.fromRGB(240, 240, 235))
				end
			end
			task.wait()
		end
	end
	-- Corner things: a street light on most corners, a hydrant, a stop sign, a parked car along some blocks.
	local things = Instance.new("Folder")
	things.Name = "Street"
	things.Parent = view
	local prob = if lite then MOBILE_SHARE else 1
	for i = k0x, k1x do
		for j = k0z, k1z do
			if partsBuilt >= partBudget then
				break
			end
			local cx, cz = i * B + walk - 3, j * B + walk - 3
			local cornerY = floorAt(cx, cz)
			if cornerY > SURFACE - 10 then
				continue -- skip dry/shallow island slopes
			end
			local corner = Vector3.new(cx, cornerY, cz)
			if rng:NextNumber() < 0.8 * prob then
				builders.StreetLight(things, CFrame.new(corner) * CFrame.Angles(0, math.rad(45), 0), rng)
			end
			if rng:NextNumber() < 0.4 * prob then
				local hx, hz = cx + 6, cz
				builders.Hydrant(things, CFrame.new(hx, floorAt(hx, hz), hz), rng)
			end
			if rng:NextNumber() < 0.35 * prob then
				local sx, sz = cx, cz + 7
				builders.StopSign(things, CFrame.new(sx, floorAt(sx, sz), sz), rng)
			end
			if rng:NextNumber() < 0.5 * prob then
				local swept = rng:NextNumber() < 0.3
				local px, pz = i * B + half - 4, j * B + B / 2
				local py = floorAt(px, pz)
				if py <= SURFACE - 10 then
					builders.Car(things, CFrame.new(px, py, pz) * CFrame.Angles(0, if swept then rng:NextNumber(0, 6.28) else 0, 0), rng)
				end
			end
			if rng:NextNumber() < 0.3 * prob then
				local tx, tz = cx + 2, cz + 12
				builders.TrashCan(things, CFrame.new(tx, floorAt(tx, tz), tz), rng)
			end
		end
		if partsBuilt >= partBudget then
			break
		end
		task.wait()
	end
end

local function placeThings(origin: Vector3, rng: Random, lite: boolean, radius: number)
	local folder = Instance.new("Folder")
	folder.Name = "Areas"
	folder.Parent = view
	local perPlace = if lite then 5 else 10
	local thingCut = if lite then 3 else 6
	local maxPlaceDist = if lite then radius * 2.4 else math.huge
	for _, entry in Places.List() do
		if partsBuilt >= partBudget then
			break
		end
		local theme = AREA[entry.Name]
		if not theme then
			continue
		end
		local centre = (Places.TownOf(myRaft()) or origin) + Places.Offset(entry.Bearing, entry.Distance)
		if (Vector3.new(centre.X, 0, centre.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude > maxPlaceDist then
			continue
		end
		local ring = Places.Radius(entry) + 10
		for n = 1, perPlace do
			if partsBuilt >= partBudget then
				break
			end
			local a = rng:NextNumber(0, math.pi * 2)
			local d = ring + rng:NextNumber(0, 40)
			local ax, az = centre.X + math.cos(a) * d, centre.Z + math.sin(a) * d
			local ay = floorAt(ax, az)
			local at = Vector3.new(ax, ay, az)
			if (Vector3.new(at.X, 0, at.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude < 40 then
				continue -- not right under the raft
			end
			if n <= thingCut then
				if ay <= SURFACE - 10 then
					local kind = theme.things[rng:NextInteger(1, #theme.things)]
					builders[kind](folder, CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng)
				end
			else
				lifeAt(folder, theme.life[rng:NextInteger(1, #theme.life)], at, rng)
			end
		end
		task.wait()
	end
	-- Vibrant Golden Kelp, Brain/Staghorn Coral, Algae, Seagrass, Sea Lions, Manta Rays, Turtles, Sharks, Mutated Sea Critters & Bubble Vents!
	local ambientCount = if lite then (C.LiteAmbientCount or 90) else (C.AmbientCount or 220)
	local kinds = { "School", "School", "Coral", "Coral", "Algae", "Algae", "Seaweed", "Seaweed", "SeaLion", "MantaRay", "SeaTurtle", "PatrolShark", "AbyssalMonster", "BubbleVent", "Crab", "Jelly", "Starfish", "MutantPuffer", "GlowingSnapper" }
	for _ = 1, ambientCount do
		if partsBuilt >= partBudget then
			break
		end
		local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(26, radius)
		local ax, az = origin.X + math.cos(a) * d, origin.Z + math.sin(a) * d
		local at = Vector3.new(ax, floorAt(ax, az), az)
		lifeAt(folder, kinds[rng:NextInteger(1, #kinds)], at, rng)
	end
end

local builtFor: string? = nil
local builtPos: Vector3? = nil
local function rebuild()
	local raft = myRaft()
	local rx, rz = raft and raft:GetAttribute("OriginX"), raft and raft:GetAttribute("OriginZ")
	if typeof(rx) ~= "number" or typeof(rz) ~= "number" then
		return
	end
	local cam = workspace.CurrentCamera
	local focusPos = if cam then Vector3.new(cam.CFrame.Position.X, 0, cam.CFrame.Position.Z) else Vector3.new(rx, 0, rz)
	local snapX = math.floor(focusPos.X / 120 + 0.5) * 120
	local snapZ = math.floor(focusPos.Z / 120 + 0.5) * 120
	local lite = isMobileOrLite()
	local key = `{snapX},{snapZ},{if lite then 1 else 0}`
	if key == builtFor or (builtPos and (focusPos - builtPos).Magnitude < 135) then
		return
	end
	builtFor = key
	builtPos = Vector3.new(snapX, 0, snapZ)
	partsBuilt = 0
	partBudget = if lite then MOBILE_PART_BUDGET else DESKTOP_PART_BUDGET
	local radius = math.floor(C.ViewRadius * (if lite then MOBILE_SHARE else 1))
	FishSchools.Clear()
	view:ClearAllChildren()
	table.clear(movers)
	table.clear(swayPlants)
	local origin = Vector3.new(snapX, 0, snapZ)
	local rng = Random.new(math.floor(math.abs(snapX) * 31 + math.abs(snapZ) + 17))
	measureFloor(origin)
	paintRoads(origin, rng, lite, radius)
	placeThings(origin, rng, lite, radius)
end

-- Life moves only when you are close (phones; mobile/LiteMode throttles cadence to 0.25s vs 0.12s desktop).
-- Crabs (creature life pass 2026-12-11): scuttle sideways in quick bursts with skittering legs, then stop and look
-- about; when you come close they raise both claws and snap them.
local CRAB = Config.CREATURE_LIFE.Crab
local t = 0
local animAccum = 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	animAccum += dt
	local lite = isMobileOrLite()
	local step = if lite then MOBILE_ANIM_STEP else DESKTOP_ANIM_STEP
	if animAccum < step then
		return
	end
	animAccum = 0
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local here = cam.CFrame.Position
	local reach = if lite then (C.LiteAnimReach or 85) else (C.AnimReach or 175)
	local reachSq = reach * reach
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local me = if root then root.Position else here
	for _, m in movers do
		if m.model.Parent == nil or not m.offsets then
			continue
		end
		local diff = m.centre - here
		if diff.X * diff.X + diff.Y * diff.Y + diff.Z * diff.Z > reachSq then
			continue
		end
		local a = m.phase + t * m.speed
		local base: CFrame
		if m.kind == "Crab" then
			-- a burst: each step it moves for the first Burst share, then rests
			local step = math.floor(a)
			local f = (a - step) / CRAB.Burst
			local moving = f < 1
			local along = step + (if moving then f * f * (3 - 2 * f) else 1)
			local pos = m.centre + Vector3.new(math.sin(along * 1.7) * m.r, 0.4, 0)
			local scuttle = if moving then math.sin(f * math.pi) else 0
			local near = (me - pos).Magnitude < CRAB.ClawNear
			local look = if moving then 0 else math.sin(t * 1.3 + m.phase) * 0.35 * math.max(0, math.sin(a * 2))
			base = CFrame.new(pos + Vector3.new(0, math.abs(math.sin(t * 30)) * 0.12 * scuttle, 0))
				* CFrame.Angles(0, look, math.sin(t * 30) * 0.06 * scuttle)
			local roles = m.roles or {}
			for i, p in m.parts do
				local o = m.offsets[i]
				local role = roles[i]
				local side = if o.X < 0 then -1 else 1
				if role == "Leg" then
					p.CFrame = base * o * CFrame.Angles(0, math.sin(t * 32 + i) * 0.5 * scuttle, side * (0.25 + math.sin(t * 32 + i * 2) * 0.3 * scuttle))
				elseif role == "Claw" then
					local snap = if near then math.abs(math.sin(t * 9 + side)) else 0
					p.CFrame = base * o * CFrame.new(side * (if near then 0.2 else 0), if near then 0.9 + snap * 0.2 else 0, 0)
						* CFrame.Angles(if near then -0.5 - snap * 0.4 else 0, 0, 0)
				elseif role == "Eye" then
					p.CFrame = base * o * CFrame.Angles(math.sin(t * 2.3 + m.phase + side) * 0.25, 0, side * 0.1)
				else
					p.CFrame = base * o
				end
			end
		elseif m.kind == "Jelly" then
			local s = math.sin(a * 1.5)
			base = CFrame.new(m.centre + Vector3.new(math.sin(a * 0.3) * 3, s * 2, math.cos(a * 0.3) * 3))
			for i, p in m.parts do
				p.CFrame = base * m.offsets[i] * (if i > 1 then CFrame.Angles(math.sin(t * 2 + i) * 0.2, 0, 0) else CFrame.new())
			end
			m.parts[1].Size = Vector3.new(2.6 + s * 0.3, 1.6 - s * 0.2, 2.6 + s * 0.3)
		elseif m.kind == "SeaLion" then
			local ox = math.cos(a) * m.r
			local oz = math.sin(a) * m.r
			local oy = math.sin(a * 2.0) * 2.5
			local nx = math.cos(a + 0.08) * m.r
			local nz = math.sin(a + 0.08) * m.r
			local ny = math.sin((a + 0.08) * 2.0) * 2.5
			base = CFrame.lookAt(m.centre + Vector3.new(ox, oy, oz), m.centre + Vector3.new(nx, ny, nz))
			local flap = math.sin(t * 4.2 + m.phase) * 0.35
			local roles = m.roles or {}
			for i, p in m.parts do
				local role = roles[i]
				if role == "FlipperL" then
					p.CFrame = base * m.offsets[i] * CFrame.Angles(0, 0.35, -0.2 + flap)
				elseif role == "FlipperR" then
					p.CFrame = base * m.offsets[i] * CFrame.Angles(0, -0.35, 0.2 - flap)
				else
					p.CFrame = base * m.offsets[i]
				end
			end
		elseif m.kind == "MantaRay" or m.kind == "SeaTurtle" then
			local ox = math.cos(a) * m.r
			local oz = math.sin(a) * m.r
			local oy = math.sin(a * 1.6) * 2.0
			local nx = math.cos(a + 0.08) * m.r
			local nz = math.sin(a + 0.08) * m.r
			local ny = math.sin((a + 0.08) * 1.6) * 2.0
			base = CFrame.lookAt(m.centre + Vector3.new(ox, oy, oz), m.centre + Vector3.new(nx, ny, nz))
			local flap = math.sin(t * 2.8 + m.phase) * 0.28
			local roles = m.roles or {}
			for i, p in m.parts do
				local role = roles[i]
				if role == "WingL" or role == "FlipperL" then
					p.CFrame = base * m.offsets[i] * CFrame.Angles(0, 0, flap)
				elseif role == "WingR" or role == "FlipperR" then
					p.CFrame = base * m.offsets[i] * CFrame.Angles(0, 0, -flap)
				else
					p.CFrame = base * m.offsets[i]
				end
			end
		elseif m.kind == "PatrolShark" or m.kind == "GlowingSnapper" or m.kind == "MutantPuffer" then
			local ox = math.cos(a) * m.r
			local oz = math.sin(a) * m.r
			local bob = if m.kind == "MutantPuffer" then math.sin(a * 2.2) * 1.4 else 0
			local nx = math.cos(a + 0.08) * m.r
			local nz = math.sin(a + 0.08) * m.r
			local nbob = if m.kind == "MutantPuffer" then math.sin((a + 0.08) * 2.2) * 1.4 else 0
			base = CFrame.lookAt(m.centre + Vector3.new(ox, bob, oz), m.centre + Vector3.new(nx, nbob, nz))
			local wag = math.sin(t * 5.0 + m.phase) * 0.28
			local flap = math.sin(t * 4.0 + m.phase) * 0.25
			local roles = m.roles or {}
			for i, p in m.parts do
				local role = roles[i]
				if role == "Tail" then
					p.CFrame = base * m.offsets[i] * CFrame.Angles(0, wag, 0)
				elseif role == "WingL" then
					p.CFrame = base * m.offsets[i] * CFrame.Angles(0, flap, 0)
				elseif role == "WingR" then
					p.CFrame = base * m.offsets[i] * CFrame.Angles(0, -flap, 0)
				else
					p.CFrame = base * m.offsets[i]
				end
			end
		end
	end
	for _, list in { swayPlants, biomeSwayPlants } do
		for i = #list, 1, -1 do
			local item = list[i]
			if item.part.Parent == nil then
				table.remove(list, i)
				continue
			end
			local diff = item.anchorCF.Position - here
			if diff.X * diff.X + diff.Y * diff.Y + diff.Z * diff.Z > reachSq then
				continue
			end
			local wave = math.sin(t * 1.45 + item.phase)
			local bendX = wave * item.amp
			local bendZ = math.cos(t * 1.12 + item.phase * 0.7) * (item.amp * 0.65)
			item.part.CFrame = item.anchorCF * CFrame.Angles(bendX, 0, bendZ) * CFrame.new(0, item.halfH, 0)
		end
	end
end)

local function tryHookBiomeKelp(inst: Instance)
	if inst:IsA("BasePart") and not biomeKelpHooked[inst] then
		local mName = inst.Parent and inst.Parent.Name or ""
		if inst.Name == "GiantGoldenKelp" or mName == "UnderwaterGoldenKelp" then
			biomeKelpHooked[inst] = true
			registerSway(biomeSwayPlants, inst, inst.CFrame, math.max(2, inst.Size.Y), 0.13)
		end
	end
end

local function watchUnderwaterBiomes(uw: Instance)
	for _, d in uw:GetDescendants() do
		tryHookBiomeKelp(d)
	end
	uw.DescendantAdded:Connect(tryHookBiomeKelp)
end
local existingUW = workspace:FindFirstChild("UnderwaterBiomes")
if existingUW then
	watchUnderwaterBiomes(existingUW)
end
workspace.ChildAdded:Connect(function(child)
	if child.Name == "UnderwaterBiomes" then
		watchUnderwaterBiomes(child)
	end
end)

task.spawn(function()
	ReplicatedStorage:WaitForChild("MapTemplates", 30)
	while true do
		if player:GetAttribute("InLobby") ~= true then
			rebuild()
		end
		task.wait(2)
	end
end)
