--!strict
-- Tunable numbers for the whole game. Draft values: change them after playtests.

local Config = {
	-- Time
	DAY_SECONDS = 180, -- daylight length in real seconds
	NIGHT_SECONDS = 60, -- night length in real seconds
	TOTAL_DAYS = 500, -- reach the Last City on this day
	ACT_LENGTH_DAYS = 100, -- a harbor save every 100 days

	-- Groups
	CREW_SIZE = 4,
	ALLIANCE_MAX_CREWS = 2,

	-- Survival (SurvivalService). One day+night = 240 s.
	MAX_HEALTH = 100,
	MAX_HUNGER = 100,
	MAX_THIRST = 100,
	HUNGER_DRAIN_PER_SEC = 100 / 480, -- full -> empty in 2 days
	THIRST_DRAIN_PER_SEC = 100 / 240, -- full -> empty in 1 day
	STARVE_DAMAGE_PER_SEC = 2, -- per empty meter (hunger and thirst stack)
	HEALTH_REGEN_PER_SEC = 0.5, -- only while hunger and thirst are both above the threshold
	REGEN_THRESHOLD = 0.5, -- fraction of max
	SURVIVAL_TICK_SECONDS = 1,

	-- Crews (CrewService). Crew size is CREW_SIZE above.
	CREW_INVITE_SECONDS = 60, -- an invite can be accepted for this long
	CREW_REQUEST_COOLDOWN = 0.5, -- seconds between crew requests from one player
	CREW_RESPAWN_MOVE_DELAY = 0.1, -- wait after spawn before moving a crewmate onto the crew raft
}

return Config
