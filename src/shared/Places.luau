--!strict
-- The town around the deck (docs/map.md §9, brother A 2026-12-09: "structures only by biomes"). Shared by the server
-- (loot spots, PlaceService) and the client (what you see, PlacesView; the compass icons, Compass).
-- Config.ACT1_PLACES lists each place: a Model built in the shared place (now in ReplicatedStorage.MapTemplates),
-- or a "Built" neighbourhood put together from MapScenery pieces (Suburbs). Bearing 0 = north (inland), 90 = east
-- (the way ahead, against the current), Distance in studs from the raft core to the place's centre.
-- Loot = names of children that are buildings you can break into for loot (server spots, client looks).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent:WaitForChild("Config"))

local Places = {}

export type Entry = { Name: string, Bearing: number, Distance: number, Icon: string, Title: string, Loot: { string }?, Built: string?, Sink: number?, Radius: number?, Outer: boolean? }
export type Piece = { template: Instance, cframe: CFrame, lootId: string? } -- cframe = where the piece's pivot goes, from the place centre

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else fallback
end
Places.EAST = -flatUnit(Config.DEBRIS_CURRENT_DIRECTION, Vector3.new(1, 0, 0))
Places.NORTH = Vector3.new(Places.EAST.Z, 0, -Places.EAST.X)

-- Flat world offset for a bearing (degrees, clockwise from north) and a distance.
function Places.Offset(bearing: number, distance: number): Vector3
	local r = math.rad(bearing)
	return (Places.NORTH * math.cos(r) + Places.EAST * math.sin(r)) * distance
end

-- Bearing (0..360, clockwise from north) of a flat direction.
function Places.BearingOf(v: Vector3): number
	return math.deg(math.atan2(v:Dot(Places.EAST), v:Dot(Places.NORTH))) % 360
end

-- Studs a place sits lower than it was built (its ground floor is under the sea): Config Sink / PLACE_SINK_DEFAULT.
function Places.Sink(entry: Entry): number
	return entry.Sink or Config.PLACE_SINK_DEFAULT
end

-- The centre of a raft's town: raft attributes TownX/TownZ (RaftService). The raft starts at a random one of
-- Places.StartSpots() inside its town, so each run starts somewhere else (brother A 2026-12-10: "why do my base always
-- spawn where it does"). A raft without them: its core. Nil while the raft has no origin yet.
function Places.TownOf(raft: Instance?): Vector3?
	if not raft then
		return nil
	end
	local x = raft:GetAttribute("TownX") or raft:GetAttribute("OriginX")
	local z = raft:GetAttribute("TownZ") or raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	return Vector3.new(x, 0, z)
end

-- Where a raft may start, from its town centre: a grid of Config.START_SPOT_GRID x START_SPOT_GRID points
-- START_SPOT_SPACING apart, kept START_SPOT_PLACE_CLEAR from every place centre, at most START_SPOT_COUNT (nearest the
-- middle first). Same on server and client; computed once.
local startSpots: { Vector2 }? = nil
function Places.StartSpots(): { Vector2 }
	if startSpots then
		return startSpots
	end
	local list: { Vector2 } = {}
	local n = Config.START_SPOT_GRID
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local p = Vector2.new(i - (n - 1) / 2, j - (n - 1) / 2) * Config.START_SPOT_SPACING
			local ok = true
			for _, entry in Config.ACT1_PLACES :: { any } do
				local o = Places.Offset(entry.Bearing, entry.Distance)
				if (Vector2.new(o.X, o.Z) - p).Magnitude < Config.START_SPOT_PLACE_CLEAR then
					ok = false
					break
				end
			end
			if ok then
				table.insert(list, p)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.Magnitude < b.Magnitude
	end)
	while #list > Config.START_SPOT_COUNT do
		table.remove(list)
	end
	if #list == 0 then
		list = { Vector2.zero }
	end
	startSpots = list
	return list
end

-- The farthest start spot from its town centre (RaftSpots keeps other crews' towns that much further away).
function Places.StartSpotReach(): number
	local r = 0
	for _, p in Places.StartSpots() do
		r = math.max(r, p.Magnitude)
	end
	return r
end

function Places.List(): { Entry }
	return Config.ACT1_PLACES :: any
end

-- Every place on the map: the town (ACT1_PLACES) plus the code-built outer ring (Config.OUTER_RING, OuterRingService;
-- entries have Outer = true and their own Radius). For the compass, the maps, discovery and the raft grid only: code
-- that builds or loots town places keeps using Places.List().
local mapList: { Entry }? = nil
function Places.MapList(): { Entry }
	if mapList then
		return mapList
	end
	local list: { Entry } = table.clone(Places.List())
	if Config.OUTER_RING.Enabled then
		for _, entry in Config.OUTER_RING.Places do
			table.insert(list, entry :: any)
		end
	end
	mapList = list
	return list
end

export type Ring = { Name: string, MaxDistance: number, LootMult: number, Label: string }

-- B-AI: the ring (Config.PLACE_RINGS) a place sits in, from its Distance. Never nil (the last ring catches all).
function Places.Ring(entry: Entry): Ring
	local rings: { Ring } = Config.PLACE_RINGS :: any
	for _, ring in rings do
		if entry.Distance <= ring.MaxDistance then
			return ring
		end
	end
	return rings[#rings]
end

-- B-AI: the ACT1_PLACES entry with this Name, or nil.
function Places.Get(name: string): Entry?
	for _, entry in Places.List() do
		if entry.Name == name then
			return entry
		end
	end
	return nil
end

-- The template folder tree from the shared place (MapService moves Workspace.Map there at server start).
local function templateRoot(): Instance?
	local root = ReplicatedStorage:FindFirstChild("MapTemplates")
	local act = root and root:FindFirstChild("Act1")
	return act
end

local function find(name: string): Instance?
	local act = templateRoot()
	return act and act:FindFirstChild(name)
end

local function bboxOf(inst: Instance): (CFrame, Vector3)
	if inst:IsA("Model") then
		return inst:GetBoundingBox()
	end
	local parts = {}
	if inst:IsA("BasePart") then
		table.insert(parts, inst)
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		return CFrame.new(), Vector3.zero
	end
	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		minV = minV:Min(p.Position - p.Size / 2)
		maxV = maxV:Max(p.Position + p.Size / 2)
	end
	return CFrame.new((minV + maxV) / 2), maxV - minV
end

local function pivotOf(inst: Instance): CFrame
	if inst:IsA("PVInstance") then
		return (inst :: PVInstance):GetPivot()
	end
	return bboxOf(inst)
end

-- The pieces of one place, laid out around the place centre. Empty if its templates are not in this place.
-- A Model place keeps its own shape (its bounding-box centre goes to the place centre, its height stays: the
-- workshop sea line Y 0 is the play sea line). A "Built" place is put together here, the same for everyone.
function Places.Pieces(entry: Entry): { Piece }
	local pieces: { Piece } = {}
	if entry.Built == "Suburbs" then
		local folder = find("Suburbs")
		if not folder then
			return pieces
		end
		local function add(name: string, x: number, z: number, yaw: number, loot: boolean)
			local t = folder:FindFirstChild(name)
			if not t then
				return
			end
			local pivot = pivotOf(t)
			-- Turn the street so its back (-Z) points away from the raft.
			local out = Places.Offset(entry.Bearing, 1)
			local turn = CFrame.lookAt(Vector3.zero, out) - Vector3.zero
			local at = turn * Vector3.new(x, 0, z)
			local cf = CFrame.new(at.X, pivot.Y - Places.Sink(entry), at.Z) * turn * CFrame.Angles(0, math.rad(yaw), 0) * (pivot - pivot.Position)
			table.insert(pieces, { template = t, cframe = cf, lootId = if loot then `{name}@{x},{z}` else nil })
		end
		-- Two rows of houses along a drowned street (roofs and upper floors above the water), the school and water
		-- tower at the back (away from the raft), playground and fence on the raft side. Offsets: -Z = away from the raft.
		for i, x in { -54, -18, 18, 54 } do
			add(if i % 2 == 0 then "RoofSmall" else "RoofTwo", x, -26, 0, true)
			add(if i % 2 == 0 then "RoofTwo" else "RoofSmall", x, 26, 180, true)
		end
		add("StreetCorner", -84, 0, 90, false)
		add("CarRoofs", 0, 0, 90, false)
		add("Treetops", 84, 0, 0, false)
		add("School", -30, -80, 0, true)
		add("WaterTower", 50, -80, 0, false)
		add("Playground", 20, 70, 0, false)
		add("FenceLine", -60, 62, 0, false)
		return pieces
	end
	local t = find(entry.Name)
	if not t then
		return pieces
	end
	local centre = bboxOf(t)
	local pivot = pivotOf(t)
	-- Keep heights: move only in X/Z so the bounding-box centre sits on the place centre.
	local shift = Vector3.new(-centre.X, -Places.Sink(entry), -centre.Z)
	table.insert(pieces, { template = t, cframe = pivot + shift })
	return pieces
end

-- Rough flat radius of a place around its centre (0 if its templates are not here), for keeping drift out of it.
function Places.Radius(entry: Entry): number
	if entry.Radius then -- code-built places (outer ring) say their own size
		return entry.Radius
	end
	local r = 0
	for _, piece in Places.Pieces(entry) do
		local cf, size = bboxOf(piece.template)
		local rel = pivotOf(piece.template):ToObjectSpace(cf)
		local at = (piece.cframe * rel).Position
		r = math.max(r, Vector3.new(at.X, 0, at.Z).Magnitude + math.max(size.X, size.Z) / 2)
	end
	return r
end

-- Height of a place's highest point above the play sea line (0 if its templates are not here). LookoutService keeps
-- a place's lookout lower than the place itself, so the place, not its tower, is what you see from the deck.
function Places.Top(entry: Entry): number
	local top = 0
	for _, piece in Places.Pieces(entry) do
		local cf, size = bboxOf(piece.template)
		local rel = pivotOf(piece.template):ToObjectSpace(cf)
		top = math.max(top, (piece.cframe * rel).Position.Y + size.Y / 2)
	end
	return top
end

-- Where a named part of a (Model) place is, from the place centre (X/Z from the centre, Y kept), at its top face.
-- Used for spots the server needs, e.g. the apartment boss's roof (HoodBossService "SalSpot").
function Places.PointOf(entry: Entry, name: string): CFrame?
	local t = find(entry.Name)
	local child = t and t:FindFirstChild(name, true)
	if not t or not child then
		return nil
	end
	local centre = bboxOf(t)
	local cf, size = bboxOf(child)
	return CFrame.new(cf.X - centre.X, cf.Y + size.Y / 2 - Places.Sink(entry), cf.Z - centre.Z)
end

-- Loot spots of one place: id -> (centre offset from the place centre, size). Same on server and client.
function Places.LootSpots(entry: Entry): { [string]: { offset: Vector3, size: Vector3, name: string } }
	local spots = {}
	if entry.Built then
		for _, piece in Places.Pieces(entry) do
			if piece.lootId then
				local cf, size = bboxOf(piece.template)
				local rel = pivotOf(piece.template):ToObjectSpace(cf)
				local world = piece.cframe * rel
				spots[piece.lootId] = { offset = world.Position, size = size, name = piece.template.Name }
			end
		end
		return spots
	end
	local t = find(entry.Name)
	if not t or not entry.Loot then
		return spots
	end
	local centre = bboxOf(t)
	for _, childName in entry.Loot do
		local child = t:FindFirstChild(childName, true)
		if child then
			local cf, size = bboxOf(child)
			spots[childName] = { offset = Vector3.new(cf.X - centre.X, cf.Y - Places.Sink(entry), cf.Z - centre.Z), size = size, name = childName }
		end
	end
	return spots
end

-- Is this missing person's place known to the crew (brother A 2026-12-10: "all missing people shouldn't be labeled,
-- some not until finding the board")? Nothing before the crew has its MISSING board (raft "BoardFound"); then the
-- board's posters tell the near places (Config.MISSING_KNOWN_DISTANCE); a far one is "???" until the crew has been
-- there (raft "Found_<Place>", DiscoveryService). PlaceMarkers and the board use it.
function Places.MissingKnown(raft: Instance?, place: string): boolean
	if not raft or raft:GetAttribute("BoardFound") ~= true then
		return false
	end
	if raft:GetAttribute("Found_" .. place) == true then
		return true
	end
	for _, e in Places.List() do
		if e.Name == place then
			return (e :: any).Distance <= Config.MISSING_KNOWN_DISTANCE
		end
	end
	return false
end

return Places
