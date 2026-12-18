--!strict
-- StationModels: builds crisp 3D multi-part PBR models for all 100 Days in Sunny Bay modular raft base stations,
-- each mounted on a yellow/black hazard-striped steel base pad. Used by RaftService.buildAddon().

local StationModels = {}

local V = Vector3.new
local RGB = Color3.fromRGB

local STEEL = RGB(74, 82, 94)
local DARK_STEEL = RGB(42, 46, 54)
local BRIGHT_STEEL = RGB(182, 192, 204)
local HAZARD_Y = RGB(242, 196, 44)
local HAZARD_B = RGB(28, 30, 34)
local WOOD = RGB(162, 114, 72)
local WOOD_DARK = RGB(96, 64, 38)
local NAVY = RGB(24, 48, 86)
local WHITE = RGB(246, 246, 242)
local RED = RGB(204, 52, 48)
local GREEN = RGB(44, 128, 72)
local BLUE = RGB(48, 118, 196)
local CYAN = RGB(78, 224, 255)
local AMBER = RGB(255, 178, 52)
local LIME = RGB(92, 255, 162)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat or Enum.Material.Metal
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Yellow/black hazard-striped steel base pad mounted under every Sunny Bay station.
local function hazardPad(folder: Instance, base: CFrame, w: number, d: number, round: boolean?)
	if round then
		part(folder, "BasePad", V(0.36, w, w), base * CFrame.new(0, 0.18, 0) * CFrame.Angles(0, 0, math.rad(90)), DARK_STEEL, Enum.Material.DiamondPlate, Enum.PartType.Cylinder, true)
		part(folder, "HazardRing", V(0.28, w + 0.45, w + 0.45), base * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90)), HAZARD_Y, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	else
		part(folder, "BasePad", V(w, 0.32, d), base * CFrame.new(0, 0.16, 0), DARK_STEEL, Enum.Material.DiamondPlate, nil, true)
		for _, sz in { -d / 2 + 0.35, d / 2 - 0.35 } do
			part(folder, "HazardBar", V(w + 0.12, 0.36, 0.55), base * CFrame.new(0, 0.18, sz), HAZARD_Y, Enum.Material.Metal, nil, false)
			for x = -w / 2 + 0.9, w / 2 - 0.9, 1.8 do
				part(folder, "HazardStripe", V(0.55, 0.38, 0.58), base * CFrame.new(x, 0.19, sz), HAZARD_B, Enum.Material.Metal, nil, false)
			end
		end
	end
end

local function addPrompt(host: BasePart, action: string, obj: string, tag: string): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "StationPrompt"
	pr.ActionText = action
	pr.ObjectText = obj
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false
	pr.Parent = host
	pr:SetAttribute("StationTag", tag)
	return pr
end

function StationModels.IsStation(kind: string): boolean
	return kind == "MarinaHelm"
		or kind == "ScrapCompactor"
		or kind == "BlueprintBoard"
		or kind == "GalleyTripod"
		or kind == "CargoContainer"
		or kind == "CrewBunk"
		or kind == "VehicleSlipway"
		or kind == "RadarTower"
		or kind == "MarinaGenerator"
		or kind == "BoathouseCabin"
		or kind == "ArmoryBench"
		or kind == "HarpoonTurret"
		or kind == "PlasmaTurret"
end

-- Imported NanoBanana 3 -> Blender 3D PBR meshes (proportional sizes in studs)
local PBR_STATIONS: { [string]: { Mesh: string, Texture: string, Size: Vector3, PadW: number, PadD: number, Round: boolean?, PromptAction: string, PromptObj: string, PromptTag: string, PromptY: number } } = {
	MarinaHelm = { Mesh = "rbxassetid://110045648518316", Texture = "rbxassetid://89700565858141", Size = Vector3.new(3.6, 4.6, 3.4), PadW = 4.2, PadD = 3.8, PromptAction = "Sail", PromptObj = "Marina Helm", PromptTag = "MarinaHelm", PromptY = 2.4 },
	ScrapCompactor = { Mesh = "rbxassetid://111870656345455", Texture = "rbxassetid://72272123598662", Size = Vector3.new(4.8, 5.8, 4.2), PadW = 5.4, PadD = 4.8, PromptAction = "Compact", PromptObj = "Scrap Compactor", PromptTag = "ScrapCompactor", PromptY = 2.8 },
	BlueprintBoard = { Mesh = "rbxassetid://105193281972093", Texture = "rbxassetid://88047752461268", Size = Vector3.new(5.2, 5.6, 0.7), PadW = 5.6, PadD = 2.6, PromptAction = "Upgrade", PromptObj = "Blueprint Board", PromptTag = "BlueprintBoard", PromptY = 3.0 },
	GalleyTripod = { Mesh = "rbxassetid://99671570017133", Texture = "rbxassetid://94818445529281", Size = Vector3.new(4.0, 5.8, 3.4), PadW = 4.4, PadD = 4.0, PromptAction = "Cook", PromptObj = "Galley Stove", PromptTag = "GalleyTripod", PromptY = 2.5 },
	CargoContainer = { Mesh = "rbxassetid://126372082908774", Texture = "rbxassetid://128619549494630", Size = Vector3.new(7.4, 4.7, 4.5), PadW = 8.0, PadD = 5.2, PromptAction = "Store", PromptObj = "Cargo Container", PromptTag = "CargoContainer", PromptY = 2.6 },
	CrewBunk = { Mesh = "rbxassetid://95701400385268", Texture = "rbxassetid://73427626190532", Size = Vector3.new(5.4, 5.4, 3.0), PadW = 6.0, PadD = 3.6, PromptAction = "Rest", PromptObj = "Crew Bunk", PromptTag = "CrewBunk", PromptY = 2.6 },
	VehicleSlipway = { Mesh = "rbxassetid://77946174853327", Texture = "rbxassetid://116415090466963", Size = Vector3.new(6.8, 2.9, 7.6), PadW = 7.2, PadD = 8.0, PromptAction = "Launch", PromptObj = "Vehicle Slipway", PromptTag = "VehicleSlipway", PromptY = 2.0 },
	RadarTower = { Mesh = "rbxassetid://112121853781070", Texture = "rbxassetid://117438733546525", Size = Vector3.new(4.2, 11.2, 4.2), PadW = 4.8, PadD = 4.8, Round = true, PromptAction = "Scan", PromptObj = "Radar Tower", PromptTag = "RadarTower", PromptY = 3.2 },
	MarinaGenerator = { Mesh = "rbxassetid://125572524732458", Texture = "rbxassetid://130888234461226", Size = Vector3.new(4.8, 4.9, 3.6), PadW = 5.2, PadD = 4.0, PromptAction = "Power", PromptObj = "Marina Generator", PromptTag = "MarinaGenerator", PromptY = 2.6 },
	BoathouseCabin = { Mesh = "rbxassetid://91295671850233", Texture = "rbxassetid://135497109706689", Size = Vector3.new(8.2, 7.4, 7.8), PadW = 8.8, PadD = 8.4, PromptAction = "Shelter", PromptObj = "Boathouse Cabin", PromptTag = "BoathouseCabin", PromptY = 3.0 },
	ArmoryBench = { Mesh = "rbxassetid://98685305770806", Texture = "rbxassetid://121805687750048", Size = Vector3.new(5.2, 5.5, 3.1), PadW = 5.6, PadD = 3.6, PromptAction = "Armory", PromptObj = "Armory Bench", PromptTag = "ArmoryBench", PromptY = 2.8 },
}

local function attachPbrMesh(folder: Instance, base: CFrame, spec: any): BasePart
	hazardPad(folder, base, spec.PadW, spec.PadD, spec.Round)
	local host = part(folder, "PbrStation", spec.Size, base * CFrame.new(0, 0.32 + spec.Size.Y / 2, 0), BRIGHT_STEEL, Enum.Material.SmoothPlastic, nil, true)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = spec.Mesh
	mesh.TextureId = spec.Texture
	-- SpecialMesh FileMesh scales relative to its raw mesh bounds; compute Scale from AssetService or use proportional 1,1,1
	mesh.Scale = Vector3.new(1, 1, 1)
	mesh.Parent = host
	-- Try async MeshPart upgrade so it gets native exact Size scaling + PBR shading
	task.spawn(function()
		local ok, mp = pcall(function()
			return game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(spec.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and mp and host.Parent then
			mp.Name = "PbrMesh"
			mp.Anchored = true
			mp.CanCollide = true
			mp.Size = spec.Size
			mp.CFrame = host.CFrame
			mp.TextureID = spec.Texture
			mp.Material = Enum.Material.SmoothPlastic
			mp.Parent = folder
			host.Transparency = 1
			host.CanCollide = false
		end
	end)
	return host
end

local function attachBlueprintGui(target: BasePart, raftLevel: number)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "BlueprintGui"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0
	sg.Parent = target
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = RGB(24, 58, 96)
	bg.Parent = sg
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Status"
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromScale(0.05, 0.08)
	lbl.Size = UDim2.fromScale(0.9, 0.84)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.TextColor3 = HAZARD_Y
	lbl.Text = `📋 SUNNY BAY BARGE\nRAFT LEVEL {raftLevel} / 10\nInteract to Upgrade!`
	lbl.Parent = bg
end

local function attachSlipwayExtras(folder: Folder, base: CFrame, target: BasePart, subParts: number?)
	local partsCount = math.clamp(subParts or 0, 0, 4)
	for _, sx in { -1.6, 1.6 } do
		part(folder, "SubSkid", V(0.28, 0.28, 6.4), base * CFrame.new(sx, 0.48, -0.4), DARK_STEEL, Enum.Material.Metal, nil, false)
	end
	if partsCount >= 1 then
		part(folder, "SubKeel", V(2.4, 1.5, 5.6), base * CFrame.new(0, 1.45, -0.4), HAZARD_Y, Enum.Material.Metal, nil, false)
		for _, rz in { -2.1, -0.4, 1.3 } do
			part(folder, "SubRib", V(2.7, 1.75, 0.28), base * CFrame.new(0, 1.45, rz), STEEL, Enum.Material.Metal, nil, false)
		end
	end
	if partsCount >= 2 then
		local dome = part(folder, "SubDome", V(1.85, 1.55, 1.65), base * CFrame.new(0, 1.45, -3.35), CYAN, Enum.Material.Glass, Enum.PartType.Ball, false)
		dome.Transparency = 0.25
	end
	if partsCount >= 3 then
		part(folder, "SubTower", V(1.1, 1.1, 1.7), base * CFrame.new(0, 2.65, -0.4), HAZARD_Y, Enum.Material.Metal, nil, false)
		for _, lx in { -0.85, 0.85 } do
			part(folder, "SubLamp", V(0.45, 0.45, 0.45), base * CFrame.new(lx, 2.15, -2.85), AMBER, Enum.Material.Neon, Enum.PartType.Ball, false)
		end
	end
	if partsCount >= 4 then
		part(folder, "SubThruster", V(1.4, 1.4, 0.9), base * CFrame.new(0, 1.45, 2.75), LIME, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	end
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SlipwayGui"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 34
	sg.LightInfluence = 0
	sg.Parent = target
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = NAVY
	bg.Parent = sg
	local lbl = Instance.new("TextLabel")
	lbl.Name = "SubStatus"
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.TextColor3 = if partsCount >= 4 then LIME else HAZARD_Y
	lbl.Text = if partsCount >= 4 then "🤿 SUB READY!\n4/4 PARTS" else `🤿 SUB\n{partsCount}/4\nPARTS`
	lbl.Parent = bg
end

function StationModels.Build(folder: Folder, kind: string, base: CFrame, raftLevel: number, subParts: number?): ProximityPrompt?
	local pbr = PBR_STATIONS[kind]
	if pbr then
		local host = attachPbrMesh(folder, base, pbr)
		if kind == "BlueprintBoard" then
			attachBlueprintGui(host, raftLevel)
		elseif kind == "VehicleSlipway" then
			attachSlipwayExtras(folder, base, host, subParts)
		end
		if kind == "MarinaGenerator" then
			return nil -- automatic passive generator: no toggle prompt
		end
		return addPrompt(host, pbr.PromptAction, pbr.PromptObj, pbr.PromptTag)
	end
	if kind == "MarinaHelm" then
		hazardPad(folder, base, 7.6, 7.6, false)
		local console = part(folder, "HelmConsole", V(4.2, 3.2, 2.2), base * CFrame.new(0, 1.9, -0.8), NAVY, Enum.Material.Metal)
		part(folder, "ConsoleTop", V(4.5, 0.35, 2.5), base * CFrame.new(0, 3.6, -0.8), WOOD, Enum.Material.WoodPlanks)
		part(folder, "SonarScreen", V(1.8, 1.0, 0.16), base * CFrame.new(-0.9, 4.15, -1.3) * CFrame.Angles(math.rad(-24), 0, 0), CYAN, Enum.Material.Neon, nil, false)
		part(folder, "WheelHub", V(0.45, 2.2, 2.2), base * CFrame.new(0.85, 3.85, 0.45) * CFrame.Angles(0, math.rad(90), 0), WOOD_DARK, Enum.Material.Wood, Enum.PartType.Cylinder, false)
		part(folder, "WheelBrass", V(0.52, 0.7, 0.7), base * CFrame.new(0.85, 3.85, 0.45) * CFrame.Angles(0, math.rad(90), 0), HAZARD_Y, Enum.Material.Metal, Enum.PartType.Cylinder, false)
		-- Twin outboard engine cowlings at rear
		for _, sx in { -1.6, 1.6 } do
			part(folder, "Outboard", V(1.4, 2.4, 1.8), base * CFrame.new(sx, 1.5, 2.4), DARK_STEEL, Enum.Material.Metal)
			part(folder, "OutboardCap", V(1.48, 0.45, 1.88), base * CFrame.new(sx, 2.75, 2.4), RED, Enum.Material.SmoothPlastic)
		end
		return addPrompt(console, "Boost Bridge", "⚓ Marina Helm", "MarinaHelm")

	elseif kind == "ScrapCompactor" then
		hazardPad(folder, base, 8.2, 7.6, false)
		local body = part(folder, "HopperBody", V(5.6, 3.2, 4.6), base * CFrame.new(0, 1.9, 0), STEEL, Enum.Material.Metal)
		part(folder, "IntakeGlow", V(4.4, 0.35, 3.4), base * CFrame.new(0, 3.55, 0), AMBER, Enum.Material.Neon, nil, false)
		-- Dual toothed crusher rollers (tagged SpinPart for client animation)
		for _, sz in { -0.85, 0.85 } do
			local roller = part(folder, "CrusherRoller", V(4.2, 1.1, 1.1), base * CFrame.new(0, 3.9, sz), BRIGHT_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			roller:SetAttribute("SpinAxis", "X")
		end
		part(folder, "ChuteGuard", V(6.0, 1.1, 0.35), base * CFrame.new(0, 4.1, -2.3), HAZARD_Y, Enum.Material.Metal, nil, false)
		part(folder, "ChuteBack", V(6.0, 1.1, 0.35), base * CFrame.new(0, 4.1, 2.3), HAZARD_Y, Enum.Material.Metal, nil, false)
		return addPrompt(body, "Shred Junk", "⚙️ Scrap Compactor", "ScrapCompactor")

	elseif kind == "BlueprintBoard" then
		hazardPad(folder, base, 8.2, 4.8, false)
		for _, sx in { -3.2, 3.2 } do
			part(folder, "Post", V(0.55, 6.6, 0.55), base * CFrame.new(sx, 3.5, 0), DARK_STEEL, Enum.Material.Metal)
		end
		local board = part(folder, "Board", V(7.4, 4.4, 0.45), base * CFrame.new(0, 4.5, 0), WOOD_DARK, Enum.Material.WoodPlanks)
		part(folder, "Roof", V(8.2, 0.45, 2.2), base * CFrame.new(0, 6.95, 0) * CFrame.Angles(math.rad(-14), 0, 0), NAVY, Enum.Material.Metal)
		attachBlueprintGui(board, raftLevel)
		return addPrompt(board, "Upgrade Raft", "📋 Blueprint Board", "BlueprintBoard")

	elseif kind == "GalleyTripod" then
		hazardPad(folder, base, 7.2, 7.2, true)
		local ring = part(folder, "FireRing", V(0.75, 4.2, 4.2), base * CFrame.new(0, 0.65, 0) * CFrame.Angles(0, 0, math.rad(90)), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
		local embers = part(folder, "Embers", V(0.4, 3.0, 3.0), base * CFrame.new(0, 0.82, 0) * CFrame.Angles(0, 0, math.rad(90)), AMBER, Enum.Material.Neon, Enum.PartType.Cylinder, false)
		local fire = Instance.new("Fire")
		fire.Size = 3.2
		fire.Heat = 6
		fire.Color = RGB(255, 138, 38)
		fire.SecondaryColor = RGB(255, 224, 96)
		fire.Parent = embers
		local smoke = Instance.new("Smoke")
		smoke.Size = 1.6
		smoke.RiseVelocity = 3
		smoke.Opacity = 0.28
		smoke.Parent = embers
		for i = 0, 2 do
			local a = math.rad(i * 120)
			part(folder, "Leg", V(0.28, 6.2, 0.28), base * CFrame.new(math.sin(a) * 1.4, 3.1, math.cos(a) * 1.4) * CFrame.Angles(math.cos(a) * -0.35, 0, math.sin(a) * 0.35), DARK_STEEL, Enum.Material.Metal, nil, false)
		end
		part(folder, "Pot", V(2.0, 1.8, 2.0), base * CFrame.new(0, 2.75, 0), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Ball, false)
		return addPrompt(ring, "Cook Ration", "🍲 Galley Grill Tripod", "GalleyTripod")

	elseif kind == "CargoContainer" then
		hazardPad(folder, base, 10.6, 8.2, false)
		local main = part(folder, "ContainerBody", V(9.6, 6.2, 6.8), base * CFrame.new(0, 3.4, 0), GREEN, Enum.Material.CorrodedMetal)
		for x = -4.2, 4.2, 1.2 do
			part(folder, "Rib", V(0.35, 5.8, 7.0), base * CFrame.new(x, 3.4, 0), RGB(34, 102, 56), Enum.Material.Metal, nil, false)
		end
		-- Double cargo doors with steel lock bars
		for _, sx in { -1.6, 1.6 } do
			part(folder, "DoorBar", V(0.22, 5.4, 0.22), base * CFrame.new(sx, 3.4, -3.52), BRIGHT_STEEL, Enum.Material.Metal, nil, false)
		end
		part(folder, "LabelPlate", V(4.2, 1.1, 0.14), base * CFrame.new(0, 5.4, -3.52), HAZARD_Y, Enum.Material.Metal, nil, false)
		return addPrompt(main, "Crew Storage", "📦 Green Cargo Container", "CargoContainer")

	elseif kind == "CrewBunk" then
		hazardPad(folder, base, 9.2, 6.2, false)
		for _, sx in { -3.8, 3.8 } do
			for _, sz in { -2.2, 2.2 } do
				part(folder, "BunkPost", V(0.4, 6.4, 0.4), base * CFrame.new(sx, 3.5, sz), BLUE, Enum.Material.Metal)
			end
		end
		local lower = part(folder, "LowerBunk", V(7.6, 0.45, 4.4), base * CFrame.new(0, 1.7, 0), BLUE, Enum.Material.Metal)
		part(folder, "LowerMattress", V(7.0, 0.55, 3.8), base * CFrame.new(0, 2.15, 0), WHITE, Enum.Material.Fabric)
		part(folder, "LowerPillow", V(1.6, 0.4, 2.6), base * CFrame.new(-2.4, 2.55, 0), CYAN, Enum.Material.Fabric)
		part(folder, "UpperBunk", V(7.6, 0.45, 4.4), base * CFrame.new(0, 4.6, 0), BLUE, Enum.Material.Metal)
		part(folder, "UpperMattress", V(7.0, 0.55, 3.8), base * CFrame.new(0, 5.05, 0), WHITE, Enum.Material.Fabric)
		part(folder, "UpperPillow", V(1.6, 0.4, 2.6), base * CFrame.new(-2.4, 5.45, 0), AMBER, Enum.Material.Fabric)
		return addPrompt(lower, "Rest & Heal", "🛏️ Blue Steel Crew Bunk", "CrewBunk")

	elseif kind == "VehicleSlipway" then
		hazardPad(folder, base, 10.6, 10.6, false)
		local mast = part(folder, "CraneMast", V(1.5, 9.2, 1.5), base * CFrame.new(-3.4, 4.9, 3.2), HAZARD_Y, Enum.Material.Metal)
		part(folder, "CraneBoom", V(1.1, 1.1, 9.4), base * CFrame.new(-1.0, 9.2, 0.4) * CFrame.Angles(math.rad(-10), math.rad(-24), 0), HAZARD_Y, Enum.Material.Metal)
		part(folder, "Cable", V(0.16, 4.2, 0.16), base * CFrame.new(0.8, 7.6, -2.4), DARK_STEEL, Enum.Material.Metal, nil, false)
		part(folder, "Hook", V(0.85, 0.85, 0.4), base * CFrame.new(0.8, 5.2, -2.4), RED, Enum.Material.Metal, nil, false)
		part(folder, "Beacon", V(0.75, 0.75, 0.75), base * CFrame.new(-3.4, 9.8, 3.2), AMBER, Enum.Material.Neon, Enum.PartType.Ball, false)
		attachSlipwayExtras(folder, base, mast, subParts)
		return addPrompt(mast, "Launch / Recall Boat", "🏗️ Yellow Marina Crane", "VehicleSlipway")

	elseif kind == "RadarTower" then
		hazardPad(folder, base, 8.6, 8.6, false)
		-- Red-and-white Coast Guard steel lattice tower
		for i = 0, 3 do
			local y = 1.6 + i * 2.5
			local w = 3.2 - i * 0.45
			local col = if i % 2 == 0 then RED else WHITE
			for _, sx in { -w / 2, w / 2 } do
				for _, sz in { -w / 2, w / 2 } do
					part(folder, "TowerLeg", V(0.38, 2.6, 0.38), base * CFrame.new(sx, y, sz + 1.4), col, Enum.Material.Metal)
				end
			end
			part(folder, "Ring", V(w + 0.3, 0.3, w + 0.3), base * CFrame.new(0, y + 1.1, 1.4), col, Enum.Material.Metal, nil, false)
		end
		-- Continuously spinning radar dish at top
		local dish = part(folder, "RadarDish", V(4.8, 1.5, 0.45), base * CFrame.new(0, 11.4, 1.4), WHITE, Enum.Material.Metal, nil, false)
		dish:SetAttribute("SpinAxis", "Y")
		-- Glowing tactical Bay Map Table at base
		local tableTop = part(folder, "MapTable", V(5.0, 2.8, 3.2), base * CFrame.new(0, 1.7, -2.1), DARK_STEEL, Enum.Material.Metal)
		part(folder, "BayMonitor", V(4.4, 0.16, 2.6), base * CFrame.new(0, 3.16, -2.1), CYAN, Enum.Material.Neon, nil, false)
		return addPrompt(tableTop, "Scan Sunny Bay", "📡 Coast Guard Radar Tower", "RadarTower")

	elseif kind == "MarinaGenerator" then
		hazardPad(folder, base, 8.4, 8.4, true)
		local core = part(folder, "GenEngine", V(4.2, 4.4, 3.6), base * CFrame.new(0, 2.5, 0), RED, Enum.Material.Metal)
		part(folder, "Derrick", V(1.6, 8.8, 1.6), base * CFrame.new(0, 4.7, 0.6), RED, Enum.Material.Metal)
		part(folder, "PowerCore", V(1.3, 2.6, 1.3), base * CFrame.new(0, 3.0, -1.6), LIME, Enum.Material.Neon, Enum.PartType.Cylinder, false)
		part(folder, "Exhaust", V(0.65, 3.2, 0.65), base * CFrame.new(1.6, 6.2, 0.8), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, false)
		for _, sx in { -2.8, 2.8 } do
			part(folder, "FuelDrum", V(1.8, 1.4, 1.4), base * CFrame.new(sx, 1.25, -1.2) * CFrame.Angles(0, 0, math.rad(90)), HAZARD_Y, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		return nil -- automatic passive generator: no toggle prompt

	elseif kind == "BoathouseCabin" then
		hazardPad(folder, base, 11.4, 11.4, false)
		-- Enclosed white-and-navy coastal shelter with windows, doorway & exterior ladder to 2nd deck
		part(folder, "BackWall", V(10.4, 8.2, 0.6), base * CFrame.new(0, 4.4, 4.9), WHITE, Enum.Material.WoodPlanks)
		part(folder, "LeftWall", V(0.6, 8.2, 10.4), base * CFrame.new(-4.9, 4.4, 0), WHITE, Enum.Material.WoodPlanks)
		part(folder, "RightWall", V(0.6, 8.2, 10.4), base * CFrame.new(4.9, 4.4, 0), WHITE, Enum.Material.WoodPlanks)
		-- Front doorway frame
		part(folder, "FrontL", V(3.2, 8.2, 0.6), base * CFrame.new(-3.6, 4.4, -4.9), WHITE, Enum.Material.WoodPlanks)
		part(folder, "FrontR", V(3.2, 8.2, 0.6), base * CFrame.new(3.6, 4.4, -4.9), WHITE, Enum.Material.WoodPlanks)
		part(folder, "DoorHeader", V(4.2, 2.0, 0.6), base * CFrame.new(0, 7.5, -4.9), NAVY, Enum.Material.Metal)
		-- Navy coastal roof (walkable 2nd-deck shelter top)
		local roof = part(folder, "CabinRoof", V(11.4, 0.65, 11.4), base * CFrame.new(0, 8.8, 0), NAVY, Enum.Material.Metal)
		-- Reinforced side windows
		for _, sx in { -5.18, 5.18 } do
			local win = part(folder, "Window", V(0.2, 2.4, 4.2), base * CFrame.new(sx, 4.8, 0), CYAN, Enum.Material.Glass, nil, false)
			win.Transparency = 0.35
		end
		-- Exterior truss ladder on right side up to roof / 2nd deck
		local truss = Instance.new("TrussPart")
		truss.Name = "RoofLadder"
		truss.Size = V(2, 8.6, 2)
		truss.CFrame = base * CFrame.new(5.6, 4.5, -2.8)
		truss.Color = HAZARD_Y
		truss.Material = Enum.Material.Metal
		truss.Anchored = true
		truss.Parent = folder
		return addPrompt(roof, "Toggle Shelter Light", "🏠 Armored Boathouse Cabin", "BoathouseCabin")

	elseif kind == "ArmoryBench" then
		hazardPad(folder, base, 8.6, 6.2, false)
		local bench = part(folder, "BenchBody", V(7.4, 3.0, 3.6), base * CFrame.new(0, 1.8, 0), DARK_STEEL, Enum.Material.Metal)
		part(folder, "BenchTop", V(7.8, 0.35, 4.0), base * CFrame.new(0, 3.45, 0), HAZARD_Y, Enum.Material.DiamondPlate)
		part(folder, "Pegboard", V(7.4, 3.2, 0.3), base * CFrame.new(0, 5.2, 1.65), STEEL, Enum.Material.Metal)
		part(folder, "BlorpDock", V(1.8, 0.75, 1.6), base * CFrame.new(2.0, 3.95, 0), LIME, Enum.Material.Neon, nil, false)
		part(folder, "AmmoCrate", V(2.0, 1.2, 1.4), base * CFrame.new(-2.1, 4.2, -0.2), GREEN, Enum.Material.Metal)
		return addPrompt(bench, "Craft Ammo / Upgrade", "🔫 Armory Workbench", "ArmoryBench")

	elseif kind == "HarpoonTurret" or kind == "PlasmaTurret" then
		local isPlasma = kind == "PlasmaTurret"
		local BRASS = RGB(186, 146, 74)
		local ROPE = RGB(184, 152, 102)
		local BRONZE = RGB(158, 104, 58)
		local pivotY = if isPlasma then 4.25 else 4.15
		local pivotCF = base * CFrame.new(0, pivotY, 0)
		local function rotPart(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?, recoil: boolean?): Part
			local p = part(folder, name, size, cf, col, mat, shape, false)
			p:SetAttribute("HeadOffset", pivotCF:ToObjectSpace(cf))
			if recoil then
				p:SetAttribute("RecoilPart", true)
			end
			return p
		end

		hazardPad(folder, base, 6.8, 6.8, true)

		if not isPlasma then
			-- HarpoonTurret matching harpoon_turret_turnaround.jpg: bolted flange pedestal, U-cradle, rope winch, crank & harpoon cannon
			local ped = part(folder, "TurretBase", V(0.55, 3.2, 3.2), base * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
			part(folder, "PedestalBrass", V(0.32, 2.2, 2.2), base * CFrame.new(0, 0.92, 0) * CFrame.Angles(0, 0, math.rad(90)), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			part(folder, "PedestalNeck", V(0.95, 1.4, 1.4), base * CFrame.new(0, 1.45, 0) * CFrame.Angles(0, 0, math.rad(90)), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			part(folder, "CradleBottom", V(3.0, 0.48, 1.15), base * CFrame.new(0, 1.98, 0), STEEL, Enum.Material.Metal)
			for _, sx in { -1.35, 1.35 } do
				part(folder, "CradleArm", V(0.45, 2.4, 0.95), base * CFrame.new(sx, 3.2, 0), STEEL, Enum.Material.Metal)
				part(folder, "TrunnionCap", V(0.55, 0.72, 0.72), base * CFrame.new(sx * 1.08, pivotY, 0), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			end
			-- Winch drum & hand crank nestled in the cradle
			part(folder, "WinchSpool", V(1.65, 1.35, 1.35), base * CFrame.new(0, 2.7, 0), ROPE, Enum.Material.Fabric, Enum.PartType.Cylinder, false)
			for _, sx in { -0.92, 0.92 } do
				part(folder, "WinchFlange", V(0.16, 1.65, 1.65), base * CFrame.new(sx, 2.7, 0), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			end
			part(folder, "WinchGear", V(0.2, 1.3, 1.3), base * CFrame.new(-1.62, 2.7, 0), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			part(folder, "CrankArm", V(0.14, 0.9, 0.2), base * CFrame.new(1.65, 2.35, 0.12), BRASS, Enum.Material.Metal, nil, false)
			part(folder, "CrankGrip", V(0.55, 0.22, 0.22), base * CFrame.new(1.98, 1.95, 0.12), WOOD_DARK, Enum.Material.Wood, Enum.PartType.Cylinder, false)

			-- Pivoting upper harpoon cannon + barbed spear + optic
			local head = part(folder, "TurretHead", V(1.35, 1.35, 2.1), pivotCF, DARK_STEEL, Enum.Material.Metal)
			head:SetAttribute("TurretPivot", pivotCF)
			rotPart("BreechBody", V(1.45, 1.25, 1.25), pivotCF * CFrame.new(0, 0.05, 0.65) * CFrame.Angles(0, math.rad(90), 0), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
			rotPart("BreechBrass", V(0.45, 1.05, 1.05), pivotCF * CFrame.new(0, 0.05, 1.45) * CFrame.Angles(0, math.rad(90), 0), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
			for _, sx in { -0.78, 0.78 } do
				rotPart("GuideRail", V(0.14, 0.14, 3.6), pivotCF * CFrame.new(sx * 0.42, 0.68, -0.8), BRIGHT_STEEL, Enum.Material.Metal)
				rotPart("RearHandle", V(0.55, 0.2, 0.2), pivotCF * CFrame.new(sx * 0.85, -0.1, 1.75) * CFrame.Angles(0, 0, math.rad(sx > 0 and -18 or 18)), WOOD, Enum.Material.Wood, Enum.PartType.Cylinder)
			end
			rotPart("OpticMount", V(0.32, 0.36, 0.42), pivotCF * CFrame.new(0, 0.82, -0.35), BRASS, Enum.Material.Metal)
			rotPart("Optic", V(0.42, 0.42, 0.42), pivotCF * CFrame.new(0, 1.02, -0.42), AMBER, Enum.Material.Neon, Enum.PartType.Ball)
			-- Reciprocating barrel + barbed harpoon spear
			rotPart("Barrel", V(2.9, 0.82, 0.82), pivotCF * CFrame.new(0, 0.06, -1.6) * CFrame.Angles(0, math.rad(90), 0), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, true)
			rotPart("MuzzleCollar", V(0.42, 1.05, 1.05), pivotCF * CFrame.new(0, 0.06, -2.85) * CFrame.Angles(0, math.rad(90), 0), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder, true)
			rotPart("HarpoonShaft", V(2.2, 0.18, 0.18), pivotCF * CFrame.new(0, 0.06, -3.7) * CFrame.Angles(0, math.rad(90), 0), BRIGHT_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, true)
			rotPart("HarpoonHead", V(0.22, 0.72, 1.1), pivotCF * CFrame.new(0, 0.06, -4.85) * CFrame.Angles(0, math.rad(180), math.rad(90)), BRIGHT_STEEL, Enum.Material.Metal, Enum.PartType.Wedge, true)
			rotPart("RopeLoop", V(0.16, 1.35, 0.45), pivotCF * CFrame.new(0, -0.78, -2.55) * CFrame.Angles(math.rad(14), 0, 0), ROPE, Enum.Material.Fabric, nil, true)
			return nil -- automatic turret: place and it auto-targets/fires with zero prompt
		else
			-- PlasmaTurret matching plasma_turret_turnaround.jpg: quad-leg tripod, dual cheek shields, cyan helical coil barrel
			local hub = part(folder, "TurretBase", V(1.4, 2.2, 2.2), base * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.rad(90)), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
			part(folder, "CrossRing", V(0.28, 3.0, 3.0), base * CFrame.new(0, 1.15, 0) * CFrame.Angles(0, 0, math.rad(90)), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			part(folder, "SwivelCollar", V(0.45, 2.35, 2.35), base * CFrame.new(0, 2.95, 0) * CFrame.Angles(0, 0, math.rad(90)), BRONZE, Enum.Material.Metal, Enum.PartType.Cylinder, false)
			for i = 1, 4 do
				local ang = math.rad(45 + (i - 1) * 90)
				local dirXZ = Vector3.new(math.cos(ang), 0, math.sin(ang))
				local footPos = dirXZ * 2.15 + Vector3.new(0, 0.45, 0)
				local topPos = dirXZ * 0.72 + Vector3.new(0, 2.35, 0)
				local legCF = CFrame.lookAt((footPos + topPos) * 0.5, topPos)
				part(folder, `TripodLeg{i}`, V(0.42, 0.42, (topPos - footPos).Magnitude + 0.25), base * legCF, STEEL, Enum.Material.Metal)
				part(folder, `FootPad{i}`, V(0.95, 0.28, 0.95), base * CFrame.new(dirXZ.X * 2.2, 0.42, dirXZ.Z * 2.2) * CFrame.Angles(0, -ang, 0), DARK_STEEL, Enum.Material.Metal)
			end

			-- Pivoting upper housing + twin cheek shields + coiled cyan plasma barrel
			local head = part(folder, "TurretHead", V(1.65, 1.65, 2.2), pivotCF, NAVY, Enum.Material.Metal)
			head:SetAttribute("TurretPivot", pivotCF)
			for _, sx in { -0.98, 0.98 } do
				rotPart("CheekShield", V(0.28, 2.35, 1.95), pivotCF * CFrame.new(sx, 0.35, -0.35), STEEL, Enum.Material.Metal)
				rotPart("BronzeStrap", V(0.32, 0.95, 0.26), pivotCF * CFrame.new(sx * 1.02, 0.55, -0.65), BRONZE, Enum.Material.Metal)
				rotPart("ConduitPipe", V(0.2, 0.2, 1.55), pivotCF * CFrame.new(sx * 0.58, -0.35, 1.05), BRONZE, Enum.Material.Metal)
			end
			-- Rear power block & radiator ribs
			rotPart("BreechBlock", V(1.75, 1.45, 1.65), pivotCF * CFrame.new(0, 0.1, 1.25), DARK_STEEL, Enum.Material.Metal)
			for iz = 0, 2 do
				rotPart("CoolFin", V(1.92, 0.9, 0.14), pivotCF * CFrame.new(0, 0.15, 0.75 + iz * 0.42), BRONZE, Enum.Material.Metal)
			end
			rotPart("OpticMount", V(0.42, 0.3, 0.55), pivotCF * CFrame.new(0, 1.05, 0.05), DARK_STEEL, Enum.Material.Metal)
			rotPart("Optic", V(0.48, 0.48, 0.48), pivotCF * CFrame.new(0, 1.22, -0.1), CYAN, Enum.Material.Neon, Enum.PartType.Ball)

			-- Reciprocating forward plasma chamber + glowing coils + cooling fins
			rotPart("Barrel", V(2.9, 0.92, 0.92), pivotCF * CFrame.new(0, 0.05, -2.1) * CFrame.Angles(0, math.rad(90), 0), CYAN, Enum.Material.Neon, Enum.PartType.Cylinder, true)
			for ic = 0, 3 do
				rotPart("PlasmaRing", V(0.2, 1.28, 1.28), pivotCF * CFrame.new(0, 0.05, -1.35 - ic * 0.52) * CFrame.Angles(0, math.rad(90), 0), BRONZE, Enum.Material.Metal, Enum.PartType.Cylinder, true)
			end
			for _, sy in { -0.58, 0.58 } do
				rotPart("HeatSinkRail", V(0.48, 0.16, 2.35), pivotCF * CFrame.new(0, 0.05 + sy, -2.05), BRONZE, Enum.Material.Metal, nil, true)
			end
			rotPart("MuzzleShroud", V(0.55, 1.38, 1.38), pivotCF * CFrame.new(0, 0.05, -3.55) * CFrame.Angles(0, math.rad(90), 0), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder, true)
			rotPart("MuzzleGlow", V(0.18, 0.95, 0.95), pivotCF * CFrame.new(0, 0.05, -3.82) * CFrame.Angles(0, math.rad(90), 0), CYAN, Enum.Material.Neon, Enum.PartType.Cylinder, true)
			return nil -- automatic turret: place and it auto-targets/fires with zero prompt
		end
	end

	return nil
end

return StationModels
