--!strict
-- Sky birds (BirdService). Draws each server "Bird" part as a bird with flapping wings (looks only), and V / the
-- mobile Hit button hits the nearest bird in reach (Config.BIRD_HIT_RANGE). A swooping bird shows a small arrow so
-- kids see "now you can hit it".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local BirdRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BirdRig"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BirdRequest") :: RemoteEvent

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Birds")

local looks = Instance.new("Folder")
looks.Name = "BirdLooks"
looks.Parent = workspace

type Look = { model: Model, body: BasePart, wings: { BasePart }, wingOff: { CFrame }, hinge: { CFrame }?, rest: { BasePart }, restOff: { CFrame }, phase: number, marker: BillboardGui, turn: CFrame?, rig: BirdRig.Rig?, follow: CFrame?, bank: number?, lastLook: Vector3? }
local views: { [BasePart]: Look } = {}

local function part(m: Model, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = m
	return p
end

-- Studio AI meshes (Config.BIRD_LOOKS), loaded once per id.
local meshCache: { [string]: MeshPart | false } = {}
local function meshPart(id: string, tex: string): MeshPart?
	if meshCache[id] == nil then
		local ok, m = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. id), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and m then
			m.TextureContent = Content.fromUri("rbxassetid://" .. tex)
			m.Anchored = true
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			m.CastShadow = false
			meshCache[id] = m
		else
			meshCache[id] = false
			LookRetry.Later("Bird" .. id, function() -- try again later (a new asset can still be processing)
				if meshCache[id] == false then
					meshCache[id] = nil
				end
			end)
		end
	end
	local t = meshCache[id]
	return if t then t:Clone() else nil
end

local function marker(body: BasePart, height: number): BillboardGui
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(36, 36)
	g.StudsOffset = Vector3.new(0, height, 0)
	g.AlwaysOnTop = true
	g.Enabled = false
	g.Adornee = body
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "⬇"
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 220, 80)
	t.TextStrokeTransparency = 0.2
	t.Parent = g
	g.Parent = body
	return g
end

local function buildMesh(kind: string, look: any): Look?
	local k = look.Scale
	local body = meshPart(look.Body[1], look.Body[2])
	local l = meshPart(look.L[1], look.L[2])
	local r = meshPart(look.R[1], look.R[2])
	if not (body and l and r) then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "Bird"
	body.Size = look.Body[3] * k
	body.Parent = m
	local wings, wingOff, hinge = {}, {}, {}
	for i, w in { l, r } do
		local info = if i == 1 then look.L else look.R
		w.Size = info[3] * k
		w.Parent = m
		local off = info[4] * k
		-- Hinge at the wing's inner edge (by the body), so it flaps like a wing.
		local side = if i == 1 then -1 else 1
		local h = Vector3.new(off.X - side * w.Size.X / 2, off.Y - w.Size.Y / 2, off.Z)
		table.insert(wings, w)
		table.insert(hinge, CFrame.new(h))
		table.insert(wingOff, CFrame.new(off - h))
	end
	m.Parent = looks
	local _ = kind
	return { model = m, body = body, wings = wings, wingOff = wingOff, hinge = hinge, rest = {}, restOff = {}, phase = math.random() * 6, marker = marker(body, 2.5 * k), turn = if look.BeakForward then CFrame.identity else CFrame.Angles(0, math.pi, 0) }
end

local function build(src: BasePart): Look
	local kind = src:GetAttribute("Kind")
	local rigLook = (Config :: any).BIRD_RIG and (Config :: any).BIRD_RIG[if typeof(kind) == "string" then kind else ""]
	if rigLook then
		local rig = BirdRig.Build(kind :: string)
		if rig then
			rig.model.Name = kind :: string -- named by kind ("Gull", "Hawk"...) so each look is easy to find
			rig.model.Parent = looks
			local span = rigLook.Span or 11 * rigLook.Scale
			return { model = rig.model, body = rig.body, wings = {}, wingOff = {}, rest = {}, restOff = {}, phase = math.random() * 6, marker = marker(rig.body, span * 0.45), turn = nil, rig = rig }
		end
	end
	local look = (Config.BIRD_LOOKS or {})[if typeof(kind) == "string" then kind else ""]
	if look then
		local v = buildMesh(kind :: string, look)
		if v then
			v.model.Name = kind :: string
			return v
		end
	end
	local info = Config.BIRD_KINDS[if typeof(kind) == "string" then kind else "Gull"] or Config.BIRD_KINDS.Gull
	local s = info.Size
	local m = Instance.new("Model")
	m.Name = if typeof(kind) == "string" then kind else "Bird"
	local body = part(m, Vector3.new(1.3, 1.2, 2.6) * s, info.Body, Enum.PartType.Ball)
	local rest, restOff = {}, {}
	local function add(p: BasePart, off: CFrame)
		table.insert(rest, p)
		table.insert(restOff, off)
	end
	add(part(m, Vector3.new(0.9, 0.9, 0.9) * s, info.Body, Enum.PartType.Ball), CFrame.new(0, 0.5 * s, -1.3 * s))
	local beakLen = if kind == "Pelican" then 2.2 else 0.9
	add(part(m, Vector3.new(0.3, 0.3, beakLen) * s, info.Beak), CFrame.new(0, 0.4 * s, -(1.7 + beakLen / 2) * s))
	if kind == "Pelican" then
		add(part(m, Vector3.new(0.5, 0.6, 1.6) * s, info.Beak:Lerp(Color3.new(1, 1, 1), 0.2), Enum.PartType.Ball), CFrame.new(0, 0.05 * s, -2.6 * s))
	end
	for _, x in { -0.25, 0.25 } do
		add(part(m, Vector3.new(0.18, 0.18, 0.18) * s, Color3.fromRGB(20, 20, 20), Enum.PartType.Ball), CFrame.new(x * s, 0.7 * s, -1.65 * s))
	end
	add(part(m, Vector3.new(1, 0.15, 1) * s, info.Wing), CFrame.new(0, 0.1 * s, 1.5 * s))
	local wings, wingOff = {}, {}
	for _, side in { -1, 1 } do
		local w = part(m, Vector3.new(3.2, 0.15, 1.3) * s, info.Wing)
		table.insert(wings, w)
		table.insert(wingOff, CFrame.new(side * 1.7 * s, 0.25 * s, 0))
	end
	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromOffset(36, 36)
	marker.StudsOffset = Vector3.new(0, 3 * s, 0)
	marker.AlwaysOnTop = true
	marker.Enabled = false
	marker.Adornee = body
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "⬇"
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 220, 80)
	t.TextStrokeTransparency = 0.2
	t.Parent = marker
	marker.Parent = body
	m.Parent = looks
	return { model = m, body = body, wings = wings, wingOff = wingOff, rest = rest, restOff = restOff, phase = math.random() * 6, marker = marker }
end

-- Slingshot (Config.SLINGSHOT): with one, birds far up are in reach too, unless another creature is close (V then
-- stays for that fight).
local function hasSlingshot(): boolean
	local n = player:GetAttribute("Item_Slingshot")
	return typeof(n) == "number" and n > 0
end
local function busyWithOther(): boolean
	for _, key in { "IguanaNear", "DogNear", "HunterNear", "MutantNear", "AlienNear" } do
		if HudBus.GetState(key) == true then
			return true
		end
	end
	return false
end

local function nearest(): (BasePart?, boolean)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil, false
	end
	local reach = if hasSlingshot() and not busyWithOther() then Config.SLINGSHOT.Range else Config.BIRD_HIT_RANGE
	local best, bestD = nil, reach
	for _, b in folder:GetChildren() do
		if b:IsA("BasePart") then
			local d = (b.Position - root.Position).Magnitude
			if d <= bestD then
				best, bestD = b, d
			end
		end
	end
	return best, best ~= nil and bestD > Config.BIRD_HIT_RANGE
end

-- A pebble flies from your hand to the bird (looks only; the server decides the hit).
local function pebble(target: BasePart)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Pebble"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.Color = Color3.fromRGB(120, 120, 128)
	p.Material = Enum.Material.Slate
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	local from = root.Position + Vector3.new(0, 1.5, 0)
	p.Position = from
	p.Parent = looks
	local trail = Instance.new("Trail")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.2, 0), Vector3.new(0, -0.2, 0)
	a0.Parent, a1.Parent = p, p
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.15
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.Parent = p
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local k = math.min(1, (os.clock() - t0) / Config.SLINGSHOT.PebbleSeconds)
		local to = target.Position
		p.Position = from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 3, 0)
		if k >= 1 then
			conn:Disconnect()
			p:Destroy()
		end
	end)
end

local function hit()
	local b, far = nearest()
	if b then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		if far then
			pebble(b)
		end
		requestEvent:FireServer("Hit", b)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		hit()
	end
end)
HudBus.RegisterAction("BirdHit", function(down: boolean)
	if down then
		hit()
	end
end)

local building: { [BasePart]: boolean } = {}
local wasNear = false
local aimed: BasePart? = nil -- the bird V would hit now (its arrow shows, also far ones with a slingshot)
local t = 0
RunService.RenderStepped:Connect(function(dt)
	t += dt
	for src, v in views do
		if not src.Parent then
			v.model:Destroy()
			views[src] = nil
		end
	end
	for _, src in folder:GetChildren() do
		if src:IsA("BasePart") and not views[src] and not building[src] then
			-- build can wait for a mesh (the first bird of a kind): never start a second look for the same bird
			building[src] = true
			task.spawn(function()
				local v = build(src)
				building[src] = nil
				if src.Parent then
					views[src] = v
				else
					v.model:Destroy()
				end
			end)
		end
	end
	local F = (Config :: any).BIRD_FLAP
	local camPos = workspace.CurrentCamera.CFrame.Position
	local range = F.Range * (if workspace:GetAttribute("LiteMode") == true then Config.CREATURE_LIFE.LiteRange else 1)
	for src, v in views do
		-- Follow the server part smoothly.
		local goal = if v.turn then src.CFrame * v.turn else src.CFrame
		local follow = (v.follow or v.body.CFrame):Lerp(goal, math.min(1, dt * 10))
		v.follow = follow
		local swoop = src:GetAttribute("Swoop") == true
		-- Life (creature life pass 2026-12-11): it banks into turns, and between bursts of flapping it glides with
		-- its wings held out. Too far away (phones): no bank, steady flap.
		local nearMe = (follow.Position - camPos).Magnitude < range
		local glide = 0
		local cf = follow
		if nearMe then
			local look = follow.LookVector -- the smoothed path, not the server's per-tick steps (no twitchy bank)
			local turnRate = (v.lastLook or look):Cross(look).Y / math.max(dt, 1 / 240)
			v.lastLook = look
			local bank = (v.bank or 0) + (math.clamp(turnRate / 1.2, -1, 1) - (v.bank or 0)) * math.min(1, dt * 3)
			v.bank = bank
			local sign = if v.turn and v.turn ~= CFrame.identity then -1 else 1 -- a turned-round mesh rolls the other way
			cf = follow * CFrame.Angles(0, 0, sign * bank * math.rad(F.Bank))
			if not swoop then
				local g = math.clamp((math.sin(t * 0.5 + v.phase * 1.7) - 0.2) / 0.4, 0, 1)
				glide = g * g * (3 - 2 * g)
			end
		end
		if not nearMe then
			v.lastLook = nil -- no turn spike when it comes back into range
		end
		v.body.CFrame = cf
		local flap = math.sin((t + v.phase) * (if swoop then 6 else 10)) * (if swoop then 0.25 else 0.7) * (1 - glide * 0.85) - glide * F.Glide * 0.3
		if v.rig then
			BirdRig.Pose(v.rig, math.sin((t + v.phase) * (if swoop then F.SwoopSpeed else F.Speed)) * (if swoop then F.SwoopSize else F.Size) * (1 - glide * 0.85) - glide * F.Glide)
		end
		for i, w in v.wings do
			local side = if i == 1 then -1 else 1
			if v.hinge then
				w.CFrame = cf * v.hinge[i] * CFrame.Angles(0, 0, side * flap * 0.8) * v.wingOff[i]
			else
				w.CFrame = cf * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, side * flap) * v.wingOff[i]
			end
		end
		for i, p in v.rest do
			p.CFrame = cf * v.restOff[i]
		end
		v.marker.Enabled = swoop or src == aimed
	end
	local target = nearest()
	aimed = target
	local near = target ~= nil
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("BirdNear", near)
	end
end)
