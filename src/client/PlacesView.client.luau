--!strict
-- Draws the town around your crew's raft (Places.luau, Config.ACT1_PLACES): each place is cloned locally from
-- ReplicatedStorage.MapTemplates at its bearing and distance, so the sea around the deck has real places to swim to
-- instead of random blocks (brother A 2026-12-09). Display only: loot is PlaceService's (server).
-- Buildings you break into follow their server LootSpot: they shake on each hit, chips fly, and when looted they
-- a hole is knocked in the wall you face, bigger each hit (brother A 2026-12-09: "should make a hole"), until they
-- are whole again. Other crews' break-in prompts are hidden here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Places = require(Shared:WaitForChild("Places"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local lootFolder = workspace:WaitForChild("LootSpots")

local view = Instance.new("Folder")
view.Name = "TownView"
view.Parent = workspace

local builtFor: string? = nil
type Look = { model: Instance, parts: { BasePart }, colors: { [BasePart]: Color3 }, base: { [BasePart]: CFrame } }
local looks: { [string]: Look } = {} -- "Place/LootId" -> the building's parts in our view

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function partsOf(inst: Instance): { BasePart }
	local list = {}
	if inst:IsA("BasePart") then
		table.insert(list, inst)
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function stripScripts(inst: Instance)
	for _, d in inst:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
end

local function remember(key: string, inst: Instance)
	local parts = partsOf(inst)
	local look: Look = { model = inst, parts = parts, colors = {}, base = {} }
	for _, p in parts do
		look.colors[p] = p.Color
		look.base[p] = p.CFrame
	end
	looks[key] = look
end

local function build()
	local raft = myRaft()
	if not raft then
		return
	end
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return
	end
	if builtFor == raft.Name then
		return
	end
	builtFor = raft.Name
	view:ClearAllChildren()
	table.clear(looks)
	local origin = Vector3.new(x, 0, z)
	for _, entry in Places.List() do
		local centre = origin + Places.Offset(entry.Bearing, entry.Distance)
		local place = Instance.new("Model")
		place.Name = entry.Name
		for _, piece in Places.Pieces(entry) do
			local clone = piece.template:Clone()
			stripScripts(clone)
			if clone:IsA("PVInstance") then
				(clone :: PVInstance):PivotTo(CFrame.new(centre) * piece.cframe)
			end
			for _, p in partsOf(clone) do
				p.Anchored = true
			end
			clone.Parent = place
			if piece.lootId then
				remember(`{entry.Name}/{piece.lootId}`, clone)
			end
		end
		for _, childName in entry.Loot or {} do
			local child = place:FindFirstChild(childName, true)
			if child then
				remember(`{entry.Name}/{childName}`, child)
			end
		end
		place.Parent = view
		task.wait() -- spread the cloning over frames (phones)
	end
end

-- Hits, break-ins and repairs ----------------------------------------------------------------------------------
local function chips(at: Vector3)
	local a = Instance.new("Part")
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.Transparency = 1
	a.Size = Vector3.one
	a.Position = at
	a.Parent = view
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Color = ColorSequence.new(Color3.fromRGB(196, 140, 84))
	e.Size = NumberSequence.new(0.6, 0.2)
	e.Parent = a
	e:Emit(24)
	task.delay(1.5, function()
		a:Destroy()
	end)
end

local function shake(look: Look)
	for _, p in look.parts do
		local base = look.base[p]
		if base and p.Parent then
			p.CFrame = base * CFrame.new(math.random(-3, 3) / 10, 0, math.random(-3, 3) / 10)
			task.delay(0.08, function()
				if p.Parent then
					p.CFrame = base
				end
			end)
		end
	end
end

-- The hole: a dark opening on the wall surface with splintered boards around its edge. Where: the first hit's
-- spot on the building's real surface, seen from you (a ray from you to the building); it grows with each hit.
type Hole = { cf: CFrame, model: Model }
local holes: { [BasePart]: Hole } = {}
local HOLE_DARK = Color3.fromRGB(26, 18, 12)
local SPLINTER = Color3.fromRGB(150, 104, 62)

local function holeSpot(spot: BasePart, look: Look): CFrame
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local from = if root and root:IsA("BasePart") then root.Position else workspace.CurrentCamera.CFrame.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = look.parts
	local target = Vector3.new(spot.Position.X, math.min(spot.Position.Y, from.Y + 2), spot.Position.Z)
	local hit = workspace:Raycast(from, (target - from).Unit * ((target - from).Magnitude + 40), params)
	if hit then
		local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
		n = if n.Magnitude > 0.3 then n.Unit else (from - hit.Position) * Vector3.new(1, 0, 1)
		n = if n.Magnitude > 0.01 then n.Unit else Vector3.new(0, 0, 1)
		return CFrame.lookAt(hit.Position, hit.Position + n)
	end
	-- No wall in the way: the spot box face toward you.
	local d = Vector3.new(from.X - spot.Position.X, 0, from.Z - spot.Position.Z)
	local n = if d.Magnitude > 0.01 then d.Unit else Vector3.new(0, 0, 1)
	local local_ = spot.CFrame:VectorToObjectSpace(n)
	local reach = math.abs(local_.X) * spot.Size.X / 2 + math.abs(local_.Z) * spot.Size.Z / 2
	local at = Vector3.new(spot.Position.X, math.min(spot.Position.Y, from.Y + 2), spot.Position.Z) + n * reach
	return CFrame.lookAt(at, at + n)
end

local function drawHole(spot: BasePart, look: Look, fraction: number)
	local hole = holes[spot]
	if not hole then
		hole = { cf = holeSpot(spot, look), model = Instance.new("Model") }
		hole.model.Name = "BreakHole"
		hole.model.Parent = view
		holes[spot] = hole
	end
	hole.model:ClearAllChildren()
	local w = 1.6 + fraction * 4.4 -- studs: a crack at the first hit, a door-size hole when broken in
	local h = 1.4 + fraction * 5
	local base = hole.cf * CFrame.new(0, h / 2 - 1.5, 0) -- the bottom stays near your feet
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.Parent = hole.model
	end
	-- -Z of hole.cf points out of the wall (lookAt), so the opening sits just in front of the surface.
	piece("Opening", Vector3.new(w, h, 0.2), base * CFrame.new(0, 0, -0.12), HOLE_DARK, Enum.Material.SmoothPlastic)
	local rng = Random.new(math.floor(spot.Position.X * 7 + spot.Position.Z)) -- same shape every redraw
	-- Turned dark chunks overlap the opening so its edge is broken and jagged, not a square.
	for _ = 1, 5 do
		local cx, cy = rng:NextNumber(-0.4, 0.4) * w, rng:NextNumber(-0.4, 0.4) * h
		local size = math.min(w, h) * rng:NextNumber(0.45, 0.7)
		piece("Opening", Vector3.new(size, size, 0.2), base * CFrame.new(cx, cy, -0.13) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi / 2)), HOLE_DARK, Enum.Material.SmoothPlastic)
	end
	local count = 4 + math.floor(fraction * 6)
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local edge = Vector3.new(math.cos(a) * w / 2, math.sin(a) * h / 2, 0)
		local len = rng:NextNumber(0.9, 1.8) + fraction
		piece("Splinter", Vector3.new(0.28, len, 0.14), base * CFrame.new(edge) * CFrame.Angles(rng:NextNumber(-0.6, 0.2), 0, a + math.pi / 2 + rng:NextNumber(-0.5, 0.5)) * CFrame.new(0, 0, -0.25), SPLINTER, Enum.Material.WoodPlanks)
	end
end

local function clearHole(spot: BasePart)
	local hole = holes[spot]
	if hole then
		hole.model:Destroy()
		holes[spot] = nil
	end
end

local function popUp(spot: BasePart, text: string)
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(240, 50)
	g.StudsOffsetWorldSpace = Vector3.new(0, spot.Size.Y / 2 + 4, 0)
	g.AlwaysOnTop = true
	g.Adornee = spot
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextColor3 = Color3.fromRGB(255, 230, 120)
	t.TextStrokeTransparency = 0.3
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.Parent = g
	g.Parent = view
	TweenService:Create(g, TweenInfo.new(2.2), { StudsOffsetWorldSpace = g.StudsOffsetWorldSpace + Vector3.new(0, 6, 0) }):Play()
	task.delay(2.2, function()
		g:Destroy()
	end)
end

local EMOJI: { [string]: string } = { Plank = "🟫", Plastic = "🧴", Scrap = "🔩", Rope = "➰", Junk = "🛢️" }

local function watchSpot(spot: Instance)
	if not spot:IsA("BasePart") then
		return
	end
	local function lookFor(): Look?
		if spot:GetAttribute("RaftName") ~= builtFor then
			return nil
		end
		return looks[`{spot:GetAttribute("Place")}/{spot:GetAttribute("LootId")}`]
	end
	local function refreshPrompt()
		local prompt = spot:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			-- Other crews' buildings: no prompt here (the server would say no anyway).
			prompt.Enabled = spot:GetAttribute("RaftName") == builtFor and spot:GetAttribute("Looted") ~= true
		end
	end
	spot:GetAttributeChangedSignal("HitCount"):Connect(function()
		local look = lookFor()
		if look then
			shake(look)
			local maxHealth = (spot:GetAttribute("MaxHealth") :: number?) or 100
			local health = (spot:GetAttribute("Health") :: number?) or maxHealth
			drawHole(spot, look, math.clamp(1 - health / maxHealth, 0, 1))
			chips((holes[spot] and holes[spot].cf.Position) or spot.Position)
		end
	end)
	spot:GetAttributeChangedSignal("Looted"):Connect(function()
		local look = lookFor()
		local looted = spot:GetAttribute("Looted") == true
		if look and looted then
			drawHole(spot, look, 1)
		elseif not looted then
			clearHole(spot) -- whole again
		end
		refreshPrompt()
		if looted and look then
			local text = {}
			for pair in string.gmatch((spot:GetAttribute("LastLoot") :: string?) or "", "[^,]+") do
				local item, n = string.match(pair, "(%a+)=(%d+)")
				if item then
					table.insert(text, `+{n} {EMOJI[item] or item}`)
				end
			end
			popUp(spot, if #text > 0 then table.concat(text, "  ") else "Empty!")
		end
	end)
	refreshPrompt()
	task.defer(refreshPrompt)
end

lootFolder.ChildAdded:Connect(watchSpot)
for _, spot in lootFolder:GetChildren() do
	watchSpot(spot)
end

-- Build once the raft and the templates are there; rebuild when you join another crew.
local function tryBuild()
	task.spawn(function()
		ReplicatedStorage:WaitForChild("MapTemplates", 30)
		build()
		for _, spot in lootFolder:GetChildren() do
			local prompt = spot:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt.Enabled = spot:GetAttribute("RaftName") == builtFor and spot:GetAttribute("Looted") ~= true
			end
		end
	end)
end
player:GetAttributeChangedSignal("CrewLeaderId"):Connect(tryBuild)
rafts.ChildAdded:Connect(tryBuild)
tryBuild()
