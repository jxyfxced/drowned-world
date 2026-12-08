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

	-- Floating debris + hook (DebrisService). Debris drifts with the current past every raft.
	DEBRIS_PER_RAFT = 6, -- most loose debris near one raft at a time
	DEBRIS_SPAWN_INTERVAL = 3, -- seconds between spawn checks
	DEBRIS_SPAWN_UPSTREAM = 70, -- studs up-current from the raft core where debris appears
	DEBRIS_SPAWN_SPREAD = 25, -- studs sideways (either side) of the raft core
	DEBRIS_DESPAWN_DOWNSTREAM = 80, -- studs down-current from the core where debris is removed
	DEBRIS_DRIFT_SPEED = 2.5, -- studs per second
	DEBRIS_CURRENT_DIRECTION = Vector3.new(1, 0, 0.35), -- the current (flattened and normalised in code)
	DEBRIS_FLOAT_OFFSET = -0.3, -- studs above/below the raft deck height
	DEBRIS_TYPES = { -- Weight = how often it appears; Min..Max = how many of the item one piece gives
		Plank = { Weight = 50, Min = 1, Max = 3 },
		Plastic = { Weight = 30, Min = 1, Max = 2 },
		Scrap = { Weight = 20, Min = 1, Max = 1 },
	},
	HOOK_RANGE = 35, -- studs: farthest debris a player can hook
	HOOK_COOLDOWN = 0.5, -- seconds between hook requests from one player
	HOOK_PULL_SPEED = 14, -- studs per second the hooked debris moves toward the player
	HOOK_CATCH_DISTANCE = 5, -- studs: debris this close is caught
	HOOK_MAX_PULL_SECONDS = 6, -- give up (debris floats free) after this long

	-- Inventory (InventoryService). Items are Player attributes "Item_<Name>".
	INVENTORY_MAX_PER_ITEM = 999,
}

return Config
