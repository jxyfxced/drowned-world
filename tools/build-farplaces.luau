-- Builds three FAR places out on open water (A-AI 2026-12-11, brother A: "bigger map of water"; story.md "Far places"):
--   Map.Act1.DeepwellRig  (S, open Gulf)  the drilling rig from the opening movie, crew quarters + control room to loot
--   Map.Act1.Causeway     (E, the road)   the broken highway bridge east, toll booth + a stuck Deepwell truck to loot
--   Map.Act1.ShrimpDocks  (W, the coast)  Captain Lou's old shrimp docks, fish market + ice house to loot
-- Run in Edit (test place first, then Drowned World). Replaces each model if it is there. Sea line = Y 0. Each is built
-- with its deck-facing side at -Z, then turned to face the deck (same as tools/build-palmetto.luau). No scripts.
-- MESH: Studio AI meshes (assets.md); "" = the plain-part look.
local AssetService = game:GetService("AssetService")

local MESH = {
	Trawler = { Mesh = "74202051182239", Texture = "129685429846045", Size = Vector3.new(10, 7.18, 10.3) * 2.1 },
	Truck = { Mesh = "129680193242372", Texture = "98675348939396", Size = Vector3.new(5.66, 9, 9.61) * 1.4 },
	Car = { Mesh = "79631677986038", Texture = "96772704213598", Size = Vector3.new(3.59, 5, 5.26) * 1.7 },
	Rig = { Mesh = "134899893311356", Texture = "120896231948513", Size = Vector3.new(9.08, 28.17, 12) * 1.15 }, -- the derrick tower
}

local function part(name, size, cf, color, material, parent, cls)
	local p = Instance.new(cls or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function cyl(name, a, b, d, color, material, parent)
	local len = (b - a).Magnitude
	local p = part(name, Vector3.new(len, d, d), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), color, material, parent)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local function beam(name, a, b, w, color, material, parent)
	return part(name, Vector3.new(w, w, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material, parent)
end
local function mesh(look, cf, name, parent): Instance?
	if look.Mesh == "" then
		return nil
	end
	local ok, m = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok then
		return nil
	end
	m.TextureContent = Content.fromUri("rbxassetid://" .. look.Texture)
	m.Name = name
	m.Anchored = true
	if look.Size then
		m.Size = look.Size
	end
	m.CFrame = cf
	m.Parent = parent
	return m
end
local function paint(p, face, text, color, bg)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 1
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = if bg then 0 else 1
	if bg then
		t.BackgroundColor3 = bg
	end
	t.Text = text
	t.TextColor3 = color
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.06, 0), UDim.new(0.06, 0)
	pad.Parent = t
end
-- A room you can break into: 4 plain walls + a roof, as a Model named name (a break-in cuts a hole in a wall).
local function room(parent, name, at, w, d, h, color, roofColor, winColor)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	local t = 0.8
	part("WallFront", Vector3.new(w, h, t), CFrame.new(at + Vector3.new(0, h / 2, -d / 2 + t / 2)), color, Enum.Material.SmoothPlastic, m)
	part("WallBack", Vector3.new(w, h, t), CFrame.new(at + Vector3.new(0, h / 2, d / 2 - t / 2)), color, Enum.Material.SmoothPlastic, m)
	part("WallLeft", Vector3.new(t, h, d - 2 * t), CFrame.new(at + Vector3.new(-w / 2 + t / 2, h / 2, 0)), color, Enum.Material.SmoothPlastic, m)
	part("WallRight", Vector3.new(t, h, d - 2 * t), CFrame.new(at + Vector3.new(w / 2 - t / 2, h / 2, 0)), color, Enum.Material.SmoothPlastic, m)
	part("Roof", Vector3.new(w + 1, 0.8, d + 1), CFrame.new(at + Vector3.new(0, h + 0.4, 0)), roofColor, Enum.Material.Metal, m)
	for _, x in { -w / 4, w / 4 } do -- two windows on the front
		local win = part("Window", Vector3.new(w / 4, h / 3, 0.2), CFrame.new(at + Vector3.new(x, h * 0.6, -d / 2 - 0.05)), winColor, Enum.Material.Glass, m)
		win.Transparency = 0.2
	end
	return m
end
local function newPlace(name, centre)
	local act = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Act1")
	assert(act, "no Workspace.Map.Act1")
	local old = act:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = act
	return m
end
local function faceDeck(m, C, bearing)
	local east = -Vector3.new(1, 0, 0.35).Unit
	local north = Vector3.new(east.Z, 0, -east.X)
	local r = math.rad(bearing)
	local toward = -(north * math.cos(r) + east * math.sin(r))
	local turn = CFrame.lookAt(C, C + toward) -- -Z of the place = toward the deck
	m:PivotTo(turn * CFrame.new(C):Inverse() * m:GetPivot())
end

local RUST = Color3.fromRGB(236, 168, 42) -- rig yellow
local STEEL = Color3.fromRGB(150, 156, 164)
local WHITE = Color3.fromRGB(245, 245, 240)
local RED = Color3.fromRGB(220, 60, 50)
local NAVY = Color3.fromRGB(30, 60, 110)
local GLASS = Color3.fromRGB(60, 110, 150)
local WOOD = Color3.fromRGB(160, 118, 76)
local WOOD_DARK = Color3.fromRGB(116, 82, 52)
local CONCRETE = Color3.fromRGB(196, 192, 184)
local SIGN_GREEN = Color3.fromRGB(20, 120, 70)
local ORANGE = Color3.fromRGB(250, 140, 30)

----------------------------------------------------------------------------------------------------------------
-- 1. Deepwell Rig 7 (Bearing 195)
do
	local C = Vector3.new(5300, 0, 5600)
	local m = newPlace("DeepwellRig", C)
	local D = 22 -- deck top
	for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		cyl("Leg", C + Vector3.new(s[1] * 18, -24, s[2] * 18), C + Vector3.new(s[1] * 18, D, s[2] * 18), 5, RUST, Enum.Material.Metal, m)
	end
	for _, pair in { { { -1, -1 }, { 1, -1 } }, { { -1, 1 }, { 1, 1 } }, { { -1, -1 }, { -1, 1 } }, { { 1, -1 }, { 1, 1 } } } do
		local a, b = pair[1], pair[2]
		beam("Brace", C + Vector3.new(a[1] * 18, 2, a[2] * 18), C + Vector3.new(b[1] * 18, 14, b[2] * 18), 1.2, RUST, Enum.Material.Metal, m)
	end
	local deck = part("Deck", Vector3.new(50, 1.5, 50), CFrame.new(C + Vector3.new(0, D - 0.75, 0)), STEEL, Enum.Material.DiamondPlate, m)
	deck.Name = "Deck"
	-- rails round the deck, with the ladder gap at the front middle
	for _, r in { { Vector3.new(0, 0, 24.6), Vector3.new(50, 0.4, 0.4) }, { Vector3.new(-24.6, 0, 0), Vector3.new(0.4, 0.4, 50) }, { Vector3.new(24.6, 0, 0), Vector3.new(0.4, 0.4, 50) },
		{ Vector3.new(-14.5, 0, -24.6), Vector3.new(21, 0.4, 0.4) }, { Vector3.new(14.5, 0, -24.6), Vector3.new(21, 0.4, 0.4) } } do
		part("Rail", r[2], CFrame.new(C + Vector3.new(0, D + 3, 0) + r[1]), RED, Enum.Material.Metal, m)
	end
	-- a boat landing at the water and a ladder up the front
	part("Landing", Vector3.new(12, 1, 7), CFrame.new(C + Vector3.new(0, 0.6, -29)), WOOD, Enum.Material.WoodPlanks, m)
	local ladder = part("Ladder", Vector3.new(2, D + 1, 2), CFrame.new(C + Vector3.new(0, D / 2, -26)), RED, Enum.Material.Metal, m, "TrussPart")
	ladder.Style = Enum.Style.AlternatingSupports
	-- the drill pipe down into the sea
	cyl("DrillPipe", C + Vector3.new(6, -30, 6), C + Vector3.new(6, D, 6), 2, Color3.fromRGB(60, 60, 66), Enum.Material.Metal, m)
	-- the derrick (Studio AI), or a lattice tower
	local derrick = mesh(MESH.Rig, CFrame.new(C + Vector3.new(6, D + MESH.Rig.Size.Y / 2, 6)), "Derrick", m)
	if not derrick then
		for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			beam("DerrickPost", C + Vector3.new(6 + s[1] * 5, D, 6 + s[2] * 5), C + Vector3.new(6 + s[1] * 1.4, D + 32, 6 + s[2] * 1.4), 0.8, RED, Enum.Material.Metal, m)
		end
		part("CrownBlock", Vector3.new(4, 2, 4), CFrame.new(C + Vector3.new(6, D + 33, 6)), WHITE, Enum.Material.Metal, m)
	end
	local logo = part("LogoBoard", Vector3.new(20, 4, 0.4), CFrame.new(C + Vector3.new(6, D + 11, -2)), NAVY, Enum.Material.SmoothPlastic, m)
	paint(logo, Enum.NormalId.Front, "DEEPWELL", WHITE)
	-- crew quarters (loot) and the control room (loot) with the last log on its wall
	room(m, "CrewQuarters", C + Vector3.new(-13, D, 12), 18, 12, 9, WHITE, ORANGE, GLASS)
	local control = room(m, "ControlRoom", C + Vector3.new(-13, D, -10), 14, 10, 8, Color3.fromRGB(110, 170, 220), WHITE, GLASS)
	local log = part("LogBoard", Vector3.new(11, 5, 0.3), CFrame.new(C + Vector3.new(-13, D + 4.2, -15.3)), Color3.fromRGB(250, 248, 235), Enum.Material.SmoothPlastic, control.Parent)
	paint(log, Enum.NormalId.Front, "RIG 7 · MARCH 14 · 2:14 PM\nDRILL HIT WATER AT 31,000 FT\nALL CREW TO BOATS · SAIL EAST\nDO NOT RADIO THE TOWN", Color3.fromRGB(40, 40, 50))
	-- helipad on stilts, the dead flare boom, a crane
	part("Helipad", Vector3.new(18, 1, 18), CFrame.new(C + Vector3.new(16, D + 6, -14)), Color3.fromRGB(70, 150, 90), Enum.Material.Concrete, m)
	local h = part("HelipadH", Vector3.new(10, 0.1, 10), CFrame.new(C + Vector3.new(16, D + 6.55, -14)), Color3.fromRGB(70, 150, 90), Enum.Material.Concrete, m)
	paint(h, Enum.NormalId.Top, "H", WHITE)
	for _, s in { -1, 1 } do
		part("HelipadPost", Vector3.new(1, 6, 1), CFrame.new(C + Vector3.new(16 + s * 7, D + 3, -14 + s * 7)), RUST, Enum.Material.Metal, m)
	end
	part("HelipadStairs", Vector3.new(4, 1, 12), CFrame.new(C + Vector3.new(16, D + 3, -1)) * CFrame.Angles(math.rad(28), 0, 0), STEEL, Enum.Material.DiamondPlate, m)
	beam("FlareBoom", C + Vector3.new(22, D, 20), C + Vector3.new(40, D + 18, 36), 1.4, RUST, Enum.Material.Metal, m)
	cyl("FlareTip", C + Vector3.new(40, D + 17, 36), C + Vector3.new(40, D + 20.5, 36), 2.6, Color3.fromRGB(60, 56, 54), Enum.Material.Metal, m)
	cyl("CraneBase", C + Vector3.new(18, D, 16), C + Vector3.new(18, D + 6, 16), 4, RUST, Enum.Material.Metal, m)
	beam("CraneArm", C + Vector3.new(18, D + 6, 16), C + Vector3.new(30, D + 16, 2), 1.2, RUST, Enum.Material.Metal, m)
	for i, at in { Vector3.new(4, D + 1.5, -18), Vector3.new(7, D + 1.5, -19), Vector3.new(-2, D + 1.5, 20) } do
		cyl("Barrel", C + at - Vector3.new(0, 1.5, 0), C + at + Vector3.new(0, 1.5, 0), 2.4, if i == 2 then RED else Color3.fromRGB(60, 110, 200), Enum.Material.Metal, m)
	end
	local ring = part("LifeRing", Vector3.new(0.6, 3, 3), CFrame.new(C + Vector3.new(-6, D + 3.5, -24.4)) * CFrame.Angles(0, math.rad(90), 0), ORANGE, Enum.Material.SmoothPlastic, m)
	ring.Shape = Enum.PartType.Cylinder
	faceDeck(m, C, 195)
end

----------------------------------------------------------------------------------------------------------------
-- 2. The Causeway (Bearing 88): the highway bridge east, broken in the middle; -Z = the deck end (west)
do
	local C = Vector3.new(5800, 0, 5600)
	local m = newPlace("Causeway", C)
	local Y = 6 -- road top
	local function span(z0, z1, tilt, name, drop)
		local mid = (z0 + z1) / 2
		local cf = CFrame.new(C + Vector3.new(0, Y - 1 + (drop or 0), mid)) * CFrame.Angles(math.rad(tilt or 0), 0, 0)
		local road = part(name or "Road", Vector3.new(24, 2, z1 - z0), cf, CONCRETE, Enum.Material.Concrete, m)
		part("LaneLine", Vector3.new(0.5, 0.05, z1 - z0 - 2), cf * CFrame.new(0, 1.03, 0), Color3.fromRGB(250, 210, 60), Enum.Material.SmoothPlastic, m)
		for _, x in { -11.4, 11.4 } do
			part("Barrier", Vector3.new(1.2, 1.8, z1 - z0), cf * CFrame.new(x, 1.9, 0), CONCRETE, Enum.Material.Concrete, m)
		end
		return road
	end
	-- the ramp up from the water at the deck end, then the spans
	local rampLen = 30
	local ramp = part("Ramp", Vector3.new(24, 2, rampLen), CFrame.new(C + Vector3.new(0, Y / 2 - 2, -100 - rampLen / 2 + 2)) * CFrame.Angles(math.rad(-14), 0, 0), CONCRETE, Enum.Material.Concrete, m)
	ramp.Name = "Ramp"
	span(-100, -60)
	span(-60, -20)
	span(-20, 20)
	span(26, 66, -16, "FallenSpan", -5.5) -- the broken span: its far end still on its pillar, the broken end in the sea
	span(70, 110)
	for _, z in { -60, -20, 20, 70, 110 } do
		for _, x in { -8, 8 } do
			cyl("Pillar", C + Vector3.new(x, -20, z), C + Vector3.new(x, Y - 2, z), 3.4, CONCRETE, Enum.Material.Concrete, m)
		end
	end
	part("Rebar", Vector3.new(20, 0.4, 4), CFrame.new(C + Vector3.new(0, Y - 1, 21.5)), Color3.fromRGB(120, 70, 50), Enum.Material.CorrodedMetal, m)
	-- the sign gantry over the road and the road-closed sign
	for _, x in { -12.5, 12.5 } do
		part("GantryPost", Vector3.new(1, 12, 1), CFrame.new(C + Vector3.new(x, Y + 6, -70)), STEEL, Enum.Material.Metal, m)
	end
	part("GantryBar", Vector3.new(26, 1, 1), CFrame.new(C + Vector3.new(0, Y + 12, -70)), STEEL, Enum.Material.Metal, m)
	local green = part("HighwaySign", Vector3.new(16, 5, 0.4), CFrame.new(C + Vector3.new(0, Y + 9.5, -70.6)), SIGN_GREEN, Enum.Material.SmoothPlastic, m)
	paint(green, Enum.NormalId.Front, "MAINLAND · EAST\nSUNNY BAY CAUSEWAY", WHITE)
	part("SignLeg", Vector3.new(0.4, 4, 0.4), CFrame.new(C + Vector3.new(-6, Y + 2, -88)), STEEL, Enum.Material.Metal, m)
	local closed = part("ClosedSign", Vector3.new(7, 4, 0.3), CFrame.new(C + Vector3.new(-6, Y + 5, -88.2)), ORANGE, Enum.Material.SmoothPlastic, m)
	paint(closed, Enum.NormalId.Front, "BRIDGE CLOSED · MARCH 14\nDEEPWELL TRUCKS ONLY", Color3.fromRGB(30, 30, 30))
	-- lamp posts
	for _, z in { -90, -40, 10, 90 } do
		part("Lamp", Vector3.new(0.5, 9, 0.5), CFrame.new(C + Vector3.new(11.6, Y + 4.5, z)), STEEL, Enum.Material.Metal, m)
		part("LampHead", Vector3.new(2.4, 0.6, 1), CFrame.new(C + Vector3.new(10.6, Y + 9, z)), Color3.fromRGB(255, 240, 190), Enum.Material.Neon, m)
	end
	-- the toll booth (loot)
	local booth = room(m, "TollBooth", C + Vector3.new(-5, Y, -48), 6, 6, 7, WHITE, RED, GLASS)
	part("TollArm", Vector3.new(0.4, 0.4, 9), CFrame.new(C + Vector3.new(1, Y + 3, -52)) * CFrame.Angles(0, math.rad(90), math.rad(20)), RED, Enum.Material.SmoothPlastic, booth)
	-- cars left on the road
	local function car(at, yaw, color)
		local cf = CFrame.new(C + at) * CFrame.Angles(0, math.rad(yaw), 0)
		if mesh(MESH.Car, cf * CFrame.new(0, Y + MESH.Car.Size.Y / 2, 0), "Car", m) then
			return
		end
		part("CarBody", Vector3.new(5, 2, 10), cf * CFrame.new(0, Y + 1.4, 0), color, Enum.Material.SmoothPlastic, m)
		part("CarTop", Vector3.new(4.4, 1.8, 5), cf * CFrame.new(0, Y + 3.3, 0.5), Color3.fromRGB(70, 90, 110), Enum.Material.Glass, m)
	end
	car(Vector3.new(5, 0, -30), 8, Color3.fromRGB(60, 150, 220))
	car(Vector3.new(-6, 0, 0), -12, Color3.fromRGB(240, 200, 60))
	car(Vector3.new(5, 0, 85), 170, Color3.fromRGB(230, 80, 70))
	-- the Deepwell truck stuck on the fallen span, full of the town's water pumps (loot)
	local truck = Instance.new("Model")
	truck.Name = "StuckTruck"
	truck.Parent = m
	local tcf = CFrame.new(C + Vector3.new(-4, Y - 6.8, 40)) * CFrame.Angles(math.rad(-16), math.rad(6), 0) -- sliding down the span
	if not mesh(MESH.Truck, tcf * CFrame.new(0, MESH.Truck.Size.Y / 2 - 1.4, 0), "TruckLook", truck) then
		part("Box", Vector3.new(7, 7, 12), tcf * CFrame.new(0, 4.5, 2), WHITE, Enum.Material.SmoothPlastic, truck)
		part("Cab", Vector3.new(7, 5, 5), tcf * CFrame.new(0, 3.5, -7), Color3.fromRGB(60, 110, 200), Enum.Material.SmoothPlastic, truck)
	end
	local side = part("TruckLogo", Vector3.new(0.3, 3, 9), tcf * CFrame.new(-4.2, 5, 2), NAVY, Enum.Material.SmoothPlastic, truck)
	paint(side, Enum.NormalId.Left, "DEEPWELL", WHITE)
	faceDeck(m, C, 88)
end

----------------------------------------------------------------------------------------------------------------
-- 3. Batiste Shrimp Co. docks (Bearing 268): -Z = the water side toward the deck
do
	local C = Vector3.new(6300, 0, 5600)
	local m = newPlace("ShrimpDocks", C)
	local Y = 3 -- dock top
	local function deck(name, size, at)
		part(name, Vector3.new(size.X, 1, size.Z), CFrame.new(C + at + Vector3.new(0, Y - 0.5, 0)), WOOD, Enum.Material.WoodPlanks, m)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				cyl("Piling", C + at + Vector3.new(sx * (size.X / 2 - 1), -10, sz * (size.Z / 2 - 1)), C + at + Vector3.new(sx * (size.X / 2 - 1), Y + 1.5, sz * (size.Z / 2 - 1)), 1.4, WOOD_DARK, Enum.Material.Wood, m)
			end
		end
	end
	deck("MainDock", Vector3.new(70, 0, 12), Vector3.new(0, 0, -6)) -- along the water
	deck("Yard", Vector3.new(50, 0, 26), Vector3.new(0, 0, 18)) -- the market yard behind
	for _, x in { -28, 28 } do
		deck("Finger", Vector3.new(6, 0, 26), Vector3.new(x, 0, -25)) -- piers out into the water, boats between
	end
	part("Ramp", Vector3.new(10, 1, 12), CFrame.new(C + Vector3.new(0, Y / 2 - 1.5, -16)) * CFrame.Angles(math.rad(-22), 0, 0), WOOD, Enum.Material.WoodPlanks, m)
	-- the fish market (loot), sign over it, the ice house (loot)
	local market = room(m, "FishMarket", C + Vector3.new(-8, Y, 20), 22, 14, 10, Color3.fromRGB(150, 214, 230), Color3.fromRGB(200, 200, 205), GLASS)
	local sign = part("MarketSign", Vector3.new(20, 4, 0.4), CFrame.new(C + Vector3.new(-8, Y + 12.6, 12.8)), RED, Enum.Material.SmoothPlastic, market.Parent)
	paint(sign, Enum.NormalId.Front, "BATISTE SHRIMP CO.\nFRESH GULF SHRIMP", WHITE)
	local ice = room(m, "IceHouse", C + Vector3.new(16, Y, 22), 10, 10, 9, WHITE, Color3.fromRGB(80, 160, 220), GLASS)
	local iceSign = part("IceSign", Vector3.new(6, 2.4, 0.3), CFrame.new(C + Vector3.new(16, Y + 7.2, 16.8)), Color3.fromRGB(80, 160, 220), Enum.Material.SmoothPlastic, ice.Parent)
	paint(iceSign, Enum.NormalId.Front, "ICE", WHITE)
	-- Lou's chalkboard by the ramp
	part("BoardLeg", Vector3.new(0.3, 4, 0.3), CFrame.new(C + Vector3.new(7, Y + 2, -9)), WOOD_DARK, Enum.Material.Wood, m)
	local chalk = part("LouBoard", Vector3.new(6, 3.6, 0.3), CFrame.new(C + Vector3.new(7, Y + 4.4, -9.2)), Color3.fromRGB(40, 60, 50), Enum.Material.Slate, m)
	paint(chalk, Enum.NormalId.Front, "GONE SHRIMPIN' · MARCH 14\nBACK BY DARK  - LOU", WHITE)
	-- net racks, crab traps, barrels
	for i, x in { -26, -18 } do
		part("NetPost", Vector3.new(0.5, 7, 0.5), CFrame.new(C + Vector3.new(x, Y + 3.5, 8)), WOOD_DARK, Enum.Material.Wood, m)
		if i == 2 then
			local net = part("Net", Vector3.new(8, 5, 0.2), CFrame.new(C + Vector3.new(-22, Y + 4, 8)), Color3.fromRGB(60, 150, 90), Enum.Material.Fabric, m)
			net.Transparency = 0.35
		end
	end
	for i, at in { Vector3.new(24, 0, -4), Vector3.new(26.5, 0, -4), Vector3.new(25.2, 2, -4), Vector3.new(30, 0, 6) } do
		part("CrabTrap", Vector3.new(2.4, 2, 2.4), CFrame.new(C + at + Vector3.new(0, Y + 1, 0)), if i % 2 == 0 then Color3.fromRGB(240, 200, 60) else Color3.fromRGB(230, 90, 60), Enum.Material.DiamondPlate, m)
	end
	-- two shrimp boats in the slips; the second one half sunk
	local function boat(at, yaw, tilt, name)
		local cf = CFrame.new(C + at) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(tilt), 0, math.rad(tilt * 0.6))
		if mesh(MESH.Trawler, cf * CFrame.new(0, MESH.Trawler.Size.Y / 2 - 3, 0), name, m) then
			return
		end
		part(name .. "Hull", Vector3.new(8, 4, 22), cf * CFrame.new(0, 1, 0), WHITE, Enum.Material.Wood, m)
		part(name .. "Stripe", Vector3.new(8.1, 0.8, 22.1), cf * CFrame.new(0, 2.4, 0), RED, Enum.Material.SmoothPlastic, m)
		part(name .. "Cabin", Vector3.new(5, 4, 5), cf * CFrame.new(0, 5, 3), WHITE, Enum.Material.SmoothPlastic, m)
		beam(name .. "Boom", cf * Vector3.new(0, 5, -2), cf * Vector3.new(0, 14, -4), 0.5, WOOD_DARK, Enum.Material.Wood, m)
	end
	boat(Vector3.new(-16, 0, -26), 0, 0, "MissLily")
	boat(Vector3.new(16, -2.5, -27), 8, 9, "SeaBiscuit")
	faceDeck(m, C, 268)
end

local count = {}
for _, n in { "DeepwellRig", "Causeway", "ShrimpDocks" } do
	local m = workspace.Map.Act1:FindFirstChild(n)
	local parts, scripts = 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then parts += 1 end
		if d:IsA("LuaSourceContainer") then scripts += 1 end
	end
	table.insert(count, `{n} {parts} parts {scripts} scripts`)
end
return table.concat(count, " | ")
