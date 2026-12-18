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
local AMMO = require(script.Parent:WaitForChild("Config")).GUNS.AmmoLook -- a/guns-3: brass rounds, red shells, green goo
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is X: stand it up
local BUILD: { [string]: (BasePart) -> number } = {
	-- a real band speargun (a/real-tools, boss 2026-12-14 "look like what it is"): wooden stock and butt, pistol grip
	-- with trigger and guard, a long barrel, a black muzzle head with two red rubber bands and a wishbone, a barbed
	-- steel bolt resting on the rail ("Bolt*" parts hide while the bolt is out on its rope, Gun.client) and a rope
	-- reel on the side. Parts fallback until the Blender model (tools2/HarpoonGun.fbx) is uploaded.
	HarpoonGun = function(g)
		local wood, steel, dark = C(176, 112, 62), C(205, 212, 222), C(45, 50, 58)
		part(g, "Stock", Vector3.new(0.3, 0.36, 1.0), CFrame.new(0, 0.4, 0.75) * CFrame.Angles(math.rad(-8), 0, 0), wood, Enum.Material.Wood)
		part(g, "Barrel", Vector3.new(3.0, 0.24, 0.24), CFrame.new(0, 0.45, -1.2) * ALONG_Z, wood, Enum.Material.Wood, Enum.PartType.Cylinder)
		part(g, "Rail", Vector3.new(0.1, 0.06, 2.9), CFrame.new(0, 0.58, -1.25), dark, Enum.Material.Metal)
		part(g, "Guard", Vector3.new(0.07, 0.06, 0.5), CFrame.new(0, 0.1, -0.3), dark, Enum.Material.Metal)
		part(g, "GuardFront", Vector3.new(0.07, 0.34, 0.06), CFrame.new(0, 0.26, -0.54), dark, Enum.Material.Metal)
		part(g, "Trigger", Vector3.new(0.06, 0.22, 0.07), CFrame.new(0, 0.22, -0.22) * CFrame.Angles(math.rad(15), 0, 0), steel, Enum.Material.Metal)
		part(g, "Head", Vector3.new(0.38, 0.36, 0.3), CFrame.new(0, 0.5, -2.75), dark)
		for _, x in { -0.2, 0.2 } do
			part(g, "Band", Vector3.new(1.15, 0.1, 0.1), CFrame.new(x, 0.56, -2.15) * ALONG_Z, C(225, 50, 45), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		end
		part(g, "Wishbone", Vector3.new(0.48, 0.06, 0.06), CFrame.new(0, 0.66, -1.58), steel, Enum.Material.Metal)
		part(g, "BoltShaft", Vector3.new(3.4, 0.09, 0.09), CFrame.new(0, 0.64, -1.35) * ALONG_Z, steel, Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "BoltTip", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0.64, -3.1) * CFrame.Angles(0, 0, math.rad(45)) * CFrame.Angles(math.rad(45), 0, 0), C(150, 158, 170), Enum.Material.Metal)
		part(g, "BoltBarb", Vector3.new(0.05, 0.28, 0.06), CFrame.new(0, 0.74, -2.85) * CFrame.Angles(math.rad(-35), 0, 0), C(150, 158, 170), Enum.Material.Metal)
		part(g, "ReelDrum", Vector3.new(0.12, 0.55, 0.55), CFrame.new(0.26, 0.2, -0.95), C(255, 200, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "ReelLine", Vector3.new(0.14, 0.4, 0.4), CFrame.new(0.27, 0.2, -0.95), C(235, 225, 190), Enum.Material.Fabric, Enum.PartType.Cylinder)
		part(g, "ReelHandle", Vector3.new(0.18, 0.08, 0.08), CFrame.new(0.38, 0.38, -0.95), dark)
		return 3.2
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
	-- a/guns-2, the gun counter at Sunny Bay Outdoors. Parts fallbacks until the Blender looks (guns2.py) are uploaded.
	-- a compact pistol: black slide, teal frame, orange tip (a toy-bright safety colour), trigger guard
	Pistol = function(g)
		part(g, "Slide", Vector3.new(0.3, 0.3, 1.25), CFrame.new(0, 0.5, -0.45), C(45, 48, 56), Enum.Material.Metal)
		part(g, "Frame", Vector3.new(0.28, 0.22, 1.0), CFrame.new(0, 0.28, -0.35), C(40, 180, 190))
		part(g, "Tip", Vector3.new(0.31, 0.31, 0.12), CFrame.new(0, 0.5, -1.1), C(255, 130, 30))
		part(g, "Guard", Vector3.new(0.08, 0.06, 0.42), CFrame.new(0, 0.08, -0.32), C(45, 48, 56), Enum.Material.Metal)
		part(g, "Trigger", Vector3.new(0.06, 0.2, 0.07), CFrame.new(0, 0.2, -0.24) * CFrame.Angles(math.rad(15), 0, 0), C(200, 205, 215), Enum.Material.Metal)
		part(g, "Sight", Vector3.new(0.08, 0.08, 0.1), CFrame.new(0, 0.68, -1.0), C(255, 230, 60), Enum.Material.Neon)
		-- the magazine's base plate under the grip and a brass round showing in the ejection port
		part(g, "MagBase", Vector3.new(0.34, 0.1, 0.42), CFrame.new(0, -0.38, 0), AMMO.Dark, Enum.Material.Metal)
		part(g, "Round", Vector3.new(0.2, 0.09, 0.09), CFrame.new(0.13, 0.55, -0.35) * ALONG_Z, AMMO.Brass, Enum.Material.Metal, Enum.PartType.Cylinder)
		return 1.15
	end,
	-- a pump shotgun: long barrel over a magazine tube, wooden pump grip ("Pump", slides back after a shot), red stock
	PumpShotgun = function(g)
		local wood, steel, dark = C(176, 112, 62), C(150, 158, 170), C(45, 48, 56)
		part(g, "Receiver", Vector3.new(0.34, 0.42, 1.0), CFrame.new(0, 0.42, -0.3), dark, Enum.Material.Metal)
		part(g, "Barrel", Vector3.new(2.6, 0.2, 0.2), CFrame.new(0, 0.56, -2.1) * ALONG_Z, steel, Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Tube", Vector3.new(2.2, 0.18, 0.18), CFrame.new(0, 0.33, -1.9) * ALONG_Z, dark, Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Pump", Vector3.new(0.3, 0.3, 0.8), CFrame.new(0, 0.33, -1.6), wood, Enum.Material.Wood):SetAttribute("KeepOnMesh", true)
		part(g, "Stock", Vector3.new(0.3, 0.5, 1.3), CFrame.new(0, 0.3, 0.85) * CFrame.Angles(math.rad(-10), 0, 0), C(210, 60, 50))
		part(g, "Butt", Vector3.new(0.32, 0.6, 0.12), CFrame.new(0, 0.2, 1.5) * CFrame.Angles(math.rad(-10), 0, 0), dark)
		part(g, "Guard", Vector3.new(0.08, 0.06, 0.45), CFrame.new(0, 0.1, -0.3), dark, Enum.Material.Metal)
		part(g, "Bead", Vector3.new(0.08, 0.08, 0.08), CFrame.new(0, 0.7, -3.35), C(255, 230, 60), Enum.Material.Neon)
		-- a side saddle of four red shells (brass ends down) on the receiver
		part(g, "Saddle", Vector3.new(0.04, 0.3, 0.66), CFrame.new(0.18, 0.42, -0.28), dark, Enum.Material.Metal)
		for i = 0, 3 do
			part(g, "Shell", Vector3.new(0.3, 0.13, 0.13), CFrame.new(0.26, 0.45, -0.05 - i * 0.15) * UPRIGHT, AMMO.Shell, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			part(g, "ShellCap", Vector3.new(0.07, 0.135, 0.135), CFrame.new(0.26, 0.27, -0.05 - i * 0.15) * UPRIGHT, AMMO.Brass, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		return 3.4
	end,
	-- a scoped rifle: long slim barrel, wooden stock with a cheek rest, a fat scope on top with a blue lens
	ScopedRifle = function(g)
		local wood, steel, dark = C(150, 96, 52), C(150, 158, 170), C(40, 44, 52)
		part(g, "Body", Vector3.new(0.3, 0.36, 1.6), CFrame.new(0, 0.42, -0.5), wood, Enum.Material.Wood)
		part(g, "Stock", Vector3.new(0.3, 0.55, 1.4), CFrame.new(0, 0.3, 0.9) * CFrame.Angles(math.rad(-8), 0, 0), wood, Enum.Material.Wood)
		part(g, "Barrel", Vector3.new(3.0, 0.15, 0.15), CFrame.new(0, 0.55, -2.6) * ALONG_Z, steel, Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Lever", Vector3.new(0.3, 0.07, 0.07), CFrame.new(0.2, 0.6, -0.2), steel, Enum.Material.Metal)
		part(g, "Scope", Vector3.new(1.5, 0.28, 0.28), CFrame.new(0, 0.9, -0.7) * ALONG_Z, dark, Enum.Material.Metal, Enum.PartType.Cylinder)
		part(g, "Lens", Vector3.new(0.05, 0.3, 0.3), CFrame.new(0, 0.9, -1.47) * ALONG_Z, C(90, 200, 255), Enum.Material.Glass, Enum.PartType.Cylinder)
		part(g, "Mount", Vector3.new(0.1, 0.25, 0.7), CFrame.new(0, 0.72, -0.7), dark, Enum.Material.Metal)
		part(g, "Guard", Vector3.new(0.08, 0.06, 0.45), CFrame.new(0, 0.12, -0.3), dark, Enum.Material.Metal)
		-- a box magazine under the body and three brass rounds in a loop on the stock
		part(g, "Mag", Vector3.new(0.22, 0.45, 0.42), CFrame.new(0, 0.05, -0.85), dark, Enum.Material.Metal)
		for i = 0, 2 do
			part(g, "Round", Vector3.new(0.3, 0.08, 0.08), CFrame.new(0.17, 0.36, 0.6 + i * 0.14) * UPRIGHT, AMMO.Brass, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		return 4.1
	end,
	-- the Blorp Blaster ("AlienBlaster"; boss style notes 2026-12-14, our own creature): the gun IS a rubbery aqua alien.
	-- Its neck is the handle in your fist; its big round head sits on top of your hand with the "Face" plate looking
	-- BACK at you (AlienBlasterFace.client draws googly eyes and a wide mouth there); two floppy leaf antennae; its
	-- body runs forward as the barrel under a magenta-and-yellow banded shell with glowing lime vents, ending in a
	-- glowing nozzle. "Steam" (off) puffs from the head while it is overheated.
	AlienBlaster = function(g)
		local aqua, magenta, yellow, glow = C(16, 232, 224), C(255, 58, 152), C(255, 225, 65), C(125, 255, 70)
		local handle = part(g, "Handle", Vector3.new(0.2, 0.62, 0.25), CFrame.new(0, -0.05, 0.1) * CFrame.Angles(math.rad(18), 0, 0), aqua)
		handle.Reflectance = 0.12
		local head = part(g, "Body", Vector3.new(0.72, 0.62, 0.55), CFrame.new(0, 0.78, 0.12), aqua, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		head.Reflectance = 0.14
		local barrel = part(g, "Barrel", Vector3.new(0.5, 0.4, 1.12), CFrame.new(0, 0.43, -0.5), aqua, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		barrel.Reflectance = 0.14
		part(g, "Belly", Vector3.new(0.38, 0.23, 0.9), CFrame.new(0, 0.3, -0.5), C(255, 244, 212), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for i = 0, 3 do
			local sh = part(g, "Shell", Vector3.new(0.5, 0.33, 0.34), CFrame.new(0, 0.68 - i * 0.015, -0.18 - i * 0.25), if i % 2 == 0 then magenta else yellow,
				Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			sh.Reflectance = 0.16
		end
		for i = 0, 2 do -- glowing vents along each side
			for _, x in { -0.33, 0.33 } do
				part(g, "Vent", Vector3.new(0.08, 0.08, 0.08), CFrame.new(x * 0.75, 0.46, -0.28 - i * 0.25), glow, Enum.Material.Neon, Enum.PartType.Ball)
					:SetAttribute("KeepOnMesh", true) -- glows over the mesh look and pulses on each shot
			end
		end
		local snout = part(g, "Snout", Vector3.new(0.24, 0.27, 0.27), CFrame.new(0, 0.4, -1.12) * ALONG_Z, aqua, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		snout.Reflectance = 0.14
		part(g, "Nozzle", Vector3.new(0.08, 0.3, 0.3), CFrame.new(0, 0.4, -1.26) * ALONG_Z, glow, Enum.Material.Neon, Enum.PartType.Cylinder):SetAttribute("KeepOnMesh", true)
		for _, x in { -1, 1 } do -- floppy leaf antennae, tipped coral-orange
			local ant = part(g, "Antenna", Vector3.new(0.1, 0.38, 0.18), CFrame.new(x * 0.23, 1.08, 0.1) * CFrame.Angles(0, 0, math.rad(-x * 35)), aqua, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			ant.Reflectance = 0.14
			part(g, "AntennaTip", Vector3.new(0.1, 0.13, 0.13), CFrame.new(x * 0.34, 1.22, 0.1), C(255, 115, 55), Enum.Material.Neon, Enum.PartType.Ball)
		end
		-- a glass goo canister on its side, glowing vibrant lime inside, dark caps
		local can = part(g, "GooCan", Vector3.new(0.36, 0.22, 0.22), CFrame.new(-0.34, 0.52, -0.25) * UPRIGHT, C(215, 255, 240), Enum.Material.Glass, Enum.PartType.Cylinder)
		can.Transparency = 0.34
		can.Reflectance = 0.25
		can:SetAttribute("KeepOnMesh", true)
		part(g, "Goo", Vector3.new(0.28, 0.16, 0.16), CFrame.new(-0.34, 0.5, -0.25) * UPRIGHT, glow, Enum.Material.Neon, Enum.PartType.Cylinder)
			:SetAttribute("KeepOnMesh", true)
		for _, y in { 0.69, 0.35 } do
			part(g, "GooCap", Vector3.new(0.04, 0.23, 0.23), CFrame.new(-0.34, y, -0.25) * UPRIGHT, AMMO.Dark, Enum.Material.Metal, Enum.PartType.Cylinder)
				:SetAttribute("KeepOnMesh", true)
		end
		local face = part(g, "Face", Vector3.new(0.56, 0.44, 0.04), CFrame.new(0, 0.78, 0.39), aqua)
		face.Transparency = 1 -- only its SurfaceGui shows (on the head's back, toward the holder)
		local steam = Instance.new("ParticleEmitter")
		steam.Name = "Steam"
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Color = ColorSequence.new(Color3.fromRGB(240, 250, 255))
		steam.Size = NumberSequence.new(0.2, 0.75)
		steam.Transparency = NumberSequence.new(0.3, 1)
		steam.Lifetime = NumberRange.new(0.5, 0.9)
		steam.Rate = 18
		steam.Speed = NumberRange.new(2, 4)
		steam.SpreadAngle = Vector2.new(25, 25)
		steam.EmissionDirection = Enum.NormalId.Top
		steam.Enabled = false
		steam.Parent = head
		return 1.32
	end,
}

-- the barrel's mouth height by look (the rest: 0.45)
local MUZZLE_Y: { [string]: number } = { HarpoonGun = 0.64, WaterCannon = 0.4, FlareGun = 0.42, NailGun = 0.3, Pistol = 0.5,
	PumpShotgun = 0.56, ScopedRifle = 0.55, AlienBlaster = 0.4 }

function GunLook.Build(name: string): BasePart
	local grip = part(nil, "HeldTool", Vector3.new(0.32, 0.7, 0.4), CFrame.identity, Color3.fromRGB(45, 45, 55))
	grip.Material = Enum.Material.Fabric -- the handle (taped / rubber)
	local builder = BUILD[name]
	local reach = if builder then builder(grip) else 1
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	-- the barrel's mouth: each look's barrel sits at a different height
	local y = MUZZLE_Y[name] or 0.45
	muzzle.CFrame = CFrame.new(0, y, -reach)
	muzzle.Parent = grip
	return grip
end

return GunLook
