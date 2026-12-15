--!strict
-- DecorLook (B-AI): the raft decorations' looks (Config.RAFT_DECOR). RaftService builds one on a floor:
--
--   DecorLook.Build(kind, folder, base)   -- base = CFrame on the floor's top, -Z = the way it faces
--   DecorLook.Load()                      -- loads the Studio AI meshes once (yields); RaftService calls it in Start
--
-- Look only (no collision, no touch, no camera bump), except the beach chair's Seat: you can sit on it.
-- A mesh that is missing or fails to load gives the code-built block look.

local AssetService = game:GetService("AssetService")

local Config = require(script.Parent:WaitForChild("Config"))
local LookRetry = require(script.Parent:WaitForChild("LookRetry"))

local DecorLook = {}

local templates: { [string]: MeshPart } = {}
local loaded = false

-- onLate: called when a mesh that failed at first loads on a later try (RaftService redraws the decorations)
local function loadOne(kind: string, info: any, onLate: (() -> ())?, late: boolean?)
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(info.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if ok and result then
		local mesh = result :: MeshPart
		mesh.TextureID = info.Texture
		mesh.Size = info.Size
		templates[kind] = mesh
		if late and onLate then
			onLate()
		end
	else
		warn("[DecorLook] mesh did not load, using blocks:", kind, result)
		LookRetry.Later("Decor" .. kind, function() -- try again later (a new asset can still be processing)
			loadOne(kind, info, onLate, true)
		end)
	end
end

function DecorLook.Load(onLate: (() -> ())?)
	if loaded then
		return
	end
	loaded = true
	for kind, info in Config.RAFT_DECOR do
		if info.Mesh ~= "" then
			loadOne(kind, info, onLate)
		end
	end
end

function DecorLook.IsLoaded(): boolean
	return loaded
end

local function part(folder: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local PINK = Color3.fromRGB(255, 105, 170)
local GREEN = Color3.fromRGB(70, 150, 60)
local CLAY = Color3.fromRGB(200, 110, 70)
local WOOD = Color3.fromRGB(196, 136, 82)
local RED = Color3.fromRGB(230, 60, 50)
local WHITE = Color3.fromRGB(245, 245, 240)
local BLUE = Color3.fromRGB(70, 140, 220)

local function blocks(kind: string, folder: Instance, base: CFrame)
	if kind == "Flamingo" then
		part(folder, Vector3.new(0.15, 2.2, 0.15), base * CFrame.new(0, 1.1, 0), Color3.fromRGB(90, 90, 90))
		part(folder, Vector3.new(1.4, 1.1, 2), base * CFrame.new(0, 2.6, 0.2), PINK, nil, Enum.PartType.Ball)
		part(folder, Vector3.new(0.3, 1.3, 0.3), base * CFrame.new(0, 3.5, -0.6), PINK)
		part(folder, Vector3.new(0.6, 0.6, 0.6), base * CFrame.new(0, 4.2, -0.7), PINK, nil, Enum.PartType.Ball)
		part(folder, Vector3.new(0.2, 0.2, 0.6), base * CFrame.new(0, 4.1, -1.2), Color3.fromRGB(30, 30, 30))
	elseif kind == "PalmPot" then
		part(folder, Vector3.new(2.4, 3, 3), base * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(90)), CLAY, nil, Enum.PartType.Cylinder)
		part(folder, Vector3.new(0.6, 4, 0.6), base * CFrame.new(0, 4.2, 0), WOOD, Enum.Material.Wood)
		for i = 0, 4 do
			local yaw = math.rad(i * 72)
			part(folder, Vector3.new(0.8, 0.2, 3), base * CFrame.new(0, 6.2, 0) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, -0.5, -1.4) * CFrame.Angles(math.rad(-25), 0, 0), GREEN, Enum.Material.Grass)
		end
	elseif kind == "BeachChair" then
		part(folder, Vector3.new(2.6, 0.3, 3.4), base * CFrame.new(0, 1, 0.4), BLUE, Enum.Material.Fabric)
		part(folder, Vector3.new(2.6, 0.3, 2.4), base * CFrame.new(0, 2, 2.2) * CFrame.Angles(math.rad(55), 0, 0), BLUE, Enum.Material.Fabric)
		part(folder, Vector3.new(0.25, 6, 0.25), base * CFrame.new(1.6, 3, 0), WHITE)
		part(folder, Vector3.new(5, 0.6, 5), base * CFrame.new(1.6, 6, 0), RED, Enum.Material.Fabric, Enum.PartType.Cylinder)
	end
end

function DecorLook.Build(kind: string, folder: Instance, base: CFrame)
	local info = Config.RAFT_DECOR[kind]
	if not info then
		return
	end
	local mesh = templates[kind]
	if mesh then
		local look = mesh:Clone()
		look.Name = "DecorLook"
		look.CFrame = base * CFrame.new(0, info.Size.Y / 2, 0) * CFrame.Angles(0, math.rad(info.Yaw), 0)
		look.Anchored = true
		look.CanCollide = false
		look.CanTouch = false
		look.CanQuery = false
		look.Parent = folder
	else
		blocks(kind, folder, base)
	end
	if kind == "BeachChair" then
		local seat = Instance.new("Seat")
		seat.Name = "DecorSeat"
		seat.Anchored = true
		seat.Transparency = 1
		seat.Size = Vector3.new(2.4, 0.4, 2.4)
		seat.CFrame = base * CFrame.new(0, 1.1, 0.6) -- a Seat faces its -Z: you sit looking out the chair's front
		seat.CanTouch = true
		seat.Parent = folder
	end
end

return DecorLook
