--!strict
-- The shooters' looks (Config.GUNS; GunService puts one in your hand). Chunky toy-like guns built from a few plain
-- parts (bright colours, round edges, no gore; docs/art-style.md): placeholder art the brothers may swap for meshes
-- (docs/art-needed.md). GunLook.Build(name) -> the "Grip" part with every other part welded to it and an Attachment
-- "Muzzle" at the barrel's end. The gun points along the Grip's -Z (LookVector), up is +Y, the handle hangs below the
-- origin (the fist holds the origin). All parts: unanchored, massless, no collide / touch / query.

local GunLook = {}

local function part(grip: BasePart?, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = false
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if grip then
		p.CFrame = grip.CFrame * at
		local w = Instance.new("Weld") -- a fixed offset (a WeldConstraint drifts if the grip moves first; GearService)
		w.Part0 = grip
		w.Part1 = p
		w.C0 = at
		w.Parent = p
		p.Parent = grip
	end
	return p
end

local ALONG_Z = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis is X: turn it to point forward

local C = Color3.fromRGB
local BUILD: { [string]: (BasePart) -> number } = {
	-- yellow speargun: a long silver harpoon with a red tip, a wooden grip, a rope coil under the barrel
	HarpoonGun = function(g)
		part(g, "Body", Vector3.new(0.45, 0.5, 2.2), CFrame.new(0, 0.3, -0.7), C(255, 205, 50))
		part(g, "Stock", Vector3.new(0.4, 0.45, 0.8), CFrame.new(0, 0.25, 0.7), C(150, 95, 55), Enum.Material.Wood)
		part(g, "Spear", Vector3.new(2.4, 0.16, 0.16), CFrame.new(0, 0.62, -1.5) * ALONG_Z, C(215, 225, 235), Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Tip", Vector3.new(0.34, 0.34, 0.5), CFrame.new(0, 0.62, -2.85), C(235, 60, 60))
		part(g, "Coil", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 0, -1.1) * ALONG_Z, C(240, 240, 220), Enum.Material.Fabric, Enum.PartType.Cylinder)
		return 3.1
	end,
	-- orange-and-blue power tool: a fat body, a grey nose and a strip of nails underneath
	NailGun = function(g)
		part(g, "Body", Vector3.new(0.55, 0.75, 1.5), CFrame.new(0, 0.45, -0.45), C(255, 140, 40))
		part(g, "Cap", Vector3.new(0.6, 0.3, 0.6), CFrame.new(0, 0.85, 0.05), C(60, 120, 220))
		part(g, "Nose", Vector3.new(0.55, 0.32, 0.32), CFrame.new(0, 0.3, -1.35) * ALONG_Z, C(150, 155, 165), Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Nails", Vector3.new(0.2, 0.25, 1.2), CFrame.new(0, 0.0, -0.6), C(200, 205, 215), Enum.Material.Metal)
		return 1.6
	end,
	-- the classic orange flare pistol with its fat short barrel and a red flare peeking out
	FlareGun = function(g)
		part(g, "Body", Vector3.new(0.4, 0.45, 0.8), CFrame.new(0, 0.3, -0.1), C(255, 120, 30))
		part(g, "Barrel", Vector3.new(1.2, 0.55, 0.55), CFrame.new(0, 0.42, -0.75) * ALONG_Z, C(255, 140, 40), nil, Enum.PartType.Cylinder)
		part(g, "Flare", Vector3.new(0.12, 0.4, 0.4), CFrame.new(0, 0.42, -1.36) * ALONG_Z, C(255, 50, 50), Enum.Material.Neon, Enum.PartType.Cylinder)
		part(g, "Guard", Vector3.new(0.15, 0.3, 0.4), CFrame.new(0, -0.05, -0.35), C(200, 40, 40))
		return 1.4
	end,
	-- a lime super-soaker with a blue water tank on top and an orange nozzle
	WaterCannon = function(g)
		part(g, "Body", Vector3.new(0.5, 0.6, 2.0), CFrame.new(0, 0.35, -0.55), C(120, 220, 60))
		part(g, "Tank", Vector3.new(1.0, 0.75, 0.75), CFrame.new(0, 0.95, -0.4) * ALONG_Z, C(70, 170, 255), Enum.Material.Glass, Enum.PartType.Cylinder)
		part(g, "Nozzle", Vector3.new(0.5, 0.3, 0.3), CFrame.new(0, 0.4, -1.75) * ALONG_Z, C(255, 150, 40), nil, Enum.PartType.Cylinder)
		part(g, "Pump", Vector3.new(0.4, 0.3, 0.7), CFrame.new(0, 0.0, -1.1), C(255, 220, 60))
		return 2.0
	end,
	-- a chunky pipe with a red valve wheel, a brass end and a taped handle: the big one
	PipeBlaster = function(g)
		part(g, "Pipe", Vector3.new(2.2, 0.75, 0.75), CFrame.new(0, 0.45, -0.7) * ALONG_Z, C(110, 140, 170), Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Mouth", Vector3.new(0.35, 0.95, 0.95), CFrame.new(0, 0.45, -1.85) * ALONG_Z, C(230, 180, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Valve", Vector3.new(0.15, 0.7, 0.7), CFrame.new(0, 0.95, -0.3) * CFrame.Angles(0, 0, math.rad(90)), C(230, 50, 50), nil, Enum.PartType.Cylinder)
		part(g, "Cap", Vector3.new(0.3, 0.8, 0.8), CFrame.new(0, 0.45, 0.45) * ALONG_Z, C(230, 180, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
		return 2.05
	end,
}

function GunLook.Build(name: string): BasePart
	local grip = part(nil, "HeldTool", Vector3.new(0.32, 0.7, 0.4), CFrame.identity, Color3.fromRGB(45, 45, 55))
	grip.Material = Enum.Material.Fabric -- the handle (taped / rubber)
	local builder = BUILD[name]
	local reach = if builder then builder(grip) else 1
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	-- the barrel's mouth: each look's barrel sits at a different height
	local y = if name == "HarpoonGun" then 0.62 elseif name == "WaterCannon" then 0.4 elseif name == "FlareGun" then 0.42 elseif name == "NailGun" then 0.3 else 0.45
	muzzle.CFrame = CFrame.new(0, y, -reach)
	muzzle.Parent = grip
	return grip
end

return GunLook
