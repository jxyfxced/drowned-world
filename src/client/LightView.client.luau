--!strict
-- Draws the light around every raft (LightService): a torch post with a flame and a real light on each floor with a
-- "Torch" attribute, and a ring of little glowing floats on the water where the safe circle ends (raft attribute
-- "SafeRadius"). The ring shows more at night, when it matters. Display only.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local rafts = workspace:WaitForChild("Rafts")
local folder = Instance.new("Folder")
folder.Name = "LightView"
folder.Parent = workspace

local RING_DOTS = 40
local surface = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

type View = { ring: { BasePart }, torches: { [BasePart]: Model }, radius: number }
local views: { [Model]: View } = {}

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	return p
end

local function makeTorch(piece: BasePart, kind: string): Model
	local info = Config.TORCH_KINDS[kind]
	local model = Instance.new("Model")
	model.Name = "Torch_" .. piece.Name
	local top = piece.Position + Vector3.new(0, piece.Size.Y / 2, 0)
	-- At the floor's outer corner, so the middle stays free to walk.
	local half = piece.Size.X / 2 - 1
	local base = top + Vector3.new(half, 0, half)
	if kind == "Lantern" then
		local pole = part("Pole", Vector3.new(0.5, 6, 0.5), Color3.fromRGB(70, 70, 76), Enum.Material.Metal)
		pole.Position = base + Vector3.new(0, 3, 0)
		pole.Parent = model
		local lamp = part("Lamp", Vector3.new(1.4, 1.8, 1.4), info.Light, Enum.Material.Neon)
		lamp.Position = base + Vector3.new(0, 6.6, 0)
		lamp.Transparency = 0.15
		lamp.Parent = model
		local cap = part("Cap", Vector3.new(1.8, 0.35, 1.8), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
		cap.Position = base + Vector3.new(0, 7.6, 0)
		cap.Parent = model
	else
		local stick = part("Stick", Vector3.new(0.6, 5, 0.6), Color3.fromRGB(120, 82, 50), Enum.Material.Wood)
		stick.Position = base + Vector3.new(0, 2.5, 0)
		stick.Parent = model
		local wrap = part("Wrap", Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(150, 120, 80), Enum.Material.Fabric)
		wrap.Position = base + Vector3.new(0, 5.1, 0)
		wrap.Parent = model
		local flame = part("Lamp", Vector3.new(0.8, 1.3, 0.8), info.Light, Enum.Material.Neon)
		flame.Position = base + Vector3.new(0, 6, 0)
		flame.Parent = model
		local fire = Instance.new("Fire")
		fire.Size = 3
		fire.Heat = 6
		fire.Parent = flame
	end
	local lamp = model:FindFirstChild("Lamp") :: BasePart
	local light = Instance.new("PointLight")
	light.Color = info.Light
	light.Range = math.min(60, info.Radius)
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = lamp
	-- Its own small circle of light (brother A 2026-12-09: torches protect the dark parts of the boat).
	local ring = Config.TORCH_KINDS[kind]
	if ring then
		local n = math.max(10, math.floor(ring.Radius * 1.2))
		for i = 1, n do
			local a = (i / n) * math.pi * 2
			local dot = part("TorchRing", Vector3.new(1.1, 0.4, 1.1), ring.Light, Enum.Material.Neon)
			dot.Shape = Enum.PartType.Ball
			-- Just above the deck top, so the circle shows on the floors and over the water next to them.
			dot.Position = Vector3.new(piece.Position.X + math.cos(a) * ring.Radius, math.max(surface, piece.Position.Y + piece.Size.Y / 2) + 0.25, piece.Position.Z + math.sin(a) * ring.Radius)
			dot.Parent = model
		end
	end
	model.Parent = folder
	return model
end

local function viewOf(raft: Model): View
	local v = views[raft]
	if not v then
		v = { ring = {}, torches = {}, radius = -1 }
		for i = 1, RING_DOTS do
			local dot = part("RingDot", Vector3.new(1.2, 0.4, 1.2), Color3.fromRGB(255, 214, 120), Enum.Material.Neon)
			dot.Shape = Enum.PartType.Ball
			dot.Parent = folder
			v.ring[i] = dot
		end
		views[raft] = v
	end
	return v
end

local function dropView(raft: Model)
	local v = views[raft]
	if not v then
		return
	end
	for _, d in v.ring do
		d:Destroy()
	end
	for _, m in v.torches do
		m:Destroy()
	end
	views[raft] = nil
end

local function refresh()
	local night = Lighting.ClockTime >= 18.5 or Lighting.ClockTime < 6
	for raft in views do
		if not raft.Parent then
			dropView(raft)
		end
	end
	for _, raft in rafts:GetChildren() do
		if not raft:IsA("Model") then
			continue
		end
		local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
		if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
			continue
		end
		local v = viewOf(raft)
		-- Torches
		for piece, model in v.torches do
			if not piece.Parent or piece.Parent ~= raft or piece:GetAttribute("Torch") ~= model:GetAttribute("Kind") then
				model:Destroy()
				v.torches[piece] = nil
			end
		end
		for _, piece in raft:GetChildren() do
			local kind = piece:GetAttribute("Torch")
			if piece:IsA("BasePart") and typeof(kind) == "string" and Config.TORCH_KINDS[kind] and not v.torches[piece] then
				local model = makeTorch(piece, kind)
				model:SetAttribute("Kind", kind)
				v.torches[piece] = model
			end
		end
		-- Ring
		local r = raft:GetAttribute("SafeRadius")
		local radius = if typeof(r) == "number" then r else 0
		for i, dot in v.ring do
			local a = (i / RING_DOTS) * math.pi * 2
			dot.Position = Vector3.new(ox + math.cos(a) * radius, surface + 0.1, oz + math.sin(a) * radius)
			dot.Transparency = if radius <= 0 then 1 elseif night then 0.1 else 0.6
		end
		v.radius = radius
		for _, model in v.torches do
			for _, d in model:GetChildren() do
				if d.Name == "TorchRing" and d:IsA("BasePart") then
					d.Transparency = if night then 0.2 else 0.7
				end
			end
		end
	end
end

local t = 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	if t >= 0.5 then
		t = 0
		refresh()
	end
end)
