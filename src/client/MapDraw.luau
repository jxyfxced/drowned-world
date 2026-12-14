--!strict
-- MapDraw: draws the city on a map canvas (brother A 2026-12-12 phone test: "a little structure of whatever city is
-- right there ... almost look like a city map, roads on it, but not that much"). Used by Minimap (mini map and big map).
--
-- The canvas is a square Frame for the whole town: (0, 0) = north-west corner, (1, 1) = south-east, north up, linear
-- (studs map straight to the canvas; nothing squeezed). It shows:
--   * the town as shallow water (lighter) on the open sea,
--   * faint roads and causeways: the street grid CityView built (CityData),
--   * little building footprints in their own pastel colours (CityData),
--   * each place's drawn shape (top-down footprint of its biggest parts), always there: a grey silhouette until the
--     crew has been there, a grey silhouette in a bright dashed ring once spotted, its own colours once found
--     (MapDraw.SetPlace; a/map-shapes, boss 2026-12-13). Worked out once per redraw, never per frame.
--   * friendly district names (big map only, Config.MAP_DRAW.Districts).
-- Display only. Tunables: Config.MAP_DRAW.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local CityData = require(script.Parent:WaitForChild("CityData"))

local D = (Config :: any).MAP_DRAW

local MapDraw = {}

export type PlaceState = "unknown" | "spotted" | "found"
type PartInfo = { frame: Frame, color: Color3 }
export type Drawn = {
	canvas: Frame,
	shapes: { [string]: Frame },
	parts: { [string]: { PartInfo } },
	hints: { [string]: Frame },
	states: { [string]: PlaceState },
}

-- Half the canvas side, in studs: the town and its far places (ACT1_PLACES) fit, plus a margin. The outer ring sits
-- further out: its icons rest on the big map's rim (out at sea that way), so the town gets the room.
local extent: number? = nil
function MapDraw.Extent(): number
	if extent then
		return extent
	end
	local r = Config.CITY_GRID.Radius
	for _, entry in Places.List() do
		r = math.max(r, entry.Distance + D.FarPlaceRoom)
	end
	extent = r + D.Margin
	return extent :: number
end

-- Town grid coordinates (east, north) of a world point, from the town centre.
function MapDraw.Grid(town: Vector3, at: Vector3): Vector2
	local d = Vector3.new(at.X - town.X, 0, at.Z - town.Z)
	return Vector2.new(d:Dot(Places.EAST), d:Dot(Places.NORTH))
end

-- Canvas 0..1 of a grid point.
function MapDraw.UV(p: Vector2): Vector2
	local ext = MapDraw.Extent()
	return Vector2.new(0.5 + p.X / (2 * ext), 0.5 - p.Y / (2 * ext))
end

local function rect(parent: Instance, e: number, n: number, w: number, h: number, rot: number, color: Color3, transparency: number, z: number, name: string): Frame
	local ext = MapDraw.Extent()
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	local uv = MapDraw.UV(Vector2.new(e, n))
	f.Position = UDim2.fromScale(uv.X, uv.Y)
	f.Size = UDim2.fromScale(math.max(w, D.MinStuds) / (2 * ext), math.max(h, D.MinStuds) / (2 * ext))
	f.Rotation = rot
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

-- Footprint of a part on the map: centre (grid), width/height along its own flat axes, screen rotation (degrees).
local function footprint(cf: CFrame, size: Vector3): (Vector2, number, number, number)
	local E, N = Places.EAST, Places.NORTH
	local rx, rz = cf.RightVector, cf.LookVector
	local fx = Vector2.new(rx:Dot(E), rx:Dot(N))
	local fz = Vector2.new(rz:Dot(E), rz:Dot(N))
	local w = size.X * fx.Magnitude
	local h = size.Z * fz.Magnitude
	local angle = if fx.Magnitude > 1e-3 then math.deg(math.atan2(fx.Y, fx.X)) else 0
	return Vector2.new(cf.Position:Dot(E), cf.Position:Dot(N)), w, h, -angle
end

-- A dashed ring of `r` studs round a grid point: the "spotted" hint. A circle with a pixel-thick UIStroke (so it shows on
-- a phone at any map size), cut into dashes by a striped transparency UIGradient.
local function hintRing(parent: Instance, centre: Vector2, r: number): Frame
	local ring = rect(parent, centre.X, centre.Y, r * 2, r * 2, 0, D.HintColor, 1, 4, "Hint")
	ring.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = D.HintColor
	stroke.Thickness = D.HintThickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = ring
	local n = D.HintDashes
	local keys = {}
	for i = 0, n - 1 do
		local a, b = i / n, (i + 0.5) / n
		table.insert(keys, NumberSequenceKeypoint.new(a, 0))
		table.insert(keys, NumberSequenceKeypoint.new(b - 0.001, 0))
		table.insert(keys, NumberSequenceKeypoint.new(b, 1))
		table.insert(keys, NumberSequenceKeypoint.new(math.min((i + 1) / n - 0.001, 1), 1))
	end
	keys[#keys] = NumberSequenceKeypoint.new(1, 1)
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new(keys)
	g.Rotation = 45
	g.Parent = stroke
	return ring
end

-- The drawn shape of one place (a Frame of footprints, centred on the place). Parts of its templates, biggest first.
local function placeShape(parent: Instance, entry: Places.Entry, centre: Vector2, maxParts: number): (Frame, { PartInfo }, Frame)
	local holder = Instance.new("Frame")
	holder.Name = "Shape_" .. entry.Name
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 3
	holder.Parent = parent
	local infos: { PartInfo } = {}
	local reach = 0 -- studs from the centre to the shape's far edge, for the hint ring
	local list = {}
	for _, piece in Places.Pieces(entry) do
		local t = piece.template
		local pivot = if t:IsA("PVInstance") then (t :: PVInstance):GetPivot() else CFrame.new()
		local all = t:GetDescendants()
		if t:IsA("BasePart") then
			table.insert(all, t)
		end
		for _, d in all do
			if d:IsA("BasePart") and d.Transparency < 0.8 then
				local cf = piece.cframe * pivot:ToObjectSpace(d.CFrame) -- from the place centre, world axes
				local at, w, h, rot = footprint(cf, d.Size)
				if w * h >= D.ShapeMinArea then
					table.insert(list, { at = at, w = w, h = h, rot = rot, color = d.Color, area = w * h, top = cf.Position.Y + d.Size.Y / 2 })
				end
			end
		end
	end
	-- keep only the biggest few (phones), then draw lowest first so roofs sit over floors
	table.sort(list, function(a, b)
		return a.area > b.area
	end)
	while #list > maxParts do
		table.remove(list)
	end
	table.sort(list, function(a, b)
		return a.top < b.top
	end)
	-- drawn bigger than real round the place centre, so the shape shows past its icon; a small place more so
	local k = D.ShapeScale
	local raw = 0
	for _, p in list do
		raw = math.max(raw, p.at.Magnitude + math.max(p.w, p.h) / 2)
	end
	if raw > 0 and raw * k < D.ShapeMinReach then
		k = D.ShapeMinReach / raw
	end
	for i, p in list do
		local c = p.color:Lerp(Color3.new(1, 1, 1), D.ShapeLighten)
		local f = rect(holder, centre.X + p.at.X * k, centre.Y + p.at.Y * k, p.w * k, p.h * k, p.rot, c, 0, 3, "Part" .. i)
		table.insert(infos, { frame = f, color = c })
		reach = math.max(reach, p.at.Magnitude * k + math.max(p.w, p.h) * k / 2)
	end
	if #list == 0 then
		-- no template here (outer ring, test place): a sandy round lot of the place's size
		local r = math.max((entry.Radius or D.ShapeDefaultRadius) * 0.7 * D.ShapeScale, D.ShapeMinReach)
		local lot = rect(holder, centre.X, centre.Y, r * 2, r * 2, 0, D.LotColor, 0, 3, "Lot")
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = lot
		table.insert(infos, { frame = lot, color = D.LotColor })
		reach = r
	end
	local hint = hintRing(holder, centre, reach + D.HintPad)
	return holder, infos, hint
end

local function textLabel(parent: Instance, text: string, uv: Vector2, size: number, z: number): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(uv.X, uv.Y)
	t.Size = UDim2.fromScale(size * 5, size)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextTransparency = D.DistrictTransparency
	t.TextStrokeTransparency = 0.85
	t.ZIndex = z
	t.Parent = parent
	return t
end

-- Fill `canvas` (a square Frame) with the city of this town. `big` adds the district names.
function MapDraw.Fill(canvas: Frame, town: Vector3, big: boolean): Drawn
	canvas:ClearAllChildren()
	canvas.BackgroundTransparency = 1
	local ext = MapDraw.Extent()
	-- the town: lighter shallow water in a round
	local G = Config.CITY_GRID
	local shallow = rect(canvas, 0, 0, G.Radius * 2, G.Radius * 2, 0, D.Shallow, D.ShallowTransparency, 1, "Town")
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = shallow
	-- city blocks: a faint lot inside each square of the street grid (inside the town round), so it reads as a city
	do
		local S = G.Spacing
		local inset = G.RoadWidth / 2 + D.BlockInset
		for i = 1, #G.Avenues - 1 do
			for j = 1, #G.Streets - 1 do
				local e = G.AvenueStart + (i - 0.5) * S
				local n = G.StreetStart + (j - 0.5) * S
				if Vector2.new(e, n).Magnitude + S * 0.35 < G.Radius then
					local lot = rect(canvas, e, n, S - inset * 2, S - inset * 2, 0, D.Block, D.BlockTransparency, 1, "Block")
					local c = Instance.new("UICorner")
					c.CornerRadius = UDim.new(0.12, 0)
					c.Parent = lot
				end
			end
		end
	end
	-- roads, causeways and buildings: what CityView drew for this town (CityData)
	local nRoads, nBuildings = 0, 0
	local same = CityData.town ~= nil and (Vector3.new((CityData.town :: Vector3).X, 0, (CityData.town :: Vector3).Z) - Vector3.new(town.X, 0, town.Z)).Magnitude < 1
	for _, r in if same then CityData.rects else {} do
		if r.kind == "Building" then
			local c = (r.color or D.LotColor):Lerp(Color3.new(1, 1, 1), 0.1)
			rect(canvas, r.e, r.n, r.w * D.BuildingScale, r.h * D.BuildingScale, 0, c, D.BuildingTransparency, 2, "Building")
			nBuildings += 1
		else
			-- roads drawn thinner than real: a phone map reads better with fine lines
			local w = if r.w < 60 then D.RoadStuds else r.w
			local h = if r.h < 60 then D.RoadStuds else r.h
			rect(canvas, r.e, r.n, w, h, 0, if r.kind == "Causeway" then D.Causeway else D.Road, D.RoadTransparency, 2, r.kind)
			nRoads += 1
		end
	end
	-- place shapes (hidden until found)
	-- place shapes: every one drawn now, grey until found (SetPlace recolours them)
	local drawn: Drawn = { canvas = canvas, shapes = {}, parts = {}, hints = {}, states = {} }
	local maxParts = if big then D.ShapeMaxParts else D.ShapeMaxPartsMini
	for _, entry in Places.MapList() do
		local o = Places.Offset(entry.Bearing, entry.Distance)
		local holder, infos, hint = placeShape(canvas, entry, Vector2.new(o:Dot(Places.EAST), o:Dot(Places.NORTH)), maxParts)
		drawn.shapes[entry.Name] = holder
		drawn.parts[entry.Name] = infos
		drawn.hints[entry.Name] = hint
		MapDraw.SetPlace(drawn, entry.Name, "unknown")
	end
	if big then
		for _, dist in D.Districts do
			local o = Places.Offset(dist.Bearing, dist.Distance * Config.MAP_SPREAD)
			textLabel(canvas, dist.Name, MapDraw.UV(Vector2.new(o:Dot(Places.EAST), o:Dot(Places.NORTH))), D.DistrictSize, 2)
		end
	end
	canvas:SetAttribute("Roads", nRoads)
	canvas:SetAttribute("Buildings", nBuildings)
	canvas:SetAttribute("Extent", ext)
	return drawn
end

-- How a place's shape looks: "unknown" = flat grey silhouette, "spotted" = grey in a bright dashed ring (seen through
-- binoculars, not visited), "found" = its own colours. Only touches the UI when the state changes.
function MapDraw.SetPlace(drawn: Drawn, name: string, state: PlaceState)
	if drawn.states[name] == state then
		return
	end
	drawn.states[name] = state
	local found = state == "found"
	for _, info in drawn.parts[name] or {} do
		info.frame.BackgroundColor3 = if found then info.color else D.Unknown
		info.frame.BackgroundTransparency = if found then 0 else D.UnknownTransparency
	end
	local hint = drawn.hints[name]
	if hint then
		hint.Visible = state == "spotted"
	end
end

-- Old call (kept for anything still using it): shown = found, hidden = not found yet (now a grey silhouette).
function MapDraw.ShowPlace(drawn: Drawn, name: string, show: boolean)
	MapDraw.SetPlace(drawn, name, if show then "found" else "unknown")
end

return MapDraw
