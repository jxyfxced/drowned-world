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

	local function lamp(e: number, n: number, faceE: number, faceN: number)
		local m = blockAt(e, n)
		local tilt = CFrame.Angles(math.rad(rng:NextNumber(-6, 6)), 0, math.rad(rng:NextNumber(-6, 6)))
		local yaw = math.atan2(-faceE, faceN) -- arm reaches toward (faceE, faceN), over the road
		local root = g(e, SEA, n) * CFrame.Angles(0, yaw, 0) * tilt
		part(m, "LampPole", Vector3.new(0.8, 18, 0.8), root * CFrame.new(0, 3, 0), POLE, Enum.Material.Metal, true)
		part(m, "LampArm", Vector3.new(0.4, 0.4, 4.4), root * CFrame.new(0, 11.6, -2), POLE, Enum.Material.Metal, false)
		table.insert(heads, part(m, "LampHead", Vector3.new(1.4, 0.6, 2), root * CFrame.new(0, 11.1, -4), LAMP_OFF, Enum.Material.SmoothPlastic, false))
		nLamps += 1
	end

	local function palm(e: number, n: number)
		local m = blockAt(e, n)
		local lean = CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-8, 8)))
		local h = rng:NextNumber(20, 26)
		local U = (Config :: any).TREE_USE
		if leafyTrees then
			-- every OakEvery-th street tree is a Gulf live oak (low and wide), the rest storm-bent palms
			local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local t = if U.OakEvery > 0 and nPalms % U.OakEvery == U.OakEvery - 1
				then TreeLook.Place("Oak", g(e, SEA - 1.5, n) * yaw, rng:NextNumber(17, 20), m, 0)
				else TreeLook.Place("Palm", g(e, SEA - 6, n) * yaw, h * 1.1, m, 0)
			if t then
				t.Name = "StreetTree"
				nPalms += 1
				return
			end
		end
		if palmTemplate then
			local p = palmTemplate:Clone()
			local ms = p.MeshSize
			local k = h / math.max(ms.Y, 0.1)
			p.Size = ms * k
			p.Name = "Palm"
			p.CFrame = g(e, SEA - 6 + h / 2, n) * lean
			p.Parent = m
		else
			local root = g(e, SEA - 6, n) * lean
			part(m, "PalmTrunk", Vector3.new(h, 1.4, 1.4), root * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 110, 70), Enum.Material.Wood, false, Enum.PartType.Cylinder)
			part(m, "PalmTop", Vector3.new(9, 3, 9), root * CFrame.new(0, h, 0), Color3.fromRGB(70, 170, 80), Enum.Material.Grass, false, Enum.PartType.Ball)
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
			-- The pier under the span's start: two round columns at the road's edges, solid, with a wide gap between for
			-- boats and swimmers (a/fixes-7: was one see-through wall the boats sailed through)
			for _, side in { -1, 1 } do
				local col = frame(t0, SEA + H / 2 - 6.7) * CFrame.new(side * (cw / 2 - 3), 0, 0) * CFrame.Angles(0, 0, math.rad(90))
				part(m, "Pier", Vector3.new(H + 12, 3.4, 3.4), col, CONCRETE, Enum.Material.Concrete, true, Enum.PartType.Cylinder)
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

	-- Roads and causeways.
	for i, name in avenues do
		runs(name, aE(i), nMin, nMax, false)
	end
	task.wait()
	for j, name in streets do
		runs(name, sN(j), eMin, eMax, true)
	end
	task.wait()

	-- Lamps and palms along each block side (not on a causeway).
	local sideIndex = 0
	local function dressSide(fixed: number, a: number, b: number, alongE: boolean, name: string)
		sideIndex += 1
		local mid = (a + b) / 2
		if causewayOn(name, mid) then
			return
		end
		local off = W / 2 + 3
		if sideIndex % G.LampEverySegment == 0 then
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local e, n = if alongE then mid else fixed + side * off, if alongE then fixed + side * off else mid
			if clear(Vector2.new(e, n), 4) then
				lamp(e, n, if alongE then 0 else -side, if alongE then -side else 0)
			end
		end
		for k = 1, G.PalmsPerSegment do
			local t = a + (b - a) * (k / (G.PalmsPerSegment + 1)) + rng:NextNumber(-12, 12)
			local side = if k % 2 == 0 then 1 else -1
			local o = off + 4
			local e, n = if alongE then t else fixed + side * o, if alongE then fixed + side * o else t
			if clear(Vector2.new(e, n), 6) then
				palm(e, n)
			end
		end
	end
	for i, name in avenues do
		for j = 1, #streets - 1 do
			dressSide(aE(i), sN(j) + W / 2, sN(j + 1) - W / 2, false, name)
		end
	end
	for j, name in streets do
		for i = 1, #avenues - 1 do
			dressSide(sN(j), aE(i) + W / 2, aE(i + 1) - W / 2, true, name)
		end
	end
	task.wait()

	-- Street signs on a corner of each clear crossing: two green blades, avenue one way, street the other.
	for i, aName in avenues do
		for j, sName in streets do
			local e, n = aE(i) + W / 2 + 3, sN(j) + W / 2 + 3
			if not clear(Vector2.new(aE(i), sN(j)), W / 2) or causewayOn(aName, sN(j)) or causewayOn(sName, aE(i)) then
				continue
			end
			local m = blockAt(e, n)
			local root = g(e, SEA, n)
			part(m, "SignPole", Vector3.new(0.6, 16, 0.6), root * CFrame.new(0, 2, 0), POLE, Enum.Material.Metal, false)
			local b1 = part(m, "SignAvenue", Vector3.new(9, 1.6, 0.2), root * CFrame.new(0, 9.2, 0) * CFrame.Angles(0, math.rad(90), 0), SIGN_GREEN, Enum.Material.SmoothPlastic, false)
			label(b1, aName)
			local b2 = part(m, "SignStreet", Vector3.new(9, 1.6, 0.2), root * CFrame.new(0, 8.0, 0), SIGN_GREEN, Enum.Material.SmoothPlastic, false)
			label(b2, sName)
			nSigns += 1
		end
	end
	task.wait()

	-- Pastel shops and flats on the block corners: flat roof, a white parapet, an AC unit, a window band to the street.
	for i = 1, #avenues - 1 do
		for j = 1, #streets - 1 do
			local corners = { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }
			local want = rng:NextInteger(G.BuildingsPerBlock[1], G.BuildingsPerBlock[2])
			for c = 1, want do
				local pick = table.remove(corners, rng:NextInteger(1, #corners))
				if not pick then
					break
				end
				local w = rng:NextNumber(G.BuildingSize[1], G.BuildingSize[2])
				local d = rng:NextNumber(G.BuildingSize[1], G.BuildingSize[2])
				local inset = W / 2 + 10
				local e = if pick[1] > 0 then aE(i) + inset + w / 2 else aE(i + 1) - inset - w / 2
				local n = if pick[2] > 0 then sN(j) + inset + d / 2 else sN(j + 1) - inset - d / 2
				if not clear(Vector2.new(e, n), G.BuildingGap + math.max(w, d) / 2) then
					continue
				end
				local m = blockAt(e, n)
				local top = rng:NextNumber(G.BuildingTop[1], G.BuildingTop[2])
				local under = 18
				local color = G.Pastels[rng:NextInteger(1, #G.Pastels)]
				-- Not one flat town (boss 2026-12-13 "map not be like flat"): each block sits on its own ground, some
				-- sunk till only the roof shows, some up on a rise (Config.CITY_GRID.Lift); a few buildings lean,
				-- settled into the mud. math.noise, not rng, so the rest of the town's layout is unchanged.
				local L = G.Lift
				local lift = 0
				if L then
					local k = math.noise(i * 0.61 + 0.3, j * 0.61 + 0.7, L.Seed or 7)
					lift = if k < -L.SunkAt then -L.Sunk elseif k > L.HillAt then L.Hill else k * L.Roll
					lift = math.max(lift, -top + 1.5) -- a roof always shows above the water
				end
				local made = {}
				table.insert(made, part(m, "Building", Vector3.new(w, top + under, d), g(e, SEA + lift + (top - under) / 2, n), color, Enum.Material.Plaster, true))
				table.insert(mapRects, { e = e, n = n, w = w, h = d, kind = "Building", color = color })
				table.insert(made, part(m, "Parapet", Vector3.new(w + 1, 1.2, d + 1), g(e, SEA + lift + top + 0.6, n), ROOF, Enum.Material.Concrete, true))
				table.insert(made, part(m, "ACUnit", Vector3.new(4, 2.4, 3), g(e + rng:NextNumber(-w / 4, w / 4), SEA + lift + top + 2.4, n + rng:NextNumber(-d / 4, d / 4)), AC, Enum.Material.DiamondPlate, true))
				if top >= 7 then
					-- Windows on the avenue side (toward the nearer avenue), just above the water.
					local fe = if pick[1] > 0 then -1 else 1
					table.insert(made, part(m, "Windows", Vector3.new(0.4, 2.2, d * 0.75), g(e + fe * (w / 2 + 0.1), SEA + lift + math.min(top - 2.5, 4), n), GLASS, Enum.Material.Glass, false))
				end
				if L and (math.noise(e * 0.013, n * 0.013, 3.3) + 1) / 2 < L.LeanShare then
					-- tipped over on its sunk side, turning round its foot at the old ground
					local foot = g(e, SEA - under, n)
					local tilt = CFrame.Angles(math.rad(L.LeanDeg) * (if pick[1] > 0 then 1 else -1), 0, math.rad(L.LeanDeg * 0.5) * (if pick[2] > 0 then 1 else -1))
					for _, p in made do
						p.CFrame = foot * tilt * foot:Inverse() * p.CFrame
					end
				end
				nBuildings += 1
			end
		end
	end
	task.wait()

	-- Junk trails: from each place, junk drifts away with the current (Places.EAST points against it).
	local current = Vector2.new(-1, 0) -- in grid coordinates: west, with the debris current
	local kinds = { "Crate", "Tyre", "Ball", "Cooler", "Frond", "Frond" }
	local BALLS = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(80, 160, 255), Color3.fromRGB(255, 220, 70), Color3.fromRGB(255, 255, 255) }
	for _, pc in placeCentres do
		local turn = math.rad(rng:NextNumber(-25, 25))
		local dir = Vector2.new(current.X * math.cos(turn) - current.Y * math.sin(turn), current.X * math.sin(turn) + current.Y * math.cos(turn))
		local perp = Vector2.new(-dir.Y, dir.X)
		local start = pc.at + dir * (pc.r + G.PlaceGap + 8)
		local phase = rng:NextNumber(0, math.pi * 2)
		local t = 0
		while t < G.TrailLength do
			local p = start + dir * t + perp * (math.sin(t / 70 + phase) * G.TrailWobble + rng:NextNumber(-5, 5))
			t += G.TrailEvery * rng:NextNumber(0.7, 1.3)
			if not clear(p, 2) then
				continue
			end
			local m = blockAt(p.X, p.Y)
			local kind = kinds[rng:NextInteger(1, #kinds)]
			local spin = CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-12, 12)))
			local mesh = junkTemplates[kind]
			if mesh then
				local j = mesh:Clone()
				j.Name = kind
				local k = (if kind == "Crate" then 3 else 3.2) / math.max(j.MeshSize.X, 0.1)
				j.Size = j.MeshSize * k
				j.CFrame = g(p.X, SEA - 0.2, p.Y) * spin * (if kind == "Tyre" then CFrame.Angles(math.rad(90), 0, 0) else CFrame.new())
				j.Parent = m
			elseif kind == "Ball" then
				part(m, "BeachBall", Vector3.new(2.4, 2.4, 2.4), g(p.X, SEA + 0.5, p.Y), BALLS[rng:NextInteger(1, #BALLS)], Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)
			elseif kind == "Cooler" then
				local cf = g(p.X, SEA + 0.2, p.Y) * spin
				part(m, "Cooler", Vector3.new(3, 1.8, 2), cf, Color3.fromRGB(60, 140, 220), Enum.Material.SmoothPlastic, false)
				part(m, "CoolerLid", Vector3.new(3.1, 0.5, 2.1), cf * CFrame.new(0, 1.1, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false)
			elseif kind == "Frond" then
				part(m, "PalmFrond", Vector3.new(1.8, 0.2, 6.5), g(p.X, SEA + 0.05, p.Y) * spin, Color3.fromRGB(90, 170, 70), Enum.Material.Grass, false)
			else
				part(m, kind, Vector3.new(3, 3, 3), g(p.X, SEA, p.Y) * spin, Color3.fromRGB(170, 120, 70), Enum.Material.WoodPlanks, false)
			end
			nJunk += 1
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
	print(`[CityView] {count} blocks, {parts} parts: {nRoads} road runs, {nSpans} causeway spans, {nLamps} lamps, {nSigns} signs, {nPalms} palms, {nBuildings} buildings, {nJunk} junk`)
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
