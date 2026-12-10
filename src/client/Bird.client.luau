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
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BirdRequest") :: RemoteEvent

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Birds")

local looks = Instance.new("Folder")
looks.Name = "BirdLooks"
looks.Parent = workspace

type Look = { model: Model, body: BasePart, wings: { BasePart }, wingOff: { CFrame }, hinge: { CFrame }?, rest: { BasePart }, restOff: { CFrame }, phase: number, marker: BillboardGui, turn: CFrame? }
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
	return { model = m, body = body, wings = wings, wingOff = wingOff, hinge = hinge, rest = {}, restOff = {}, phase = math.random() * 6, marker = marker(body, 2.5 * k), turn = CFrame.Angles(0, math.pi, 0) }
end

local function build(src: BasePart): Look
	local kind = src:GetAttribute("Kind")
	local look = (Config.BIRD_LOOKS or {})[if typeof(kind) == "string" then kind else ""]
	if look then
		local v = buildMesh(kind :: string, look)
		if v then
			return v
		end
	end
	local info = Config.BIRD_KINDS[if typeof(kind) == "string" then kind else "Gull"] or Config.BIRD_KINDS.Gull
	local s = info.Size
	local m = Instance.new("Model")
	m.Name = "Bird"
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

local function nearest(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	local best, bestD = nil, Config.BIRD_HIT_RANGE
	for _, b in folder:GetChildren() do
		if b:IsA("BasePart") then
			local d = (b.Position - root.Position).Magnitude
			if d <= bestD then
				best, bestD = b, d
			end
		end
	end
	return best
end

local function hit()
	local b = nearest()
	if b then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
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

local wasNear = false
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
		if src:IsA("BasePart") and not views[src] then
			views[src] = build(src)
		end
	end
	for src, v in views do
		-- Follow the server part smoothly.
		local goal = if v.turn then src.CFrame * v.turn else src.CFrame
		local cf = v.body.CFrame:Lerp(goal, math.min(1, dt * 10))
		v.body.CFrame = cf
		local swoop = src:GetAttribute("Swoop") == true
		local flap = math.sin((t + v.phase) * (if swoop then 6 else 10)) * (if swoop then 0.25 else 0.7)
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
		v.marker.Enabled = swoop
	end
	local near = nearest() ~= nil
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("BirdNear", near)
	end
end)
