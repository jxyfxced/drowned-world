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
	end
end

-- A standing job character, feet at cf's position, facing cf's look vector. Anchored, no collision.
-- A real character for the class when one is loaded (Shared.Rigs.ClassRigs; JobsService puts them in
-- ReplicatedStorage.ClassModels): brother A 2026-12-10 "upgrade all classes characters like popular games".
-- Stands with its feet on cf, facing cf's front (-Z), anchored, no scripts.
local function avatarFor(job: { [string]: any }, cf: CFrame): Model?
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("ClassModels")
	local src = folder and (folder:FindFirstChild(job.Id) or (if job.RigId then folder:FindFirstChild(job.RigId) else nil))
	if not (src and src:IsA("Model")) then
		return nil
	end
	local m = src:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = true
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local box, size = m:GetBoundingBox()
	local _, yaw, _ = box:ToEulerAnglesYXZ()
	local flat = CFrame.new(box.Position) * CFrame.Angles(0, yaw, 0)
	local bottom = flat * CFrame.new(0, -size.Y / 2, 0)
	m:PivotTo(cf * bottom:ToObjectSpace(m:GetPivot()))
	m.Name = job.Id
	-- the class's starter tool in its right hand (the hits show each class holding what it starts with)
	local look = job.Look or {}
	local rh = m:FindFirstChild("RightHand")
	if rh and rh:IsA("BasePart") and look.Tool then
		local held = Instance.new("Model")
		tool(held, look.Tool, rh.CFrame * CFrame.new(0.1, 0.1, -0.3), look.ToolColor or WHITE) -- from the hand itself, so it turns with it
		for _, p in held:GetChildren() do
			p:SetAttribute("Held", true) -- moves with the right hand in the Classes panel pose (ClassPose)
			p.Parent = m
		end
		held:Destroy()
	end
	return m
end

function JobLook.Build(job: { [string]: any }, cf: CFrame): Model
	local real = avatarFor(job, cf)
	if real then
		return real
	end
	local look = job.Look or {}
	local skin: Color3 = look.Skin or Color3.fromRGB(234, 184, 146)
	local shirt: Color3 = look.Shirt or Color3.fromRGB(90, 120, 160)
	local pants: Color3 = look.Pants or Color3.fromRGB(60, 60, 70)
	local model = Instance.new("Model")
	model.Name = job.Id
	local base = cf * CFrame.new(0, 0, 0)
	part(model, "LeftLeg", V(1, 2, 1), base * CFrame.new(-0.5, 1, 0), pants)
	part(model, "RightLeg", V(1, 2, 1), base * CFrame.new(0.5, 1, 0), pants)
	local torso = part(model, "Torso", V(2, 2, 1), base * CFrame.new(0, 3, 0), shirt)
	part(model, "LeftArm", V(1, 2, 1), base * CFrame.new(-1.5, 3, 0), shirt)
	local rightArm = base * CFrame.new(1.5, 3, -0.5) * CFrame.Angles(math.rad(50), 0, 0)
	part(model, "RightArm", V(1, 2, 1), rightArm, shirt)
	local headCf = base * CFrame.new(0, 4.6, 0)
	local head = part(model, "Head", V(2, 1.2, 1.2), headCf, skin)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = V(1.25, 1.25, 1.25)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head
	hat(model, look.Hat or "", headCf, look.HatColor or WHITE)
	local hand = rightArm * CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-50), 0, 0)
	tool(model, look.Tool or "", hand, look.ToolColor or WHITE)
	model.PrimaryPart = torso
	return model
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
