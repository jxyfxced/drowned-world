--!strict
-- Pet gull look (detail pass, tasks.md row 63). Looks only: PetService's block gull (workspace.Pets.Pet_<UserId>)
-- stays the real thing; this client hides its blocks and draws a Studio AI gull (Config.PET_LOOK) on its Body.
-- While it flies (State Out / Back, or Idle Circle / Hover) the Gull sky-bird wings (Config.BIRD_LOOKS) flap at its
-- sides; while it hops or rides a shoulder they fold away. If a mesh fails to load, the blocks stay visible.
-- 2026-12-11 (brother A: "i don't think lobby bird is same as in game bird"): the pet now is the same white gull as
-- the sky gulls in a run (BirdRig "Gull", wings that really flap); it follows you to the Dock, so it has to match.
-- Wings flap while it flies and wobble gently while it sits. The stranded gull on its crate (tag StrandedGull, before
-- you rescue it) is drawn the same way. The old Studio AI gull (PET_LOOK) is the fallback.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local AssetService = game:GetService("AssetService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BirdRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BirdRig"))

local petsFolder = workspace:WaitForChild("Pets")
local LOOK = Config.PET_LOOK

local looksFolder = Instance.new("Folder")
looksFolder.Name = "PetLooks"
looksFolder.Parent = workspace

local TURN = CFrame.Angles(0, math.pi, 0) -- the sky-bird wing offsets face +Z; the gull body faces -Z like the server's

type View = { src: Model, body: BasePart, mesh: BasePart, wings: { BasePart }, hinge: { CFrame }, wingOff: { CFrame }, phase: number, hidden: { BasePart }, seated: boolean?, rig: BirdRig.Rig? }
local RIG_SCALE = ((Config :: any).BIRD_RIG and (Config :: any).BIRD_RIG.Gull and (Config :: any).BIRD_RIG.Gull.Scale) or 0.4
local views: { [Model]: View } = {}

local meshCache: { [string]: MeshPart | false } = {}
local function meshPart(id: string, tex: string): MeshPart?
	if id == "" then
		return nil
	end
	if meshCache[id] == nil then
		local ok, m = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. id), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and m then
			if tex ~= "" then
				m.TextureContent = Content.fromUri("rbxassetid://" .. tex)
			end
			m.Anchored = true
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			m.CastShadow = false
			meshCache[id] = m
		else
			meshCache[id] = false
		end
	end
	local t = meshCache[id]
	return if t then t:Clone() else nil
end

local function flying(src: Model): boolean
	local state = src:GetAttribute("State")
	if state == "Out" or state == "Back" then
		return true
	end
	local idle = src:GetAttribute("Idle")
	return idle == "Circle" or idle == "Hover"
end

local function hook(src: Instance)
	if not src:IsA("Model") or views[src] then
		return
	end
	local body = src:WaitForChild("Body", 10)
	if not (body and body:IsA("BasePart")) or not src.Parent then
		return
	end
	local rig = BirdRig.Build("Gull")
	if rig and src.Parent then
		local hidden = {}
		for _, d in src:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
				table.insert(hidden, d)
			end
		end
		rig.model.Name = src.Name
		rig.model.Parent = looksFolder
		views[src] = { src = src, body = body, mesh = rig.body, wings = {}, hinge = {}, wingOff = {}, phase = math.random() * 6, hidden = hidden, rig = rig }
		return
	end
	local mesh = meshPart(LOOK.Body[1], LOOK.Body[2])
	if not mesh then
		return -- keep the blocks
	end
	local model = Instance.new("Model")
	model.Name = src.Name
	mesh.Size = LOOK.Body[3] * LOOK.Scale
	mesh.Parent = model
	local wings, hinge, wingOff = {}, {}, {}
	local wl = (Config.BIRD_LOOKS or {})[LOOK.Wings]
	if wl then
		local k = LOOK.WingScale
		for i, info in { wl.L, wl.R } do
			local w = meshPart(info[1], info[2])
			if w then
				w.Size = info[3] * k
				w.Parent = model
				local off = info[4] * k
				local side = if i == 1 then -1 else 1
				local h = Vector3.new(off.X - side * w.Size.X / 2, off.Y - w.Size.Y / 2, off.Z)
				table.insert(wings, w)
				table.insert(hinge, CFrame.new(h))
				table.insert(wingOff, CFrame.new(off - h))
			end
		end
	end
	local hidden = {}
	for _, d in src:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			table.insert(hidden, d)
		end
	end
	model.Parent = looksFolder
	views[src] = { src = src, body = body, mesh = mesh, wings = wings, hinge = hinge, wingOff = wingOff, phase = math.random() * 6, hidden = hidden }
end

local function unhook(src: Instance)
	local v = views[src :: Model]
	if v then
		views[src :: Model] = nil
		if v.rig then
			v.rig.model:Destroy()
		elseif v.mesh.Parent then
			v.mesh.Parent:Destroy()
		end
	end
end

-- It brought you something (PetService sets "Gift" = "<item>|<x,y,z>|<n>|<counter>"): the item pops with a sparkle
-- where it landed and the gull does a happy flap: fast wings and little hops for PET_GIFT.HappySeconds.
local ItemPop = require(script.Parent:WaitForChild("ItemPop"))
local happy: { [Model]: number } = {}
local function watchGift(src: Instance)
	if not src:IsA("Model") then
		return
	end
	local model = src :: Model
	model:GetAttributeChangedSignal("Gift"):Connect(function()
		local item, at, n = ItemPop.Parse(model:GetAttribute("Gift"))
		if item and at then
			ItemPop.Show(item, at, n)
			happy[model] = os.clock() + Config.PET_GIFT.HappySeconds
		end
	end)
	model.Destroying:Once(function()
		happy[model] = nil
	end)
end
for _, c in petsFolder:GetChildren() do
	watchGift(c)
end
petsFolder.ChildAdded:Connect(watchGift)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for src, v in views do
		if not src.Parent or not v.body.Parent then
			unhook(src)
			continue
		end
		local glad = (happy[src] or 0) > t
		local fly = glad or flying(src)
		local bob = if glad then math.abs(math.sin(t * 9)) * 0.6
			elseif fly then math.sin(t * LOOK.FlapSpeed + v.phase) * 0.15
			else 0
		local flap = LOOK.FlapSpeed * (if glad then 1.8 else 1)
		local at = v.body.CFrame * CFrame.new(0, bob, 0)
		local seated = false
		if src:GetAttribute("Seated") and src:GetAttribute("State") == "Perch" then
			-- on its owner's shoulder: glue it to the shoulder here, every frame (the server copy lags a network tick)
			local owner = Players:GetPlayerByUserId(src:GetAttribute("OwnerId") or 0)
			local hrp = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				at = hrp.CFrame * CFrame.new(Config.PET_SHOULDER_OFFSET)
				seated = true
			end
		end
		local rig = v.rig
		if rig then
			if v.seated ~= seated then -- a bit smaller on the shoulder, full size again when it flies off
				v.seated = seated
				rig.model:ScaleTo(RIG_SCALE * (if seated then 0.8 else 1))
			end
			-- sitting: a little higher, so the head and hat don't hide it, wings held up with a slow balancing wobble
			rig.model:PivotTo(if seated then at * CFrame.new(0.35, 0.55, 0) else at)
			BirdRig.Pose(rig, if fly then math.sin(t * flap + v.phase) else -0.35 + math.sin(t * 2 + v.phase) * 0.12)
			continue
		end
		if v.seated ~= seated then -- small on the shoulder, full size again when it flies off
			v.seated = seated
			v.mesh.Size = LOOK.Body[3] * LOOK.Scale * (if seated then Config.PET_SHOULDER_SCALE else 1)
		end
		v.mesh.CFrame = at
		local base = at * TURN
		for i, w in v.wings do
			local side = if i == 1 then -1 else 1
			if fly then
				local a = math.sin(t * flap + v.phase) * 0.7
				w.CFrame = base * v.hinge[i] * CFrame.Angles(0, 0, -side * a) * v.wingOff[i]
				w.Transparency = 0
			else
				w.Transparency = 1
			end
		end
	end
end)

for _, c in petsFolder:GetChildren() do
	task.spawn(hook, c)
end
petsFolder.ChildAdded:Connect(function(c)
	task.spawn(hook, c)
end)
petsFolder.ChildRemoved:Connect(unhook)
for _, g in CollectionService:GetTagged("StrandedGull") do
	task.spawn(hook, g)
end
CollectionService:GetInstanceAddedSignal("StrandedGull"):Connect(function(g)
	task.spawn(hook, g)
end)
CollectionService:GetInstanceRemovedSignal("StrandedGull"):Connect(unhook)
