--!strict
-- Draws the town around your crew's raft (Places.luau, Config.ACT1_PLACES): each place is cloned locally from
-- ReplicatedStorage.MapTemplates at its bearing and distance, so the sea around the deck has real places to swim to
-- instead of random blocks (brother A 2026-12-09). Display only: loot is PlaceService's (server).
-- Buildings you break into follow their server LootSpot: they shake on each hit, chips fly, and a see-through hole
-- is cut in the wall you face, bigger each hit (brother A 2026-12-09), until they are whole again. Other crews' break-in prompts are hidden here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Places = require(Shared:WaitForChild("Places"))
local Config = require(Shared:WaitForChild("Config"))
local Wreck = require(script.Parent:WaitForChild("Wreck"))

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
	Wreck.Prune()
	table.clear(looks)
	local origin = Places.TownOf(raft) or Vector3.new(x, 0, z) -- the town centre (the raft starts somewhere inside it)
	for _, entry in Places.List() do
		local centre = origin + Places.Offset(entry.Bearing, entry.Distance)
		local place = Instance.new("Model")
		place.Name = entry.Name
		local toRemember: { [string]: Instance } = {}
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
				toRemember[`{entry.Name}/{piece.lootId}`] = clone
			end
		end
		-- Big Sal's roof (server SalLair, Config HOOD_BOSS.Lair) stands in for his drowned block, tank and crates here.
		local lair = Config.HOOD_BOSS.Lair
		if lair and lair.Enabled and entry.Name == Config.HOOD_BOSS.Place then
			for _, n in lair.HideInPlace do
				for _, d in place:GetDescendants() do
					if d.Name == n and d.Parent then
						d:Destroy()
					end
				end
			end
		end
		for _, childName in entry.Loot or {} do
			local child = place:FindFirstChild(childName, true)
			if child then
				toRemember[`{entry.Name}/{childName}`] = child
			end
		end
		-- A year under the flood: props knocked over, a mud line, junk floating around (Wreck.luau). Loot buildings
		-- are only tinted, so their break-in spots still match the server.
		local keep: { [Instance]: boolean } = {}
		for _, inst in toRemember do
			keep[inst] = true
		end
		Wreck.Apply(place, entry.Name, centre, Places.Radius(entry), Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET, keep)
		for key, inst in toRemember do
			remember(key, inst)
		end
		-- Sculpt wide organic Terrain reef mound directly beneath ACTUAL model bounding box (no offset floating slabs!)
		local surfY = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
		local floorY = surfY - 44
		local bbCF, bbSize = place:GetBoundingBox()
		local cx, cz = bbCF.Position.X, bbCF.Position.Z
		local minBaseY = bbCF.Position.Y - bbSize.Y * 0.5
		if minBaseY > surfY - 2 then
			minBaseY = surfY - 2
		elseif minBaseY < floorY - 2 then
			minBaseY = floorY + 8
		end
		local depth = math.max(14, minBaseY - floorY + 4)
		local pRad = math.max(24, math.max(bbSize.X, bbSize.Z) * 0.56)
		pcall(function()
			workspace.Terrain:FillCylinder(CFrame.new(cx, floorY + depth * 0.5 - 1, cz), depth + 2, pRad, Enum.Material.Slate)
			workspace.Terrain:FillCylinder(CFrame.new(cx, floorY + 5, cz), 12, pRad * 1.18, Enum.Material.Sand)
		end)
		local sub = Instance.new("Model")
		sub.Name = "SeabedFoundation"
		for i = 1, 8 do
			local ang = (i / 8) * math.pi * 2 + 0.35
			local rockPos = Vector3.new(cx + math.cos(ang) * (pRad * 0.92), floorY + 3, cz + math.sin(ang) * (pRad * 0.92))
			pcall(function()
				workspace.Terrain:FillBall(rockPos, 11 + (i % 3) * 3, if i % 2 == 0 then Enum.Material.Rock else Enum.Material.Slate)
			end)
			local kelp = Instance.new("Part")
			kelp.Name = "SeabedKelp"
			kelp.Anchored = true
			kelp.CanCollide = false
			kelp.CanQuery = false
			kelp.Size = Vector3.new(1.3, 14 + (i % 3) * 4, 0.28)
			kelp.CFrame = CFrame.new(cx + math.cos(ang) * (pRad + 7), floorY + 7, cz + math.sin(ang) * (pRad + 7)) * CFrame.Angles(0.1, ang, 0.08)
			kelp.Color = Color3.fromRGB(34, 124, 72)
			kelp.Material = Enum.Material.Grass
			kelp.TopSurface, kelp.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			kelp.Parent = sub
			if i % 2 == 0 then
				local coral = Instance.new("Part")
				coral.Name = "SeabedCoral"
				coral.Anchored, coral.CanCollide, coral.CanQuery = true, false, false
				coral.Size = Vector3.new(2.6, 3.8, 1.4)
				coral.CFrame = CFrame.new(rockPos + Vector3.new(0, 5, 0)) * CFrame.Angles(0.2, ang, -0.2)
				coral.Color = if i % 4 == 0 then Color3.fromRGB(48, 212, 188) else Color3.fromRGB(240, 120, 140)
				coral.Material = Enum.Material.SmoothPlastic
				coral.Parent = sub
			end
		end
		sub.Parent = place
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
	e.Color = ColorSequence.new(Color3.fromRGB(222, 208, 186)) -- dust from the wall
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

-- The hole: a real opening you can see through (brother A 2026-12-09: "see thru, not black"). Where: the first hit's
-- spot on the wall you face (a ray from you to the building). That wall block is hidden here and rebuilt as up to four
-- pieces around the hole, so the hole is truly open; it grows with each hit and the wall comes back on repair.
-- Only plain block walls can be cut; anything else (a wedge roof) just shakes.
type Hole = { cf: CFrame, wall: Part?, model: Model, transparency: number, collide: boolean }
local holes: { [BasePart]: Hole } = {}

local function holeSpot(spot: BasePart, look: Look): (CFrame, Part?)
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
		local wall = hit.Instance
		local block = if wall:IsA("Part") and wall.Shape == Enum.PartType.Block then wall else nil
		return CFrame.lookAt(hit.Position, hit.Position + n), block
	end
	return spot.CFrame, nil
end

-- The axis (1 = X, 2 = Y, 3 = Z) of the wall's local space that points most along a world direction.
local function axisAlong(cf: CFrame, dir: Vector3, skip: number?): number
	local l = cf:VectorToObjectSpace(dir)
	local v = { math.abs(l.X), math.abs(l.Y), math.abs(l.Z) }
	local best, bestV = 0, -1
	for i = 1, 3 do
		if i ~= skip and v[i] > bestV then
			best, bestV = i, v[i]
		end
	end
	return best
end

local function drawHole(spot: BasePart, look: Look, fraction: number)
	local hole = holes[spot]
	if not hole then
		local cf, wall = holeSpot(spot, look)
		local model = Instance.new("Model")
		model.Name = "BreakHole"
		model.Parent = view
		hole = { cf = cf, wall = wall, model = model, transparency = if wall then wall.Transparency else 0, collide = if wall then wall.CanCollide else true }
		holes[spot] = hole
	end
	local wall = hole.wall
	hole.model:ClearAllChildren()
	if not (wall and wall.Parent) then
		return
	end
	local w = 2 + fraction * 4 -- studs: a crack at the first hit, a door-size hole you can walk through when broken in
	local h = 1.6 + fraction * 5.4
	local wcf, size = wall.CFrame, wall.Size
	local t = axisAlong(wcf, hole.cf.LookVector) -- through the wall
	local u = axisAlong(wcf, Vector3.yAxis, t) -- up the wall
	local a = 6 - t - u -- across the wall
	local sz = { size.X, size.Y, size.Z }
	local centre = wcf:PointToObjectSpace(hole.cf.Position + Vector3.new(0, h / 2 - 1.6, 0)) -- bottom near your feet
	local c = { centre.X, centre.Y, centre.Z }
	local a0, a1 = math.max(c[a] - w / 2, -sz[a] / 2), math.min(c[a] + w / 2, sz[a] / 2)
	local u0, u1 = math.max(c[u] - h / 2, -sz[u] / 2), math.min(c[u] + h / 2, sz[u] / 2)
	if a1 - a0 < 0.5 or u1 - u0 < 0.5 then
		return -- the wall is too small to cut here
	end
	wall.Transparency = 1
	wall.CanCollide = false
	-- One piece of the wall from (a0..a1) x (u0..u1) in its own across/up space, full thickness, same look.
	local function slab(from: number, to: number, low: number, high: number)
		if to - from < 0.05 or high - low < 0.05 then
			return nil
		end
		local s, p = { 0, 0, 0 }, { 0, 0, 0 }
		s[t], p[t] = sz[t], 0
		s[a], p[a] = to - from, (from + to) / 2
		s[u], p[u] = high - low, (low + high) / 2
		local piece = wall:Clone()
		piece:ClearAllChildren()
		piece.Name = "WallPiece"
		piece.Transparency = hole.transparency
		piece.CanCollide = hole.collide
		piece.Size = Vector3.new(s[1], s[2], s[3])
		piece.CFrame = wcf * CFrame.new(p[1], p[2], p[3])
		piece.Parent = hole.model
		return piece
	end
	slab(-sz[a] / 2, a0, -sz[u] / 2, sz[u] / 2) -- left of the hole
	slab(a1, sz[a] / 2, -sz[u] / 2, sz[u] / 2) -- right
	slab(a0, a1, -sz[u] / 2, u0) -- under
	slab(a0, a1, u1, sz[u] / 2) -- over
end

local function clearHole(spot: BasePart)
	local hole = holes[spot]
	if hole then
		if hole.wall and hole.wall.Parent then
			hole.wall.Transparency = hole.transparency
			hole.wall.CanCollide = hole.collide
		end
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
				if item == "Wallet" then -- PlaceService opened it: n = the coins inside (Config.WALLET)
					table.insert(text, `👛 Found a wallet: +{n} coins`)
				elseif item then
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
