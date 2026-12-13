--!strict
-- CityObstacles (a/fixes-8): the solid bits of the flooded city that a boat must go round, worked out the same way on
-- the server and on every screen. The city itself (CityView.client) is drawn on each screen only, so the server's own
-- boats (a boat coming home, a thief's boat) never saw the canal levee or the bridge pillars and sailed through them.
-- This walks Config.CITY_GRID's avenues and streets exactly as CityView's road pass does (same keep-outs, same steps,
-- same Random(G.Seed) draws for fallen spans and levee breaches, in the same order), and keeps only the boxes:
-- each levee piece (its top plus the banks at boat height) and each pier column.
-- KEEP IN STEP with CityView.client.luau (build: keepOut/clear, runs, causeway, levee). The test place check:
-- every LeveeTop and Pier part CityView draws has a box here at the same spot.
--
-- API:
--   CityObstacles.For(raft): { Box }?       -- cached per town; nil when the raft has no town yet
--   CityObstacles.Hit(boxes, from, dir, dist): Vector3?   -- the flat normal of the first box the flat ray meets

local Config = require(script.Parent:WaitForChild("Config"))
local Places = require(script.Parent:WaitForChild("Places"))

export type Box = { cf: CFrame, hx: number, hz: number, kind: string }

local CityObstacles = {}

local G = Config.CITY_GRID
local cache: { [string]: { Box } } = {}
-- boxes a little smaller than the drawn parts: the server never stops a boat a screen shows as free (no snap-backs)
local LENIENT = 0.5

local function build(raft: Instance, ox: number, oz: number, town: Vector3): { Box }
	local boxes: { Box } = {}
	local SEA = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local EAST = Places.EAST
	local NORTH = Places.NORTH
	local base = CFrame.fromMatrix(Vector3.new(town.X, 0, town.Z), EAST, Vector3.yAxis)
	local function g(e: number, y: number, n: number): CFrame
		return base * CFrame.new(e, y, -n)
	end
	local function toLocal(v: Vector3): Vector2
		local d = Vector3.new(v.X - town.X, 0, v.Z - town.Z)
		return Vector2.new(d:Dot(EAST), d:Dot(NORTH))
	end
	local keepOut: { { at: Vector2, r: number } } = { { at = toLocal(Vector3.new(ox, 0, oz)), r = G.DeckClear } }
	for _, entry in Places.List() do
		local r = Places.Radius(entry)
		if r <= 0 then
			r = G.PlaceRadiusDefault
		end
		table.insert(keepOut, { at = toLocal(town + Places.Offset(entry.Bearing, entry.Distance)), r = r + G.PlaceGap })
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

	local rng = Random.new(G.Seed)
	local W = G.RoadWidth

	local function levee(fixed: number, a: number, b: number, alongE: boolean, entry: any)
		local H = entry.Height or 3
		local step = G.CausewaySpan
		local count = math.max(1, math.floor((b - a) / step + 0.5))
		step = (b - a) / count
		local top, slope, depth = 8, 14, 5
		local tall = H + depth
		-- how far the banks reach out at a boat's height (the ray runs 1.2 above the sea)
		local reach = math.clamp((H - 1.2) / tall, 0, 1) * slope
		for i = 0, count - 1 do
			local t = a + (i + 0.5) * step
			local e, n = if alongE then t else fixed, if alongE then fixed else t
			if i > 0 and i < count - 1 and rng:NextNumber() < (entry.BreachChance or 0.2) then
				continue
			end
			local cf = g(e, SEA, n)
			if alongE then
				cf *= CFrame.Angles(0, math.rad(90), 0)
			end
			table.insert(boxes, { cf = cf, hx = top / 2 + reach - LENIENT, hz = step / 2, kind = "Levee" })
		end
	end

	local function causeway(fixed: number, a: number, b: number, alongE: boolean, entry: any?)
		if entry and entry.Kind == "Levee" then
			levee(fixed, a, b, alongE, entry)
			return
		end
		local span = G.CausewaySpan
		local cw = W - 4
		local count = math.max(1, math.floor((b - a) / span + 0.5))
		local step = (b - a) / count
		for i = 0, count - 1 do
			local t0 = a + i * step
			local fallen = i > 0 and i < count - 1 and rng:NextNumber() < G.CausewayFallenChance
			if fallen then
				local _ = rng:NextNumber() -- CityView picks which way it tilts
			end
			local e, n = if alongE then t0 else fixed, if alongE then fixed else t0
			local cf = g(e, SEA, n)
			if alongE then
				cf *= CFrame.Angles(0, math.rad(90), 0)
			end
			for _, side in { -1, 1 } do
				table.insert(boxes, { cf = cf * CFrame.new(side * (cw / 2 - 3), 0, 0), hx = 1.7 - LENIENT, hz = 1.7 - LENIENT, kind = "Pier" })
			end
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
				if endT - startT >= 12 and startKind then
					causeway(fixed, startT, endT, alongE, startKind)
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

	local S = G.Spacing
	local function aE(i: number): number
		return G.AvenueStart + (i - 1) * S
	end
	local function sN(j: number): number
		return G.StreetStart + (j - 1) * S
	end
	local eMin, eMax = aE(1), aE(#G.Avenues)
	local nMin, nMax = sN(1), sN(#G.Streets)
	for i, name in G.Avenues do
		runs(name, aE(i), nMin, nMax, false)
	end
	for j, name in G.Streets do
		runs(name, sN(j), eMin, eMax, true)
	end
	return boxes
end

function CityObstacles.For(raft: Instance?): { Box }?
	if not G.Enabled or not raft then
		return nil
	end
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	local town = Places.TownOf(raft)
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" or not town then
		return nil
	end
	local key = `{math.floor(ox)}_{math.floor(oz)}_{math.floor(town.X)}_{math.floor(town.Z)}`
	local found = cache[key]
	if not found then
		found = build(raft, ox, oz, town)
		cache[key] = found
	end
	return found
end

-- Flat ray (from, dir unit, dist) against the boxes; the first box met gives its face's flat normal.
function CityObstacles.Hit(boxes: { Box }, from: Vector3, dir: Vector3, dist: number): Vector3?
	local best, bestN = math.huge, nil :: Vector3?
	for _, bx in boxes do
		local c = bx.cf.Position
		local reachSq = (dist + bx.hx + bx.hz) ^ 2
		local dx, dz = c.X - from.X, c.Z - from.Z
		if dx * dx + dz * dz <= reachSq then
			local lp = bx.cf:PointToObjectSpace(Vector3.new(from.X, c.Y, from.Z))
			local ld = bx.cf:VectorToObjectSpace(Vector3.new(dir.X, 0, dir.Z))
			local tmin, tmax = -math.huge, math.huge
			local nx, nz = 0, 0
			local ok = true
			for axis = 1, 2 do
				local p = if axis == 1 then lp.X else lp.Z
				local d = if axis == 1 then ld.X else ld.Z
				local h = if axis == 1 then bx.hx else bx.hz
				if math.abs(d) < 1e-6 then
					if p < -h or p > h then
						ok = false
						break
					end
				else
					local t1, t2 = (-h - p) / d, (h - p) / d
					local sgn = -1
					if t1 > t2 then
						t1, t2 = t2, t1
						sgn = 1
					end
					if t1 > tmin then
						tmin = t1
						nx, nz = if axis == 1 then sgn else 0, if axis == 2 then sgn else 0
					end
					tmax = math.min(tmax, t2)
				end
			end
			if ok and tmax >= math.max(tmin, 0) and tmin <= dist and tmin >= 0 and tmin < best then
				best = tmin
				bestN = bx.cf:VectorToWorldSpace(Vector3.new(nx, 0, nz))
			end
		end
	end
	return bestN
end

return CityObstacles
