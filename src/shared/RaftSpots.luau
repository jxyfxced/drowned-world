--!strict
-- Where rafts start (brother A 2026-12-09: "not completely random but random raft spot down locations").
-- A square grid of spots, big enough for every player of the server (one raft each at worst), starting at X = 0.
-- RaftService takes a random free spot and nudges it by up to RAFT_SPOT_JITTER; SeaService fills water over
-- Bounds(). Same on server and client.
--
-- B-AI 2026-12-10 (A-AI's OK, option b): every crew gets its own town round its raft (ACT1_PLACES), so a neighbour's
-- raft must not float inside one of your places. The grid is turned and spread until every raft spot, nudge
-- included, stays RAFT_SPOT_CLEAR studs from every place centre of every other raft: the rafts sit in the gaps
-- between the towns' places. Searched once (smallest spacing from RAFT_SLOT_SPACING up, then the turn), cached.

local Players = game:GetService("Players")
local Config = require(script.Parent:WaitForChild("Config"))
local Places = require(script.Parent:WaitForChild("Places"))

local RaftSpots = {}

function RaftSpots.Side(): number
	return math.max(1, math.ceil(math.sqrt(math.max(1, Players.MaxPlayers))))
end

function RaftSpots.Count(): number
	local n = RaftSpots.Side()
	return n * n
end

export type Layout = { spacing: number, turn: number, ok: boolean }
local layout: Layout? = nil

-- Grid point (col, row) for a spacing and turn (radians), before the nudge.
local function point(col: number, row: number, spacing: number, turn: number): Vector2
	local n = RaftSpots.Side()
	local x, z = col * spacing, (row - (n - 1) / 2) * spacing
	local c, s = math.cos(turn), math.sin(turn)
	return Vector2.new(x * c - z * s, x * s + z * c)
end

-- True when no raft spot of this grid sits within `clear` of a place centre of another raft.
local function fits(spacing: number, turn: number, places: { Vector2 }, clear: number): boolean
	local n = RaftSpots.Side()
	local origin = point(0, 0, spacing, turn)
	-- Every difference between two spots is a whole-number step (a, b) of the grid.
	for a = -(n - 1), n - 1 do
		for b = -(n - 1), n - 1 do
			if a ~= 0 or b ~= 0 then
				local d = point(a, b, spacing, turn) - origin
				for _, p in places do
					if (d - p).Magnitude < clear then
						return false
					end
				end
			end
		end
	end
	return true
end

-- The grid's spacing and turn (searched once).
function RaftSpots.Layout(): Layout
	local cached = layout
	if cached then
		return cached
	end
	local places = {}
	for _, entry in Places.MapList() do
		local o = Places.Offset(entry.Bearing, entry.Distance)
		table.insert(places, Vector2.new(o.X, o.Z))
	end
	-- Both rafts may be nudged, and a raft starts up to StartSpotReach() from its own town centre (the grid points).
	local clear = Config.RAFT_SPOT_CLEAR + 2 * Config.RAFT_SPOT_JITTER + Places.StartSpotReach()
	local found: Layout? = nil
	local spacing = Config.RAFT_SLOT_SPACING
	while spacing <= Config.RAFT_SLOT_SPACING_MAX and not found do
		for deg = 0, 85, Config.RAFT_SPOT_TURN_STEP do
			if fits(spacing, math.rad(deg), places, clear) then
				found = { spacing = spacing, turn = math.rad(deg), ok = true }
				break
			end
		end
		spacing += Config.RAFT_SLOT_SPACING_STEP
	end
	local result: Layout = found or { spacing = Config.RAFT_SLOT_SPACING_MAX, turn = 0, ok = false }
	if not result.ok then
		warn("[RaftSpots] no grid keeps rafts out of every place; using the widest one")
	end
	layout = result
	return result
end

-- Grid centre of spot `slot` (0-based), before the nudge. Slots past Count() (a full server) go on in more columns.
function RaftSpots.Position(slot: number): Vector2
	local n = RaftSpots.Side()
	local l = RaftSpots.Layout()
	return point(math.floor(slot / n), slot % n, l.spacing, l.turn)
end

-- Min and max X/Z any raft core can have (with the nudge).
function RaftSpots.Bounds(): (Vector2, Vector2)
	local j = Config.RAFT_SPOT_JITTER
	local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for slot = 0, RaftSpots.Count() - 1 do
		local p = RaftSpots.Position(slot)
		lo = Vector2.new(math.min(lo.X, p.X), math.min(lo.Y, p.Y))
		hi = Vector2.new(math.max(hi.X, p.X), math.max(hi.Y, p.Y))
	end
	return lo - Vector2.new(j, j), hi + Vector2.new(j, j)
end

return RaftSpots
