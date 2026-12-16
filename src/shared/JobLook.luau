--!strict
-- JobLook: builds a crew job's character (a simple block figure in the job's outfit, hat and tool) from
-- Config.CLASSES[..].Look, and the perk lines shown on cards. Used by JobsService (the mannequins in the Jobs
-- shop) and LobbyHud (the big character in the job picker). Placeholder art: docs/art-needed.md.

local Config = require(script.Parent:WaitForChild("Config"))

local JobLook = {}

local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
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

local function hat(model: Model, kind: string, head: CFrame, color: Color3)
	if kind == "Cap" then
		part(model, "Hat", V(2.1, 0.5, 2.1), head * CFrame.new(0, 0.75, 0), color)
		part(model, "Brim", V(1.6, 0.15, 1), head * CFrame.new(0, 0.55, -1.3), color)
	elseif kind == "Helmet" then
		part(model, "Hat", V(2.3, 1, 2.3), head * CFrame.new(0, 0.6, 0), color)
		part(model, "Brim", V(2.7, 0.15, 2.7), head * CFrame.new(0, 0.2, 0.15), color)
	elseif kind == "Bucket" then
		part(model, "Hat", V(2.2, 0.8, 2.2), head * CFrame.new(0, 0.8, 0), color)
		part(model, "Brim", V(2.9, 0.15, 2.9), head * CFrame.new(0, 0.45, 0), color)
	elseif kind == "Beanie" then
		part(model, "Hat", V(2.15, 0.9, 2.15), head * CFrame.new(0, 0.65, 0), color)
		part(model, "Pom", V(0.6, 0.6, 0.6), head * CFrame.new(0, 1.3, 0), WHITE, Enum.PartType.Ball)
	elseif kind == "Wide" then
		part(model, "Hat", V(1.9, 0.8, 1.9), head * CFrame.new(0, 0.9, 0), color)
		part(model, "Brim", V(3.6, 0.15, 3.6), head * CFrame.new(0, 0.5, 0), color)
	elseif kind == "Top" then
		part(model, "Hat", V(1.7, 1.6, 1.7), head * CFrame.new(0, 1.3, 0), color)
		part(model, "Brim", V(2.4, 0.15, 2.4), head * CFrame.new(0, 0.55, 0), color)
	elseif kind == "Hood" then
		part(model, "Hat", V(2.25, 1.2, 2.3), head * CFrame.new(0, 0.45, 0.1), color)
		part(model, "Mask", V(1.6, 0.6, 0.3), head * CFrame.new(0, 0.2, -1.05), Color3.fromRGB(160, 220, 240))
	elseif kind == "Band" then
		part(model, "Hat", V(2.1, 0.4, 2.1), head * CFrame.new(0, 0.55, 0), WHITE)
		part(model, "Cross", V(0.5, 0.3, 0.1), head * CFrame.new(0, 0.55, -1.06), color)
	elseif kind == "CatEars" then -- a beanie with two pointy cat ears (the cute cat-ear kid)
		part(model, "Hat", V(2.15, 0.8, 2.15), head * CFrame.new(0, 0.65, 0), color)
		for _, s in { -1, 1 } do
			part(model, "Ear", V(0.25, 0.8, 0.7), head * CFrame.new(s * 0.65, 1.3, 0) * CFrame.Angles(0, math.rad(90), math.rad(s * -12)), color, Enum.PartType.Wedge)
			part(model, "EarInside", V(0.27, 0.5, 0.4), head * CFrame.new(s * 0.65, 1.22, -0.05) * CFrame.Angles(0, math.rad(90), math.rad(s * -12)), Color3.fromRGB(255, 190, 200), Enum.PartType.Wedge)
		end
	elseif kind == "Tricorn" then -- pirate hat: wide dark brim, a tall crown, a white skull badge
		part(model, "Hat", V(1.9, 0.9, 1.9), head * CFrame.new(0, 0.95, 0), color)
		part(model, "Brim", V(3.2, 0.2, 2.6), head * CFrame.new(0, 0.55, 0), color)
		part(model, "Badge", V(0.5, 0.5, 0.1), head * CFrame.new(0, 0.95, -0.97), WHITE, Enum.PartType.Ball)
	elseif kind == "Headband" then -- anime ninja headband with two tails flying behind
		part(model, "Hat", V(2.12, 0.35, 2.12), head * CFrame.new(0, 0.35, 0), color)
		part(model, "Plate", V(0.8, 0.3, 0.08), head * CFrame.new(0, 0.35, -1.07), Color3.fromRGB(190, 195, 205))
		for _, s in { -1, 1 } do
			part(model, "Tail", V(0.25, 0.12, 1.4), head * CFrame.new(s * 0.25, 0.2, 1.6) * CFrame.Angles(math.rad(-20), math.rad(s * 15), 0), color)
		end
	elseif kind == "Antenna" then -- robot: a little antenna with a glowing ball
		part(model, "Hat", V(0.15, 0.9, 0.15), head * CFrame.new(0, 1.1, 0), Color3.fromRGB(170, 175, 185))
		local ball = part(model, "Ball", V(0.45, 0.45, 0.45), head * CFrame.new(0, 1.6, 0), color, Enum.PartType.Ball)
		ball.Material = Enum.Material.Neon
	end
end

-- Face pieces (CLASS_HEROES Gear.Face), on a 2-wide block head like the hats.
local function face(model: Model, kind: string, head: CFrame, color: Color3)
	local BLACK = Color3.fromRGB(25, 25, 30)
	if kind == "Shades" then
		part(model, "Shades", V(1.7, 0.12, 0.08), head * CFrame.new(0, 0.12, -1.02), BLACK)
		for _, s in { -1, 1 } do
			part(model, "Lens", V(0.62, 0.38, 0.08), head * CFrame.new(s * 0.42, 0.02, -1.04), BLACK)
		end
	elseif kind == "Goggles" then
		part(model, "Strap", V(2.15, 0.22, 2.15), head * CFrame.new(0, 0.4, 0), BLACK)
		for _, s in { -1, 1 } do
			local g = part(model, "Lens", V(0.2, 0.6, 0.6), head * CFrame.new(s * 0.4, 0.42, -1.05) * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder)
			g.Material = Enum.Material.Glass
		end
	elseif kind == "Mask" then
		part(model, "Mask", V(2.08, 0.55, 2.08), head * CFrame.new(0, -0.35, 0), BLACK)
	elseif kind == "RedEyes" then
		for _, s in { -1, 1 } do
			local e = part(model, "Eye", V(0.22, 0.14, 0.06), head * CFrame.new(s * 0.32, 0.12, -1.03), Color3.fromRGB(255, 30, 40))
			e.Material = Enum.Material.Neon
		end
	elseif kind == "Visor" then
		local v = part(model, "Visor", V(1.8, 0.35, 0.1), head * CFrame.new(0, 0.1, -1.03), color)
		v.Material = Enum.Material.Neon
	elseif kind == "Patch" then
		part(model, "Patch", V(0.45, 0.4, 0.08), head * CFrame.new(0.38, 0.1, -1.04), BLACK)
		part(model, "Strap", V(2.1, 0.08, 2.1), head * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(-18)), BLACK)
	end
end

local function tool(model: Model, kind: string, hand: CFrame, color: Color3)
	local wood = Color3.fromRGB(120, 80, 45)
	if kind == "Rod" then
		part(model, "Tool", V(0.2, 5, 0.2), hand * CFrame.new(0, 1.6, -0.6) * CFrame.Angles(math.rad(-25), 0, 0), color)
	elseif kind == "Axe" then
		part(model, "Tool", V(0.3, 3, 0.3), hand * CFrame.new(0, 0.6, -0.3), wood)
		part(model, "Head", V(0.2, 0.9, 1.1), hand * CFrame.new(0, 1.8, -0.7), color)
	elseif kind == "Shield" then
		part(model, "Tool", V(0.3, 2.4, 2), hand * CFrame.new(0.3, 0, -0.2), color)
	elseif kind == "Box" then
		part(model, "Tool", V(1.4, 1, 0.8), hand * CFrame.new(0, -0.2, -0.6), color)
		part(model, "Cross", V(0.6, 0.2, 0.05), hand * CFrame.new(0, -0.2, -1.02), WHITE)
	elseif kind == "Tank" then
		part(model, "Tool", V(1, 2.4, 1), hand * CFrame.new(0, 0.2, -0.5), color)
	elseif kind == "Ring" then
		part(model, "Tool", V(0.5, 2, 2), hand * CFrame.new(0.3, 0, -0.5), color, Enum.PartType.Cylinder)
	elseif kind == "Pan" then
		part(model, "Tool", V(0.2, 0.2, 1.4), hand * CFrame.new(0, 0, -0.7), color)
		part(model, "Head", V(0.25, 1.6, 1.6), hand * CFrame.new(0, 0, -1.9) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.PartType.Cylinder)
	elseif kind == "Lamp" then
		part(model, "Tool", V(0.8, 1.1, 0.8), hand * CFrame.new(0, -0.5, -0.5), color)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 8
		light.Brightness = 1.2
		light.Parent = model:FindFirstChild("Tool")
	elseif kind == "Wrench" then
		part(model, "Tool", V(0.25, 1.8, 0.25), hand * CFrame.new(0, 0.4, -0.4), color)
		part(model, "Head", V(0.25, 0.4, 0.7), hand * CFrame.new(0, 1.3, -0.4), color)
	elseif kind == "Rope" then
		part(model, "Tool", V(0.5, 1.3, 1.3), hand * CFrame.new(0.2, -0.2, -0.4), color, Enum.PartType.Cylinder)
	elseif kind == "Bag" then
		part(model, "Tool", V(1.2, 1.3, 0.8), hand * CFrame.new(0, -0.8, -0.3), color)
	elseif kind == "Stick" then
		part(model, "Tool", V(0.3, 5.5, 0.3), hand * CFrame.new(0, 1.2, -0.3), color)
		part(model, "Head", V(0.2, 0.2, 0.9), hand * CFrame.new(0, 3.9, -0.6), Color3.fromRGB(170, 170, 175))
	elseif kind == "Map" then
		part(model, "Tool", V(0.08, 1.4, 1.8), hand * CFrame.new(0, 0.2, -0.8) * CFrame.Angles(0, math.rad(60), 0), color)
	elseif kind == "Blaster" then
		part(model, "Tool", V(0.45, 0.45, 1.7), hand * CFrame.new(0, 0.25, -0.85), Color3.fromRGB(48, 62, 80))
		local core = part(model, "Core", V(0.28, 0.28, 0.9), hand * CFrame.new(0, 0.32, -1.05), color)
		core.Material = Enum.Material.Neon
		local muzzle = part(model, "Muzzle", V(0.18, 0.48, 0.48), hand * CFrame.new(0, 0.25, -1.75) * CFrame.Angles(0, math.rad(90), 0), color, Enum.PartType.Cylinder)
		muzzle.Material = Enum.Material.Neon
	end
end

-- Classic blocky Roblox hero rig with layered 3D coastal/survival outfit, accessories, and unique hero idle pose.
local function rigLimb(parent: Model, name: string, size: Vector3, relCF: CFrame, color: Color3, base: CFrame, group: string): Part
	local p = part(parent, name, size, base * relCF, color)
	p:SetAttribute("PoseGroup", group)
	p:SetAttribute("PoseBase", relCF)
	return p
end

local function addOutfitLayers(model: Model, job: { [string]: any }, base: CFrame, torsoCF: CFrame, headCF: CFrame)
	local look = job.Look or {}
	local accent: Color3 = job.Accent or Color3.fromRGB(110, 215, 255)
	local vestCol: Color3 = look.Vest or accent
	local dark = Color3.fromRGB(36, 40, 48)
	local leather = Color3.fromRGB(102, 68, 42)
	local brass = Color3.fromRGB(235, 195, 82)
	local function layer(name: string, size: Vector3, rel: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
		local p = part(model, name, size, base * torsoCF * rel, col, shape)
		if mat then
			p.Material = mat
		end
		p:SetAttribute("PoseGroup", "Upper")
		p:SetAttribute("PoseBase", torsoCF * rel)
		return p
	end
	-- Belt & buckle on every hero
	layer("Belt", V(2.08, 0.28, 1.12), CFrame.new(0, -0.78, 0), leather, Enum.Material.Leather)
	layer("Buckle", V(0.42, 0.32, 0.14), CFrame.new(0, -0.78, -0.56), brass, Enum.Material.Metal)
	-- Class-specific layered 3D coastal/survival gear
	if job.Id == "Salvager" then
		layer("Vest", V(2.08, 1.45, 1.1), CFrame.new(0, 0.12, 0), vestCol, Enum.Material.Fabric)
		layer("Pack", V(1.4, 1.5, 0.65), CFrame.new(0, 0.1, 0.82), leather, Enum.Material.Fabric)
		layer("Coil", V(0.28, 0.8, 0.8), CFrame.new(0, 0.95, 0.82) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(215, 190, 140), Enum.Material.Fabric, Enum.PartType.Cylinder)
	elseif job.Id == "Diver" then
		layer("Harness", V(2.08, 0.32, 1.12), CFrame.new(0, 0.25, 0), vestCol)
		for _, sx in { -0.4, 0.4 } do
			layer("ScubaTank", V(1.6, 0.54, 0.54), CFrame.new(sx, 0.15, 0.82) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 205, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		layer("Gauge", V(0.36, 0.36, 0.12), CFrame.new(-0.45, 0.3, -0.58), accent, Enum.Material.Neon, Enum.PartType.Ball)
	elseif job.Id == "Engineer" then
		layer("HiVis", V(2.1, 1.5, 1.12), CFrame.new(0, 0.08, 0), vestCol, Enum.Material.Fabric)
		layer("Stripe", V(2.14, 0.22, 1.16), CFrame.new(0, -0.2, 0), Color3.fromRGB(255, 235, 95), Enum.Material.Neon)
		layer("Pauldron", V(0.75, 0.55, 1.18), CFrame.new(-1.15, 0.72, 0), Color3.fromRGB(165, 172, 185), Enum.Material.Metal)
		layer("ToolPack", V(1.3, 1.1, 0.55), CFrame.new(0, 0.0, 0.78), dark, Enum.Material.Metal)
	elseif job.Id == "Medic" then
		layer("Coat", V(2.1, 1.65, 1.1), CFrame.new(0, 0.0, 0), Color3.fromRGB(246, 248, 252), Enum.Material.Fabric)
		layer("CrossH", V(0.7, 0.22, 0.12), CFrame.new(0, 0.28, -0.58), vestCol, Enum.Material.Neon)
		layer("CrossV", V(0.22, 0.7, 0.12), CFrame.new(0, 0.28, -0.58), vestCol, Enum.Material.Neon)
		layer("MedPack", V(1.35, 1.25, 0.58), CFrame.new(0, 0.12, 0.8), vestCol)
	elseif job.Id == "Hunter" then
		layer("Bandolier", V(2.2, 0.26, 1.18), CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(-35)), leather, Enum.Material.Leather)
		layer("Quiver", V(1.7, 0.52, 0.52), CFrame.new(0.4, 0.25, 0.78) * CFrame.Angles(0, 0, math.rad(72)), leather, Enum.Material.Wood, Enum.PartType.Cylinder)
		layer("Collar", V(2.12, 0.36, 1.16), CFrame.new(0, 0.82, 0), Color3.fromRGB(110, 145, 70), Enum.Material.Fabric)
	elseif job.Id == "Torchbearer" then
		layer("CloakTop", V(2.14, 0.55, 1.18), CFrame.new(0, 0.72, 0), Color3.fromRGB(64, 40, 88), Enum.Material.Fabric)
		layer("Cape", V(1.9, 2.5, 0.14), CFrame.new(0, -0.35, 0.65) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(58, 36, 82), Enum.Material.Fabric)
		layer("EmberCore", V(0.42, 0.42, 0.16), CFrame.new(0, 0.2, -0.58), accent, Enum.Material.Neon, Enum.PartType.Ball)
	elseif job.Id == "Gunner" then
		layer("ChestPlate", V(2.14, 1.45, 1.2), CFrame.new(0, 0.12, 0), Color3.fromRGB(62, 74, 92), Enum.Material.Metal)
		layer("Core", V(0.56, 0.56, 0.16), CFrame.new(0, 0.24, -0.62), accent, Enum.Material.Neon, Enum.PartType.Ball)
		for _, sx in { -1.18, 1.18 } do
			layer("ArmorPad", V(0.55, 0.65, 1.18), CFrame.new(sx, 0.68, 0), Color3.fromRGB(70, 84, 102), Enum.Material.Metal)
		end
		layer("PowerPack", V(1.4, 1.35, 0.65), CFrame.new(0, 0.15, 0.85), dark, Enum.Material.Metal)
	elseif job.Id == "Commander" then
		layer("Coat", V(2.12, 1.75, 1.14), CFrame.new(0, -0.02, 0), Color3.fromRGB(24, 44, 92), Enum.Material.Fabric)
		layer("Sash", V(2.18, 0.24, 1.18), CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(35)), brass, Enum.Material.Metal)
		for _, sx in { -1.05, 1.05 } do
			layer("Epaulet", V(0.72, 0.22, 0.72), CFrame.new(sx, 1.02, 0), brass, Enum.Material.Metal)
		end
		layer("Cape", V(1.95, 2.6, 0.14), CFrame.new(0, -0.4, 0.66) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(26, 46, 98), Enum.Material.Fabric)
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
	-- returns: leftArmCF, rightArmCF, leftLegCF, rightLegCF, headTurnCF (relative to torso/base)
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
	-- Default: ShoulderRest (Salvager)
	return CFrame.new(-1.52, 2.98, 0.1) * CFrame.Angles(math.rad(-14), 0, math.rad(-12)),
		CFrame.new(1.48, 3.45, -0.38) * CFrame.Angles(math.rad(92), math.rad(-14), math.rad(14)),
		CFrame.new(-0.56, 1, -0.06) * CFrame.Angles(math.rad(4), math.rad(8), math.rad(-3)),
		CFrame.new(0.56, 1, 0.06) * CFrame.Angles(math.rad(-4), math.rad(-8), math.rad(3)),
		CFrame.Angles(math.rad(-2), math.rad(7), 0)
end

-- Build a classic blocky Roblox hero character standing on `cf`, facing cf's front (-Z).
function JobLook.Build(job: { [string]: any }, cf: CFrame): Model
	local look = job.Look or {}
	local skin: Color3 = look.Skin or Color3.fromRGB(234, 184, 146)
	local shirt: Color3 = look.Shirt or Color3.fromRGB(90, 120, 160)
	local pants: Color3 = look.Pants or Color3.fromRGB(60, 60, 70)
	local pose = job.Pose or "ShoulderRest"
	local model = Instance.new("Model")
	model.Name = job.Id
	model:SetAttribute("HeroPose", pose)
	local base = cf
	local lArmCF, rArmCF, lLegCF, rLegCF, headTurn = heroPoseAngles(pose)

	rigLimb(model, "LeftLeg", V(1, 2, 1), lLegCF, pants, base, "Leg")
	rigLimb(model, "RightLeg", V(1, 2, 1), rLegCF, pants, base, "Leg")
	-- Sturdy boots on every hero
	rigLimb(model, "LeftBoot", V(1.06, 0.6, 1.12), lLegCF * CFrame.new(0, -0.72, -0.04), Color3.fromRGB(48, 38, 32), base, "Leg")
	rigLimb(model, "RightBoot", V(1.06, 0.6, 1.12), rLegCF * CFrame.new(0, -0.72, -0.04), Color3.fromRGB(48, 38, 32), base, "Leg")

	local torsoRel = CFrame.new(0, 3, 0)
	local torso = rigLimb(model, "Torso", V(2, 2, 1), torsoRel, shirt, base, "Upper")
	rigLimb(model, "LeftArm", V(1, 2, 1), lArmCF, shirt, base, "LArm")
	rigLimb(model, "RightArm", V(1, 2, 1), rArmCF, shirt, base, "RArm")
	-- Blocky hands in skin tone at limb ends
	rigLimb(model, "LeftHand", V(1.02, 0.48, 1.02), lArmCF * CFrame.new(0, -0.82, 0), skin, base, "LArm")
	rigLimb(model, "RightHand", V(1.02, 0.48, 1.02), rArmCF * CFrame.new(0, -0.82, 0), skin, base, "RArm")

	local headRel = CFrame.new(0, 4.65, 0) * headTurn
	local head = rigLimb(model, "Head", V(2, 1.2, 1.2), headRel, skin, base, "Head")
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

	-- Signature tool held in right hand, tagged to RArm pose group so it breathes/sways with the hand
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

-- The class hero (Config.CLASS_HEROES) for a job: Hero name, Line, Pose, Gear; nil for a class without one.
function JobLook.Hero(job: { [string]: any }): { Hero: string, Line: string, Pose: string, Gear: { [string]: any } }?
	return (Config :: any).CLASS_HEROES[job.Id]
end

-- What a class wears on a player's avatar: the hero's Gear, the job's Look hat when the hero names none, its tool.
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

-- Resize pieces built for a 2-wide block head (centre `frame`) to a real head: x/z/y scales.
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

-- A cape from the shoulders (Collar: a tall vampire collar behind the head) and a scarf round the neck.
local function cape(model: Model, torso: BasePart, color: Color3, collar: boolean)
	local s = torso.Size
	local len = math.clamp(s.Y * 1.45, 2.4, 3.4)
	local w = math.max(s.X * 0.88, 1.5) -- slim bodies still get a cape you can see
	local topBack = torso.CFrame * CFrame.new(0, s.Y / 2 - 0.05, s.Z / 2 + 0.08)
	-- tilted back (+z is behind the torso), so it hangs clear of the body and a backpack
	local cf = topBack * CFrame.Angles(math.rad(-9), 0, 0) * CFrame.new(0, -len / 2, 0.1)
	part(model, "Cape", V(w, len, 0.1), cf, color)
	part(model, "CapeLining", V(w * 0.92, len - 0.1, 0.04), cf * CFrame.new(0, 0.05, -0.07), color:Lerp(Color3.new(0, 0, 0), 0.45))
	if collar then
		for _, side in { -1, 1 } do
			part(model, "Collar", V(s.X * 0.3, 0.8, 0.08), topBack * CFrame.new(side * s.X * 0.2, 0.38, 0.02) * CFrame.Angles(math.rad(-12), math.rad(side * -28), 0), color)
		end
	end
end

local function scarf(model: Model, torso: BasePart, color: Color3)
	local s = torso.Size
	local neck = torso.CFrame * CFrame.new(0, s.Y / 2 + 0.05, 0)
	part(model, "Scarf", V(s.X * 0.62, 0.35, s.Z * 1.15), neck, color)
	part(model, "ScarfTail", V(0.42, 1.3, 0.1), neck * CFrame.new(s.X * 0.18, -0.6, s.Z / 2 + 0.12) * CFrame.Angles(math.rad(12), 0, math.rad(-6)), color)
end

-- The class hero's pieces on a real character (a player or the Classes panel's avatar): hat and face bit on the head,
-- cape / scarf on the torso, the class tool slung on the back. Welded, massless, no collision, in a Folder "JobOutfit"
-- inside the character. Pieces are made for a 2-wide block head and fitted to the real head (Config.JOB_OUTFIT.HatFit).
-- Never touches the character's own clothes, colours or accessories (JobsService puts a clashing accessory away).
-- Returns nil without a Head and torso.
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
		-- narrow x/z (size and offset) to the real head, height a bit less, so the hat still sits on top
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
	-- the tool on the back, pushed out past a cape
	local back = torso.CFrame * CFrame.new(C.BackOffset + Vector3.new(0, 0, if gear.Cape then 0.2 else 0)) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(C.BackTilt))
	if not noBackTool and C.BackTool ~= false then -- (the Classes panel's avatar holds its tool already)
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
-- Short perk lines for a level table (Config.CLASSES[..].Levels[n]), e.g. "🎣 Bites 30% sooner".
function JobLook.PerkLines(level: { [string]: any }): { string }
	local out = {}
	if level.BiteMult then
		table.insert(out, `🎣 Fish bite {math.floor((1 - level.BiteMult) * 100 + 0.5)}% sooner`)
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
	if level.FireBurnMult then
		table.insert(out, `🔥 +{math.floor((level.FireBurnMult - 1) * 100 + 0.5)}% fire burn time`)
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

-- The quest a class needs for `level` (2 or 3), or nil (level 1, or unknown). Have = from player attributes the server
-- sets (BestDay; Stat_<name> from ProgressService), so the client can show it; JobsService checks the save itself.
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
