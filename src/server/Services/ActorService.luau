--!strict
-- People: normal Roblox avatar bodies dressed from NpcLooks (brother A 2026-12-09: "NPCs should look like other
-- games' NPCs, the body type").
-- On Start it builds one model per NpcLooks name into ReplicatedStorage.CutsceneActors (the movie clones them on
-- the client; CampService clones the helpers). Models: R15, Humanoid + HumanoidRootPart, no scripts, a code hat.
-- Server API:
--   ActorService.Build(name): Model?   -- a fresh model for that look (yields: loads catalog items); nil if unknown
--   ActorService.Get(name): Model?     -- a clone of the ready one in CutsceneActors, else Build(name)
--   ActorService.Hat(model, kind, color) -- a simple part hat welded to the head
--   ActorService.Props(model, kinds)     -- small things on the body: whistle, stethoscope, apron, wrench...
--   ActorService.Ready: boolean        -- every model built

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NpcLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NpcLooks"))

local ActorService = {}
ActorService.Ready = false

local folder: Folder

-- Small code-built things on the body (brother A 2026-12-10: "more detail, more accessories on them"). Each kind
-- belongs to who wears it: the coach's whistle, the nurse's stethoscope, Mo's apron and ice-cream scoop, a mechanic's
-- wrench and rag, Rosa's bait bucket, a wristwatch.
function ActorService.Props(npc: Model, kinds: { string })
	local function on(partName: string): BasePart?
		local p = npc:FindFirstChild(partName)
		return if p and p:IsA("BasePart") then p else nil
	end
	local function piece(body: BasePart, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = "Prop"
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.CFrame = body.CFrame * offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = body
		w.Part1 = p
		w.Parent = p
		p.Parent = npc
		return p
	end
	local SILVER = Color3.fromRGB(205, 210, 220)
	local torso, lower, rHand, lHand, lArm = on("UpperTorso"), on("LowerTorso"), on("RightHand"), on("LeftHand"), on("LeftLowerArm")
	local head = on("Head")
	for _, kind in kinds do
		if kind == "Moustache" and head then -- a bushy moustache under the nose (Rex)
			for _, sx in { -1, 1 } do
				piece(head, Vector3.new(0.42, 0.16, 0.14), CFrame.new(sx * 0.2, -0.12, -head.Size.Z / 2 - 0.04) * CFrame.Angles(0, 0, sx * math.rad(-12)), Color3.fromRGB(70, 45, 30))
			end
		end
		if kind == "Whistle" and torso then -- a cord round the neck, the whistle on the chest
			local front = -torso.Size.Z / 2 - 0.04
			for _, sx in { -1, 1 } do
				piece(torso, Vector3.new(0.07, 0.75, 0.07), CFrame.new(sx * 0.2, 0.3, front) * CFrame.Angles(0, 0, sx * math.rad(28)), Color3.fromRGB(30, 30, 35))
			end
			piece(torso, Vector3.new(0.22, 0.22, 0.42), CFrame.new(0, -0.08, front - 0.12), SILVER, Enum.Material.Metal)
		elseif kind == "Stethoscope" and torso then -- round the neck, the bell hanging on the chest
			local front = -torso.Size.Z / 2 - 0.04
			for _, sx in { -1, 1 } do
				piece(torso, Vector3.new(0.09, 0.95, 0.09), CFrame.new(sx * 0.28, 0.2, front) * CFrame.Angles(0, 0, sx * math.rad(14)), Color3.fromRGB(40, 50, 60))
			end
			piece(torso, Vector3.new(0.08, 0.34, 0.34), CFrame.new(0.32, -0.32, front - 0.02) * CFrame.Angles(0, math.rad(90), 0), SILVER, Enum.Material.Metal, Enum.PartType.Cylinder)
		elseif kind == "Apron" and torso and lower then -- white with a pink pocket and ties
			local front = -torso.Size.Z / 2 - 0.03
			piece(torso, Vector3.new(torso.Size.X * 0.72, torso.Size.Y * 0.8, 0.05), CFrame.new(0, -0.15, front), Color3.fromRGB(250, 250, 250))
			piece(lower, Vector3.new(lower.Size.X * 0.95, 1.4, 0.05), CFrame.new(0, -0.5, -lower.Size.Z / 2 - 0.05), Color3.fromRGB(250, 250, 250))
			piece(lower, Vector3.new(0.9, 0.4, 0.06), CFrame.new(0, -0.45, -lower.Size.Z / 2 - 0.09), Color3.fromRGB(255, 150, 200))
			piece(lower, Vector3.new(lower.Size.X + 0.12, 0.14, lower.Size.Z + 0.12), CFrame.new(0, 0.2, 0), Color3.fromRGB(255, 150, 200))
		elseif kind == "Scoop" and rHand then -- an ice-cream scoop in the right hand
			piece(rHand, Vector3.new(0.16, 0.9, 0.16), CFrame.new(0, -0.35, -0.2) * CFrame.Angles(math.rad(-70), 0, 0), Color3.fromRGB(255, 120, 170))
			piece(rHand, Vector3.new(0.36, 0.36, 0.36), CFrame.new(0, -0.5, -0.78), SILVER, Enum.Material.Metal, Enum.PartType.Ball)
		elseif kind == "Wrench" and lower then -- hanging from the belt on the right hip
			local w = piece(lower, Vector3.new(0.12, 1, 0.22), CFrame.new(lower.Size.X / 2 + 0.08, -0.45, 0), SILVER, Enum.Material.Metal)
			piece(w, Vector3.new(0.12, 0.26, 0.46), CFrame.new(0, -0.55, 0), SILVER, Enum.Material.Metal)
		elseif kind == "Rag" and lower then -- a red rag tucked in the back pocket
			piece(lower, Vector3.new(0.5, 0.75, 0.06), CFrame.new(-0.35, -0.45, lower.Size.Z / 2 + 0.05) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(210, 50, 45), Enum.Material.Fabric)
		elseif kind == "BaitBucket" and lHand then -- a little white bait bucket in the left hand
			piece(lHand, Vector3.new(0.75, 0.8, 0.8), CFrame.new(0, -0.65, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 245, 240), nil, Enum.PartType.Cylinder)
			piece(lHand, Vector3.new(0.05, 0.4, 0.82), CFrame.new(0, -0.15, 0), Color3.fromRGB(120, 120, 130))
		elseif kind == "Watch" and lArm then
			piece(lArm, Vector3.new(lArm.Size.X + 0.06, 0.16, lArm.Size.Z + 0.06), CFrame.new(0, -lArm.Size.Y / 2 + 0.2, 0), Color3.fromRGB(40, 40, 45))
			piece(lArm, Vector3.new(0.05, 0.22, 0.22), CFrame.new(-lArm.Size.X / 2 - 0.05, -lArm.Size.Y / 2 + 0.2, 0), SILVER, Enum.Material.Metal)
		end
	end
end

function ActorService.Hat(npc: Model, kind: string, color: Color3)
	local head = npc:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local function piece(size: Vector3, offset: CFrame, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = "Hat"
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.CFrame = head.CFrame * offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = p
		w.Parent = p
		p.Parent = npc
		return p
	end
	local top = head.Size.Y / 2
	if kind == "Cap" then
		piece(Vector3.new(1.3, 0.45, 1.3), CFrame.new(0, top + 0.1, 0))
		piece(Vector3.new(1.2, 0.12, 0.7), CFrame.new(0, top - 0.05, -0.85))
	elseif kind == "Straw" then
		piece(Vector3.new(0.2, 2.6, 2.6), CFrame.new(0, top + 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		piece(Vector3.new(0.6, 1.3, 1.3), CFrame.new(0, top + 0.35, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
	elseif kind == "Nurse" then
		local c = piece(Vector3.new(1, 0.4, 0.5), CFrame.new(0, top + 0.25, -0.2))
		c.Color = Color3.new(1, 1, 1)
		local cross = piece(Vector3.new(0.3, 0.3, 0.05), CFrame.new(0, top + 0.25, -0.46))
		cross.Color = Color3.fromRGB(220, 40, 50)
	elseif kind == "Bucket" then
		piece(Vector3.new(0.7, 1.4, 1.4), CFrame.new(0, top + 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		piece(Vector3.new(0.12, 2, 2), CFrame.new(0, top, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
	elseif kind == "Paper" then
		piece(Vector3.new(1.3, 0.6, 0.6), CFrame.new(0, top + 0.3, 0))
	elseif kind == "Hard" then -- a construction hard hat: dome + brim all round (Rex, the Deepwell pipe man)
		piece(Vector3.new(1.0, 1.45, 1.45), CFrame.new(0, top + 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		piece(Vector3.new(0.12, 1.9, 1.9), CFrame.new(0, top - 0.05, -0.05) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		piece(Vector3.new(0.2, 0.25, 1.5), CFrame.new(0, top + 0.6, 0))
	elseif kind == "Band" then
		piece(Vector3.new(1.25, 0.25, 1.25), CFrame.new(0, top - 0.25, 0)) -- the whistle is a prop now (Props "Whistle")
	end
end

function ActorService.Build(name: string): Model?
	local look = NpcLooks[name]
	if not look then
		return nil
	end
	local ok, model = pcall(function()
		local d = Instance.new("HumanoidDescription")
		d.Shirt = look.Shirt
		d.Pants = look.Pants
		d.HairAccessory = look.Hair
		d.Face = look.Face
		d.HeadColor = look.Skin
		d.TorsoColor = look.Skin
		d.LeftArmColor = look.Skin
		d.RightArmColor = look.Skin
		d.LeftLegColor = look.Legs or look.Skin
		d.RightLegColor = look.Legs or look.Skin
		for field, id in look.Wear or {} do
			(d :: any)[field] = id
		end
		return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("ActorService: could not build " .. name .. ": " .. tostring(model))
		return nil
	end
	local m = model :: Model
	m.Name = name
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	if look.Hat then
		ActorService.Hat(m, look.Hat, look.HatColor or Color3.new(1, 1, 1))
	end
	if look.Props then
		ActorService.Props(m, look.Props)
	end
	if look.Scale and look.Scale ~= 1 then
		pcall(function()
			m:ScaleTo(look.Scale :: number)
		end)
	end
	local h = m:FindFirstChildOfClass("Humanoid")
	if h then
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	return m
end

function ActorService.Get(name: string): Model?
	local ready = folder and folder:FindFirstChild(name)
	if ready and ready:IsA("Model") then
		return ready:Clone()
	end
	return ActorService.Build(name)
end

function ActorService.Init()
	folder = Instance.new("Folder")
	folder.Name = "CutsceneActors"
	folder.Parent = ReplicatedStorage
end

function ActorService.Start()
	task.spawn(function()
		local names = {}
		for name in NpcLooks do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			local m = ActorService.Build(name)
			if m then
				local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					root.Anchored = true
				end
				m:PivotTo(CFrame.new(0, -500, 0))
				m.Parent = folder
			end
		end
		ActorService.Ready = true
	end)
end

return ActorService
