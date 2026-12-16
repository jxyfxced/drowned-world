--!strict
-- Look pass part 2 (docs/art-style.md rules 3, 4, 8), client display only: nothing is sent to the server.
-- 1. Warm lanterns on each raft's outer corners (one per corner piece, Config.LOOK_LANTERN_MAX at most). They glow
--    and cast warm light at night, so the raft reads as a warm pool against the dark-blue sea.
-- 2. A little wood-chip puff when a raft piece appears after the raft loaded (building feels good).
-- 3. (part 3) One big warm light above the raft core at night (Config LOOK_CORE_LIGHT_*), an Attachment named
--    "LookCoreLight" on the core piece: the deck stays bright and warm while the indigo night is "out there".
-- Lantern parts are local children of the server's raft pieces: they vanish with the piece and never collide,
-- touch or block raycasts.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RING_CFG = Config.SAFE_ZONE_RING

local DIM = Color3.fromRGB(120, 82, 50) -- unlit lantern glass by day
local POST = Color3.fromRGB(110, 70, 38)
local CORNERS = { { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } }

type Lantern = { glass: BasePart, light: PointLight, parts: { BasePart } }
type SafeRing = { folder: Folder, segments: { Part }, center: Vector3, radius: number }

local lanternsByRaft: { [Model]: { Lantern } } = {}
local ringsByRaft: { [Model]: SafeRing } = {}
local loadedAt: { [Model]: number } = {}
local pending: { [Model]: boolean } = {}
local coreLights: { [Model]: PointLight } = {}

local ringRoot = Instance.new("Folder")
ringRoot.Name = "SafeZoneRingsLocal"
ringRoot.Parent = workspace

-- Puts the warm core light on the raft's core piece once (the core is never removed).
local function ensureCoreLight(raft: Model)
	local existing = coreLights[raft]
	if existing and existing.Parent and existing.Parent.Parent then
		return
	end
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("PieceType") == "Core" then
			local att = Instance.new("Attachment")
			att.Name = "LookCoreLight"
			att.Position = Vector3.new(0, child.Size.Y / 2 + Config.LOOK_CORE_LIGHT_HEIGHT, 0)
			local light = Instance.new("PointLight")
			light.Color = Config.LOOK_CORE_LIGHT_COLOR
			light.Range = Config.LOOK_CORE_LIGHT_RANGE
			light.Shadows = false
			light.Brightness = 0
			light.Enabled = false
			light.Parent = att
			att.Parent = child
			coreLights[raft] = light
			return
		end
	end
end

local function isPiece(inst: Instance): boolean
	return inst:IsA("BasePart") and inst:GetAttribute("GridX") ~= nil
end

local function ghost(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function makeLantern(piece: BasePart, sx: number, sz: number): Lantern
	local half = piece.Size.X / 2 - 0.45
	local top = piece.Size.Y / 2
	local base = piece.CFrame * CFrame.new(sx * half, top, sz * half)

	local post = Instance.new("Part")
	post.Name = "LookLanternPost"
	post.Size = Vector3.new(0.3, 2.6, 0.3)
	post.CFrame = base * CFrame.new(0, 1.3, 0)
	post.Material = Enum.Material.Wood
	post.Color = POST
	ghost(post)

	local glass = Instance.new("Part")
	glass.Name = "LookLantern"
	glass.Size = Vector3.new(0.8, 0.9, 0.8)
	glass.CFrame = base * CFrame.new(0, 3, 0)
	glass.Material = Enum.Material.SmoothPlastic
	glass.Color = DIM
	ghost(glass)

	local cap = Instance.new("Part")
	cap.Name = "LookLanternCap"
	cap.Size = Vector3.new(1, 0.2, 1)
	cap.CFrame = base * CFrame.new(0, 3.55, 0)
	cap.Material = Enum.Material.Metal
	cap.Color = Color3.fromRGB(60, 45, 35)
	ghost(cap)

	local light = Instance.new("PointLight")
	light.Color = Config.LOOK_LANTERN_COLOR
	light.Range = Config.LOOK_LANTERN_RANGE
	light.Shadows = Config.LOOK_LANTERN_SHADOWS
	light.Brightness = 0
	light.Enabled = false
	light.Parent = glass

	post.Parent = piece
	glass.Parent = piece
	cap.Parent = piece
	return { glass = glass, light = light, parts = { post, glass, cap } }
end

local function clearRing(raft: Model)
	local r = ringsByRaft[raft]
	if r then
		r.folder:Destroy()
		ringsByRaft[raft] = nil
	end
end

-- Glowing Safe-Zone Perimeter Ring floating just above the water around the raft's footprint (scales as raft grows).
local function rebuildSafeRing(raft: Model, pieces: { BasePart })
	clearRing(raft)
	if not RING_CFG or not RING_CFG.Enabled or #pieces == 0 then
		return
	end
	local minX, maxX = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	local baseY = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET + RING_CFG.FloatOffset
	for _, p in pieces do
		local pos = p.Position
		if pos.X < minX then minX = pos.X end
		if pos.X > maxX then maxX = pos.X end
		if pos.Z < minZ then minZ = pos.Z end
		if pos.Z > maxZ then maxZ = pos.Z end
	end
	local cx, cz = (minX + maxX) * 0.5, (minZ + maxZ) * 0.5
	local halfSpan = math.max((maxX - minX) * 0.5, (maxZ - minZ) * 0.5) + Config.RAFT_CELL_SIZE * 0.5
	local radius = halfSpan + RING_CFG.Padding
	local segs = RING_CFG.Segments
	local arcLen = (2 * math.pi * radius) / segs * 1.06

	local folder = Instance.new("Folder")
	folder.Name = "Ring_" .. raft.Name
	local parts: { Part } = {}
	for i = 1, segs do
		local ang = (i - 0.5) / segs * math.pi * 2
		local px = cx + math.sin(ang) * radius
		local pz = cz + math.cos(ang) * radius
		local p = Instance.new("Part")
		p.Name = "Seg" .. i
		p.Size = Vector3.new(arcLen, 0.28, 0.72)
		p.CFrame = CFrame.new(px, baseY, pz) * CFrame.Angles(0, ang, 0)
		p.Material = Enum.Material.Neon
		p.Color = RING_CFG.CalmColor
		p.Transparency = 0.25
		ghost(p)
		p.Parent = folder
		table.insert(parts, p)
	end
	folder.Parent = ringRoot
	ringsByRaft[raft] = { folder = folder, segments = parts, center = Vector3.new(cx, baseY, cz), radius = radius }
end

local function isBossNear(center: Vector3, range: number): boolean
	if workspace:GetAttribute("BossActive") == true then
		return true
	end
	for _, tag in { "Boss", "UpdateBoss", "RaidBoss" } do
		for _, inst in CollectionService:GetTagged(tag) do
			local pos: Vector3? = if inst:IsA("Model") then inst:GetPivot().Position elseif inst:IsA("BasePart") then inst.Position else nil
			if pos and (pos - center).Magnitude <= range then
				return true
			end
		end
	end
	return false
end

local function clearLanterns(raft: Model)
	local list = lanternsByRaft[raft]
	if list then
		for _, l in list do
			for _, p in l.parts do
				p:Destroy()
			end
		end
	end
	lanternsByRaft[raft] = nil
end

-- One lantern per outer corner: for each diagonal, the piece furthest that way. A piece is used once.
local function rebuild(raft: Model)
	clearLanterns(raft)
	if raft.Parent == nil then
		return
	end
	ensureCoreLight(raft)
	local pieces: { BasePart } = {}
	for _, child in raft:GetChildren() do
		if isPiece(child) then
			table.insert(pieces, child :: BasePart)
		end
	end
	local list: { Lantern } = {}
	local used: { [BasePart]: boolean } = {}
	for _, c in CORNERS do
		if #list >= Config.LOOK_LANTERN_MAX then
			break
		end
		local best: BasePart? = nil
		local bestScore = -math.huge
		for _, p in pieces do
			if used[p] then
				continue
			end
			local score = c[1] * (p:GetAttribute("GridX") :: number) + c[2] * (p:GetAttribute("GridZ") :: number)
			if score > bestScore or (score == bestScore and best ~= nil and p.Name < best.Name) then
				best, bestScore = p, score
			end
		end
		if best then
			used[best] = true
			table.insert(list, makeLantern(best, c[1], c[2]))
		end
	end
	lanternsByRaft[raft] = list
	rebuildSafeRing(raft, pieces)
end

local function schedule(raft: Model)
	if pending[raft] then
		return
	end
	pending[raft] = true
	task.delay(0.2, function()
		pending[raft] = nil
		rebuild(raft)
	end)
end

local function puff(piece: BasePart)
	local count = Config.LOOK_BUILD_PUFF
	if count <= 0 then
		return
	end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, piece.Size.Y / 2, 0)
	local chips = Instance.new("ParticleEmitter")
	chips.Color = ColorSequence.new(Color3.fromRGB(232, 192, 122), Color3.fromRGB(185, 119, 63))
	chips.Size = NumberSequence.new(0.35, 0.1)
	chips.Lifetime = NumberRange.new(0.4, 0.7)
	chips.Speed = NumberRange.new(6, 11)
	chips.SpreadAngle = Vector2.new(70, 70)
	chips.Acceleration = Vector3.new(0, -30, 0)
	chips.Rate = 0
	chips.Parent = att
	att.Parent = piece
	chips:Emit(count)
	task.delay(1, function()
		att:Destroy()
	end)
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	loadedAt[raft] = os.clock()
	raft.ChildAdded:Connect(function(child)
		if isPiece(child) then
			if os.clock() - (loadedAt[raft] or 0) > 1 then
				puff(child :: BasePart)
			end
			schedule(raft)
		end
	end)
	raft.ChildRemoved:Connect(function(child)
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil then
			schedule(raft)
		end
	end)
	raft.AncestryChanged:Connect(function()
		if raft.Parent == nil then
			clearLanterns(raft)
			clearRing(raft)
			loadedAt[raft] = nil
			coreLights[raft] = nil
		end
	end)
	schedule(raft)
end

-- 0 by day, 1 at night, ramps at dusk and dawn.
local function nightFactor(t: number): number
	local on, off = Config.LOOK_LANTERN_ON, Config.LOOK_LANTERN_OFF
	if t >= on[2] or t < off[1] then
		return 1
	elseif t >= on[1] and t < on[2] then
		return (t - on[1]) / (on[2] - on[1])
	elseif t >= off[1] and t < off[2] then
		return 1 - (t - off[1]) / (off[2] - off[1])
	end
	return 0
end

local function applyLight()
	local f = nightFactor(Lighting.ClockTime % 24)
	for _, list in lanternsByRaft do
		for _, l in list do
			l.light.Enabled = f > 0.02
			l.light.Brightness = Config.LOOK_LANTERN_BRIGHTNESS * f
			l.glass.Material = if f > 0.05 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			l.glass.Color = DIM:Lerp(Config.LOOK_LANTERN_GLASS, f)
		end
	end
	for _, light in coreLights do
		light.Enabled = f > 0.02
		light.Brightness = Config.LOOK_CORE_LIGHT_BRIGHTNESS * f
	end
	-- Update Safe-Zone Perimeter Rings: warm amber in calm, pulsing crimson during raids/boss, dimmed if generator offline
	local t = os.clock()
	local globalRaid = workspace:GetAttribute("RaidActive") == true
	for raft, r in ringsByRaft do
		if not raft.Parent then
			continue
		end
		local raid = globalRaid or raft:GetAttribute("RaidActive") == true
		local boss = raft:GetAttribute("BossNear") == true or isBossNear(r.center, RING_CFG.BossAlertRange)
		local genAttr = raft:GetAttribute("GeneratorOnline")
		local genOffline = genAttr == false
		local genBoost = genAttr == true
		local col: Color3
		local tr: number
		if raid or boss then
			local pulse = 0.5 + 0.5 * math.sin(t * 6.5)
			col = RING_CFG.AlertColor:Lerp(Color3.fromRGB(255, 130, 90), pulse * 0.35)
			tr = 0.1 + (1 - pulse) * 0.35
		elseif genOffline then
			col = RING_CFG.OfflineColor
			tr = 0.68
		else
			local breath = 0.5 + 0.5 * math.sin(t * 2.2)
			col = RING_CFG.CalmColor
			tr = if genBoost then (0.12 + breath * 0.14) else (0.28 + breath * 0.18)
		end
		for _, seg in r.segments do
			seg.Color = col
			seg.Transparency = tr
		end
	end
end

local rafts = workspace:WaitForChild("Rafts")
for _, raft in rafts:GetChildren() do
	watchRaft(raft)
end
rafts.ChildAdded:Connect(watchRaft)

local acc = 0
RunService.Heartbeat:Connect(function(dt: number)
	acc += dt
	if acc < 0.25 then
		return
	end
	acc = 0
	applyLight()
end)
