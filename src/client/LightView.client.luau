--!strict
-- Draws the light around every raft (LightService): a torch post with a flame and a real light on each floor with a
-- "Torch" attribute, and a border line on the water round the base: red-orange where torches cover it, white dashes
-- where a torch is still missing (brother A 2026-12-10: "torches add safety (red-orange) perimeter outside of base";
-- the old glowing dots read as "random studs"). When torches go all the way round (raft attribute "Sealed") the
-- line gets thicker and you get a "Base locked!" pop. It shows more at night, when it matters. Display only.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light"))
local TORCH_BRIGHTNESS = 1.6 -- a torch light at night; by day it is Light.DayDim() of this

local rafts = workspace:WaitForChild("Rafts")
local folder = Instance.new("Folder")
folder.Name = "LightView"
folder.Parent = workspace

local RED_ORANGE = Color3.fromRGB(255, 92, 40)

type View = { border: { Bar }, key: string, torches: { [BasePart]: Model }, sealed: boolean }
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

-- Lines on the water (brother A 2026-12-10, after trying the edge border: "the circles you had earlier for the torches
-- were good", "base outline is a circle"). Drawn only over water: a segment over a floor is left out.
--  * Each torch: a red-orange circle at its light's edge (its safe circle, Config.TORCH_KINDS Radius).
--  * The base: one big gold circle round the full floor rectangle (Light.BaseRect), growing when a whole new row is
--    built; red-orange and brighter when the torches lock the base (raft attribute "Sealed").
local LINE_Y = Config.RAFT_DECK_Y + 0.2 -- the terrain sea comes up to the deck's middle: the line sits just on it
local OUTLINE = Color3.fromRGB(255, 214, 90)
type Bar = { part: BasePart, lit: boolean, outline: boolean? }

local function floorsOf(raft: Model): { BasePart }
	local list = {}
	for _, c in raft:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("GridX") ~= nil then
			table.insert(list, c)
		end
	end
	return list
end

local function wet(floors: { BasePart }, x: number, z: number): boolean
	for _, c in floors do
		if math.abs(x - c.Position.X) < c.Size.X / 2 + 0.6 and math.abs(z - c.Position.Z) < c.Size.Z / 2 + 0.6 then
			return false
		end
	end
	return true
end

local function circleLine(out: { Bar }, parent: Instance, floors: { BasePart }, centre: Vector3, radius: number, color: Color3, width: number, name: string, outline: boolean)
	local n = math.clamp(math.floor(radius * 1.2), 18, 120)
	local seg = 2 * math.pi * radius / n
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi * 2
		local c = centre + Vector3.new(math.cos(a), 0, math.sin(a)) * radius
		if wet(floors, c.X, c.Z) then
			local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
			local bar = part(name, Vector3.new(width, 0.12, seg + 0.08), color, Enum.Material.Neon)
			bar.CFrame = CFrame.lookAt(Vector3.new(c.X, LINE_Y, c.Z), Vector3.new(c.X, LINE_Y, c.Z) + tangent)
			bar.Parent = parent
			table.insert(out, { part = bar, lit = true, outline = outline })
		end
	end
end

local function buildBorder(raft: Model, parent: Instance): { Bar }
	local out: { Bar } = {}
	local floors = floorsOf(raft)
	for _, c in Light.Circles(raft) do
		if not c.fire then
			circleLine(out, parent, floors, c.centre, c.radius, RED_ORANGE, 0.45, "TorchRing", false)
		end
	end
	return out
end

local function buildOutline(raft: Model, parent: Instance): { Bar }
	local out: { Bar } = {}
	local r = Light.BaseRect(raft, 0)
	if not r then
		return out
	end
	local centre = Vector3.new((r.minX + r.maxX) / 2, 0, (r.minZ + r.maxZ) / 2)
	local radius = Vector3.new(r.maxX - centre.X, 0, r.maxZ - centre.Z).Magnitude + Config.BASE_OUTLINE_PAD
	circleLine(out, parent, floorsOf(raft), centre, radius, OUTLINE, 0.9, "BaseOutline", true)
	return out
end

-- Changes when floors or torches change (so the border is rebuilt only then).
local function borderKey(raft: Model): string
	local bits = {}
	for _, c in raft:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("GridX") ~= nil then
			table.insert(bits, `{c.Name}{c:GetAttribute("Torch") or ""}`)
		end
	end
	table.sort(bits)
	return table.concat(bits, ";")
end

-- Which corner of the floor the torch stands in: away from the water sides, because that is where a wall, fence or
-- gate goes (brother A 2026-12-12: "you can still build walls without breaking the torch"). Per axis: +1 / -1 = the
-- side with a floor next door, 0 = the middle (water on both sides). Returns the corner as "sx,sz" too (a change
-- rebuilds the torch).
local function torchCorner(piece: BasePart): (number, number, string)
	local raft = piece.Parent
	local gx, gz = piece:GetAttribute("GridX"), piece:GetAttribute("GridZ")
	if not raft or typeof(gx) ~= "number" or typeof(gz) ~= "number" then
		return 1, 1, "1,1"
	end
	local function has(dx: number, dz: number): boolean
		return raft:FindFirstChild(`{gx + dx},{gz + dz}`) ~= nil
	end
	local sx = if has(1, 0) then 1 elseif has(-1, 0) then -1 else 0
	local sz = if has(0, 1) then 1 elseif has(0, -1) then -1 else 0
	return sx, sz, `{sx},{sz}`
end

local function makeTorch(piece: BasePart, kind: string): Model
	local info = Config.TORCH_KINDS[kind]
	local model = Instance.new("Model")
	model.Name = "Torch_" .. piece.Name
	local top = piece.Position + Vector3.new(0, piece.Size.Y / 2, 0)
	-- In a corner, so the middle stays free to walk; the corner away from the water, clear of any wall.
	local half = piece.Size.X / 2 - 1.6
	local sx, sz, corner = torchCorner(piece)
	model:SetAttribute("Corner", corner)
	local base = top + Vector3.new(sx * half, 0, sz * half)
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
	light.Name = "TorchLight"
	light.Brightness = TORCH_BRIGHTNESS * Light.DayDim() -- dim by day, full at night (shared Light.DayDim)
	light.Shadows = false
	light.Parent = lamp
	-- Its own small circle of light (brother A 2026-12-09: torches protect the dark parts of the boat).
	model.Parent = folder
	return model
end

local function viewOf(raft: Model): View
	local v = views[raft]
	if not v then
		v = { border = {}, key = "", torches = {}, sealed = false }
		views[raft] = v
	end
	return v
end

local function dropView(raft: Model)
	local v = views[raft]
	if not v then
		return
	end
	for _, b in v.border do
		b.part:Destroy()
	end
	for _, m in v.torches do
		m:Destroy()
	end
	views[raft] = nil
end

-- "Base locked!" when your torches first go all the way round.
local function sealedPop()
	local gui = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "SealedPop"
	sg.ResetOnSpawn = false
	sg.Parent = gui
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.3)
	l.Size = UDim2.fromOffset(520, 70)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextSize = 44
	l.TextColor3 = RED_ORANGE
	l.TextStrokeTransparency = 0.1
	l.Text = "🔥 Base locked! Monsters stay out"
	l.Parent = sg
	pcall(function()
		local Audio = require(script.Parent:WaitForChild("Audio")) :: any
		Audio.Play("Chest")
	end)
	game:GetService("TweenService"):Create(l, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(3.1, function()
		sg:Destroy()
	end)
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
			if not piece.Parent or piece.Parent ~= raft or piece:GetAttribute("Torch") ~= model:GetAttribute("Kind")
				or select(3, torchCorner(piece)) ~= model:GetAttribute("Corner") then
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
		-- The border (rebuilt when floors or torches change).
		local key = borderKey(raft)
		if key ~= v.key then
			for _, b in v.border do
				b.part:Destroy()
			end
			v.border = buildBorder(raft, folder)
			for _, o in buildOutline(raft, folder) do
				table.insert(v.border, o)
			end
			v.key = key
		end
		local sealed = raft:GetAttribute("Sealed") == true
		for _, b in v.border do
			if b.outline then
				-- the big outline: soft gold, bright when the base is locked
				b.part.Transparency = if sealed then 0 elseif night then 0.3 else 0.5
				b.part.Color = if sealed then RED_ORANGE else OUTLINE
			else
				b.part.Transparency = if night then 0 else 0.25
			end
		end
		if sealed and not v.sealed and raft.Name == `Raft_{game:GetService("Players").LocalPlayer.UserId}` then
			sealedPop()
		end
		v.sealed = sealed
	end
end

-- Torch lights by day: the noon sun plus a full torch light bleached the deck white (2026-12-12).
local function dimTorches()
	local b = TORCH_BRIGHTNESS * Light.DayDim()
	for _, v in views do
		for _, model in v.torches do
			local lamp = model:FindFirstChild("Lamp")
			local l = lamp and lamp:FindFirstChild("TorchLight")
			if l and l:IsA("PointLight") and math.abs(l.Brightness - b) > 0.01 then
				l.Brightness = b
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
		dimTorches()
	end
end)
