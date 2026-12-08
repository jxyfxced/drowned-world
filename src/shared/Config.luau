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

	-- Raft (RaftService). One flat grid layer; cell (0, 0) is the core.
	RAFT_CELL_SIZE = 4, -- studs per grid cell
	RAFT_PIECE_THICKNESS = 1, -- studs
	RAFT_DECK_Y = 0, -- world height of the deck's centre (sea level until real water exists)
	RAFT_SLOT_SPACING = 300, -- studs between rafts in one server
	RAFT_START_RADIUS = 1, -- starting raft = core + pieces out to this many cells (1 -> 3x3)
	RAFT_MAX_RADIUS = 12, -- no piece further than this many cells from the core
	RAFT_REACH = 20, -- studs: max distance from a player to a cell they build on or repair
	RAFT_ACTION_COOLDOWN = 0.25, -- seconds between a player's raft actions
	RAFT_REPAIR_AMOUNT = 25, -- health restored per repair
	RAFT_PIECES = {
		Core = { MaxHealth = 500 }, -- never destroyed and never removed (design.md §5)
		Foundation = { MaxHealth = 100 },
	},

	-- Crews (CrewService). Crew size is CREW_SIZE above.
	CREW_INVITE_SECONDS = 60, -- an invite can be accepted for this long
	CREW_REQUEST_COOLDOWN = 0.5, -- seconds between crew requests from one player
	CREW_RESPAWN_MOVE_DELAY = 0.1, -- wait after spawn before moving a crewmate onto the crew raft
}

return Config
