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
function JobLook.Build(job: { [string]: any }, cf: CFrame): Model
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

-- Short perk lines for a level table (Config.CLASSES[..].Levels[n]), e.g. "🎣 Bites 30% sooner".
function JobLook.PerkLines(level: { [string]: any }): { string }
	local out = {}
	if level.BiteMult then
		table.insert(out, `🎣 Fish bite {math.floor((1 - level.BiteMult) * 100 + 0.5)}% sooner`)
	end
	if level.LootMult then
		table.insert(out, `🪓 Break in {math.floor((level.LootMult - 1) * 100 + 0.5)}% faster`)
	end
	if level.DamageMult then
		table.insert(out, `⚔️ Hit {math.floor((level.DamageMult - 1) * 100 + 0.5)}% harder`)
	end
	if level.HealthBonus then
		table.insert(out, `❤️ +{level.HealthBonus} health`)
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

return JobLook
