--!strict
-- CompanionFollower: renders cute 3D floating/following Sunny Bay companions beside every player who has
-- EquippedCompanion set, in both the Marina Lobby and runs. Lightweight, zero-collision, smooth bob & spring follow.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local V = Vector3.new
local BLACK = Color3.fromRGB(22, 24, 30)
local WHITE = Color3.new(1, 1, 1)

local folder = Instance.new("Folder")
folder.Name = "CompanionPets"
folder.Parent = workspace

local function findComp(id: any): { [string]: any }?
	for _, c in Config.COMPANIONS do
		if c.Id == id then
			return c
		end
	end
	return nil
end

local function part(model: Model, name: string, size: Vector3, rel: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = rel
	p.Color = col
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p:SetAttribute("RelCF", rel)
	p.Parent = model
	return p
end

local function buildCompanion(def: { [string]: any }): Model
	local m = Instance.new("Model")
	m.Name = def.Id
	local c: Color3 = def.Color
	local a: Color3 = def.Accent
	local s = def.Shape

	if s == "Crab" then
		part(m, "Body", V(1.3, 0.72, 1.0), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, sx in { -0.78, 0.78 } do
			part(m, "Claw", V(0.45, 0.42, 0.58), CFrame.new(sx, 0.08, -0.45), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
		for _, sx in { -0.32, 0.32 } do
			part(m, "EyeStalk", V(0.14, 0.32, 0.14), CFrame.new(sx, 0.46, -0.22), c)
			part(m, "Eye", V(0.2, 0.2, 0.2), CFrame.new(sx, 0.62, -0.26), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Turtle" then
		part(m, "Shell", V(1.25, 0.78, 1.45), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		part(m, "Head", V(0.56, 0.48, 0.56), CFrame.new(0, 0.1, -0.82), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, sx in { -0.68, 0.68 } do
			part(m, "Fin", V(0.55, 0.16, 0.42), CFrame.new(sx, -0.15, -0.25) * CFrame.Angles(0, math.rad(sx > 0 and -20 or 20), 0), a)
		end
		for _, sx in { -0.18, 0.18 } do
			part(m, "Eye", V(0.14, 0.14, 0.14), CFrame.new(sx, 0.18, -1.05), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Bird" then
		part(m, "Body", V(1.0, 0.95, 1.35), CFrame.new(), c, Enum.Material.Fabric, Enum.PartType.Ball)
		part(m, "Beak", V(0.42, 0.44, 0.92), CFrame.new(0, 0.05, -0.95), a)
		for _, sx in { -0.65, 0.65 } do
			part(m, "Wing", V(0.22, 0.52, 0.95), CFrame.new(sx, 0.08, 0.05) * CFrame.Angles(0, 0, math.rad(sx > 0 and -24 or 24)), c, Enum.Material.Fabric)
		end
		for _, sx in { -0.24, 0.24 } do
			part(m, "Eye", V(0.14, 0.14, 0.14), CFrame.new(sx, 0.25, -0.56), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Shark" then
		part(m, "Body", V(0.95, 0.85, 1.8), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		part(m, "Belly", V(0.72, 0.42, 1.35), CFrame.new(0, -0.24, -0.05), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		part(m, "Fin", V(0.16, 0.62, 0.52), CFrame.new(0, 0.52, 0.1), c, nil, Enum.PartType.Wedge)
		part(m, "Tail", V(0.16, 0.68, 0.52), CFrame.new(0, 0.05, 1.02), c, nil, Enum.PartType.Wedge)
		for _, sx in { -0.34, 0.34 } do
			part(m, "Eye", V(0.16, 0.16, 0.16), CFrame.new(sx, 0.12, -0.68), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Jelly" then
		local bell = part(m, "Bell", V(1.15, 0.95, 1.15), CFrame.new(0, 0.22, 0), c, Enum.Material.Neon, Enum.PartType.Ball)
		bell.Transparency = 0.22
		for _, off in { V(-0.32, -0.45, -0.2), V(0.32, -0.45, -0.2), V(0, -0.52, 0.28) } do
			part(m, "Tentacle", V(0.14, 0.85, 0.14), CFrame.new(off), a, Enum.Material.Neon)
		end
	elseif s == "Blorp" then
		part(m, "Body", V(1.1, 1.05, 1.1), CFrame.new(), c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		part(m, "Shell", V(1.18, 0.58, 1.16), CFrame.new(0, 0.28, 0.08), a, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, sx in { -0.28, 0.28 } do
			part(m, "Eye", V(0.28, 0.28, 0.18), CFrame.new(sx, 0.08, -0.52), WHITE, Enum.Material.Neon, Enum.PartType.Ball)
			part(m, "Pupil", V(0.14, 0.14, 0.1), CFrame.new(sx, 0.08, -0.6), BLACK, nil, Enum.PartType.Ball)
		end
	elseif s == "Golem" then
		part(m, "Core", V(1.05, 1.15, 0.95), CFrame.new(), c, Enum.Material.Rock)
		part(m, "Crown", V(0.42, 0.52, 0.42), CFrame.new(0, 0.78, 0), a, Enum.Material.Neon)
		for _, sx in { -0.68, 0.68 } do
			part(m, "Arm", V(0.36, 0.72, 0.36), CFrame.new(sx, -0.05, 0), c, Enum.Material.Rock)
		end
		for _, sx in { -0.24, 0.24 } do
			part(m, "Eye", V(0.2, 0.16, 0.12), CFrame.new(sx, 0.2, -0.48), a, Enum.Material.Neon)
		end
	else -- Snail (Lava Snail)
		part(m, "Body", V(0.85, 0.48, 1.35), CFrame.new(0, -0.25, -0.1), c, Enum.Material.Neon, Enum.PartType.Ball)
		part(m, "Shell", V(1.05, 1.05, 1.05), CFrame.new(0, 0.24, 0.18), Color3.fromRGB(64, 42, 38), Enum.Material.Rock, Enum.PartType.Ball)
		part(m, "MagmaRing", V(1.12, 0.22, 1.12), CFrame.new(0, 0.24, 0.18), a, Enum.Material.Neon, Enum.PartType.Cylinder)
		for _, sx in { -0.22, 0.22 } do
			part(m, "Eye", V(0.16, 0.16, 0.16), CFrame.new(sx, 0.05, -0.72), a, Enum.Material.Neon, Enum.PartType.Ball)
		end
	end

	return m
end

type ActivePet = { id: string, model: Model, cf: CFrame }
local active: { [Player]: ActivePet } = {}

local function clearPet(p: Player)
	local a = active[p]
	if a then
		a.model:Destroy()
		active[p] = nil
	end
end

local function syncPet(p: Player)
	local id = p:GetAttribute("EquippedCompanion")
	if typeof(id) ~= "string" or id == "" then
		clearPet(p)
		return
	end
	local cur = active[p]
	if cur and cur.id == id and cur.model.Parent then
		return
	end
	clearPet(p)
	local def = findComp(id)
	if not def then
		return
	end
	local m = buildCompanion(def)
	m.Parent = folder
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	local startCF = if root and root:IsA("BasePart") then root.CFrame * CFrame.new(2.4, 1.4, 1.6) else CFrame.new(0, 20, 0)
	active[p] = { id = id, model = m, cf = startCF }
end

local function hookPlayer(p: Player)
	p:GetAttributeChangedSignal("EquippedCompanion"):Connect(function()
		syncPet(p)
	end)
	p.CharacterAdded:Connect(function()
		task.defer(syncPet, p)
	end)
	syncPet(p)
end

-- Live animated 3D display companions standing on the Marina Companion Shop pedestals
type DisplayPet = { model: Model, baseCF: CFrame, phase: number }
local displayPets: { [Instance]: DisplayPet } = {}
local function attachDisplayPet(ped: Instance)
	if displayPets[ped] then
		return
	end
	local petId = ped:GetAttribute("PetId")
	local cf = ped:GetAttribute("DisplayCF")
	local def = findComp(petId)
	if not def or typeof(cf) ~= "CFrame" then
		return
	end
	local m = buildCompanion(def)
	m.Name = "ShopPet_" .. def.Id
	m.Parent = folder
	displayPets[ped] = { model = m, baseCF = cf, phase = math.random() * 6.28 }
	ped.AncestryChanged:Connect(function()
		if not ped.Parent and displayPets[ped] then
			displayPets[ped].model:Destroy()
			displayPets[ped] = nil
		end
	end)
end
for _, ped in CollectionService:GetTagged("ShopDisplayPet") do
	attachDisplayPet(ped)
end
CollectionService:GetInstanceAddedSignal("ShopDisplayPet"):Connect(attachDisplayPet)

Players.PlayerAdded:Connect(hookPlayer)
Players.PlayerRemoving:Connect(clearPet)
for _, p in Players:GetPlayers() do
	hookPlayer(p)
end

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	local alpha = math.clamp(dt * 7.5, 0, 1)
	for p, a in active do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and a.model.Parent then
			local bob = math.sin(t * 3.1 + p.UserId) * 0.35
			local target = root.CFrame * CFrame.new(2.5, 1.45 + bob, 1.65) * CFrame.Angles(0, math.sin(t * 1.4) * 0.25, 0)
			a.cf = a.cf:Lerp(target, alpha)
			for _, ch in a.model:GetChildren() do
				if ch:IsA("BasePart") then
					local rel = ch:GetAttribute("RelCF")
					if typeof(rel) == "CFrame" then
						ch.CFrame = a.cf * rel
					end
				end
			end
		end
	end
	for _, dp in displayPets do
		if dp.model.Parent then
			local bob = math.sin(t * 2.6 + dp.phase) * 0.28
			local spin = t * 0.9 + dp.phase
			local hostCF = dp.baseCF * CFrame.new(0, bob, 0) * CFrame.Angles(0, spin, 0)
			for _, ch in dp.model:GetChildren() do
				if ch:IsA("BasePart") then
					local rel = ch:GetAttribute("RelCF")
					if typeof(rel) == "CFrame" then
						ch.CFrame = hostCF * rel
					end
				end
			end
		end
	end
end)
