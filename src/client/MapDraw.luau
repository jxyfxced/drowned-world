--!strict
-- MapDraw: draws the city on a map canvas (brother A 2026-12-12 phone test: "a little structure of whatever city is
-- right there ... almost look like a city map, roads on it, but not that much"). Used by Minimap (mini map and big map).
--
-- The canvas is a square Frame for the whole town: (0, 0) = north-west corner, (1, 1) = south-east, north up, linear
-- (studs map straight to the canvas; nothing squeezed). It shows:
--   * the town as shallow water (lighter) on the open sea,
--   * faint roads and causeways: the street grid CityView built (CityData),
--   * little building footprints in their own pastel colours (CityData),
--   * each place as ONE clean silhouette: the merged top-down outline of its big parts (floors, decks, roofs, walls;
--     props dropped), flat grey until the crew has been there, its own colour once found, always with an even dark
--     edge (MapDraw.SetPlace; a/map-shapes-2, boss 2026-12-13). Worked out once per place and cached, never per frame.
--   * friendly district names (big map only, Config.MAP_DRAW.Districts).
-- Display only. Tunables: Config.MAP_DRAW.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local CityData = require(script.Parent:WaitForChild("CityData"))

local D = (Config :: any).MAP_DRAW

local MapDraw = {}

export type PlaceState = "unknown" | "found"
export type Drawn = {
	canvas: Frame,
	shapes: { [string]: Frame },
	fills: { [string]: { Frame } },
	colors: { [string]: Color3 },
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

-- One place's outline, worked out once (cached per place and grid size): the big parts' footprints laid on a grid
-- turned to the place's main axis (so straight walls stay straight), gaps closed, then cut into as few rectangles as
-- possible. `fill` = the silhouette, `edge` = the same grown by EdgeCells (drawn under it in the dark edge colour).
type Box = { x: number, y: number, w: number, h: number } -- studs, in the turned frame, from the place centre
type Outline = { fill: { Box }, edge: { Box }, theta: number, scale: number, color: Color3, reach: number }
local outlines: { [string]: Outline | false } = {}

-- Footprints of a place's parts: centre (grid, from the place centre), size along its own flat axes, angle (radians).
type Foot = { at: Vector2, w: number, h: number, a: number, area: number, color: Color3 }
local function footprints(entry: Places.Entry): { Foot }
	local E, N = Places.EAST, Places.NORTH
	local list: { Foot } = {}
	for _, piece in Places.Pieces(entry) do
		local t = piece.template
		local pivot = if t:IsA("PVInstance") then (t :: PVInstance):GetPivot() else CFrame.new()
		local all = t:GetDescendants()
		if t:IsA("BasePart") then
			table.insert(all, t)
		end
		for _, d in all do
			if d:IsA("BasePart") and d.Transparency < 0.8 then
				local cf = piece.cframe * pivot:ToObjectSpace(d.CFrame)
				local rx, rz = cf.RightVector, cf.LookVector
				local fx = Vector2.new(rx:Dot(E), rx:Dot(N))
				local fz = Vector2.new(rz:Dot(E), rz:Dot(N))
				local w, h = d.Size.X * fx.Magnitude, d.Size.Z * fz.Magnitude
				if w * h >= D.ShapeMinArea then
					table.insert(list, {
						at = Vector2.new(cf.Position:Dot(E), cf.Position:Dot(N)),
						w = w,
						h = h,
						a = if fx.Magnitude > 1e-3 then math.atan2(fx.Y, fx.X) else 0,
						area = w * h,
						color = d.Color,
					})
				end
			end
		end
	end
	table.sort(list, function(p, q)
		return p.area > q.area
	end)
	local floor = if #list > 0 then list[1].area * D.ShapeMinShare else 0
	while #list > 0 and (#list > D.ShapeMaxParts or list[#list].area < floor) do
		table.remove(list) -- props: small next to the place's big parts
	end
	return list
end

-- Grow (r > 0) or shrink (r < 0) a mask by |r| cells (square).
local function morph(mask: { { boolean } }, nx: number, ny: number, r: number): { { boolean } }
	local grow = r > 0
	local k = math.abs(r)
	local out = {}
	for i = 1, nx do
		local col = {}
		for j = 1, ny do
			local v = not grow
			for di = -k, k do
				local c = mask[i + di]
				for dj = -k, k do
					local cell = c ~= nil and c[j + dj] == true
					if grow and cell then
						v = true
					elseif not grow and not cell then
						v = false
					end
				end
			end
			col[j] = v
		end
		out[i] = col
	end
	return out
end

-- Cut a mask into rectangles: runs along each row, then stacked down while the next row has the same run.
local function boxes(mask: { { boolean } }, nx: number, ny: number, x0: number, y0: number, cell: number): { Box }
	local used = {}
	for i = 1, nx do
		used[i] = {}
	end
	local out: { Box } = {}
	for j = 1, ny do
		local i = 1
		while i <= nx do
			if mask[i][j] and not used[i][j] then
				local i2 = i
				while i2 + 1 <= nx and mask[i2 + 1][j] and not used[i2 + 1][j] do
					i2 += 1
				end
				local j2 = j
				local ok = true
				while ok and j2 + 1 <= ny do
					for ii = i, i2 do
						if not mask[ii][j2 + 1] or used[ii][j2 + 1] then
							ok = false
							break
						end
					end
					if ok then
						j2 += 1
					end
				end
				for ii = i, i2 do
					for jj = j, j2 do
						used[ii][jj] = true
					end
				end
				local w, h = (i2 - i + 1) * cell, (j2 - j + 1) * cell
				table.insert(out, { x = x0 + (i - 1) * cell + w / 2, y = y0 + (j - 1) * cell + h / 2, w = w, h = h })
				i = i2 + 1
			else
				i += 1
			end
		end
	end
	return out
end

local function outlineOf(entry: Places.Entry, cells: number): Outline?
	local key = entry.Name .. "@" .. cells
	local cached = outlines[key]
	if cached ~= nil then
		return if cached then cached else nil
	end
	local list = footprints(entry)
	if #list == 0 then
		outlines[key] = false
		return nil
	end
	local theta = list[1].a % (math.pi / 2) -- the biggest part sets the grid's turn
	local ct, st = math.cos(-theta), math.sin(-theta)
	local function turn(v: Vector2): Vector2
		return Vector2.new(v.X * ct - v.Y * st, v.X * st + v.Y * ct)
	end
	local minV, maxV = Vector2.one * math.huge, -Vector2.one * math.huge
	local raw = 0
	local local_ = {}
	for _, f in list do
		local c = turn(f.at)
		local a = f.a - theta
		local ux, uy = Vector2.new(math.cos(a), math.sin(a)), Vector2.new(-math.sin(a), math.cos(a))
		local ex = Vector2.new(math.abs(ux.X) * f.w / 2 + math.abs(uy.X) * f.h / 2, math.abs(ux.Y) * f.w / 2 + math.abs(uy.Y) * f.h / 2)
		minV = minV:Min(c - ex)
		maxV = maxV:Max(c + ex)
		raw = math.max(raw, f.at.Magnitude + math.max(f.w, f.h) / 2)
		table.insert(local_, { c = c, ux = ux, uy = uy, w = f.w, h = f.h, ex = ex })
	end
	local span = maxV - minV
	local cell = math.max(span.X, span.Y) / cells
	local pad = D.ShapeClose + D.EdgeCells + 1
	local x0, y0 = minV.X - pad * cell, minV.Y - pad * cell
	local nx = math.ceil(span.X / cell) + pad * 2
	local ny = math.ceil(span.Y / cell) + pad * 2
	local mask = {}
	for i = 1, nx do
		local col = {}
		for j = 1, ny do
			col[j] = false
		end
		mask[i] = col
	end
	local half = cell * 0.5 -- a part thinner than a cell still marks its line of cells
	for _, f in local_ do
		local i1 = math.max(1, math.floor((f.c.X - f.ex.X - x0) / cell) + 1)
		local i2 = math.min(nx, math.floor((f.c.X + f.ex.X - x0) / cell) + 1)
		local j1 = math.max(1, math.floor((f.c.Y - f.ex.Y - y0) / cell) + 1)
		local j2 = math.min(ny, math.floor((f.c.Y + f.ex.Y - y0) / cell) + 1)
		local hw, hh = math.max(f.w / 2, half), math.max(f.h / 2, half)
		for i = i1, i2 do
			for j = j1, j2 do
				local d = Vector2.new(x0 + (i - 0.5) * cell, y0 + (j - 0.5) * cell) - f.c
				if math.abs(d:Dot(f.ux)) <= hw and math.abs(d:Dot(f.uy)) <= hh then
					mask[i][j] = true
				end
			end
		end
	end
	if D.ShapeClose > 0 then
		mask = morph(morph(mask, nx, ny, D.ShapeClose), nx, ny, -D.ShapeClose)
	end
	local edge = morph(mask, nx, ny, D.EdgeCells)
	-- found colour: the place's own (Config.MAP_DRAW.PlaceColors), else the colour covering most of its outline
	local color = D.PlaceColors[entry.Name]
	if not color then
		local best, area = list[1].color, 0
		local by: { [string]: number } = {}
		for _, f in list do
			local c = f.color:ToHex() -- Color3 keys would not match: each read is a new value
			by[c] = (by[c] or 0) + f.area
			if by[c] > area then
				best, area = f.color, by[c]
			end
		end
		color = best
	end
	local scale = D.ShapeScale
	if raw * scale < D.ShapeMinReach then
		scale = D.ShapeMinReach / raw
	end
	local o: Outline = {
		fill = boxes(mask, nx, ny, x0, y0, cell),
		edge = boxes(edge, nx, ny, x0, y0, cell),
		theta = theta,
		scale = scale,
		color = color :: Color3,
		reach = raw * scale,
	}
	outlines[key] = o
	return o
end

-- Draw one place: its edge then its silhouette, in a holder Frame. Returns the holder and its fill frames.
local function placeShape(parent: Instance, entry: Places.Entry, centre: Vector2, cells: number): (Frame, { Frame }, Color3)
	local holder = Instance.new("Frame")
	holder.Name = "Shape_" .. entry.Name
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 3
	holder.Parent = parent
	local fills: { Frame } = {}
	local o = outlineOf(entry, cells)
	if not o then
		-- no template here (outer ring, test place): a round lot of the place's size, same look
		local r = math.max((entry.Radius or D.ShapeDefaultRadius) * 0.7 * D.ShapeScale, D.ShapeMinReach)
		local lot = rect(holder, centre.X, centre.Y, r * 2, r * 2, 0, D.Unknown, 0, 2, "Lot")
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = lot
		local stroke = Instance.new("UIStroke")
		stroke.Color = D.Edge
		stroke.Thickness = 2
		stroke.Parent = lot
		table.insert(fills, lot)
		return holder, fills, D.PlaceColors[entry.Name] or D.LotColor
	end
	local k = o.scale
	local ct, st = math.cos(o.theta), math.sin(o.theta)
	local rot = -math.deg(o.theta) -- screen turn (north is up, so the y flips)
	local function draw(b: Box, grow: number, color: Color3, z: number, name: string): Frame
		local x, y = b.x * k, b.y * k
		local e, n = centre.X + x * ct - y * st, centre.Y + x * st + y * ct
		-- each box a hair bigger than its cells, so turned boxes leave no seams between them
		return rect(holder, e, n, b.w * k + grow, b.h * k + grow, rot, color, 0, z, name)
	end
	local seam = math.max(o.reach / 40, 1)
	for _, b in o.edge do
		draw(b, seam, D.Edge, 1, "Edge")
	end
	for _, b in o.fill do
		table.insert(fills, draw(b, seam, D.Unknown, 2, "Fill"))
	end
	return holder, fills, o.color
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
	-- place shapes: every one drawn now, grey until found (SetPlace colours them in)
	local drawn: Drawn = { canvas = canvas, shapes = {}, fills = {}, colors = {}, states = {} }
	local cells = if big then D.ShapeCells else D.ShapeCellsMini
	for _, entry in Places.MapList() do
		local o = Places.Offset(entry.Bearing, entry.Distance)
		local holder, fills, color = placeShape(canvas, entry, Vector2.new(o:Dot(Places.EAST), o:Dot(Places.NORTH)), cells)
		drawn.shapes[entry.Name] = holder
		drawn.fills[entry.Name] = fills
		drawn.colors[entry.Name] = color
		drawn.states[entry.Name] = "unknown"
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

-- How a place's shape looks: "unknown" = flat grey (not found yet, spotted or not), "found" = its own colour. The
-- dark edge never changes. Only touches the UI when the state changes.
function MapDraw.SetPlace(drawn: Drawn, name: string, state: PlaceState)
	if drawn.states[name] == state then
		return
	end
	drawn.states[name] = state
	local color = if state == "found" then drawn.colors[name] or D.Unknown else D.Unknown
	for _, f in drawn.fills[name] or {} do
		f.BackgroundColor3 = color
	end
end

-- Show or hide a place's whole shape (the mini map hides the ones far out of its range: less to draw on a phone).
function MapDraw.ShowShape(drawn: Drawn, name: string, show: boolean)
	local s = drawn.shapes[name]
	if s and s.Visible ~= show then
		s.Visible = show
	end
end

-- Old call (kept for anything still using it): shown = found, hidden = not found yet (now a grey silhouette).
function MapDraw.ShowPlace(drawn: Drawn, name: string, show: boolean)
	MapDraw.SetPlace(drawn, name, if show then "found" else "unknown")
end

return MapDraw
