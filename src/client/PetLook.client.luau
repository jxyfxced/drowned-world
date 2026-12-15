--!strict
-- Pet gull look (detail pass, tasks.md row 63). Looks only: PetService's block gull (workspace.Pets.Pet_<UserId>)
-- stays the real thing; this client hides its blocks (LocalTransparencyModifier) and draws the Blender gull
-- (BirdRig "Gull" = Config.BLENDER_MODELS.Gull, same as the wild gulls) on its Body; Studio AI gull (PET_LOOK) = fallback.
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
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local BirdRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BirdRig"))

local petsFolder = workspace:WaitForChild("Pets")
local LOOK = Config.PET_LOOK

local looksFolder = Instance.new("Folder")
looksFolder.Name = "PetLooks"
looksFolder.Parent = workspace

local TURN = CFrame.Angles(0, math.pi, 0) -- the sky-bird wing offsets face +Z; the gull body faces -Z like the server's

type View = { src: Model, body: BasePart, mesh: BasePart, wings: { BasePart }, hinge: { CFrame }, wingOff: { CFrame }, phase: number, hidden: { BasePart }, seated: boolean?, rig: BirdRig.Rig?, head: Bone?, wasFly: boolean?, flyAt: number?, hopAt: number?, nextHop: number?, bank: number?, lastLook: Vector3? }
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
			LookRetry.Later("Pet" .. id, function() -- try again later (a new asset can still be processing)
				if meshCache[id] == false then
					meshCache[id] = nil
				end
			end)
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
		local head = rig.body:FindFirstChild("Head", true)
		views[src] = { src = src, body = body, mesh = rig.body, wings = {}, hinge = {}, wingOff = {}, phase = math.random() * 6, hidden = hidden, rig = rig, head = if head and head:IsA("Bone") then head else nil }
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

-- Pet hats (Config.PET_HAT, kept idea 10): model attribute Hat = index into Config.PET_HAT.Hats; small part hats,
-- local and look-only, placed on the gull's head every frame. Built at size 1 and scaled with the bird.
local hats: { [Model]: { model: Model, idx: number } } = {}
local function hatPart(parent: Model, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end
local UP = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder standing up
local function buildHat(name: string): Model
	local m = Instance.new("Model")
	m.Name = "PetHat"
	local root = hatPart(m, Vector3.new(0.1, 0.1, 0.1), CFrame.new(), Color3.new(), nil)
	root.Transparency = 1
	m.PrimaryPart = root
	if name == "Captain" then
		hatPart(m, Vector3.new(0.35, 0.9, 0.9), CFrame.new(0, 0.18, 0) * UP, Color3.fromRGB(245, 245, 245), Enum.PartType.Cylinder)
		hatPart(m, Vector3.new(0.12, 0.95, 0.95), CFrame.new(0, 0.05, 0) * UP, Color3.fromRGB(30, 40, 90), Enum.PartType.Cylinder)
		hatPart(m, Vector3.new(0.6, 0.06, 0.35), CFrame.new(0, 0.02, -0.5), Color3.fromRGB(20, 24, 40))
		hatPart(m, Vector3.new(0.16, 0.16, 0.05), CFrame.new(0, 0.2, -0.46), Color3.fromRGB(255, 200, 60), nil, Enum.Material.Neon)
	elseif name == "TopHat" then
		hatPart(m, Vector3.new(0.08, 1.2, 1.2), CFrame.new(0, 0.04, 0) * UP, Color3.fromRGB(25, 25, 30), Enum.PartType.Cylinder)
		hatPart(m, Vector3.new(0.8, 0.75, 0.75), CFrame.new(0, 0.45, 0) * UP, Color3.fromRGB(25, 25, 30), Enum.PartType.Cylinder)
		hatPart(m, Vector3.new(0.14, 0.77, 0.77), CFrame.new(0, 0.18, 0) * UP, Color3.fromRGB(220, 60, 70), Enum.PartType.Cylinder)
	elseif name == "Crown" then
		hatPart(m, Vector3.new(0.35, 0.8, 0.8), CFrame.new(0, 0.16, 0) * UP, Color3.fromRGB(255, 200, 50), Enum.PartType.Cylinder, Enum.Material.Foil)
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			hatPart(m, Vector3.new(0.18, 0.18, 0.18), CFrame.new(math.cos(a) * 0.36, 0.38, math.sin(a) * 0.36), Color3.fromRGB(255, 220, 90), Enum.PartType.Ball, Enum.Material.Foil)
		end
		hatPart(m, Vector3.new(0.16, 0.16, 0.16), CFrame.new(0, 0.2, -0.4), Color3.fromRGB(230, 40, 80), Enum.PartType.Ball, Enum.Material.Neon)
	else -- Flower: a big daisy
		hatPart(m, Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 0.12, 0), Color3.fromRGB(255, 205, 40), Enum.PartType.Ball)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			hatPart(m, Vector3.new(0.26, 0.08, 0.26), CFrame.new(math.cos(a) * 0.26, 0.1, math.sin(a) * 0.26), Color3.fromRGB(255, 255, 255), Enum.PartType.Ball)
		end
	end
	m.Parent = looksFolder
	return m
end
local function placeHat(src: Model, head: CFrame, size: number)
	local idx = src:GetAttribute("Hat")
	local name = if typeof(idx) == "number" then Config.PET_HAT.Hats[idx] else nil
	local h = hats[src]
	if h and (h.idx ~= idx or not name) then
		h.model:Destroy()
		hats[src] = nil
		h = nil
	end
	if not name then
		return
	end
	if not h then
		h = { model = buildHat(name), idx = idx :: number }
		hats[src] = h
	end
	local hat = (h :: any).model :: Model
	if math.abs(hat:GetScale() - size) > 0.01 then
		hat:ScaleTo(size)
	end
	hat:PivotTo(head)
end

local function unhook(src: Instance)
	local h = hats[src :: Model]
	if h then
		h.model:Destroy()
		hats[src :: Model] = nil
	end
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

-- Life (creature life pass 2026-12-11): on the deck it hops now and then and jerks its head about like a real gull,
-- cocking it to one side; it beats its wings hard as it takes off and banks into turns in the air.
local function smooth(p: number): number
	p = math.clamp(p, 0, 1)
	return p * p * (3 - 2 * p)
end
local lastT = os.clock()
local camera = workspace.CurrentCamera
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
	local dt = math.max(t - lastT, 1 / 240)
	lastT = t
	local camPos = camera.CFrame.Position
	local range = 150 * (if workspace:GetAttribute("LiteMode") == true then Config.CREATURE_LIFE.LiteRange else 1)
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
			if (at.Position - camPos).Magnitude > range then
				rig.model:PivotTo(if seated then at * CFrame.new(0.35, 0.55, 0) else at)
				continue -- too far to see the life (phones)
			end
			if v.wasFly ~= fly then
				v.wasFly = fly
				if fly then
					v.flyAt = t
				end
			end
			local L = LOOK :: any
			local pose = at
			local wing = if fly then math.sin(t * flap + v.phase) else -0.35 + math.sin(t * 2 + v.phase) * 0.12
			if fly then
				-- take-off: big fast beats and a little lift for the first TakeOff seconds
				local since = t - (v.flyAt or -100)
				if since < L.TakeOff then
					local k = 1 - since / L.TakeOff
					wing = math.sin(t * LOOK.FlapSpeed * 1.8 + v.phase)
					pose = pose * CFrame.new(0, k * 0.4, 0) * CFrame.Angles(math.rad(15) * k, 0, 0)
				end
				-- bank into turns: roll by how fast it is turning
				local look = v.body.CFrame.LookVector
				local turnRate = (v.lastLook or look):Cross(look).Y / dt
				v.lastLook = look
				local bank = (v.bank or 0) + (math.clamp(turnRate / 1.5, -1, 1) - (v.bank or 0)) * math.min(1, dt * 4)
				v.bank = bank
				pose = pose * CFrame.Angles(0, 0, bank * math.rad(L.Bank))
			else
				v.lastLook = nil
				v.bank = 0
				if not seated then -- on the deck or its crate: a hop now and then
					if t >= (v.nextHop or 0) then
						v.hopAt = t
						v.nextHop = t + L.HopEvery[1] + math.random() * (L.HopEvery[2] - L.HopEvery[1])
					end
					local h = (t - (v.hopAt or -100)) / 0.35
					if h >= 0 and h < 1 then
						local up = math.sin(h * math.pi)
						pose = pose * CFrame.new(0, up * L.Hop, 0) * CFrame.Angles(up * 0.15, 0, 0)
						wing = -0.35 + up * 0.6 -- a little wing flick to keep balance
					end
				end
			end
			local head = v.head
			if head then -- jerky bird looks (stepped, not smooth) and now and then the head on one side
				local look = math.floor(math.noise(t * 0.7, v.phase) * 4 + 0.5) / 4 * 0.9
				local cock = smooth((math.sin(t * 0.6 + v.phase) - 0.6) / 0.2) * math.rad(L.HeadCock)
				head.Transform = CFrame.Angles(0, if fly then 0 else look, if fly then 0 else cock)
			end
			-- A trick (Config.PET_HAT): the pet button with nothing to fetch = a hop and a backflip, wings out.
			local trickAt = src:GetAttribute("TrickAt")
			if typeof(trickAt) == "number" then
				local k = (workspace:GetServerTimeNow() - trickAt) / Config.PET_HAT.TrickSeconds
				if k >= 0 and k < 1 then
					local e = k * k * (3 - 2 * k)
					pose = pose * CFrame.new(0, math.sin(k * math.pi) * 2.2, 0) * CFrame.Angles(e * math.pi * 2, 0, 0)
					wing = math.sin(t * LOOK.FlapSpeed * 2)
				end
			end
			-- sitting: a little higher, so the head and hat don't hide it, wings held up with a slow balancing wobble
			rig.model:PivotTo(if seated then pose * CFrame.new(0.35, 0.55, 0) else pose)
			-- flying: the wild gulls' Blender Fly / Glide clips (BirdRig.Pose scrubs them from the beat); sitting, hopping
			-- or a trick: its own head turns and held wings, no clips (Pose stops them)
			local trick = typeof(trickAt) == "number" and (workspace:GetServerTimeNow() - trickAt) < Config.PET_HAT.TrickSeconds
			BirdRig.Pose(rig, wing, not fly or seated or trick)
			if head then
				local hp = head.TransformedWorldCFrame
				local yaw = pose - pose.Position
				placeHat(src, CFrame.new(hp.Position) * yaw * CFrame.new(0, 0.12 * (if seated then 0.8 else 1), 0), 0.55 * (if seated then 0.8 else 1))
			end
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
