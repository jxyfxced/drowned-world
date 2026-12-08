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

	-- Survival (filled in by SurvivalService work)
	MAX_HEALTH = 100,
	MAX_HUNGER = 100,
	MAX_THIRST = 100,
}

return Config
