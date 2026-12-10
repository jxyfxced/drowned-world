--!strict
-- The movie town's street widths (A-AI, 2026-12-09; brother A: "wider street, bigger construction, so characters look
-- normal in the environment"). Palm Street was 14 studs wide (2.5 people); a real two-lane street with parking is about
-- 10 m = 32 studs. The town is still laid out in its old numbers; this maps a stage x across to the wide street, and
-- the set builder (CutsceneSets, Town only) and the movie cameras (Cutscenes, the Town scene) both use it, so people,
-- props and cameras move together.
--   |x| <= 7.25   the road         -> stretched to |x| <= ROAD
--   7.25 .. 8.5   the curb strip   -> stretched to ROAD .. ROAD + 4 (lamps, hydrants, trash cans)
--   beyond 8.5    sidewalk, shops, houses, back streets -> moved out by SHIFT (sizes kept)
-- The beach walk, the sand and the sea (z < BEACH_Z) keep their old x.
local TownWide = {}

TownWide.ROAD = 16
TownWide.SHIFT = 11.5
TownWide.BEACH_Z = -22

function TownWide.X(x: number, z: number): number
	if z < TownWide.BEACH_Z then
		return x
	end
	local a = math.abs(x)
	local r
	if a <= 7.25 then
		r = a * (TownWide.ROAD / 7.25)
	elseif a <= 8.5 then
		r = TownWide.ROAD + (a - 7.25) * 3.2
	else
		r = a + TownWide.SHIFT
	end
	return if x < 0 then -r else r
end

function TownWide.P(v: Vector3): Vector3
	return Vector3.new(TownWide.X(v.X, v.Z), v.Y, v.Z)
end

return TownWide
