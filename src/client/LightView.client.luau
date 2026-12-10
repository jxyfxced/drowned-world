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

local rafts = workspace:WaitForChild("Rafts")
local folder = Instance.new("Folder")
folder.Name = "LightView"
folder.Parent = workspace

local RED_ORANGE = Color3.fromRGB(255, 92, 40)

type View = { border: { { part: BasePart, lit: boolean, outline: boolean? } }, key: string, torches: { [BasePart]: Model }, sealed: boolean }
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

-- The base border (brother A 2026-12-10: "torches add safety (circle red-orange) perimeter outside of base ... once
-- completely around base random enemies can't get in"): a glowing line on the water just outside every outer side
-- of the floors. A side glows red-orange when a torch covers its floor (the same rule as the lock, shared
-- Light.TorchesAround); where no torch covers it yet, faint white dashes show the gap to fill.
local LINE_Y = Config.RAFT_DECK_Y + 0.2 -- the terrain sea comes up to the deck's middle: the line sits just on it
local DIRS = { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }

local function buildBorder(raft: Model, parent: Instance): { { part: BasePart, lit: boolean, outline: boolean? } }
	local at: { [string]: boolean } = {}
	local pieces = {}
	for _, c in raft:GetChildren() do
		local gx, gz = c:GetAttribute("GridX"), c:GetAttribute("GridZ")
		if c:IsA("BasePart") and typeof(gx) == "number" and typeof(gz) == "number" then
			at[`{gx},{gz}`] = true
			table.insert(pieces, c)
		end
	end
	local torches = {}
	for _, c in Light.Circles(raft) do
		if not c.fire then
			table.insert(torches, c)
		end
	end
	local out = {}
	for _, piece in pieces do
		local gx, gz = piece:GetAttribute("GridX") :: number, piece:GetAttribute("GridZ") :: number
		local centre = Vector3.new(piece.Position.X, 0, piece.Position.Z)
		local lit = false
		for _, t in torches do
			if (centre - t.centre).Magnitude <= t.radius + Config.LIGHT_SEAL_GIVE then
				lit = true
				break
			end
		end
		local half = piece.Size.X / 2
		for _, d in DIRS do
			if not at[`{gx + d.X},{gz + d.Z}`] then
				local mid = centre + d * (half + 1.6)
				local along = Vector3.new(d.Z, 0, -d.X)
				local len = piece.Size.X + 3.2 -- reaches the corners so the line closes
				local bits = if lit then 1 else 4 -- unlit: dashes
				for b = 1, bits do
					local seg = len / bits
					local c = mid + along * (-len / 2 + seg * (b - 0.5))
					local bar = part(if lit then "BorderLit" else "BorderGap", Vector3.new(if lit then 0.6 else 0.3, 0.12, if lit then seg else seg * 0.55), if lit then RED_ORANGE else Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
					bar.CFrame = CFrame.lookAt(Vector3.new(c.X, LINE_Y, c.Z), Vector3.new(c.X, LINE_Y, c.Z) + along)
					bar.Parent = parent
					table.insert(out, { part = bar, lit = lit })
				end
			end
		end
	end
	return out
end

-- The big base outline: a gold line on the water round the full floor rectangle (Light.BaseRect), growing when a
-- whole new row is built. It is drawn only over water: where a half-built row sticks out, the line breaks there.
local OUTLINE = Color3.fromRGB(255, 214, 90)
local function buildOutline(raft: Model, parent: Instance): { { part: BasePart, lit: boolean, outline: boolean? } }
	local out = {}
	local r = Light.BaseRect(raft, Config.BASE_OUTLINE_PAD)
	if not r then
		return out
	end
	local floors = {}
	for _, c in raft:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("GridX") ~= nil then
			table.insert(floors, c)
		end
	end
	local function wet(x: number, z: number): boolean
		for _, c in floors do
			if math.abs(x - c.Position.X) < c.Size.X / 2 + 0.8 and math.abs(z - c.Position.Z) < c.Size.Z / 2 + 0.8 then
				return false
			end
		end
		return true
	end
	local STEP = 3
	local corners = {
		Vector3.new(r.minX, 0, r.minZ), Vector3.new(r.maxX, 0, r.minZ), Vector3.new(r.maxX, 0, r.maxZ), Vector3.new(r.minX, 0, r.maxZ),
	}
	for i = 1, 4 do
		local a, b = corners[i], corners[i % 4 + 1]
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local n = math.max(1, math.floor(len / STEP + 0.5))
		local seg = len / n
		for k = 1, n do
			local c = a + dir * (seg * (k - 0.5))
			if wet(c.X, c.Z) then
				local bar = part("BaseOutline", Vector3.new(0.9, 0.12, seg + 0.05), OUTLINE, Enum.Material.Neon)
				bar.CFrame = CFrame.lookAt(Vector3.new(c.X, LINE_Y, c.Z), Vector3.new(c.X, LINE_Y, c.Z) + dir)
				bar.Parent = parent
				table.insert(out, { part = bar, lit = true, outline = true })
			end
		end
	end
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
			elseif b.lit then
				b.part.Transparency = if night then 0 else 0.25
				b.part.Size = Vector3.new(if sealed then 0.85 else 0.6, b.part.Size.Y, b.part.Size.Z)
			else
				b.part.Transparency = if night then 0.35 else 0.55
			end
		end
		if sealed and not v.sealed and raft.Name == `Raft_{game:GetService("Players").LocalPlayer.UserId}` then
			sealedPop()
		end
		v.sealed = sealed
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
