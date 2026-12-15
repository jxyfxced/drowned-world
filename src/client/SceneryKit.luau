--!strict
-- Scenery kit ("Fill the world", art-style.md rule 10): cheap scenery pieces built in code, so every Act's sea has
-- small floating clutter, buoys, lights and far landmarks even before the map has its own MapScenery templates.
-- Scenery.client.luau mixes these with the place's templates. Same shape as a MapScenery template (map.md §8):
-- a Model with PrimaryPart "Root" at Y 0 = sea level, attributes Weight / Side, plus Act = 0 (any Act).
-- Parts named "Lamp" glow at night (Scenery.client turns their PointLight on); "Blink" lamps flash.
-- Placeholder art: listed in docs/art-needed.md.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local TreeLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TreeLook"))

local SceneryKit = {}

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	-- No flat shiny plastic (brother A 2026-12-09 "add textures"): big pieces get concrete grain, small ones matte plastic.
	p.Material = material or (if size.Magnitude > 10 then Enum.Material.Concrete else Enum.Material.Plastic)
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function lamp(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, range: number): Part
	local p = part(model, name, size, cf, color, Enum.Material.Neon, Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 1.5
	light.Shadows = false
	light.Enabled = false
	light.Parent = p
	return p
end

local function newModel(name: string, weight: number, side: string): Model
	local m = Instance.new("Model")
	m.Name = name
	local root = part(m, "Root", Vector3.one, CFrame.new(), Color3.new(1, 1, 1))
	root.Transparency = 1
	m.PrimaryPart = root
	m:SetAttribute("Act", 0)
	m:SetAttribute("Weight", weight)
	m:SetAttribute("Side", side)
	m:SetAttribute("Kit", true)
	return m
end

local C = Color3.fromRGB
local rot = CFrame.Angles
local rad = math.rad

-- A few barrels bobbing low in the water (faded paint, half under).
local function barrels(): Model
	local m = newModel("KitBarrels", 3, "Edge")
	local cyl = Enum.PartType.Cylinder
	part(m, "Barrel", Vector3.new(4, 2.6, 2.6), CFrame.new(0, -0.4, 0) * rot(0, rad(20), 0), C(214, 112, 58), nil, cyl)
	part(m, "Barrel", Vector3.new(4, 2.6, 2.6), CFrame.new(3, -0.6, 2.4) * rot(0, rad(-50), rad(8)), C(64, 132, 196), nil, cyl)
	part(m, "Barrel", Vector3.new(2.6, 4, 2.6), CFrame.new(-2.6, 0.3, 2) * rot(rad(10), 0, rad(-6)), C(228, 196, 72), nil, nil)
	part(m, "Plank", Vector3.new(7, 0.4, 1.2), CFrame.new(1, -0.1, -2.6) * rot(0, rad(35), 0), C(150, 112, 78), Enum.Material.Wood)
	return m
end

-- Crates on a broken pallet, a cooler next to them.
local function crates(): Model
	local m = newModel("KitCrates", 2, "Edge")
	part(m, "Pallet", Vector3.new(6, 0.5, 5), CFrame.new(0, -0.1, 0) * rot(0, 0, rad(4)), C(168, 128, 86), Enum.Material.Wood)
	part(m, "Crate", Vector3.new(3, 3, 3), CFrame.new(-1.2, 1.4, 0.4) * rot(0, rad(12), 0), C(190, 150, 96), Enum.Material.WoodPlanks)
	part(m, "Crate", Vector3.new(2.4, 2.4, 2.4), CFrame.new(1.6, 1.1, -0.8) * rot(0, rad(-25), 0), C(176, 136, 84), Enum.Material.WoodPlanks)
	part(m, "Cooler", Vector3.new(2.4, 1.6, 1.6), CFrame.new(4.6, -0.2, 2.2) * rot(0, rad(40), rad(-12)), C(238, 238, 232))
	part(m, "CoolerLid", Vector3.new(2.5, 0.4, 1.7), CFrame.new(4.6, 0.7, 2.2) * rot(0, rad(40), rad(-12)), C(208, 64, 64))
	return m
end

-- Tyres and an inflatable ring.
local function tyres(): Model
	local m = newModel("KitTyres", 2, "Edge")
	local cyl = Enum.PartType.Cylinder
	part(m, "Tyre", Vector3.new(1.2, 3.4, 3.4), CFrame.new(0, -0.3, 0) * rot(0, 0, rad(90)), C(36, 36, 40), nil, cyl)
	part(m, "Tyre", Vector3.new(1.2, 3.4, 3.4), CFrame.new(3.4, -0.4, 1.4) * rot(0, rad(30), rad(80)), C(40, 40, 44), nil, cyl)
	part(m, "Ring", Vector3.new(0.9, 4, 4), CFrame.new(-3.6, -0.2, 1.8) * rot(0, 0, rad(90)), C(255, 110, 150), nil, cyl)
	part(m, "Ball", Vector3.new(1.8, 1.8, 1.8), CFrame.new(-1, 0.2, -3), C(255, 220, 60), nil, Enum.PartType.Ball)
	return m
end

-- Channel buoy with a light on top (red or green), blinks at night.
local function buoy(name: string, color: Color3): Model
	local m = newModel(name, 1, "Near")
	part(m, "Float", Vector3.new(2.5, 5, 5), CFrame.new(0, 0.2, 0) * rot(0, 0, rad(90)), color, nil, Enum.PartType.Cylinder)
	part(m, "Mast", Vector3.new(1.2, 6, 1.2), CFrame.new(0, 4, 0), color)
	part(m, "Cage", Vector3.new(2, 0.4, 2), CFrame.new(0, 7.1, 0), C(60, 60, 64), Enum.Material.Metal)
	lamp(m, "Blink", Vector3.new(1.4, 1.4, 1.4), CFrame.new(0, 7.9, 0), color:Lerp(Color3.new(1, 1, 1), 0.25), 24)
	return m
end

-- Lighthouse on a rock, red and white bands, lamp blinks at night. Far landmark.
local function lighthouse(): Model
	local m = newModel("KitLighthouse", 1, "Far")
	part(m, "Rock", Vector3.new(26, 8, 22), CFrame.new(0, 1, 0) * rot(0, rad(15), 0), C(156, 132, 108), Enum.Material.Slate)
	part(m, "Rock", Vector3.new(14, 6, 12), CFrame.new(10, 0, 6) * rot(0, rad(-30), 0), C(138, 116, 96), Enum.Material.Slate)
	local cyl = Enum.PartType.Cylinder
	local up = rot(0, 0, rad(90))
	for i = 0, 4 do
		local color = if i % 2 == 0 then C(240, 240, 236) else C(214, 58, 52)
		part(m, "Band", Vector3.new(7, 9 - i * 0.6, 9 - i * 0.6), CFrame.new(0, 8.5 + i * 7, 0) * up, color, nil, cyl)
	end
	part(m, "Gallery", Vector3.new(1, 8, 8), CFrame.new(0, 43, 0) * up, C(46, 46, 52), Enum.Material.Metal, cyl)
	lamp(m, "Blink", Vector3.new(4.4, 4.4, 4.4), CFrame.new(0, 46, 0), C(255, 236, 160), 60)
	part(m, "Cap", Vector3.new(2, 5.4, 5.4), CFrame.new(0, 49.4, 0) * up, C(214, 58, 52), nil, cyl)
	return m
end

-- Half-sunk cargo ship bow pointing up, coloured containers spilled around it. Far landmark.
local function wreck(): Model
	local m = newModel("KitWreck", 1, "Far")
	local tilt = rot(rad(-24), 0, rad(6))
	part(m, "Hull", Vector3.new(16, 14, 46), CFrame.new(0, 2, 0) * tilt, C(40, 66, 96), Enum.Material.Metal)
	part(m, "Stripe", Vector3.new(16.2, 2, 46.2), CFrame.new(0, 2, 0) * tilt * CFrame.new(0, -3, 0), C(176, 52, 46), Enum.Material.Metal)
	part(m, "Deck", Vector3.new(15, 1, 44), CFrame.new(0, 2, 0) * tilt * CFrame.new(0, 7.2, 0), C(92, 138, 96), Enum.Material.Metal)
	part(m, "Bridge", Vector3.new(12, 8, 8), CFrame.new(0, 2, 0) * tilt * CFrame.new(0, 11.5, 16), C(236, 236, 230))
	part(m, "Name", Vector3.new(0.4, 2, 12), CFrame.new(0, 2, 0) * tilt * CFrame.new(8.2, 3, -12), C(236, 236, 230))
	local colors = { C(214, 92, 52), C(52, 132, 172), C(232, 186, 60), C(90, 150, 90) }
	local spots = { Vector3.new(22, 1, -10), Vector3.new(-20, 0.5, 8), Vector3.new(26, 0, 14), Vector3.new(-12, 3, -26) }
	for i, at in spots do
		part(m, "Container", Vector3.new(8, 8, 18), CFrame.new(at) * rot(rad(8 * i), rad(40 * i), rad(-10 + 6 * i)), colors[i], Enum.Material.CorrodedMetal)
	end
	return m
end

-- One tower of a drowned suspension bridge with a broken deck and hanging cables. Far landmark.
local function pylon(): Model
	local m = newModel("KitBridgePylon", 1, "Far")
	local red = C(196, 80, 62)
	part(m, "Leg", Vector3.new(4, 70, 4), CFrame.new(-9, 30, 0), red, Enum.Material.Metal)
	part(m, "Leg", Vector3.new(4, 70, 4), CFrame.new(9, 30, 0), red, Enum.Material.Metal)
	part(m, "Beam", Vector3.new(22, 4, 4), CFrame.new(0, 63, 0), red, Enum.Material.Metal)
	part(m, "Beam", Vector3.new(22, 3, 3), CFrame.new(0, 38, 0), red, Enum.Material.Metal)
	part(m, "Deck", Vector3.new(24, 2, 40), CFrame.new(0, 14, 14) * rot(rad(-10), 0, 0), C(220, 200, 158), Enum.Material.Concrete)
	part(m, "Cable", Vector3.new(0.6, 0.6, 60), CFrame.new(-9, 42, 26) * rot(rad(-44), 0, 0), C(60, 60, 64), Enum.Material.Metal)
	part(m, "Cable", Vector3.new(0.6, 0.6, 60), CFrame.new(9, 42, 26) * rot(rad(-44), 0, 0), C(60, 60, 64), Enum.Material.Metal)
	lamp(m, "Lamp", Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, 66, 0), C(255, 70, 60), 30)
	return m
end

-- A roadside billboard still above the water.
local function billboard(): Model
	local m = newModel("KitBillboard", 1, "Near")
	part(m, "Pole", Vector3.new(1.2, 18, 1.2), CFrame.new(-5, 6, 0), C(226, 190, 88), Enum.Material.Metal)
	part(m, "Pole", Vector3.new(1.2, 18, 1.2), CFrame.new(5, 6, 0), C(226, 190, 88), Enum.Material.Metal)
	local board = part(m, "Board", Vector3.new(18, 8, 0.6), CFrame.new(0, 17, 0) * rot(0, 0, rad(-4)), C(250, 244, 226))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 20
	gui.Parent = board
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundColor3 = C(42, 150, 170)
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = "SUNNY BAY MARINA\n2 MILES ➜"
	text.Parent = gui
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = board
	lamp(m, "Lamp", Vector3.new(1, 1, 1), CFrame.new(0, 21.6, -0.6), C(255, 214, 150), 16)
	return m
end

-- All kit templates, built once. Unparented: Scenery.client clones them.
-- Studio AI pieces of the drowned beach town (brother A: improve the scene; art-style.md rule 14): each is one
-- block named "Body" that SCENERY_KIT_MESHES turns into the mesh. Root Y 0 = the sea; the mesh base sits a little under.
local function townPiece(name: string, weight: number, side: string, size: Vector3, y: number, color: Color3): Model
	local m = newModel(name, weight, side)
	part(m, "Body", size, CFrame.new(0, y, 0) * rot(0, rad(math.random(0, 359)), 0), color)
	return m
end

function SceneryKit.build(): { Model }
	return {
		barrels(),
		crates(),
		tyres(),
		buoy("KitBuoyRed", C(214, 56, 50)),
		buoy("KitBuoyGreen", C(48, 168, 88)),
		lighthouse(),
		wreck(),
		pylon(),
		billboard(),
		townPiece("KitRoof", 3, "Near", Vector3.new(16, 12, 16), 3.6, C(224, 92, 70)),
		townPiece("KitRoofFar", 3, "Far", Vector3.new(30, 23, 30), 7, C(224, 92, 70)),
		townPiece("KitPalms", 3, "Near", Vector3.new(15, 14, 15), 5.4, C(70, 170, 80)),
		townPiece("KitBoat", 2, "Near", Vector3.new(9, 12, 12.5), 3.2, C(240, 240, 236)),
	}
end

-- Swap kit parts for Studio AI meshes (Config.SCENERY_KIT_MESHES). Yields (loads meshes): call it in task.spawn.
-- It changes the unparented templates, so pieces cloned after this get the mesh; pieces already drifting keep parts.
-- KitPalms (toy-look step 6, 2026-12-14): three half-drowned leafy palms (TreeLook, the same PBR palm as the islets
-- and streets) instead of the old Studio AI palm-tops mesh. Trunks lean out of the sea, fronds up top. False = not
-- loaded: dressMeshes keeps the old mesh. Numbers: Config.SCENERY_PALMS.
local function drownedPalms(model: Model): boolean
	local P = (Config :: any).SCENERY_PALMS
	if not (P and (Config :: any).TREE_USE.Scenery and model:FindFirstChild("Body")) then
		return false
	end
	local rng = Random.new()
	local placed = 0
	for i = 1, P.Count do
		local ang = (i / P.Count) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local r = rng:NextNumber(P.Spread[1], P.Spread[2])
		local h = rng:NextNumber(P.Height[1], P.Height[2])
		local above = rng:NextNumber(P.Above[1], P.Above[2]) -- studs of the tree left above the sea
		local cf = CFrame.new(math.cos(ang) * r, above - h, math.sin(ang) * r)
			* rot(0, rng:NextNumber(0, math.pi * 2), 0)
			* rot(rad(rng:NextNumber(-P.Tilt, P.Tilt)), 0, rad(rng:NextNumber(-P.Tilt, P.Tilt)))
		local tree = TreeLook.Place("Palm", cf, h, model, if placed == 0 then 20 else 0)
		if not tree then
			return false -- first one didn't load: keep the old mesh
		end
		tree.Name = "Palm"
		placed += 1
	end
	for _, p in model:GetChildren() do
		if p.Name == "Body" then
			p:Destroy()
		end
	end
	return true
end

function SceneryKit.dressMeshes(kit: { Model })
	local byName: { [string]: Model } = {}
	for _, m in kit do
		byName[m.Name] = m
	end
	if byName.KitPalms and drownedPalms(byName.KitPalms) then
		byName.KitPalms = nil -- done: no palm-tops mesh to load
	end
	for key, look in Config.SCENERY_KIT_MESHES do
		local modelName, partName = string.match(key, "^([^/]+)/(.+)$")
		local model = if modelName then byName[modelName] else nil
		local root = if model then model.PrimaryPart else nil
		if not (model and root and partName) then
			continue
		end
		local function dressOne()
			local ok, result = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if not (ok and result) then
				warn("[SceneryKit] mesh for " .. key .. " did not load, keeping the parts:", result)
				LookRetry.Later("Kit" .. key, function() -- try again later (a new asset can still be processing)
					if model.Parent then
						dressOne()
					end
				end)
				return
			end
			local template = result :: MeshPart
			if look.Texture and look.Texture ~= "" then
				template.TextureID = look.Texture
			end
			template.Anchored = true
			template.CanCollide = false
			template.CanTouch = false
			template.CanQuery = false
			template.CastShadow = false
			for _, p in model:GetChildren() do
				if not (p:IsA("Part") and p.Name == partName) then
					continue
				end
				local size, cf = p.Size, p.CFrame
				if p.Shape == Enum.PartType.Cylinder then -- a cylinder's axis is X; the meshes stand on Y
					size = Vector3.new(size.Y, size.X, size.Z)
					cf *= CFrame.Angles(0, 0, math.rad(90))
				end
				if look.Offset then
					cf = root.CFrame * CFrame.new(look.Offset)
				end
				local mesh = template:Clone()
				mesh.Name = partName
				mesh.Size = look.Size or size
				mesh.CFrame = cf
				mesh.Parent = model
				p:Destroy()
			end
			for _, hide in look.Hide or {} do
				for _, p in model:GetChildren() do
					if p.Name == hide and p ~= root then
						p:Destroy()
					end
				end
			end
			template:Destroy()
		end
		dressOne()
	end
end

return SceneryKit
