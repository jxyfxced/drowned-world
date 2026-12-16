--!strict
-- JobLook: builds iconic high-craft Sunny Bay class heroes with contrasting PBR materials (Fabric, Metal, Leather,
-- Glass, Neon, Ice), multi-part headwear, expressive faces, layered pauldrons/capes/packs, signature weapons, and
-- subtle glowing particle auras on 4★-5★ classes.

local Config = require(script.Parent:WaitForChild("Config"))

local JobLook = {}

local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local DARK_STEEL = Color3.fromRGB(46, 52, 64)
local BRIGHT_STEEL = Color3.fromRGB(196, 206, 218)
local GOLD = Color3.fromRGB(242, 198, 68)
local LEATHER = Color3.fromRGB(102, 66, 40)
local DARK_LEATHER = Color3.fromRGB(54, 38, 28)

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- Raise all open-face hats/hoods/crowns cleanly above the eyes/face (head top is +0.75) so every expression reads crisply.
local function hat(model: Model, kind: string, head: CFrame, color: Color3)
	if kind == "Cap" then
		part(model, "Hat", V(2.14, 0.52, 2.14), head * CFrame.new(0, 0.98, 0), color, nil, Enum.Material.Fabric)
		part(model, "Brim", V(1.75, 0.14, 1.0), head * CFrame.new(0, 0.78, -1.24), color, nil, Enum.Material.Fabric)
		part(model, "Button", V(0.28, 0.14, 0.28), head * CFrame.new(0, 1.26, 0), GOLD, Enum.PartType.Ball, Enum.Material.Metal)
	elseif kind == "HardHat" then
		part(model, "HatDome", V(2.35, 0.92, 2.35), head * CFrame.new(0, 1.04, 0), color, nil, Enum.Material.SmoothPlastic)
		part(model, "Ridge", V(0.55, 0.28, 2.42), head * CFrame.new(0, 1.48, 0), color:Lerp(WHITE, 0.15), nil, Enum.Material.Metal)
		part(model, "Brim", V(2.65, 0.14, 2.85), head * CFrame.new(0, 0.72, -0.18), color, nil, Enum.Material.SmoothPlastic)
		part(model, "LampMount", V(0.52, 0.34, 0.28), head * CFrame.new(0, 1.12, -1.22), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "HeadLamp", V(0.32, 0.24, 0.12), head * CFrame.new(0, 1.12, -1.36), Color3.fromRGB(255, 244, 185), nil, Enum.Material.Neon)
	elseif kind == "DivingHelm" then
		part(model, "Collar", V(2.55, 0.35, 2.45), head * CFrame.new(0, -0.52, 0), color, nil, Enum.Material.Metal)
		part(model, "Dome", V(2.35, 2.15, 2.35), head * CFrame.new(0, 0.28, 0), color, Enum.PartType.Ball, Enum.Material.Metal)
		part(model, "PortRim", V(0.24, 1.28, 1.28), head * CFrame.new(0, 0.22, -1.06) * CFrame.Angles(0, math.rad(90), 0), color:Lerp(DARK_STEEL, 0.25), Enum.PartType.Cylinder, Enum.Material.Metal)
		local g = part(model, "PortGlass", V(0.18, 1.02, 1.02), head * CFrame.new(0, 0.22, -1.14) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(90, 220, 250), Enum.PartType.Cylinder, Enum.Material.Glass)
		g.Transparency = 0.22
		for _, sx in { -1.12, 1.12 } do
			part(model, "SidePort", V(0.25, 0.56, 0.56), head * CFrame.new(sx, 0.24, 0), Color3.fromRGB(90, 220, 250), Enum.PartType.Cylinder, Enum.Material.Glass)
		end
		part(model, "TopValve", V(0.45, 0.3, 0.45), head * CFrame.new(0, 1.38, 0), BRIGHT_STEEL, Enum.PartType.Cylinder, Enum.Material.Metal)
	elseif kind == "ChefToque" then
		part(model, "Band", V(2.16, 0.42, 2.16), head * CFrame.new(0, 0.94, 0), color, nil, Enum.Material.Fabric)
		part(model, "Crown", V(2.28, 1.02, 2.28), head * CFrame.new(0, 1.58, 0), color, nil, Enum.Material.Fabric)
		for _, off in { V(-0.62, 2.08, -0.3), V(0.62, 2.08, -0.3), V(0, 2.2, 0.15), V(-0.45, 2.04, 0.48), V(0.45, 2.04, 0.48) } do
			part(model, "Puff", V(1.15, 0.72, 1.15), head * CFrame.new(off), color, Enum.PartType.Ball, Enum.Material.Fabric)
		end
	elseif kind == "Souwester" then
		part(model, "Crown", V(2.24, 0.8, 2.24), head * CFrame.new(0, 1.06, 0), color, nil, Enum.Material.Leather)
		part(model, "FrontBrim", V(2.75, 0.16, 1.35), head * CFrame.new(0, 0.78, -0.82) * CFrame.Angles(math.rad(12), 0, 0), color, nil, Enum.Material.Leather)
		part(model, "BackFlap", V(2.85, 0.18, 1.85), head * CFrame.new(0, 0.52, 0.92) * CFrame.Angles(math.rad(-26), 0, 0), color, nil, Enum.Material.Leather)
		part(model, "Strap", V(2.3, 0.2, 2.3), head * CFrame.new(0, 0.84, 0), DARK_LEATHER, nil, Enum.Material.Leather)
	elseif kind == "PlumedTricorn" then
		part(model, "Crown", V(2.05, 0.9, 2.05), head * CFrame.new(0, 1.2, 0), color, nil, Enum.Material.Fabric)
		part(model, "BrimBase", V(3.35, 0.18, 2.75), head * CFrame.new(0, 0.82, 0), color, nil, Enum.Material.Fabric)
		part(model, "GoldTrim", V(3.42, 0.12, 2.82), head * CFrame.new(0, 0.92, 0), GOLD, nil, Enum.Material.Metal)
		part(model, "SkullBadge", V(0.54, 0.54, 0.14), head * CFrame.new(0, 1.2, -1.06), GOLD, Enum.PartType.Ball, Enum.Material.Metal)
		part(model, "PlumeA", V(0.32, 1.35, 0.78), head * CFrame.new(-1.15, 1.6, 0.25) * CFrame.Angles(math.rad(-18), 0, math.rad(28)), Color3.fromRGB(228, 52, 62), nil, Enum.Material.Fabric)
		part(model, "PlumeB", V(0.24, 0.95, 0.56), head * CFrame.new(-1.45, 2.0, 0.5) * CFrame.Angles(math.rad(-32), 0, math.rad(38)), Color3.fromRGB(255, 196, 72), nil, Enum.Material.Fabric)
	elseif kind == "NVGHelm" then
		part(model, "TacHelm", V(2.32, 0.95, 2.38), head * CFrame.new(0, 1.02, 0.04), color, nil, Enum.Material.Metal)
		part(model, "SideRailL", V(0.18, 0.3, 1.6), head * CFrame.new(-1.2, 0.86, 0), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "SideRailR", V(0.18, 0.3, 1.6), head * CFrame.new(1.2, 0.86, 0), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "NVGBridge", V(1.65, 0.24, 0.42), head * CFrame.new(0, 0.72, -1.32), DARK_STEEL, nil, Enum.Material.Metal)
		for _, sx in { -0.62, -0.22, 0.22, 0.62 } do
			part(model, "NVGTube", V(0.55, 0.26, 0.26), head * CFrame.new(sx, 0.62, -1.52) * CFrame.Angles(0, math.rad(90), 0), DARK_STEEL, Enum.PartType.Cylinder, Enum.Material.Metal)
			part(model, "NVGLens", V(0.08, 0.2, 0.2), head * CFrame.new(sx, 0.62, -1.78) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(72, 255, 118), Enum.PartType.Cylinder, Enum.Material.Neon)
		end
	elseif kind == "AdmiralCap" then
		part(model, "Band", V(2.18, 0.38, 2.18), head * CFrame.new(0, 0.92, 0), Color3.fromRGB(22, 36, 76), nil, Enum.Material.Fabric)
		part(model, "Crown", V(2.58, 0.6, 2.48), head * CFrame.new(0, 1.34, 0.05) * CFrame.Angles(math.rad(-6), 0, 0), color, nil, Enum.Material.Fabric)
		part(model, "Visor", V(1.95, 0.14, 1.0), head * CFrame.new(0, 0.78, -1.3), Color3.fromRGB(20, 24, 34), nil, Enum.Material.Leather)
		part(model, "GoldBraid", V(2.22, 0.14, 2.22), head * CFrame.new(0, 1.06, 0), GOLD, nil, Enum.Material.Metal)
		part(model, "AnchorCrest", V(0.52, 0.52, 0.16), head * CFrame.new(0, 1.32, -1.24), GOLD, Enum.PartType.Ball, Enum.Material.Metal)
	elseif kind == "CrestedHelm" then
		part(model, "HelmShell", V(2.38, 2.15, 2.38), head * CFrame.new(0, 0.26, 0), color, nil, Enum.Material.Metal)
		part(model, "VisorPlate", V(2.15, 0.85, 0.32), head * CFrame.new(0, -0.05, -1.12), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "CrestFin", V(0.28, 1.05, 2.35), head * CFrame.new(0, 1.54, 0.15), Color3.fromRGB(64, 224, 255), nil, Enum.Material.Neon)
		for _, sx in { -1.22, 1.22 } do
			part(model, "Wing", V(0.18, 0.95, 0.72), head * CFrame.new(sx, 0.72, 0.15) * CFrame.Angles(math.rad(-20), 0, math.rad(sx > 0 and -18 or 18)), BRIGHT_STEEL, nil, Enum.Material.Metal)
		end
	elseif kind == "MageCowl" then
		part(model, "CowlBack", V(2.45, 2.05, 1.95), head * CFrame.new(0, 0.42, 0.45), color, nil, Enum.Material.Fabric)
		part(model, "CowlTop", V(2.45, 0.55, 2.25), head * CFrame.new(0, 1.18, 0.1), color, nil, Enum.Material.Fabric)
		part(model, "CowlTip", V(1.65, 1.05, 1.95), head * CFrame.new(0, 1.52, 0.55) * CFrame.Angles(math.rad(-28), 0, 0), color, nil, Enum.Material.Fabric)
		part(model, "EmberTrim", V(2.48, 0.16, 0.22), head * CFrame.new(0, 1.38, -0.96), Color3.fromRGB(255, 128, 36), nil, Enum.Material.Neon)
		for _, sx in { -1.18, 1.18 } do
			part(model, "SideTrim", V(0.18, 1.85, 0.22), head * CFrame.new(sx, 0.42, -0.82), Color3.fromRGB(255, 128, 36), nil, Enum.Material.Neon)
		end
	elseif kind == "FrostCrown" then
		part(model, "IceBand", V(2.28, 0.4, 2.28), head * CFrame.new(0, 0.94, 0), color, nil, Enum.Material.Ice)
		for _, sp in {
			{ V(0, 1.66, -0.92), V(0.42, 1.25, 0.32), 0 },
			{ V(-0.78, 1.48, -0.68), V(0.36, 0.95, 0.3), 18 },
			{ V(0.78, 1.48, -0.68), V(0.36, 0.95, 0.3), -18 },
			{ V(-1.02, 1.36, 0.25), V(0.34, 0.82, 0.32), 26 },
			{ V(1.02, 1.36, 0.25), V(0.34, 0.82, 0.32), -26 },
		} do
			local c = part(model, "IceSpike", sp[2] :: Vector3, head * CFrame.new(sp[1] :: Vector3) * CFrame.Angles(0, 0, math.rad(sp[3] :: number)), color, nil, Enum.Material.Ice)
			c.Transparency = 0.15
		end
		part(model, "CoreGem", V(0.38, 0.48, 0.16), head * CFrame.new(0, 1.16, -1.16), Color3.fromRGB(165, 245, 255), nil, Enum.Material.Neon)
	elseif kind == "LaurelCrown" then
		part(model, "GoldRing", V(2.26, 0.26, 2.26), head * CFrame.new(0, 0.88, 0), GOLD, nil, Enum.Material.Metal)
		for _, sx in { -1.16, 1.16 } do
			for i = 0, 2 do
				part(model, "LaurelLeaf", V(0.18, 0.56, 0.36), head * CFrame.new(sx, 0.98 + i * 0.22, -0.65 + i * 0.55) * CFrame.Angles(math.rad(-25 + i * 10), 0, math.rad(sx > 0 and -24 or 24)), GOLD, nil, Enum.Material.Metal)
			end
		end
		part(model, "StormGem", V(0.46, 0.46, 0.18), head * CFrame.new(0, 1.0, -1.16), Color3.fromRGB(95, 238, 255), Enum.PartType.Ball, Enum.Material.Neon)
	elseif kind == "BioVisor" then
		part(model, "BioShell", V(2.38, 2.1, 2.42), head * CFrame.new(0, 0.26, 0.04), Color3.fromRGB(36, 62, 82), Enum.PartType.Ball, Enum.Material.Glass)
		part(model, "BioCrest", V(0.45, 0.42, 2.2), head * CFrame.new(0, 1.32, 0.1), color, nil, Enum.Material.Neon)
		part(model, "BioVisorPlate", V(1.95, 0.72, 0.36), head * CFrame.new(0, 0.2, -1.14), color, nil, Enum.Material.Neon)
		for _, sx in { -1.18, 1.18 } do
			part(model, "EarPod", V(0.32, 0.62, 0.62), head * CFrame.new(sx, 0.2, 0), Color3.fromRGB(48, 72, 92), Enum.PartType.Cylinder, Enum.Material.Metal)
		end
	elseif kind == "ExoHelm" then
		part(model, "ExoShell", V(2.48, 2.2, 2.48), head * CFrame.new(0, 0.28, 0), color, nil, Enum.Material.Metal)
		part(model, "ExoBrow", V(2.58, 0.34, 0.5), head * CFrame.new(0, 0.72, -1.12), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "ExoJaw", V(2.15, 0.56, 0.52), head * CFrame.new(0, -0.44, -1.08), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "ExoSlit", V(1.88, 0.32, 0.16), head * CFrame.new(0, 0.22, -1.25), Color3.fromRGB(255, 148, 52), nil, Enum.Material.Neon)
		part(model, "CommsFin", V(0.18, 0.92, 0.45), head * CFrame.new(1.26, 0.98, 0.25), Color3.fromRGB(255, 148, 52), nil, Enum.Material.Neon)
	elseif kind == "Helmet" then
		part(model, "Hat", V(2.3, 0.92, 2.3), head * CFrame.new(0, 1.0, 0), color, nil, Enum.Material.Metal)
		part(model, "Brim", V(2.7, 0.15, 2.7), head * CFrame.new(0, 0.68, 0.15), color, nil, Enum.Material.Metal)
	elseif kind == "Hood" then
		part(model, "Hat", V(2.35, 1.25, 2.05), head * CFrame.new(0, 0.96, 0.32), color, nil, Enum.Material.Fabric)
		part(model, "Trim", V(2.38, 0.16, 0.18), head * CFrame.new(0, 1.38, -0.78), GOLD, nil, Enum.Material.Metal)
	elseif kind == "Band" then
		part(model, "Hat", V(2.16, 0.42, 2.16), head * CFrame.new(0, 0.86, 0), WHITE, nil, Enum.Material.Fabric)
		part(model, "CrossH", V(0.56, 0.18, 0.1), head * CFrame.new(0, 0.86, -1.1), color, nil, Enum.Material.Neon)
		part(model, "CrossV", V(0.18, 0.42, 0.1), head * CFrame.new(0, 0.86, -1.1), color, nil, Enum.Material.Neon)
	elseif kind == "CatEars" then
		part(model, "Hat", V(2.22, 0.78, 2.22), head * CFrame.new(0, 1.02, 0), color, nil, Enum.Material.Fabric)
		part(model, "Cuff", V(2.32, 0.24, 2.32), head * CFrame.new(0, 0.72, 0), color:Lerp(DARK_LEATHER, 0.25), nil, Enum.Material.Fabric)
		for _, s in { -1, 1 } do
			part(model, "Ear", V(0.28, 0.82, 0.72), head * CFrame.new(s * 0.68, 1.62, 0) * CFrame.Angles(0, math.rad(90), math.rad(s * -12)), color, Enum.PartType.Wedge, Enum.Material.Fabric)
			part(model, "EarInside", V(0.3, 0.52, 0.42), head * CFrame.new(s * 0.68, 1.54, -0.06) * CFrame.Angles(0, math.rad(90), math.rad(s * -12)), Color3.fromRGB(255, 192, 200), Enum.PartType.Wedge, Enum.Material.Fabric)
		end
	elseif kind == "Wide" then
		part(model, "Hat", V(1.95, 0.8, 1.95), head * CFrame.new(0, 1.18, 0), color, nil, Enum.Material.Fabric)
		part(model, "Brim", V(3.5, 0.15, 3.5), head * CFrame.new(0, 0.82, 0), color, nil, Enum.Material.Fabric)
	elseif kind == "Antenna" then
		part(model, "Hat", V(0.15, 0.9, 0.15), head * CFrame.new(0, 1.25, 0), BRIGHT_STEEL, nil, Enum.Material.Metal)
		part(model, "Ball", V(0.45, 0.45, 0.45), head * CFrame.new(0, 1.75, 0), color, Enum.PartType.Ball, Enum.Material.Neon)
	end
end

-- Face & eye pieces (CLASS_HEROES Gear.Face), built with contrasting Glass/Neon/Leather/Fabric materials.
local function face(model: Model, kind: string, head: CFrame, color: Color3)
	local BLACK = Color3.fromRGB(24, 26, 32)
	if kind == "Shades" then
		part(model, "ShadesFrame", V(1.82, 0.14, 0.12), head * CFrame.new(0, 0.14, -1.04), GOLD, nil, Enum.Material.Metal)
		for _, s in { -1, 1 } do
			local l = part(model, "Lens", V(0.66, 0.42, 0.1), head * CFrame.new(s * 0.44, 0.04, -1.06), BLACK, nil, Enum.Material.Glass)
			l.Reflectance = 0.35
		end
	elseif kind == "Goggles" then
		part(model, "Strap", V(2.18, 0.24, 2.18), head * CFrame.new(0, 0.42, 0), DARK_LEATHER, nil, Enum.Material.Leather)
		for _, s in { -1, 1 } do
			part(model, "Rim", V(0.22, 0.66, 0.66), head * CFrame.new(s * 0.42, 0.42, -1.04) * CFrame.Angles(0, math.rad(90), 0), GOLD, Enum.PartType.Cylinder, Enum.Material.Metal)
			part(model, "Lens", V(0.24, 0.52, 0.52), head * CFrame.new(s * 0.42, 0.42, -1.08) * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder, Enum.Material.Glass)
		end
	elseif kind == "Mask" then
		part(model, "Mask", V(2.12, 0.62, 2.12), head * CFrame.new(0, -0.34, 0), Color3.fromRGB(34, 40, 36), nil, Enum.Material.Fabric)
	elseif kind == "Beard" then
		part(model, "BeardMain", V(1.88, 0.68, 0.52), head * CFrame.new(0, -0.48, -0.88), Color3.fromRGB(168, 152, 134), nil, Enum.Material.Fabric)
		part(model, "Mustache", V(1.35, 0.24, 0.26), head * CFrame.new(0, -0.18, -1.06), Color3.fromRGB(184, 168, 148), nil, Enum.Material.Fabric)
	elseif kind == "CyanEyes" or kind == "FlameEyes" or kind == "FrostEyes" or kind == "StormEyes" then
		local eyeCol = if kind == "FlameEyes" then Color3.fromRGB(255, 138, 36)
			elseif kind == "FrostEyes" then Color3.fromRGB(145, 240, 255)
			elseif kind == "StormEyes" then Color3.fromRGB(255, 224, 92)
			else Color3.fromRGB(72, 234, 255)
		for _, s in { -1, 1 } do
			part(model, "GlowEye", V(0.38, 0.16, 0.1), head * CFrame.new(s * 0.36, 0.14, -1.2), eyeCol, nil, Enum.Material.Neon)
		end
	elseif kind == "Visor" then
		part(model, "Visor", V(1.86, 0.36, 0.12), head * CFrame.new(0, 0.14, -1.08), color, nil, Enum.Material.Neon)
	elseif kind == "Patch" then
		part(model, "Patch", V(0.5, 0.44, 0.1), head * CFrame.new(0.4, 0.1, -1.06), BLACK, nil, Enum.Material.Leather)
		part(model, "Strap", V(2.14, 0.1, 2.14), head * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(-18)), BLACK, nil, Enum.Material.Leather)
		part(model, "PirateBeard", V(1.65, 0.52, 0.4), head * CFrame.new(0, -0.48, -0.92), Color3.fromRGB(68, 42, 28), nil, Enum.Material.Fabric)
	end
end

local function tool(model: Model, kind: string, hand: CFrame, color: Color3)
	local wood = Color3.fromRGB(122, 80, 44)
	if kind == "Axe" then
		part(model, "Handle", V(0.28, 3.2, 0.28), hand * CFrame.new(0, 0.7, -0.3), wood, nil, Enum.Material.Wood)
		part(model, "Head", V(0.22, 0.95, 1.25), hand * CFrame.new(0, 1.95, -0.68), BRIGHT_STEEL, nil, Enum.Material.Metal)
		part(model, "Edge", V(0.14, 0.98, 0.26), hand * CFrame.new(0, 1.95, -1.32), WHITE, nil, Enum.Material.Metal)
	elseif kind == "Spear" then
		part(model, "Shaft", V(0.22, 5.2, 0.22), hand * CFrame.new(0, 1.4, -0.3), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "Tip", V(0.32, 1.15, 0.32), hand * CFrame.new(0, 4.1, -0.3), color, Enum.PartType.Wedge, Enum.Material.Neon)
	elseif kind == "HeavyHarpoon" then
		part(model, "Shaft", V(0.26, 5.4, 0.26), hand * CFrame.new(0, 1.4, -0.32), wood, nil, Enum.Material.Wood)
		part(model, "Barb", V(0.22, 1.2, 0.85), hand * CFrame.new(0, 4.2, -0.32), BRIGHT_STEEL, nil, Enum.Material.Metal)
		part(model, "RopeWrap", V(0.4, 0.55, 0.4), hand * CFrame.new(0, 2.5, -0.32), Color3.fromRGB(214, 188, 138), nil, Enum.Material.Fabric)
	elseif kind == "Wrench" then
		part(model, "Tool", V(0.26, 2.1, 0.26), hand * CFrame.new(0, 0.5, -0.35), BRIGHT_STEEL, nil, Enum.Material.Metal)
		part(model, "Jaw", V(0.3, 0.55, 0.85), hand * CFrame.new(0, 1.55, -0.35), BRIGHT_STEEL, nil, Enum.Material.Metal)
		part(model, "Grip", V(0.32, 0.85, 0.32), hand * CFrame.new(0, -0.1, -0.35), Color3.fromRGB(235, 118, 38), nil, Enum.Material.Leather)
	elseif kind == "Box" then
		part(model, "MedCase", V(1.5, 1.05, 0.85), hand * CFrame.new(0, -0.2, -0.6), WHITE, nil, Enum.Material.SmoothPlastic)
		part(model, "CrossH", V(0.68, 0.2, 0.08), hand * CFrame.new(0, -0.2, -1.04), color, nil, Enum.Material.Neon)
		part(model, "CrossV", V(0.2, 0.68, 0.08), hand * CFrame.new(0, -0.2, -1.04), color, nil, Enum.Material.Neon)
	elseif kind == "Skillet" then
		part(model, "Handle", V(0.22, 0.22, 1.55), hand * CFrame.new(0, 0, -0.7), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "Pan", V(0.32, 1.75, 1.75), hand * CFrame.new(0, 0, -2.05) * CFrame.Angles(0, 0, math.rad(90)), DARK_STEEL, Enum.PartType.Cylinder, Enum.Material.Metal)
		part(model, "PanInner", V(0.34, 1.45, 1.45), hand * CFrame.new(0, 0.04, -2.05) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(82, 86, 94), Enum.PartType.Cylinder, Enum.Material.Metal)
	elseif kind == "Lamp" then
		part(model, "Base", V(0.95, 0.24, 0.95), hand * CFrame.new(0, -0.95, -0.5), DARK_STEEL, nil, Enum.Material.Metal)
		local l = part(model, "FlameCore", V(0.68, 0.95, 0.68), hand * CFrame.new(0, -0.42, -0.5), color, nil, Enum.Material.Neon)
		part(model, "Cap", V(1.02, 0.24, 1.02), hand * CFrame.new(0, 0.14, -0.5), DARK_STEEL, nil, Enum.Material.Metal)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 8
		light.Brightness = 1.1
		light.Parent = l
	elseif kind == "Cutlass" then
		part(model, "Hilt", V(0.22, 0.85, 0.22), hand * CFrame.new(0, 0.1, -0.3), DARK_LEATHER, nil, Enum.Material.Leather)
		part(model, "Guard", V(0.36, 0.24, 0.95), hand * CFrame.new(0, 0.52, -0.42), GOLD, nil, Enum.Material.Metal)
		part(model, "Blade", V(0.14, 2.85, 0.48), hand * CFrame.new(0, 1.98, -0.35), BRIGHT_STEEL, nil, Enum.Material.Metal)
	elseif kind == "Carbine" then
		part(model, "Body", V(0.34, 0.42, 2.2), hand * CFrame.new(0, 0.22, -0.95), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "Barrel", V(0.16, 0.16, 1.1), hand * CFrame.new(0, 0.28, -2.35), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "Optic", V(0.24, 0.26, 0.62), hand * CFrame.new(0, 0.52, -0.82), Color3.fromRGB(72, 255, 118), nil, Enum.Material.Neon)
	elseif kind == "Saber" then
		part(model, "Hilt", V(0.22, 0.85, 0.22), hand * CFrame.new(0, 0.1, -0.3), Color3.fromRGB(22, 40, 84), nil, Enum.Material.Leather)
		part(model, "Guard", V(0.32, 0.26, 0.92), hand * CFrame.new(0, 0.55, -0.38), GOLD, nil, Enum.Material.Metal)
		part(model, "Blade", V(0.12, 3.1, 0.36), hand * CFrame.new(0, 2.15, -0.32), BRIGHT_STEEL, nil, Enum.Material.Metal)
	elseif kind == "Claymore" then
		part(model, "Hilt", V(0.26, 1.1, 0.26), hand * CFrame.new(0, 0.1, -0.32), DARK_LEATHER, nil, Enum.Material.Leather)
		part(model, "Crossguard", V(1.35, 0.26, 0.32), hand * CFrame.new(0, 0.68, -0.32), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "Blade", V(0.18, 3.85, 0.58), hand * CFrame.new(0, 2.68, -0.32), BRIGHT_STEEL, nil, Enum.Material.Metal)
		part(model, "RuneEdge", V(0.22, 3.2, 0.16), hand * CFrame.new(0, 2.55, -0.32), color, nil, Enum.Material.Neon)
	elseif kind == "FlameStaff" then
		part(model, "Shaft", V(0.26, 5.2, 0.26), hand * CFrame.new(0, 1.35, -0.32), Color3.fromRGB(68, 36, 26), nil, Enum.Material.Wood)
		part(model, "Cradle", V(0.95, 0.42, 0.95), hand * CFrame.new(0, 3.92, -0.32), GOLD, nil, Enum.Material.Metal)
		local orb = part(model, "FireOrb", V(0.92, 0.92, 0.92), hand * CFrame.new(0, 4.48, -0.32), color, Enum.PartType.Ball, Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Color = color
		pl.Range = 10
		pl.Brightness = 1.25
		pl.Parent = orb
	elseif kind == "IceTrident" or kind == "StormTrident" then
		local shaftCol = if kind == "StormTrident" then GOLD else Color3.fromRGB(82, 168, 218)
		part(model, "Shaft", V(0.26, 5.4, 0.26), hand * CFrame.new(0, 1.35, -0.32), shaftCol, nil, Enum.Material.Metal)
		part(model, "Cross", V(1.45, 0.26, 0.28), hand * CFrame.new(0, 3.95, -0.32), shaftCol, nil, Enum.Material.Metal)
		for _, sx in { -0.62, 0, 0.62 } do
			local h = if sx == 0 then 1.45 else 1.08
			part(model, "Prong", V(0.2, h, 0.22), hand * CFrame.new(sx, 4.05 + h * 0.5, -0.32), color, nil, Enum.Material.Neon)
		end
	elseif kind == "Blaster" then
		part(model, "Body", V(0.52, 0.52, 1.85), hand * CFrame.new(0, 0.26, -0.9), Color3.fromRGB(44, 62, 82), nil, Enum.Material.Metal)
		part(model, "Core", V(0.32, 0.34, 0.96), hand * CFrame.new(0, 0.36, -1.1), color, nil, Enum.Material.Neon)
		part(model, "Muzzle", V(0.22, 0.54, 0.54), hand * CFrame.new(0, 0.26, -1.85) * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder, Enum.Material.Neon)
	elseif kind == "ExoCannon" then
		part(model, "Chassis", V(0.68, 0.68, 2.35), hand * CFrame.new(0, 0.28, -1.05), DARK_STEEL, nil, Enum.Material.Metal)
		part(model, "Barrel", V(0.38, 0.38, 1.15), hand * CFrame.new(0, 0.28, -2.5), BRIGHT_STEEL, nil, Enum.Material.Metal)
		part(model, "Coil", V(0.74, 0.24, 0.95), hand * CFrame.new(0, 0.36, -1.45), color, nil, Enum.Material.Neon)
	elseif kind == "Map" then
		part(model, "Tool", V(0.08, 1.4, 1.8), hand * CFrame.new(0, 0.2, -0.8) * CFrame.Angles(0, math.rad(60), 0), color, nil, Enum.Material.Fabric)
	elseif kind == "Stick" then
		part(model, "Tool", V(0.3, 5.2, 0.3), hand * CFrame.new(0, 1.2, -0.3), color, nil, Enum.Material.Wood)
	end
end

-- Classic blocky Roblox hero rig with layered PBR coastal/survival outfit, accessories, and unique hero idle pose.
local function rigLimb(parent: Model, name: string, size: Vector3, relCF: CFrame, color: Color3, base: CFrame, group: string, mat: Enum.Material?): Part
	local p = part(parent, name, size, base * relCF, color, nil, mat or Enum.Material.Fabric)
	p:SetAttribute("PoseGroup", group)
	p:SetAttribute("PoseBase", relCF)
	return p
end

local function attachAura(host: BasePart, accent: Color3, stars: number)
	if stars < 4 then
		return
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "PrestigeAura"
	pe.Color = ColorSequence.new(accent, WHITE)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.5, if stars >= 5 then 0.34 else 0.24),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(1.1, 1.9)
	pe.Rate = if stars >= 5 then 10 else 6
	pe.Speed = NumberRange.new(0.8, 2.0)
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.LightEmission = 0.85
	pe.Parent = host
end

local function addOutfitLayers(model: Model, job: { [string]: any }, base: CFrame, torsoCF: CFrame, headCF: CFrame)
	local look = job.Look or {}
	local accent: Color3 = job.Accent or Color3.fromRGB(110, 215, 255)
	local vestCol: Color3 = look.Vest or accent
	local function layer(name: string, size: Vector3, rel: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
		local p = part(model, name, size, base * torsoCF * rel, col, shape, mat)
		p:SetAttribute("PoseGroup", "Upper")
		p:SetAttribute("PoseBase", torsoCF * rel)
		return p
	end

	-- Leather belt & metal buckle on every hero
	layer("Belt", V(2.08, 0.28, 1.14), CFrame.new(0, -0.78, 0), LEATHER, Enum.Material.Leather)
	layer("Buckle", V(0.44, 0.32, 0.16), CFrame.new(0, -0.78, -0.58), GOLD, Enum.Material.Metal)

	local id = job.Id
	if id == "Salvager" then
		layer("Vest", V(2.08, 1.45, 1.12), CFrame.new(0, 0.12, 0), vestCol, Enum.Material.Fabric)
		layer("Pack", V(1.42, 1.52, 0.68), CFrame.new(0, 0.1, 0.82), LEATHER, Enum.Material.Leather)
		layer("Coil", V(0.28, 0.82, 0.82), CFrame.new(0, 0.95, 0.82) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(215, 190, 140), Enum.Material.Fabric, Enum.PartType.Cylinder)
	elseif id == "Diver" then
		layer("Harness", V(2.1, 0.34, 1.14), CFrame.new(0, 0.25, 0), vestCol, Enum.Material.Leather)
		for _, sx in { -0.4, 0.4 } do
			layer("ScubaTank", V(1.62, 0.54, 0.54), CFrame.new(sx, 0.15, 0.82) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 205, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		layer("Gauge", V(0.36, 0.36, 0.14), CFrame.new(-0.45, 0.3, -0.58), accent, Enum.Material.Neon, Enum.PartType.Ball)
	elseif id == "Engineer" then
		layer("HiVis", V(2.12, 1.52, 1.14), CFrame.new(0, 0.08, 0), vestCol, Enum.Material.Fabric)
		layer("Stripe", V(2.16, 0.22, 1.18), CFrame.new(0, -0.2, 0), Color3.fromRGB(255, 235, 95), Enum.Material.Neon)
		layer("Pauldron", V(0.75, 0.55, 1.18), CFrame.new(-1.18, 0.72, 0), BRIGHT_STEEL, Enum.Material.Metal)
		layer("ToolPack", V(1.35, 1.15, 0.58), CFrame.new(0, 0.0, 0.78), DARK_STEEL, Enum.Material.Metal)
	elseif id == "Medic" then
		layer("Coat", V(2.12, 1.68, 1.12), CFrame.new(0, 0.0, 0), Color3.fromRGB(246, 248, 252), Enum.Material.Fabric)
		layer("CrossH", V(0.72, 0.22, 0.12), CFrame.new(0, 0.28, -0.58), vestCol, Enum.Material.Neon)
		layer("CrossV", V(0.22, 0.72, 0.12), CFrame.new(0, 0.28, -0.58), vestCol, Enum.Material.Neon)
		layer("MedPack", V(1.38, 1.28, 0.6), CFrame.new(0, 0.12, 0.8), vestCol, Enum.Material.Leather)
	elseif id == "Chef" then
		layer("Apron", V(2.08, 1.78, 1.14), CFrame.new(0, -0.08, -0.02), WHITE, Enum.Material.Fabric)
		layer("Neckerchief", V(1.35, 0.34, 1.2), CFrame.new(0, 0.88, -0.04), vestCol, Enum.Material.Fabric)
		for _, sy in { 0.46, 0.16, -0.14 } do
			layer("Button", V(0.16, 0.16, 0.1), CFrame.new(-0.35, sy, -0.6), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Ball)
			layer("ButtonR", V(0.16, 0.16, 0.1), CFrame.new(0.35, sy, -0.6), DARK_STEEL, Enum.Material.Metal, Enum.PartType.Ball)
		end
		layer("Ladle", V(0.2, 1.5, 0.2), CFrame.new(0.68, -0.45, -0.62) * CFrame.Angles(0, 0, math.rad(-14)), BRIGHT_STEEL, Enum.Material.Metal)
	elseif id == "Torchbearer" then
		layer("CloakTop", V(2.16, 0.56, 1.18), CFrame.new(0, 0.72, 0), Color3.fromRGB(64, 40, 88), Enum.Material.Fabric)
		layer("Cape", V(1.92, 2.55, 0.14), CFrame.new(0, -0.35, 0.66) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(58, 36, 82), Enum.Material.Fabric)
		layer("EmberCore", V(0.42, 0.42, 0.16), CFrame.new(0, 0.2, -0.58), accent, Enum.Material.Neon, Enum.PartType.Ball)
	elseif id == "Harpooner" then
		layer("Slicker", V(2.18, 1.76, 1.18), CFrame.new(0, -0.04, 0), Color3.fromRGB(238, 186, 36), Enum.Material.Leather)
		layer("StormCollar", V(2.24, 0.34, 1.24), CFrame.new(0, 0.84, 0), Color3.fromRGB(218, 162, 24), Enum.Material.Leather)
		layer("RopeBand", V(2.22, 0.24, 1.22), CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(-34)), Color3.fromRGB(214, 188, 138), Enum.Material.Fabric)
		layer("HarpoonQuiver", V(1.75, 0.5, 0.5), CFrame.new(0.42, 0.25, 0.8) * CFrame.Angles(0, 0, math.rad(72)), LEATHER, Enum.Material.Leather, Enum.PartType.Cylinder)
	elseif id == "Buccaneer" then
		layer("PirateCoat", V(2.14, 1.75, 1.16), CFrame.new(0, -0.02, 0), Color3.fromRGB(142, 30, 38), Enum.Material.Fabric)
		layer("GoldSash", V(2.2, 0.26, 1.2), CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(34)), DARK_LEATHER, Enum.Material.Leather)
		layer("PirateCape", V(1.96, 2.55, 0.14), CFrame.new(0, -0.35, 0.66) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(98, 22, 28), Enum.Material.Fabric)
		for _, sx in { -1.12, 1.12 } do
			layer("GoldPad", V(0.56, 0.28, 0.82), CFrame.new(sx, 0.94, 0), GOLD, Enum.Material.Metal)
		end
	elseif id == "Commando" then
		layer("TacVest", V(2.18, 1.52, 1.22), CFrame.new(0, 0.08, 0), Color3.fromRGB(40, 48, 42), Enum.Material.Fabric)
		for _, sx in { -0.58, 0, 0.58 } do
			layer("AmmoPouch", V(0.42, 0.52, 0.28), CFrame.new(sx, -0.25, -0.68), Color3.fromRGB(54, 66, 52), Enum.Material.Leather)
		end
		layer("RadioPack", V(1.38, 1.38, 0.62), CFrame.new(0, 0.12, 0.82), DARK_STEEL, Enum.Material.Metal)
		layer("Antenna", V(0.1, 1.35, 0.1), CFrame.new(-0.52, 1.18, 0.88), DARK_STEEL, Enum.Material.Metal)
	elseif id == "Admiral" then
		layer("NavyCoat", V(2.16, 1.8, 1.16), CFrame.new(0, -0.04, 0), Color3.fromRGB(22, 40, 84), Enum.Material.Fabric)
		layer("GoldSash", V(2.22, 0.24, 1.2), CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(35)), GOLD, Enum.Material.Metal)
		for _, sx in { -1.08, 1.08 } do
			layer("Epaulet", V(0.76, 0.24, 0.78), CFrame.new(sx, 1.02, 0), GOLD, Enum.Material.Metal)
		end
		layer("Cape", V(1.98, 2.65, 0.14), CFrame.new(0, -0.4, 0.68) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(18, 34, 74), Enum.Material.Fabric)
	elseif id == "AbyssKnight" then
		layer("PlateChest", V(2.24, 1.62, 1.28), CFrame.new(0, 0.1, 0), Color3.fromRGB(44, 62, 102), Enum.Material.Metal)
		layer("RuneCore", V(0.46, 0.68, 0.16), CFrame.new(0, 0.22, -0.66), accent, Enum.Material.Neon)
		for _, sx in { -1.24, 1.24 } do
			layer("KnightPauldron", V(0.78, 0.72, 1.26), CFrame.new(sx, 0.74, 0), Color3.fromRGB(54, 76, 122), Enum.Material.Metal)
			layer("Trim", V(0.82, 0.14, 1.3), CFrame.new(sx, 0.44, 0), accent, Enum.Material.Neon)
		end
		layer("Cape", V(1.96, 2.7, 0.14), CFrame.new(0, -0.42, 0.7) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(24, 40, 74), Enum.Material.Fabric)
	elseif id == "PyroMage" then
		layer("Robe", V(2.18, 1.85, 1.18), CFrame.new(0, -0.06, 0), Color3.fromRGB(98, 26, 26), Enum.Material.Fabric)
		layer("FlameMantle", V(2.32, 0.54, 1.26), CFrame.new(0, 0.76, 0), Color3.fromRGB(128, 32, 26), Enum.Material.Fabric)
		layer("EmberSigil", V(0.56, 0.56, 0.16), CFrame.new(0, 0.22, -0.62), accent, Enum.Material.Neon, Enum.PartType.Ball)
		layer("FlameCape", V(2.04, 2.75, 0.14), CFrame.new(0, -0.42, 0.68) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(84, 20, 22), Enum.Material.Fabric)
	elseif id == "CryoWarden" then
		layer("FrostPlate", V(2.22, 1.62, 1.26), CFrame.new(0, 0.1, 0), Color3.fromRGB(74, 146, 204), Enum.Material.Metal)
		layer("IceCrystal", V(0.58, 0.74, 0.22), CFrame.new(0, 0.24, -0.66), accent, Enum.Material.Ice)
		for _, sx in { -1.24, 1.24 } do
			local p = layer("IcePauldron", V(0.82, 0.78, 1.24), CFrame.new(sx, 0.78, 0) * CFrame.Angles(0, 0, math.rad(sx > 0 and -16 or 16)), Color3.fromRGB(150, 232, 255), Enum.Material.Ice)
			p.Transparency = 0.15
		end
		layer("FrostCape", V(1.98, 2.7, 0.14), CFrame.new(0, -0.42, 0.68) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(48, 108, 162), Enum.Material.Fabric)
	elseif id == "TideTitan" then
		layer("TitanCuirass", V(2.26, 1.64, 1.26), CFrame.new(0, 0.1, 0), GOLD, Enum.Material.Metal)
		layer("StormCore", V(0.58, 0.58, 0.18), CFrame.new(0, 0.26, -0.66), Color3.fromRGB(92, 238, 255), Enum.Material.Neon, Enum.PartType.Ball)
		for _, sx in { -1.26, 1.26 } do
			layer("GoldPauldron", V(0.82, 0.66, 1.28), CFrame.new(sx, 0.78, 0), GOLD, Enum.Material.Metal)
		end
		layer("SeaCape", V(2.1, 2.85, 0.14), CFrame.new(0, -0.45, 0.7) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(22, 92, 134), Enum.Material.Fabric)
	elseif id == "BlorpTrooper" then
		layer("BioPlate", V(2.22, 1.56, 1.24), CFrame.new(0, 0.12, 0), Color3.fromRGB(44, 68, 92), Enum.Material.Metal)
		layer("PlasmaCore", V(0.62, 0.62, 0.18), CFrame.new(0, 0.24, -0.66), accent, Enum.Material.Neon, Enum.PartType.Ball)
		for _, sx in { -1.2, 1.2 } do
			layer("BioPad", V(0.62, 0.68, 1.22), CFrame.new(sx, 0.72, 0), Color3.fromRGB(56, 82, 106), Enum.Material.Metal)
		end
		layer("PlasmaPack", V(1.48, 1.42, 0.72), CFrame.new(0, 0.16, 0.88), DARK_STEEL, Enum.Material.Metal)
		for _, sx in { -0.38, 0.38 } do
			layer("NeonCell", V(1.15, 0.34, 0.34), CFrame.new(sx, 0.2, 1.18) * CFrame.Angles(0, 0, math.rad(90)), accent, Enum.Material.Neon, Enum.PartType.Cylinder)
		end
	elseif id == "Dreadnought" then
		layer("ExoTorso", V(2.44, 1.82, 1.44), CFrame.new(0, 0.12, 0), Color3.fromRGB(54, 62, 76), Enum.Material.Metal)
		layer("ReactorCore", V(0.68, 0.68, 0.2), CFrame.new(0, 0.24, -0.74), accent, Enum.Material.Neon, Enum.PartType.Ball)
		for _, sx in { -1.36, 1.36 } do
			layer("ExoPauldron", V(0.92, 0.86, 1.46), CFrame.new(sx, 0.82, 0), Color3.fromRGB(66, 74, 92), Enum.Material.Metal)
			-- Twin shoulder cannons
			layer("ShoulderCannon", V(0.42, 0.42, 1.45), CFrame.new(sx * 0.92, 1.44, -0.25), DARK_STEEL, Enum.Material.Metal)
			layer("CannonTip", V(0.26, 0.26, 0.18), CFrame.new(sx * 0.92, 1.44, -1.0), accent, Enum.Material.Neon)
		end
		layer("ExoPack", V(1.68, 1.62, 0.82), CFrame.new(0, 0.2, 0.98), DARK_STEEL, Enum.Material.Metal)
	end

	-- Hat & face accessories tagged to Head pose group
	local hero = (Config :: any).CLASS_HEROES[job.Id]
	local gear = if hero then hero.Gear else {}
	local hatModel = Instance.new("Model")
	if gear.Hat or look.Hat then
		hat(hatModel, gear.Hat or look.Hat, headCF, gear.HatColor or look.HatColor or WHITE)
	end
	if gear.Face then
		face(hatModel, gear.Face, headCF, gear.HatColor or accent)
	end
	for _, p in hatModel:GetChildren() do
		if p:IsA("BasePart") then
			local rel = p.CFrame
			p.CFrame = base * rel
			p:SetAttribute("PoseGroup", "Head")
			p:SetAttribute("PoseBase", rel)
			p.Parent = model
		end
	end
	hatModel:Destroy()
end

-- Unique hero idle pose arm/leg angles per class (bold, dynamic silhouettes — zero stiff T-pose).
local function heroPoseAngles(pose: string): (CFrame, CFrame, CFrame, CFrame, CFrame)
	if pose == "Salute" then
		return CFrame.new(-1.5, 3.05, 0.1) * CFrame.Angles(math.rad(-10), 0, math.rad(-10)),
			CFrame.new(1.35, 3.85, -0.55) * CFrame.Angles(math.rad(132), math.rad(-18), math.rad(22)),
			CFrame.new(-0.56, 1, 0.05) * CFrame.Angles(0, math.rad(6), math.rad(-3)),
			CFrame.new(0.56, 1, -0.05) * CFrame.Angles(0, math.rad(-6), math.rad(3)),
			CFrame.Angles(math.rad(-4), math.rad(-8), 0)
	elseif pose == "CrossChest" then
		return CFrame.new(-1.25, 3.05, -0.55) * CFrame.Angles(math.rad(58), math.rad(32), math.rad(18)),
			CFrame.new(1.32, 3.05, -0.52) * CFrame.Angles(math.rad(62), math.rad(-26), math.rad(-14)),
			CFrame.new(-0.58, 1, -0.1) * CFrame.Angles(math.rad(6), math.rad(10), math.rad(-4)),
			CFrame.new(0.58, 1, 0.14) * CFrame.Angles(math.rad(-8), math.rad(-10), math.rad(4)),
			CFrame.Angles(math.rad(-3), math.rad(8), 0)
	elseif pose == "TorchRaise" then
		return CFrame.new(-1.5, 2.95, 0.05) * CFrame.Angles(math.rad(-12), 0, math.rad(-14)),
			CFrame.new(1.52, 3.75, -0.45) * CFrame.Angles(math.rad(125), 0, math.rad(12)),
			CFrame.new(-0.55, 1, 0.08) * CFrame.Angles(math.rad(-4), math.rad(8), math.rad(-3)),
			CFrame.new(0.55, 1, -0.08) * CFrame.Angles(math.rad(5), math.rad(-6), math.rad(3)),
			CFrame.Angles(math.rad(5), math.rad(6), 0)
	elseif pose == "WrenchPose" then
		return CFrame.new(-1.52, 3.0, -0.15) * CFrame.Angles(math.rad(22), 0, math.rad(-12)),
			CFrame.new(1.48, 3.55, -0.35) * CFrame.Angles(math.rad(105), math.rad(-12), math.rad(16)),
			CFrame.new(-0.56, 1, 0.06) * CFrame.Angles(0, math.rad(8), math.rad(-3)),
			CFrame.new(0.56, 1, -0.06) * CFrame.Angles(0, math.rad(-8), math.rad(3)),
			CFrame.Angles(math.rad(-3), math.rad(-10), 0)
	elseif pose == "HarpoonRest" then
		return CFrame.new(-1.52, 2.95, 0.05) * CFrame.Angles(math.rad(-8), 0, math.rad(-12)),
			CFrame.new(1.52, 3.2, -0.45) * CFrame.Angles(math.rad(72), math.rad(-10), math.rad(10)),
			CFrame.new(-0.56, 1, -0.08) * CFrame.Angles(math.rad(4), math.rad(8), math.rad(-3)),
			CFrame.new(0.56, 1, 0.08) * CFrame.Angles(math.rad(-4), math.rad(-8), math.rad(3)),
			CFrame.Angles(0, math.rad(6), 0)
	elseif pose == "MedicHold" then
		return CFrame.new(-1.35, 3.05, -0.42) * CFrame.Angles(math.rad(48), math.rad(24), math.rad(10)),
			CFrame.new(1.38, 3.1, -0.48) * CFrame.Angles(math.rad(54), math.rad(-22), math.rad(-8)),
			CFrame.new(-0.54, 1, 0) * CFrame.Angles(0, math.rad(5), math.rad(-2)),
			CFrame.new(0.54, 1, 0) * CFrame.Angles(0, math.rad(-5), math.rad(2)),
			CFrame.Angles(math.rad(-2), math.rad(-5), 0)
	end
	return CFrame.new(-1.52, 2.98, 0.1) * CFrame.Angles(math.rad(-14), 0, math.rad(-12)),
		CFrame.new(1.48, 3.45, -0.38) * CFrame.Angles(math.rad(92), math.rad(-14), math.rad(14)),
		CFrame.new(-0.56, 1, -0.06) * CFrame.Angles(math.rad(4), math.rad(8), math.rad(-3)),
		CFrame.new(0.56, 1, 0.06) * CFrame.Angles(math.rad(-4), math.rad(-8), math.rad(3)),
		CFrame.Angles(math.rad(-2), math.rad(7), 0)
end

-- Build a high-craft Roblox hero character standing on `cf`, facing cf's front (-Z).
function JobLook.Build(job: { [string]: any }, cf: CFrame): Model
	local look = job.Look or {}
	local skin: Color3 = look.Skin or Color3.fromRGB(234, 184, 146)
	local shirt: Color3 = look.Shirt or Color3.fromRGB(90, 120, 160)
	local pants: Color3 = look.Pants or Color3.fromRGB(60, 60, 70)
	local pose = job.Pose or "ShoulderRest"
	local stars: number = job.Stars or 1
	local isArmored = job.Id == "AbyssKnight" or job.Id == "Dreadnought" or job.Id == "BlorpTrooper"
	local limbMat = if isArmored then Enum.Material.Metal else Enum.Material.Fabric

	local model = Instance.new("Model")
	model.Name = job.Id
	model:SetAttribute("HeroPose", pose)
	local base = cf
	local lArmCF, rArmCF, lLegCF, rLegCF, headTurn = heroPoseAngles(pose)

	rigLimb(model, "LeftLeg", V(1, 2, 1), lLegCF, pants, base, "Leg", limbMat)
	rigLimb(model, "RightLeg", V(1, 2, 1), rLegCF, pants, base, "Leg", limbMat)
	rigLimb(model, "LeftBoot", V(1.08, 0.62, 1.14), lLegCF * CFrame.new(0, -0.72, -0.04), DARK_LEATHER, base, "Leg", if isArmored then Enum.Material.Metal else Enum.Material.Leather)
	rigLimb(model, "RightBoot", V(1.08, 0.62, 1.14), rLegCF * CFrame.new(0, -0.72, -0.04), DARK_LEATHER, base, "Leg", if isArmored then Enum.Material.Metal else Enum.Material.Leather)

	local torsoRel = CFrame.new(0, 3, 0)
	local torso = rigLimb(model, "Torso", V(2, 2, 1), torsoRel, shirt, base, "Upper", limbMat)
	rigLimb(model, "LeftArm", V(1, 2, 1), lArmCF, shirt, base, "LArm", limbMat)
	rigLimb(model, "RightArm", V(1, 2, 1), rArmCF, shirt, base, "RArm", limbMat)
	-- Leather gloves or skin hands
	local handCol = if isArmored then DARK_STEEL else skin
	local handMat = if isArmored then Enum.Material.Metal else Enum.Material.SmoothPlastic
	rigLimb(model, "LeftHand", V(1.04, 0.48, 1.04), lArmCF * CFrame.new(0, -0.82, 0), handCol, base, "LArm", handMat)
	rigLimb(model, "RightHand", V(1.04, 0.48, 1.04), rArmCF * CFrame.new(0, -0.82, 0), handCol, base, "RArm", handMat)

	local headRel = CFrame.new(0, 4.65, 0) * headTurn
	local head = rigLimb(model, "Head", V(2, 1.2, 1.2), headRel, skin, base, "Head", Enum.Material.SmoothPlastic)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = V(1.25, 1.25, 1.25)
	mesh.Parent = head
	local faceDecal = Instance.new("Decal")
	faceDecal.Name = "face"
	faceDecal.Texture = "rbxasset://textures/face.png"
	faceDecal.Face = Enum.NormalId.Front
	faceDecal.Parent = head

	addOutfitLayers(model, job, base, torsoRel, headRel)
	attachAura(torso, job.Accent or GOLD, stars)

	-- Signature tool held in right hand, tagged to RArm pose group
	local toolModel = Instance.new("Model")
	local handRel = rArmCF * CFrame.new(0, -0.95, 0) * CFrame.Angles(math.rad(-55), 0, 0)
	tool(toolModel, look.Tool or "", handRel, look.ToolColor or WHITE)
	for _, p in toolModel:GetChildren() do
		if p:IsA("BasePart") then
			local rel = p.CFrame
			p.CFrame = base * rel
			p:SetAttribute("PoseGroup", "RArm")
			p:SetAttribute("PoseBase", rel)
			p.Parent = model
		end
	end
	toolModel:Destroy()

	model.PrimaryPart = torso
	model.WorldPivot = base
	return model
end

-- Smooth animated hero idle breathing & pose sway for pedestal and Boathouse Showcase heroes.
function JobLook.AnimateHero(model: Model, baseCF: CFrame, t: number)
	local breath = math.sin(t * 2.1)
	local sway = math.sin(t * 1.15)
	local upperOff = CFrame.new(0, breath * 0.05, 0) * CFrame.Angles(math.rad(breath * 1.2), math.rad(sway * 2.2), 0)
	local headOff = CFrame.new(0, breath * 0.06, 0) * CFrame.Angles(math.rad(breath * 1.8), math.rad(sway * 5.5), math.rad(sway * 1.5))
	local rArmOff = CFrame.new(0, breath * 0.06, 0) * CFrame.Angles(math.rad(breath * 2.8), 0, math.rad(sway * 2.5))
	local lArmOff = CFrame.new(0, breath * 0.05, 0) * CFrame.Angles(math.rad(-breath * 2.2), 0, math.rad(-sway * 2.0))
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local rel = p:GetAttribute("PoseBase")
			local grp = p:GetAttribute("PoseGroup")
			if typeof(rel) == "CFrame" then
				local off = if grp == "Head" then headOff
					elseif grp == "RArm" then rArmOff
					elseif grp == "LArm" then lArmOff
					elseif grp == "Upper" then upperOff
					else CFrame.identity
				p.CFrame = baseCF * off * rel
			end
		end
	end
end

local function weldAll(from: Model, to: BasePart, folder: Folder)
	for _, p in from:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = to
			weld.Part1 = p
			weld.Parent = p
			p.Parent = folder
		end
	end
	from:Destroy()
end

function JobLook.Hero(job: { [string]: any }): { Hero: string, Line: string, Pose: string, Gear: { [string]: any } }?
	return (Config :: any).CLASS_HEROES[job.Id]
end

function JobLook.Gear(job: { [string]: any }): { [string]: any }
	local look = job.Look or {}
	local hero = JobLook.Hero(job)
	local gear = table.clone(if hero then hero.Gear else {})
	if not hero then
		gear.Hat = look.Hat
		gear.HatColor = look.HatColor
	end
	gear.Tool = look.Tool
	gear.ToolColor = look.ToolColor
	return gear
end

local function fitTo(model: Model, frame: CFrame, sx: number, sy: number, sz: number)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local rel = frame:ToObjectSpace(p.CFrame)
			local pos = rel.Position
			p.Size = V(p.Size.X * sx, p.Size.Y * sy, p.Size.Z * sz)
			p.CFrame = frame * CFrame.new(pos.X * sx, pos.Y * sy, pos.Z * sz) * rel.Rotation
		end
	end
end

local function cape(model: Model, torso: BasePart, color: Color3, collar: boolean)
	local s = torso.Size
	local len = math.clamp(s.Y * 1.45, 2.4, 3.4)
	local w = math.max(s.X * 0.88, 1.5)
	local topBack = torso.CFrame * CFrame.new(0, s.Y / 2 - 0.05, s.Z / 2 + 0.08)
	local cf = topBack * CFrame.Angles(math.rad(-9), 0, 0) * CFrame.new(0, -len / 2, 0.1)
	part(model, "Cape", V(w, len, 0.1), cf, color, nil, Enum.Material.Fabric)
	part(model, "CapeLining", V(w * 0.92, len - 0.1, 0.04), cf * CFrame.new(0, 0.05, -0.07), color:Lerp(Color3.new(0, 0, 0), 0.45), nil, Enum.Material.Fabric)
	if collar then
		for _, side in { -1, 1 } do
			part(model, "Collar", V(s.X * 0.3, 0.8, 0.08), topBack * CFrame.new(side * s.X * 0.2, 0.38, 0.02) * CFrame.Angles(math.rad(-12), math.rad(side * -28), 0), color, nil, Enum.Material.Fabric)
		end
	end
end

local function scarf(model: Model, torso: BasePart, color: Color3)
	local s = torso.Size
	local neck = torso.CFrame * CFrame.new(0, s.Y / 2 + 0.05, 0)
	part(model, "Scarf", V(s.X * 0.62, 0.35, s.Z * 1.15), neck, color, nil, Enum.Material.Fabric)
	part(model, "ScarfTail", V(0.42, 1.3, 0.1), neck * CFrame.new(s.X * 0.18, -0.6, s.Z / 2 + 0.12) * CFrame.Angles(math.rad(12), 0, math.rad(-6)), color, nil, Enum.Material.Fabric)
end

function JobLook.Dress(job: { [string]: any }, character: Model, noBackTool: boolean?): Folder?
	local C = Config.JOB_OUTFIT
	local gear = JobLook.Gear(job)
	local head = character:FindFirstChild("Head")
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not (head and head:IsA("BasePart") and torso and torso:IsA("BasePart")) then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "JobOutfit"
	local hats = Instance.new("Model")
	local fit = math.clamp(head.Size.X / 2 * C.HatFit, C.HatMin, 1.2)
	local tall = 0.5 + fit / 2
	local top = head.CFrame * CFrame.new(0, head.Size.Y / 2 - 0.6 * tall, 0)
	if gear.Hat and C.Hats ~= false then
		hat(hats, gear.Hat, top, gear.HatColor or WHITE)
		fitTo(hats, top, fit, tall, fit)
	end
	weldAll(hats, head, folder)
	if gear.Face then
		local faces = Instance.new("Model")
		face(faces, gear.Face, head.CFrame, gear.HatColor or WHITE)
		fitTo(faces, head.CFrame, head.Size.X / 2, head.Size.Y / 1.2, head.Size.Z / 2)
		weldAll(faces, head, folder)
	end
	local body = Instance.new("Model")
	if gear.Cape then
		cape(body, torso, gear.Cape, gear.Collar == true)
	end
	if gear.Scarf then
		scarf(body, torso, gear.Scarf)
	end
	local back = torso.CFrame * CFrame.new(C.BackOffset + Vector3.new(0, 0, if gear.Cape then 0.2 else 0)) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(C.BackTilt))
	if not noBackTool and C.BackTool ~= false then
		tool(body, gear.Tool or "", back, gear.ToolColor or WHITE)
	end
	weldAll(body, torso, folder)
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
		end
	end
	folder.Parent = character
	return folder
end

function JobLook.PerkLines(level: { [string]: any }): { string }
	local out = {}
	if level.BiteMult then
		table.insert(out, `🎣 Fish bite {math.floor((1 - level.BiteMult) * 100 + 0.5)}% sooner`)
	end
	if level.CookMult then
		table.insert(out, `🍳 Cooks {level.CookMult}× food portions`)
	end
	if level.HungerSlow then
		table.insert(out, `🍖 {math.floor(level.HungerSlow * 100 + 0.5)}% slower hunger`)
	end
	if level.ChestLootMult then
		table.insert(out, `🏴‍☠️ +{math.floor((level.ChestLootMult - 1) * 100 + 0.5)}% bonus chest loot`)
	end
	if level.LootMult then
		table.insert(out, `🧲 +{math.floor((level.LootMult - 1) * 100 + 0.5)}% loot & scrap`)
	end
	if level.NetSpeedMult then
		table.insert(out, `🕸️ +{math.floor((level.NetSpeedMult - 1) * 100 + 0.5)}% net speed`)
	end
	if level.SwimSpeedMult then
		table.insert(out, `🏊 +{math.floor((level.SwimSpeedMult - 1) * 100 + 0.5)}% swim speed`)
	end
	if level.BreathMult then
		table.insert(out, `🫧 +{math.floor((level.BreathMult - 1) * 100 + 0.5)}% underwater breath`)
	end
	if level.CraftDiscount then
		table.insert(out, `🔧 {math.floor(level.CraftDiscount * 100 + 0.5)}% cheaper crafting`)
	end
	if level.StructureHealthMult then
		table.insert(out, `🛡️ +{math.floor((level.StructureHealthMult - 1) * 100 + 0.5)}% raft armor`)
	end
	if level.DamageReduction then
		table.insert(out, `🛡️ {math.floor(level.DamageReduction * 100 + 0.5)}% damage reduction`)
	end
	if level.ShieldRegen then
		table.insert(out, `⚡ +{level.ShieldRegen}/s exo-shield regen`)
	end
	if level.HealMult then
		table.insert(out, `💊 +{math.floor((level.HealMult - 1) * 100 + 0.5)}% stronger heals`)
	end
	if level.ReviveSpeedMult then
		table.insert(out, `⚡ +{math.floor((level.ReviveSpeedMult - 1) * 100 + 0.5)}% revive speed`)
	end
	if level.DamageMult then
		table.insert(out, `⚔️ +{math.floor((level.DamageMult - 1) * 100 + 0.5)}% damage`)
	end
	if level.WeakSpotMult then
		table.insert(out, `🎯 +{math.floor((level.WeakSpotMult - 1) * 100 + 0.5)}% weak-spot damage`)
	end
	if level.BurnDamage then
		table.insert(out, `🔥 +{math.floor((level.BurnDamage - 1) * 100 + 0.5)}% burn damage`)
	end
	if level.FireBurnMult then
		table.insert(out, `🔥 +{math.floor((level.FireBurnMult - 1) * 100 + 0.5)}% fire burn time`)
	end
	if level.ChillSlow then
		table.insert(out, `❄️ Chills & slows foes {math.floor(level.ChillSlow * 100 + 0.5)}%`)
	end
	if level.LightRadiusMult then
		table.insert(out, `💡 +{math.floor((level.LightRadiusMult - 1) * 100 + 0.5)}% light radius`)
	end
	if level.ShadowResist then
		table.insert(out, `🌙 {math.floor(level.ShadowResist * 100 + 0.5)}% shadow resist`)
	end
	if level.GunCooldownMult then
		table.insert(out, `🔫 {math.floor((1 - level.GunCooldownMult) * 100 + 0.5)}% faster fire rate`)
	end
	if level.HeatCoolMult then
		table.insert(out, `❄️ +{math.floor((level.HeatCoolMult - 1) * 100 + 0.5)}% faster cooling`)
	end
	if level.AmmoSaveChance then
		table.insert(out, `✨ {math.floor(level.AmmoSaveChance * 100 + 0.5)}% free-shot chance`)
	end
	if level.CrewAuraMult then
		table.insert(out, `📣 +{math.floor((level.CrewAuraMult - 1) * 100 + 0.5)}% crew aura buff`)
	end
	if level.BoatSpeedMult then
		table.insert(out, `🚤 +{math.floor((level.BoatSpeedMult - 1) * 100 + 0.5)}% boat speed`)
	end
	if level.HealthBonus then
		table.insert(out, `❤️ +{level.HealthBonus} max health`)
	end
	if level.Foe and level.FoeMult then
		local who = ({ Glowjaw = "🐊 Glowjaw", Mimic = "👻 mimics", Boss = "👑 bosses", Alien = "👽 aliens" })[level.Foe] or level.Foe
		table.insert(out, `💥 {level.FoeMult}x hits on {who}`)
	end
	if level.Backpack then
		table.insert(out, `🎒 Backpack {level.Backpack} slots`)
	end
	if level.Starter then
		local ItemInfo = require(script.Parent:WaitForChild("ItemInfo")) :: any
		local names = {}
		for item in level.Starter do
			table.insert(names, item)
		end
		table.sort(names)
		for _, item in names do
			local info = ItemInfo.Get(item)
			table.insert(out, `{info.Icon} Start with {level.Starter[item]} {info.Title}`)
		end
	end
	return out
end

function JobLook.Find(id: any): { [string]: any }?
	for _, c in Config.CLASSES do
		if c.Id == id then
			return c
		end
	end
	return nil
end

function JobLook.Quest(id: any, level: number): { Icon: string, Text: string, Stat: string, Goal: number }?
	local stat = Config.CLASS_QUEST_STAT[tostring(id)]
	local q = stat and Config.CLASS_QUESTS[stat]
	local goal = q and q.Goals[level - 1]
	if not q or not goal then
		return nil
	end
	return { Icon = q.Icon, Text = (string.gsub(q.Text, "{n}", tostring(goal))), Stat = stat :: string, Goal = goal }
end

function JobLook.StatOf(player: Player, stat: string): number
	local v = player:GetAttribute(if stat == "BestDay" then "BestDay" else "Stat_" .. stat)
	return if typeof(v) == "number" then v else 0
end

return JobLook
