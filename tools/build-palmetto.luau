-- Builds Map.Act1.PalmettoCourts (A-AI, 2026-12-09; story.md "Seashell Apartments", was Palmetto Courts). Run in Edit on Drowned World.
-- Replaces the model if it is there. Sea line = Y 0. Built with the raft side at -Z, then turned to face the deck.
-- Loot buildings (CornerStore, TopFloor) are plain block walls so a break-in can cut a see-through hole.
-- SalSpot = where Big Sal stands (HoodBossService). IguanaSpot parts (tag IguanaSpot, attribute Place) for iguanas.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local C = Vector3.new(0, 0, 7000)
local BEARING, PLACE = 170, "PalmettoCourts"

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
local function mesh(meshId, texId, size, cf, name, parent)
	local m = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. meshId), { CollisionFidelity = Enum.CollisionFidelity.Box })
	m.TextureContent = Content.fromUri("rbxassetid://" .. texId)
	m.Name = name
	m.Anchored = true
	m.Size = size
	m.CFrame = cf
	m.Parent = parent
	return m
end
local function paint(p, face, text, color, size)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 1
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Rotation = size or 0
	t.Parent = g
end

local STUCCO = { Color3.fromRGB(246, 214, 160), Color3.fromRGB(150, 214, 206), Color3.fromRGB(244, 170, 150), Color3.fromRGB(236, 236, 226) }
local TRIM = Color3.fromRGB(250, 250, 244)
local ROOF = Color3.fromRGB(170, 168, 160)
local WIN = Color3.fromRGB(40, 70, 96)

-- A block that sticks out of the water: walls from under water up to roofY, a flat roof with a low wall around it.
-- If loot, the top floor is a Model of its own (4 block walls) named loot, so a break-in can cut it.
local function block(m, name, at, w, d, roofY, color, loot)
	local b = Instance.new("Model")
	b.Name = name
	b.Parent = m
	local t = 1
	local base = -6
	local h = roofY - base
	local target = b
	if loot then
		target = Instance.new("Model")
		target.Name = loot
		target.Parent = b
	end
	part("WallFront", Vector3.new(w, h, t), CFrame.new(at + Vector3.new(0, base + h / 2, -d / 2 + t / 2)), color, Enum.Material.Plaster, target)
	part("WallBack", Vector3.new(w, h, t), CFrame.new(at + Vector3.new(0, base + h / 2, d / 2 - t / 2)), color, Enum.Material.Plaster, target)
	part("WallLeft", Vector3.new(t, h, d - 2 * t), CFrame.new(at + Vector3.new(-w / 2 + t / 2, base + h / 2, 0)), color, Enum.Material.Plaster, target)
	part("WallRight", Vector3.new(t, h, d - 2 * t), CFrame.new(at + Vector3.new(w / 2 - t / 2, base + h / 2, 0)), color, Enum.Material.Plaster, target)
	part("Roof", Vector3.new(w, 1, d), CFrame.new(at + Vector3.new(0, roofY + 0.5, 0)), ROOF, Enum.Material.Concrete, b)
	for _, s in { { 0, -1 }, { 0, 1 } } do
		part("Parapet", Vector3.new(w, 1.4, 0.6), CFrame.new(at + Vector3.new(0, roofY + 1.7, s[2] * (d / 2 - 0.3))), TRIM, Enum.Material.Concrete, b)
	end
	for _, s in { -1, 1 } do
		part("Parapet", Vector3.new(0.6, 1.4, d), CFrame.new(at + Vector3.new(s * (w / 2 - 0.3), roofY + 1.7, 0)), TRIM, Enum.Material.Concrete, b)
	end
	-- Windows on the non-loot sides only (a cut wall must not leave floating windows).
	if not loot then
		for _, side in { -1, 1 } do
			for x = -w / 2 + 4, w / 2 - 4, 6 do
				part("Window", Vector3.new(3, 3.4, 0.2), CFrame.new(at + Vector3.new(x, roofY - 3, side * (d / 2 + 0.1))), WIN, Enum.Material.Glass, b)
				part("WinSill", Vector3.new(3.6, 0.3, 0.5), CFrame.new(at + Vector3.new(x, roofY - 4.85, side * (d / 2 + 0.25))), TRIM, Enum.Material.Concrete, b)
			end
			for z = -d / 2 + 4, d / 2 - 4, 6 do
				part("Window", Vector3.new(0.2, 3.4, 3), CFrame.new(at + Vector3.new(side * (w / 2 + 0.1), roofY - 3, z)), WIN, Enum.Material.Glass, b)
			end
		end
	end
	return b, roofY + 1
end
-- Planks laid from roof to roof (the residents' bridges).
local function bridge(m, a, b)
	local len = (b - a).Magnitude
	local p = part("Bridge", Vector3.new(4, 0.5, len), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(160, 120, 80), Enum.Material.WoodPlanks, m)
	for _, s in { -1.7, 1.7 } do -- a low wooden edge on each side (no thin ropes: they read as loose sticks)
		part("BridgeEdge", Vector3.new(0.5, 0.6, len), p.CFrame * CFrame.new(s, 0.5, 0), Color3.fromRGB(130, 96, 64), Enum.Material.Wood, m)
	end
end
-- A wooden ramp from under the water up to a roof edge (swimmers can't climb walls).
local function ramp(m, top, dir)
	local bottom = top + dir * 26
	bottom = Vector3.new(bottom.X, -2.6, bottom.Z)
	local len = (top - bottom).Magnitude
	local p = part("Ramp", Vector3.new(6, 0.8, len), CFrame.lookAt((top + bottom) / 2, top), Color3.fromRGB(150, 118, 84), Enum.Material.WoodPlanks, m)
	for i = 0, math.floor(len / 3) do
		part("Cleat", Vector3.new(6, 0.3, 0.4), p.CFrame * CFrame.new(0, 0.5, len / 2 - i * 3), Color3.fromRGB(120, 92, 64), Enum.Material.Wood, m)
	end
	for _, s in { -2.8, 2.8 } do
		part("RampRail", Vector3.new(0.3, 0.3, len), p.CFrame * CFrame.new(s, 2.6, 0), Color3.fromRGB(120, 92, 64), Enum.Material.Wood, m)
	end
end
local function iguanaSpot(m, at)
	local s = part("IguanaSpot", Vector3.new(2, 0.2, 2), CFrame.new(at), Color3.new(0, 1, 0), Enum.Material.SmoothPlastic, m)
	s.Transparency = 1
	s.CanCollide = false
	s.CanQuery = false
	s:SetAttribute("Place", PLACE)
	CollectionService:AddTag(s, "IguanaSpot")
end

local act = workspace.Map.Act1
local old = act:FindFirstChild(PLACE)
if old then
	old:Destroy()
end
local m = Instance.new("Model")
m.Name = PLACE
m.Parent = act

-- Sal's block at the back (the tallest), two side blocks, the corner store at the front (raft side, -Z).
local salB, salTop = block(m, "BlockSal", C + Vector3.new(0, 0, 26), 42, 26, 12, STUCCO[1], nil)
local westB, westTop = block(m, "BlockWest", C + Vector3.new(-36, 0, -2), 26, 30, 8, STUCCO[2], "TopFloor")
local eastB, eastTop = block(m, "BlockEast", C + Vector3.new(36, 0, -2), 26, 30, 9, STUCCO[3], nil)
local storeB, storeTop = block(m, "Store", C + Vector3.new(0, 0, -32), 26, 16, 5, STUCCO[4], "CornerStore")
-- The garage roof between them: a basketball court.
local court = part("CourtRoof", Vector3.new(30, 1, 22), CFrame.new(C + Vector3.new(0, 3.5, -4)), Color3.fromRGB(70, 130, 190), Enum.Material.Concrete, m)
part("CourtWall", Vector3.new(30, 10, 22), CFrame.new(C + Vector3.new(0, -2, -4)), Color3.fromRGB(190, 186, 176), Enum.Material.Concrete, m)
part("CourtLine", Vector3.new(0.4, 0.1, 22), CFrame.new(C + Vector3.new(0, 4.05, -4)), TRIM, Enum.Material.SmoothPlastic, m)
local circle = part("CourtCircle", Vector3.new(0.12, 6, 6), CFrame.new(C + Vector3.new(0, 4.05, -4)) * CFrame.Angles(0, 0, math.pi / 2), TRIM, Enum.Material.SmoothPlastic, m)
circle.Shape = Enum.PartType.Cylinder
for _, s in { -1, 1 } do
	part("HoopPole", Vector3.new(0.4, 8, 0.4), CFrame.new(C + Vector3.new(s * 14, 8, -4)), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, m)
	part("Backboard", Vector3.new(0.3, 3, 4.5), CFrame.new(C + Vector3.new(s * 13.6, 11.5, -4)), TRIM, Enum.Material.SmoothPlastic, m)
	local rim = part("Rim", Vector3.new(0.2, 1.8, 1.8), CFrame.new(C + Vector3.new(s * 12.6, 10.4, -4)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 110, 30), Enum.Material.Metal, m)
	rim.Shape = Enum.PartType.Cylinder
end
local ball = part("Basketball", Vector3.new(1.2, 1.2, 1.2), CFrame.new(C + Vector3.new(4, 4.6, -1)), Color3.fromRGB(230, 110, 40), Enum.Material.SmoothPlastic, m)
ball.Shape = Enum.PartType.Ball

-- Bridges: store -> court -> both side blocks -> Sal's roof.
bridge(m, C + Vector3.new(0, storeTop, -24), C + Vector3.new(0, 4, -15))
bridge(m, C + Vector3.new(-15, 4, -4), C + Vector3.new(-23, westTop, -4))
bridge(m, C + Vector3.new(15, 4, -4), C + Vector3.new(23, eastTop, -4))
bridge(m, C + Vector3.new(-30, westTop, 13), C + Vector3.new(-18, salTop, 13))
bridge(m, C + Vector3.new(30, eastTop, 13), C + Vector3.new(18, salTop, 13))
-- Ramps up from the water: the store front (raft side) and the west block's side.
ramp(m, C + Vector3.new(0, storeTop, -40), Vector3.new(0, 0, -1))
ramp(m, C + Vector3.new(-49, westTop, -10), Vector3.new(-1, 0, 0))

-- The store sign and the painted roofs (evidence: they stayed; they asked for help).
local awning = part("Awning", Vector3.new(18, 0.4, 3), CFrame.new(C + Vector3.new(0, 4.6, -41.5)) * CFrame.Angles(math.rad(-14), 0, 0), Color3.fromRGB(46, 160, 110), Enum.Material.Fabric, m)
local sign = part("StoreSign", Vector3.new(16, 2.4, 0.4), CFrame.new(C + Vector3.new(0, 7.4, -40.4)), Color3.fromRGB(226, 60, 50), Enum.Material.SmoothPlastic, m)
paint(sign, Enum.NormalId.Front, "SEASHELL CORNER STORE", TRIM)
local roofSal = salB:FindFirstChild("Roof")
paint(roofSal, Enum.NormalId.Top, "WE STAYED", Color3.fromRGB(255, 255, 255), 0)
paint(westB:FindFirstChild("Roof"), Enum.NormalId.Top, "HELP", Color3.fromRGB(255, 70, 60), 0)
paint(eastB:FindFirstChild("Roof"), Enum.NormalId.Top, "WATER?", Color3.fromRGB(255, 255, 255), 0)

-- Sal's roof: the water tower, the aid crates he keeps, his spot.
mesh("140292112649047", "134237628120496", Vector3.new(9, 20, 9), CFrame.new(C + Vector3.new(-14, salTop + 10, 30)), "WaterTower", m)
for i, o in { Vector3.new(10, 0, 30), Vector3.new(14, 0, 22), Vector3.new(-6, 0, 33) } do
	mesh("104466177210296", "109420382562122", Vector3.new(4.2, 4.3, 5), CFrame.new(C + o + Vector3.new(0, salTop + 2.15, 0)) * CFrame.Angles(0, math.rad(i * 40), 0), "AidCrates", m)
end
local spot = part("SalSpot", Vector3.new(4, 0.2, 4), CFrame.new(C + Vector3.new(0, salTop, 26)), Color3.new(1, 1, 0), Enum.Material.SmoothPlastic, m)
spot.Transparency = 1
spot.CanCollide = false
spot.CanQuery = false
-- Life on the roofs: a laundry line, a grill, AC boxes, a dish, a lawn chair.
for x = -8, 8, 4 do
	part("Laundry", Vector3.new(2.4, 2.6, 0.1), CFrame.new(C + Vector3.new(-36 + x, westTop + 3, 6)), STUCCO[(x / 4 + 3) % 4 + 1], Enum.Material.Fabric, m)
end
part("LaundryLine", Vector3.new(20, 0.1, 0.1), CFrame.new(C + Vector3.new(-36, westTop + 4.4, 6)), TRIM, Enum.Material.Fabric, m)
for _, x in { 28, 40 } do
	part("ACUnit", Vector3.new(4, 3, 4), CFrame.new(C + Vector3.new(x, eastTop + 1.5, 6)), Color3.fromRGB(210, 210, 204), Enum.Material.Metal, m)
end
local dish = part("Dish", Vector3.new(0.4, 4, 4), CFrame.new(C + Vector3.new(44, eastTop + 3, -12)) * CFrame.Angles(0, 0, math.rad(60)), TRIM, Enum.Material.Metal, m)
dish.Shape = Enum.PartType.Cylinder
part("Grill", Vector3.new(2.4, 2.6, 1.6), CFrame.new(C + Vector3.new(-30, westTop + 1.3, -12)), Color3.fromRGB(40, 40, 44), Enum.Material.Metal, m)
part("LawnChair", Vector3.new(2, 0.4, 4), CFrame.new(C + Vector3.new(-42, westTop + 1, -6)) * CFrame.Angles(math.rad(-15), 0, 0), Color3.fromRGB(60, 170, 220), Enum.Material.Fabric, m)

for _, at in { Vector3.new(-36, westTop, -12), Vector3.new(36, eastTop, -6), Vector3.new(12, salTop, 20), Vector3.new(-6, 4, -8), Vector3.new(8, storeTop, -32) } do
	iguanaSpot(m, C + at + Vector3.new(0, 0.2, 0))
end

-- Turn the whole place so its front (-Z, the store and ramp) faces the deck.
local east = -Vector3.new(1, 0, 0.35).Unit
local north = Vector3.new(east.Z, 0, -east.X)
local r = math.rad(BEARING)
local toward = -(north * math.cos(r) + east * math.sin(r))
local turn = CFrame.lookAt(C, C + toward) -- -Z of the place (store, ramp) = toward the deck
m:PivotTo(turn * CFrame.new(C):Inverse() * m:GetPivot())

local parts, scripts = 0, 0
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") then parts += 1 end
	if d:IsA("LuaSourceContainer") then scripts += 1 end
end
return { parts = parts, scripts = scripts }
