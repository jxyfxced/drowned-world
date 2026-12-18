--!strict
-- One flooded city (item 30; brother A: "the whole map should read as ONE flooded city, Sunny Bay, Florida, not
-- scattered islands"). Draws Config.CITY_GRID round your crew's town centre, on the town's compass (Places.NORTH /
-- EAST), so the same avenues and streets run past every place: sunken asphalt with a yellow centre line just under the
-- water, lamp posts, green street signs at the corners, palms along the streets, a pastel flat-roofed shop or two per
-- block with an AC unit on the roof, two raised causeways (stand on them; a span has fallen in here and there), and
-- trails of junk drifting with the current away from each place. docs/map.md §12.
-- Display only (no server part, no RemoteEvent: nothing to decide), like RoadsView. Nothing is drawn inside a place,
-- a landmark, the stadium/harbor/wreck or the deck clearing, so every place plays the same. Fixed seed: everyone in a
-- crew sees the same city. One Model per block in workspace.CityView, drawn light when far (Config.PLACE_LOD).

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local CityData = require(script.Parent:WaitForChild("CityData")) -- what was drawn, for the maps (MapDraw)

local G = Config.CITY_GRID
if not G.Enabled then
	return
end

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local view = Instance.new("Folder")
view.Name = "CityView"
view.Parent = workspace

local SEA = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local ASPHALT = Color3.fromRGB(70, 76, 84)
local LINE_YELLOW = Color3.fromRGB(250, 206, 60)
local POLE = Color3.fromRGB(88, 96, 104)
local LAMP_OFF = Color3.fromRGB(170, 170, 160)
local LAMP_ON = Color3.fromRGB(255, 214, 140)
local SIGN_GREEN = Color3.fromRGB(30, 120, 70)
local ROOF = Color3.fromRGB(250, 248, 240)
local CONCRETE = Color3.fromRGB(214, 208, 196)
local GLASS = Color3.fromRGB(70, 120, 140)
local AC = Color3.fromRGB(190, 196, 200)

local heads: { BasePart } = {}
local builtFor: string? = nil
local palmTemplate: MeshPart? = nil
local TreeLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TreeLook"))
local leafyTrees = false -- the Blender palm + live oak with real leaves (TreeLook) loaded: street trees use them
local junkTemplates: { [string]: MeshPart } = {}

-- Load the few meshes once (palm, crate, tyre); parts stand in if one fails.
local function loadMesh(look: { Mesh: string, Texture: string }): MeshPart?
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not (ok and result) then
		warn("[CityView] mesh did not load, using parts:", look.Mesh, result)
		return nil
	end
	local m = result :: MeshPart
	m.TextureID = look.Texture
	m.Anchored = true
	m.CanCollide = false
	m.CanTouch = false
	m.CanQuery = false
	m.CastShadow = false
	return m
end

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide
	p.CanTouch = false
	p.CanQuery = collide
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function label(p: BasePart, text: string)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.MaxDistance = 220
		gui.LightInfluence = 0.6
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.Text = text
		t.Parent = gui
		gui.Parent = p
	end
end

local function build()
	local raft = myRaft()
	if not raft then
		return
	end
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	local town = Places.TownOf(raft)
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" or not town then
		return
	end
	if builtFor == raft.Name then
		return
	end
	builtFor = raft.Name
	view:ClearAllChildren()
	table.clear(heads)

	local EAST, NORTH = Places.EAST, Places.NORTH
	-- The grid's frame: X = east, Y = up, -Z = north. g(e, y, n) = a point in it.
	local base = CFrame.fromMatrix(Vector3.new(town.X, 0, town.Z), EAST, Vector3.yAxis)
	local function g(e: number, y: number, n: number): CFrame
		return base * CFrame.new(e, y, -n)
	end
	local function toLocal(v: Vector3): Vector2
		local d = Vector3.new(v.X - town.X, 0, v.Z - town.Z)
		return Vector2.new(d:Dot(EAST), d:Dot(NORTH))
	end

	-- Keep-outs, in grid coordinates.
	local keepOut: { { at: Vector2, r: number } } = { { at = toLocal(Vector3.new(ox, 0, oz)), r = G.DeckClear } }
	local placeCentres: { { at: Vector2, r: number } } = {}
	for _, entry in Places.List() do
		local r = Places.Radius(entry)
		if r <= 0 then
			r = G.PlaceRadiusDefault
		end
		local at = toLocal(town + Places.Offset(entry.Bearing, entry.Distance))
		table.insert(keepOut, { at = at, r = r + G.PlaceGap })
		table.insert(placeCentres, { at = at, r = r })
	end
	if Config.OUTER_RING.Enabled then
		for _, entry in Config.OUTER_RING.Places do
			table.insert(keepOut, { at = toLocal(town + Places.Offset(entry.Bearing, entry.Distance)), r = (entry.Radius or 120) + G.PlaceGap })
		end
	end
	for _, lm in Config.LANDMARKS do
		table.insert(keepOut, { at = toLocal(town + Places.Offset(lm.Bearing, lm.Distance * Config.MAP_SPREAD)), r = G.LandmarkRadius })
	end
	for _, x in G.ExtraClear do
		table.insert(keepOut, { at = toLocal(town + Places.Offset(x.Bearing, x.Distance * Config.MAP_SPREAD)), r = x.Radius })
	end
	local function clear(p: Vector2, extra: number): boolean
		if p.Magnitude > G.Radius then
			return false
		end
		for _, k in keepOut do
			if (p - k.at).Magnitude < k.r + extra then
				return false
			end
		end
		return true
	end

	-- One Model per block (for PlaceLod); everything goes into the block its centre sits in.
	local S = G.Spacing
	local blocks: { [string]: Model } = {}
	local function blockAt(e: number, n: number): Model
		local key = `{math.floor((e - G.AvenueStart) / S)}_{math.floor((n - G.StreetStart) / S)}`
		local found = blocks[key]
		if found then
			return found
		end
		local m = Instance.new("Model")
		m.Name = "Block_" .. key
		blocks[key] = m
		return m
	end

	local rng = Random.new(G.Seed)
	local W = G.RoadWidth
	-- The street shows as a see-through dark band with its yellow line lying on the water (tested: anything even 1
	-- stud under the terrain water can't be seen at WaterTransparency 0.3). The water top sits at the deck line.
	local roadY = Config.RAFT_DECK_Y + G.RoadLift
	local nRoads, nLamps, nSigns, nPalms, nBuildings, nSpans, nJunk = 0, 0, 0, 0, 0, 0, 0
	local mapRects: { CityData.Rect } = {}

	local FLOOR_Y = SEA - (Config.LOOK_WATER_DEPTH or 40)
	local ANCHOR_Y = SEA - math.max((Config.LOOK_WATER_DEPTH or 40) + 6, 46)
	local terrainParams = RaycastParams.new()
	terrainParams.FilterType = Enum.RaycastFilterType.Include
	terrainParams.FilterDescendantsInstances = { workspace.Terrain }
	terrainParams.IgnoreWater = true

	local function raycastSolidTerrain(e: number, n: number): RaycastResult?
		local wp = g(e, SEA + 140, n).Position
		local hit = workspace:Raycast(wp, Vector3.new(0, -240, 0), terrainParams)
		if hit and hit.Material ~= Enum.Material.Water then
			return hit
		end
		return nil
	end

	local function lamp(e: number, n: number, faceE: number, faceN: number)
		local m = blockAt(e, n)
		local stormBent = (nLamps % 5 == 1 or nLamps % 5 == 3)
		local tilt = if stormBent
			then CFrame.Angles(math.rad(rng:NextNumber(14, 26) * (if nLamps % 2 == 0 then 1 else -1)), 0, math.rad(rng:NextNumber(-16, 16)))
			else CFrame.Angles(math.rad(rng:NextNumber(-4, 4)), 0, math.rad(rng:NextNumber(-4, 4)))
		local yaw = math.atan2(-faceE, faceN) -- arm reaches toward (faceE, faceN), over the road
		local root = g(e, SEA, n) * CFrame.Angles(0, yaw, 0) * tilt
		local seabedDrop = (Config.LOOK_WATER_DEPTH or 40) + 10
		local poleH = 12 + seabedDrop
		part(m, "LampPole", Vector3.new(0.8, poleH, 0.8), root * CFrame.new(0, 12 - poleH / 2, 0), POLE, Enum.Material.Metal, true)
		part(m, "LampArm", Vector3.new(0.4, 0.4, 4.4), root * CFrame.new(0, 11.6, -2), POLE, Enum.Material.Metal, false)
		local lh = part(m, "LampHead", Vector3.new(1.4, 0.6, 2), root * CFrame.new(0, 11.1, -4), LAMP_OFF, Enum.Material.SmoothPlastic, false)
		if stormBent then
			lh:SetAttribute("BrokenLamp", true)
		else
			table.insert(heads, lh)
		end
		nLamps += 1
	end

	-- Solid, thick, ringed-bark coastal palm tree anchored cleanly onto terrain or a seabed planter piling (Y <= -42)
	local function palm(e: number, n: number)
		local m = blockAt(e, n)
		local yaw = rng:NextNumber(0, math.pi * 2)
		local lean = CFrame.Angles(math.rad(rng:NextNumber(-7, 7)), yaw, math.rad(rng:NextNumber(-7, 7)))
		local h = rng:NextNumber(22, 28)
		local hit = raycastSolidTerrain(e, n)
		local onSolid = hit and hit.Position.Y > SEA - 12
		local groundedY = if onSolid then hit.Position.Y - 1.5 else SEA + 1.85
		if not onSolid then
			-- Raised coastal seawall planter islet so palms rise cleanly from top of soil, never upside-down underwater
			local colH = math.max(10, (SEA + 1.2) - ANCHOR_Y)
			part(m, "PalmSeabedPlanter", Vector3.new(colH, 10.5, 10.5), g(e, ANCHOR_Y + colH * 0.5, n) * CFrame.Angles(0, 0, math.rad(90)), CONCRETE, Enum.Material.Concrete, true, Enum.PartType.Cylinder)
			part(m, "PlanterRim", Vector3.new(1.1, 12.2, 12.2), g(e, SEA + 1.15, n) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(186, 178, 162), Enum.Material.Cobblestone, true, Enum.PartType.Cylinder)
			part(m, "PlanterSoil", Vector3.new(1.2, 10.4, 10.4), g(e, SEA + 1.35, n) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(218, 198, 144), Enum.Material.Sand, true, Enum.PartType.Cylinder)
			for si = 1, 3 do
				local sa = yaw + si * 2.1
				local sx, sz = math.cos(sa) * 4.1, math.sin(sa) * 4.1
				part(m, "PlanterShrub", Vector3.new(2.0, 1.6, 2.0), g(e + sx, SEA + 2.25, n + sz), Color3.fromRGB(68, 134, 62), Enum.Material.Grass, false, Enum.PartType.Ball)
			end
		end
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local importedPalm = assets and (assets:FindFirstChild("StormCoastalPalm") or assets:FindFirstChild("CoastalPalm"))
		if importedPalm then
			local c = importedPalm:Clone()
			c.Name = importedPalm.Name
			if c:IsA("Model") then
				-- Reset sideways PrimaryPart (PalmTrunk pivUp=(-0.97,0,-0.22)) to an upright bottom-center WorldPivot
				-- so every StormCoastalPalm stands upright on top of PlanterSoil instead of laying sideways!
				c.PrimaryPart = nil
				local minX, maxX, minY, minZ, maxZ = math.huge, -math.huge, math.huge, math.huge, -math.huge
				for _, d in c:GetDescendants() do
					if d:IsA("BasePart") then
						local isTrunk = d.Name:find("Trunk") ~= nil
						d.Anchored = true
						d.CastShadow = isTrunk
						d.CanCollide = isTrunk
						d.CanQuery = isTrunk
						d.CanTouch = false
						local hs = d.Size * 0.5
						local pcf = d.CFrame
						for _, sx in { -1, 1 } do
							for _, sy in { -1, 1 } do
								for _, sz in { -1, 1 } do
									local wp = pcf:PointToWorldSpace(Vector3.new(sx * hs.X, sy * hs.Y, sz * hs.Z))
									if wp.X < minX then minX = wp.X end
									if wp.X > maxX then maxX = wp.X end
									if wp.Y < minY then minY = wp.Y end
									if wp.Z < minZ then minZ = wp.Z end
									if wp.Z > maxZ then maxZ = wp.Z end
								end
							end
						end
					end
				end
				if minX < maxX then
					c.WorldPivot = CFrame.new((minX + maxX) * 0.5, minY, (minZ + maxZ) * 0.5)
				end
				c:PivotTo(g(e, groundedY, n) * lean)
			elseif c:IsA("BasePart") then
				c.Anchored = true
				c.CastShadow = true
				c.CanCollide = true
				c.CanQuery = true
				c.CanTouch = false
				c.CFrame = g(e, groundedY + c.Size.Y / 2, n) * lean
			end
			c.Parent = m
			nPalms += 1
			return
		end
		local U = (Config :: any).TREE_USE
		if leafyTrees then
			local yawCF = CFrame.Angles(0, yaw, 0)
			local t = if U.OakEvery > 0 and nPalms % U.OakEvery == U.OakEvery - 1
				then TreeLook.Place("Oak", g(e, math.max(groundedY, SEA - 1.5), n) * yawCF, rng:NextNumber(18, 22), m, 0)
				else TreeLook.Place("Palm", g(e, groundedY, n) * yawCF, h * 1.18, m, 0)
			if t then
				t.Name = "StreetTree"
				for _, d in t:GetDescendants() do
					if d:IsA("BasePart") then
						local isTrunk = string.find(string.lower(d.Name), "trunk") ~= nil
						d.CanCollide = isTrunk
						d.CanQuery = isTrunk
						d.CanTouch = false
						if not isTrunk then
							d.CastShadow = false
						end
					end
				end
				nPalms += 1
				return
			end
		end
		-- Thick, sturdy, solid ringed coastal palm trunk (closed manifold segments, CanCollide = true) + layered fronds
		local root = g(e, groundedY - 2, n) * lean
		local segs = 7
		local segH = (h + 2) / segs
		local topCF = root
		for s = 0, segs - 1 do
			local frac = s / segs
			local diam = 2.9 - 1.25 * frac -- thick 2.9-stud flared base tapering naturally to 1.65 studs
			local ringCol = if s % 2 == 0 then Color3.fromRGB(132, 98, 66) else Color3.fromRGB(108, 78, 52)
			local segCF = root * CFrame.new(math.sin(frac * 1.4) * 1.8, (s + 0.5) * segH, 0) * CFrame.Angles(0, 0, math.rad(-frac * 8))
			part(m, "PalmTrunk", Vector3.new(segH + 0.35, diam, diam), segCF * CFrame.Angles(0, 0, math.rad(90)), ringCol, Enum.Material.WoodPlanks, true, Enum.PartType.Cylinder)
			topCF = segCF * CFrame.new(0, segH * 0.5, 0)
		end
		-- Coconuts + 8 dense layered arched fronds
		for k = 1, 3 do
			local a = k / 3 * math.pi * 2
			part(m, "Coconut", Vector3.new(1.1, 1.1, 1.1), topCF * CFrame.new(math.cos(a) * 0.85, -0.4, math.sin(a) * 0.85), Color3.fromRGB(96, 62, 34), Enum.Material.Wood, false, Enum.PartType.Ball)
		end
		for k = 1, 8 do
			local a = k / 8 * math.pi * 2
			local pitch = if k % 2 == 0 then -18 else -34
			part(m, "PalmFrond", Vector3.new(2.4, 0.35, 9.5), topCF * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.4, -4.4) * CFrame.Angles(math.rad(pitch), 0, 0), Color3.fromRGB(62, 138, 56), Enum.Material.Grass, false)
		end
		nPalms += 1
	end

	-- A run along one line between two clear points: the sunken road and its centre line, or a raised causeway.
	-- (alongE = the line runs east-west.)
	local function road(fixed: number, a: number, b: number, alongE: boolean)
		local mid, len = (a + b) / 2, b - a
		local e, n = if alongE then mid else fixed, if alongE then fixed else mid
		local m = blockAt(e, n)
		local size = if alongE then Vector3.new(len, 0.1, W) else Vector3.new(W, 0.1, len)
		local lineSize = if alongE then Vector3.new(len, 0.1, 0.9) else Vector3.new(0.9, 0.1, len)
		local y = if alongE then roadY - 0.03 else roadY -- streets sit a hair under the avenues: no flicker at crossings
		local band = part(m, "Road", size, g(e, y, n), ASPHALT, Enum.Material.SmoothPlastic, false)
		band.Transparency = G.RoadTransparency
		local line = part(m, "CentreLine", lineSize, g(e, y + 0.06, n), LINE_YELLOW, Enum.Material.SmoothPlastic, false)
		line.Transparency = G.LineTransparency
		table.insert(mapRects, { e = e, n = n, w = if alongE then len else W, h = if alongE then W else len, kind = "Road" })
		nRoads += 1
	end

	-- A levee (Kind "Levee"): a grassy earth bank along a canal, flat top Height above the sea, sloped sides going down
	-- under the water, a breach here and there where the flood broke through (boats get through there).
	local GRASS, BANK = Color3.fromRGB(120, 178, 82), Color3.fromRGB(150, 132, 92)
	local function levee(fixed: number, a: number, b: number, alongE: boolean, entry: any)
		local H = entry.Height or 3
		local step = G.CausewaySpan
		local count = math.max(1, math.floor((b - a) / step + 0.5))
		step = (b - a) / count
		local top, slope, depth = 8, 14, 5
		local tall = H + depth
		for i = 0, count - 1 do
			local t = a + (i + 0.5) * step
			local e, n = if alongE then t else fixed, if alongE then fixed else t
			if i > 0 and i < count - 1 and rng:NextNumber() < (entry.BreachChance or 0.2) then
				continue -- the flood broke through here
			end
			local m = blockAt(e, n)
			local cf = g(e, SEA + H - tall / 2, n)
			if alongE then
				cf *= CFrame.Angles(0, math.rad(90), 0)
			end
			part(m, "LeveeTop", Vector3.new(top, tall, step), cf, GRASS, Enum.Material.Grass, true)
			local footH = math.max(8, (SEA - depth) - ANCHOR_Y)
			part(m, "LeveeSeabedBase", Vector3.new(top + slope * 1.2, footH, step), cf * CFrame.new(0, -(tall / 2 + footH / 2), 0), BANK, Enum.Material.Rock, true)
			for _, side in { -1, 1 } do
				part(m, "LeveeBank", Vector3.new(step, tall, slope), cf * CFrame.new(side * (top / 2 + slope / 2), 0, 0) * CFrame.Angles(0, math.rad(-side * 90), 0), BANK, Enum.Material.Ground, true, Enum.PartType.Wedge)
			end
			nSpans += 1
		end
		local me, mn = if alongE then (a + b) / 2 else fixed, if alongE then fixed else (a + b) / 2
		table.insert(mapRects, { e = me, n = mn, w = if alongE then b - a else top + slope * 2, h = if alongE then top + slope * 2 else b - a, kind = "Levee" })
	end

	local function causeway(fixed: number, a: number, b: number, alongE: boolean, entry: any?)
		if entry and entry.Kind == "Levee" then
			levee(fixed, a, b, alongE, entry)
			return
		end
		local H = if entry and entry.Height then entry.Height else G.CausewayHeight
		local span = G.CausewaySpan
		local cw = W - 4
		local count = math.max(1, math.floor((b - a) / span + 0.5))
		do
			local me, mn = if alongE then (a + b) / 2 else fixed, if alongE then fixed else (a + b) / 2
			table.insert(mapRects, { e = me, n = mn, w = if alongE then b - a else W, h = if alongE then W else b - a, kind = "Causeway" })
		end
		local step = (b - a) / count
		local function at(t: number): (number, number)
			return if alongE then t else fixed, if alongE then fixed else t
		end
		-- The deck frame for a stretch from t0 to t1: Z along the line.
		local function frame(t: number, y: number): CFrame
			local e, n = at(t)
			local cf = g(e, y, n)
			return if alongE then cf * CFrame.Angles(0, math.rad(90), 0) else cf
		end
		for i = 0, count - 1 do
			local t0 = a + i * step
			local e, n = at(t0 + step / 2)
			local m = blockAt(e, n)
			local fallen = i > 0 and i < count - 1 and rng:NextNumber() < G.CausewayFallenChance
			if fallen then
				-- One end broke off its pier: the span lies tilted into the sea (a ramp to climb back up).
				-- tilted from deck height down into the sea, whatever the road's height (a tall flyover's span never hangs in the air)
				local tilt = math.asin(math.clamp((H + 1) / step, 0, 0.9))
				part(m, "FallenSpan", Vector3.new(cw, 1.4, step), frame(t0 + step / 2, SEA + (H - 1) / 2) * CFrame.Angles(if rng:NextNumber() < 0.5 then tilt else -tilt, 0, 0), CONCRETE, Enum.Material.Concrete, true)
			else
				local deck = frame(t0 + step / 2, SEA + H)
				part(m, "Deck", Vector3.new(cw, 1.4, step), deck, CONCRETE, Enum.Material.Concrete, true)
				part(m, "CentreLine", Vector3.new(0.9, 0.1, step), deck * CFrame.new(0, 0.75, 0), LINE_YELLOW, Enum.Material.SmoothPlastic, false)
				for _, side in { -1, 1 } do
					part(m, "Rail", Vector3.new(0.8, 2.2, step), deck * CFrame.new(side * (cw / 2 - 0.4), 1.8, 0), CONCRETE, Enum.Material.Concrete, true)
				end
			end
			-- Thickened concrete piers extending solidly all the way down into the seabed (-46), never floating!
			local seabedDrop = (Config.LOOK_WATER_DEPTH or 40) + 10
			local pierH = H + seabedDrop
			for _, side in { -1, 1 } do
				local col = frame(t0, SEA + H - pierH * 0.5 - 0.5) * CFrame.new(side * (cw / 2 - 3), 0, 0) * CFrame.Angles(0, 0, math.rad(90))
				part(m, "Pier", Vector3.new(pierH, 4.2, 4.2), col, CONCRETE, Enum.Material.Concrete, true, Enum.PartType.Cylinder)
			end
			nSpans += 1
		end
		-- Ramps down into the water at both ends, so you can swim up onto it.
		for _, endT in { a, b } do
			local dir = if endT == a then -1 else 1
			local rl = math.max(18, H * 2.6) -- a tall overpass gets a longer, gentler ramp
			local e, n = at(endT + dir * rl / 2)
			local ramp = frame(endT + dir * rl / 2, SEA + H / 2 - 0.7) * CFrame.Angles(0, if dir > 0 then math.rad(180) else 0, 0)
			part(blockAt(e, n), "Ramp", Vector3.new(cw, H + 1.4, rl), ramp, CONCRETE, Enum.Material.Concrete, true, Enum.PartType.Wedge)
		end
	end

	local function causewayOn(name: string, t: number): any
		for _, c in G.Causeways do
			if c.Line == name and t >= c.From and t <= c.To then
				return c
			end
		end
		return false
	end

	-- Walk one line from a to b in small steps; call `emit` for each clear stretch (of one kind: road or causeway).
	local function runs(name: string, fixed: number, a: number, b: number, alongE: boolean)
		local STEP = 6
		local startT: number? = nil
		local startKind: any = false
		local t = a
		while true do
			local done = t > b
			local e, n = if alongE then t else fixed, if alongE then fixed else t
			local kind = causewayOn(name, t)
			local ok = not done and clear(Vector2.new(e, n), W / 2 + (if kind then 4 else 0))
			if startT and (not ok or kind ~= startKind) then
				local endT = t - STEP
				if endT - startT >= 12 then
					if startKind then
						causeway(fixed, startT, endT, alongE, startKind)
					else
						road(fixed, startT, endT, alongE)
					end
				end
				startT = nil
			end
			if ok and not startT then
				startT, startKind = t, kind
			end
			if done then
				break
			end
			t += STEP
		end
	end

	local avenues, streets = G.Avenues, G.Streets
	local function aE(i: number): number
		return G.AvenueStart + (i - 1) * S
	end
	local function sN(j: number): number
		return G.StreetStart + (j - 1) * S
	end
	local eMin, eMax = aE(1), aE(#avenues)
	local nMin, nMax = sN(1), sN(#streets)

	-- ====================================================================================================
	-- ORGANIC FLOODED COASTAL TOWN (Sunny Bay Harbor quality: textured architecture + real 3D PBR meshes)
	-- ====================================================================================================
	local TOWN = (Config :: any).COASTAL_TOWN
	local ALGAE = Color3.fromRGB(58, 76, 52)
	local KELP = Color3.fromRGB(46, 98, 56)
	local RUST = Color3.fromRGB(128, 72, 46)
	local SIDEWALK = Color3.fromRGB(174, 168, 156)
	local BARNACLE = Color3.fromRGB(116, 118, 108)
	local TIMBER = Color3.fromRGB(84, 58, 38)
	local PLANK_WARM = Color3.fromRGB(154, 114, 76)
	local IRON = Color3.fromRGB(48, 52, 58)
	local TRIM_CREAM = Color3.fromRGB(242, 236, 222)
	local LANTERN_GLOW = Color3.fromRGB(255, 212, 132)
	local dressFolder = ReplicatedStorage:FindFirstChild("DressPbr")
	local dressDefs = (Config :: any).BUILDING_DRESS and (Config :: any).BUILDING_DRESS.Meshes or {}

	-- Clones a real 3D Blender PBR mesh (ReplicatedStorage.DressPbr or G.JunkMeshes) at full proportional scale.
	local function placeRealMesh(m: Model, kind: string, cf: CFrame, scaleMul: number?, collide: boolean?): boolean
		local mul = scaleMul or 1
		local pbr = dressFolder and dressFolder:FindFirstChild(kind)
		if pbr and pbr:IsA("MeshPart") then
			local c = pbr:Clone()
			c.Name = kind
			local def = dressDefs[kind]
			if def and typeof(def.Size) == "Vector3" then
				c.Size = def.Size * mul
			else
				c.Size = c.Size * mul
			end
			c.CFrame = cf
			c.Anchored = true
			c.CanCollide = collide == true
			c.CanTouch = false
			c.CanQuery = collide == true
			c.Parent = m
			return true
		end
		local jm = junkTemplates[kind]
		if jm then
			local c = jm:Clone()
			c.Name = kind
			local k = (if kind == "Crate" then 4.6 else 4.0) * mul / math.max(c.MeshSize.X, 0.1)
			c.Size = c.MeshSize * k
			c.CFrame = cf
			c.Anchored = true
			c.CanCollide = collide == true
			c.CanTouch = false
			c.CanQuery = collide == true
			c.Parent = m
			return true
		end
		return false
	end

	-- Sunken heavy seafloor object helper (real 3D crates/tires + multi-part rusted cars & fallen signs)
	local function sunkenProp(m: Model, e: number, n: number, kind: string)
		local yaw = rng:NextNumber(0, math.pi * 2)
		local tilt = CFrame.Angles(math.rad(rng:NextNumber(-14, 14)), yaw, math.rad(rng:NextNumber(-14, 14)))
		local hit = raycastSolidTerrain(e, n)
		local propY = if hit then hit.Position.Y else FLOOR_Y
		local cf = g(e, propY, n) * tilt
		if kind == "Car" then
			local carCols = { Color3.fromRGB(126, 58, 54), Color3.fromRGB(58, 86, 114), Color3.fromRGB(142, 126, 78), Color3.fromRGB(84, 96, 86) }
			local col = carCols[rng:NextInteger(1, #carCols)]
			part(m, "SunkenCarBody", Vector3.new(7.8, 2.5, 16.2), cf * CFrame.new(0, 1.8, 0), col, Enum.Material.CorrodedMetal, true)
			part(m, "SunkenCarCabin", Vector3.new(6.8, 2.2, 8.0), cf * CFrame.new(0, 3.9, 0.8), col:Lerp(ALGAE, 0.3), Enum.Material.CorrodedMetal, true)
			part(m, "Windshield", Vector3.new(6.2, 1.7, 0.3), cf * CFrame.new(0, 3.8, -3.2) * CFrame.Angles(math.rad(-26), 0, 0), GLASS, Enum.Material.Glass, false)
			for _, sx in { -3.8, 3.8 } do
				for _, sz in { -4.8, 4.8 } do
					part(m, "Wheel", Vector3.new(1.2, 2.6, 2.6), cf * CFrame.new(sx, 1.3, sz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(32, 34, 38), Enum.Material.Rubber, false, Enum.PartType.Cylinder)
				end
			end
		elseif kind == "SteelCrate" then
			if not placeRealMesh(m, "Crate", cf * CFrame.new(0, 2.6, 0), 1.45, true) then
				part(m, "SunkenSteelCrate", Vector3.new(8, 6.5, 14), cf * CFrame.new(0, 3.2, 0), RUST, Enum.Material.DiamondPlate, true)
			end
			placeRealMesh(m, "Tyre", cf * CFrame.new(4.2, 1.2, 2.5) * CFrame.Angles(math.rad(82), 0, 0), 1.15, false)
		elseif kind == "Rubble" then
			part(m, "ConcreteRubble", Vector3.new(rng:NextNumber(6, 11), rng:NextNumber(2.6, 4.8), rng:NextNumber(6, 11)), cf * CFrame.new(0, 1.6, 0), CONCRETE:Lerp(ALGAE, 0.25), Enum.Material.Concrete, true)
			placeRealMesh(m, "Tyre", cf * CFrame.new(-3.2, 1.4, 2.0) * CFrame.Angles(math.rad(75), 0, 0), 1.1, false)
		else -- FallenSign
			part(m, "FallenPole", Vector3.new(0.65, 15, 0.65), cf * CFrame.new(0, 0.8, 0) * CFrame.Angles(math.rad(82), 0, 0), POLE, Enum.Material.CorrodedMetal, false)
			part(m, "FallenPlate", Vector3.new(7.2, 2.2, 0.3), cf * CFrame.new(0, 1.2, -5.8) * CFrame.Angles(math.rad(76), 0, 0), SIGN_GREEN:Lerp(ALGAE, 0.3), Enum.Material.CorrodedMetal, false)
		end
		-- Swaying seafloor kelp beside the sunken ruin
		for k = 1, 2 do
			local kh = rng:NextNumber(5.5, 11.5)
			part(m, "Kelp", Vector3.new(0.85, kh, 0.3), g(e + rng:NextNumber(-5, 5), propY + kh / 2, n + rng:NextNumber(-5, 5)) * CFrame.Angles(math.rad(rng:NextNumber(-10, 10)), rng:NextNumber(0, math.pi), 0), KELP, Enum.Material.Grass, false)
		end
		nJunk += 1
	end

	-- 1. Organic Flooded Boulevards & Broken Highway Overpasses
	local sunkenKinds = { "Car", "SteelCrate", "Rubble", "FallenSign" }
	for _, blvd in (TOWN and TOWN.Boulevards) or {} do
		local pts = blvd.Points :: { Vector2 }
		local bw = blvd.Width or 30
		local isOverpass = blvd.Kind == "Overpass"
		local overH = blvd.Height or 16
		for i = 1, #pts - 1 do
			local p0, p1 = pts[i], pts[i + 1]
			local delta = p1 - p0
			local totalLen = delta.Magnitude
			local dir = delta / math.max(totalLen, 1)
			local perp = Vector2.new(-dir.Y, dir.X)
			local segYaw = math.atan2(-dir.X, dir.Y) -- -Z along dir in town local space
			local rotDeg = -math.deg(math.atan2(dir.Y, dir.X))
			local span = 64
			local count = math.max(1, math.floor(totalLen / span + 0.5))
			local stepLen = totalLen / count

			for sIdx = 0, count - 1 do
				local midPt = p0 + dir * ((sIdx + 0.5) * stepLen)
				if not clear(midPt, bw * 0.45) then
					continue
				end
				local m = blockAt(midPt.X, midPt.Y)
				local segCF = g(midPt.X, SEA, midPt.Y) * CFrame.Angles(0, segYaw, 0)

				if isOverpass then
					local fallen = sIdx > 0 and sIdx < count - 1 and (sIdx % 4 == 2)
					if fallen then
						-- Broken highway deck tilted down into the sea (climbable ramp) + sunken rubble below
						local tilt = math.asin(math.clamp((overH + 2) / stepLen, 0, 0.7))
						part(m, "FallenOverpass", Vector3.new(bw, 1.8, stepLen), segCF * CFrame.new(0, (overH - 2) / 2, 0) * CFrame.Angles(tilt, 0, 0), CONCRETE, Enum.Material.Concrete, true)
						sunkenProp(m, midPt.X + perp.X * 14, midPt.Y + perp.Y * 14, "Rubble")
					else
						local deckCF = segCF * CFrame.new(0, overH, 0)
						part(m, "OverpassDeck", Vector3.new(bw, 1.8, stepLen + 0.5), deckCF, ASPHALT, Enum.Material.Asphalt, true)
						part(m, "OverpassLine", Vector3.new(1.0, 0.14, stepLen * 0.62), deckCF * CFrame.new(0, 0.96, 0), LINE_YELLOW, Enum.Material.Concrete, false)
						for _, side in { -1, 1 } do
							part(m, "Barrier", Vector3.new(1.1, 2.6, stepLen + 0.5), deckCF * CFrame.new(side * (bw / 2 - 0.55), 2.0, 0), CONCRETE, Enum.Material.Concrete, true)
							-- Wide-spaced cylindrical piers extending solidly to the -46 seabed, leaving open sailing channel underneath
							local seabedDrop = (Config.LOOK_WATER_DEPTH or 40) + 10
							local pierH = overH + seabedDrop
							local pierCF = segCF * CFrame.new(side * (bw / 2 - 3.2), overH / 2 - seabedDrop / 2, -stepLen / 2) * CFrame.Angles(0, 0, math.rad(90))
							part(m, "Pier", Vector3.new(pierH, 3.8, 3.8), pierCF, CONCRETE, Enum.Material.Concrete, true, Enum.PartType.Cylinder)
							part(m, "PierAlgae", Vector3.new(4.2, 4.0, 4.0), segCF * CFrame.new(side * (bw / 2 - 3.2), 0.2, -stepLen / 2) * CFrame.Angles(0, 0, math.rad(90)), ALGAE, Enum.Material.Grass, false, Enum.PartType.Cylinder)
						end
					end
					table.insert(mapRects, { e = midPt.X, n = midPt.Y, w = stepLen, h = bw, kind = "Causeway", rot = rotDeg })
					nSpans += 1
				else
					-- Solid weathered flooded asphalt street (rests just under shallow flood line, zero floating tape!)
					local roadCF = segCF * CFrame.new(0, -1.8, 0)
					part(m, "Asphalt", Vector3.new(bw, 1.4, stepLen + 1.5), roadCF, ASPHALT, Enum.Material.Asphalt, true)
					-- Faded dashed yellow center lane lines
					for dIdx = -1, 1 do
						part(m, "LaneDash", Vector3.new(0.85, 0.12, stepLen * 0.22), roadCF * CFrame.new(0, 0.74, dIdx * stepLen * 0.32), LINE_YELLOW, Enum.Material.Concrete, false)
					end
					-- Concrete curbs & weathered sidewalks along both sides
					for _, side in { -1, 1 } do
						part(m, "Curb", Vector3.new(1.6, 1.9, stepLen + 1.5), roadCF * CFrame.new(side * (bw / 2 + 0.8), 0.35, 0), CONCRETE, Enum.Material.Concrete, true)
						part(m, "Sidewalk", Vector3.new(5.5, 1.5, stepLen + 1.5), roadCF * CFrame.new(side * (bw / 2 + 4.3), 0.25, 0), SIDEWALK, Enum.Material.Concrete, true)
					end
					-- Crosswalk stripes at boulevard junctions
					if sIdx == 0 then
						for cx = -bw * 0.36, bw * 0.36, 4.2 do
							part(m, "Crosswalk", Vector3.new(2.0, 0.12, 8.0), roadCF * CFrame.new(cx, 0.75, -stepLen * 0.42), Color3.fromRGB(224, 224, 218), Enum.Material.Concrete, false)
						end
					end
					-- Tilted coastal streetlamps & palms lining the boulevard
					if sIdx % 2 == 0 then
						local side = if (sIdx + i) % 2 == 0 then 1 else -1
						local lp = midPt + perp * (side * (bw / 2 + 4.5))
						if clear(lp, 4) then
							lamp(lp.X, lp.Y, -perp.X * side, -perp.Y * side)
						end
					end
					local palmPt = midPt + perp * ((if sIdx % 2 == 0 then -1 else 1) * (bw / 2 + 8.5))
					if clear(palmPt, 6) then
						palm(palmPt.X, palmPt.Y)
					end
					-- Sunken heavy objects resting on the ocean floor along the flooded street
					if sIdx % 3 == 1 then
						local sp = midPt + perp * (rng:NextNumber(-bw * 0.55, bw * 0.55))
						sunkenProp(m, sp.X, sp.Y, sunkenKinds[rng:NextInteger(1, #sunkenKinds)])
					end
					table.insert(mapRects, { e = midPt.X, n = midPt.Y, w = stepLen, h = bw, kind = "Road", rot = rotDeg })
					nRoads += 1
				end
			end

			-- Weathered harbor-framed street sign at boulevard waypoint
			if not isOverpass and clear(p0, 8) then
				local sp = p0 + perp * (bw / 2 + 4)
				local m = blockAt(sp.X, sp.Y)
				local root = g(sp.X, SEA, sp.Y) * CFrame.Angles(math.rad(rng:NextNumber(-6, 6)), segYaw, math.rad(rng:NextNumber(-6, 6)))
				local seabedDrop = (Config.LOOK_WATER_DEPTH or 40) + 10
				local signPoleH = 11 + seabedDrop
				part(m, "SignPole", Vector3.new(0.8, signPoleH, 0.8), root * CFrame.new(0, 11 - signPoleH / 2, 0), TIMBER, Enum.Material.Wood, false)
				part(m, "SignFrame", Vector3.new(11.6, 2.4, 0.45), root * CFrame.new(0, 9.6, 0), TIMBER, Enum.Material.Wood, false)
				local b1 = part(m, "SignBlade", Vector3.new(10.8, 1.8, 0.52), root * CFrame.new(0, 9.6, 0), SIGN_GREEN, Enum.Material.WoodPlanks, false)
				label(b1, blvd.Name)
				nSigns += 1
			end
		end
	end
	task.wait()

	-- 2. 14 Large, Cohesive, Harbor-Quality Enterable & Lootable Coastal Houses & Shops
	local roofColors = {
		Villa = Color3.fromRGB(162, 82, 64), -- weathered terracotta coastal shingle
		Diner = Color3.fromRGB(72, 82, 92), -- dark coastal slate
		Shop = Color3.fromRGB(88, 102, 114),
		BaitShop = Color3.fromRGB(76, 98, 94), -- weathered sea-tin
		GasStation = Color3.fromRGB(108, 112, 116),
	}
	local awningColors = {
		Villa = Color3.fromRGB(52, 148, 152),
		Diner = Color3.fromRGB(204, 64, 58),
		Shop = Color3.fromRGB(58, 124, 176),
		BaitShop = Color3.fromRGB(48, 134, 118),
		GasStation = Color3.fromRGB(224, 162, 48),
	}
	local function coastalWall(m: Model, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, variant: string?): Part
		local p = part(m, name, size, cf, col, mat, true)
		if variant then
			p.MaterialVariant = variant
		end
		return p
	end

	for idx, h in (TOWN and TOWN.Houses) or {} do
		local hp = Vector2.new(h.E, h.N)
		if not clear(hp, math.max(h.W, h.D) * 0.35) then
			continue
		end
		local m = blockAt(h.E, h.N)
		local yaw = math.rad(h.Yaw or 0)
		local W0, D0, H0 = h.W, h.D, h.H
		-- 3-tier tsunami devastation mix: 0 = Intact weathered, 1 = Partially broken/tilted, 2 = Heavily wrecked
		local stormState = idx % 3
		local surgeTilt = if stormState == 2
			then CFrame.Angles(math.rad((idx % 2 - 0.5) * 14), 0, math.rad(((idx + 1) % 2 - 0.5) * 16))
			elseif stormState == 1 then CFrame.Angles(math.rad((idx % 2 - 0.5) * 6), 0, math.rad(4.5))
			else CFrame.identity
		local sinkY = if stormState == 2 then -1.6 elseif stormState == 1 then -0.5 else 0
		local cf = g(h.E, SEA + sinkY, h.N) * CFrame.Angles(0, yaw, 0) * surgeTilt
		local isWood = h.Kind == "BaitShop" or h.Kind == "Villa"
		local wallMat = if h.Kind == "BaitShop" then Enum.Material.WoodPlanks else Enum.Material.Plaster
		local wallVariant: string? = if isWood then "BD_WhiteSiding" else "BD_WhiteStucco"
		local wallCol: Color3 = h.Color:Lerp(ALGAE, if stormState == 2 then 0.34 elseif stormState == 1 then 0.22 else 0.12)
		local roofCol: Color3 = (roofColors[h.Kind] or Color3.fromRGB(112, 94, 82)):Lerp(ALGAE, if stormState == 2 then 0.32 else 0.14)
		local awningCol: Color3 = awningColors[h.Kind] or Color3.fromRGB(64, 146, 162)
		local floorY = 1.8 -- dry/walkable plank floor just above the flood line
		local wallThick = 1.5
		local doorW, doorH = 10.0, 11.0

		-- Deeply submerged lower walls & foundation extending ALL the way down to the -46 seabed
		-- so houses are genuinely flooded for 1+ year, never floating on top of the water!
		local subDepth = (Config.LOOK_WATER_DEPTH or 40) + 8
		local subBody = coastalWall(m, "SubmergedLowerStory", Vector3.new(W0 + 0.8, subDepth, D0 + 0.8), cf * CFrame.new(0, -subDepth / 2 + 1.0, 0), wallCol:Lerp(ALGAE, 0.42), wallMat, wallVariant)
		local _ = subBody
		part(m, "FoundationFoot", Vector3.new(W0 + 3.2, 4.0, D0 + 3.2), cf * CFrame.new(0, -subDepth + 1.0, 0), CONCRETE:Lerp(ALGAE, 0.45), Enum.Material.Concrete, true)
		part(m, "WaterlineAlgae", Vector3.new(W0 + 1.6, 3.6, D0 + 1.6), cf * CFrame.new(0, 0.35, 0), ALGAE, Enum.Material.Grass, false)
		for _, bx in { -W0 * 0.45, 0, W0 * 0.45 } do
			part(m, "Barnacles", Vector3.new(4.4, 2.4, 1.4), cf * CFrame.new(bx, -2.4, -D0 / 2 - 0.5), BARNACLE, Enum.Material.Slate, false)
			part(m, "SeafloorKelp", Vector3.new(1.1, subDepth * 0.55, 0.4), cf * CFrame.new(bx + 2.5, -subDepth * 0.72, -D0 / 2 - 1.2), KELP, Enum.Material.Grass, false)
		end

		-- Walkable interior plank floor + timber front porch on heavy dock pilings + railing + entry ramp
		part(m, "MainFloor", Vector3.new(W0, 1.1, D0), cf * CFrame.new(0, floorY - 0.55, 0), PLANK_WARM, Enum.Material.WoodPlanks, true)
		local porchW, porchD = W0 * 0.72, 10
		part(m, "FrontPorch", Vector3.new(porchW, 0.9, porchD), cf * CFrame.new(0, floorY - 0.6, -D0 / 2 - porchD / 2), PLANK_WARM:Lerp(TIMBER, 0.18), Enum.Material.WoodPlanks, true)
		part(m, "PorchTrim", Vector3.new(porchW + 0.6, 1.2, 0.7), cf * CFrame.new(0, floorY - 0.6, -D0 / 2 - porchD - 0.2), TIMBER, Enum.Material.Wood, false)
		local pilingH = subDepth + 4
		for _, px in { -porchW / 2 + 1.2, -doorW / 2 - 1.5, doorW / 2 + 1.5, porchW / 2 - 1.2 } do
			-- Heavy timber pilings running all the way down into the seabed (Y <= -42) + porch roof columns
			part(m, "PorchPiling", Vector3.new(2.0, pilingH, 2.0), cf * CFrame.new(px, floorY - pilingH / 2, -D0 / 2 - porchD + 1.2), TIMBER, Enum.Material.Wood, true)
			part(m, "PorchColumn", Vector3.new(1.1, 10.5, 1.1), cf * CFrame.new(px, floorY + 5.25, -D0 / 2 - porchD + 1.2), TRIM_CREAM, Enum.Material.Wood, true)
		end
		-- Porch side railings leaving wide central ramp entrance open
		for _, sx in { -1, 1 } do
			local railW = (porchW - doorW - 3) / 2
			if railW > 2 then
				local rx = sx * (doorW / 2 + 1.5 + railW / 2)
				part(m, "PorchRailTop", Vector3.new(railW, 0.45, 0.45), cf * CFrame.new(rx, floorY + 3.2, -D0 / 2 - porchD + 1.2), TIMBER, Enum.Material.Wood, true)
				part(m, "PorchRailMid", Vector3.new(railW, 0.35, 0.35), cf * CFrame.new(rx, floorY + 1.7, -D0 / 2 - porchD + 1.2), PLANK_WARM, Enum.Material.WoodPlanks, false)
			end
		end
		-- Sloped timber porch overhang + striped coastal awning (torn away on completely wrecked buildings)
		if stormState ~= 2 then
			part(m, "PorchCanopy", Vector3.new(porchW + 1.5, 0.65, porchD + 1.6), cf * CFrame.new(0, floorY + 11.1, -D0 / 2 - porchD / 2) * CFrame.Angles(math.rad(-10), 0, 0), awningCol, Enum.Material.Fabric, true)
		else
			-- Scattered tsunami wreckage rafters & splintered boards around demolished structures
			for wi = 1, 3 do
				part(m, "TsunamiRafter", Vector3.new(1.1, 0.55, 11), cf * CFrame.new((wi - 2) * 7, floorY + 0.4, -D0 / 2 - 4 + wi * 2) * CFrame.Angles(0.18 * wi, math.rad(wi * 38), 0.12), TIMBER, Enum.Material.WoodPlanks, true)
			end
		end
		part(m, "EntryRamp", Vector3.new(11.5, 3.6, 10), cf * CFrame.new(0, floorY - 2.3, -D0 / 2 - porchD - 5.0), Color3.fromRGB(132, 98, 66), Enum.Material.WoodPlanks, true, Enum.PartType.Wedge)

		-- Textured coastal walls (BD_WhiteSiding / BD_WhiteStucco) + dark timber corner posts & iron plates
		local sideW = (W0 - doorW) / 2
		coastalWall(m, "FrontWallL", Vector3.new(sideW, H0, wallThick), cf * CFrame.new(-doorW / 2 - sideW / 2, floorY + H0 / 2, -D0 / 2 + wallThick / 2), wallCol, wallMat, wallVariant)
		coastalWall(m, "FrontWallR", Vector3.new(sideW, H0, wallThick), cf * CFrame.new(doorW / 2 + sideW / 2, floorY + H0 / 2, -D0 / 2 + wallThick / 2), wallCol, wallMat, wallVariant)
		coastalWall(m, "DoorHeader", Vector3.new(doorW, math.max(2, H0 - doorH), wallThick), cf * CFrame.new(0, floorY + doorH + math.max(2, H0 - doorH) / 2, -D0 / 2 + wallThick / 2), wallCol, wallMat, wallVariant)
		-- Framed heavy timber doorway jambs & header beam with iron corner brackets
		for _, sx in { -1, 1 } do
			part(m, "DoorJamb", Vector3.new(0.85, doorH + 0.6, wallThick + 0.5), cf * CFrame.new(sx * (doorW / 2 + 0.35), floorY + doorH / 2, -D0 / 2 + wallThick / 2), TIMBER, Enum.Material.Wood, false)
			part(m, "DoorBolt", Vector3.new(1.0, 1.0, wallThick + 0.65), cf * CFrame.new(sx * (doorW / 2 + 0.35), floorY + doorH + 0.2, -D0 / 2 + wallThick / 2), IRON, Enum.Material.Metal, false)
		end
		part(m, "DoorLintel", Vector3.new(doorW + 1.8, 0.9, wallThick + 0.6), cf * CFrame.new(0, floorY + doorH + 0.35, -D0 / 2 + wallThick / 2), TIMBER, Enum.Material.Wood, false)

		-- Back wall (with framed rear window opening) & solid side walls with shuttered windows
		local winW = 10
		local backSideW = (W0 - winW) / 2
		coastalWall(m, "BackWallL", Vector3.new(backSideW, H0, wallThick), cf * CFrame.new(-winW / 2 - backSideW / 2, floorY + H0 / 2, D0 / 2 - wallThick / 2), wallCol, wallMat, wallVariant)
		coastalWall(m, "BackWallR", Vector3.new(backSideW, H0, wallThick), cf * CFrame.new(winW / 2 + backSideW / 2, floorY + H0 / 2, D0 / 2 - wallThick / 2), wallCol, wallMat, wallVariant)
		coastalWall(m, "BackSill", Vector3.new(winW, 3.6, wallThick), cf * CFrame.new(0, floorY + 1.8, D0 / 2 - wallThick / 2), wallCol, wallMat, wallVariant)
		coastalWall(m, "BackHeader", Vector3.new(winW, math.max(2, H0 - 10), wallThick), cf * CFrame.new(0, floorY + 10 + math.max(2, H0 - 10) / 2, D0 / 2 - wallThick / 2), wallCol, wallMat, wallVariant)
		for _, sx in { -1, 1 } do
			coastalWall(m, "SideWall", Vector3.new(wallThick, H0, D0 - wallThick * 2), cf * CFrame.new(sx * (W0 / 2 - wallThick / 2), floorY + H0 / 2, 0), wallCol, wallMat, wallVariant)
			-- True-3D CC0 PBR Displaced CoastalHouseFacade overlay on exterior side walls (falls back to framed Part window)
			local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
			local facadeTpl = assetsFolder and assetsFolder:FindFirstChild("CoastalHouseFacade")
			if facadeTpl and facadeTpl:IsA("Model") then
				local fc = facadeTpl:Clone()
				local _, fSz = fc:GetBoundingBox()
				local fScale = math.clamp((D0 * 0.62) / math.max(fSz.X, 1), 0.9, 2.2)
				fc:ScaleTo(fc:GetScale() * fScale)
				local fBB, fScaledSz = fc:GetBoundingBox()
				local fBottomOff = fc:GetPivot().Position.Y - (fBB.Position.Y - fScaledSz.Y * 0.5)
				for _, d in fc:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanTouch = false
						d.CanQuery = false
						d.CastShadow = false
					end
				end
				fc:PivotTo(cf * CFrame.new(sx * (W0 / 2 + 0.55), floorY + fBottomOff, 0) * CFrame.Angles(0, math.rad(if sx > 0 then -90 else 90), 0))
				fc.Parent = m
			else
				local wx = sx * (W0 / 2 + 0.15)
				part(m, "WindowFrame", Vector3.new(0.45, 5.8, 9.6), cf * CFrame.new(wx, floorY + 7.0, 0), TRIM_CREAM, Enum.Material.Wood, false)
				part(m, "WindowPane", Vector3.new(0.55, 4.8, 8.4), cf * CFrame.new(wx, floorY + 7.0, 0), GLASS, Enum.Material.Glass, false)
				part(m, "WindowMullion", Vector3.new(0.65, 5.0, 0.35), cf * CFrame.new(wx, floorY + 7.0, 0), TRIM_CREAM, Enum.Material.Wood, false)
				for _, sz in { -5.6, 5.6 } do
					part(m, "Shutter", Vector3.new(0.4, 5.6, 1.7), cf * CFrame.new(wx, floorY + 7.0, sz), awningCol:Lerp(TIMBER, 0.28), Enum.Material.WoodPlanks, false)
				end
			end
		end
		-- Four exterior corner timber trim posts + iron corner brackets (Harbor Sign craftsmanship)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(m, "CornerTimber", Vector3.new(1.2, H0 + 0.8, 1.2), cf * CFrame.new(sx * (W0 / 2), floorY + H0 / 2, sz * (D0 / 2)), TRIM_CREAM, Enum.Material.Wood, false)
				part(m, "CornerIron", Vector3.new(1.4, 1.4, 1.4), cf * CFrame.new(sx * (W0 / 2), floorY + H0 - 0.6, sz * (D0 / 2)), IRON, Enum.Material.Metal, false)
			end
		end

		-- Rich room-personality interior: floor covering, warm pendant lamp, partition archway, wall art & themed furnishings
		part(m, "RoomDividerL", Vector3.new(W0 * 0.35, H0 - 1, 1.1), cf * CFrame.new(-W0 * 0.31, floorY + (H0 - 1) / 2, 2), Color3.fromRGB(224, 218, 204), Enum.Material.Plaster, true)
		part(m, "RoomDividerR", Vector3.new(W0 * 0.35, H0 - 1, 1.1), cf * CFrame.new(W0 * 0.31, floorY + (H0 - 1) / 2, 2), Color3.fromRGB(224, 218, 204), Enum.Material.Plaster, true)
		part(m, "InteriorFloor", Vector3.new(W0 - 2.4, 0.35, D0 - 2.4), cf * CFrame.new(0, floorY + 0.65, 0), Color3.fromRGB(162, 124, 84), Enum.Material.WoodPlanks, false)
		-- Hanging warm interior pendant lamp
		part(m, "LampCord", Vector3.new(0.22, 2.8, 0.22), cf * CFrame.new(0, floorY + H0 - 1.4, -D0 * 0.12), IRON, Enum.Material.Metal, false)
		local pShade = part(m, "PendantShade", Vector3.new(2.2, 0.9, 2.2), cf * CFrame.new(0, floorY + H0 - 2.9, -D0 * 0.12), awningCol, Enum.Material.Metal, false, Enum.PartType.Cylinder)
		pShade.CFrame = pShade.CFrame * CFrame.Angles(0, 0, math.rad(90))
		local pBulb = part(m, "PendantBulb", Vector3.new(0.9, 0.9, 0.9), cf * CFrame.new(0, floorY + H0 - 3.3, -D0 * 0.12), Color3.fromRGB(255, 224, 150), Enum.Material.Neon, false, Enum.PartType.Ball)
		local iLight = Instance.new("PointLight")
		iLight.Color = Color3.fromRGB(255, 214, 148)
		iLight.Range = 28
		iLight.Brightness = 1.35
		iLight.Shadows = false
		iLight.Parent = pBulb

		local kind = h.Kind
		local rugCol = if kind == "Villa" then Color3.fromRGB(72, 148, 162)
			elseif kind == "Diner" then Color3.fromRGB(186, 62, 58)
			elseif kind == "Shop" then Color3.fromRGB(214, 164, 78)
			elseif kind == "BaitShop" then Color3.fromRGB(82, 126, 98)
			else Color3.fromRGB(88, 94, 102)
		part(m, "InteriorRug", Vector3.new(W0 * 0.48, 0.16, D0 * 0.34), cf * CFrame.new(0, floorY + 0.92, -D0 * 0.16), rugCol, Enum.Material.Fabric, false)
		-- Framed wall art on divider wall
		part(m, "WallArtFrame", Vector3.new(4.2, 2.8, 0.28), cf * CFrame.new(-W0 * 0.31, floorY + 6.4, 1.35), TIMBER, Enum.Material.Wood, false)
		part(m, "WallArtCanvas", Vector3.new(3.5, 2.1, 0.32), cf * CFrame.new(-W0 * 0.31, floorY + 6.4, 1.32), awningCol:Lerp(TRIM_CREAM, 0.35), Enum.Material.SmoothPlastic, false)

		if kind == "Villa" then
			-- Front living room: coastal sofa + throw pillows, coffee table, TV stand + screen
			part(m, "SofaBase", Vector3.new(8.8, 1.8, 3.6), cf * CFrame.new(-W0 * 0.24, floorY + 1.0, -D0 * 0.14), Color3.fromRGB(228, 222, 206), Enum.Material.Fabric, true)
			part(m, "SofaBack", Vector3.new(8.8, 2.2, 0.9), cf * CFrame.new(-W0 * 0.24, floorY + 2.2, -D0 * 0.14 + 1.35), Color3.fromRGB(218, 210, 192), Enum.Material.Fabric, true)
			for _, px in { -2.8, 2.8 } do
				part(m, "ThrowPillow", Vector3.new(1.5, 1.1, 0.8), cf * CFrame.new(-W0 * 0.24 + px, floorY + 2.2, -D0 * 0.14 + 0.5) * CFrame.Angles(0.2, 0, px * 0.05), awningCol, Enum.Material.Fabric, false)
			end
			part(m, "CoffeeTable", Vector3.new(5.2, 1.5, 2.8), cf * CFrame.new(-W0 * 0.24, floorY + 0.85, -D0 * 0.28), PLANK_WARM, Enum.Material.WoodPlanks, true)
			part(m, "TVStand", Vector3.new(7.2, 2.2, 2.2), cf * CFrame.new(W0 * 0.25, floorY + 1.2, -D0 * 0.18), TIMBER, Enum.Material.Wood, true)
			part(m, "TVScreen", Vector3.new(5.4, 3.1, 0.35), cf * CFrame.new(W0 * 0.25, floorY + 4.1, -D0 * 0.18), Color3.fromRGB(24, 34, 48), Enum.Material.Glass, false)
			-- Back bedroom: bed frame + colored quilt + pillows + nightstand lamp + clothes wardrobe
			part(m, "BedFrame", Vector3.new(6.8, 1.4, 8.6), cf * CFrame.new(-W0 * 0.24, floorY + 0.8, D0 * 0.28), TIMBER, Enum.Material.Wood, true)
			part(m, "BedQuilt", Vector3.new(6.4, 0.8, 6.4), cf * CFrame.new(-W0 * 0.24, floorY + 1.8, D0 * 0.28 - 0.8), awningCol, Enum.Material.Fabric, false)
			for _, px in { -1.6, 1.6 } do
				part(m, "BedPillow", Vector3.new(2.2, 0.65, 1.5), cf * CFrame.new(-W0 * 0.24 + px, floorY + 1.9, D0 * 0.28 + 3.1), TRIM_CREAM, Enum.Material.Fabric, false)
			end
			part(m, "Nightstand", Vector3.new(2.4, 2.2, 2.4), cf * CFrame.new(-W0 * 0.24 + 5.2, floorY + 1.2, D0 * 0.34), PLANK_WARM, Enum.Material.Wood, true)
			part(m, "BedLamp", Vector3.new(1.2, 1.4, 1.2), cf * CFrame.new(-W0 * 0.24 + 5.2, floorY + 2.9, D0 * 0.34), Color3.fromRGB(255, 224, 148), Enum.Material.Neon, false)
			part(m, "ClothesWardrobe", Vector3.new(6.2, 6.8, 2.6), cf * CFrame.new(W0 * 0.24, floorY + 3.5, D0 * 0.32), TIMBER, Enum.Material.WoodPlanks, true)
		elseif kind == "Diner" then
			-- Service counter + stools + register monitor + coffee urn + dining booths + menu board
			part(m, "Counter", Vector3.new(13, 3.4, 3.2), cf * CFrame.new(-W0 * 0.22, floorY + 1.7, -D0 * 0.14), Color3.fromRGB(214, 72, 62), Enum.Material.SmoothPlastic, true)
			part(m, "CounterTop", Vector3.new(13.6, 0.35, 3.7), cf * CFrame.new(-W0 * 0.22, floorY + 3.5, -D0 * 0.14), TRIM_CREAM, Enum.Material.Marble, false)
			for si = -1, 1 do
				part(m, "BarStool", Vector3.new(2.2, 1.8, 1.8), cf * CFrame.new(-W0 * 0.22 + si * 3.8, floorY + 1.1, -D0 * 0.14 - 3.0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(218, 62, 56), Enum.Material.SmoothPlastic, true, Enum.PartType.Cylinder)
			end
			part(m, "RegisterMonitor", Vector3.new(1.8, 1.5, 1.2), cf * CFrame.new(-W0 * 0.22 - 3.5, floorY + 4.4, -D0 * 0.14), Color3.fromRGB(40, 46, 54), Enum.Material.Metal, false)
			part(m, "CoffeeUrn", Vector3.new(1.4, 1.8, 1.4), cf * CFrame.new(-W0 * 0.22 + 3.5, floorY + 4.5, -D0 * 0.14), Color3.fromRGB(196, 202, 210), Enum.Material.Metal, false, Enum.PartType.Cylinder)
			part(m, "DinerTable", Vector3.new(6.4, 2.8, 3.8), cf * CFrame.new(W0 * 0.24, floorY + 1.4, -D0 * 0.16), TRIM_CREAM, Enum.Material.Marble, true)
			for _, bz in { -2.8, 2.8 } do
				part(m, "BoothBench", Vector3.new(6.4, 2.6, 1.8), cf * CFrame.new(W0 * 0.24, floorY + 1.4, -D0 * 0.16 + bz), Color3.fromRGB(58, 168, 178), Enum.Material.Fabric, true)
			end
			part(m, "MenuBoard", Vector3.new(8.5, 3.6, 0.35), cf * CFrame.new(-W0 * 0.24, floorY + 7.2, D0 * 0.34), Color3.fromRGB(28, 36, 32), Enum.Material.Slate, false)
			part(m, "BackShelf", Vector3.new(10.5, 6.2, 2.4), cf * CFrame.new(-W0 * 0.24, floorY + 3.1, D0 * 0.32), TIMBER, Enum.Material.Wood, true)
		elseif kind == "BaitShop" then
			-- Bait tank, tackle shelf, counter + register, cooler chest
			part(m, "Counter", Vector3.new(11.5, 3.4, 3.4), cf * CFrame.new(-W0 * 0.24, floorY + 1.7, -D0 * 0.16), TIMBER, Enum.Material.WoodPlanks, true)
			part(m, "CounterTop", Vector3.new(12.0, 0.35, 3.8), cf * CFrame.new(-W0 * 0.24, floorY + 3.5, -D0 * 0.16), PLANK_WARM, Enum.Material.Wood, false)
			part(m, "BaitTank", Vector3.new(6.8, 3.4, 4.2), cf * CFrame.new(W0 * 0.24, floorY + 1.7, -D0 * 0.16), Color3.fromRGB(58, 158, 178), Enum.Material.Glass, true)
			part(m, "CoolerChest", Vector3.new(4.2, 2.2, 2.6), cf * CFrame.new(W0 * 0.24, floorY + 1.2, D0 * 0.24), Color3.fromRGB(52, 134, 208), Enum.Material.SmoothPlastic, true)
			part(m, "TackleRack", Vector3.new(10.2, 6.8, 2.2), cf * CFrame.new(-W0 * 0.25, floorY + 3.4, D0 * 0.32), TIMBER, Enum.Material.Wood, true)
		else
			-- Shop / GasStation: checkout counter + monitor, display table with colorful goods, supply shelves
			part(m, "Counter", Vector3.new(12, 3.4, 3.4), cf * CFrame.new(-W0 * 0.24, floorY + 1.7, -D0 * 0.16), TIMBER, Enum.Material.WoodPlanks, true)
			part(m, "CounterTop", Vector3.new(12.6, 0.35, 3.9), cf * CFrame.new(-W0 * 0.24, floorY + 3.5, -D0 * 0.16), TRIM_CREAM, Enum.Material.Marble, false)
			part(m, "PosMonitor", Vector3.new(1.8, 1.5, 1.0), cf * CFrame.new(-W0 * 0.24, floorY + 4.4, -D0 * 0.16), Color3.fromRGB(36, 42, 52), Enum.Material.Metal, false)
			part(m, "DisplayTable", Vector3.new(7.5, 2.6, 4.4), cf * CFrame.new(W0 * 0.24, floorY + 1.3, -D0 * 0.14), PLANK_WARM, Enum.Material.WoodPlanks, true)
			for ci = -1, 1 do
				local itemCol = if ci == -1 then Color3.fromRGB(224, 86, 72) elseif ci == 0 then Color3.fromRGB(76, 178, 214) else Color3.fromRGB(238, 194, 78)
				part(m, "ShelfGoods", Vector3.new(1.6, 1.4, 1.6), cf * CFrame.new(W0 * 0.24 + ci * 2.2, floorY + 3.3, -D0 * 0.14), itemCol, Enum.Material.SmoothPlastic, false)
			end
			part(m, "BackShelf", Vector3.new(10.5, 6.8, 2.5), cf * CFrame.new(-W0 * 0.25, floorY + 3.4, D0 * 0.32), TIMBER, Enum.Material.Wood, true)
		end
		if not placeRealMesh(m, "Crate", cf * CFrame.new(W0 * 0.26, floorY + 2.2, D0 * 0.28) * CFrame.Angles(0, math.rad(14), 0), 0.95, true) then
			part(m, "BackCrate", Vector3.new(4.2, 4.2, 4.2), cf * CFrame.new(W0 * 0.26, floorY + 2.1, D0 * 0.28), Color3.fromRGB(168, 128, 78), Enum.Material.WoodPlanks, true)
		end

		-- Real pitched coastal roof with 1+ year storm/flood decay: partially collapsed sections, exposed broken rafters & fallen debris
		local roofBaseY = floorY + H0
		part(m, "RoofEaves", Vector3.new(W0 + 3.6, 1.1, D0 + 3.6), cf * CFrame.new(0, roofBaseY + 0.55, 0), TRIM_CREAM, Enum.Material.Wood, true)
		if h.Kind == "Villa" or h.Kind == "BaitShop" then
			local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
			local tornRoofTpl = assetsFolder and assetsFolder:FindFirstChild("CoastalTornRoof")
			if tornRoofTpl and tornRoofTpl:IsA("Model") then
				local rc = tornRoofTpl:Clone()
				-- Reset slanted PrimaryPart pivot (RoofFront_L is angled ~50 deg) so the roof sits upright & flush on RoofEaves!
				rc.PrimaryPart = nil
				local minX, maxX, minY, minZ, maxZ = math.huge, -math.huge, math.huge, math.huge, -math.huge
				for _, d in rc:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = true
						d.CanTouch = false
						d.CanQuery = true
						d.CastShadow = false
						local hs = d.Size * 0.5
						local pcf = d.CFrame
						for _, sx in { -1, 1 } do
							for _, sy in { -1, 1 } do
								for _, sz in { -1, 1 } do
									local wp = pcf:PointToWorldSpace(Vector3.new(sx * hs.X, sy * hs.Y, sz * hs.Z))
									if wp.X < minX then minX = wp.X end
									if wp.X > maxX then maxX = wp.X end
									if wp.Y < minY then minY = wp.Y end
									if wp.Z < minZ then minZ = wp.Z end
									if wp.Z > maxZ then maxZ = wp.Z end
								end
							end
						end
					end
				end
				if minX < maxX then
					rc.WorldPivot = CFrame.new((minX + maxX) * 0.5, minY, (minZ + maxZ) * 0.5)
					local rScale = math.clamp((W0 + 4.5) / math.max(maxX - minX, 1), 1.4, 4.2)
					rc:ScaleTo(rc:GetScale() * rScale)
				end
				rc:PivotTo(cf * CFrame.new(0, roofBaseY + 0.9, 0) * CFrame.Angles(0, math.rad(if idx % 2 == 0 then 0 else 180), 0))
				rc.Parent = m
			else
				local pitchH = 9.5
				-- Left slope intact, right slope storm-torn with exposed weathered timber rafters!
				part(m, "RoofSlopeL", Vector3.new(D0 + 3.8, pitchH, (W0 + 4.0) / 2), cf * CFrame.new(-(W0 + 4.0) / 4, roofBaseY + 1.0 + pitchH / 2, 0) * CFrame.Angles(0, math.rad(90), 0), roofCol, Enum.Material.Slate, true, Enum.PartType.Wedge)
				part(m, "RoofSlopeR_Intact", Vector3.new(D0 * 0.58, pitchH, (W0 + 4.0) / 2), cf * CFrame.new((W0 + 4.0) / 4, roofBaseY + 1.0 + pitchH / 2, D0 * 0.22) * CFrame.Angles(0, math.rad(-90), 0), roofCol, Enum.Material.Slate, true, Enum.PartType.Wedge)
				part(m, "RoofRidge", Vector3.new(1.2, 1.0, D0 + 4.2), cf * CFrame.new(0, roofBaseY + 1.0 + pitchH, 0), TRIM_CREAM, Enum.Material.Wood, false)
				for rIdx = 0, 3 do
					local rz = -D0 * 0.42 + rIdx * 4.2
					part(m, "BrokenRafter", Vector3.new((W0 * 0.48), 0.7, 0.8), cf * CFrame.new(W0 * 0.22, roofBaseY + 5.2, rz) * CFrame.Angles(0, 0, math.rad(-26 + rIdx * 3)), TIMBER, Enum.Material.Wood, false)
				end
			end
		else
			if stormState == 2 then
				-- Heavily wrecked tsunami tier: caved roof opening, collapsed tilted roof slab & shattered parapet
				part(m, "RoofDeck", Vector3.new(W0 * 0.56, 1.3, D0 + 2.2), cf * CFrame.new(-W0 * 0.22, roofBaseY + 1.2, 0), roofCol, Enum.Material.Concrete, true)
				part(m, "CollapsedRoofSlab", Vector3.new(W0 * 0.44, 1.1, D0 * 0.65), cf * CFrame.new(W0 * 0.26, roofBaseY - 2.6, 0) * CFrame.Angles(math.rad(14), 0, math.rad(-28)), roofCol:Lerp(TIMBER, 0.2), Enum.Material.Concrete, true)
				part(m, "RoofParapetB", Vector3.new(W0 * 0.72, 2.2, 1.0), cf * CFrame.new(-W0 * 0.14, roofBaseY + 2.4, D0 / 2 + 0.8), TRIM_CREAM, Enum.Material.Concrete, true)
			else
				part(m, "RoofDeck", Vector3.new(W0 + 2.2, 1.3, D0 + 2.2), cf * CFrame.new(0, roofBaseY + 1.2, 0), roofCol, Enum.Material.Concrete, true)
				part(m, "RoofParapetF", Vector3.new(if stormState == 1 then W0 * 0.7 else W0 + 2.8, 2.2, 1.0), cf * CFrame.new(if stormState == 1 then -W0 * 0.12 else 0, roofBaseY + 2.4, -D0 / 2 - 0.8), TRIM_CREAM, Enum.Material.Concrete, true)
				part(m, "RoofParapetB", Vector3.new(W0 + 2.8, 2.2, 1.0), cf * CFrame.new(0, roofBaseY + 2.4, D0 / 2 + 0.8), TRIM_CREAM, Enum.Material.Concrete, true)
			end
			-- Fallen roof scrap / splintered planks & real 3D Blender PBR rooftop AC & Satellite Dish / Water Tank
			part(m, "FallenRoofScrap", Vector3.new(9, 0.4, 5.5), cf * CFrame.new(-W0 * 0.18, floorY + 0.4, -D0 / 2 - 4.2) * CFrame.Angles(math.rad(6), math.rad(19), math.rad(-4)), roofCol:Lerp(TIMBER, 0.3), Enum.Material.CorrodedMetal, false)
			local acCF = cf * CFrame.new(if stormState == 2 then -W0 * 0.2 else W0 * 0.22, roofBaseY + 3.6, D0 * 0.16) * (if stormState >= 1 then CFrame.Angles(0, 0, math.rad(-10 * stormState)) else CFrame.identity)
			if not placeRealMesh(m, "AC", acCF, 1.1, true) then
				part(m, "ACUnit", Vector3.new(5.5, 3.2, 4.2), acCF, AC, Enum.Material.DiamondPlate, true)
			end
			placeRealMesh(m, if idx % 2 == 0 then "Dish" else "Tank", cf * CFrame.new(-W0 * 0.26, roofBaseY + 4.4, D0 * 0.2), 1.0, false)
		end
		-- Splintered storm-wood & fallen roof scrap resting on the front porch
		part(m, "SplinterPlank", Vector3.new(7.5, 0.35, 1.4), cf * CFrame.new(W0 * 0.22, floorY + 0.05, -D0 / 2 - 5.5) * CFrame.Angles(0, math.rad(-28), math.rad(5)), TIMBER, Enum.Material.WoodPlanks, false)

		-- Sunny Bay Harbor-style textured wooden fascia sign with timber border, iron corner bolts & warm lantern
		local signW = math.min(W0 - 6, 28)
		local signCF = cf * CFrame.new(0, floorY + H0 - 1.4, -D0 / 2 - 0.85)
		part(m, "SignBacking", Vector3.new(signW + 1.4, 4.4, 0.7), signCF, TIMBER, Enum.Material.Wood, false)
		local fascia = part(m, "ShopSign", Vector3.new(signW, 3.4, 0.85), signCF, Color3.fromRGB(38, 62, 84), Enum.Material.WoodPlanks, false)
		label(fascia, string.upper(h.Name))
		for _, sx in { -1, 1 } do
			part(m, "SignIron", Vector3.new(0.85, 0.85, 0.95), signCF * CFrame.new(sx * (signW / 2 + 0.35), 1.75, 0), IRON, Enum.Material.Metal, false)
			part(m, "SignIron", Vector3.new(0.85, 0.85, 0.95), signCF * CFrame.new(sx * (signW / 2 + 0.35), -1.75, 0), IRON, Enum.Material.Metal, false)
		end
		-- Warm coastal porch lantern beside the doorway
		local lant = part(m, "PorchLantern", Vector3.new(1.1, 1.6, 1.1), cf * CFrame.new(doorW / 2 + 2.2, floorY + 7.4, -D0 / 2 - 1.2), LANTERN_GLOW, Enum.Material.Neon, false)
		local pl = Instance.new("PointLight")
		pl.Color = LANTERN_GLOW
		pl.Range = 28
		pl.Brightness = 1.4
		pl.Shadows = false
		pl.Parent = lant

		-- Sunken heavy prop outside the house on the seafloor (car / real 3D crate)
		sunkenProp(m, h.E + math.cos(yaw) * (W0 * 0.78), h.N + math.sin(yaw) * (W0 * 0.78), sunkenKinds[rng:NextInteger(1, 3)])

		table.insert(mapRects, { e = h.E, n = h.N, w = W0, h = D0, kind = "Building", color = wallCol, rot = -h.Yaw })
		nBuildings += 1
	end
	task.wait()

	-- 3. Sparse, believable coastal surface drift near landmarks (no 200-piece random junk clutter!)
	local current = Vector2.new(-1, 0)
	local kinds = { "Crate", "Tyre", "Cooler", "Frond" }
	for _, pc in placeCentres do
		local turn = math.rad(rng:NextNumber(-20, 20))
		local dir = Vector2.new(current.X * math.cos(turn) - current.Y * math.sin(turn), current.X * math.sin(turn) + current.Y * math.cos(turn))
		local perp = Vector2.new(-dir.Y, dir.X)
		local start = pc.at + dir * (pc.r + G.PlaceGap + 12)
		for k = 0, 2 do
			local p = start + dir * (k * 42 + rng:NextNumber(0, 14)) + perp * rng:NextNumber(-16, 16)
			if not clear(p, 3) then
				continue
			end
			local m = blockAt(p.X, p.Y)
			local kind = kinds[rng:NextInteger(1, #kinds)]
			local spin = CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-8, 8)))
			if (kind == "Crate" or kind == "Tyre") and placeRealMesh(m, kind, g(p.X, SEA - 0.15, p.Y) * spin * (if kind == "Tyre" then CFrame.Angles(math.rad(90), 0, 0) else CFrame.new()), 0.9, false) then
				-- real 3D coastal crate or tire
			elseif kind == "Cooler" then
				local cf = g(p.X, SEA + 0.2, p.Y) * spin
				part(m, "Cooler", Vector3.new(3.2, 1.9, 2.2), cf, Color3.fromRGB(60, 140, 220), Enum.Material.SmoothPlastic, false)
				part(m, "CoolerLid", Vector3.new(3.3, 0.5, 2.3), cf * CFrame.new(0, 1.15, 0), TRIM_CREAM, Enum.Material.SmoothPlastic, false)
			else
				part(m, "PalmFrond", Vector3.new(2.0, 0.2, 7.0), g(p.X, SEA + 0.05, p.Y) * spin, Color3.fromRGB(86, 162, 68), Enum.Material.Grass, false)
			end
			nJunk += 1
		end
	end

	-- 4. Deterministic CC0 PBR World-Dressing Scatter Pass (ReplicatedStorage.Assets)
	local nDress = 0
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	if assetsFolder then
		local dressSeed = G.Seed + 907 + math.floor(town.X) * 7 + math.floor(town.Z) * 13
		local dressRng = Random.new(dressSeed)

		-- Collect raft start spots (strict >= 115 stud keep-out) and coastal house footprints
		local raftStarts: { Vector2 } = { toLocal(Vector3.new(ox, 0, oz)) }
		for _, rModel in rafts:GetChildren() do
			local rx, rz = rModel:GetAttribute("OriginX"), rModel:GetAttribute("OriginZ")
			if typeof(rx) == "number" and typeof(rz) == "number" then
				table.insert(raftStarts, toLocal(Vector3.new(rx, 0, rz)))
			end
		end
		local houseFootprints: { { at: Vector2, r: number } } = {}
		for _, h in (TOWN and TOWN.Houses) or {} do
			local hr = math.sqrt((h.W * 0.5) ^ 2 + (h.D * 0.5) ^ 2) + 14
			table.insert(houseFootprints, { at = Vector2.new(h.E, h.N), r = hr })
		end
		local placedDress: { { at: Vector2, r: number } } = {}

		local function canPlaceDress(pt: Vector2, pad: number, allowPlaceMargin: boolean?): boolean
			if pt.Magnitude > G.Radius - 40 then
				return false
			end
			for _, rs in raftStarts do
				if (pt - rs).Magnitude < 115 + pad then
					return false
				end
			end
			for _, hf in houseFootprints do
				if (pt - hf.at).Magnitude < hf.r + pad then
					return false
				end
			end
			for _, pd in placedDress do
				if (pt - pd.at).Magnitude < pd.r + pad then
					return false
				end
			end
			if allowPlaceMargin then
				for _, pc in placeCentres do
					if (pt - pc.at).Magnitude < pc.r + 6 + pad then
						return false
					end
				end
				return true
			end
			return clear(pt, pad)
		end

		local function placeAssetModel(template: Instance, e: number, n: number, targetBottomY: number, yaw: number, scale: number, collide: boolean, tiltCF: CFrame?): boolean
			local c = template:Clone()
			c.Name = template.Name
			if scale ~= 1 then
				if c:IsA("Model") then
					c:ScaleTo(c:GetScale() * scale)
				elseif c:IsA("BasePart") then
					c.Size = c.Size * scale
				end
			end
			local orient = CFrame.Angles(0, yaw, 0) * (tiltCF or CFrame.new())
			local targetCF = g(e, targetBottomY, n) * orient
			if c:IsA("Model") then
				for _, d in c:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CastShadow = true
						d.CanCollide = collide
						d.CanTouch = false
						d.CanQuery = collide
					end
				end
				c:PivotTo(targetCF)
				local bbCF, bbSize = c:GetBoundingBox()
				local bottomY = bbCF.Position.Y - bbSize.Y * 0.5
				local dy = targetBottomY - bottomY
				if math.abs(dy) > 0.001 then
					c:PivotTo(c:GetPivot() + Vector3.new(0, dy, 0))
				end
			elseif c:IsA("BasePart") then
				c.Anchored = true
				c.CastShadow = true
				c.CanCollide = collide
				c.CanTouch = false
				c.CanQuery = collide
				c.CFrame = targetCF
				local bottomY = c.Position.Y - c.Size.Y * 0.5
				c.CFrame = c.CFrame + Vector3.new(0, targetBottomY - bottomY, 0)
			else
				c:Destroy()
				return false
			end
			c.Parent = blockAt(e, n)
			nDress += 1
			return true
		end

		-- Gather coastal boulevard edge anchors for road/waterline alignment
		local roadAnchors: { { pt: Vector2, perp: Vector2, yaw: number } } = {}
		for _, blvd in (TOWN and TOWN.Boulevards) or {} do
			if blvd.Kind ~= "Overpass" then
				local pts = blvd.Points :: { Vector2 }
				local bw = blvd.Width or 30
				for i = 1, #pts - 1 do
					local p0, p1 = pts[i], pts[i + 1]
					local delta = p1 - p0
					local len = math.max(delta.Magnitude, 1)
					local dir = delta / len
					local perp = Vector2.new(-dir.Y, dir.X)
					local segYaw = math.atan2(-dir.X, dir.Y)
					for _, frac in { 0.25, 0.55, 0.85 } do
						local basePt = p0 + delta * frac
						for _, side in { -1, 1 } do
							table.insert(roadAnchors, {
								pt = basePt + perp * (side * (bw * 0.5 + 11)),
								perp = perp * side,
								yaw = segYaw,
							})
						end
					end
				end
			end
		end

		-- 4a. CoastalSurvivorHut (6-8 lived-in stilt huts along outer shorelines & shallow sandbars, facing inward)
		local hutTpl = assetsFolder:FindFirstChild("CoastalSurvivorHut")
		if hutTpl then
			local targetHuts = dressRng:NextInteger(6, 8)
			local placed = 0
			for attempt = 1, 140 do
				if placed >= targetHuts then
					break
				end
				local ang = (attempt / targetHuts) * math.pi * 2 + dressRng:NextNumber(-0.45, 0.45)
				local dist = dressRng:NextNumber(560, math.min(1620, G.Radius - 120))
				local pt = Vector2.new(math.cos(ang) * dist, math.sin(ang) * dist)
				if not canPlaceDress(pt, 22, false) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA - 6.0 or hit.Position.Y > SEA + 5.0 then
					continue
				end
				local targetY = hit.Position.Y - 0.5
				-- Face inward toward town water/roads with slight natural jitter
				local inward = -pt
				local yaw = math.atan2(-inward.X, inward.Y) + math.rad(dressRng:NextNumber(-24, 24))
				local scale = dressRng:NextNumber(0.95, 1.12)
				if placeAssetModel(hutTpl, pt.X, pt.Y, targetY, yaw, scale, true, nil) then
					table.insert(placedDress, { at = pt, r = 95 })
					placed += 1
				end
			end
		end

		-- 4b. AnimalDriftwoodDen (6-8 dens on real above-water solid terrain hummocks/sandbars, zero floating)
		local denTpl = assetsFolder:FindFirstChild("AnimalDriftwoodDen")
		if denTpl then
			local targetDens = dressRng:NextInteger(6, 8)
			local placed = 0
			local denCandidates: { Vector2 } = {}
			-- Sample around place/island rims where terrain rises above SEA + 0.5
			for _, pc in placeCentres do
				for k = 1, 10 do
					local a = dressRng:NextNumber(0, math.pi * 2)
					local r = pc.r + dressRng:NextNumber(12, G.PlaceGap + 90)
					table.insert(denCandidates, pc.at + Vector2.new(math.cos(a) * r, math.sin(a) * r))
				end
			end
			-- Also sample broader coastal town blocks & outer sandbars
			for _ = 1, 160 do
				local a = dressRng:NextNumber(0, math.pi * 2)
				local r = dressRng:NextNumber(220, G.Radius - 80)
				table.insert(denCandidates, Vector2.new(math.cos(a) * r, math.sin(a) * r))
			end
			for _, pt in denCandidates do
				if placed >= targetDens then
					break
				end
				if not canPlaceDress(pt, 10, true) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA + 0.5 then
					continue
				end
				local yaw = dressRng:NextNumber(0, math.pi * 2)
				local scale = dressRng:NextNumber(0.9, 1.15)
				if placeAssetModel(denTpl, pt.X, pt.Y, hit.Position.Y - 0.15, yaw, scale, true, nil) then
					table.insert(placedDress, { at = pt, r = 65 })
					placed += 1
				end
			end
		end

		-- 4c. AlgaeRustedSeawall (10-12 rusted algae seawall clusters along coastal road edges, house yards & waterlines)
		local seawallTpl = assetsFolder:FindFirstChild("AlgaeRustedSeawall")
		if seawallTpl then
			local targetWalls = dressRng:NextInteger(10, 12)
			local placed = 0
			local wallCandidates: { { pt: Vector2, yaw: number } } = {}
			for _, ra in roadAnchors do
				table.insert(wallCandidates, {
					pt = ra.pt + ra.perp * dressRng:NextNumber(2, 12),
					yaw = ra.yaw + math.rad(dressRng:NextNumber(-28, 28)),
				})
			end
			for _, h in (TOWN and TOWN.Houses) or {} do
				local hy = math.rad(h.Yaw or 0)
				local side = if dressRng:NextNumber() < 0.5 then 1 else -1
				local offset = Vector2.new(math.cos(hy) * side * (h.W * 0.5 + 18), math.sin(hy) * side * (h.W * 0.5 + 18))
				table.insert(wallCandidates, {
					pt = Vector2.new(h.E, h.N) + offset,
					yaw = hy + math.rad(dressRng:NextNumber(-35, 35)),
				})
			end
			-- Deterministic Fisher-Yates shuffle
			for i = #wallCandidates, 2, -1 do
				local j = dressRng:NextInteger(1, i)
				wallCandidates[i], wallCandidates[j] = wallCandidates[j], wallCandidates[i]
			end
			for _, cand in wallCandidates do
				if placed >= targetWalls then
					break
				end
				if not canPlaceDress(cand.pt, 9, false) then
					continue
				end
				local hit = raycastSolidTerrain(cand.pt.X, cand.pt.Y)
				if not hit or hit.Position.Y < SEA - 2.2 or hit.Position.Y > SEA + 4.0 then
					continue
				end
				local targetY = hit.Position.Y - 0.35
				local scale = dressRng:NextNumber(0.85, 1.25)
				if placeAssetModel(seawallTpl, cand.pt.X, cand.pt.Y, targetY, cand.yaw, scale, true, nil) then
					table.insert(placedDress, { at = cand.pt, r = 42 })
					placed += 1
				end
			end
		end

		-- 4d. Future-ready hook: BrokenCoastalPier (4-6 broken piers along outer coastal waterlines)
		local pierTpl = assetsFolder:FindFirstChild("BrokenCoastalPier")
		if pierTpl then
			local targetPiers = dressRng:NextInteger(4, 6)
			local placed = 0
			for _ = 1, 90 do
				if placed >= targetPiers then
					break
				end
				local ang = dressRng:NextNumber(0, math.pi * 2)
				local dist = dressRng:NextNumber(480, math.min(1560, G.Radius - 100))
				local pt = Vector2.new(math.cos(ang) * dist, math.sin(ang) * dist)
				if not canPlaceDress(pt, 20, false) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA - 6.0 or hit.Position.Y > SEA + 2.0 then
					continue
				end
				local targetY = math.min(hit.Position.Y - 0.4, SEA - 1.8)
				local yaw = math.atan2(-pt.X, pt.Y) + math.rad(dressRng:NextNumber(-30, 30))
				local scale = dressRng:NextNumber(0.9, 1.15)
				if placeAssetModel(pierTpl, pt.X, pt.Y, targetY, yaw, scale, true, nil) then
					table.insert(placedDress, { at = pt, r = 90 })
					placed += 1
				end
			end
		end

		-- 4e. Future-ready hook: RustedMarineClutter (8-12 grounded coastal clutter clusters)
		local clutterTpl = assetsFolder:FindFirstChild("RustedMarineClutter")
		if clutterTpl then
			local targetClutter = dressRng:NextInteger(8, 12)
			local placed = 0
			for _ = 1, 100 do
				if placed >= targetClutter then
					break
				end
				local pt: Vector2
				if #roadAnchors > 0 and placed < 6 then
					local ra = roadAnchors[dressRng:NextInteger(1, #roadAnchors)]
					pt = ra.pt + ra.perp * dressRng:NextNumber(3, 18)
				else
					local ang = dressRng:NextNumber(0, math.pi * 2)
					local dist = dressRng:NextNumber(260, G.Radius - 100)
					pt = Vector2.new(math.cos(ang) * dist, math.sin(ang) * dist)
				end
				if not canPlaceDress(pt, 7, false) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA - 1.5 or hit.Position.Y > SEA + 12.0 then
					continue
				end
				local targetY = hit.Position.Y - 0.2
				local yaw = dressRng:NextNumber(0, math.pi * 2)
				local scale = dressRng:NextNumber(0.85, 1.2)
				if placeAssetModel(clutterTpl, pt.X, pt.Y, targetY, yaw, scale, false, nil) then
					table.insert(placedDress, { at = pt, r = 34 })
					placed += 1
				end
			end
		end

		-- 4f. Future-ready hook: StormCoastalPalm (extra 6-8 storm-bent palms on outer shorelines/sandbars)
		local stormPalmTpl = assetsFolder:FindFirstChild("StormCoastalPalm")
		if stormPalmTpl then
			local targetPalms = dressRng:NextInteger(6, 8)
			local placed = 0
			for _ = 1, 120 do
				if placed >= targetPalms then
					break
				end
				local ang = dressRng:NextNumber(0, math.pi * 2)
				local dist = dressRng:NextNumber(340, G.Radius - 90)
				local pt = Vector2.new(math.cos(ang) * dist, math.sin(ang) * dist)
				if not canPlaceDress(pt, 9, true) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA - 1.5 then
					continue
				end
				local yaw = dressRng:NextNumber(0, math.pi * 2)
				local lean = CFrame.Angles(math.rad(dressRng:NextNumber(-9, 9)), 0, math.rad(dressRng:NextNumber(-9, 9)))
				local scale = dressRng:NextNumber(0.9, 1.2)
				if placeAssetModel(stormPalmTpl, pt.X, pt.Y, hit.Position.Y - 0.5, yaw, scale, true, lean) then
					table.insert(placedDress, { at = pt, r = 45 })
					placed += 1
				end
			end
		end

		-- 4g. CoastalMangroveCluster (6-8 red mangrove clusters on shallow coastal sandbars/shoals)
		local mangroveTpl = assetsFolder:FindFirstChild("CoastalMangroveCluster")
		if mangroveTpl then
			local targetMangroves = dressRng:NextInteger(6, 8)
			local placed = 0
			for _ = 1, 130 do
				if placed >= targetMangroves then
					break
				end
				local ang = dressRng:NextNumber(0, math.pi * 2)
				local dist = dressRng:NextNumber(280, G.Radius - 95)
				local pt = Vector2.new(math.cos(ang) * dist, math.sin(ang) * dist)
				if not canPlaceDress(pt, 10, false) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA - 3.2 or hit.Position.Y > SEA + 1.8 then
					continue
				end
				local yaw = dressRng:NextNumber(0, math.pi * 2)
				local scale = dressRng:NextNumber(0.95, 1.35)
				if placeAssetModel(mangroveTpl, pt.X, pt.Y, hit.Position.Y - 0.6, yaw, scale, true, nil) then
					table.insert(placedDress, { at = pt, r = 52 })
					placed += 1
				end
			end
		end

		-- 4h. RustedHighwaySign (8-10 bent Evacuation Route signs along coastal road shoulders)
		local hwSignTpl = assetsFolder:FindFirstChild("RustedHighwaySign")
		if hwSignTpl then
			local targetSigns = dressRng:NextInteger(8, 10)
			local placed = 0
			for _, ra in roadAnchors do
				if placed >= targetSigns then
					break
				end
				if dressRng:NextNumber() > 0.55 then
					continue
				end
				local side = if dressRng:NextNumber() < 0.5 then 1 else -1
				local pt = ra.pt + ra.perp * (side * dressRng:NextNumber(14, 22))
				if not canPlaceDress(pt, 6, false) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA - 2.0 or hit.Position.Y > SEA + 12.0 then
					continue
				end
				local targetY = hit.Position.Y - 0.25
				local yaw = ra.yaw + math.rad(dressRng:NextNumber(-24, 24))
				local scale = dressRng:NextNumber(0.95, 1.15)
				if placeAssetModel(hwSignTpl, pt.X, pt.Y, targetY, yaw, scale, true, nil) then
					table.insert(placedDress, { at = pt, r = 36 })
					placed += 1
				end
			end
		end

		-- 4i. HalfSunkShrimpBoat (3-4 tilted Gulf Coast shrimp trawler wrecks along outer harbor shoals)
		local shrimpTpl = assetsFolder:FindFirstChild("HalfSunkShrimpBoat")
		if shrimpTpl then
			local targetBoats = dressRng:NextInteger(3, 4)
			local placed = 0
			for _ = 1, 100 do
				if placed >= targetBoats then
					break
				end
				local ang = dressRng:NextNumber(0, math.pi * 2)
				local dist = dressRng:NextNumber(460, math.min(1580, G.Radius - 110))
				local pt = Vector2.new(math.cos(ang) * dist, math.sin(ang) * dist)
				if not canPlaceDress(pt, 22, false) then
					continue
				end
				local hit = raycastSolidTerrain(pt.X, pt.Y)
				if not hit or hit.Position.Y < SEA - 9 or hit.Position.Y > SEA + 1.2 then
					continue
				end
				local targetY = math.min(hit.Position.Y - 0.4, SEA - 0.8)
				local yaw = dressRng:NextNumber(0, math.pi * 2)
				local scale = dressRng:NextNumber(1.15, 1.45)
				if placeAssetModel(shrimpTpl, pt.X, pt.Y, targetY, yaw, scale, true, nil) then
					table.insert(placedDress, { at = pt, r = 110 })
					placed += 1
				end
			end
		end
	end


	-- 4j. Distant Horizon Skyline Silhouettes & Open-Water Landmarks (360-deg coverage around 480-1380 studs, zero bare ocean sightlines)
	do
		local horizonRng = Random.new(G.Seed + 909)
		local anchorBot = SEA - 46
		local towerPalette = {
			Color3.fromRGB(162, 168, 174),
			Color3.fromRGB(142, 152, 162),
			Color3.fromRGB(184, 174, 158),
			Color3.fromRGB(132, 146, 152),
		}
		local function horizonPart(parent: Instance, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
			local p = part(parent, name, size, cf, col, mat, false, shape)
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			return p
		end
		local totalSectors = 28
		for si = 1, totalSectors do
			local placedHorizon = false
			for attempt = 1, 5 do
				local ang = ((si - 0.5) / totalSectors) * math.pi * 2 + horizonRng:NextNumber(-0.08, 0.08)
				local dist = horizonRng:NextNumber(520, 1340) + (attempt - 1) * 55
				local pt = Vector2.new(math.cos(ang) * dist, math.sin(ang) * dist)
				if not clear(pt, 32) then
					continue
				end
				local blk = blockAt(pt.X, pt.Y)
				local yaw = horizonRng:NextNumber(0, math.pi * 2)
				local cf0 = g(pt.X, SEA, pt.Y) * CFrame.Angles(0, yaw, 0)
				local kind = ((si + attempt) % 5) + 1
				if kind == 1 then
					-- Flooded Coastal High-Rise Silhouette
					local w = horizonRng:NextNumber(18, 28)
					local d = horizonRng:NextNumber(16, 24)
					local topH = horizonRng:NextNumber(30, 56)
					local col = towerPalette[(si % #towerPalette) + 1]
					local totalH = topH + 46
					horizonPart(blk, "HorizonTowerCore", Vector3.new(w, totalH, d), cf0 * CFrame.new(0, anchorBot - SEA + totalH * 0.5, 0), col, Enum.Material.Concrete)
					horizonPart(blk, "HorizonTowerGlass", Vector3.new(w + 0.4, topH * 0.78, d * 0.76), cf0 * CFrame.new(0, topH * 0.45, 0), Color3.fromRGB(72, 118, 136), Enum.Material.Glass)
					horizonPart(blk, "HorizonTowerCrown", Vector3.new(w * 0.64, topH * 0.24, d * 0.64), cf0 * CFrame.new(0, topH + topH * 0.1, 0), col, Enum.Material.Concrete)
					horizonPart(blk, "HorizonRadioMast", Vector3.new(0.9, 16, 0.9), cf0 * CFrame.new(0, topH * 1.22 + 8, 0), Color3.fromRGB(196, 76, 68), Enum.Material.Metal, Enum.PartType.Cylinder)
					horizonPart(blk, "HorizonBeacon", Vector3.new(2.0, 2.0, 2.0), cf0 * CFrame.new(0, topH * 1.22 + 16.5, 0), Color3.fromRGB(255, 110, 76), Enum.Material.Neon, Enum.PartType.Ball)
				elseif kind == 2 then
					-- Harbor Crane & Weathered Pier Deck
					local pierH = 49
					horizonPart(blk, "HorizonPierDeck", Vector3.new(22, 2.4, 34), cf0 * CFrame.new(0, 2.5, 0), Color3.fromRGB(124, 118, 108), Enum.Material.Concrete)
					for _, px in { -8, 8 } do
						horizonPart(blk, "HorizonPierPiling", Vector3.new(2.6, pierH, 2.6), cf0 * CFrame.new(px, anchorBot - SEA + pierH * 0.5, 0), Color3.fromRGB(84, 72, 58), Enum.Material.Wood, Enum.PartType.Cylinder)
					end
					horizonPart(blk, "HorizonCraneMast", Vector3.new(3.6, 38, 3.6), cf0 * CFrame.new(0, 22, 0), Color3.fromRGB(204, 124, 46), Enum.Material.Metal)
					horizonPart(blk, "HorizonCraneBoom", Vector3.new(2.6, 2.8, 36), cf0 * CFrame.new(0, 42, -10) * CFrame.Angles(math.rad(16), 0, 0), Color3.fromRGB(218, 138, 52), Enum.Material.Metal)
					horizonPart(blk, "HorizonCraneLight", Vector3.new(2.0, 2.0, 2.0), cf0 * CFrame.new(0, 47, -25), Color3.fromRGB(255, 206, 98), Enum.Material.Neon, Enum.PartType.Ball)
				elseif kind == 3 then
					-- Tilted Billboard Barge
					local bargeH = 50
					horizonPart(blk, "HorizonBargeKeel", Vector3.new(16, bargeH, 28), cf0 * CFrame.new(0, anchorBot - SEA + bargeH * 0.5, 0), Color3.fromRGB(98, 66, 56), Enum.Material.Metal)
					horizonPart(blk, "HorizonBargeHull", Vector3.new(18, 6, 32), cf0 * CFrame.new(0, 1.5, 0) * CFrame.Angles(math.rad(7), 0, math.rad(-9)), Color3.fromRGB(134, 78, 62), Enum.Material.CorrodedMetal)
					horizonPart(blk, "HorizonBillboardPost", Vector3.new(1.6, 18, 1.6), cf0 * CFrame.new(0, 11, 0), Color3.fromRGB(82, 88, 94), Enum.Material.Metal)
					horizonPart(blk, "HorizonBillboardSign", Vector3.new(22, 10, 1.2), cf0 * CFrame.new(0, 18, 0) * CFrame.Angles(0, 0, math.rad(-5)), Color3.fromRGB(232, 188, 76), Enum.Material.SmoothPlastic)
				elseif kind == 4 then
					-- Flooded Watchtower Islet & Palm Sandbar
					local shoalH = 51
					horizonPart(blk, "HorizonSandbar", Vector3.new(38, shoalH, 38), cf0 * CFrame.new(0, anchorBot - SEA + shoalH * 0.5, 0), Color3.fromRGB(218, 198, 146), Enum.Material.Sand, Enum.PartType.Cylinder)
					horizonPart(blk, "HorizonTowerStilts", Vector3.new(10, 16, 10), cf0 * CFrame.new(0, 10, 0), Color3.fromRGB(116, 86, 56), Enum.Material.WoodPlanks)
					horizonPart(blk, "HorizonWatchCab", Vector3.new(12, 8, 12), cf0 * CFrame.new(0, 21, 0), Color3.fromRGB(178, 146, 104), Enum.Material.WoodPlanks)
					horizonPart(blk, "HorizonWatchRoof", Vector3.new(14, 4, 14), cf0 * CFrame.new(0, 27, 0), Color3.fromRGB(64, 128, 142), Enum.Material.Metal)
					horizonPart(blk, "HorizonWatchLight", Vector3.new(2.2, 2.2, 2.2), cf0 * CFrame.new(0, 22, 0), Color3.fromRGB(255, 224, 138), Enum.Material.Neon, Enum.PartType.Ball)
				else
					-- Channel Buoy & Piling Cluster
					local buoyH = 48
					horizonPart(blk, "HorizonBuoyAnchor", Vector3.new(3.5, buoyH, 3.5), cf0 * CFrame.new(0, anchorBot - SEA + buoyH * 0.5, 0), Color3.fromRGB(72, 78, 82), Enum.Material.Metal, Enum.PartType.Cylinder)
					local buoyCol = if si % 2 == 0 then Color3.fromRGB(214, 62, 52) else Color3.fromRGB(54, 168, 96)
					horizonPart(blk, "HorizonBuoyBody", Vector3.new(6.5, 5.5, 6.5), cf0 * CFrame.new(0, 2.2, 0), buoyCol, Enum.Material.Metal, Enum.PartType.Cylinder)
					horizonPart(blk, "HorizonBuoyMast", Vector3.new(2.2, 9.5, 2.2), cf0 * CFrame.new(0, 9.2, 0), buoyCol, Enum.Material.Metal)
					horizonPart(blk, "HorizonBuoyBeacon", Vector3.new(1.8, 1.8, 1.8), cf0 * CFrame.new(0, 14.5, 0), Color3.fromRGB(255, 228, 112), Enum.Material.Neon, Enum.PartType.Ball)
				end
				nDress += 1
				placedHorizon = true
				break
			end
			if not placedHorizon then
				-- Keep deterministic RNG stream balanced
				horizonRng:NextNumber()
			end
		end
	end
	-- Hand the blocks over a few per frame (PlaceLod picks each one up as it lands).
	local count, parts = 0, 0
	for _, m in blocks do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			end
		end
		m.Parent = view
		count += 1
		if count % 8 == 0 then
			task.wait()
		end
	end
	view:SetAttribute("Blocks", count)
	CityData.Set(town, mapRects)
	view:SetAttribute("Parts", parts)
	print(`[CityView] {count} blocks, {parts} parts: {nRoads} road runs, {nSpans} causeway spans, {nLamps} lamps, {nSigns} signs, {nPalms} palms, {nBuildings} buildings, {nJunk} junk, {nDress} dress`)
end

-- Lamp heads glow at night (a few per frame, like RoadsView: no hitch at dusk on phones).
local litNow: boolean? = nil
local lampToken = 0
local function refreshLamps()
	local t = Lighting.ClockTime
	local night = t >= Config.SCENERY_NIGHT_START or t < Config.SCENERY_NIGHT_END
	if night == litNow then
		return
	end
	litNow = night
	lampToken += 1
	local token = lampToken
	task.spawn(function()
		for i, head in table.clone(heads) do
			head.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
			head.Color = if night then LAMP_ON else LAMP_OFF
			if i % Config.NIGHT_LAMPS_PER_FRAME == 0 then
				task.wait()
				if token ~= lampToken then
					return
				end
			end
		end
	end)
end
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(refreshLamps)

local loading = true
task.spawn(function()
	palmTemplate = loadMesh(G.PalmMesh)
	if (Config :: any).TREE_USE.Streets then
		leafyTrees = TreeLook.Get("Palm", 20) ~= nil and TreeLook.Get("Oak", 20) ~= nil
	end
	for kind, look in G.JunkMeshes do
		local m = loadMesh(look)
		if m then
			junkTemplates[kind] = m
		end
	end
	loading = false
end)

local function tryBuild()
	task.spawn(function()
		ReplicatedStorage:WaitForChild("MapTemplates", 30)
		while loading do
			task.wait(0.2)
		end
		if not leafyTrees and (Config :: any).TREE_USE.Streets then -- the leafy trees arrived after the first wait
			leafyTrees = TreeLook.Get("Palm", 0) ~= nil and TreeLook.Get("Oak", 0) ~= nil
		end
		build()
		litNow = nil
		refreshLamps()
	end)
end
player:GetAttributeChangedSignal("CrewLeaderId"):Connect(tryBuild)
rafts.ChildAdded:Connect(tryBuild)
tryBuild()
