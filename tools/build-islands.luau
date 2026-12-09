-- Builds Map.Act1.IslandDune / PalmKey / PelicanRock (A-AI, 2026-12-09). Run in Edit. Sea line = Y 0.
local AssetService = game:GetService("AssetService")
local Z = 7000
local function mesh(meshId, texId, size, cf, name, parent, collide)
	local m = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. meshId), {
		CollisionFidelity = if collide then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box,
	})
	m.TextureContent = Content.fromUri("rbxassetid://" .. texId)
	m.Name = name
	m.Anchored = true
	m.CanCollide = collide
	m.Size = size
	m.CFrame = cf
	m.Parent = parent
	return m
end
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
local function topAt(x, z, model)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -160, 0), params)
	return hit and hit.Position.Y or 2
end
-- A hut of 4 block walls (so a break-in can cut a real hole), a floor and a roof. base = centre of the floor.
local function hut(name, base, w, d, h, wallColor, wallMat, roofColor, parent)
	local m = Instance.new("Model")
	m.Name = name
	local t = 0.8
	part("Floor", Vector3.new(w, 0.6, d), base * CFrame.new(0, 0.3, 0), Color3.fromRGB(150, 118, 84), Enum.Material.WoodPlanks, m)
	part("WallFront", Vector3.new(w, h, t), base * CFrame.new(0, h / 2 + 0.6, -d / 2 + t / 2), wallColor, wallMat, m)
	part("WallBack", Vector3.new(w, h, t), base * CFrame.new(0, h / 2 + 0.6, d / 2 - t / 2), wallColor, wallMat, m)
	part("WallLeft", Vector3.new(t, h, d - 2 * t), base * CFrame.new(-w / 2 + t / 2, h / 2 + 0.6, 0), wallColor, wallMat, m)
	part("WallRight", Vector3.new(t, h, d - 2 * t), base * CFrame.new(w / 2 - t / 2, h / 2 + 0.6, 0), wallColor, wallMat, m)
	-- A crate inside: what you see through the hole you break in.
	part("Crate", Vector3.new(2.4, 2.4, 2.4), base * CFrame.new(w / 4, 1.8, d / 4) * CFrame.Angles(0, math.rad(20), 0), Color3.fromRGB(196, 140, 84), Enum.Material.WoodPlanks, m)
	part("Cooler", Vector3.new(2.6, 1.6, 1.6), base * CFrame.new(-w / 4, 1.4, d / 4), Color3.fromRGB(70, 140, 230), Enum.Material.SmoothPlastic, m)
	local roofY = h + 0.6
	part("RoofL", Vector3.new(d + 1.6, 1.8, w / 2 + 0.8), base * CFrame.new(-w / 4 - 0.2, roofY + 0.9, 0) * CFrame.Angles(0, math.rad(90), 0), roofColor, Enum.Material.SmoothPlastic, m, "WedgePart")
	part("RoofR", Vector3.new(d + 1.6, 1.8, w / 2 + 0.8), base * CFrame.new(w / 4 + 0.2, roofY + 0.9, 0) * CFrame.Angles(0, math.rad(-90), 0), roofColor, Enum.Material.SmoothPlastic, m, "WedgePart")
	m.Parent = parent
	return m
end

-- A wooden ramp from under the water up onto the island at local -Z (swimmers can't climb the rocky edge).
local function ramp(m, c, x, edgeZ, landY)
	local a = Vector3.new(c.X + x, -2.6, c.Z + edgeZ - 9)
	local b = Vector3.new(c.X + x, landY + 0.2, c.Z + edgeZ + 5)
	local plank = part("Ramp", Vector3.new(6, 0.8, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(150, 118, 84), Enum.Material.WoodPlanks, m)
	for _, side in { -2.6, 2.6 } do
		part("RampRail", Vector3.new(0.4, 0.5, (b - a).Magnitude), plank.CFrame * CFrame.new(side, 0.6, 0), Color3.fromRGB(120, 92, 64), Enum.Material.Wood, m)
	end
	part("RampPost", Vector3.new(0.6, 5, 0.6), CFrame.new(a + Vector3.new(-2.6, 1.2, 1)), Color3.fromRGB(120, 92, 64), Enum.Material.Wood, m)
	part("RampPost", Vector3.new(0.6, 5, 0.6), CFrame.new(a + Vector3.new(2.6, 1.2, 1)), Color3.fromRGB(120, 92, 64), Enum.Material.Wood, m)
end
-- Turn the finished island about its centre so its front (local -Z: ramp, hut door side) faces the deck.
-- toward = the flat direction from the island to the deck in play (Places.Offset of the bearing + 180).
local function face(m, c, toward)
	local turn = CFrame.lookAt(c, c + toward)
	m:PivotTo(turn * CFrame.new(c):Inverse() * m:GetPivot())
end
local function towardDeck(bearing)
	local east = -Vector3.new(1, 0, 0.35).Unit
	local north = Vector3.new(east.Z, 0, -east.X)
	local r = math.rad(bearing)
	return -(north * math.cos(r) + east * math.sin(r))
end

local act = workspace.Map.Act1
for _, n in { "IslandDune", "PalmKey", "PelicanRock" } do
	local old = act:FindFirstChild(n)
	if old then old:Destroy() end
end

-- 1. Lifeguard Dune: the old beach's high dune, a lifeguard hut, the tall chair and a red flag.
do
	local m = Instance.new("Model")
	m.Name = "IslandDune"
	local c = Vector3.new(-400, 0, Z)
	mesh("128322843644458", "106021548357799", Vector3.new(70, 10, 70), CFrame.new(c + Vector3.new(0, -0.5, 0)), "Sand", m, true)
	m.Parent = act
	local y = topAt(c.X, c.Z, m)
	hut("LifeguardHut", CFrame.new(c.X + 6, y - 0.2, c.Z + 6), 11, 8, 7, Color3.fromRGB(226, 72, 60), Enum.Material.WoodPlanks, Color3.fromRGB(245, 245, 240), m)
	-- Tall lifeguard chair (decor) beside it, facing the sea.
	local chair = CFrame.new(c.X - 10, y, c.Z - 6)
	for _, o in { Vector3.new(-1.2, 0, -1.2), Vector3.new(1.2, 0, -1.2), Vector3.new(-1.2, 0, 1.2), Vector3.new(1.2, 0, 1.2) } do
		part("ChairLeg", Vector3.new(0.4, 8, 0.4), chair * CFrame.new(o + Vector3.new(0, 4, 0)), Color3.fromRGB(245, 245, 240), Enum.Material.Wood, m)
	end
	part("ChairSeat", Vector3.new(3.2, 0.5, 3.2), chair * CFrame.new(0, 8.2, 0), Color3.fromRGB(245, 245, 240), Enum.Material.Wood, m)
	part("ChairBack", Vector3.new(3.2, 3, 0.4), chair * CFrame.new(0, 9.9, 1.4), Color3.fromRGB(226, 72, 60), Enum.Material.SmoothPlastic, m)
	part("CrossV", Vector3.new(0.6, 2, 0.1), chair * CFrame.new(0, 9.9, 1.15), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, m)
	part("CrossH", Vector3.new(2, 0.6, 0.1), chair * CFrame.new(0, 9.9, 1.15), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, m)
	part("FlagPole", Vector3.new(0.3, 12, 0.3), CFrame.new(c.X + 16, y + 6, c.Z - 12), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, m)
	part("Flag", Vector3.new(0.1, 2, 3), CFrame.new(c.X + 16, y + 11, c.Z - 10.5), Color3.fromRGB(226, 60, 50), Enum.Material.Fabric, m)
	mesh("78245187387355", "75752430141954", Vector3.new(14, 18, 14), CFrame.new(c.X + 18, topAt(c.X + 18, c.Z + 12, m) + 8.7, c.Z + 12), "Palm", m, false)
	mesh("107799890832687", "86591973766025", Vector3.new(5, 2.4, 8), CFrame.new(c.X - 20, y + 0.6, c.Z + 14) * CFrame.Angles(0, math.rad(35), 0), "Rowboat", m, false)
	ramp(m, c, 0, -33, topAt(c.X, c.Z - 26, m))
	face(m, c, towardDeck(190))
end

-- 2. Palm Key: the beach park's palm hill, a beach shed, palms and a beached rowboat.
do
	local m = Instance.new("Model")
	m.Name = "PalmKey"
	local c = Vector3.new(0, 0, Z)
	mesh("128322843644458", "106021548357799", Vector3.new(62, 9, 58), CFrame.new(c + Vector3.new(0, -0.5, 0)) * CFrame.Angles(0, math.rad(70), 0), "Sand", m, true)
	m.Parent = act
	local y = topAt(c.X, c.Z, m)
	hut("BeachShed", CFrame.new(c.X - 4, y - 0.2, c.Z + 4), 9, 8, 6.5, Color3.fromRGB(70, 176, 186), Enum.Material.WoodPlanks, Color3.fromRGB(236, 120, 60), m)
	for i, p in { Vector3.new(14, 0, -8), Vector3.new(-14, 0, -10), Vector3.new(10, 0, 14) } do
		local py = topAt(c.X + p.X, c.Z + p.Z, m)
		mesh("78245187387355", "75752430141954", Vector3.new(14, 15 + i * 2, 14), CFrame.new(c.X + p.X, py + (15 + i * 2) / 2 - 0.3, c.Z + p.Z) * CFrame.Angles(0, math.rad(i * 110), 0), "Palm", m, false)
	end
	mesh("107799890832687", "86591973766025", Vector3.new(5, 2.4, 8), CFrame.new(c.X + 20, topAt(c.X + 20, c.Z + 4, m) + 0.6, c.Z + 4) * CFrame.Angles(0, math.rad(-20), 0), "Rowboat", m, false)
	ramp(m, c, 4, -28, topAt(c.X + 4, c.Z - 22, m))
	face(m, c, towardDeck(160))
end

-- 3. Pelican Rock: the end of the stone jetty, a concrete pad, the harbor light and its shed.
do
	local m = Instance.new("Model")
	m.Name = "PelicanRock"
	local c = Vector3.new(400, 0, Z)
	-- Boulders at the back (away from the deck, +Z here), the jetty's concrete end in front at the water.
	mesh("70424013751173", "105723539702008", Vector3.new(40, 13, 30), CFrame.new(c + Vector3.new(0, 1.5, 14)), "Rocks", m, true)
	m.Parent = act
	local padY = 1.4
	part("Pad", Vector3.new(26, 2, 20), CFrame.new(c.X, padY, c.Z - 4), Color3.fromRGB(196, 196, 190), Enum.Material.Concrete, m)
	ramp(m, c, -4, -14, padY + 1)
	hut("LightShed", CFrame.new(c.X - 5, padY + 1, c.Z + 1), 9, 8, 6.5, Color3.fromRGB(232, 232, 226), Enum.Material.Concrete, Color3.fromRGB(60, 110, 170), m)
	local base = CFrame.new(c.X + 8, padY + 1, c.Z - 8)
	for i = 0, 5 do
		local tower = part("Tower", Vector3.new(3, 3, 3), base, if i % 2 == 0 then Color3.fromRGB(245, 245, 240) else Color3.fromRGB(214, 56, 50), Enum.Material.SmoothPlastic, m)
		tower.Shape = Enum.PartType.Cylinder
		tower.Size = Vector3.new(3, 3.4 - i * 0.15, 3.4 - i * 0.15)
		tower.CFrame = base * CFrame.new(0, 1.5 + i * 3, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	local lamp = part("Lamp", Vector3.new(1.8, 1.8, 1.8), base * CFrame.new(0, 19, 0), Color3.fromRGB(120, 255, 140), Enum.Material.Neon, m)
	lamp.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 255, 140)
	light.Range = 30
	light.Parent = lamp
	part("LampCap", Vector3.new(2.4, 0.6, 2.4), base * CFrame.new(0, 20.2, 0), Color3.fromRGB(214, 56, 50), Enum.Material.SmoothPlastic, m)
	face(m, c, towardDeck(240))
end

local count = 0
for _, n in { "IslandDune", "PalmKey", "PelicanRock" } do
	count += #act[n]:GetDescendants()
end
return count
