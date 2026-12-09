--!strict
-- Where rafts start (brother A 2026-12-09: "not completely random but random raft spot down locations").
-- A square grid of spots, big enough for every player of the server (one raft each at worst), centred on Z = 0 and
-- starting at X = 0. RaftService takes a random free spot and nudges it by up to RAFT_SPOT_JITTER; SeaService fills
-- water over Bounds(). Same on server and client.

local Players = game:GetService("Players")
local Config = require(script.Parent:WaitForChild("Config"))

local RaftSpots = {}

function RaftSpots.Side(): number
	return math.max(1, math.ceil(math.sqrt(math.max(1, Players.MaxPlayers))))
end

function RaftSpots.Count(): number
	local n = RaftSpots.Side()
	return n * n
end

-- Grid centre of spot `slot` (0-based), before the nudge.
function RaftSpots.Position(slot: number): Vector2
	local n = RaftSpots.Side()
	local s = Config.RAFT_SLOT_SPACING
	local col, row = slot % n, math.floor(slot / n) % n
	return Vector2.new(col * s, (row - (n - 1) / 2) * s)
end

-- Min and max X/Z any raft core can have (with the nudge).
function RaftSpots.Bounds(): (Vector2, Vector2)
	local n = RaftSpots.Side()
	local s = Config.RAFT_SLOT_SPACING
	local j = Config.RAFT_SPOT_JITTER
	local halfZ = (n - 1) / 2 * s
	return Vector2.new(-j, -halfZ - j), Vector2.new((n - 1) * s + j, halfZ + j)
end

return RaftSpots
