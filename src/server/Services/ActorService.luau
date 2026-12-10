--!strict
-- People: normal Roblox avatar bodies dressed from NpcLooks (brother A 2026-12-09: "NPCs should look like other
-- games' NPCs, the body type").
-- On Start it builds one model per NpcLooks name into ReplicatedStorage.CutsceneActors (the movie clones them on
-- the client; CampService clones the helpers). Models: R15, Humanoid + HumanoidRootPart, no scripts, a code hat.
-- Server API:
--   ActorService.Build(name): Model?   -- a fresh model for that look (yields: loads catalog items); nil if unknown
--   ActorService.Get(name): Model?     -- a clone of the ready one in CutsceneActors, else Build(name)
--   ActorService.Hat(model, kind, color) -- a simple part hat welded to the head
--   ActorService.Ready: boolean        -- every model built

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NpcLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NpcLooks"))

local ActorService = {}
ActorService.Ready = false

local folder: Folder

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
	elseif kind == "Band" then
		piece(Vector3.new(1.25, 0.25, 1.25), CFrame.new(0, top - 0.25, 0))
		local whistle = piece(Vector3.new(0.25, 0.2, 0.4), CFrame.new(0.2, -top - 0.6, -0.6))
		whistle.Color = Color3.fromRGB(200, 200, 210)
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
