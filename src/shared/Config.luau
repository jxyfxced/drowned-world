--!strict
-- Tunable numbers for the whole game. Draft values: change them after playtests.

local Config = {
	-- Time
	DAY_SECONDS = 180, -- daylight length in real seconds
	NIGHT_SECONDS = 90, -- night length in real seconds (A-AI 2026-12-10: was 60; the hits run 3 min day + 1.5 min night)
	-- Night call (NightCall.client, A-AI 2026-12-10): a dusk edge cue (EdgeWarn) + horn, and an "Add wood" arrow over your campfire
	-- while night is near, the fire won't last till dawn (fuel < LowShare x what it needs) AND it goes out within
	-- SoonSeconds at the night burn (2026-12-11: only when it's really close to out).
	-- No damage while watching (GearService.IsSafe): a run start is safe this long (opening movie + goals + wake-up run on
	-- the client, ~70 s for a first run), and every server movie ends with CUTSCENE_SAFE_AFTER more.
	RUN_START_SAFE_SECONDS = 75,
	SPAWN_SAFE_SECONDS = 15, -- after every spawn nothing can hurt you (brother A 2026-12-11; GearService.IsSafe)
	CUTSCENE_SAFE_AFTER = 4,
	-- Multiplayer boss phasing & anti-griefing (BossPhaseView.client, GearService)
	BOSS_PHASING = {
		Enabled = true,
		PostBossShieldSeconds = 15,
		SoulTransparency = 0.68,
		OutsiderTransparency = 0.72,
		TelegraphGhostTransparency = 0.88,
		SoulFillColor = Color3.fromRGB(150, 162, 176),
		SoulOutlineColor = Color3.fromRGB(222, 230, 240),
		ShieldColor = Color3.fromRGB(110, 225, 255),
		ArenaRadius = 135,
	},
	-- Hidden developer readout (DevReadout.client): tap the Day label Taps times within TapWindow seconds, or Ctrl+Shift+F.
	DEV_READOUT = { Taps = 5, TapWindow = 3, Every = 0.5 },
	-- FxCull.client (A-AI 2026-12-10, FPS): sparkles/bubbles in these workspace folders only run within Distance studs of
	-- your camera (they were ~180 emitters all over the map: 27 fps -> 36 fps in Studio with them off).
	FX_CULL = { Distance = 160, LiteShare = 0.5, Every = 0.5, Folders = { "Chests", "SeaLoot", "AirVents", "NeonBoss" } }, -- LiteShare: x Distance once LiteMode is on
	NIGHT_CALL = { WarnSeconds = 20, ArrowSeconds = 30, BannerSeconds = 5, LowShare = 0.9, SoonSeconds = 40 }, -- BannerSeconds: how long the dusk edge cue stays
	TOTAL_DAYS = 500, -- reach the Last City on this day
	ACT_LENGTH_DAYS = 100, -- a harbor save every 100 days

	-- Groups
	CREW_SIZE = 5, -- used only when CREW_SIZE_SERVER_MAX is false: a 🔒 Private run (you + friends) and invites (brother A 2026-12-11: "x/5 private")
	-- Brother A 2026-12-10: "multiplayer done bigger than private, enough for 25 players". A 🌊 Everyone run sails as
	-- ONE crew of up to this many (one raft, one town); the place's server size should be 25 too (brothers: Game
	-- Settings > Places > Server size, a publish step).
	-- 2026-12-12 brother A: no auto crews. The Everyone pad no longer makes one crew (CrewService.SetMax unused now).
	EVERYONE_CREW_SIZE = 25,
	START_FLOORS = 2, -- every player sets out with 2 Floors in hand (brother A 2026-12-09)
	CREW_SIZE_SERVER_MAX = false, -- 2026-12-10 brother A asked "should we reduce players each run": back to crews of CREW_SIZE (the Everyone pad sails a full server as several boats). Before: brother A 2026-12-09: "lobby ... should be max amount for multiplayer server": a crew can be the whole server (Players.MaxPlayers)
	ALLIANCE_MAX_CREWS = 2,

	-- Survival (SurvivalService). One day+night = 240 s.
	MAX_HEALTH = 115, -- was 100; brother A 2026-12-10 "make it a bit harder to die just a bit" (+15%: every hit, fall and starve tick is ~13% less of you)
	MAX_HUNGER = 100,
	MAX_THIRST = 100,
	HUNGER_DRAIN_PER_SEC = 100 / 480, -- full -> empty in 2 days
	-- Thirst (brother A 2026-12-11: "thirst kills too quickly for how hard it is to find water"): was 100 / 240 (empty in
	-- 1 day, then 2 health a second); now empty in 2 days like hunger, and an empty thirst bar hurts half as fast.
	THIRST_DRAIN_PER_SEC = 100 / 480, -- full -> empty in 2 days
	THIRST_DAMAGE_MULT = 0.5, -- share of STARVE_DAMAGE_PER_SEC an empty thirst bar does
	STARVE_DAMAGE_PER_SEC = 2, -- per empty meter (hunger and thirst stack)
	HEALTH_REGEN_PER_SEC = 0.5, -- only while hunger and thirst are both above the threshold
	REGEN_THRESHOLD = 0.5, -- fraction of max
	SURVIVAL_TICK_SECONDS = 1,
	-- Easy early food and water (EarlyFoodService; brother A 2026-12-12: "once you get hungry it's very hard to get food
	-- ... too deep to access for a kid", they starved on day 2). On run days 1..Days, when your hunger or thirst falls
	-- under HungryAt (share of max), a snack crate washes up on your raft's deck: one tap eats and drinks (Hunger /
	-- Thirst points). At most one crate per player; the next one comes Every seconds after one was taken. An arrow on
	-- the screen edge points at it (KidTips.client). Reach = studs the server allows the tap from.
	EARLY_FOOD = { Days = 3, HungryAt = 0.6, Hunger = 45, Thirst = 50, Every = 25, CheckSeconds = 2, Reach = 14 },
	-- Kid tips (KidTips.client; brother A 2026-12-12): one short tip the first time something happens, each once.
	-- HomeFar = studs from your raft before an edge arrow points home. DownSeconds: see DOWNED.Seconds.
	KID_TIPS = { Seconds = 5, HomeFar = 90 },
	-- Why each starter job matters (index = OBJECTIVE_STEPS step), shown once as a tip when the step comes up.
	OBJECTIVE_WHY = {
		[1] = "🌲 Planks build and fix your raft",
		[2] = "🔥 Fire keeps night monsters away",
		[3] = "🐟 A rod gets you food",
		[4] = "🍗 Fish fills your tummy",
		[5] = "🍗 Food keeps you alive",
		[6] = "🏠 A bigger raft fits more stuff",
		[7] = "🌙 Monsters come out at night",
		[8] = "🔥 Bigger fire = better crafting",
		[9] = "📋 It shows who needs help",
		[10] = "🗺 New places have loot",
		[11] = "🏠 Saved people help your raft",
	} :: { [number]: string },
	-- Why each danger matters (EdgeWarn cue id), shown once the first time that warning shows.
	DANGER_WHY = {
		Glowjaw = "👀 It hates light. Go to the fire!",
		GlowjawLight = "🔥 Stand in the light!",
		NightFire = "🔥 Feed the fire! Light keeps you safe",
		Alien = "🛸 Aliens! Hit them back!",
		Raid = "🚤 Raiders want your stuff. Guard it!",
		BossAngry = "💢 Dodge the red, then hit!",
		AirLow = "🫧 No air soon! Swim up!",
		BoatSlow = "💥 Too fast! Slow down",
	} :: { [string]: string },
	-- Why each place matters (place Title from ACT1_PLACES), shown once the first time you reach it.
	PLACE_WHY = {
		["Sunny Bay Gas"] = "⛽ Snacks and scrap inside",
		["Splash Cove"] = "💦 Snacks and water up top",
		["Gator Golf"] = "⛳ Loot in the ticket booth",
		["Sunny Bay Pier"] = "🐟 Grilled fish and good fishing",
		["Palm Street"] = "🏡 Family kitchens: food inside",
		["Seashell Apartments"] = "🏢 Big Sal guards aid crates",
		["Sunny Bay Bus Yard"] = "🚌 Scrap and tools here",
		["Sunny Bay Mall"] = "🛍️ Food court and lots of loot",
		["Sunny Bay Elementary"] = "🏫 Search the classrooms",
		["Seabreeze Hotel"] = "🌻 Rooftop garden food",
		["Sunny Bay Fire Station"] = "🚒 Firefighters' kitchen: stew",
		["Sunny Bay Clinic"] = "🏥 Medkits to heal",
		["Sunny Bay SuperMart"] = "🛒 Food on the shelves",
		["Deepwell Rig 7"] = "🛢️ Where the flood began...",
	} :: { [string]: string },
	-- Mom's story (docs/story.md "Mom's story"; brother A 2026-12-12 "Mix 1 and 2"). She is safe in the Last City and
	-- calls on its radio (Config.VOICES.Mom). Lines: at most ~8 easy words; {kid} etc. follow the story voice.
	-- Calls: [kid tip id] = Mom's line, said instead of that tip (KidTips.client): the same "why", in her voice.
	-- Trail: [place Title] = the thing she left there (Icon, Thing = the card's words, Line = her radio line). Shown
	-- when the crew reaches the place (DiscoveryService counts them on the raft: attribute "MomTrail"; MomTrail.client).
	-- Done = her line when the whole trail is found. CardSeconds = how long the keepsake card stays.
	MOM = {
		Calls = {
			Night = "Night now. Stay by the fire, my {kid}!",
			Why2 = "Keep your fire going. Monsters hate light!",
			Why3 = "Make a fishing rod. You need food!",
			Why4 = "Eat your fish, sweetie. Stay strong!",
			Why10 = "Find new places. I left you signs!",
		} :: { [string]: string },
		Trail = {
			["Palm Street"] = { Icon = "📝", Thing = "Mom's note ❤", Line = "I came back home for you!" },
			["Sunny Bay Pier"] = { Icon = "🧣", Thing = "Mom's scarf!", Line = "I tied my scarf there for you!" },
			["Sunny Bay Clinic"] = { Icon = "📷", Thing = "A photo of you two!", Line = "Keep our photo safe for me!" },
			["Seabreeze Hotel"] = { Icon = "🪧", Thing = "MOM WAS HERE ❤", Line = "I painted that sign for you!" },
			["Sunny Bay Mall"] = { Icon = "👒", Thing = "Mom's sun hat!", Line = "My hat! Our boat stopped there." },
			["Sunny Bay Fire Station"] = { Icon = "🔑", Thing = "Your house key!", Line = "Our key! We'll find a new home." },
		} :: { [string]: { Icon: string, Thing: string, Line: string } },
		Done = "You found them all! I'm so proud!",
		CardSeconds = 4,
	},

	-- Raft (RaftService). One flat grid layer; cell (0, 0) is the core.
	RAFT_CELL_SIZE = 12, -- studs per grid cell: one piece = the old spawn square (brother A, 2026-12-09: pieces were far too small)
	RAFT_PIECE_THICKNESS = 1, -- studs
	RAFT_KEEL_DEPTH = 4, -- studs of unseen skirt under each floor piece: surface swimmers bump the edge, never slide under
	RAFT_DECK_Y = 0, -- world height of the deck's centre (sea level until real water exists)
	RAFT_SLOT_SPACING = 1200, -- wide studs separation between crew raft spawns across the giant map
	-- Raft spots (brother A 2026-12-09: "not completely random but random raft spot down locations"): a square grid of
	-- spots big enough for every player of the server, centred on Z = 0; each new raft takes a random free spot, nudged
	-- up to RAFT_SPOT_JITTER studs so the grid doesn't show (RaftSpots.luau).
	RAFT_SPOT_JITTER = 40, -- B-AI 2026-12-10: was 70; smaller so the spots fit in the towns' gaps (below)
	-- B-AI 2026-12-10 (A-AI's OK): each crew's town reaches 800 out, so a neighbour's raft must sit in the gaps: no raft
	-- spot (nudge included) within RAFT_SPOT_CLEAR of a place centre of another raft. RaftSpots turns the grid
	-- (RAFT_SPOT_TURN_STEP degrees at a time) and spreads it from RAFT_SLOT_SPACING up to RAFT_SLOT_SPACING_MAX
	-- (RAFT_SLOT_SPACING_STEP at a time) and keeps the first grid that fits.
	RAFT_SPOT_CLEAR = 260, -- wide open-water clearance so rafts never spawn inside expanded biomes or structures
	-- Where in its own town a raft starts (Places.StartSpots; brother A 2026-12-10: "random every run with 25 other
	-- spots"): a START_SPOT_GRID x START_SPOT_GRID grid START_SPOT_SPACING studs apart round the town centre, kept
	-- START_SPOT_PLACE_CLEAR from every place centre, the START_SPOT_COUNT nearest the middle. One is picked at random.
	-- Downed, not dead (DownedService; brother A 2026-12-10): at 0 health you lie still with a red skull over you. A
	-- crewmate holds "Revive" (ReviveHold s) to stand you up with ReviveHealth of your health (anyone else needs a Medkit);
	-- a 💉 Revive Shot (at most one per server, ShotChance, ShotAppearsAfter s in) gets you up yourself in ShotSeconds;
	-- after Seconds you wake on your raft. Spectate shows crewmates, friends and anyone within SpectateReach studs.
	DEATH_BAG = { Seconds = 120 }, -- a fully dead player's sack lies where they fell this long (DownedService)
	DOWNED = { Seconds = 20, ReviveHold = 2, ReviveHealth = 0.5, ReviveReach = 10, ShotSeconds = 1.6, ShotAppearsAfter = 45, ShotChance = 0.5, SpectateReach = 250,
		FallSeconds = 0.8, -- the fall onto your back when you go down (Downed.client: knees give, tip back, bounce, go limp)
		ShotBoostSeconds = 8, ShotBoostSpeed = 1.35, -- the Revive Shot (our stim): after it you run this much faster for a bit
	},
	-- Self-revive for Robux (boss 2026-12-14: "self revive is with robux too and do both"): a "Revive" tile on the downed
	-- screen prompts this Developer Product (ReceiptService handles the purchase). The OWNER must create the developer
	-- product on the Creator Hub (Monetization > Developer Products) and paste its id here. 0 = the tile is hidden.
	SELF_REVIVE_PRODUCT_ID = 3747213767,
	GAME_PASSES = { DoublePearls = 2124260507, VipSupporter = 2124199452 },
	-- Bought it but were no longer down when the receipt came (the timer ran out, a crewmate got you up): the revive
	-- can't be given, so you get these coins instead of nothing (Robux are not refundable from the game).
	SELF_REVIVE_FALLBACK_COINS = 100,
	-- First / Third person (Settings panel 🎥 or R3 on a controller, CameraView.client). Third person: the camera starts
	-- DefaultZoom studs back and never goes closer than ThirdMinZoom (brother A 2026-12-12: "too close"). MaxZoom is how
	-- far anyone can scroll / pinch out, on every device ("limit it perfectly"); scripted cameras ignore it.
	CAMERA_VIEW = { ThirdMinZoom = 10, DefaultZoom = 16, MaxZoom = 40, FirstMinZoom = 0.5 },
	-- First-person life (FirstPersonArms.client; brother A 2026-12-12: "first person to have its own realistic movements,
	-- not stiff ... boat handle, fighting animations, seeing hands"). Your own arms (skin + shirt sleeves) in front of the
	-- camera, on this screen only. All motion is springs and eased curves (frame-rate independent). Distances in studs,
	-- angles in degrees. Calm = the player's Roblox "Reduce motion" setting, or LessMotion = true for everyone: the camera
	-- then keeps only CalmScale of its bob / tilt / tumble (the hands still move).
	FP_VIEW = {
		Enabled = true,
		LessMotion = false,
		CalmScale = 0,
		Stiff = 11, Damp = 0.72, -- how fast the hands move to a new hold (spring speed, 1 = no bounce)
		JoltStiff = 16, JoltDamp = 0.45, -- recoil / hits / landings: a quicker spring with a little bounce
		BobWalk = 0.045, BobRun = 0.08, BobRoll = 0.5, StepLength = 5.2, -- camera bob per step (studs walked per step pair)
		ArmBob = 2.2, -- the hands bob this many times the camera's bob
		Sway = 0.0012, SwayMax = 0.16, -- the hands lag a turn (studs per degree/s, at most)
		StrafeRoll = 1.2, -- camera roll when walking sideways
		LandDip = 0.28, LandHard = 28, -- dip on landing (studs) when falling faster than LandHard studs/s
		Breath = 0.012, BreathRate = 0.22, -- idle breathing (studs, breaths per second)
		BoatLean = 3.5, BoatRock = 0.4, -- camera roll on a boat: into hard turns (degrees) and this share of the boat's own rock
		BumpJolt = 14, -- a boat's sudden up/down change (studs/s in one frame) that makes the hands brace
		RollTumble = 38, -- camera pitch dip of the dodge roll
		GunKick = 2.2, -- camera kick up per shot
		-- Arm size (1 = life size; smaller sits in the lower corners like a normal first-person game) and where the
		-- right shoulder is from the eyes (the left is mirrored).
		-- ArmScale = arm length, ArmThick = arm (sleeve) thickness, HandScale = hands, HeldScale = what they hold (HeldBundle: a loose bundle like the net).
		-- 2026-12-12 (boss phone test: "spread the hands further apart, less close to the centre"): hands out wider
		-- (Empty / Melee / Kit / Seat x ~0.5 -> ~1.0, shoulders 1.05 -> 1.6). Fists kept (they hold things; an open
		-- hand reads as a paddle at phone size).
		-- Natural bent-elbow first-person rig: closer shoulders + full arm length so 2-bone IK never hyper-extends stiffly
		ArmScale = 0.72, ArmThick = 0.56, HandScale = 0.76, HeldScale = 0.50, HeldBundle = 0.40, Shoulder = Vector3.new(1.12, -1.08, 0.22),
		-- Hand holds: wrist spot in front of the eyes (x right, y up, z back) and the hand's turn (pitch, yaw, roll).
		Poses = {
			Empty = { R = Vector3.new(0.84, -0.54, -1.06), Rr = Vector3.new(-12, 48, 22), L = Vector3.new(-0.84, -0.54, -1.06), Lr = Vector3.new(-12, -48, -22) },
			Melee = { R = Vector3.new(0.82, -0.52, -1.08), Rr = Vector3.new(-26, 32, 12), L = Vector3.new(-0.86, -0.56, -1.02), Lr = Vector3.new(-10, -48, -22) },
			Gun = { R = Vector3.new(0.54, -0.52, -1.16), Rr = Vector3.new(0, 0, 0), L = Vector3.new(-0.08, -0.46, -1.42), Lr = Vector3.new(12, 28, -62) },
			Kit = { R = Vector3.new(0.75, -0.46, -0.95), Rr = Vector3.new(-45, 15, 30), L = Vector3.new(-0.95, -0.56, -1.05), Lr = Vector3.new(-10, -55, -25) },
			Carry = { R = Vector3.new(0.38, -0.38, -1.15), Rr = Vector3.new(-10, 0, 80), L = Vector3.new(-0.38, -0.38, -1.15), Lr = Vector3.new(-10, 0, -80) },
			Bino = { R = Vector3.new(0.14, -0.18, -0.6), Rr = Vector3.new(-70, 0, 10), L = Vector3.new(-0.14, -0.18, -0.6), Lr = Vector3.new(-70, 0, -10) },
			Seat = { R = Vector3.new(0.9, -0.56, -0.95), Rr = Vector3.new(-35, 20, 40), L = Vector3.new(-0.9, -0.56, -0.95), Lr = Vector3.new(-35, -20, -40) },
			-- climbing out of the water (ClimbOut.client): both hands forward on the edge, pushing down
			ClimbOut = { R = Vector3.new(0.45, -0.55, -1.25), Rr = Vector3.new(-80, 10, 10), L = Vector3.new(-0.45, -0.55, -1.25), Lr = Vector3.new(-80, -10, -10) },
		},
		-- What a hand holds (knife, axe, rod...; not guns, not the net bundle) points this way in camera space at the
		-- Melee hold: forward, out to its own side and a little down, so it never stands up through the middle of the
		-- screen; then it turns with the hand (swings). HeldTilt = share of that turn used (0 = the weld's own angle).
		-- (perspective: a blade pointing along the line from the eye to the fist hides behind the fist, so it points mostly out to the side)
		HeldAim = Vector3.new(0.85, 0.1, -0.5), HeldTilt = 1,
		HeldBundleTurn = Vector3.new(140, -20, 25), -- the net bundle: leans out to the side and forward (was 160, -20, -25: upright)
		-- Boat controls: Dinghy = outboard tiller, Jet Ski = handlebars, Airboat = wheel. HelmTurn = how far at full steer
		-- (tiller: studs sideways; bars and wheel: degrees).
		Helm = { Dinghy = "Tiller", JetSki = "Bars", Airboat = "Wheel" },
		HelmTurn = { Tiller = 0.28, Bars = 22, Wheel = 55 },
		-- where the controls sit in front of the eyes (x right, y up, z back); both hands grip them and turn with them
		-- 2026-12-14 (boss: "handle isn't even the same handle", hands read as dark wedges): the controls are the boat's
		-- own (shared HelmLook: chrome bar, rubber grips, clamp, gauge), wider and lower so the grips sit where the hands
		-- rest when walking (x ~0.85) and the sleeves stay in the corners; fists close round the grips with fingers.
		HelmAt = { Bars = Vector3.new(0, -0.64, -1.3), Wheel = Vector3.new(0, -0.88, -1.3), Tiller = Vector3.new(0.8, -0.74, -1.0) },
		HelmFistTilt = { Bars = -35, Wheel = -30, Tiller = -30 }, -- degrees the fist leans over its grip (fingers forward-down)
		-- the controls' colours per boat (match the boat mesh): Body = cowl / stem / hub, Trim = gauge / switch pods
		HelmLook = {
			JetSki = { Body = Color3.fromRGB(255, 205, 40), Trim = Color3.fromRGB(30, 120, 220) },
			Airboat = { Body = Color3.fromRGB(255, 140, 40), Trim = Color3.fromRGB(30, 170, 160) },
			Dinghy = { Body = Color3.fromRGB(220, 60, 50), Trim = Color3.fromRGB(245, 245, 240) },
			Default = { Body = Color3.fromRGB(255, 205, 40), Trim = Color3.fromRGB(30, 120, 220) },
		},
		SwimRate = 0.55, -- strokes per second at swim speed (slower when floating still)
		ClimbStep = 2.2, -- studs climbed per hand-over-hand pair
	},
	-- Controller menus open only when you HOLD their button this long (a ring fills on the hint); a tap does nothing.
	-- Sprint button pressed twice this fast = the dodge roll (Shift Shift / L3 L3 / phone 🏃 🏃).
	CONTROLS = { MenuHoldSeconds = 0.4, DoubleTapSeconds = 0.35 },
	START_SPOT_GRID = 7,
	START_SPOT_SPACING = 80,
	START_SPOT_PLACE_CLEAR = 170,
	START_SPOT_COUNT = 25,
	RAFT_SPOT_TURN_STEP = 5,
	RAFT_SLOT_SPACING_STEP = 10,
	RAFT_SLOT_SPACING_MAX = 4800, -- expanded map: room for wider towns and separated boss lairs
	RAFT_START_PIECES = { { 1, 0 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { 0, 1 }, { 1, -1 }, { -1, -1 } }, -- starter raft = core + hearth + these: a 3x3 square (brother A 2026-12-09: "instead of + wood floor, do a square")
	-- The cooking Pot gets its own floor in the other back corner (brother A 2026-12-10: "move cooking to another part of
	-- raft clearing space"; it stood squeezed by the fire). Fixed like the Hearth; nothing else goes on it.
	RAFT_KITCHEN_CELL = { 1, 1 },
	RAFT_HEARTH_CELL = { -1, 1 }, -- the Campfire floor: a back corner, away from the bench and the spawn spot (brother A 2026-12-10: "move campfire to make beginning raft less clutter"); fixed like the core (SupplyBenchService)
	-- Raft levels (a/raft-levels, boss 2026-12-14: "stairs ... place the same floors on the second floor ... having a
	-- limit"). Level 1 = the floor on the water. Stairs lead up one level; an upper Floor needs a floor right under it,
	-- or sits next to one that has (one tile overhang, never floating). Max = levels in all (water + 2 up).
	-- Height = studs from one deck to the next. Rail = rail height on an upper floor's open sides.
	RAFT_LEVELS = { Max = 3, Height = 9, Rail = 3, PostInset = 0.7 },
	RAFT_MAX_RADIUS = 5, -- no piece further than this many cells from the core (5 x 12 = 60 studs)
	-- Crewmates 2, 3, 4... wake on their own new floor here (RaftService spawnCFrame), outside the 3x3 starter square.
	RAFT_CREW_SPAWN_CELLS = { { 0, -2 }, { -2, 0 }, { 2, 0 }, { -2, -1 }, { 2, -1 }, { -2, 1 }, { 2, 1 } },
	RAFT_CORE_SPAWN_OFFSET = Vector3.new(0, 4, 4), -- where players appear on the core: beside the Supply Bench, not on it
	RAFT_REACH = 30, -- studs: max distance from a player to a cell they build on or repair (cells are 12 studs)
	RAFT_ACTION_COOLDOWN = 0.25, -- seconds between a player's raft actions
	RAFT_REPAIR_AMOUNT = 25, -- health restored per repair
	RAFT_REPAIR_COST = { Plank = 1 }, -- items taken per repair (docs/decisions.md)
	-- Build without a Build button (B-AI, brother A 2026-12-09): you craft a piece at the Supply Bench ("Floor"), it sits
	-- in your bag as one stack, the tool bar shows the stack ("Floor ×6"); pick it = hold it = the green ghost, click/tap
	-- the deck to place (RaftBuild.client). RaftService takes the piece's Cost (that 1 item) on place, gives it back on remove.
	-- Order = tool bar order; a stack shows only while you have at least 1. Icon/Label = the tool bar slot.
	BUILD_PIECE_STACKS = {
		{ Piece = "Foundation", Item = "Floor", Icon = "🟫", Label = "Floor" },
		{ Piece = "Reinforced", Item = "Reinforced", Icon = "🧱", Label = "Strong" },
		{ Piece = "Torch", Item = "Torch", Icon = "🔥", Label = "Torch" }, -- goes ON a floor (RaftService "Torch")
		{ Piece = "Lantern", Item = "Lantern", Icon = "🏮", Label = "Lantern" },
		{ Piece = "Stairs", Item = "Stairs", Icon = "🪜", Label = "Stairs" }, -- a/raft-levels: up one level (RAFT_LEVELS)
		{ Piece = "Wall", Item = "Wall", Icon = "🪵", Label = "Wood Wall" }, -- goes ON an edge floor (FLOOR_ADDONS)
		{ Piece = "MetalWall", Item = "MetalWall", Icon = "🔩", Label = "Metal Wall" },
		{ Piece = "Grill", Item = "Grill", Icon = "🔥", Label = "Grill" }, -- machines, crafted at the bench (MACHINES)
		{ Piece = "CrabTrap", Item = "CrabTrap", Icon = "🦀", Label = "Crab Trap" },
		{ Piece = "Magnet", Item = "Magnet", Icon = "🧲", Label = "Magnet" }, -- pulls up scrap (MACHINES.Magnet)
		{ Piece = "PrepBench", Item = "PrepBench", Icon = "🍽️", Label = "Table" }, -- food table by the pot (PREP_BENCH)
		{ Piece = "Lookout", Item = "Lookout", Icon = "🗼", Label = "Tower" },
		{ Piece = "Palisade", Item = "Palisade", Icon = "🛡️", Label = "Fence" }, -- tall log fence, edge floors (PALISADE)
		{ Piece = "Gate", Item = "Gate", Icon = "🚪", Label = "Gate" },
		{ Piece = "UpperDeck", Item = "UpperDeck", Icon = "🪜", Label = "Deck" }, -- raised deck, second level (UPPER_DECK)
		{ Piece = "Flagpole", Item = "Flagpole", Icon = "🚩", Label = "Flag" }, -- crew flag, tap to change it (RAFT_FLAG)
		{ Piece = "Flamingo", Item = "Flamingo", Icon = "🐦", Label = "Flamingo" }, -- decorations (RAFT_DECOR)
		{ Piece = "PalmPot", Item = "PalmPot", Icon = "🌴", Label = "Palm" },
		{ Piece = "BeachChair", Item = "BeachChair", Icon = "⛱️", Label = "Chair" },
		{ Piece = "Planter", Item = "Planter", Icon = "🌱", Label = "Garden" }, -- grows tomatoes (RAFT_GARDEN)
		{ Piece = "RainCatcher", Item = "RainCatcher", Icon = "💧", Label = "Water" }, -- makes drinking water (MACHINES)
		{ Piece = "DeckPump", Item = "DeckPump", Icon = "🚒", Label = "Hose" }, -- raft defenses (DECK_DEFENSE)
		{ Piece = "FlareLauncher", Item = "FlareLauncher", Icon = "🎆", Label = "Flare" },
		-- Modular 100 Days in Sunny Bay Salvage Barge Stations (Raft Level 1-10)
		{ Piece = "MarinaHelm", Item = "MarinaHelm", Icon = "⛵", Label = "Helm" },
		{ Piece = "ScrapCompactor", Item = "ScrapCompactor", Icon = "⚙️", Label = "Compactor" },
		{ Piece = "BlueprintBoard", Item = "BlueprintBoard", Icon = "📋", Label = "Blueprints" },
		{ Piece = "GalleyTripod", Item = "GalleyTripod", Icon = "🍲", Label = "Galley" },
		{ Piece = "CargoContainer", Item = "CargoContainer", Icon = "📦", Label = "Container" },
		{ Piece = "CrewBunk", Item = "CrewBunk", Icon = "🛏️", Label = "Bunk" },
		{ Piece = "VehicleSlipway", Item = "VehicleSlipway", Icon = "🏗️", Label = "Slipway" },
		{ Piece = "RadarTower", Item = "RadarTower", Icon = "📡", Label = "Radar" },
		{ Piece = "MarinaGenerator", Item = "MarinaGenerator", Icon = "⚡", Label = "Generator" },
		{ Piece = "BoathouseCabin", Item = "BoathouseCabin", Icon = "🏠", Label = "Cabin" },
		{ Piece = "ArmoryBench", Item = "ArmoryBench", Icon = "🔫", Label = "Armory" },
		{ Piece = "HarpoonTurret", Item = "HarpoonTurret", Icon = "🔱", Label = "Harpoon T." },
		{ Piece = "PlasmaTurret", Item = "PlasmaTurret", Icon = "⚡", Label = "Plasma T." },
		{ Piece = "MissingBoard", Item = "MissingBoard", Icon = "📋", Label = "Board" }, -- found, not crafted
		{ Piece = "TrophyClaw", Item = "TrophyClaw", Icon = "🦀", Label = "Trophy" }, -- boss trophies (BOSS_TROPHY): won, not crafted
		{ Piece = "TrophyValve", Item = "TrophyValve", Icon = "🔴", Label = "Trophy" },
		{ Piece = "TrophyIggy", Item = "TrophyIggy", Icon = "🦎", Label = "Trophy" },
		{ Piece = "TrophyLid", Item = "TrophyLid", Icon = "📦", Label = "Trophy" },
		{ Piece = "TrophyFin", Item = "TrophyFin", Icon = "🦈", Label = "Trophy" },
		{ Piece = "TrophyNeon", Item = "TrophyNeon", Icon = "💡", Label = "Trophy" },
		{ Piece = "TrophyStop", Item = "TrophyStop", Icon = "🛑", Label = "Trophy" }, -- Big Yellow's Bus Stop Sign
		{ Piece = "TrophyCrown", Item = "TrophyCrown", Icon = "👑", Label = "Trophy" }, -- realism-6 fire bosses
		{ Piece = "TrophyFeather", Item = "TrophyFeather", Icon = "🪶", Label = "Trophy" },
		{ Piece = "TrophyNoDiving", Item = "TrophyNoDiving", Icon = "🐊", Label = "Trophy" }, -- update boss (held: only given when UPDATE_BOSSES is on)
		{ Piece = "TrophyPelican", Item = "TrophyPelican", Icon = "🪶", Label = "Trophy" }, -- update boss (held: only given when UPDATE_BOSSES is on)
		{ Piece = "TrophySail", Item = "TrophySail", Icon = "⛳", Label = "Trophy" }, -- update boss (held: only given when UPDATE_BOSSES is on)
		{ Piece = "TrophyHelmet", Item = "TrophyHelmet", Icon = "🚒", Label = "Trophy" }, -- update boss (held: only given when UPDATE_BOSSES is on)
		{ Piece = "TrophyCart", Item = "TrophyCart", Icon = "🛒", Label = "Trophy" }, -- update boss (held: only given when UPDATE_BOSSES is on)
		{ Piece = "TrophyLantern", Item = "TrophyLantern", Icon = "🏮", Label = "Trophy" }, -- update boss (held: only given when UPDATE_BOSSES is on)
		{ Piece = "TrophyTag", Item = "TrophyTag", Icon = "🐉", Label = "Trophy" },
	},
	-- Things built ON a floor (brother A 2026-12-10: "machines etc based on fire level to build better base and walls
	-- and stairs, not too much, no ceilings, popular amounts"). Raft piece attribute "Addon" = kind (RaftService).
	-- Wall: a half wall (jump over it) on every side of that floor that faces the water; the floor takes WallDamage x
	-- the hits. Lookout: a tower: stairs up to a railed top deck (Height studs over the deck). Tier is on the recipe.
	FLOOR_ADDONS = {
		-- a/raft-levels (boss 2026-12-14 "wood and metal" walls): both are full plank / tin walls (were 3.4 half walls).
		Wall = { Height = 7, WallDamage = 0.5, Edge = true }, -- Wood Wall
		MetalWall = { Height = 7, WallDamage = 0.25, Edge = true, Metal = true }, -- corrugated tin on steel posts
		-- Stairs: up one level (RAFT_LEVELS). They rise the way you face; you step off at the top onto the next floor.
		Stairs = { Stairs = true, MaxPerRaft = 6 },
		-- Machines crafted at the bench and placed like the Rain Catcher (no build board by the fire, boss 2026-12-14).
		Grill = { Machine = "Grill", MaxPerRaft = 2 },
		CrabTrap = { Machine = "CrabTrap", MaxPerRaft = 3 },
		Magnet = { Machine = "Magnet", MaxPerRaft = 2 },
		PrepBench = { PrepBench = true, MaxPerRaft = 2 }, -- food table: the pot sets bowls on it (PREP_BENCH)
		Lookout = { Height = 10, MaxPerRaft = 2 },
		-- B-AI (brother B 2026-12-10: "more like 100 Days at Sea, with building"): a fort. Palisade = a tall fence of
		-- sharpened logs on the water sides of an edge floor (can't jump it); Gate = the same with a walk-through gap in
		-- the middle of each side so the crew still gets to the water. Look in PALISADE.
		Palisade = { Height = 8, WallDamage = 0.3, Edge = true, Palisade = true },
		Gate = { Height = 8, WallDamage = 0.6, Edge = true, Palisade = true, Gap = 4.6 },
		-- B-AI (same ask): a second level. A plank deck on posts over one floor, ladder up; decks side by side join
		-- into one big upper floor (rails only on open sides, one ladder per group). Look in UPPER_DECK.
		UpperDeck = { Upper = true, MaxPerRaft = 6 },
		-- B-AI ("Show off" row: raft flags): a tall pole with the crew's flag; any crewmate taps "Change flag" for the
		-- next design. Look in RAFT_FLAG.
		Flagpole = { Flag = true, MaxPerRaft = 2 },
		Flamingo = { Decor = true, MaxPerRaft = 3 }, -- decorations: look only, see RAFT_DECOR
		PalmPot = { Decor = true, MaxPerRaft = 3 },
		BeachChair = { Decor = true, MaxPerRaft = 3 },
		Planter = { Decor = true, Garden = true, MaxPerRaft = 4 }, -- raft garden: see RAFT_GARDEN
		-- The water maker (brother A 2026-12-11: "something to make waters can be crafted like a dispenser"): crafted,
		-- sits in the bag, placed on one floor; MachineService turns it into a working Rain Catcher (MACHINES).
		RainCatcher = { Machine = "RainCatcher", MaxPerRaft = 2 },
		-- Raft defenses salvaged from Sunny Bay (DECK_DEFENSE, DeckDefenseService): bolted to one floor, a crewmate uses them.
		DeckPump = { Defense = "Pump", MaxPerRaft = 2 },
		FlareLauncher = { Defense = "Flare", MaxPerRaft = 2 },
		-- Modular Sunny Bay Salvage Barge Stations (StationModels + RaftService)
		MarinaHelm = { Station = true, UpperAllowed = true, MaxPerRaft = 2 },
		ScrapCompactor = { Station = true, MaxPerRaft = 2 },
		BlueprintBoard = { Station = true, MaxPerRaft = 2 },
		GalleyTripod = { Station = true, MaxPerRaft = 2 },
		CargoContainer = { Station = true, MaxPerRaft = 3 },
		CrewBunk = { Station = true, MaxPerRaft = 3 },
		VehicleSlipway = { Station = true, MaxPerRaft = 2 },
		RadarTower = { Station = true, MaxPerRaft = 1 },
		MarinaGenerator = { Station = true, MaxPerRaft = 2 },
		BoathouseCabin = { Station = true, MaxPerRaft = 2 },
		ArmoryBench = { Station = true, MaxPerRaft = 2 },
		HarpoonTurret = { Station = true, Turret = true, UpperAllowed = true, MaxPerRaft = 4 },
		PlasmaTurret = { Station = true, Turret = true, UpperAllowed = true, MaxPerRaft = 4 },
		-- The MISSING board (brother A 2026-12-11: "an item you pick up into your backpack, then go to base and place on
		-- a floor, takes up one floor"): found by the gas station, placed like any piece, picked up again to move it.
		MissingBoard = { Board = true, MaxPerRaft = 1 },
		-- B-AI ("Show off" row: boss trophy on the raft): won by beating a boss (TrophyService), placed like a decoration.
		TrophyClaw = { Trophy = true, MaxPerRaft = 1 },
		TrophyValve = { Trophy = true, MaxPerRaft = 1 },
		TrophyIggy = { Trophy = true, MaxPerRaft = 1 },
		TrophyLid = { Trophy = true, MaxPerRaft = 1 },
		TrophyFin = { Trophy = true, MaxPerRaft = 1 },
		TrophyNeon = { Trophy = true, MaxPerRaft = 1 },
		TrophyStop = { Trophy = true, MaxPerRaft = 1 },
		TrophyCrown = { Trophy = true, MaxPerRaft = 1 },
		TrophyFeather = { Trophy = true, MaxPerRaft = 1 },
		TrophyNoDiving = { Trophy = true, MaxPerRaft = 1 },
		TrophyPelican = { Trophy = true, MaxPerRaft = 1 },
		TrophySail = { Trophy = true, MaxPerRaft = 1 },
		TrophyHelmet = { Trophy = true, MaxPerRaft = 1 },
		TrophyCart = { Trophy = true, MaxPerRaft = 1 },
		TrophyLantern = { Trophy = true, MaxPerRaft = 1 },
		TrophyTag = { Trophy = true, MaxPerRaft = 1 },
		TrophySantaHat = { Trophy = true, MaxPerRaft = 1 },
	},
	-- Palisade / Gate look (B-AI; FLOOR_ADDONS Palisade/Gate, RaftService buildAddon). Plain parts, our own look: logs
	-- standing side by side, each a little taller or shorter, a pointed tip, two cross-beams on the deck side.
	PALISADE = {
		LogWidth = 1.25, -- studs per log along the edge (12-stud side = 9 logs)
		HeightJitter = 0.7, -- +- studs so the top is ragged
		Log = Color3.fromRGB(150, 98, 58),
		LogDark = Color3.fromRGB(112, 72, 42),
		Beam = Color3.fromRGB(120, 80, 48),
	},
	-- Upper deck look (B-AI; FLOOR_ADDONS UpperDeck, RaftService buildAddon). Height = studs from the floor to the deck
	-- top (a player is ~5 tall, so you walk under it). Hatch = the hole the ladder comes up through (studs square).
	-- Rail = rail height on open sides. A deck gets the ladder unless an UpperDeck sits at -X or -Z of it (one per group).
	UPPER_DECK = {
		Height = 9,
		Thickness = 0.8,
		Hatch = 4.6, -- ladder (2) + room for the climber's body; 2.6 was too small (head hit the deck)
		Rail = 3,
		Plank = Color3.fromRGB(196, 136, 82),
		PlankDark = Color3.fromRGB(150, 100, 62),
		-- B-AI: a striped sun awning over every upper deck ("100 Days at Sea" look). Look only: no collision, no camera
		-- bump. Joined decks make one big awning (no overhang/valance between them, poles only on outer corners).
		-- PostHeight = studs from the deck top to the canvas. Stripes = stripes per deck. Enabled = false: open decks.
		Awning = {
			Enabled = true,
			PostHeight = 7,
			Stripes = 4,
			Overhang = 0.8, -- studs the canvas reaches past the deck on open sides
			Valance = 0.9, -- studs the edge flap hangs down on open sides
			Canvas = Color3.fromRGB(245, 240, 226),
			Stripe = Color3.fromRGB(38, 150, 170),
		},
	},
	-- Raft decorations (B-AI, tasks row 31 gap list "raft decorations"; the hits let you make the base yours). Crafted at
	-- the bench, held from the tool bar and placed ON a floor like a Wall (FLOOR_ADDONS, Decor = true): one per floor,
	-- not on the Core/Hearth, X takes it back to the bag. Look only: no collision except the chair (you can sit on it).
	-- Mesh = Studio AI mesh (sits on the floor); "" or a failed load = the code-built block look. Size = studs (the
	-- generated size). Yaw = degrees to turn the mesh so its front faces -Z (the flamingo was made looking +X).
	RAFT_DECOR = {
		Flamingo = { Mesh = "rbxassetid://119793988350093", Texture = "rbxassetid://125649361251317", Size = Vector3.new(1.17, 4.23, 2.6), Yaw = 90 }, -- pink lawn flamingo (Florida)
		PalmPot = { Mesh = "rbxassetid://84408388552144", Texture = "rbxassetid://84224362238826", Size = Vector3.new(5, 6.14, 4.95), Yaw = 0 }, -- little palm in a clay pot
		BeachChair = { Mesh = "rbxassetid://120252913213270", Texture = "rbxassetid://116273313181972", Size = Vector3.new(4, 4.26, 4), Yaw = 0 }, -- striped deck chair under an umbrella
	} :: { [string]: { Mesh: string, Texture: string, Size: Vector3, Yaw: number } },
	-- Boss trophies (B-AI, tasks "Show off" row: "boss trophy on the raft"; story.md §4/§4-up). The first time a crew
	-- beats a boss in a run (raft attribute Beat_<BossId>), TrophyService puts that boss's trophy in the bag of the raft's
	-- owner (or a crewmate if the owner is away or has a full bag); it is placed on a floor from the backpack's 🔨 Place,
	-- like a decoration (FLOOR_ADDONS, one of each per raft), X takes it back. Look only, built from parts (TrophyLook):
	-- a wooden plinth with a gold plate + the boss's piece; gold stars on the plate for a ★★/★★★ rematch win (raft
	-- attribute Stars_<BossId>). A new run clears Beat_, so the next win gives a new one. Tick = seconds between checks.
	BOSS_TROPHY = {
		Tick = 2,
		Bosses = {
			Boss1 = { Item = "TrophyClaw", Name = "Shellback's Claw" },
			BigSal = { Item = "TrophyValve", Name = "Big Sal's Valve" },
			Iggy = { Item = "TrophyIggy", Name = "Iggy Statue" },
			BigLid = { Item = "TrophyLid", Name = "Big Lid's Keyhole" },
			Fin = { Item = "TrophyFin", Name = "Shark-Fin Flag" },
			Neon = { Item = "TrophyNeon", Name = "Neon Lamp" },
			BigYellow = { Item = "TrophyStop", Name = "Bus Stop Sign" },
			BigMardi = { Item = "TrophyCrown", Name = "Krewe Crown" },
			Scorchbill = { Item = "TrophyFeather", Name = "Scorch Feather" },
			SpecimenX = { Item = "TrophyTag", Name = "Specimen Tag" },
			Gulp = { Item = "TrophyNoDiving", Name = "No Diving Sign" }, -- update bosses (held)
			Pelly = { Item = "TrophyPelican", Name = "Giant Feather" },
			PuttPutt = { Item = "TrophySail", Name = "Windmill Sail" },
			BigRed = { Item = "TrophyHelmet", Name = "Fire Helmet" },
			Cartzilla = { Item = "TrophyCart", Name = "Golden Cart" },
			Keeper = { Item = "TrophyLantern", Name = "Keeper's Lantern" },
			Santa = { Item = "TrophySantaHat", Name = "Frost Core" },
		} :: { [string]: { Item: string, Name: string } },
		Log = "🏆 Trophy won: %s! Put it on your raft (backpack 🔨).",
		Plinth = Color3.fromRGB(120, 78, 46),
		Gold = Color3.fromRGB(240, 190, 60),
	},
	-- Raft flag (B-AI, tasks "Show off" row: flags). A Flagpole placed on a floor flies one of Designs; the crew of
	-- that raft taps "Change flag" (ChangeDistance studs, ChangeCooldown s per player) for the next one. RaftService
	-- GetLayout/LoadLayout carry it (field "flag"), but the resume save keeps no add-ons yet, so a rejoin loses it. Stripes = colours top to bottom; Dot = a round badge in the middle.
	-- Look only: no collision. Later: designs bought with Pearls (lobby) can join this list.
	RAFT_FLAG = {
		PoleHeight = 15,
		Width = 5.5,
		Height = 3.4,
		Ripple = 0.35, -- studs the cloth zigzags so it looks like it is flapping (0 = flat)
		ChangeDistance = 12,
		ChangeCooldown = 0.6,
		Pole = Color3.fromRGB(190, 190, 184), -- pure white glowed too much in the sun
		Designs = {
			{ Name = "Sunny Bay", Stripes = { Color3.fromRGB(38, 150, 170), Color3.fromRGB(245, 240, 226), Color3.fromRGB(38, 150, 170) }, Dot = Color3.fromRGB(255, 200, 40) },
			{ Name = "Sunset", Stripes = { Color3.fromRGB(255, 140, 40), Color3.fromRGB(240, 80, 120), Color3.fromRGB(120, 60, 160) } },
			{ Name = "Flamingo", Stripes = { Color3.fromRGB(245, 120, 170), Color3.fromRGB(255, 255, 255), Color3.fromRGB(245, 120, 170) } },
			{ Name = "Gator", Stripes = { Color3.fromRGB(60, 140, 60), Color3.fromRGB(30, 90, 40) }, Dot = Color3.fromRGB(240, 220, 60) },
			{ Name = "Lifeguard", Stripes = { Color3.fromRGB(220, 40, 40) }, Dot = Color3.fromRGB(255, 255, 255) },
			{ Name = "Skull Sea", Stripes = { Color3.fromRGB(25, 25, 30) }, Dot = Color3.fromRGB(240, 240, 240) },
			{ Name = "Lemonade", Stripes = { Color3.fromRGB(255, 230, 70), Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 230, 70), Color3.fromRGB(255, 255, 255) } },
			-- B-AI ("Show off" row: Pearl-bought flags). A design with Price is bought with Pearls on the pole ("Buy flag",
			-- RaftService.BuyFlag): always the cheapest one you don't have yet, so the save keeps only a count
			-- (SaveService FlagsBought). Keep these at the END, in buy order: moving one changes what old saves own.
			{ Name = "Shark Fin", Price = 25, Stripes = { Color3.fromRGB(30, 50, 90), Color3.fromRGB(150, 160, 170), Color3.fromRGB(30, 50, 90) }, Dot = Color3.fromRGB(150, 160, 170) },
			{ Name = "Rainbow", Price = 40, Stripes = { Color3.fromRGB(230, 50, 50), Color3.fromRGB(255, 150, 40), Color3.fromRGB(255, 225, 60), Color3.fromRGB(70, 180, 80), Color3.fromRGB(60, 120, 220), Color3.fromRGB(140, 70, 190) } },
			{ Name = "Neon Night", Price = 60, Stripes = { Color3.fromRGB(70, 30, 130), Color3.fromRGB(40, 220, 230), Color3.fromRGB(70, 30, 130) }, Dot = Color3.fromRGB(255, 80, 200) },
			{ Name = "Gold Crown", Price = 90, Stripes = { Color3.fromRGB(240, 190, 40) }, Dot = Color3.fromRGB(200, 30, 50) },
			{ Name = "Hollow Pearl", Price = 150, Stripes = { Color3.fromRGB(245, 245, 250), Color3.fromRGB(190, 170, 230), Color3.fromRGB(245, 245, 250) }, Dot = Color3.fromRGB(255, 250, 235) },
		} :: { { Name: string, Stripes: { Color3 }, Dot: Color3?, Price: number? } },
		BuyCooldown = 1, -- seconds between "Buy flag" tries
	},
	-- Raft garden (B-AI, tasks row 31 gap list "raft garden"; plant once, come back later to pick). A Planter is crafted
	-- and placed ON a floor like a decoration (FLOOR_ADDONS). GardenService grows it from 0 to 1 in GrowSeconds
	-- (StormMult = speed on a storm night), the plant gets bigger in 3 steps, then red tomatoes show and a "Pick" prompt
	-- appears (crew of that raft only, PickDistance studs). Picking lays Fruits tomatoes beside it; tap one to eat it
	-- (CarryService "Eat", Food hunger each). Growth is not saved: a planter starts again after a rejoin.
	-- Tick = seconds between growth steps.
	RAFT_GARDEN = { GrowSeconds = 240, StormMult = 0.5, Fruits = 3, Food = 10, Tick = 2, PickDistance = 10, Fruit = "Tomato" },
	-- Hut roof on the Lookout (B-AI, row 59 part 3, "100 Days at Sea" look): an open-sided straw roof on 4 posts over
	-- the tower's top deck, flag on the ridge. Look only: no collision, no camera block (keeps brother A's "no ceilings"
	-- for the base). Enabled = false gives the old open tower back.
	LOOKOUT_ROOF = {
		Enabled = true,
		PostHeight = 6.5, -- studs from the top deck to the eaves (a player is ~5 tall)
		Rise = 3.2, -- studs from the eaves up to the ridge
		Overhang = 1.2, -- studs the straw reaches past the deck on every side
		Straw = Color3.fromRGB(222, 184, 104),
		StrawDark = Color3.fromRGB(176, 136, 70),
	},
	RAFT_PIECES = {
		-- Cost = items taken from the builder's inventory when placed (given back when removed; nothing back
		-- when it breaks). BenchTier = this piece is a crafting bench of that tier (CraftingService).
		Core = { MaxHealth = 500, BenchTier = 1 }, -- never destroyed or removed (design.md §5); it is the Supply Bench (tier 1), so every raft can craft from the start
		Hearth = { MaxHealth = 300 }, -- the Campfire floor: a starter piece, never removed or destroyed
		Kitchen = { MaxHealth = 300 }, -- the cooking Pot's own floor (RAFT_KITCHEN_CELL): a starter piece like the Hearth
		Foundation = { MaxHealth = 100, Cost = { Floor = 1 } }, -- a Floor in hand (brother A 2026-12-09: "give wooden floor ... in hand"); craft: 2 Planks; every player starts with START_FLOORS
		Reinforced = { MaxHealth = 250, Cost = { Reinforced = 1 } }, -- crafted at the bench (campfire level 3)
		Workbench = { MaxHealth = 120, BenchTier = 1, Cost = { Workbench = 1 } },
		Workshop = { MaxHealth = 180, BenchTier = 2, Cost = { Workshop = 1 } },
	},

	-- Crews (CrewService). Crew size is CREW_SIZE above.
	CREW_INVITE_SECONDS = 60, -- an invite can be accepted for this long
	CREW_REQUEST_COOLDOWN = 0.5, -- seconds between crew requests from one player
	CREW_RESPAWN_MOVE_DELAY = 0.1, -- wait after spawn before moving a crewmate onto the crew raft
	-- Crews only by invite + accept (brother A 2026-12-12: "I do not want it to automatically put friends as crew"). A dome
	-- or the Everyone pad never groups players; crews made on the Dock sail together. Invites also work at sea before
	-- day InviteBeforeDay (a solo player meets someone and crews up; the story calls them a crew from then on).
	CREW_INVITES = {
		PairCooldown = 4, -- seconds before the same player can invite the same person again
		MaxPending = 6, -- most open invites one player can have out at once
		InviteBeforeDay = 100, -- crewing up at sea: both players' RunDay must be below this
		DomePrompt = true, -- a friend in your dome during the countdown: "Friend here! Invite?" (CrewPanel)
		CheerSeconds = 2.5, -- the "crew up!" burst + cheer pose when both accept (CrewCheer.client)
	},

	-- Floating debris + hook (DebrisService). Debris drifts with the current past every raft.
	DEBRIS_PER_RAFT = 12, -- most loose debris near one raft at a time (2026-12-10 brother A "more things spawn in water near rafts": was 6)
	DEBRIS_SPAWN_INTERVAL = 2, -- seconds between spawn checks (was 3)
	DEBRIS_SPAWN_UPSTREAM = 70, -- studs up-current from the raft core where debris appears
	DEBRIS_SPAWN_SPREAD = 25, -- studs sideways (either side) of the raft core
	DEBRIS_DESPAWN_DOWNSTREAM = 80, -- studs down-current from the core where debris is removed
	DEBRIS_DRIFT_SPEED = 1.2, -- studs per second; each piece wanders its own way (brother A: water must not look like it flows one way)
	DEBRIS_RING = { 10, 45 }, -- studs past the raft's edge where debris appears (random side); was 14..55
	-- Life on the water round you (SurfaceLife.client, looks only; brother A 2026-12-10 "more things spawn in water near
	-- rafts"): fish jump out with a splash (glowing at night), dolphins leap past by day, a sea turtle paddles by.
	SURFACE_LIFE = {
		Enabled = true,
		Near = { 14, 55 }, -- studs from you where they show
		MaxHeight = 30, -- studs above/below sea level you can be (not up on a tall roof)
		FishEvery = { 1.5, 4 }, -- seconds between fish jumps
		DolphinEvery = { 25, 50 },
		-- further out but still easy to see (brother A 2026-12-10 "make dolphins further out but still visible"):
		-- studs from you, a bigger body (x Scale), longer and higher leaps
		DolphinDist = { 55, 100 }, DolphinLeap = { Length = 26, Height = 8, Seconds = 1.6 },
		-- a/dolphins 2026-12-13 (the boss: "better animations on the dolphins"): pods of the rigged Blender dolphin
		-- (DolphinLook, BLENDER_MODELS[DolphinLook]); SurfaceLife.client's pod: swims, leaps, breathes, spins, tail slaps,
		-- rides beside a moving raft, comes close to look at a swimmer
		DolphinLook = "Dolphin",
		DolphinLength = 6.7, -- studs nose to flukes (the old mesh was 4.2 x 1.6)
		DolphinPod = { 2, 4 }, -- dolphins in a pod (LiteMode: at most 2)
		DolphinSpeed = 13, -- studs a second, cruising
		DolphinRideChance = 0.6, -- when your raft / boat is moving: they come to ride beside it
		DolphinCuriousChance = 0.7, -- when you are in the water: they come to look at you
		DolphinCuriousDist = 7, -- studs from you where a curious dolphin hangs
		DolphinSpinChance = 0.12, DolphinSlapChance = 0.1, -- per pod move (else leaps and breaths)
		TurtleEvery = { 35, 70 },
		TurtleSpeed = 3.5, -- studs a second
		Fish = { Mesh = "rbxassetid://79356680468184", Texture = "rbxassetid://73622281126208", Size = Vector3.new(0.7, 0.6, 2.4) },
		-- Studio AI generate_mesh 2026-12-10 (assets.md); both face -Z
		Dolphin = { Mesh = "rbxassetid://93188858432378", Texture = "rbxassetid://93398886941325", Size = Vector3.new(2.8, 3.2, 4.2) },
		Turtle = { Mesh = "rbxassetid://80290668014266", Texture = "rbxassetid://82438377606718", Size = Vector3.new(3.6, 2.25, 3.84) },
	},
	-- Real fish (brother A 2026-12-11: "fish underwater swimming needs to be real rather than circle with triangle tail
	-- blob"). Looks only, client side: FishLook builds a fish from a few parts (body, tail with a fork, fins, eyes),
	-- FishSchools swims the sea-floor schools (SeaFloorView) with a tail wave, bursts and glides, curved turns and a
	-- dart away when a swimmer comes close. The caught fish in your hand and on the catch pop uses the same look.
	FISH_LOOK = {
		Range = 220, -- studs from the camera: fish further away hold still (phones)
		LiteRange = 110, -- the same once LiteMode is on
		MaxFish = 350, -- swimming fish at most in the whole sea floor view
		LiteMaxFish = 120, -- the same once LiteMode is on (new schools past it are not made)
		SchoolSize = { 10, 18 },
		Spacing = 2.4, -- studs between fish in a school
		Cruise = 4, -- studs a second, normal swim
		Burst = 13, -- studs a second in a short burst
		BurstEvery = { 2.5, 6 }, -- seconds of glide between bursts
		BurstSeconds = 0.7,
		TurnRate = 1.4, -- turn speed of a school (radians a second); single fish turn 2.5x that to keep their place
		WagHz = 1.6, -- tail beats a second at cruise (faster in a burst, nearly still in a glide)
		StartleRange = 14, -- studs: a player this close makes the school dart away
		StartleSeconds = 1.8,
		StartleSpeed = 22,
		-- Sometimes a school stops and stares at a player swimming near, then darts off once they come close (brother A
		-- 2026-12-12: "schools of fish sometimes stare to then once you come close, they run away").
		StareRange = 32, -- studs: a player this close (but past StartleRange) may get stared at
		StareChance = 0.5, -- share of approaches where the school stops to stare (rolled once each time you come near)
		StareTurn = 2.2, -- radians a second the fish turn to face you
		HoldSeconds = 2.5, -- a caught fish is held up in your hand this long
		-- Which look each catch uses (4 looks; anything not listed is a "Sardine")
		KindOf = {
			Sardine = "Sardine", Mackerel = "Sardine", SpeckledTrout = "Sardine", Tuna = "Sardine", Tarpon = "Sardine", Eel = "Sardine",
			RedSnapper = "Snapper", Redfish = "Snapper", Grouper = "Snapper", Sheepshead = "Snapper",
			MahiMahi = "Mahi",
			Pompano = "Pompano", Catfish = "Pompano", Flounder = "Pompano",
		},
		SchoolKinds = { "Sardine", "Sardine", "Snapper", "Mahi", "Pompano" }, -- picked at random per school
	},
	-- Raft life (5-day plan "raft life feels empty", A-AI 2026-12-10): RaftLife.client draws the crew store as piles on
	-- the core (Store_<Item> counts), "+" on every spot a held floor can go, and a gold beam over shiny loot.
	-- Shiny loot (DebrisService): now and then one floating bundle just past net range from the deck (you swim a bit,
	-- then hook it). It holds still, sparkles, and goes after LifeSeconds.
	RAFT_LIFE = {
		PileStep = { Plank = 3, Plastic = 2, Scrap = 2, Rope = 1 }, -- store count per piece shown in the pile
		PileMax = 10, -- pieces per pile at most
		-- false (brother A 2026-12-12: "just showing the direction that you are faced in"): no "+" pad on every open
		-- spot; only RaftBuild's one ghost in front of you shows where the piece goes. true = the old pads everywhere.
		ShowAllBuildSpots = false,
		ShinyFirstWait = 40, -- seconds after a raft starts playing before its first shiny bundle
		ShinyEvery = { 55, 90 }, -- seconds between shiny bundles per raft (after the last one ended)
		ShinyDistance = { 50, 62 }, -- studs past the raft's edge (net range 45 from the deck edge: a short swim)
		ShinyLifeSeconds = 70,
		ShinyLoot = { -- one is picked; Amount is what the bundle gives (normal debris: 1-3)
			{ Item = "Plank", Amount = 6, Weight = 4 },
			{ Item = "Plastic", Amount = 4, Weight = 3 },
			{ Item = "Scrap", Amount = 3, Weight = 3 },
			{ Item = "Rope", Amount = 2, Weight = 1 },
		},
	},
	DEBRIS_WANDER = 0.35, -- radians per second a piece's drift turns, at most
	DEBRIS_DESPAWN_RING = 80, -- studs past the raft's edge where it is removed
	DEBRIS_CURRENT_DIRECTION = Vector3.new(1, 0, 0.35), -- the current (flattened and normalised in code)
	DEBRIS_FLOAT_OFFSET = -0.3, -- studs above/below the raft deck height
	DEBRIS_TYPES = { -- Weight = how often it appears; Min..Max = how many of the item one piece gives
		Plank = { Weight = 50, Min = 1, Max = 3 },
		Plastic = { Weight = 30, Min = 1, Max = 2 },
		Scrap = { Weight = 20, Min = 1, Max = 1 },
		Rope = { Weight = 3, Min = 1, Max = 1 }, -- rare find (RARE_ITEMS)
		Seagull = { Weight = 0, Min = 1, Max = 1 }, -- a stranded gull on a crate; only PetService spawns it (Weight 0)
		Bottle = { Weight = 0, Min = 1, Max = 1 }, -- a message in a bottle; only BottleService spawns it (Weight 0)
		Crate = { Weight = 0, Min = 1, Max = 1 }, -- a loot crate off the random-event tanker; only RandomEventService spawns it
		Jelly = { Weight = 0, Min = 1, Max = 1 }, -- a glowing jellyfish (jelly bloom event); only SeaEventsService spawns it
		Junk = { Weight = 22, Min = 1, Max = 2 }, -- floating barrels: the Shredder turns them into materials (SHRED_*)
		-- Gas cans (brother A 2026-12-09): bigger can = more fire and a bigger step to the next fire level.
		GasSmall = { Weight = 7, Min = 1, Max = 1 },
		GasMedium = { Weight = 3, Min = 1, Max = 1 },
		GasBig = { Weight = 1, Min = 1, Max = 1 },
		-- Drinks (brother A 2026-12-09): hook one and you drink it right away (DRINK_ITEMS). The big cup is rare.
		WaterBottle = { Weight = 14, Min = 1, Max = 1 }, -- was 8 (brother A 2026-12-11: water too hard to find)
		MegaCup = { Weight = 2, Min = 1, Max = 1 },
		-- Floating food (brother A 2026-12-10: "also add floating foods too"): hook one and you eat it (FLOAT_FOOD_ITEMS).
		Coconut = { Weight = 8, Min = 1, Max = 1 },
		FoodCan = { Weight = 4, Min = 1, Max = 1 },
	},
	-- Floating food: hunger filled when hooked (SurvivalService). Title/Icon for the pop-up.
	FLOAT_FOOD_ITEMS = {
		Coconut = { Hunger = 15, Title = "Coconut", Icon = "🥥" },
		FoodCan = { Hunger = 30, Title = "Can of Beans", Icon = "🥫" },
	},
	-- Food rules (FoodService; brother A 2026-12-11, the way the hits do it): food that needs no cooking is eaten off the
	-- ground with a tap; Cooked food is picked up into your hand (the Food slot on the hotbar, never the backpack or
	-- sack), then you pick the slot and eat. Heal = health each one gives back (cooked heals most; some are the same).
	FOODS = {
		Stew = { Cooked = true, Heal = 25 }, -- the pot by the fire, helpers, found in kitchens
		GrilledFish = { Cooked = true, Heal = 20 }, -- the Grill
		Drumstick = { Heal = 10 }, -- a bird you knocked down
		FoodCan = { Heal = 10 },
		Tomato = { Heal = 5 }, -- the raft garden
		Coconut = { Heal = 5 },
		Cookie = { Cooked = true, Heal = 5 }, -- Old Gus's cookie (PEEK): handed to you, so it goes in your hand
	} :: { [string]: { Cooked: boolean?, Heal: number } },
	FOOD_RAW_FISH_HEAL = 5, -- every raw fish from the backpack
	FOOD_HAND_MAX = 6, -- meals you can hold at once
	FOOD_EAT_COOLDOWN = 0.6,
	-- Ready cooked food where someone was cooking when the water came (break into a building there): Hunger = how
	-- much the found meal fills.
	MEAL_PLACES = {
		Pier = { Item = "GrilledFish", Chance = 0.5, Hunger = 30 }, -- the fish shack's grill
		FireStation = { Item = "Stew", Chance = 0.5, Hunger = 40 }, -- the firefighters' kitchen
		Suburbs = { Item = "Stew", Chance = 0.3, Hunger = 40 }, -- family kitchens
		PalmettoCourts = { Item = "Stew", Chance = 0.3, Hunger = 40 }, -- apartment kitchens
		Mall = { Item = "GrilledFish", Chance = 0.25, Hunger = 30 }, -- the food court
	} :: { [string]: { Item: string, Chance: number, Hunger: number } },
	-- Floating drinks: thirst restored when hooked (SurvivalService). Title/Icon for the pop-up.
	-- MegaCup = the big steel tumbler with a handle (brother A asked for "Stanley cups"; a real brand name
	-- can't be used without a license, so it's shaped like one and called Mega Cup).
	DRINK_ITEMS = {
		WaterBottle = { Thirst = 25, Title = "Water Bottle", Icon = "💧" },
		MegaCup = { Thirst = 60, Title = "Mega Cup", Icon = "🥤" },
	},
	-- Debris look (AI art pass 5): Studio AI meshes for some debris items, stretched to the old part size.
	-- Delete an entry for that item's old plain part. Plank stays a part on purpose: night mimics disguise
	-- as planks (MimicService), so a plank must keep looking like a mimic's disguise.
	-- If a mesh can't load (e.g. asset permission in a live server), that item keeps the plain part.
	-- Size (optional) replaces the old part size for that item.
	-- Planks everywhere (floating, carried, a mimic's disguise): a Studio AI mesh of three boards tied with rope
	-- (shared/PlankLook.luau, docs/assets.md). MeshSize = the mesh's own size, to scale it to a part.
	-- Base light at night (SupplyBenchService): the campfire's light, plus a soft fill over the deck.
	BASE_LIGHT = { FireRange = 42, FireBrightness = 2.6, FillHeight = 14, FillRange = 46, FillBrightness = 0.9, FillColor = Color3.fromRGB(255, 196, 140) },
	PLANK_MESH = { Mesh = "rbxassetid://81714402661786", Texture = "rbxassetid://114466467230712", MeshSize = Vector3.new(2.171, 0.438, 1.6) },
	DEBRIS_MESHES = {
		-- Drinks (Studio AI 2026-12-09, docs/assets.md): a blue water bottle on its side, a turquoise tumbler cup.
		WaterBottle = { Mesh = "rbxassetid://113659630524209", Texture = "rbxassetid://124063749296491", Size = Vector3.new(1.05, 1.1, 2.4) },
		MegaCup = { Mesh = "rbxassetid://77970948536192", Texture = "rbxassetid://105802520599277", Size = Vector3.new(1.8, 3.4, 1.3) },
		Plastic = { Mesh = "rbxassetid://122071241721029", Texture = "rbxassetid://99560809295538" }, -- blue barrel
		Rope = {
			Mesh = "rbxassetid://83643560617061",
			Texture = "rbxassetid://70837515674503",
			Size = Vector3.new(1.8, 0.5, 1.8), -- a flat coil
		},
		Seagull = { -- the gull's crate (PetService)
			Mesh = "rbxassetid://91416495125237",
			Texture = "rbxassetid://136060734039313",
			Size = Vector3.new(2.4, 1.6, 2.4),
		},
		Crate = { Mesh = "rbxassetid://91416495125237", Texture = "rbxassetid://136060734039313" }, -- tanker loot
		Scrap = { -- art pass 6: a rusty corrugated metal chunk with bolts and a bent pipe
			Mesh = "rbxassetid://99315328987820",
			Texture = "rbxassetid://88557019017444",
			Size = Vector3.new(2, 1.2, 2),
		},
		Bottle = { -- art pass 6: green glass bottle lying along Z, neck at +Z (BottleService puts the cork there)
			Mesh = "rbxassetid://107679311048999",
			Texture = "rbxassetid://116315487810051",
			Size = Vector3.new(0.8, 0.8, 2.5),
		},
	} :: { [string]: { Mesh: string, Texture: string?, Size: Vector3? } },
	HOOK_RANGE = 45, -- studs: farthest debris a player can hook (35 -> 45, brother A 2026-12-09 "hook faster")
	HOOK_COOLDOWN = 0.25, -- seconds between hook requests from one player
	HOOK_PULL_SPEED = 34, -- studs per second the hooked debris flies to you (was 14: too slow)
	HOOK_CATCH_DISTANCE = 5, -- studs: debris this close is caught
	-- Throw net (the "Hook" tool slot; brother A 2026-12-10 "you don't use hook"): Rosa's cast net lands in a circle
	-- and pulls in everything inside it at once (DebrisService "Net", Hook.client).
	NET_RANGE = 40, -- studs: farthest you can throw it
	NET_RADIUS = 7, -- studs: the circle it covers where it lands
	NET_MAX = 5, -- pieces one throw can hold
	NET_COOLDOWN = 1.1, -- seconds between throws
	NET_FLY_SECONDS = 0.45, -- the net's flight; pulling starts when it lands
	-- The haul (2026-12-11 "quicker catching with net, make it by the pull animation pulls harder"): after the net
	-- lands it rests a blink, then the player yanks it (Reel clip played fast, body snaps back, camera kick) and the
	-- catch shoots in with that yank: it starts at NET_YANK_START and hits NET_YANK_MAX within NET_YANK_RAMP seconds
	-- (a hard, fast ease-in), instead of the old steady 34 studs/s. Server (DebrisService) and the net you see
	-- (Hook.client) use the same numbers, so the net and the catch come home together.
	NET_HAUL_DELAY = 0.06, -- seconds the net rests on the water before the yank (was 0.25 on the client only)
	NET_YANK_START = 20, -- studs/s the catch moves the instant the yank starts
	NET_YANK_MAX = 75, -- studs/s it reaches at full pull
	NET_YANK_RAMP = 0.2, -- seconds from start to full pull
	NET_HAUL_ANIM_SPEED = 2.3, -- the Reel clip ("lean back and pull") played this much faster for the yank
	NET_HAUL_LEAN = 16, -- degrees the body snaps back on the yank (recoil), then eases upright
	NET_HAUL_KICK = 0.45, -- camera kick on the yank (ActionAnims.Kick)

	-- Carrying (CarryService; brother A 2026-12-09 "pick up / drag items in the air to drop in the fire, shredder,
	-- food in the pot", like 99 Nights). These items don't go in the bag when hooked: they float in front of you.
	-- Drag them (aim) and let go over the Fire, the Shredder or the Pot; let go anywhere else and they lie loose on
	-- the deck (raiders can steal loose things!). Hold the bag key / button to put a carried thing in your bag.
	SACK_SIZE = 5, -- things the sack holds (99 Nights starts at 5); Carry "Sack"/"Unsack"
	-- The Axe (ChopService; brother A 2026-12-10 "add the axe", then "axe isn't starter, have to craft it"): crafted by
	-- hand (CRAFT_RECIPES, 3 planks), then it sits in your tool bar (key 5). Chop palms on the little sand islets round the town for planks, and break into buildings
	-- faster than by hand. Islets: a few per town between the places; a chopped palm grows back after Regrow seconds.
	CHOP = {
		Hits = 4, Planks = 3, Regrow = 180, Reach = 11, Cooldown = 0.45, BreakMult = 2,
		-- BreakIn boards / doors / windows (BreakInService): one axe swing = BreakHits tries (Boards 2, Glass 1, Door 3 to
		-- break, BREAK_IN.Hits), so boards and glass go in 1 swing, a door in 2; then BreakLoot = { item, count } to your sack
		BreakHits = 2, BreakLoot = { Boards = { "Plank", 1 }, Door = { "Plank", 1 }, Glass = { "Scrap", 1 } },
		-- a/map-wide: 7 islets 40-170 out -> 10 islets 40-300 out (the town is wider, the gaps between places bigger)
		Islets = 12, IsletDist = { 40, 300 }, IsletClear = 45, PalmsPerIslet = 2, PalmScale = 1.5, -- IsletDist: studs past the raft start ring
		AxeMesh = "123010745683821", AxeTexture = "125255676106007", -- Studio AI (docs/assets.md)
		 AxeLength = 3.6, AxeGrip = -0.36,
	},
	BIG_SACK_SIZE = 10, -- with a crafted Big Sack (player attribute "SackMax" shows the size)
	SACK_REACH = 22, -- tap a thing this close to suck it into the sack
	SACK_FORGET_DELAY = 5, -- seconds after leaving before the sack is forgotten (the run snapshot reads it first)
	CARRY_ITEMS = { Junk = true, GasSmall = true, GasMedium = true, GasBig = true, SupplyCrate = true },
	-- Net catches that land in your hands (DebrisService -> CarryService) instead of the bag (brother A 2026-12-10).
	-- Drop them on the Workbench to put them in the crew store, in the fire, the shredder, the sack or on the deck
	-- (a saved helper carries deck things to the store).
	HAND_CATCH = {} :: { [string]: boolean }, -- caught materials go straight into your bag instead of your hands
	NET_LIFT_SECONDS = 0.28, -- the caught thing pops up out of the water into your hands this fast (was 0.35)
	HELPER_TIDY_EVERY = 2, -- seconds: a free saved helper looks for a caught material on the deck to carry to the store
	HELPER_TIDY_SPEED = 10, -- studs per second the helper walks while tidying
	-- Helpers feed the fire (brother A 2026-12-12, SupplyBenchService stoke): a free helper carries a gas can / junk
	-- lying on the deck over and tosses it in when the fire is under Below of full (junk only under JunkBelow).
	-- Never planks (wood rule: deck planks go to the bench). Hank's own fuel job carries a log from his box the same way.
	HELPER_STOKE = {
		Below = 0.35,
		JunkBelow = 0.15,
		Items = { GasSmall = true, GasMedium = true, GasBig = true, Junk = true },
		StopShort = 3.5, -- studs from the flame where they stop and toss
		TossSeconds = 0.45, -- the arc into the fire
	},
	ITEM_SCALE = 1.2, -- things lying on the raft and floating in the sea are this much bigger than their look size (brother A 2026-12-10: "make all items slightly bigger")
	CARRY_REACH = 14, -- studs from you the carried thing can be
	CARRY_HOLD_DISTANCE = 7, -- studs in front of you by default
	CARRY_DROP_RADIUS = 5, -- studs: let go this close to a station and it goes in
	CARRY_SEND_RATE = 0.1, -- seconds between aim updates
	-- What each thing does in the fire: Fuel (fire) and Fed (towards the next fire level).
	FIRE_ITEMS = {
		Plank = { Fuel = 20, Fed = 20 },
		Junk = { Fuel = 12, Fed = 12 },
		GasSmall = { Fuel = 35, Fed = 60 },
		GasMedium = { Fuel = 60, Fed = 140 },
		GasBig = { Fuel = 100, Fed = 300 },
	},
	POT_FOOD_MULT = 2, -- the Pot by the fire: "Cook fish" takes your best fish; everyone near eats 2x its raw food
	POT_SHARE_DISTANCE = 30, -- crew this close when the stew is done get a bowl each (tap it to eat)
	POT_BOWLS_MAX = 4,
	-- Meal recipes (brother A's kept idea 2, A-AI 2026-12-12): a fish plus what's in your bag makes a better stew.
	-- The pot takes the first recipe you have the extras for (best first) along with the fish; each bowl fills Mult x
	-- more. The little sign by the pot shows them as pictures. Tomato = the raft garden, Coconut = palm islets / the sea.
	POT_RECIPES = {
		{ Name = "Feast", Icon = "🍲", Extras = { Tomato = 1, Coconut = 1 }, Mult = 2, Stars = "⭐⭐" },
		{ Name = "Tomato Soup", Icon = "🍅", Extras = { Tomato = 1 }, Mult = 1.5, Stars = "⭐" },
		{ Name = "Coconut Curry", Icon = "🥥", Extras = { Coconut = 1 }, Mult = 1.5, Stars = "⭐" },
	},
	-- Stirring the pot (brother A 2026-12-10): put a fish in, a fire lights under the pot, then stir in circles (mouse
	-- moves, a finger circles, a stick spins) until the bar is full. Server counts turns that keep one direction.
	POT_STIR_TURNS = 6, -- full circles to cook the food
	POT_STIR_MAX_TURNS_PER_SECOND = 3, -- faster spinning than this counts as this
	POT_STIR_REACH = 9, -- studs from the pot to keep stirring
	POT_STIR_ANIM = "rbxassetid://99741967148552", -- lean in over the pot (Studio AI); the hand follows the ladle (IK)
	-- Cooking pot look + food table (boss 2026-12-14: "a better cooking pot... you put the food on the table afterwards...
	-- instead of it popping up on the floor... something like a bench. It needs to make sense"). Looks only; the cooking
	-- rules above stay. The pot (SupplyBenchService) is a round iron cauldron on a tripod over a little log fire: embers
	-- glow all the time, flames + bubbles + more steam while food is in it. The Food Table (FLOOR_ADDONS.PrepBench,
	-- RaftService) is driftwood planks on two crates; when a stew is done, the bowls sit in a row on the nearest table
	-- within Reach studs of the pot (a free spot each). No table near, or every spot taken: the bowls go on the floor by
	-- the pot as before.
	PREP_BENCH = {
		Reach = 18, -- studs (flat) from the pot to the table's middle: the next floor over, also corner to corner
		Height = 2.9, -- studs from the floor to the table top
		Length = 11, -- along the table (fits one 12-stud floor); the +X end holds the cutting board. 4 bowls (2.04 wide) need >= 10.2
		Depth = 2.6,
		Spots = 4, -- bowls in a row on the top (POT_BOWLS_MAX)
		SpotClear = 1.2, -- studs: a bowl already this close to a spot keeps it taken
	},
	POT_LOOK = {
		Bubbles = 6, -- bubble pops a second on the stew while cooking (more while you stir)
		EmberGlow = 0.6, -- light brightness of the embers when no food is in it (the flames are lit while cooking)
		CookGlow = 2.2,
		Soup = Color3.fromRGB(214, 128, 58), -- stew while cooking
		Water = Color3.fromRGB(92, 120, 118), -- the pot when nothing is in it
	},
	HOOK_MAX_PULL_SECONDS = 6, -- give up (debris floats free) after this long

	-- Saves (SaveService). Harbor save every ACT_LENGTH_DAYS of a crew's own day count; also on leave + autosave.
	SAVE_PROFILE_STORE_NAME = "DrownedWorldProfiles_v1", -- ProfileStore DataStore name; change it only to wipe every save
	SAVE_OLD_STORE_NAME = "DrownedWorldSave_v1", -- the pre-ProfileStore store: copied in once per player, never written
	SAVE_AUTOSAVE_SECONDS = 120, -- real seconds between ProfileStore autosaves of each loaded player

	-- Night mimic (MimicService). One mimic swims to each raft in play each night, disguised as floating
	-- debris; close to the raft it shows itself and attacks the nearest player, else the nearest raft piece.
	-- It sinks away at dawn. Players hit it with V (Remotes.MimicRequest). Harder each Act (design.md §3).
	MIMIC_SEEK_FIRE = true, -- story: they love heat and light, so they go for the burning campfire first
	MIMIC_PER_RAFT = 1, -- mimics sent to each raft per night
	MIMIC_PLAYERS_EACH = 4, -- one more mimic each night for every this many players on the raft past the first (25 -> 7)
	MIMIC_SPAWN_DELAY = 4, -- seconds into the night before they appear
	FIRST_DAY_GRACE = 120, -- a crew at sea less than this many seconds when night falls is safe until it runs out
	MIMIC_SPAWN_DISTANCE = 70, -- studs from the raft core where a mimic appears
	MIMIC_REVEAL_DISTANCE = 18, -- studs from the nearest raft piece where it drops its disguise
	MIMIC_SPEED = 6, -- studs per second while disguised (drifting)
	MIMIC_CHASE_SPEED = 11, -- studs per second once revealed
	MIMIC_SWIM_SINK = 2.4, -- studs a revealed mimic sits lower in open water than on a floor (it swims, only its top out)
	MIMIC_STEP_UP = 6, -- studs above the sea it looks for a floor or roof to climb onto
	MIMIC_CLIMB_RATE = 8, -- how fast it eases up onto a floor / down into the sea (per second)
	MIMIC_MAX_HEALTH = 60,
	-- Creatures on a roof / island / deck (mutants, iguanas, dogs) only go for a player standing on their own patch
	-- (its footprint + this margin, studs); off it they mind their own business and wander (brother A 2026-12-10:
	-- "monsters should only attack when in perimeter, otherwise they mind their business").
	MONSTER_PERIMETER_MARGIN = 4,
	-- Lite mode (LiteMode.client): under BelowFps for SlowSeconds in a row (after Warmup seconds) this device drops
	-- sun shadows, bloom, sun rays and far blur. Look only.
	LITE_MODE = { BelowFps = 40, SlowSeconds = 4, Warmup = 20 },
	-- Water splashes (brother A 2026-12-11: "bits of water to splash, hard splashes get a little water on screen that
	-- wipes off automatically"). Every splash throws droplets (Splash(at, power 0..1)); a hard one (power >= HardAt)
	-- close to the camera (Reach + ReachPerPower*power studs) also puts drops on the screen that run down and fade by
	-- themselves. Only boats wet the screen; the character makes no splash or drops (2026-12-12). Pictures: WaterFx.luau.
	WATER_FX = {
		Droplets = { Min = 10, PerPower = 40 }, -- how many water bits fly up (halved in Lite mode)
		HardAt = 0.55, -- power from which the screen gets wet
		Reach = 14, ReachPerPower = 12, -- how close the camera must be (studs; a boat driver's camera sits ~19 behind the nose)
		MaxDrops = 10, -- screen drops at once
		DropLife = { Min = 1.6, Max = 2.8 }, -- seconds a drop stays before it has run off
		Cooldown = 0.35, -- seconds between two wet-screen bursts
		SurfaceDrops = 0.6, -- power of the drops when the camera comes up out of the water
		FallSpeed = { Soft = 12, Hard = 60 }, -- landing in the water: fall speed (studs/s) for power 0 and 1
		-- Crisp water only, never a soft smoke puff (brother A 2026-12-11: "i dont want the water to look like blurred
		-- mist, i want splashes reacted by water, smooth, quick"). Pictures drawn by A-AI (tools/waterfx).
		Pictures = {
			Spray = "rbxassetid://127195701919732", -- 2x2: water beads with a short streak (splash drops, boat spray)
			Sheet = "rbxassetid://80505156949289", -- 2x2: torn sheets of splashed water (a splash's crown)
			LensDrop = "rbxassetid://121009842178470", -- a water bead on the camera lens
			Mist = "rbxassetid://81673879298594", -- 2x2: thin haze of fine spray off a moving boat
			LensTrail = "rbxassetid://111665284015591", -- the wet streak a running lens drop leaves
			Ring = "rbxassetid://137578003321407", -- a foam ring lying on the water
			Foam = "rbxassetid://81255514047351", -- a patch of white foam bubbles (boat wake)
		},
	},
	MIMIC_AGGRO_RANGE = 22, -- studs: a revealed mimic goes for a player this close (else a raft piece)
	MIMIC_LEASH = 45, -- studs from the raft core: it won't chase a player further out than this
	MIMIC_ATTACK_RANGE = 5, -- studs from its body centre to the target
	MIMIC_ATTACK_COOLDOWN = 1.6, -- seconds between its attacks
	MIMIC_PLAYER_DAMAGE = 12, -- health per hit on a player
	MIMIC_RAFT_DAMAGE = 20, -- health per hit on a raft piece (Foundation has 100)
	MIMIC_ACT_SCALE = 0.35, -- each Act after the first adds this fraction to its health and damage
	MIMIC_HIT_RANGE = 14, -- studs (3D) a player must be within to hit it; 14 reaches one lunging in the water from the deck edge, with lag (fixes-9)
	-- the lunge while it waits outside the light (fixes-9): a player within Range studs draws it to the nearest edge;
	-- it rears up Windup s (the tell), surges in at Speed for Surge s (into hitting range), then waits Gap s
	MIMIC_LUNGE = { Range = 34, Windup = 0.9, Surge = 1.4, Speed = 14, Gap = 3.5 },
	MIMIC_HIT_COOLDOWN = 0.5, -- seconds between a player's hits
	MIMIC_HIT_DAMAGE = 15, -- damage per player hit
	MIMIC_DROP = { Scrap = 2 }, -- items given to the player who lands the killing hit
	MIMIC_TICK_SECONDS = 0.05, -- server AI step
	-- Revealed mimic look (AI art pass 4): a Studio AI purple crate mesh over the Body. "" = the old box parts.
	-- If the mesh can't load (e.g. asset permission in a live server), the old box look is used.
	-- Makeover round 2 (2026-12-10): a toothy wooden crate with a tongue and glowing eyes (Studio AI, assets.md).
	MIMIC_MESH_ID = "rbxassetid://133596853348787",
	MIMIC_TEXTURE_ID = "rbxassetid://110862319838861",
	-- Blender crate mimic over a revealed mimic (a/blender-2, MimicSkin.client; BLENDER_MODELS.CrateMimic). Looks
	-- only: the Body (hit box), WeakGlow and health bar stay. Off = the Studio AI crate above.
	MIMIC_SKIN = {
		Enabled = false, -- off 2026-12-12: the Mutations chest-with-tongue look (a/mutations) wins; one look per mimic
		Height = 1.15, -- x the Body's height (legs included)
		Lift = 0, -- studs up from the Body's bottom
		Profile = "BigLid", -- BoneRig personality (same bone names: Body, Lid = jaw, Tongue1-3, Leg_*)
	},

	-- Inventory (InventoryService). Items are Player attributes "Item_<Name>".
	INVENTORY_MAX_PER_ITEM = 999,

	-- Bag slots + backpacks (InventoryService, PlaceService; brother A 2026-12-09: "bigger backpacks found inside
	-- places, more slots"). One slot = one kind of item (any amount up to INVENTORY_MAX_PER_ITEM). A new kind that
	-- doesn't fit is refused ("Bag full!"); what you already hold always stacks. A backpack is an item in the bag
	-- (so it resets with a new run and survives a rejoin like the rest) and takes no slot itself; the best one you
	-- hold sets your slots. Packs drop only from breaking into buildings of the listed places (never floating).
	-- The Bag panel (G) has a throw-away button per row (Remotes.BagRequest "Drop", item).
	-- Player attributes for the HUD: "BagSlots", "BagUsed"; "BagFull" = the item last refused, "BagFullCount" ticks.
	BAG_SLOTS = 10, -- slots with no backpack
	-- The one backpack everyone wears (BackpackService; brother A 2026-12-10: "one backpack ... looks less like a voyager
	-- and just normal"): a plain navy school backpack, Studio AI mesh. Height = studs tall; Up = studs up from the torso
	-- centre; Sink = how far into the back (1 = just touching); Yaw = turn (degrees).
	BACKPACK_LOOK = { Mesh = "137477739492990", Texture = "78242688769723", Height = 1.9, Up = 0, Sink = 0.85, Yaw = 180 },
	-- How the worn backpack fits and moves (brother A 2026-12-12: "make backpacks actually fit and feel more realistic").
	-- BackpackService sizes it to the torso (any body: R15, R6, Rthro, tall/short/wide) and adds shoulder straps, a
	-- chest strap with a buckle (the mesh has the top handle and pockets); BackpackSway.client makes it bounce and sway (look only, every client).
	BACKPACK_FIT = {
		HeightToTorso = 1.15, -- pack height = this x upper-torso height (R6: Torso height x R6Back)
		R6Back = 0.8, -- part of the R6 Torso that counts as "upper back"
		MaxWidthToTorso = 1.15, -- never wider than this x torso width (shrinks to fit narrow bodies)
		TopDrop = 0.05, -- studs (x body scale) the pack top sits below the shoulder line
		Overlap = 0.06, -- studs (x body scale) the pack's back panel presses into the torso: snug, no gap
		MeshSlack = 0.2, -- part of the mesh's depth that is loose strap loops on its back side (may sit in the body)
		AccessoryGap = 0.04, -- studs clear of a back accessory / long hair it is nudged out past
		MaxNudge = 0.5, -- most studs (x body scale) it is nudged out for back accessories / layered jackets
		HairNudge = 0.12, -- most studs (x body scale) it is nudged out for long hair (it squashes the hair instead)
		TierScale = { 1, 1.1, 1.2 }, -- size per backpack tier (class level 1 / 2 / 3, BACKPACK_LEVEL_SLOTS)
		StrapColor = Color3.fromRGB(84, 132, 146), -- a shade darker than the pack
		BuckleColor = Color3.fromRGB(255, 196, 60),
		-- Sway (client, look only): a spring that lags behind the body's moves.
		SwayRange = 80, -- studs from the camera; further packs sit still
		Stiffness = 700, -- spring pull (higher = quicker, smaller bounce)
		Damping = 0.32, -- 0..1 (lower = bouncier)
		Inertia = 0.6, -- how hard the body's speed-ups push the pack
		MaxOffset = 0.2, -- most studs (x body scale) it moves from its place
		TiltPerStud = 40, -- degrees of tilt per stud it swings
		TurnTilt = 4, -- degrees of side tilt per turn-speed (radians/second)
		MaxTurnTilt = 9, -- most degrees of turn tilt
		FullLower = 0.12, -- studs (x body scale) a full bag sits lower
		FullStiffness = 0.6, -- a full bag's spring pull (x Stiffness): slower, heavier bounce
		FullInertia = 1.5, -- a full bag swings this much more
	},
	-- brother A 2026-12-10: "it's one backpack ... you can only upgrade sack not backpack, backpack upgrade can be a
	-- classes level". No packs are found any more (was School Backpack 14 / Hiking Pack 18 from break-ins); the
	-- backpack grows with your class level instead (BACKPACK_LEVEL_SLOTS).
	BAG_PACKS = {} :: { { Item: string, Title: string, Icon: string, Slots: number, Places: { [string]: number } } },
	BACKPACK_LEVEL_SLOTS = { 10, 14, 18 }, -- slots at class level 1 / 2 / 3 (InventoryService.Slots; the Jobs shop shows it)
	BAG_DROP_COOLDOWN = 0.3, -- seconds between a player's throw-away requests
	-- Boss 2026-12-11: "everything in bag need to be usable or dropped". (cloud Claude, NOT TESTED)
	-- BAG_DROP_LOOSE: the bag's drop button lays the stack on the ground next to you (a loose thing you can pick up
	-- again, CarryService) instead of deleting it. false = the old throw-away.
	BAG_DROP_LOOSE = true,
	-- Things that are kept, never dropped (worn or used by themselves). The bag shows what each one does instead.
	-- Boss 2026-12-11 ("yes" to Use or Drop for these too): BAG_KEPT now only means "takes no bag slot". What can
	-- never be dropped is BAG_NO_DROP (a learned skill; packs and the Missing board are blocked in InventoryService).
	BAG_NO_DROP = { GullTraining = true },
	MEDKIT_USE_BELOW = 100, -- the bag's Use button heals with a Medkit while health is under this percent (it still saves you by itself)
	BAG_KEPT = { Coins = true, Medkit = true, ScubaGear = true, AirTank = true, Slingshot = true, GullTraining = true, LockPick = true },
	-- Item sections (brother A 2026-12-11: "limit what goes in backpack and can be picked up in hand (like for pc have to
	-- use 1-0) and can grab, not limit but like section"). Every item is in exactly ONE (ItemInfo.Section):
	--   "Hand"     held and picked on the hotbar (PC 1-0, pad bumpers, tap the slot): tools, weapons, the five build
	--              stacks that have a hotbar key, cooked meals (the Food slot). Never a backpack square, no bag slot.
	--   "Grab"     big loose things you carry in your arms or the sack (CARRY_ITEMS: junk barrels, gas cans, supply
	--              crates). Never in the backpack: whatever gives one puts it in the sack / hands / at your feet.
	--   "Backpack" everything else: materials, fish, drinks, medkits, coins, decorations and towers (placed with 🔨).
	-- Every GEAR_WEAPONS weapon, every Cooked FOODS meal and every CARRY_ITEMS thing is added by ItemInfo; list the rest here.
	ITEM_SECTIONS = {
		Hand = { FishingRod = true, Axe = true, Floor = true, Reinforced = true, Torch = true, Lantern = true, Wall = true,
			HarpoonGun = true, NailGun = true, FlareGun = true, PipeBlaster = true,
			Pistol = true, PumpShotgun = true, ScopedRifle = true, AlienBlaster = true }, -- shooters: the Gun slot
		Grab = {} :: { [string]: boolean },
	},
	-- "Use" in the bag eats or drinks 1 (FoodService "Use"). Hunger for foods that have no number elsewhere
	-- (FLOAT_FOOD_ITEMS has Coconut and FoodCan). These numbers are cloud Claude's pick.
	ITEM_RENAMED = { WaterCannon = "DeckPump" }, -- old saves: an item that was cut becomes this one (InventoryService.SetAll)
	BAG_FOOD_HUNGER = { Tomato = 10, Drumstick = 20, Cookie = 10, GrilledFish = 30, Stew = 40 },

	-- Give items to a crewmate (InventoryService "Give", Bag panel 🎁 button; B-AI 2026-12-10, row 31 gap list).
	-- One tap = 1 of the picked item to the nearest crewmate (same CrewId) within Range studs. Packs and worn gear
	-- can't be given. The crewmate needs room in their bag for a new kind.
	GIVE_ITEM = {
		Range = 14, -- studs: how close the crewmate must be
		Cooldown = 0.25, -- seconds between a player's give taps
	},

	-- Fishing (FishingService). Cast -> wait for a bite -> hook it in time -> reel minigame.
	-- Caught fish are items ("Item_<Fish>"); the logbook is Player attributes "Fish_<Fish>" (times caught).
	FISH_CAST_MIN = 6, -- studs: closest the bobber can land (horizontal, from the player)
	FISH_CAST_RANGE = 40, -- studs: farthest the bobber can land
	FISH_BOBBER_OFFSET = 0.2, -- studs above the raft deck height (sea level until real water exists)
	FISH_LINE_BREAK_DISTANCE = 60, -- studs: player this far from the bobber snaps the line
	FISH_BITE_MIN = 2, -- seconds after the cast before a bite, at the earliest (was 3)
	FISH_BITE_MAX = 5, -- ...and at the latest (was 9: kids waited and gave up)
	FISH_BITE_WINDOW = 3, -- seconds to hook a bite (was 1.5); a missed bite comes back (FISH_EASY.RebiteSeconds)
	FISH_REQUEST_COOLDOWN = 0.4, -- seconds between Cast / Hook / Cancel / Eat requests
	FISH_ZONE_UPDATES_PER_SEC = 20, -- most "Zone" updates the server accepts per second
	FISH_ZONE_RISE_ACCEL = 3.2, -- reel bar: catch zone acceleration up while holding (bar heights/s²)
	FISH_ZONE_FALL_ACCEL = 2.6, -- ...and down while not holding
	FISH_ZONE_MAX_SPEED = 1.4, -- bar heights per second; the server rejects faster zone moves
	FISH_REEL_START = 0.3, -- progress (0..1) when the reel starts
	FISH_REEL_GAIN_PER_SEC = 0.22, -- progress per second while the fish is inside the catch zone
	FISH_REEL_MAX_SECONDS = 30, -- the fish gets away after this long
	FISH_EAT_COOLDOWN = 1, -- seconds between eating fish
	-- Carry a downed crewmate (B-AI 2026-12-10, row 31 gap list; RescueCarryService). A crewmate holds the "Carry"
	-- prompt (key F) on a downed friend: they go over your shoulder and you walk at Speed x normal (no running).
	-- F again ("Put down") lays them on the floor in front of you. Put them down to revive them (Revive is off while
	-- carried). Only your own crew can carry you.
	RESCUE_CARRY = {
		Enabled = true,
		Hold = 0.5, -- seconds to hold the prompt
		Reach = 9, -- studs (server allows +4 for lag)
		Speed = 0.7, -- carrier WalkSpeed share while carrying
		JumpShare = 0.5, -- carrier JumpHeight share while carrying
	},
	-- Fishing fight (B-AI 2026-12-10, A-AI's "fishing feels flat"; FishMotion + FishingService + Fishing.client).
	-- While reeling, the fish sometimes PULLS: it darts hard up or down the bar for a moment (more often for fish
	-- with a higher FISH_TYPES Speed). Keeping the zone on a pulling fish builds line tension (TensionRise x Speed
	-- per second); at 1 the line snaps. Let go for a beat and it drains (TensionDrain per second). Everyone sees the
	-- bobber splash and tug during a pull; the reeler gets a "PULL!" flash, a red tension bar and a small shake.
	FISH_FIGHT = {
		Enabled = true,
		FirstPullAfter = 1.5, -- seconds into the reel before the first pull
		PullEvery = 3.2, -- seconds between pulls for a Speed 1 fish (divided by Speed)
		PullJitter = 0.4, -- +-40% on that gap
		PullSeconds = { 0.6, 1.1 }, -- how long one pull lasts
		PullSize = 0.22, -- bar heights the fish darts at the peak of a pull
		TensionRise = 0.9, -- tension per second x Speed while the zone stays on a pulling fish
		TensionDrain = 0.6, -- tension per second back down otherwise
		SplashRate = 45, -- bobber splash particles per second during a pull
		BobberTug = 0.35, -- studs the bobber dips (and jiggles) during a pull
		ShakeDegrees = 0.5, -- reeler's camera shake during a pull
	},
	-- Fishing a young kid can do (brother A 2026-12-12: his little brother tried it and didn't want to play any more).
	-- One button, a big "NOW!" moment, a wide zone, no fail spiral, first catches all but guaranteed.
	FISH_EASY = {
		FirstCatches = 3, -- a player's first 3 fish: the bite hooks itself, the zone is huge, nothing is lost outside it
		AutoHookAfter = 0.9, -- seconds into a bite before it hooks itself (first catches; a tap is faster)
		RebiteSeconds = 1.5, -- a missed bite comes back this long after (later catches); the cast never ends
		ZoneMult = 1.6, -- catch zone = fish Zone x this (was x1)
		EasyZoneMult = 2.4, -- ...for the first catches
		ZoneMax = 0.6, -- never more than this share of the bar
		EasyGainMult = 1.6, -- first catches fill faster
		LossMult = 0.4, -- progress lost outside the zone x this (was x1)
		Floor = 0.12, -- progress never drops under this: the fish can't get away by slipping out of the zone
		TensionMult = 0.5, -- line tension builds at half speed (first catches: none)
		YankLoss = 0.12, -- full tension = a yank (this much progress back), never a snapped line
		Assist = 2.2, -- first catches: the zone drifts toward the fish (bar heights/s² per bar height away)
	},
	FISH_NEEDS_ROD = true, -- casting needs a "FishingRod" item (crafted by hand, see CRAFT_RECIPES); not used up
	-- Weight = how often it bites; Speed = how fast it darts on the reel bar (1 = calm);
	-- Zone = catch zone height (fraction of the bar); Loss = progress lost per second outside the zone;
	-- Food = hunger restored when eaten raw; Time = "Any" | "Day" | "Night".
	-- Names are letters only (they are item names too).
	-- Real Gulf of Mexico fish (brother A 2026-12-09 "different types of real fishes"). Moonfish -> Tarpon.
	FISH_TYPES = {
		Sardine = { Weight = 30, Speed = 0.8, Zone = 0.34, Loss = 0.12, Food = 8, Time = "Any" },
		Mackerel = { Weight = 22, Speed = 1.1, Zone = 0.3, Loss = 0.15, Food = 14, Time = "Day" }, -- Spanish mackerel
		Catfish = { Weight = 18, Speed = 1.0, Zone = 0.28, Loss = 0.15, Food = 18, Time = "Any" }, -- hardhead catfish
		Sheepshead = { Weight = 16, Speed = 1.0, Zone = 0.3, Loss = 0.14, Food = 15, Time = "Day" },
		Pompano = { Weight = 14, Speed = 1.2, Zone = 0.28, Loss = 0.16, Food = 16, Time = "Day" },
		Flounder = { Weight = 14, Speed = 0.9, Zone = 0.3, Loss = 0.14, Food = 18, Time = "Night" },
		SpeckledTrout = { Weight = 14, Speed = 1.2, Zone = 0.27, Loss = 0.16, Food = 16, Time = "Night" },
		Redfish = { Weight = 12, Speed = 1.3, Zone = 0.26, Loss = 0.18, Food = 22, Time = "Any" },
		Eel = { Weight = 10, Speed = 1.6, Zone = 0.24, Loss = 0.2, Food = 16, Time = "Night" },
		RedSnapper = { Weight = 9, Speed = 1.4, Zone = 0.24, Loss = 0.2, Food = 26, Time = "Day" },
		Grouper = { Weight = 6, Speed = 1.3, Zone = 0.24, Loss = 0.2, Food = 32, Time = "Any" },
		MahiMahi = { Weight = 5, Speed = 1.6, Zone = 0.22, Loss = 0.22, Food = 30, Time = "Day" },
		Tuna = { Weight = 4, Speed = 1.5, Zone = 0.22, Loss = 0.2, Food = 34, Time = "Day" }, -- yellowfin
		Tarpon = { Weight = 2, Speed = 2.0, Zone = 0.2, Loss = 0.25, Food = 40, Time = "Night" }, -- the silver king
	},

	-- Crafting (CraftingService). Tier 0 = by hand anywhere; tier 1/2 = stand within CRAFT_BENCH_REACH of a
	-- Workbench / Workshop piece on your crew's raft. Output and cost names are items ("Item_<Name>").
	-- Order here = order in the Craft panel (C). Pieces (Workbench, Workshop, Reinforced) are placed in build mode.
	CRAFT_REQUEST_COOLDOWN = 0.3, -- seconds between craft requests from one player
	CRAFT_BENCH_REACH = 12, -- studs from the bench piece's centre
	CRAFT_BENCH_SCAN_SECONDS = 0.3, -- how often the server refreshes the "BenchTier" Player attribute (for the UI)
	-- Craft panel groups & 4 clean tabs: Deck & Hull, Core Stations, Defenses, Vehicles & Shelter.
	CRAFT_KIND_ORDER = { "Deck", "Tools", "Gear", "Light", "Materials", "Decor", "CoreStations", "Raft", "Defenses", "VehiclesShelter", "Boats" },
	CRAFT_KIND = {
		FishingRod = "Tools", Axe = "Tools", Spear = "Tools", Crowbar = "Tools", Slingshot = "Tools", BoatHook = "Tools",
		NailGun = "Tools", HarpoonGun = "Tools",
		BigSack = "Gear", LifeJacket = "Gear", BarnacleArmor = "Gear",
		Floor = "Deck", Reinforced = "Deck", Wall = "Deck", MetalWall = "Deck", Stairs = "Deck", Palisade = "Deck", Gate = "Deck", Lookout = "Deck", UpperDeck = "Deck",
		Torch = "Light", Lantern = "Light", Rope = "Materials",
		Flagpole = "Decor", Flamingo = "Decor", PalmPot = "Decor", BeachChair = "Decor", Planter = "Decor",
		-- Core Stations
		MarinaHelm = "CoreStations", ScrapCompactor = "CoreStations", BlueprintBoard = "CoreStations",
		GalleyTripod = "CoreStations", CargoContainer = "CoreStations", CrewBunk = "CoreStations",
		Grill = "Raft", CrabTrap = "Raft", Magnet = "Raft", PrepBench = "Raft", RainCatcher = "Raft",
		-- Defenses
		ArmoryBench = "Defenses", HarpoonTurret = "Defenses", PlasmaTurret = "Defenses",
		DeckPump = "Defenses", FlareLauncher = "Defenses",
		-- Vehicles & Shelter
		VehicleSlipway = "VehiclesShelter", RadarTower = "VehiclesShelter", MarinaGenerator = "VehiclesShelter", BoathouseCabin = "VehiclesShelter",
		Dinghy = "Boats", JetSki = "Boats", Airboat = "Boats", SalvageSub = "Boats",
	} :: { [string]: string },
	CRAFT_TABS = {
		{ Name = "Deck & Hull", Icon = "🪵", Kinds = { "Deck", "Tools", "Gear", "Light", "Materials", "Decor" } },
		{ Name = "Core Stations", Icon = "⚙️", Kinds = { "CoreStations", "Raft" } },
		{ Name = "Defenses", Icon = "🛡️", Kinds = { "Defenses" } },
		{ Name = "Vehicles & Shelter", Icon = "🚤", Kinds = { "VehiclesShelter", "Boats" } },
	} :: { { Name: string, Icon: string, Kinds: { string } } },
	-- Raft Level 1-10 Salvage Barge Progression (upgraded at the Sunny Bay Blueprint Board).
	RAFT_PROGRESSION = {
		MaxLevel = 10,
		Costs = {
			[2] = { Plank = 6, Scrap = 3 },
			[3] = { Plank = 10, Scrap = 6, Plastic = 4 },
			[4] = { Plank = 14, Scrap = 10, Rope = 3 },
			[5] = { Plank = 18, Scrap = 14, Plastic = 8, Rope = 4 },
			[6] = { Plank = 24, Scrap = 18, Plastic = 10, Rope = 5 },
			[7] = { Plank = 30, Scrap = 24, Plastic = 12, Rope = 6 },
			[8] = { Plank = 36, Scrap = 30, Plastic = 16, Rope = 8 },
			[9] = { Plank = 44, Scrap = 38, Plastic = 20, Rope = 10 },
			[10] = { Plank = 55, Scrap = 50, Plastic = 25, Rope = 12 },
		} :: { [number]: { [string]: number } },
	},
	TURRET_STATS = {
		HarpoonTurret = { Range = 75, Damage = 24, Cooldown = 1.4, BeamColor = Color3.fromRGB(255, 210, 88) },
		PlasmaTurret = { Range = 95, Damage = 42, Cooldown = 0.85, BeamColor = Color3.fromRGB(92, 255, 168) },
	},
	CRAFT_TILE = 92, -- px, one item tile (the whole panel shrinks to fit a phone; 5 across, 3 rows)
	CRAFT_RECIPES = {
		{ Name = "FishingRod", Tier = 0, Amount = 1, Cost = { Plank = 2, Plastic = 1 } },
		{ Name = "Floor", Tier = 0, Amount = 1, Cost = { Plank = 2 } }, -- a raft floor in your hand (tool bar); by hand, anywhere
		{ Name = "Axe", Tier = 0, Amount = 1, Cost = { Plank = 3 } }, -- brother A 2026-12-10: "axe isn't starter, have to craft it"
		{ Name = "Rope", Tier = 1, Amount = 1, Cost = { Plastic = 2 } },
		{ Name = "Spear", Tier = 0, Amount = 1, Cost = { Plank = 2, Scrap = 1 } }, -- the first real weapon (the start is a butter knife)
		{ Name = "Crowbar", Tier = 1, Amount = 1, Cost = { Scrap = 3, Plank = 1 } }, -- gear (docs/gear.md)
		-- Boss 2026-12-14 (a/real-tools, "change like almost all of these"): the bench keeps only plain tools with one
		-- clear job each. Slingshot (found in your first Crate), Boat Hook (mode starter) and the shooters left the
		-- bench: Harpoon Gun, Nail Gun and Barnacle Armor are sold by Captain Lou (TRADER_ITEMS "Gear"); the Water
		-- Cannon is gone (ResumeService turns an old one into a Harpoon Gun). Owned ones still work. docs/decisions.md.
		{ Name = "BigSack", Tier = 1, Amount = 1, Cost = { Plastic = 3, Rope = 1 } }, -- sack holds BIG_SACK_SIZE
		{ Name = "LifeJacket", Tier = 1, Amount = 1, Cost = { Plastic = 4, Rope = 1 } },
		-- a/raft-levels (boss 2026-12-14 "simple, not basic"): the Raft tab is Floor, Stairs, Wood Wall, Metal Wall, Rain
		-- Catcher, Grill, Crab Trap, Lantern, Potted Palm. Torch, Strong Floor, Log Fence, Gate, Tower, Upper Deck, Flag,
		-- Flamingo, Beach Chair and Planter are no longer crafted; ones already owned or placed still work.
		{ Name = "Stairs", Tier = 2, Amount = 1, Cost = { Plank = 6, Rope = 1 } }, -- up one level (RAFT_LEVELS)
		{ Name = "Lantern", Tier = 1, Amount = 1, Cost = { Scrap = 2, Plastic = 1, Rope = 1 } }, -- the one light (Torch merged in)
		{ Name = "Wall", Tier = 2, Amount = 2, Cost = { Plank = 4, Rope = 1 } }, -- Wood Wall round an edge floor (FLOOR_ADDONS)
		{ Name = "DeckPump", Tier = 2, Amount = 1, Cost = { Scrap = 4, Plastic = 3, Rope = 1 } }, -- raft defense (DECK_DEFENSE)
		{ Name = "FlareLauncher", Tier = 2, Amount = 1, Cost = { Scrap = 3, Plank = 2, Rope = 1 } },
		{ Name = "MetalWall", Tier = 3, Amount = 2, Cost = { Scrap = 4, Plank = 2 } }, -- stronger: the floor takes 1/4 of a hit
		{ Name = "PalmPot", Tier = 2, Amount = 1, Cost = { Plank = 2, Junk = 2 } },
		{ Name = "RainCatcher", Tier = 1, Amount = 1, Cost = { Plastic = 4, Rope = 1 } }, -- water maker (MACHINES.RainCatcher)
		{ Name = "Grill", Tier = 1, Amount = 1, Cost = { Scrap = 4, Plank = 3 } }, -- cooks fish (MACHINES.Grill), placed on a floor
		{ Name = "CrabTrap", Tier = 2, Amount = 1, Cost = { Plank = 6, Rope = 2 } }, -- catches fish (MACHINES.CrabTrap)
		{ Name = "Magnet", Tier = 2, Amount = 1, Cost = { Scrap = 5, Rope = 2 } }, -- catches scrap (MACHINES.Magnet)
		{ Name = "PrepBench", Tier = 1, Amount = 1, Cost = { Plank = 4, Scrap = 1 } }, -- food table next to the pot (PREP_BENCH)
		{ Name = "Dinghy", Tier = 2, Amount = 1, Cost = { Plank = 8, Plastic = 4, Scrap = 3 } }, -- a boat to drive (BoatService)
		{ Name = "JetSki", Tier = 3, Amount = 1, Cost = { Plastic = 8, Scrap = 6, Rope = 1 } }, -- fast, 2 seats
		{ Name = "Airboat", Tier = 4, Amount = 1, Cost = { Plank = 10, Scrap = 8, Plastic = 4, Rope = 2 } }, -- big fan, 4 seats
		{ Name = "SalvageSub", Tier = 2, RaftLevel = 8, Amount = 1, Cost = { Scrap = 60, Rope = 20, Plank = 30, Plastic = 25 } }, -- late-game Florida deepwell salvage submarine
		-- Modular Sunny Bay Salvage Barge Stations (Raft Level 1-10)
		{ Name = "MarinaHelm", Tier = 0, RaftLevel = 1, Amount = 1, Cost = { Plank = 5, Scrap = 3 } },
		{ Name = "ScrapCompactor", Tier = 0, RaftLevel = 1, Amount = 1, Cost = { Scrap = 4, Plank = 3 } },
		{ Name = "BlueprintBoard", Tier = 0, RaftLevel = 1, Amount = 1, Cost = { Plank = 4, Scrap = 1 } },
		{ Name = "GalleyTripod", Tier = 1, RaftLevel = 2, Amount = 1, Cost = { Scrap = 4, Plank = 4 } },
		{ Name = "CargoContainer", Tier = 1, RaftLevel = 3, Amount = 1, Cost = { Scrap = 8, Plank = 6 } },
		{ Name = "CrewBunk", Tier = 1, RaftLevel = 4, Amount = 1, Cost = { Scrap = 6, Plank = 6, Plastic = 4 } },
		{ Name = "VehicleSlipway", Tier = 1, RaftLevel = 3, Amount = 1, Cost = { Scrap = 8, Plank = 8, Rope = 2 } },
		{ Name = "RadarTower", Tier = 1, RaftLevel = 4, Amount = 1, Cost = { Scrap = 10, Plastic = 6, Rope = 2 } },
		{ Name = "MarinaGenerator", Tier = 2, RaftLevel = 5, Amount = 1, Cost = { Scrap = 12, Plastic = 6, Rope = 3 } },
		{ Name = "BoathouseCabin", Tier = 2, RaftLevel = 6, Amount = 1, Cost = { Plank = 14, Scrap = 10, Plastic = 6 } },
		{ Name = "ArmoryBench", Tier = 1, RaftLevel = 4, Amount = 1, Cost = { Scrap = 10, Plank = 5, Rope = 2 } },
		{ Name = "HarpoonTurret", Tier = 2, RaftLevel = 5, Amount = 1, Cost = { Scrap = 12, Plank = 4, Rope = 3 } },
		{ Name = "PlasmaTurret", Tier = 2, RaftLevel = 8, Amount = 1, Cost = { Scrap = 18, Plastic = 10, Rope = 4 } },
	},
	-- What each craftable is for (brother A 2026-12-12: the bench "does not give a description of what the item is, like
	-- what it's for and what it does"). One short line under the picked item's name in the craft panel: an icon + at
	-- most ~6 easy words. A recipe with no line here shows none.
	CRAFT_WHAT = {
		FishingRod = "🐟 Catch fish to eat",
		Floor = "➕ Makes your raft bigger",
		Axe = "🌴 Chop palm trees for planks",
		Rope = "🧶 Needed for better things",
		Spear = "⚔️ Hit monsters harder",
		Crowbar = "💥 Big, slow, strong hits",
		Slingshot = "🐦 Shoot birds for food",
		NailGun = "📌 Quick little shots",
		HarpoonGun = "🔱 Hooks on a rope, pulls it in",
		DeckPump = "🚒 Hose monsters off the raft",
		FlareLauncher = "🎆 Big light scares night monsters",
		BigSack = "🎒 Carry more stuff",
		LifeJacket = "🦺 Take less damage",
		BoatHook = "⚔️ Long reach weapon",
		BarnacleArmor = "🐚 Take much less damage",
		Reinforced = "🧱 Floor that is hard to break",
		Torch = "🔥 Light keeps night monsters away",
		Lantern = "🏮 Light keeps night monsters away",
		Wall = "🪵 Wood wall round the edge",
		MetalWall = "🔩 Strongest wall, needs scrap",
		Stairs = "🪜 Walk up and build higher",
		Grill = "🔥 Cook fish to eat",
		CrabTrap = "🦀 Catches fish while you wait",
		Magnet = "🧲 Pulls up scrap while you wait",
		PrepBench = "🍲 Put it by the pot for food",
		Palisade = "🛡️ Tall fence round your raft",
		Gate = "🚪 A fence you can walk through",
		Lookout = "🗼 Climb up, see far away",
		UpperDeck = "🪜 A second floor up high",
		Flagpole = "🚩 Your crew's flag",
		Flamingo = "🎉 Just for fun!",
		PalmPot = "🌴 Makes your raft pretty",
		BeachChair = "⛱️ Sit and relax",
		Planter = "🍅 Grows tomatoes to eat",
		RainCatcher = "💧 Makes drinking water",
		Dinghy = "🚤 A boat to go exploring",
		JetSki = "🛥️ Fast boat for two",
		Airboat = "🌀 Big boat for four",
		SalvageSub = "🤿 Deepwell Sub (Lvl 8 + 4 Parts · Dive & Sonar)",
		MarinaHelm = "⚓ Steer bridge & boost speed",
		ScrapCompactor = "⚙️ Shred junk into Scrap & Wood",
		BlueprintBoard = "📋 View & upgrade Raft Level (1–10)",
		GalleyTripod = "🍲 Cook fish & rations for stamina",
		CargoContainer = "📦 Shared crew cargo storage",
		CrewBunk = "🛏️ Rest, heal & set respawn",
		VehicleSlipway = "🏗️ Craft, launch & recall boats/sub",
		RadarTower = "📡 Spin radar & reveal Sunny Bay",
		MarinaGenerator = "⚡ Powers Safe-Zone Ring & turrets",
		BoathouseCabin = "🏠 Storm shelter + ladder to 2nd deck",
		ArmoryBench = "🔫 Craft ammo & upgrade weapons",
		HarpoonTurret = "🔱 Auto-targets & fires harpoons",
		PlasmaTurret = "⚡ Auto-targets & fires plasma",
	} :: { [string]: string },

	-- Boats (brother A 2026-12-10: "also transportation", then "couple different boats, something they have in Florida,
	-- boat physics, a better 3D boat"; BoatService). A crew's boats are moored at the raft while anyone owns one.
	-- Speed = studs a second flat out (swimming ~16), Accel = studs/s each second, Turn = radians a second,
	-- Grip = how fast sideways sliding stops (low = drifts in turns), Seats = riders including the driver.
	BOATS = {
		Dinghy = { Title = "Dinghy", Icon = "🚤", Speed = 34, Accel = 14, Turn = 1.7, Grip = 3.5, Seats = 2, Size = Vector3.new(4.4, 1.2, 9), Boost = false },
		JetSki = { Title = "Jet Ski", Icon = "🛥️", Speed = 52, Accel = 26, Turn = 2.6, Grip = 2.2, Seats = 2, Size = Vector3.new(2.8, 1.2, 7), Boost = true },
		Airboat = { Title = "Airboat", Icon = "🌀", Speed = 46, Accel = 17, Turn = 2.1, Grip = 1.3, Seats = 4, Size = Vector3.new(6.5, 1.2, 12), Boost = true },
		SalvageSub = { Title = "Deepwell Salvage Sub", Icon = "🤿", Speed = 34, Accel = 12, Turn = 1.45, Grip = 2.4, Seats = 4, Size = Vector3.new(6.8, 5.2, 16), Boost = true, Submersible = true },
	},
	-- Florida Deepwell Salvage Submarine (late-game submersible: ReplicatedStorage.Assets.SalvageSub auto-bind + procedural fallback, 4 seats, floodlights, sonar pulse).
	SALVAGE_SUB = {
		Submersible = true,
		WaterlineOffset = -0.35, -- sits low in the water at surface (conning tower above waves)
		MinDepth = -56, -- studs below sea surface (deep Deepwell abyssal trench tier)
		DiveSpeed = 14, -- studs/s diving & surfacing
		TopSpeed = 36, -- matches BOATS.SalvageSub.Speed
		Seats = 4,
		SonarCooldown = 4.0, -- seconds between defensive sonar pulses
		SonarRadius = 75, -- studs shockwave & chest-scan radius
		SonarDamage = 55, -- sonar shockwave damage to nearby hostile sea creatures/enemies
		SonarKnockback = 42, -- horizontal push on hit enemies
		SonarScanSeconds = 8, -- how long sonar highlights nearby sunken chests/vaults
		SalvageClawReach = 24, -- studs: hydraulic claw vacuums sea loot while seated in sub
		FloorClearance = 4.0, -- minimum clearance above seafloor
		FbxYawDeg = 0, -- optional yaw offset for imported ReplicatedStorage.Assets.SalvageSub
		Parts = {
			{ Key = "SubFrame", Title = "Sub Hull Frame", Where = "Sunken Lockbox or Supply Drop" },
			{ Key = "SubDome", Title = "Acrylic Bubble Dome", Where = "Mall / Clinic / School Gold Safe" },
			{ Key = "SubSonarRig", Title = "Sonar & Floodlight Rig", Where = "Beat any Boss or 3rd Raider Nest" },
			{ Key = "SubCore", Title = "Deepwell Ballast Core", Where = "Deepwell Safe or Day 35+ Dawn" },
		},
	},
	-- Boost (brother A 2026-12-11: "some faster if boat has boost never long boosts", "Add boost to some boats"): boats with
	-- Boost = true in BOATS get a short burst (PC Shift, controller X / square, phone the round 🔥 button). The server
	-- checks it (BoatService: only the driver, the cooldown) and lets the boat go SpeedMult times its top speed for
	-- Seconds, then Cooldown seconds before the next one. Grace = seconds after a boost the server still takes the
	-- faster speed (the boat glides back down to its normal top speed).
	BOAT_BOOST = {
		Seconds = 1.5,
		Cooldown = 6, -- counted from when the boost ends
		SpeedMult = 1.45,
		AccelMult = 3, -- pulls this many times harder while boosting (a clear kick)
		Grace = 2.5,
		SpinMult = 1.8, -- the propeller / fan spins this much faster
		SprayMult = 2.2, -- jet, haze and side spray this much stronger
		FovKick = 7, -- degrees the driver's view widens for the burst
		HintSeconds = 6, -- the driver's "how to drive" card shows this long, then the speed gauge has that spot
	},
	-- Seat swap (brother A 2026-12-11: "seat switching while driving"): while in a boat, one control moves you to the next
	-- free seat (driver <-> passenger). PC Key, controller Pad, phone the 🪑↔️ button above jump (MobileHud). The client
	-- sends only a seat number; BoatService checks you sit in that boat, are alive, the seat is free, and the cooldown.
	BOAT_SEAT_SWAP = {
		Key = Enum.KeyCode.Z, -- free on PC (C = dive, F = grab, Shift = boost, E/R = prompts)
		Pad = Enum.KeyCode.DPadLeft, -- free on a controller (X = boost, Y = hit, B = drop, A = jump)
		Cooldown = 0.6, -- seconds between two swaps
	},
	-- Spinning propellers (same list: "propeller on boats needs to spin"). The boat looks are one-piece Studio AI meshes,
	-- so each boat with a propeller gets its own small spinning one (BoatService builds it, BoatView spins it, near the
	-- camera only). At = centre from the Hull centre (studs; -Z is the bow), Radius = blade length, Blades = how many,
	-- Pitch = blade twist (radians), Spin = radians a second at full throttle. Jet ski: none (its pump is inside; the jet
	-- of water shows it). Move At if a prop sits off its motor in Studio.
	BOAT_PROPS = {
		Dinghy = { At = Vector3.new(0, -0.3, 4.35), Radius = 0.6, Blades = 3, Pitch = 0.45, Spin = 40, Blade = Color3.fromRGB(205, 210, 216), Hub = Color3.fromRGB(220, 60, 50) },
		Airboat = { At = Vector3.new(0, 3.8, 4.5), Radius = 2.5, Blades = 2, Pitch = 0.3, Spin = 26, Blade = Color3.fromRGB(245, 242, 232), Hub = Color3.fromRGB(40, 44, 52) },
		SalvageSub = { At = Vector3.new(0, -0.1, 8.2), Radius = 1.35, Blades = 4, Pitch = 0.42, Spin = 34, Blade = Color3.fromRGB(235, 195, 55), Hub = Color3.fromRGB(48, 56, 66) },
	} :: { [string]: { At: Vector3, Radius: number, Blades: number, Pitch: number, Spin: number, Blade: Color3, Hub: Color3 } },
	BOAT_PROP_VIEW_DISTANCE = 220, -- studs: props further than this from the camera don't spin (phones)
	-- Boat feel (BoatSim, rework 2026-12-11, brother A: "everything is slop rn"): how input eases in, brakes, turns and
	-- how the hull rides the water. Per-boat speed/turn/grip stay in BOATS.
	BOAT_HANDLING = {
		Headroom = 4, -- studs above the sea: a part whose bottom is higher (a causeway deck) is overhead, boats sail under it
		ThrottleIn = 2.5, -- throttle per second toward full (0.4 s from stop to full power)
		ThrottleOut = 4, -- per second back to zero when you let go
		SteerEase = 7, -- how fast steering follows the stick
		ReverseShare = 0.4, -- top speed backwards, as a share of forward
		BrakeMult = 2.2, -- pulling back while moving forward slows this many times faster than speeding up
		CoastMult = 0.5, -- off the throttle: glide down at this share of the boat's acceleration
		TurnStill = 0.35, -- share of full turning while barely moving
		TurnTopLoss = 0.2, -- a little wider turns at top speed
		TurnEase = 5, -- how fast the turn rate follows the steering
		CarveSlide = 0.35, -- how much a turn throws the stern out (drift)
		MaxSlide = 0.45, -- sideways slide is at most this share of top speed (the server checks the same)
		LeanTurn = 0.14, -- lean into turns
		LeanSlide = 0.15, -- lean while sliding
		PlaneLift = 0.25, -- studs the hull rises at top speed
		NoseUp = 0.08, -- nose up at top speed (radians)
		SquatPitch = 0.06, -- extra nose lift while speeding up
		SendHz = 20, -- server boat updates per second (the clients glide between them)
		CorrectRate = 2.5, -- the driver's screen eases toward the server this fast (per second)
		SnapDistance = 14, -- further off than this: glide back to the server's spot
	},
	-- The driver holds the handlebars and sways with the waves (Studio AI generate_animation, 3 s loop: "a person sits on
	-- a low seat with knees bent forward, holds a boat steering handlebar in front of the chest with both hands...")
	BOAT_DRIVE_ANIM = "rbxassetid://89696119956746",
	BOAT_ORDER = { "Dinghy", "JetSki", "Airboat", "SalvageSub" }, -- worst to best: a player who picked none has their best one out (BoatService)
	BOAT_RETURN_SECONDS = 90, -- left empty this long further than BOAT_RETURN.FarStuds from the raft: it comes home
	-- Boats come home (brother A 2026-12-12 "boats spawn back at raft if you are at raft and it isn't or too far away
	-- for too long, unless another crew member gets on it"; BoatService). Never while anyone sits in it. Home = fade out,
	-- a splash, fade back in at its mooring (FadeSeconds each way). Studs from its mooring; seconds.
	BOAT_RETURN = {
		NearStuds = 40, -- closer than this to its mooring counts as "at the raft" already
		OwnerAtRaftStuds = 45, -- the owner (the player who has this boat out) stands this close to the mooring...
		OwnerAtRaftSeconds = 3, -- ...this long, and the boat is away: it comes home
		EmptySeconds = 10, -- and the boat has been empty at least this long (a crewmate who just hopped off isn't stranded)
		CrewNearStuds = 25, -- a crewmate standing this close to the boat keeps it there (about to get back on)
		FarStuds = 400, -- further than this...
		StolenSeconds = 15, -- a stolen boat its thief left goes home after this long (any distance)
		FadeSeconds = 0.6,
	},
	-- Boat theft (same ask: "they can only hijack the boat if they have lock pick ... anti theft and alarm"). Only a
	-- player from another crew with a Lock Pick (found in Lockboxes and Gold Safes: CHEST_TIERS LockPickChance) can take
	-- a boat: hold the "Pick" prompt Hold[boat] seconds. The first try only beeps (a warning, nothing happens); trying
	-- again within WarnMemory seconds sets the alarm off and the thief takes the wheel (the pick is used up). The alarm:
	-- siren, flashing lights and a 🚨 over the boat for everyone within SeeStuds; the boat's crew get a 🚨 and an arrow
	-- on screen wherever they are. It rings AlarmSeconds, and stays on while the thief is aboard.
	BOAT_THEFT = {
		Hold = { Dinghy = 1.5, JetSki = 2.5, Airboat = 3.5, SalvageSub = 4.5 } :: { [string]: number },
		PromptStuds = 10,
		WarnMemory = 60,
		TryCooldown = 1,
		AlarmSeconds = 12,
		SeeStuds = 220,
		MaxPicks = 3, -- most Lock Picks one player carries
		BeepSound = "rbxassetid://7743999789", -- "countdown-beep" (already used by LobbyHud)
		SirenSound = "rbxassetid://9114024787", -- Damage Zone Alarm 2 (already our flood siren)
		-- The thief keeps it (brother A 2026-12-12: "The thief keeps it but every time to get on it has to lock pick, if
		-- you recover stolen boat you are compensated money ... You lose the boat, can buy a new one"). A thief at the
		-- wheel who gets AwayStuds from where they picked it, or keeps it KeepSeconds, owns it: the owner loses it (💔) and
		-- may make that kind again. It stays "hot": the thief's crew picks the lock (a Lock Pick) for every drive. The old
		-- owner's crew picking it back: it goes away; the old owner gets the boat back if they have none of that kind,
		-- else RecoverPayout coins. false = it only comes home once the thief gets off (StolenSeconds), never kept.
		ThiefKeeps = true,
		AwayStuds = 150,
		KeepSeconds = 60,
		RecoverPayout = { Dinghy = 60, JetSki = 120, Airboat = 160, SalvageSub = 320 } :: { [string]: number },
	},
	BOAT_BOUNCE = 0.35, -- hitting land or a wall throws you back this much of your speed
	-- Crash (brother A 2026-12-10: "when going too fast and crash with no brakes you fly off and take a bit damage,
	-- which should be easy to prevent"): hit land or a wall faster than this share of the boat's top speed and every
	-- rider flies off and loses BOAT_CRASH_DAMAGE health. Slower (let go of W or tap S) = only the bounce.
	-- A red crash cue ("Slow down", EdgeWarn at the top edge) shows when you're that fast and something is within BOAT_WARN_SECONDS of travel ahead.
	BOAT_CRASH_FRACTION = 0.7,
	BOAT_CRASH_DAMAGE = 12,
	BOAT_CRASH_FLING = Vector3.new(0, 55, -38), -- studs/s: up, and forward over the bow (-Z = the boat's forward)
	BOAT_WARN_SECONDS = 1.1,
	-- Splashes (same list: "water effects with boat like splashes"): bow spray above this share of top speed,
	-- side spray when sliding, a big splash on a bump or crash.
	BOAT_SPRAY_FRACTION = 0.35,
	-- The boat's own controls seen from outside (shared HelmLook, the same bar you hold in first person): where the
	-- helm frame sits on the boat (boat space, -Z = forward) and how much bigger than the first-person copy it is.
	-- Only boats whose mesh has no clear control of its own; the Dinghy's outboard mesh already has its tiller.
	BOAT_HELM = {
		JetSki = { Kind = "Bars", At = CFrame.new(0, 1.6, -1.3) * CFrame.Angles(math.rad(-15), 0, 0), Scale = 1.2 },
	},
	-- Dinghy look (B-AI, DinghyLook.luau): a Studio AI mesh skin (white boat, red stripe, benches, outboard) over
	-- BoatService's part boat, which stays as invisible collision. Mesh = "" keeps the part look.
	BOAT_LOOK = {
		Mesh = "rbxassetid://135315832758646",
		Texture = "rbxassetid://77866218567668",
		Size = Vector3.new(4.4, 2.4, 8.6), -- stretched to the part boat (hull 4.4 wide, bow to motor ~9)
		Offset = Vector3.new(0, 0.6, -0.6), -- from the Hull centre: bottom at the hull bottom, bow at the wedge tip
		Hide = { "Hull", "Stripe", "Floor", "Bow", "Rail", "Bench", "Motor", "MotorCap", "Prop", "DriverSeat" },
	},

	-- Light and the safe circle (brother A 2026-12-09: "torches give the raft its circle perimeter, expanded based on
	-- where the torch is and what kind"). Like the campfire circle in the survival hits: the light is your base. Mimics
	-- come from the dark and love light but can't stand inside it (story.md §0): they circle at its edge and only hit
	-- what is outside. 2026-12-09 brother A: "your first light gives you your original perimeter and the torches give
	-- smaller ones, protecting the dark parts of the boat". So there are two kinds of circle (shared Light.luau):
	--   the campfire's (raft attribute "SafeRadius", round the raft core): LIGHT_FIRE_RADIUS + LIGHT_FIRE_PER_LEVEL *
	--     (FireLevel - 1) while it burns, 0 when it is out;
	--   one small circle round every torch / lantern on a floor (TORCH_KINDS Radius), lighting that dark corner.
	-- Raid nights (MIMIC_RAID_*) ignore the light: raiders go for the fire and for loose things.
	LIGHT_FIRE_RADIUS = 26, -- the campfire is your main safe circle (around the core)
	LIGHT_FIRE_PER_LEVEL = 3,
	LIGHT_SEAL_GIVE = 2.5, -- studs: an edge floor this far outside a torch circle still counts as ringed (a torch on every other edge floor seals it)
	BASE_OUTLINE_PAD = 7, -- studs of water between the full floor rectangle and the big base outline (LightView)
	LIGHT_UPDATE_SECONDS = 1,
	-- Fire lights by day (shared Light.SetFull / LightService): the campfire, base fill and camp torches burn at
	-- this share of their night brightness at noon, so the sun doesn't bleach what stands near them. 1 = no dimming.
	DAY_DIM = { Day = 0.08 },
	LIGHT_EDGE_GAP = 2, -- studs: mimics stay this far outside the circle
	TORCH_KINDS = {
		Torch = { Radius = 10, Order = 1, Light = Color3.fromRGB(255, 170, 80) },
		Lantern = { Radius = 16, Order = 2, Light = Color3.fromRGB(255, 220, 140) },
	} :: { [string]: { Radius: number, Order: number, Light: Color3 } },
	TORCH_MAX = 10, -- torches per raft
	-- Raids (MimicService; brother A 2026-12-09 "when enemies raid they try to put out the fire and steal valuables
	-- that are loose"): raids come on set crew days per kind (RAID_DAYS, shared RaidDays.luau). The dawn banner says
	-- which. On a raid night: more mimics; they ignore the light; each one goes for
	-- the nearest loose thing on/near your raft (grabs it and swims off: hit it to make it drop it) or else the fire
	-- (each hit takes MIMIC_RAID_DOUSE fuel). Normal nights: they only bite what is in the dark.
	-- Set days per raid kind, on the crew's own day (brother A 2026-12-10: "make certain raids on certain days not too
	-- early in game", "make raids around same days and depending on which type of raid"). The hits: 99 Nights'
	-- cultists start around day 3-4; 100 Days at Sea has one special raid a night. First day, then every N days.
	-- Raiders 4, 8, 12 ... / Aliens 7, 13, 19 ... (odd: never a Raiders night) / DayBoat 6, 10, 14 ... (by day).
	RAID_DAYS = {
		Raiders = { First = 4, Every = 4 }, -- raider boats at night (MimicService)
		Aliens = { First = 7, Every = 6 }, -- saucers from the mothership (AlienService)
		DayBoat = { First = 6, Every = 4 }, -- a raider boat at midday (MimicService)
	},
	MIMIC_DAY_RAID_AT = 0.45, -- share of the day gone when the day boat rows in
	-- Raider boats come from far off (brother A 2026-12-10: "make them come in ... from a distance where you cant just
	-- see them spawn"): they appear this far out, faded in, and row to the raft at this speed.
	RAIDER_BOAT_FROM = 420, -- studs from the raft core
	RAIDER_BOAT_SPEED = 18, -- studs per second (~22 s to arrive)
	RAIDER_BOAT_FADE = 3, -- seconds to fade in out there
	MIMIC_DAY_RAID_SIZE = 2, -- raiders on a day boat
	MIMIC_RAID_EXTRA = 2, -- extra mimics per raft on a raid night
	MIMIC_RAID_DOUSE = 4, -- fire fuel one raider hit puts out (12 put a full fire out in 6 s in the test: no time to fight)
	MIMIC_RAID_FLEE = 70, -- studs from the raft core a thief swims to before it is gone with your thing
	-- Raider Nest (RaiderNestService + RaiderNest.client, A-AI 2026-12-11; story.md "The raider nests"). The morning
	-- after a crew's raider night a nest appears in the emptiest stretch of sea round its town: raider boats tied to a
	-- half-sunk fishing boat, guards, smoke + a flag and a map pin, and a chest with what the raiders took that night.
	-- Beat the guards, open the chest, it sinks. One per crew; the next raider night replaces one nobody cleared.
	-- Every BigEvery-th nest is big: an empty middle ("NestHeart", Boss = "OldToot") for a boss added later.
	RAIDER_NEST = {
		Enabled = true,
		AppearDelay = 6, -- seconds after dawn
		MinDistance = 260, -- studs from the crew raft (a short boat ride, not on top of the base)
		MaxDistance = 700, -- studs (the farthest town place caps it on a small map)
		Clear = 90, -- studs of open sea it keeps from every place, landmark, raft and tagged map piece
		PlaceRadius = 80, -- a place's size when its model is not in this place (test place)
		Guards = 3, -- guards on the first nest
		GuardsPer = 1, -- one more per nest already cleared
		GuardsMax = 7,
		BigGuards = 2, -- extra guards on a big nest
		Tough = 0.2, -- guard health and bite x (1 + Tough x nests cleared)
		GuardLeash = 34, -- studs a guard goes from its post
		GuardWindup = 0.8, -- seconds a guard rears up (the tell) before its bite; step out of reach or dodge
		BigEvery = 3,
		StolenMax = 12, -- stolen things kept per crew for its chest
		Stash = { Plank = 6, Plastic = 4, Scrap = 3, Rope = 2 }, -- a fair stash for each crewmate near the chest
		StashPer = 0.25, -- the stash grows x (1 + StashPer x nests cleared)
		BigStash = { Rope = 2, Scrap = 4 }, -- added on a big nest
		Coins = { 4, 8 }, -- coins each (x2 on a big nest)
		ShareRange = 60, -- crewmates this close to the chest get the stash
		OpenHold = 1, -- seconds to hold the chest prompt
		SinkSeconds = 4,
		SinkDepth = 26,
		-- the evening before a raider night: a far horn, an edge icon, a quick look at raider lights on the horizon
		WarnBefore = 24, -- seconds before dusk
		WarnLights = 380, -- studs out the raider lights flicker
		Glance = 2.6, -- seconds the camera looks out there (0 = no glance)
		AnimRange = 420, -- studs: boats bob and flags wave only this close (LiteMode halves it)
		PinHide = 60, -- studs: the floating pin hides this close
	},
	-- What the fights leave behind (AftermathService, Aftermath.client; story.md "Fallen Light" and "What the bosses
	-- left behind"; A-AI 2026-12-11, brother A "everything you missed like this relay"). Nothing here is locked: each
	-- thing APPEARS or OPENS because the crew won a fight.
	AFTERMATH = {
		Enabled = true,
		AnimRange = 320, -- studs: bits bob and spin only this close (LiteMode halves it)
		PinHide = 50, -- studs: a floating pin hides this close
		PromptDistance = 9, -- studs for crate / clue prompts (the server allows +5)
		OpenHold = 0.6, -- seconds to hold a crate's prompt
		-- Fallen Light: beat every saucer of an alien night and the last one falls burning into the bay; next morning
		-- its crash site is there (one per crew; the next crash replaces it). Three looks, in order: a sandbar, a house
		-- roof, a car park roof; site 3's clue points at Deepwell Rig 7 (where the mothership lives) with a 👽 pin.
		Crash = {
			AppearDelay = 8, -- seconds after dawn
			MinDistance = 200, MaxDistance = 560, -- studs from the crew raft
			Size = 30, -- studs of the site's own radius (open sea kept round it: RAIDER_NEST.Clear)
			FallSeconds = 4.5, -- the burning saucer's fall
			FallDrop = 26, -- studs it sinks into the crater at the end
			Bits = 6, BitsPer = 2, BitsMax = 10, -- glowing bits: Bits, + BitsPer for each earlier crash
			BitLoot = { Scrap = 2 }, -- each bit (alien hull scrap: an existing loot kind)
			BitCoins = { 1, 3 },
			PickRange = 6, -- studs: walk into a bit to take it
			RigBearing = 195, RigDistance = 1000, -- where Deepwell Rig 7 is if ACT1_PLACES has no "DeepwellRig"
			-- the clue in each wreck (story.md "Fallen Light"); crash 4+ repeats the last one
			Clues = {
				{ Title = "Tag in the wreck", Text = "A Deepwell tag inside the saucer: \"CORE SAMPLE 14-C · 9,800 FT DOWN · MARCH 13 · KEEP COLD\". They came to take it back." },
				{ Title = "Radio in the wreck", Text = "A coast guard radio, still on. Last call, MARCH 17: \"The lights fly home at dawn. All of them, the same way. South, to the rig.\"" },
				{ Title = "Glowing map", Text = "The saucer's screen still glows: our bay, and every light's path drawn to one spot. Deepwell Rig 7. The big ship lives under it." },
			},
			Logs = {
				"A saucer fell burning into the bay. Its wreck is out there.",
				"Another saucer came down, on a roof. Glowing bits everywhere.",
				"The third saucer crashed. Its map points at Deepwell Rig 7.",
			},
			-- The Alien Blaster (a/guns-2): every crash site has a cracked glowing pod by the clue with a living blaster
			-- in it. Each crewmate who doesn't have one may take one (prompt "Take", Hold seconds).
			Blaster = { Item = "AlienBlaster", Hold = 0.8, Offset = Vector3.new(-6, 0, 2) },
		},
		-- Big Sal beaten: the aid-crate shed by the Courts (a Part named "AidRoom" in the PalmettoCourts
		-- template marks it; else a code-built garage roof just outside the Courts, raft side) rolls its door up. Inside:
		-- crates (each opened once per run by one crewmate) and Sal's map; a 📦 pin and one last aid crate float by
		-- NextPlace, where the drop planes went (east, the Deepwell trucks' road).
		Aid = {
			Place = "PalmettoCourts",
			Crates = {
				{ Look = "Aid", Loot = { FoodCan = 3, WaterBottle = 2 } },
				{ Look = "Aid", Loot = { Medkit = 1, Rope = 3 } },
				{ Look = "Aid", Loot = { Scrap = 4, Plastic = 4, Coins = 10 } },
			},
			NextPlace = "Causeway",
			NextLoot = { FoodCan = 2, Medkit = 1, Coins = 15 }, -- the last aid crate by the causeway
			-- The shed beside Sal's dry roof (a/fixes-1): on the next block's roof, X studs to his side, Z back (his
			-- lair's own space: -Z = toward the raft). 23 = half his block + 15 = half the shed roof + a 1-stud gap.
			NextToLair = { X = 39, Z = 6 },
			Note = { Title = "Sal's map", Text = "Red X by the Causeway: \"LAST CRATES FELL HERE · APRIL 2\". An arrow east: \"PLANES WENT TO THE WALL\"." },
			Log = "Big Sal's aid room is open. His map shows where the last crates fell.",
		},
		-- Shellback (Boss1) beaten: the stadium's gate in town (town plan: Bearing 30, Distance x MAP_SPREAD) opens and
		-- the crew can walk into the team room behind it. A template Model tagged "AftermathRoom" (attribute Kind =
		-- "Stadium", a Part "Gate", Parts tagged "RewardSpot") replaces the code-built gate when one exists.
		Stadium = {
			Bearing = 30, Distance = 520,
			Crates = {
				{ Look = "Cooler", Loot = { WaterBottle = 3, FoodCan = 3 } },
				{ Look = "Aidkit", Loot = { Medkit = 2, Torch = 2 } },
				{ Look = "Locker", Loot = { Coins = 25, Scrap = 6 } },
			},
			Note = { Title = "Shelter log", Text = "STADIUM STORM SHELTER · MARCH 15: 212 of us in the stands. MARCH 20: Deepwell boats took 40 east, \"workers only\". MARCH 22: the crab came up through the field. Everyone out." },
			Log = "The stadium gate is open. The team room is dry inside.",
		},
	},
	-- Hank's camp (CampService, brother A 2026-12-09 "one closer with a starter NPC that helps"): the gas station owner
	-- who stayed, on a lit plank float by Sunny Bay Gas (the closest place). Gives a new player Torches + tips.
	CAMP = {
		Enabled = true,
		-- Helpers are found, not given (brother A 2026-12-09: "crews don't get their own, it's random and can be found
		-- if in proximity"): each crew's sea gets PerRaft helpers, each a random person at a random place.
		PerRaft = 3,
		FoundDistance = 45, -- studs: closer than this the first time = "You found Rosa!"
		Gap = 14, -- studs between the place's edge and the camp (raft side)
		MinDistance = 70, -- studs from the raft core, at least
		-- Early first rescue (brother A 2026-12-12 "Yes, add it"): each raft's first camp floats only FirstNear studs
		-- from the raft, not trapped, with FirstPick (the fishing helper: food right away) when free. Camp attribute
		-- "First" = true; KidTips.client points an edge arrow at it until someone frees the helper.
		FirstNear = 55, FirstPick = "Rosa",
		SafeRadius = 22,
		GiftTorches = 2,
		FirstLine = "Hi, I'm {name}! Light keeps mimics away. Take these!",
		Tips = {
			"Put torches at your raft's edge.",
			"Lanterns shine further than torches.",
			"Keep the campfire burning at night!",
			"Mimics wait where the light ends.",
			"Far places are dark. Bring light!",
		},
		IdleLines = { "Hey! Over here, kids!", "Stay in the light!" },
		-- Trapped (brother A 2026-12-09: "they are usually trapped and you have to kill enemies or help them, then a very
		-- short cutscene introduction and they teleport to your base"). Each helper's Trap: "Guards" = beat the Line's
		-- mutants (Guard = MUTANTS line) on their float; "Net" = cut the net's ropes. Then CutsceneService plays "Rescue<Name>" and they move
		-- onto the crew's raft (a corner floor) and keep working there.
		Rescue = {
			Enabled = true,
			Guards = 3, -- mutants on a guarded float
			StageFar = { 260, 420 }, -- camp distance (studs from the raft) where guards start at stage 2 / stage 3 mixed in
			Ropes = 3, -- ropes on a net
			CutSeconds = 1, -- hold this long to cut a rope
			DeckSize = Vector3.new(30, 1, 24), -- a trapped float is bigger: room to fight
			HelpLines = { "Help! Get them off me!", "Over here! I'm stuck!", "Please help!" },
			NetLines = { "I'm tangled! Cut the ropes!", "Help! This net!" },
			RaftSpots = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }, -- raft cells the saved helpers stand on, in order
			IntroSeconds = 5.6, -- the "Rescue<Name>" cutscene's length; the helper moves to the raft after it
		},
		IdleTalkMin = 25,
		IdleTalkMax = 50,
		-- On your raft (a/npc-voices, boss 2026-12-13 "less repetitive npc voices"): saved helpers chat much less, only
		-- when a player is within CrewTalkNear studs, from CrewIdleLines + their own Line (shuffle bag: LinePicker).
		CrewIdleLines = { "Nice raft, kids!", "I'll keep working!", "We make a good crew.", "Keep that fire going!", "One day closer to the boats!" },
		CrewTalkMin = 80,
		CrewTalkMax = 160,
		CrewTalkNear = 40,
		-- Captain Lou after a sale (a bubble): a different one each time (LinePicker)
		BuyLines = { "Pleasure doing business, kid!", "Good pick!", "Use it well, kid.", "Come back soon!", "Fair trade!" },
		-- Helpers (brother A 2026-12-09: "make Hank not the only type of person ... everyone knows their closest
		-- 'Hank', don't make them all Hank"). Random people at random places (PerRaft above), never two of the same in
		-- one sea. Same job everywhere (gift torches, tips, shop); own name, look, sign, lines.
		-- Skin/Shirt/Pants = body colours; Hat = a code-built hat ("Cap", "Straw", "Nurse", "Bucket", "Paper", "Band").
		Helpers = {
			{ Name = "Hank", Trap = "Guards", Guard = "Soggy", Job = "I'll run my shop on your raft!", Sign = "HANK'S GAS · OPEN", Skin = Color3.fromRGB(196, 140, 100), Shirt = Color3.fromRGB(70, 110, 170), Pants = Color3.fromRGB(60, 60, 70), Hat = "Cap", HatColor = Color3.fromRGB(220, 60, 50), Height = 1.05, Line = "Gas is free today. Ha!" },
			{ Name = "Rosa", Trap = "Net", Job = "I'll trade bait and tips. Let's go!", Sign = "ROSA'S BAIT · OPEN", Skin = Color3.fromRGB(170, 112, 80), Shirt = Color3.fromRGB(250, 205, 40), Pants = Color3.fromRGB(40, 80, 140), Hat = "Straw", HatColor = Color3.fromRGB(230, 200, 120), Height = 0.95, Line = "Fish bite best at dawn!" },
			{ Name = "Coach Dale", Trap = "Guards", Guard = "Soggy", Job = "Hustle! I'll cheer your crew on!", Sign = "COACH DALE · SNACKS", Skin = Color3.fromRGB(120, 80, 56), Shirt = Color3.fromRGB(200, 40, 50), Pants = Color3.fromRGB(200, 40, 50), Hat = "Band", HatColor = Color3.fromRGB(255, 255, 255), Height = 1.1, Line = "Hustle, kids! Hustle!" },
			{ Name = "Nurse June", Trap = "Net", Job = "I'll keep your crew healthy!", Sign = "NURSE JUNE · FIRST AID", Skin = Color3.fromRGB(234, 192, 160), Shirt = Color3.fromRGB(60, 190, 180), Pants = Color3.fromRGB(60, 190, 180), Hat = "Nurse", HatColor = Color3.fromRGB(255, 255, 255), Height = 0.98, Line = "Eat and drink, sweetie!" },
			{ Name = "Grandpa Joe", Trap = "Guards", Guard = "Crab", Job = "I'll fix boats on your raft!", Sign = "JOE'S BOATS · OPEN", Skin = Color3.fromRGB(226, 180, 150), Shirt = Color3.fromRGB(70, 120, 70), Pants = Color3.fromRGB(150, 120, 90), Hat = "Bucket", HatColor = Color3.fromRGB(110, 130, 90), Height = 0.9, Line = "Seen worse storms. Maybe." },
			{ Name = "Mo", Trap = "Guards", Guard = "Raccoon", Job = "Ice cream for everyone... someday!", Sign = "MO'S ICE CREAM · OPEN", Skin = Color3.fromRGB(150, 100, 70), Shirt = Color3.fromRGB(255, 160, 200), Pants = Color3.fromRGB(240, 240, 240), Hat = "Paper", HatColor = Color3.fromRGB(255, 255, 255), Height = 1, Line = "Ice cream melted. Sorry!" },
		},
	},

	-- Boss minions (BossMinionService; brother A 2026-12-09: "little enemies with them"). While a boss fight runs,
	-- these mutants keep coming (up to N alive, a new one every RespawnSeconds) where the crew fights:
	-- Big Sal's roof (half = the roof's walkable half-size) or the crew raft for the sea boss.
	BOSS_MINIONS = {
		Enabled = true,
		RespawnSeconds = 12,
		BigSal = { Half = Vector2.new(15, 8), Spawn = { { Line = "Raccoon", Stage = 1, N = 2 }, { Line = "Soggy", Stage = 1, N = 1 } } },
		Boss1 = { Half = Vector2.new(6, 6), Spawn = { { Line = "Crab", Stage = 1, N = 2 } } },
		Iggy = { Half = Vector2.new(6, 6), Spawn = { { Line = "Crab", Stage = 1, N = 1 } } }, -- his crab half's little crabs
	},
	-- Boss areas have their own look (BossBiome.client; brother A 2026-12-09: "give bosses their own biome"). Near a
	-- boss (Radius studs; full look inside Inner) the screen colour, light and floating bits blend to that boss's
	-- place. Bright and fun, not grey (art-style.md).
	BOSS_BIOMES = {
		BigSal = { -- Seashell Apartments: a hot, hazy orange city evening, dust and sparks in the air
			Radius = 170, Inner = 70,
			Tint = Color3.fromRGB(255, 222, 190), Saturation = 0.18, Contrast = 0.1, Brightness = 0.02,
			Bits = Color3.fromRGB(255, 170, 70), BitsRate = 14, BitsGlow = 0.6,
		},
		Neon = { -- Neon's mall sign: deep blue water lit pink and cyan, glowing specks drifting
			Radius = 150, Inner = 60,
			Tint = Color3.fromRGB(225, 215, 255), Saturation = 0.3, Contrast = 0.08, Brightness = 0.02,
			Bits = Color3.fromRGB(255, 150, 230), BitsRate = 16, BitsGlow = 0.9,
		},
		Boss1 = { -- Shellback: deep, glowing turquoise water and rising bubbles
			Radius = 220, Inner = 90,
			Tint = Color3.fromRGB(190, 240, 255), Saturation = 0.25, Contrast = 0.08, Brightness = 0,
			Bits = Color3.fromRGB(140, 255, 235), BitsRate = 18, BitsGlow = 0.8,
		},
		Iggy = { -- the water tower: hot bright sun, warm haze, little green leaves in the air
			Radius = 220, Inner = 90,
			Tint = Color3.fromRGB(255, 240, 205), Saturation = 0.22, Contrast = 0.1, Brightness = 0.03,
			Bits = Color3.fromRGB(150, 230, 90), BitsRate = 12, BitsGlow = 0.3,
		},
		Snow = { -- Frostbite Cove: crisp winter snowstorm & sapphire frost mist around Frostbite Santa
			Radius = 290, Inner = 135,
			Tint = Color3.fromRGB(200, 238, 255), Saturation = -0.06, Contrast = 0.14, Brightness = 0.05,
			Bits = Color3.fromRGB(242, 252, 255), BitsRate = 48, BitsGlow = 0.45, Snow = true, Bloom = 0.45,
		},
		Update = { -- Update Boss lairs (Cartzilla, Gulp, Pelly, Putt-Putt, Big Red, Keeper): dramatic golden-amber showdown mist
			Radius = 175, Inner = 75,
			Tint = Color3.fromRGB(255, 228, 198), Saturation = 0.2, Contrast = 0.12, Brightness = 0.02,
			Bits = Color3.fromRGB(255, 195, 95), BitsRate = 16, BitsGlow = 0.65, Bloom = 0.35,
		},
	},

	-- Saved helpers work your base (HelperJobService). 2026-12-10 brother A: "shops shouldn't be from missing NPCs,
	-- they only work base; you interact with them by upgrading them; they only work with what you give, so they can't
	-- craft or build unless max level, and have build and crafting limits". So each helper has a box: you Give them
	-- their Needs (from your bag), each job uses Use of it. Level 1..3 (Upgrade costs Coins + their Needs): faster,
	-- more each time, a bigger box. Only at level 3 they also make Max.Makes from the box, at most Max.PerDay a day.
	-- Nothing is fed to you: food and drinks are put down next to them (tap to eat / drink).
	-- Kinds: Mend (fixes the worst piece), Heal (hurt crew near), Food (a bowl when someone is hungry), Drink (a cup
	-- when someone is thirsty), Fish (a fish into the raft owner's bag), Fuel (feeds the campfire when it is low).
	-- Every creature acts alive before it spots you (brother A 2026-12-10: "things need idle actions before being alerted
	-- by avatar and scratching"). CreatureLife.client, looks only: calm ones breathe and every few seconds scratch,
	-- sniff, look around, yawn or nap (💤); moving ones waddle; when one spots you a ❗ pops with a hop and a sound.
	-- Folders: workspace folder -> which State values are Calm / Tell / Alert (Attr = a true/false attribute instead).
	-- Glowjaw's head (makeover 2026-12-10, Studio AI generate_mesh, assets.md): faces -Z, mouth open with teeth.
	NIGHT_HUNTER_HEAD = { Mesh = "rbxassetid://81529422938467", Texture = "rbxassetid://120665222437598",
		Size = Vector3.new(4.6, 3.75, 4.67), Offset = Vector3.new(0, 0.3, -0.6) },
	-- Glowjaw's body segments (polish pass 2026-12-11): a navy eel-body mesh with glowing cyan dots instead of plain
	-- balls. Same 7 segments, one reused mesh. Mesh "" = the old balls.
	NIGHT_HUNTER_BODY = { Mesh = "rbxassetid://91798933238555", Texture = "rbxassetid://92114411594072" },
	-- remake-glowjaw (2026-12-13): the realistic rigged Blender Glowjaw (art/blender/scripts/real/glowjaw.py + rmouth.py,
	-- ranim eel clips), drawn by NightHunter.client and the opening glimpse through GlowjawLook in place of the head and
	-- body meshes above (they stay as the fallback until it loads). Model = BLENDER_MODELS key; Length = nose to tail
	-- tip in studs; ModelLength = the Blender length (glowjaw.py, GlowjawReal.json); BulbFromRoot = the lure's bulb from
	-- the Root bone (Roblox axes, Blender units); BulbSize = the glowing ball over it (Blender units); LightK = the lure
	-- light's brightness on the new skin (lower = less wash-out on the head). Model = nil: the old look.
	NIGHT_HUNTER_LOOK = { Model = "Glowjaw" :: string?, Length = 26, ModelLength = 21.22, BulbFromRoot = Vector3.new(0, 2.45, -6.65),
		BulbSize = 0.95, LightK = 1.3, RangeK = 1.25, Lift = 0.6 }, -- LightK/RangeK 1 -> 1.3/1.25 2026-12-14: pops against the darker night -- Lift: studs the skin rides above the server part (its back out of the water)
	-- BoneRig (src/client/BoneRig.luau, 2026-12-11): poses the real bones of Blender-rigged skinned creatures
	-- (art/blender/*.json) on each client. Looks only; the server still moves the creature and decides everything.
	BONE_RIG = {
		AnimationSpeed = 4, -- procedural poses and follow-through; ground-matched gait stays tied to movement speed
		JointLimits = {
			Root = Vector3.new(105, 75, 105),
			Head = Vector3.new(70, 60, 55),
			Jaw = Vector3.new(70, 20, 20),
			UpperLimb = Vector3.new(100, 65, 75),
			LowerLimb = Vector3.new(125, 45, 50),
			Foot = Vector3.new(70, 40, 45),
			Tail = Vector3.new(70, 85, 65),
			Default = Vector3.new(80, 65, 60),
		},
		MaxDistance = 160, -- studs from the camera; past this a rig is not posed at all
		LiteRange = 0.6, -- LiteMode: MaxDistance x this, and rigs are posed every other frame
		Sharp = { Idle = 9, Walk = 14, Run = 16, Tell = 12, Attack = 28, Hit = 30, Beaten = 10 }, -- blend speed per state
		-- Personality. Default first; a profile only lists what differs. Angles are radians, times seconds.
		Default = {
			Energy = 1, -- speed of idle motions (breathing, look-around, habits)
			BreathHz = 0.35,
			TailWag = 1, -- wag size
			TailHz = 1.2,
			WalkHz = 1.6, -- gait cycles per second while walking
			RunHz = 2.8,
			Stride = 0.45, -- leg swing
			JawOpen = 0.55, -- how far the jaw opens on a bite
			TellTime = 0.7, -- wind-up crouch length (match the server's tell)
			AttackTime = 0.6, -- lunge + snap length
			LookEvery = { 1.5, 4 },
			HabitEvery = { 4, 9 },
			Habits = { "Sniff", "LookBack", "Scratch" }, -- Sniff, Shake, Scratch, Yawn, LookBack, Huff, Wash
		},
		Profiles = {
			-- Dog (realism pass): strides measured from slow-motion dog walk / trot reference (a walk cycle ~1.1 x the
			-- hips height, a trot ~1.7 x), blinks, pants when idle (a hot Gulf-coast stray).
			Dog = { Energy = 1.2, TailWag = 1.4, TailHz = 2.4, Habits = { "Sniff", "Shake", "Scratch", "LookBack", "Pant" },
				StrideWalk = 1.1, StrideRun = 1.7, BlinkEvery = { 2, 6 }, Stride = 0.3, Lift = 0.45, Crouch = 0.55 },
			Bandit = { Energy = 1.3, TailWag = 0.8, WalkHz = 2, Habits = { "Sniff", "LookBack", "Scratch", "Wash" } },
			BruteCoon = { Energy = 0.7, TailWag = 0.5, WalkHz = 1.2, RunHz = 2.1, Stride = 0.4, JawOpen = 0.6,
				TellTime = 0.9, Habits = { "Huff", "LookBack", "Scratch" } },
			Gator = { Energy = 0.5, TailWag = 0.6, TailHz = 0.5, WalkHz = 1, RunHz = 1.8, Stride = 0.35, JawOpen = 0.8,
				TellTime = 0.9, AttackTime = 0.7, Habits = { "Yawn", "LookBack", "Huff" } },
			-- Iguana (a/blender-2): quick little lizard steps, a lazy tail swish, looks round a lot.
			Iguana = { Energy = 1.2, TailWag = 0.7, TailHz = 0.8, WalkHz = 2.4, RunHz = 3.6, Stride = 0.45, JawOpen = 0.5,
				TellTime = 0.6, AttackTime = 0.45, Habits = { "LookBack", "Huff", "Yawn", "Sniff" },
				StrideWalk = 0.9, StrideRun = 1.4, BlinkEvery = { 3, 8 }, Lift = 0.5, Crouch = 0.6,
				Sway = { "Dewlap" }, SwayAmp = 0.14, SwayHz = 0.5 }, -- realism-1: stride per ground speed, blinking lids; realism-2: the chin flap sways
			-- Non-quad rigs (2026-12-12 wiring): Bones = which real bone plays each role (else the default name);
			-- Legs = { FL, FR, BL, BR } upper/lower/foot names; Sway = bone-name prefixes that drift on their own
			-- (SwayAmp radians, SwayHz; wild x3 on an attack, x2 trembling on the tell); Chatter = jaw/lid flaps now
			-- and then while idle (radians).
			Deepling = { Energy = 1.1, WalkHz = 1.8, Habits = { "LookBack", "Huff", "Shake" }, Sway = { "Fin_" },
				Legs = { { "UpperArm_L", "LowerArm_L", "Hand_L" }, { "UpperArm_R", "LowerArm_R", "Hand_R" },
					{ "UpperLeg_L", "LowerLeg_L", "Foot_L" }, { "UpperLeg_R", "LowerLeg_R", "Foot_R" } } },
			-- realism-6 fire bosses: Big Mardi (monitor lizard under a paper float head; the paper head "Shell" bobs on
			-- its own), Scorchbill (heron-iguana wyvern: wings play the front legs, the lower bill is the jaw).
			BigMardi = { Energy = 0.7, TailWag = 1, TailHz = 0.7, WalkHz = 1.2, RunHz = 2, Stride = 0.35, JawOpen = 0.8,
				TellTime = 1.2, AttackTime = 0.9, Habits = { "Yawn", "Huff", "LookBack" }, Sway = { "Shell" }, SwayAmp = 0.06, SwayHz = 0.4 },
			Scorchbill = { Energy = 1, TailWag = 0.6, TailHz = 0.6, WalkHz = 1.4, RunHz = 3, Stride = 0.5, JawOpen = 0.6,
				TellTime = 1.2, AttackTime = 0.8, Habits = { "LookBack", "Shake", "Huff" }, Sway = { "Wing_" }, SwayAmp = 0.12, SwayHz = 0.6,
				Legs = { { "Wing_L_Upper", "Wing_L_Lower", "Wing_L_Hand" }, { "Wing_R_Upper", "Wing_R_Lower", "Wing_R_Hand" },
					{ "Leg_BL_Upper", "Leg_BL_Lower", "Leg_BL_Foot" }, { "Leg_BR_Upper", "Leg_BR_Lower", "Leg_BR_Foot" } } },
			SpecimenX = { Energy = 0.8, TailWag = 0.8, TailHz = 0.6, WalkHz = 1.2, RunHz = 2.2, Stride = 0.4, JawOpen = 0.8,
				TellTime = 1.2, AttackTime = 0.9, Habits = { "Huff", "LookBack", "Shake" }, Sway = { "Wing_" }, SwayAmp = 0.1, SwayHz = 0.5 },
			Snapper = { Energy = 1.4, WalkHz = 2.6, Stride = 0.35, JawOpen = 0.7, Chatter = 0.25, Habits = { "LookBack", "Shake" },
				Bones = { Hips = "Body", Jaw = "Claw_R_Pincer" }, Sway = { "EyeStalk", "Claw_L", "Leg_L2", "Leg_R2" },
				Legs = { { "Leg_L1_Upper", "Leg_L1_Lower" }, { "Leg_R1_Upper", "Leg_R1_Lower" },
					{ "Leg_L3_Upper", "Leg_L3_Lower" }, { "Leg_R3_Upper", "Leg_R3_Lower" } } },
			Shellback = { Energy = 0.5, WalkHz = 0.8, Stride = 0.25, JawOpen = 0.5, TellTime = 1, AttackTime = 0.9,
				Bones = { Hips = "Body", Jaw = "Mouth" }, Sway = { "EyeStalk", "Claw_", "Leg_L2", "Leg_R2" }, Chatter = 0.12,
				Habits = { "Huff", "LookBack" },
				Legs = { { "Leg_L1_Upper", "Leg_L1_Lower" }, { "Leg_R1_Upper", "Leg_R1_Lower" },
					{ "Leg_L3_Upper", "Leg_L3_Lower" }, { "Leg_R3_Upper", "Leg_R3_Lower" } } },
			IggyRex = { Energy = 0.6, TailWag = 1.2, TailHz = 0.6, WalkHz = 0.9, Stride = 0.3, JawOpen = 0.7, TellTime = 1,
				AttackTime = 0.9, Habits = { "Yawn", "Huff", "LookBack" }, Sway = { "Dewlap", "Claw_R_Pincer" },
				Legs = { { "Arm_L_Upper", "Arm_L_Lower", "Arm_L_Hand" }, { "Arm_R_Upper", "Arm_R_Lower", "Claw_R_Hand" },
					{ "Leg_L_Upper", "Leg_L_Lower", "Leg_L_Foot" }, { "Leg_R_Upper", "Leg_R_Lower", "Leg_R_Foot" } } },
			Glowjaw = { Energy = 0.8, TailWag = 1.5, TailHz = 0.9, JawOpen = 0.8, Habits = { "Yawn", "LookBack" },
				Bones = { Hips = "Body", Tail = { "Tail" } }, Sway = { "Lure", "Fin_" }, SwayAmp = 0.18 },
			Fin = { Energy = 0.7, TailWag = 1.6, TailHz = 0.8, JawOpen = 0.7, Habits = { "LookBack", "Huff" },
				Bones = { Hips = "Spine1", Spine = "Spine2", Tail = { "Spine3", "Spine4", "Spine5", "Tail" } },
				Sway = { "Dorsal", "Fin_", "Pupil_" } },
			Neon = { Energy = 0.5, BreathHz = 0.5, Habits = {}, Bones = { Hips = "BellTop", Chest = "BellRim" },
				Sway = { "Tentacle" }, SwayAmp = 0.22, SwayHz = 0.35 },
			OldToot = { Energy = 0.6, JawOpen = 0.5, Habits = { "Huff" }, Chatter = 0.1,
				Bones = { Hips = "Hull", Head = "Cabin", Chest = "Smokestack" }, Sway = { "Rope" }, SwayAmp = 0.2, SwayHz = 0.4 },
			BigLid = { Energy = 1, JawOpen = 0.9, Habits = { "Huff", "LookBack" }, Chatter = 0.18,
				Bones = { Hips = "Body", Jaw = "Lid" }, Sway = { "Tongue" }, SwayAmp = 0.2,
				Legs = { { "Leg_FL" }, { "Leg_FR" }, { "Leg_BL" }, { "Leg_BR" } } },
			Gulp = { Energy = 0.75, TailWag = 0.9, TailHz = 0.7, WalkHz = 1.3, RunHz = 2.2, Stride = 0.4, JawOpen = 0.85,
				TellTime = 0.9, AttackTime = 0.7, Habits = { "Yawn", "LookBack", "Huff" } },
			Pelly = { Energy = 0.9, WalkHz = 1.6, Stride = 0.35, JawOpen = 0.8, Sway = { "Wing_" }, SwayAmp = 0.16, SwayHz = 0.7,
				Habits = { "LookBack", "Shake", "Huff" } },
			PuttPutt = { Energy = 0.85, WalkHz = 1.8, Stride = 0.35, JawOpen = 0.65, Habits = { "LookBack", "Huff", "Shake" } },
			BigRed = { Energy = 1.1, TailWag = 1.3, TailHz = 2.2, WalkHz = 1.8, RunHz = 2.8, Stride = 0.4, JawOpen = 0.75,
				Habits = { "Huff", "LookBack", "Shake" } },
			Cartzilla = { Energy = 0.8, WalkHz = 1.4, RunHz = 2.4, Stride = 0.35, JawOpen = 0.7, TellTime = 0.9,
				Habits = { "Huff", "LookBack", "Shake" } },
			Keeper = { Energy = 0.65, WalkHz = 1.2, Stride = 0.35, JawOpen = 0.6, Sway = { "Tentacle", "Arm" }, SwayAmp = 0.15, SwayHz = 0.5,
				Habits = { "LookBack", "Huff" } },
		},
	},
	-- Blender-made rigged models (uploaded 2026-12-12, docs/assets.md "Blender"): Model + Texture (Image) asset ids.
	-- BlenderModels (server) loads each once into ReplicatedStorage.BlenderModels; clients (BlenderSkin via JointRig)
	-- put the skinned look over the old part look, which stays as the fallback. Rig = the JointRig keys it covers;
	-- Profile = BONE_RIG.Profiles name; Width = true width in studs when the import came in at the wrong size
	-- (the 2048-stud import cap shrank the big sea ones); Glow = mesh names drawn as Neon.
	BLENDER_MODELS = {
		Enabled = true,
		-- Dog v2, realism pass (a/realism-1, boss: "a lot of stuff looks like plain toys"): real proportions, baked fur
		-- normal map + roughness + AO in a SurfaceAppearance (Surface = Shared.Looks.Dog), eyelids that blink, own
		-- collar + tag meshes (Plain: shown and coloured per kind by BlenderSkin), tints per kind (Variants), casts a
		-- shadow. Source art/blender/scripts/real/dog.py. Old toy dog: Model 111029846864381, Texture 118112719138076.
		Dog = { Model = 77024361335247, Texture = 104999832893840, -- realism-7 v2: dark mouth, teeth, dark tongue (rmouth.py; v1 was 118692703876051 / 129132504148043)
			Rig = { "Dog" }, Profile = "Dog", Surface = "Dog",
			Variants = { Hound = "Dog_Hound", Pet = "Dog_Pet" }, Plain = { "Collar" }, Shadow = true,
			-- realism-6: Blender clips (ranim.py) played by BlenderSkin in place of the BoneRig pose
			Clips = { Idle = 93632224141074, Walk = 98030269729330, Attack = 133825098975573, Hit = 71522948237840, Roar = 120629066598963, Death = 126185447717169 } },
		-- realism-5: a believable raccoon from Blender (art/blender/scripts/real/coon.py): grizzled fur, black mask,
		-- ringed tail, hand-like paws, the dog's fur cards. Was 94478271534608 / 128513286123780 (the toy Bandit).
		Bandit = { Model = 140407639120239, Texture = 121393656807538, -- realism-7 v2: dark mouth, teeth (rmouth.py; v1 was 95266123112952 / 106387766848381)
			Rig = { "Coon", "CoralCoon" }, Profile = "Bandit",
			Surface = "Bandit", Shadow = true,
			Clips = { Idle = 127761943383660, Walk = 76937191440225, Attack = 94722850407569, Hit = 93086852109298, Roar = 139169720512943, Death = 105168413400219 } },
		-- toy-look step 3 (a/brute-real, 2026-12-14): the Brute Coon wears the believable raccoon (same bones as the old
		-- toy BruteCoon, BlenderSkin scales it to the Brute's bigger box) with an older, darker coat (Looks/BruteCoon tint)
		-- and the Bandit clips. Old toy look: Model 101063919426355, Texture 110560942990523.
		BruteCoon = { Model = 140407639120239, Texture = 121393656807538, Rig = { "BruteCoon" }, Profile = "Bandit",
			Surface = "BruteCoon", Shadow = true,
			Clips = { Idle = 127761943383660, Walk = 76937191440225, Attack = 94722850407569, Hit = 93086852109298, Roar = 139169720512943, Death = 105168413400219 } },
		-- realism-5: an American alligator from Blender (art/blender/scripts/real/gator.py): keeled armour plates on the
		-- back, pale belly grid, teeth showing along a wet snout. Was 127849939921370 / 121632456070816.
		-- realism-6 fire bosses (FireBoss.client attaches them over the server's Body box; not JointRig: Rig = {}).
		BigMardi = { Model = 130005800239711, Texture = 127128808166520, -- rebuilt BigMardi_Fixed_V2 (was 116121571626424)
			Rig = {}, Profile = "BigMardi", Surface = "BigMardi", Shadow = true },
		Alien = { Model = 102473406316237, Texture = 79912641434963, Rig = {}, Surface = "Alien", Shadow = true, -- the alien crew (Specimen X grunts); v2: chin on the Jaw, dark mouth (was 114925160770956)
			Clips = { Idle = 123644740146123, Walk = 79190112829582, Attack = 125848578861206, Hit = 82334937897977, Roar = 115816903437067, Death = 97029527657396 } }, -- ranim v2, played by FireBoss.client gruntLook
		SpecimenX = { Model = 109585299760442, Texture = 132153141949866, -- v2 dark mouth (rmouth.py; was 110305655269692)
			Rig = {}, Profile = "SpecimenX", Surface = "SpecimenX", Shadow = true },
		Scorchbill = { Model = 128037230234075, Texture = 77018946760639, -- v2 dark mouth (was 79954731536163)
			Rig = {}, Profile = "Scorchbill", Surface = "Scorchbill", Shadow = true },
		Gator = { Model = 137920886329615, Texture = 128475285080263, -- realism-6 v3: dark mouth, tongue, throat bag (rmouth.py; v2 was 102059124500338)
			Rig = { "Gator" }, Profile = "Gator", Surface = "Gator",
			Shadow = true,
			Clips = { Idle = 114031596630222, Walk = 71376479367584, Attack = 131556888668580, Hit = 75133554637610, Roar = 77577910154308, Death = 116203170920990 } }, -- ranim v2
		-- realism-5: same silhouette, believable wet skin (deepling.py): mottled sea-green, pale belly, finned ears with
		-- rays, needle teeth, kelp. AngrySurface = the purple, red-slit-eyed look (BlenderSkin.SetAngry swaps it).
		-- Was 88331500521169 / 139759269536198 / Angry 87456408326013.
		Deepling = { Model = 87737538650351, Texture = 107100879614490, Angry = 81247312473816, -- realism-6 v4: dark mouth, gold eyes, joined ear fins (rmouth.py; v3 was 85090769755608)
			Rig = { "Deepling", "DeepWarrior", "DeepBrute" }, Profile = "Deepling", Surface = "Deepling",
			AngrySurface = "Deepling_Angry", Shadow = true,
			Clips = { Idle = 135657106460534, Walk = 91691925438570, Attack = 132526078918642, Hit = 79962130857544, Roar = 87916000279648, Death = 82747155579664 } }, -- ranim v2
		-- realism-4: a Gulf blue crab from Blender (art/blender/scripts/real/crab.py), PBR in Looks/Snapper; the barnacles +
		-- algae mesh (SnapperCrust) shows only on the bigger crabs (CrustOn by JointRig key). Was 133611071462889 / 103700775220125.
		Snapper = { Model = 86505768612181, Texture = 134254100488878, Rig = { "Crab", "Clawster", "TankCrab" }, Profile = "Snapper",
			Surface = "Snapper", Shadow = true, Crust = { "SnapperCrust" }, CrustOn = { Clawster = true, TankCrab = true },
			Clips = { Idle = 123058672419440, Walk = 105366237131171, Attack = 127672146280566, Hit = 98966312467658, Roar = 82186931867473, Death = 71586783713991 } },
		-- remake-shellback: a real giant crab from Blender (art/blender/scripts/real/shellback.py, ranim shellback clips): spiny
		-- red shell, big crusher claw, eye stalks with floodlights, mouth plates over a near-black mouth. Drawn over the BossRigs
		-- rig (SkinOnly: no Studio AI pieces needed); BossRigs picks the clip per move (BOSS_RIGS.Shellback.Clips). Old toy:
		-- Model 121574721250604, Texture 74169723549422.
		Shellback = { Model = 139959083760852, Texture = 85459630363229, Rig = { "Shellback" }, Profile = "Shellback",
			Surface = "Shellback", Shadow = true, SkinOnly = true,
			Clips = { Idle = 100152374943036, Walk = 116755926439180, Attack = 74939521071544, Sweep = 132823189093767,
				Hit = 127589578946333, Phase = 134386194487219, Roar = 81128074296458, Weak = 113052245558097,
				Death = 75672219094729, Taunt = 109096915603528, Wave = 80831723324294 } },
		-- remake-iggy: realistic Blender lizard-man (old Model 134253468159857 / Texture 109833601488939)
		IggyRex = { Model = 79726159749593, Texture = 102047043616161, Rig = { "Iggy" }, Profile = "IggyRex",
			Surface = "IggyRex", Shadow = true, SkinOnly = true,
			Clips = { Idle = 102606272989068, Walk = 127947205185397, Attack = 106873008711063, Sweep = 132550371864522,
				Hit = 123870550489094, Phase = 113214980699597, Roar = 135639993996467, Weak = 75794086993309,
				Death = 127687894562672, Tongue = 87753773018488, Shake = 139256977034291, Puff = 133684480590877,
				Taunt = 133189145940957 } },
		-- remake-glowjaw: the night hunter eel from Blender (art/blender/scripts/real/glowjaw.py + rmouth.py, ranim eel clips),
		-- drawn by NightHunter.client and the opening glimpse through GlowjawLook (Config.NIGHT_HUNTER_LOOK); not JointRig
		-- (Rig = {}). Old Blender head (JointRig skin): Model 98418011617351, Texture 125365002420093.
		Glowjaw = { Model = 133916456032241, Texture = 140243938796994, Rig = {}, Surface = "Glowjaw", Shadow = true,
			Clips = { Idle = 139531535851491, Walk = 117115801419236, Bait = 100815803698111, Attack = 89653968687555,
				Sweep = 90475622505348, Taunt = 128003231055224, Hit = 81761893823055, Roar = 100290404784237,
				Weak = 103028865524716, Death = 124946262708901 } },
		-- Saucer v2 (a/blender-2, boss: "the UFOs look very bad"): drawn by SaucerLook.client over saucers and the
		-- mothership, not JointRig (Rig = {}). Old v1 Blender saucer: Model 115232574083938, Texture 97223218313660.
		Saucer = { Model = 112700029461518, Texture = 89825566715034, Rig = {}, Glow = { "Light", "Beacon" }, Surface = "Saucer",
			NoSurface = { "Light", "Beacon", "Dome" } }, -- toy-look step 5 (surfpbr.py): same pieces re-UV'd, riveted hull plating PBR (Looks/Saucer); lights/beacon/dome keep the swatch Texture. realism-7 v3 was 86607391287414 (v2 97964189033817)
		-- Iguana (a/blender-2, boss: "lizards look like they have no limbs"): drawn by IguanaSkin.client.
		Diamond = { Model = 103922929427397, Texture = 117878906750065, Rig = {}, Surface = "Diamond" }, -- a/daily-diamonds: art/blender/scripts/real/diamond.py; spins over the daily chest (DailyChest.client)
		MimicChest = { Model = 127386236406335, Texture = 133960954791967, Rig = {}, Surface = "MimicChest" }, -- realism-1: art/blender/scripts/real/mimic.py; pieces posed by Mutations.client (MIMIC_LIFE.Blender)
		Gull = { Model = 76543344908410, Texture = 77467697437084, Rig = {}, Surface = "Gull" }, -- realism-1: art/blender/scripts/real/gull.py, flapped by shared/BirdRig
		Iguana = { Model = 119482148006909, Texture = 129926216288093, -- realism-7 v2: dark mouth, teeth (was 114366818391649 / 122289665191269)
			Rig = {}, Profile = "Iguana", Surface = "Iguana",
			Clips = { Idle = 137847179199399, Walk = 87986773796861, Attack = 111458394658032, Hit = 84139550759873, Roar = 130504569916190, Death = 134163340595931 } }, -- realism-1: art/blender/scripts/real/iguana.py, PBR in Looks/Iguana (was 93620938487083 / 110480476686613)
		-- Crate mimic (a/blender-2): drawn by MimicSkin.client over revealed mimics (bones named like Big Lid's).
		CrateMimic = { Model = 78696518433610, Texture = 94405727135830, Rig = {}, Profile = "BigLid",
			Clips = { Idle = 102076713147806, Walk = 73491644687351, Attack = 103233945025903, Hit = 75756334909663, Roar = 111796730019607, Death = 122957852913138 } },
		-- Own clients (BigLid/Fin/Neon/RaiderNest), not JointRig: loaded and ready, not drawn yet (docs/tasks.md).
		-- remake-fin: the bull shark from Blender (art/blender/scripts/real/fin.py + rmouth.py, ranim fish clips), drawn by
		-- Fin.client (Config.FIN.Look). Old toy model (never drawn): 137047240913430 / 94013217695711.
		Fin = { Model = 77562885654730, Texture = 73078063281935, Rig = {}, Profile = "Fin", Surface = "Fin", Shadow = true,
			Clips = { Idle = 131945668136326, Walk = 132239381870616, Attack = 136212000136324, Sweep = 102362490247537,
				Hit = 74149396896939, Phase = 127181314734302, Roar = 108645130821022, Weak = 75822937623793,
				Death = 133500988072619, Thrash = 77058995642641 } },
		-- a/dolphins: the bottlenose from Blender (art/blender/scripts/real/dolphin.py, ranim dolphin clips), drawn by
		-- DolphinLook (SurfaceLife pods, Iggy Rex's arrival cutscene). Old Studio AI mesh = SURFACE_LIFE.Dolphin (fallback).
		Dolphin = { Model = 100202219568597, Texture = 100163728826774, Rig = {}, Surface = "Dolphin",
			Clips = { Idle = 100289170390293, Swim = 87646139910108, FastSwim = 113335122361921, TurnL = 105698130590378,
				TurnR = 109444514816704, Leap = 108552663757995, Breathe = 134971073882308, Spin = 94133340148432,
				TailSlap = 75043177894705, Curious = 128182959512694, Chatter = 74766280669709 } },
		-- remake-neon: the moon jelly from Blender (art/blender/scripts/real/neon.py, ranim jelly clips), drawn by Neon.client
		-- (Config.NEON.Look). Old toy model (never drawn): 134917659441394 / 122534790884508.
		Neon = { Model = 104178626934919, Texture = 134735730329198, Rig = {}, Profile = "Neon", Surface = "Neon", Shadow = true,
			Clips = { Idle = 88926675704906, Walk = 78285993926962, Attack = 129007238109958, Sweep = 94526664189383,
				Hit = 117036950935353, Phase = 92418567773200, Roar = 91827391411034, Weak = 135276921698074,
				Death = 81045436080406, Suck = 73435830507500 } },
		-- remake-toot: the tugboat mimic from Blender (art/blender/scripts/real/oldtoot.py, ranim tug clips), drawn by
		-- OldToot.client (Config.OLD_TOOT). Old toy tug: Model 97734142206390, Texture 127767157121225.
		OldToot = { Model = 110821125179349, Texture = 88674441764155, Rig = {}, Profile = "OldToot", Surface = "OldToot",
			Shadow = true,
			Clips = { Idle = 114437265426638, Honk = 72555127836440, Toss = 83162613290390, Ram = 107926897990062,
				WakeRing = 119963472336761, Hit = 71244911892371, Weak = 113400428780259, Roar = 127623265717925,
				Death = 138561877830456 } },
		-- remake-bigLid: the pay-chest mimic from Blender (art/blender/scripts/real/biglid.py, ranim chest clips), drawn by
		-- BigLid.client (Config.BIG_LID.Look). Old toy model (never drawn): 80113548141883 / 94023177225412.
		-- Big Yellow, the school-bus hermit crab (a/big-yellow): bigyellow.py + bigyellow_fix.py + ranim bus clips
		BigYellow = { Model = 84975935804124, Texture = 122970133282307, Rig = {}, Surface = "BigYellow", Shadow = true,
			Clips = { Idle = 98981794427589, Walk = 130823031772241, Attack = 92634417245388, Hit = 108449937689000,
				Phase = 79940858058012, Roar = 122672465022063, Weak = 91371749662318, Death = 122455283836164,
				Charge = 129247394001916, Spin = 135382019720389, Hide = 111461564034733, Sleep = 131365539180984 } },
		Gulp = { Model = 139268451572190, Texture = 92888601831123, Rig = {}, Profile = "Gulp", Surface = "Gulp", Shadow = true }, -- update boss (rebuilt Gulp_fixed)
		Pelly = { Model = 137175578066248, Texture = 108856463007580, Rig = {}, Profile = "Pelly", Surface = "Pelly", Shadow = true }, -- update boss
		PuttPutt = { Model = 95597040563698, Texture = 80242163620132, Rig = {}, Profile = "PuttPutt", Surface = "PuttPutt", Shadow = true }, -- update boss
		BigRed = { Model = 124074733315614, Texture = 121807203108985, Rig = {}, Profile = "BigRed", Surface = "BigRed", Shadow = true }, -- update boss
		Cartzilla = { Model = 102180283292156, Texture = 96546222885235, Rig = {}, Profile = "Cartzilla", Surface = "Cartzilla", Shadow = true }, -- rebuilt Cartzilla_V2 true-3D PBR
		Keeper = { Model = 92781513199010, Texture = 99990074400449, Rig = {}, Profile = "Keeper", Surface = "Keeper", Shadow = true }, -- update boss
		-- remake-sal: Big Sal the Super from Blender (art/blender/scripts/real/bigsal.py, ranim Sal clips), drawn by
		-- BigSalSkin.client (Config.HOOD_BOSS.Look) over the server's old Studio AI rig (kept as hit body + fallback).
		BigSal = { Model = 121900982698675, Texture = 117730248352080, Rig = {}, Surface = "BigSal", Shadow = true,
			Clips = { Idle = 120405534259332, Busy = 97440202496067, Notice = 76158676308447, Toss = 92664843617367,
				Spray = 78177623047272, Stomp = 101171702601950, Taunt = 105010352501198, Brow = 79677567692495,
				Roar = 126148515478434, Phase = 109094876059642, Hit = 100766569696397, Weak = 75922279242214,
				Death = 95622716182970 } },
		BigLid = { Model = 129630083461602, Texture = 140480577463311, Rig = {}, Profile = "BigLid", Surface = "BigLid", Shadow = true,
			Clips = { Idle = 78930740099100, Walk = 105016407581294, Attack = 134257178850219, Sweep = 114752343259768,
				Hit = 93154598618599, Phase = 120097046492651, Roar = 91093645674047, Weak = 106893207459793,
				Death = 82082503802962, Sleep = 103287040849580 } },
		RunSpeed = 7, -- studs/s: faster than this = the Run gait (Walk from 0.6)
		LookRange = 40, -- studs: it watches the nearest player this close
	},
	-- Mutations (MutationService + Mutations.client; story.md "Mutations"; brother A 2026-12-12 phone test: "everything
	-- that's in the game ... some type of mutation ... so enemies look cool ... more connected so it looks alive").
	-- Deepwell gunk in the flood water glues bits of drowned things onto the creatures living in it. When a mimic,
	-- bird, iguana or mutant appears, the server rolls: chance = Chance + FarChance x how far from the crew's town
	-- (0 at the town, 1 at FarStuds) + NightChance at night, at most MaxChance. Never a lock: any mutation can show up
	-- on day 1 near town, just rarely. Each one: a look (pieces drawn by Mutations.client, on top of whatever model the
	-- creature has, so remade models keep them) and one twist: Health x (tougher), Speed x (mimics), Move (Spit = a red
	-- circle under you, then a glob lands; Zap = a red ring round it, then a zap), Drop (extra loot to the one who beats
	-- it). Seen within SeenRange (birds: SeenRangeSky) = its notebook card (J, Guide) unlocks for good (Progress stat
	-- "Saw_<id>"). Host = "Mimic" | "Bird" | "Iguana" | a MUTANTS line ("Soggy", "Crab", "Raccoon", "Deepling").
	-- Look pieces: Mesh = "Part/<CreatureParts key>/<piece name>" or a key of Meshes below; Chest = a mini mimic chest
	-- (MIMIC_LIFE); Eyes = two googly eyes that follow the nearest player. At = spot as a share of the host's half size
	-- from its middle (mimics: the chest box; On = "lid" = on top of the clanking lid); Fit = width as a share of the
	-- host's width (FitY: height); Stretch = extra scale per axis; Rot = degrees; Anim = Skitter | Wobble | Rattle | Breathe | Pulse | Flap | Snap | Sway.
	MUTATIONS = {
		Enabled = true,
		Chance = 0.05, -- near the town, by day
		FarChance = 0.25, -- added at FarStuds from the crew's town
		NightChance = 0.12, -- added at night
		MaxChance = 0.45,
		FarStuds = 1100,
		SeenRange = 45, -- studs: this close and you saw it (its notebook card unlocks)
		SeenRangeSky = 90, -- birds fly high
		Range = 170, -- studs from the camera: looks are posed this close (half with LiteMode)
		Glow = Color3.fromRGB(150, 255, 120), -- the mutant sparkle (slime green)
		Moves = {
			Spit = { Range = 30, Every = { 6, 10 }, Tell = 1.1, Radius = 4.5, Damage = 6, Fly = 0.35, Height = 10 },
			Zap = { Range = 14, Every = { 7, 11 }, Tell = 1.2, Radius = 9, Damage = 5 },
		},
		-- Meshes not in Rigs.CreatureParts: Id, Tex, Size (the mesh's own size, for the SpecialMesh scale).
		Meshes = {
			Barnacle = { Id = "129520629175444", Tex = "131802913195025", Size = Vector3.new(1, 0.558, 0.988) }, -- MUTANTS.BarnacleMesh
			Can = { Id = "123073385015754", Tex = "71818847844378", Size = Vector3.new(3, 3.729, 2.651) }, -- Big Sal's barnacle trash can
			Cone = { Id = "76473940697931", Tex = "123905350387616", Size = Vector3.new(1.809, 3, 1.802) }, -- Studio AI traffic cone (assets.md 2026-12-12)
		},
		Order = { "LegChest", "ConeChest", "CanChest", "ChestCrab", "JellyCrab", "ShellGull", "FinLizard", "JellySoggy",
			"TrashCoon", "ClawDeepling" },
		List = {
			LegChest = { Host = "Mimic", Name = "Crab-Leg Mimic", Icon = "🦀", Text = "A chest on crab legs. So fast!",
				Speed = 1.6, Drop = { Scrap = 2 }, Look = {
					{ Mesh = "Part/Crab/left legs", At = Vector3.new(-0.75, -0.85, 0), Fit = 0.55, Anim = "Skitter", Side = -1 },
					{ Mesh = "Part/Crab/right legs", At = Vector3.new(0.75, -0.85, 0), Fit = 0.55, Anim = "Skitter", Side = 1 },
				} },
			ConeChest = { Host = "Mimic", Name = "Cone-Head Mimic", Icon = "🚧", Text = "Wears a traffic cone. Extra tough!",
				Health = 1.8, Drop = { Scrap = 3 }, Look = {
					{ Mesh = "Cone", On = "lid", Fit = 0.95, FitY = true, Anim = "Wobble" },
				} },
			CanChest = { Host = "Mimic", Name = "Trash-Can Mimic", Icon = "🗑️", Text = "Lives in a trash can. Spits junk!",
				Move = "Spit", SpitColor = Color3.fromRGB(140, 200, 90), Health = 1.2, Drop = { Scrap = 2, Plastic = 3 }, Look = {
					{ Mesh = "Can", At = Vector3.new(0, -1.2, 0), Fit = 1.3, Stretch = Vector3.new(1, 0.7, 1.3), Anim = "Rattle" },
				} },
			-- Off (2026-12-14): crabs wear the Blender Snapper (BLENDER_MODELS.Snapper); glued-on chest / jelly spoil it.
			ChestCrab = { Off = true, Host = "Crab", Name = "Chest Crab", Icon = "📦", Text = "A crab living in a mimic chest!",
				Health = 1.5, Drop = { Coins = 8 }, Look = {
					{ Chest = true, At = Vector3.new(0, 0.45, 0.1), Fit = 0.7 },
				} },
			JellyCrab = { Off = true, Host = "Crab", Name = "Glow Crab", Icon = "✨", Text = "Jelly on its back. It zaps!",
				Move = "Zap", Drop = { Coins = 4 }, Look = {
					{ Mesh = "Part/Neon/bell", At = Vector3.new(0, 0.8, 0.1), Fit = 0.75, Anim = "Pulse", Light = Color3.fromRGB(120, 220, 255) },
					{ Eyes = true, At = Vector3.new(0, 1.25, -0.35), Fit = 0.13 },
				} },
			-- Off (2026-12-14): the Blender gull (BLENDER_MODELS.Gull) wins over the glued-on Studio AI barnacles.
			ShellGull = { Off = true, Host = "Bird", Name = "Barnacle Gull", Icon = "🐚", Text = "A gull in a shell. Hit it more!",
				Health = 2, Drop = { Coins = 4 }, Look = {
					{ Mesh = "Barnacle", At = Vector3.new(0, 0.5, 0.15), Fit = 0.4, Anim = "Breathe" },
					{ Mesh = "Barnacle", At = Vector3.new(0.25, 0.2, 0.55), Fit = 0.2, Rot = Vector3.new(0, 70, 20), Anim = "Breathe" },
				} },
			-- Off = true (boss 2026-12-14 "iguanas and raccoons are still bad"): the glued-on part bits spoiled their real
			-- Blender looks, so iguanas and raccoons never mutate. The card and def stay for later.
			FinLizard = { Off = true, Host = "Iguana", Name = "Fin Lizard", Icon = "🦎", Text = "A lizard with fish fins. Spits water!",
				Move = "Spit", SpitColor = Color3.fromRGB(90, 200, 255), Drop = { Coins = 4 }, Look = {
					{ Mesh = "Part/Fin/dorsal fin", At = Vector3.new(0, 0.95, 0.1), Fit = 0.55, FitY = true, Anim = "Sway" },
					{ Mesh = "Part/Fin/left fin", At = Vector3.new(-0.9, -0.2, -0.3), Fit = 0.45, Anim = "Flap", Side = -1 },
					{ Mesh = "Part/Fin/right fin", At = Vector3.new(0.9, -0.2, -0.3), Fit = 0.45, Anim = "Flap", Side = 1 },
				} },
			-- Off (2026-12-14): the real Blender SoggyBody wins over the glued-on Neon jelly parts.
			JellySoggy = { Off = true, Host = "Soggy", Name = "Jelly-Lamp Soggy", Icon = "💡", Text = "A jelly lamp on its head. Zaps!",
				Move = "Zap", Health = 1.2, Drop = { Coins = 4 }, Look = {
					{ Mesh = "Part/Neon/bell", At = Vector3.new(0, 1.05, 0), Fit = 0.75, Anim = "Pulse", Light = Color3.fromRGB(255, 120, 230) },
					{ Mesh = "Part/Neon/tentacle front left", At = Vector3.new(-0.3, 0.75, -0.1), Fit = 0.22, Anim = "Sway" },
					{ Mesh = "Part/Neon/tentacle back right", At = Vector3.new(0.3, 0.75, 0.2), Fit = 0.22, Anim = "Sway" },
					{ Eyes = true, At = Vector3.new(0, 1.2, -0.45), Fit = 0.12 },
				} },
			TrashCoon = { Off = true, Host = "Raccoon", Name = "Trash Bandit", Icon = "🦝", Text = "A raccoon in a trash can. Tough!",
				Health = 1.7, Drop = { Scrap = 2, Plastic = 2 }, Look = {
					{ Mesh = "Can", At = Vector3.new(0, 0.2, 0.3), Fit = 0.75, Stretch = Vector3.new(1, 0.8, 1), Rot = Vector3.new(-12, 0, 0), Anim = "Rattle" },
				} },
			-- Off (2026-12-14): the Blender Deepling (BLENDER_MODELS.Deepling) wins over the glued-on Studio AI claw.
			ClawDeepling = { Off = true, Host = "Deepling", Name = "Claw Deepling", Icon = "🦞", Text = "A Deepling with a big crab claw.",
				Health = 1.5, Drop = { Coins = 5 }, Look = {
					{ Mesh = "Part/Clawster/left claw", At = Vector3.new(1.05, 0.05, -0.2), Fit = 0.55, FitY = true, Anim = "Snap" },
				} },
		} :: { [string]: any },
	},
	-- Mimic chests that feel alive (Mutations.client; brother A 2026-12-12: "when they move the top of the chest clanks a
	-- little bit, not fully closes, cause the tongue and eyes are out"). A revealed mimic is drawn as a small chest from
	-- Big Lid's pieces (Rigs.CreatureParts BigLid) over its server body (looks only). The lid rests MinOpen degrees open
	-- (the tongue and eyes are in the way), clanks down and bounces when it moves (every StepEvery s) and now and then
	-- when it sits (Idle s); opens wide on a bite (Strike) or a hit. Eyes in the gap follow the nearest player.
	MIMIC_LIFE = {
		Enabled = true,
		Width = 3.9, -- studs: the chest's width
		MinOpen = 9, -- degrees: never shuts further (tongue and eyes)
		Kick = 24, -- degrees the lid pops up on a clank
		BiteOpen = 70,
		HitOpen = 45,
		StepEvery = 0.42, -- seconds between clanks while it moves
		Idle = { 1.6, 3.6 }, -- seconds between clanks while it sits
		Bounce = 0.42, -- share of speed kept when the lid hits the tongue
		ClankVolume = 0.35,
		-- realism-1: the weathered sea chest from Blender (BLENDER_MODELS.MimicChest: ChestBody / ChestLid made shut /
		-- ChestTongue). Hinge and Mouth in the model's own studs (from art/blender/MimicChestReal.json). Missing = Big Lid's pieces.
		Blender = { Model = "MimicChest", Hinge = Vector3.new(0, 1.1, 0.65), Mouth = Vector3.new(0, 1.1, -0.5),
			EyeWhite = Color3.fromRGB(246, 238, 206), Pupil = Color3.fromRGB(30, 22, 18) },
	},
	-- Scary poses (boss 2026-12-14: "monsters usually have scaring pose like the trending games"): ScaryPose.client bends
	-- the joints of person-shaped mutants (Soggies) over their server animation. Degrees: Waist (- = lean forward), Neck
	-- (- = head down), Arm (shoulders, + = arms forward), Out (shoulders, + = arms out to the sides), Elbow (+ = bent),
	-- Hip / Knee (crouch), Drop (studs the hips sink). Calm = hunched with head low; Chase = leaning in, arms out, head up
	-- glaring; Spot = rears up with arms wide for SpotSeconds and snaps its head at you (a growl); Crouch = the wind-up
	-- before a Dash (and half of it during the red Tell); Dash = reaching forward. Range = studs from the camera.
	CREATURE_SCARY = {
		Range = 90, LiteRange = 0.5, Ease = 10, SpotSeconds = 0.7, LookMax = 60, GrowlGap = 1.5,
		Poses = {
			Calm = { Waist = -12, Neck = -14, Arm = 10, Out = 8, Elbow = 15 },
			Chase = { Waist = -24, Neck = 16, Arm = 40, Out = 20, Elbow = 30 },
			Spot = { Waist = 14, Neck = 22, Arm = 75, Out = 45, Elbow = 40 },
			Crouch = { Waist = -34, Neck = 26, Arm = -20, Out = 32, Elbow = 45, Hip = 30, Knee = -50, Drop = 0.6 },
			Dash = { Waist = -36, Neck = 24, Arm = 85, Out = 12, Elbow = 10 },
		} :: { [string]: { [string]: number } },
	},
	-- Fall damage (boss 2026-12-14: no ragdoll, "players just take fall damage"). FallService on the server: landing on
	-- a floor after falling faster than Safe studs/s takes PerSpeed health for each stud/s over it (at most Max).
	-- Water landings never hurt. Safe 70 = about a 12-stud drop is free; a ~25-stud drop takes ~30.
	FALL_DAMAGE = { Safe = 70, PerSpeed = 0.9, Max = 60, Floor = 6, Tick = 0.05 },
	CREATURE_LIFE = {
		Range = 140, -- studs from the camera
		Every = { 2.5, 6 }, -- seconds between idle actions
		Strength = 1, -- how big the wobble is
		-- Attack move (brother A 2026-12-10 "simple attack animation"): when a counter in a folder's Attack list goes
		-- up (the server bumps it on every bite), the creature lunges forward with its nose down, then springs back.
		Lunge = { Seconds = 0.42, Forward = 1.6, Dip = 18, Rise = 0.35 }, -- studs, degrees, studs (times Strength)
		PersonIdle = "103827613185770", -- Studio AI generate_animation: scratches head, looks round (person-shaped ones)
		-- Creature life pass (brother A 2026-12-11 "animals/enemies seem stiff"): LiteMode shrinks Range by this.
		LiteRange = 0.5,
		Sway = 2.5, -- degrees of slow side-to-side sway while it breathes (never frozen)
		-- The tell, clearer: it crouches and pulls back over Seconds before the strike (studs, degrees, times Strength).
		Windup = { Seconds = 0.5, Crouch = 0.35, Back = 0.7, Pitch = 12 },
		-- Hit (its Health attribute drops): knocked back, nose up, then springs back.
		Recoil = { Seconds = 0.35, Back = 0.9, Pitch = 14 },
		-- Dog personality: wags, sits, tilts its head at you when you are this close, bouncy trot.
		Dog = { TiltNear = 14, TrotBounce = 1.7, Wag = 9, TailWag = 40 },
		-- Sea-floor crabs (SeaFloorView): scuttle sideways in bursts (Burst = share of each step spent moving), claws up
		-- and snapping when you are within ClawNear studs.
		Crab = { Burst = 0.4, ClawNear = 10 },
		-- Glowjaw (NightHunter.client): swims with an S-sway of Sway degrees; knocked back Back studs when hit.
		Glowjaw = { Sway = 10, Back = 3, Seconds = 0.4 },
		Folders = {
			-- NoPersonIdle: MutantService plays their own idle scratch + taunt (MUTANTS.Anims); a client Action clip on top
			-- would blend into the wind-up and strike and muddy the red tell
			Mutants = { Calm = { "Idle" }, Tell = { "Tell", "Crouch" }, Alert = { "Chase", "Evolve", "Dash" }, Attack = { "Strike", "Hits" }, NoPersonIdle = true },
			Iguanas = { Calm = { "Idle" }, Tell = { "Hiss" }, Alert = { "Chase" }, Attack = { "Nips" } },
			Dogs = { Calm = { "Idle", "Stay", "Follow" }, Tell = { "Growl" }, Alert = { "Chase" }, Attack = { "Bites" }, Dog = true,
				Actions = { "Wag", "Sniff", "Sit", "Tilt", "Look", "Wag", "Scratch", "Sit" } },
			Mimics = { Attr = "Revealed", Actions = { "Twitch" }, CalmDrift = true, Strength = 0.6, Attack = { "Strike" } }, -- a plank that twitches
			HoodBosses = { Calm = { "Sleep" }, Alert = { "Fight" }, Strength = 0.6, NoPersonIdle = true }, -- his own Busy animation
		},
	},
	-- Jointed creatures (JointRig + MutantRigs.client, brother A 2026-12-12 "give bones / bring to life"): on each
	-- client a mutant whose Line/Stage is listed here hides its one-piece mesh and shows a Studio AI body in pieces
	-- (Shared.Rigs.CreatureParts) with moving legs, head, tail, claws, jaw and arms. Looks only; the server's hit box
	-- and every decision stay the same. Only rigs within Range (x LiteRange with LiteMode) animate, at most MaxAnimated
	-- at once (the nearest); the rest hold their pose and just follow. HabitEvery = seconds between calm habits.
	CREATURE_RIGS = {
		Enabled = true,
		PoseResponse = 4, -- faster jointed look-only pose settling; server timing and movement are unchanged
		AngleLimits = {
			bp = 35, br = 45, byaw = 55,
			hp = 65, hy = 60, hr = 45, ja = 65,
			tp = 55, ty = 75, wag = 60, amp = 55,
			armL = 125, armR = 125, armLo = 75, armRo = 75,
			clawL = 80, clawR = 80, clawLo = 65, clawRo = 65,
			legBack = 70, legSit = 85, scratch = 55, flip = 105,
			stalkP = 55, stalkY = 60, lure = 65, lureY = 60,
			fin = 55, hatch = 100,
		},
		Range = 150,
		LiteRange = 0.5,
		MaxAnimated = 25,
		HabitEvery = { 3, 7 },
		Lines = { -- MUTANTS line -> CreatureParts key per stage
			Crab = { "Crab", "Clawster", "TankCrab" },
			Raccoon = { "Coon", "CoralCoon", "BruteCoon" },
			Deepling = { "Deepling", "DeepWarrior", "DeepBrute" },
		},
		EvilLines = { Deepling = true }, -- red eyes + tint while chasing / about to strike (was the EvilMesh swap)
		EvilTint = Vector3.new(1, 0.55, 0.8), -- SpecialMesh.VertexColor (1,1,1 = normal)
		EyeColor = Color3.fromRGB(255, 40, 40),
		SoundRange = 90, -- the tell growl is heard from this close
		TellSoundGap = 0.35, -- seconds between two tell growls (a pack winding up together)
		HabitSoundRange = 45, -- calm habit sounds only this close
		HabitSoundGap = 1.5, -- at most one calm habit sound every this many seconds
		HabitSounds = { Yawn = "Yawn", Sniff = "Sniff", Shake = "Shake", Bubbles = "Bubbles", ClawWave = "CrabClick", ChestBeat = "GruntBig" },
		-- where the glowing eyes sit on the head piece: X apart, Y up, Z forward(-)/back(+), as fractions of its size
		EyeSpots = {
			Default = Vector3.new(0.18, 0.06, -0.46),
			Dog = Vector3.new(0.15, 0.12, -0.46),
			Gator = Vector3.new(0.3, 0.46, 0.05), -- on top of the head: the eyes poke out of the water
		},
		-- Animals with joints (AnimalRigs.client, 2026-12-12): stray dogs (DOGS) and the gator (GATOR_LOOK).
		AnimalMaxAnimated = 12, -- at most this many dogs + gators animate at once (the nearest)
		SitAfter = 1.2, -- a tame dog sits this many seconds after it stops
		LookRange = 22, -- a calm dog turns its head to you within this many studs
		DogLength = 3.6, -- scaled up from 2.9 so companion/stray dogs read full-sized beside players
		GatorTag = "HunterGator", -- CollectionService tag GatorLook.Build puts on every gator
		GatorStretch = Vector3.new(0.7, 0.35, 1), -- the jointed gator is a chunky walker: long and low like a log
		GatorRaise = 0, -- studs: move the jointed gator up (+) or down (-) from the hit box middle
		GatorSnapAt = 0.55, -- part of the lunge when the jaw snaps shut (wide open before)
		GatorFloatSeconds = 4, -- one slow tail sway while floating
	},
	-- Bosses and the UFO with real joints (2026-12-12, brother A "enemies as well as bosses and ufo"). Looks only, on
	-- each client: BossRigs.client draws Shellback (The Scoreboard), Iggy Rex and every Deep Lights saucer as jointed
	-- Studio AI pieces (Shared.Rigs.CreatureParts) over the server's boss, and hides the old look parts on this client
	-- only (LocalTransparencyModifier). NightHunter.client draws Glowjaw's jointed head. Weak spots, the floodlight eye,
	-- the saucer core and every server part stay. If the pieces don't load (or a look part is missing) the old look stays.
	--   Body = the model in the landmark that the rig follows (BossSwing / BossService move it); Fit = its look parts
	--   the rig is sized and placed over; Hide = look parts hidden while the rig shows (Fit + these, with their
	--   children; never a BossWeakSpot or a Keep name); Align = "Bottom" (feet on the same spot) or "Middle";
	--   Scale / Raise = fine tuning (x size, studs up). Shellback's Arms (Arm1..3: poles + claws) hide only while they
	--   rest at home (within ArmRestAngle degrees) with their fuse box shut; a slam's wind-up shows the real arm again.
	-- Blender toy UFO over the saucers and the mothership (a/blender-2, SaucerLook.client; BLENDER_MODELS.Saucer).
	-- When on, BossRigs leaves saucers alone (its Studio AI saucer pieces are not drawn).
	SAUCER_LOOK = {
		Enabled = true,
		Width = 35, -- ~1.52x larger rim lights
		HatchBelow = 3.2, -- the hatch's bottom is this far under the saucer centre (model units): it sits on the Core
		MotherWidth = 0.9, MotherDrop = 0.2, -- mothership: x its Body width; centre this much of its height lower
		DomeGlass = 0.45, -- dome transparency (the pilot shows through)
		Calm = Color3.fromRGB(110, 245, 255),
		Dim = Color3.fromRGB(40, 60, 110),
		Spin = { Idle = 1.2, Tell = 3.5, Roar = 7, Slow = 0.4, Mother = 0.25 }, -- rim spin, radians a second
		ChaseHz = 9, Tail = 3.5, -- lights a second running round; lights in the fading tail
		HatchOpen = 100, -- degrees the hatch swings down while it dips low
		-- realism-7 landing legs (saucer2.py Leg1..3, modelled let down): folded flat against the belly, let down while it
		-- dips low or is beaten. Hinge = HingeOut from the middle, HingeY under the centre (model units); Fold degrees up.
		Legs = { HingeOut = 5.6, HingeY = -2.3, Fold = 83, Speed = 3 },
		Range = 400, MotherRange = 1500, -- studs from the camera it animates within
		-- The server Core light (under the hull) washed the hull out to white: off here, a spotlight shines down instead.
		DownGlowRange = 40, DownGlowBrightness = 3,
	},
	BOSS_RIGS = {
		Enabled = true,
		Range = 500, -- studs from the camera: bosses animate (LiteMode: x LiteRange); farther they hold the pose
		SaucerRange = 300,
		LiteRange = 0.5,
		Shuffle = 6, -- studs/s of leg scuttle while a boss warns or shows off (it stands in place)
		ClapSqueeze = 0.16, -- Shellback's claws squeeze this much together on a clap
		ArmRestAngle = 6, -- degrees an arm may tip from its home before it shows (the slam wind-up leans ~12)
		ArmStillSeconds = 1, -- an arm standing still this long with its fuse box shut = its home pose
		Shellback = { Key = "Shellback", Body = "Shellback", Fit = { "CrabBodyHD" },
			Hide = { "CrabBodyHD", "CrabBody", "EyeStalk", "EyeLens", "EyeHousing", "Eyebrow", "Barnacle" },
			Keep = { "Eye", "CrewBadge", "FuseBox", "FuseGlow" },
			Align = "Middle", Scale = 1, Raise = 0,
			-- remake-shellback: the Blender crab's clips (BLENDER_MODELS.Shellback.Clips) per server move / mood.
			-- Strike = seconds into the clip (at speed 1) where it strikes: played at Strike / BOSS_TELEGRAPH_SECONDS speed
			-- so it lands when the red warning is full. Won = Death (pulls in and sinks), a hit = Hit, else Walk / Idle.
			Clips = {
				Moves = { Slam = { Clip = "Attack", Strike = 0.7 }, Sweep = { Clip = "Sweep", Strike = 0.6 },
					Wave = { Clip = "Wave", Strike = 0.7 }, Halftime = { Clip = "Roar" } },
				Moods = { Taunt = "Taunt", Roar = "Phase", Stagger = "Weak" },
			},
			-- the floodlight Eye rides the left eye stalk's lamp (shellback.py LAMP_L - the stalk base, Roblox axes, in
			-- model units; Gap = model units between the two stalk bases; Face = the lamp face in model units)
			Lamp = { Bone = "EyeStalk_L", Other = "EyeStalk_R", Gap = 0.3, Offset = Vector3.new(-0.2004, 0.2912, -0.1826),
				Face = Vector2.new(0.2, 0.124) } },
		Iggy = { Key = "Iggy", Body = "Iggy", Fit = { "Body", "Head", "Claw", "Tail" },
			Hide = { "Body", "Head", "Claw", "Tail" }, Keep = { "Throat1", "Throat2", "Throat3", "FuseGlow", "Mouth", "Root" },
			Align = "Bottom", Scale = 1, Raise = 0,
			-- remake-iggy: the Blender lizard-man's clips (BLENDER_MODELS.IggyRex.Clips) per server move / mood, as Shellback.
			-- Strike = seconds into the clip (speed 1) where it strikes; At = seconds after AttackAt the server strikes
			-- (Tongue Grab tracks you 2 s, then 0.6 s: 2.6; default BOSS_TELEGRAPH_SECONDS). Puff = his throat-open loop.
			Clips = {
				Moves = { ClawSnap = { Clip = "Attack", Strike = 0.7 }, TailSweep = { Clip = "Sweep", Strike = 0.66 },
					TongueGrab = { Clip = "Tongue", Strike = 0.75, At = 2.6 }, TowerShake = { Clip = "Shake", Strike = 0.8 } },
				Moods = { Taunt = "Taunt", Roar = "Phase", Stagger = "Weak" },
				Puff = "Puff",
			} },
		Glowjaw = { Scale = 1 }, -- x the size that matches NIGHT_HUNTER_HEAD.Size
		Saucer = {
			Scale = 1, -- x the size that matches ALIENS.Size.X (the hatch sits just over the red / cyan core)
			Lights = 10, LightSize = 0.55, -- ring lights round the rim (studs at generation size)
			ChaseHz = 9, Tail = 3.5, -- lights a second running round; lights in the fading tail
			Calm = Color3.fromRGB(110, 245, 255), Angry = Color3.fromRGB(255, 70, 60), Dim = Color3.fromRGB(25, 40, 60),
			Spin = { Idle = 1.2, Tell = 3.5, Roar = 7, Slow = 0.4 }, -- rim spin, radians a second
			HatchOpen = 100, -- degrees the hatch swings down (Deeplings dropping, a zap or laser, dipped low)
			ZapNear = 90, ZapOpenSeconds = 0.8, -- a Zap / Laser within this many studs opens its hatch this long
			TiltPerSpeed = 0.9, TiltMax = 16, -- leans into the way it flies (degrees per stud/s, most)
		},
	},
	-- Creature hurt move (row 14, B-AI 2026-12-10). CreatureHurt.client, looks only: when a creature's "Health"
	-- attribute drops (the server already set it), it flashes white then fades back, and a little burst of sparks pops
	-- where it was hit. Folders: workspace folders watched; each child (Model or Part) with a Health attribute counts.
	CREATURE_HURT = {
		Folders = { "Mutants", "Dogs", "Mimics", "HoodBosses", "Birds", "NightHunters" },
		FlashColor = Color3.fromRGB(255, 255, 255),
		FlashSeconds = 0.25, -- white flash fade-out
		Sparks = 10, -- sparks per hit (0 = none)
		SparkColor = Color3.fromRGB(255, 230, 120),
		BigHitSparks = 18, -- sparks when the hit was the last one (Health 0)
		Range = 160, -- studs from the camera; farther hits are skipped
	},
	-- Boss attack swings (row 14, B-AI 2026-12-10). BossSwing.client, looks only: when BossService starts an attack it
	-- stamps the landmark's "Attack" (Sweep/Slam/Halftime) + "AttackAt"; the boss body (the look-only Model named Body
	-- inside the landmark) rears back during the red warning, then lunges at the raft and settles. Keys per attack:
	-- { t = seconds from the start, Up = studs, Pitch = degrees (+ = nose up / rear back), Forward = studs to the raft }.
	-- Between keys it eases (Quad). The arms are never touched (BossService swings the claw in Slam).
	BOSS_SWING = {
		Body = "Shellback", -- look-only Model inside the landmark that moves
		-- Alive fights (2026-12-11): Iggy Rex's body is posed too, on top of the server's moves (server moves win).
		Bodies = { "Shellback", "Iggy" },
		-- Keys may also have Roll (degrees, side tilt) and Shake (degrees of fast jitter). Moods (BossKit.Mood: Taunt,
		-- Roar, Stagger) use Keys[<body name> .. mood] first, then Keys[mood]. Flash = white flash on a hit (seconds).
		Flash = 0.12,
		Range = 900, -- studs from the camera; farther bosses don't animate
		-- Between attacks it breathes (never frozen); when its Health drops it flinches back (studs, degrees, seconds).
		Breathe = { Up = 0.5, Pitch = 1.5, Seconds = 3.4 },
		Recoil = { Up = 0.8, Pitch = 5, Forward = -2, Seconds = 0.45 },
		Keys = {
			Sweep = { -- eye beam: lean back, then thrust the eye forward
				{ t = 0, Up = 0, Pitch = 0, Forward = 0 },
				{ t = 1.5, Up = 2.5, Pitch = 7, Forward = -3 },
				{ t = 1.75, Up = 0.5, Pitch = -4, Forward = 4 },
				{ t = 3.2, Up = 0, Pitch = 0, Forward = 0 },
			},
			Slam = { -- claw slam: rear up, body follows the claw down
				{ t = 0, Up = 0, Pitch = 0, Forward = 0 },
				{ t = 1.5, Up = 3.5, Pitch = 9, Forward = -2 },
				{ t = 1.7, Up = -1, Pitch = -6, Forward = 5 },
				{ t = 2.6, Up = 0, Pitch = 0, Forward = 0 },
			},
			Wave = { -- slams the sea: rear up very high, crash down, shake
				{ t = 0, Up = 0, Pitch = 0, Forward = 0 },
				{ t = 1.4, Up = 5, Pitch = 12, Forward = -3, Shake = 1 },
				{ t = 1.75, Up = -2, Pitch = -6, Forward = 3, Shake = 3 },
				{ t = 2.8, Up = 0, Pitch = 0, Forward = 0 },
			},
			TongueGrab = { -- Iggy: head back while the circle follows you, then a snap forward
				{ t = 0, Up = 0, Pitch = 0, Forward = 0 },
				{ t = 2.4, Up = 1.5, Pitch = 8, Forward = -2 },
				{ t = 2.65, Up = 0, Pitch = -5, Forward = 3 },
				{ t = 3.6, Up = 0, Pitch = 0, Forward = 0 },
			},
			TowerShake = { -- Iggy: hops and stomps the water
				{ t = 0, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
				{ t = 0.5, Up = 3, Pitch = 4, Forward = 0, Roll = 6 },
				{ t = 0.8, Up = -1, Pitch = -2, Forward = 0, Roll = -6, Shake = 2 },
				{ t = 1.2, Up = 3, Pitch = 4, Forward = 0, Roll = 6 },
				{ t = 1.5, Up = -1, Pitch = -2, Forward = 0, Roll = 0, Shake = 2 },
				{ t = 2.4, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
			},
			TailSweep = { -- Iggy: crouches and twists before the tail whips
				{ t = 0, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
				{ t = 1.6, Up = -1, Pitch = 3, Forward = -1, Roll = -10 },
				{ t = 1.9, Up = 0, Pitch = 0, Forward = 1, Roll = 12 },
				{ t = 2.8, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
			},
			-- Moods (BossKit.Mood). Taunt = between attacks (the limbs move too: BossSwing.client); Roar = a new phase;
			-- Stagger = 3 hits in a row, it reels.
			Taunt = {
				{ t = 0, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
				{ t = 0.3, Up = 1.5, Pitch = -3, Forward = 0, Roll = 4 },
				{ t = 0.6, Up = 0, Pitch = 2, Forward = 0, Roll = -4 },
				{ t = 0.9, Up = 1.5, Pitch = -3, Forward = 0, Roll = 4 },
				{ t = 1.6, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
			},
			Roar = {
				{ t = 0, Up = 0, Pitch = 0, Forward = 0, Shake = 0 },
				{ t = 0.4, Up = 4, Pitch = 14, Forward = -3, Shake = 2.5 },
				{ t = 1.4, Up = 4, Pitch = 12, Forward = -3, Shake = 2.5 },
				{ t = 1.8, Up = 0, Pitch = 0, Forward = 0, Shake = 0 },
			},
			Stagger = {
				{ t = 0, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
				{ t = 0.2, Up = -1.5, Pitch = -10, Forward = -3, Roll = 12, Shake = 3 },
				{ t = 0.8, Up = -2, Pitch = -6, Forward = -2, Roll = -12, Shake = 2 },
				{ t = 1.5, Up = -1.5, Pitch = -8, Forward = -2, Roll = 8, Shake = 1 },
				{ t = 2.2, Up = 0, Pitch = 0, Forward = 0, Roll = 0 },
			},
			Halftime = { -- calls its mimics: rear up high and stomp twice
				{ t = 0, Up = 0, Pitch = 0, Forward = 0 },
				{ t = 0.9, Up = 4, Pitch = 10, Forward = -2 },
				{ t = 1.1, Up = -1, Pitch = -3, Forward = 1 },
				{ t = 1.5, Up = 2, Pitch = 5, Forward = 0 },
				{ t = 1.7, Up = -1, Pitch = -3, Forward = 1 },
				{ t = 2.6, Up = 0, Pitch = 0, Forward = 0 },
			},
		},
	},
	HELPER_JOBS = {
		Enabled = true,
		-- Helpers slack off (brother A 2026-12-10: "a slacking feature where npc slack and you get them back to work"):
		-- now and then, instead of a job, a helper sits down and naps (💤, the job stops). Press their button to wake
		-- them: they jump up, salute and get straight back to work. Chance = per job turn; Rest = seconds after a wake
		-- before they can slack again.
		Slack = { Chance = 0.12, Rest = 120 },
		-- Grab from the water (brother A's queue: "workers grab things from the water"): a helper with one of these jobs,
		-- with nothing else to do, walks to the deck edge and nets one floating material (Config.HAND_CATCH) within
		-- Reach of the edge; it lands on the deck by them (the deck tidy carries it to the store). Every = seconds per
		-- helper between grabs; MaxLying = their grabs still lying on the deck before they stop; Walk = studs/s.
		-- Workers really gather (brother A phone test 2026-12-12: "the workers actually get stuff out the water ... when
		-- you come back they are like you have materials ... faster as you upgrade them, not OP"): All = every saved
		-- helper does it (Jobs only matters when All is false). Every = seconds between pulls by their Level (1..3).
		-- With no floating thing in reach they FishUp anyway: walk to the deck edge facing a random way, cast, and pull
		-- one of Finds (weights) up from the water OutReach studs out. What they pull goes into the raft's worker crate
		-- (WorkerStashService, Config.WORKER_STASH), not onto the deck; a full crate = they stop. Balance in decisions.md.
		Grab = { All = true, Jobs = { Rosa = true, ["Grandpa Joe"] = true, Hank = true }, Every = { 80, 60, 45 }, Range = 40, Reach = 16,
			MaxWalk = 30, MaxLying = 2, Walk = 7, PullSeconds = 0.9, TossSeconds = 0.6,
			FishUp = true, OutReach = 8, Finds = { Plank = 4, Plastic = 3, Rope = 2, Scrap = 1 } },
		Range = 80,
		Levels = 3,
		Box = { 10, 20, 40 }, -- most they hold, by level
		Jobs = {
			["Grandpa Joe"] = { Kind = "Mend", Needs = "Plank", Use = 1, Amount = { 25, 40, 60 }, Seconds = { 15, 11, 8 }, Icon = "🔨", Sound = "Hammer", Pose = "Hammer", Does = "Fixes the raft",
				Upgrade = { { Coins = 15, Need = 6 }, { Coins = 40, Need = 12 } }, Max = { Makes = "Floor", Use = 3, PerDay = 2, Icon = "🟫", Says = "Builds floors" } },
			["Nurse June"] = { Kind = "Heal", Needs = "Plastic", Use = 1, Amount = { 25, 35, 50 }, Below = 0.8, Seconds = { 20, 15, 10 }, Icon = "💚", Sound = "Pickup", Pose = "Cheer", Does = "Heals the crew",
				Upgrade = { { Coins = 15, Need = 6 }, { Coins = 40, Need = 12 } }, Max = { Makes = "Medkit", Use = 6, PerDay = 1, Icon = "💊", Says = "Makes a Medkit" } },
			["Coach Dale"] = { Kind = "Food", Needs = "Fish", Use = 1, Amount = { 30, 40, 50 }, Below = 0.7, Seconds = { 30, 22, 15 }, Icon = "🍲", Sound = "Eat", Pose = "Throw", Does = "Cooks stew",
				Upgrade = { { Coins = 15, Need = 4 }, { Coins = 40, Need = 8 } }, Max = { Makes = "Stew", Use = 1, PerDay = 4, Icon = "🍲", Says = "Extra bowls" } },
			["Mo"] = { Kind = "Drink", Needs = "Plastic", Use = 1, Amount = { 25, 35, 45 }, Below = 0.7, Seconds = { 30, 22, 15 }, Icon = "🍦", Sound = "Drink", Pose = "Throw", Does = "Makes cold drinks",
				Upgrade = { { Coins = 15, Need = 6 }, { Coins = 40, Need = 12 } }, Max = { Makes = "MegaCup", Use = 3, PerDay = 2, Icon = "🥤", Says = "Makes Mega Cups" } },
			["Rosa"] = { Kind = "Fish", Needs = "Rope", Use = 1, Amount = { 1, 1, 2 }, Seconds = { 90, 70, 50 }, Icon = "🐟", Sound = "Splash", Pose = "Throw", Does = "Catches fish",
				Fish = { "Sardine", "Mackerel", "Pompano", "Sheepshead" },
				Upgrade = { { Coins = 15, Need = 3 }, { Coins = 40, Need = 6 } }, Max = { Makes = "Redfish", Use = 2, PerDay = 2, Icon = "🐠", Says = "Catches big fish" } },
			["Hank"] = { Kind = "Fuel", Needs = "Plank", Use = 1, Amount = { 15, 20, 25 }, Below = 0.4, Seconds = { 20, 15, 10 }, Icon = "🔥", Sound = "Pickup", Pose = "Throw", Does = "Keeps the fire going",
				Upgrade = { { Coins = 15, Need = 6 }, { Coins = 40, Need = 12 } }, Max = { Makes = "Torch", Use = 3, PerDay = 2, Icon = "🔦", Says = "Makes torches" } },
		},
	},
	-- The worker crate (WorkerStashService; brother A phone test 2026-12-12): what saved helpers pull from the water
	-- (HELPER_JOBS.Grab) goes in a crate on the core floor with a count bubble ("🟫 5 🧴 3"). Tap "Take" and it all
	-- goes to the crew store at the bench. Max = most the crate holds (then the helpers rest), so a long trip pays a
	-- little, never a pile. Coming back: a player who was AwayDistance+ studs from the raft for AwaySeconds+ and comes
	-- within BackDistance gets a short "Look what we got!" card if the crate got anything meanwhile.
	WORKER_STASH = {
		Enabled = true,
		Max = 20,
		AwayDistance = 90,
		AwaySeconds = 30,
		BackDistance = 40,
		Icons = { Plank = "🟫", Plastic = "🧴", Scrap = "🔩", Rope = "➰" }, -- older emoji only (billboard fonts)
		Spot = { X = 0.36, Z = 0.3 }, -- where on the core floor (fractions of the cell; +Z = the front, by the spawn spot)
	},

	-- Mutants (MutantService; story.md "Mutants"; brother A 2026-12-09: "zombies from being mutated and animals that are
	-- mutated and different evolutions"). Three lines, three stages each; stage = the Stages index (1..3).
	MUTANTS = {
		VisualScale = 1.25, -- keep enemies imposing beside a player; also expands their query hitboxes
		WeakSpotScale = 1.4, -- larger, clearer weak-point hit regions
		-- Soggy dressing (makeover round 2, Studio AI, assets.md): barnacle crusts + hanging seaweed instead of round blobs
		-- realism-5: Blender acorn barnacles + mussels on slime (art/blender/scripts/real/soggy_bits.py), PBR look
		-- Shared.Looks.Barnacles; Size = the stuck-on box at scale 1. Was 129520629175444 / 131802913195025 (Studio AI).
		BarnacleMesh = { Mesh = "122554624760525", Texture = "130806565536390", Surface = "Barnacles", Size = Vector3.new(1, 0.28, 0.98) },
		-- realism-6: the Soggy's real waterlogged-human body (art/blender/scripts/real/soggy_body.py, SoggyBody.json; the
		-- server swap is SoggyBody.luau): 15 R15 part meshes, soaked torn clothes, pale wrinkled skin, slumped joints. Joints
		-- and part boxes are in HumanoidRootPart space at a default-size R15 (x the root's height / 2). Model = the uploaded
		-- SoggyBody.fbx (nil until uploaded: pending.txt; nothing changes until then), Surface = Shared.Looks.SoggyBody.
		SoggyBody = {
			Enabled = true,
			Model = 101093339153820 :: number?, -- SoggyBody.fbx (realism-6)
			Surface = "SoggyBody",
			Joints = {
				Neck = Vector3.new(0, 0.92, -0.2),
				Waist = Vector3.new(0, -0.62, 0),
				Root = Vector3.new(0, -1, 0),
				LeftShoulder = Vector3.new(-0.6, 0.7, -0.12),
				LeftElbow = Vector3.new(-0.72, -0.05, -0.2),
				LeftWrist = Vector3.new(-0.76, -0.76, -0.32),
				LeftHip = Vector3.new(-0.3, -0.95, 0),
				LeftKnee = Vector3.new(-0.32, -1.8, -0.05),
				LeftAnkle = Vector3.new(-0.32, -2.74, 0.03),
				RightShoulder = Vector3.new(0.6, 0.7, -0.12),
				RightElbow = Vector3.new(0.72, -0.05, -0.2),
				RightWrist = Vector3.new(0.76, -0.76, -0.32),
				RightHip = Vector3.new(0.3, -0.95, 0),
				RightKnee = Vector3.new(0.32, -1.8, -0.05),
				RightAnkle = Vector3.new(0.32, -2.74, 0.03),
			} :: { [string]: Vector3 },
			Parts = {
				UpperTorso = { Center = Vector3.new(-0.001, 0.176, 0.022), Size = Vector3.new(1.517, 1.789, 0.798) },
				LowerTorso = { Center = Vector3.new(-0, -0.819, -0.002), Size = Vector3.new(1.02, 0.703, 0.662) },
				Head = { Center = Vector3.new(-0.001, 1.216, -0.332), Size = Vector3.new(0.673, 1.062, 0.809) },
				LeftUpperArm = { Center = Vector3.new(-0.631, 0.356, -0.131), Size = Vector3.new(0.459, 1.071, 0.424) },
				LeftLowerArm = { Center = Vector3.new(-0.722, -0.383, -0.239), Size = Vector3.new(0.288, 0.929, 0.35) },
				LeftHand = { Center = Vector3.new(-0.744, -0.953, -0.387), Size = Vector3.new(0.177, 0.52, 0.275) },
				LeftUpperLeg = { Center = Vector3.new(-0.302, -1.335, -0.005), Size = Vector3.new(0.542, 1.264, 0.541) },
				LeftLowerLeg = { Center = Vector3.new(-0.321, -2.238, -0.035), Size = Vector3.new(0.347, 1.197, 0.368) },
				LeftFoot = { Center = Vector3.new(-0.332, -2.825, -0.093), Size = Vector3.new(0.198, 0.344, 0.505) },
				RightUpperArm = { Center = Vector3.new(0.632, 0.356, -0.132), Size = Vector3.new(0.458, 1.071, 0.423) },
				RightLowerArm = { Center = Vector3.new(0.722, -0.383, -0.239), Size = Vector3.new(0.289, 0.929, 0.352) },
				RightHand = { Center = Vector3.new(0.743, -0.954, -0.388), Size = Vector3.new(0.173, 0.522, 0.279) },
				RightUpperLeg = { Center = Vector3.new(0.302, -1.336, -0.006), Size = Vector3.new(0.54, 1.264, 0.543) },
				RightLowerLeg = { Center = Vector3.new(0.32, -2.238, -0.036), Size = Vector3.new(0.35, 1.195, 0.368) },
				RightFoot = { Center = Vector3.new(0.332, -2.826, -0.093), Size = Vector3.new(0.203, 0.338, 0.506) },
			} :: { [string]: { Center: Vector3, Size: Vector3 } },
		},
		-- What a Soggy holds (polish pass 2026-12-11, user: "see weapons in hand"): Studio AI meshes, one per stage
		-- (a stage's Weapon names one). Length = studs at Scale 1; Flip = hold it by the other end.
		Weapons = {
			-- realism-5: Blender (soggy_weapons.py), PBR in Shared.Looks; was Studio AI 116093166637702 / 127783152789142 /
			-- 134044614980428 (toy look)
			Oar = { Mesh = "115342860624254", Texture = "80625179404337", Surface = "Oar", Length = 2.6 },
			Pipe = { Mesh = "114008655942879", Texture = "94131106797604", Surface = "Pipe", Length = 2.6 },
			Anchor = { Mesh = "95835024558534", Texture = "80720683928220", Surface = "Anchor", Length = 2.6, Flip = true },
		},
		-- realism-5: a clump of Gulf sargassum (gold-brown fronds, air bladders) as alpha cards, Shared.Looks.Sargassum
		-- cut out by alpha (Cutout). Was 76757283848248 / 76414337117808 (Studio AI cartoon weed).
		SeaweedMesh = { Model = 71980993306871, Mesh = "115989062993972", Texture = "123019242161853", Surface = "Sargassum", -- v2 (realism-6)
			Cutout = true, Size = Vector3.new(1.05, 0.95, 1.05) },
		Enabled = true,
		TickSeconds = 0.1,
		AggroRange = 30, -- a player this close (flat) and level with its float: it chases
		VerticalRange = 8, -- players more than this above/below the float are ignored (swimming under, flying)
		AttackRange = 3, -- added to its body size: how close it must be to hit you
		TellSeconds = 0.6, -- it stops and glows red this long before it hits (the tell)
		AttackCooldown = 2,
		-- Leg biters (stages with Biter = true): it snaps onto your leg and chomps until you hit it once or time runs out
		Bite = { Seconds = 4, Every = 0.6, Damage = 2 },
		HitRange = 9, -- how close you must be to hit it (plus its body size)
		HitCooldown = 0.4,
		PlayerHitBase = 12, -- one hit = GearService.Damage(player, this)
		WanderSpeed = 3,
		-- Quicker mutants (boss 2026-12-14: "some quicker monsters so it's not entirely easy"). Chasing it moves at its
		-- stage Speed x ChaseMul (never over ChaseMax: a walking player, 16, still gets away). A player MinGap..MaxGap
		-- studs past its reach (and Cooldown after the last one) makes it Dash: it stops and crouches, glowing red, for
		-- Warn s (State "Crouch", the warning), then bursts at Speed x Mul (at most Max) for Seconds (State "Dash").
		-- Sprinting (24) always outruns a dash. SpotDelay = no dash this soon after it first spots you.
		ChaseMul = 1.2, ChaseMax = 15,
		Dash = { MinGap = 4, MaxGap = 16, Warn = 0.7, Seconds = 0.9, Mul = 2, Max = 21, Cooldown = 4, SpotDelay = 1.2 },
		EvolveSeconds = 60, -- a player near it this long without beating it: it evolves to the next stage
		HitSlowsEvolve = 4, -- each hit takes this many seconds off that clock
		EvolveFlashSeconds = 1.2,
		CoinsPerStage = 3, -- coins for beating one = this x its stage
		-- Person-shaped mutants' moves (brother A 2026-12-11: "enemies seem stiff... bring to life with personalities"):
		-- Studio AI generate_animation clips (assets.md), played from the server Animator by MutantService.
		-- Slot -> clip: Walk, Idle, WindUp (during the red Tell), Attack (the strike), Flinch (hit), Dizzy (Beaten),
		-- Taunt (now and then while Idle). A line's or stage's Anims = { Slot = "ClipName" } picks another clip for a
		-- slot (stage first, then line, then the clip named like the slot; Attack defaults to "Swipe").
		-- Id = the Studio AI clip; Old = the free Roblox clip used if Id does not load (AnimCheckSeconds after spawn);
		-- Speed = play speed (WindUp is fitted to TellSeconds, Dizzy to DizzySeconds).
		Anims = {
			Walk = { Id = "98849210805616", Old = "616168032" }, -- soggy shamble in place, arms forward (Old: Roblox Zombie walk)
			Idle = { Id = "117737372631068", Old = "616158929" }, -- sway + head scratch (Old: Roblox Zombie idle)
			WindUp = { Id = "115435646264576" }, -- right arm pulled back, leaning back
			Swipe = { Id = "85602607946534", Old = "522635514", Speed = 1.5 }, -- lunge + claw swipe (Old: R15 tool slash)
			Swing = { Id = "88197637474687", Old = "522635514", Speed = 1.5 }, -- overhead swing of the right-hand weapon
			Smash = { Id = "97514727162085", Old = "522635514", Speed = 1.4 }, -- two-hand overhead smash (Brute)
			Flinch = { Id = "116912545124373", Speed = 1.3 }, -- short stagger back when hit
			Dizzy = { Id = "87025775644819" }, -- wobbles, plops down to sit when beaten
			Taunt = { Id = "113649548553984", Speed = 1.5 }, -- "come here" beckon
		},
		AnimCheckSeconds = 5, -- a clip still not loaded after this: swap to its Old clip
		DizzySeconds = 2.4, -- the dizzy wobble-and-sit when beaten, then it sits this long more:
		DizzySitSeconds = 0.8,
		TauntChance = 0.08, -- per second while Idle and standing still (about one taunt every 12 s)
		TurnBackLines = { "Huh? Where am I?", "Thanks, kid...", "I feel better!", "Is it over?", "My head... what happened?", "I'm me again!", "Whoa. Thank you!" },
		Lines = {
			Soggy = { Body = "Person", Anims = { Attack = "Swipe" }, Stages = {
				{ Title = "Soggy", Health = 40, Speed = 7, Damage = 6, Scale = 1, Coral = 0, Look = "Soggy1", Weapon = "Oar", Anims = { Attack = "Swing" } },
				{ Title = "Barnacle", Health = 90, Speed = 9, Damage = 10, Scale = 1.25, Coral = 7, Look = "Soggy2", Weapon = "Pipe", Anims = { Attack = "Swing" } },
				{ Title = "Brute", Health = 180, Speed = 8, Damage = 16, Scale = 1.6, Coral = 14, Look = "Soggy3", Weapon = "Anchor", Anims = { Attack = "Smash" } },
			} },
			Crab = { Body = "Mesh", Stages = {
				-- makeover round 2 (2026-12-10, Studio AI, assets.md): new crabs and raccoons, sizes = each mesh's own shape
				{ Title = "Snapper", Health = 30, Speed = 10, Damage = 4, Mesh = "104443964525154", Texture = "135451239659414", Size = Vector3.new(3.6, 3, 2.33) },
				{ Title = "Clawster", Health = 80, Speed = 10, Damage = 9, Mesh = "113506183651286", Texture = "82291161811191", Size = Vector3.new(5.22, 4, 3.53) },
				{ Title = "Tank Crab", Health = 170, Speed = 7, Damage = 15, Mesh = "130731487883354", Texture = "120254541395871", Size = Vector3.new(8.86, 7.2, 6.04) },
			} },
			-- The Deep Lights' little aliens (AlienService; story.md "The Deep Lights"), Studio AI meshes 2026-12-10
			Deepling = { Body = "Mesh", Stages = {
				-- Cute (mint/teal) until they attack, then evil-cute (purple, red eyes): brother A 2026-12-10. Studio AI re-textures
				-- in the trending Roblox "kawaii" face style (brother A: "use the popular cute faces on roblox in trending
				-- niches"): glossy eyes with sparkle highlights, :3 mouth, blush; attack face = red eyes, angry brows, >:3.
				{ Title = "Deepling", Health = 35, Speed = 10, Damage = 5, Biter = true, Mesh = "126058439449781", Texture = "126099598839806", EvilMesh = "95775391337195", EvilTexture = "115473828071685", Size = Vector3.new(3.64, 4.09, 2.39) },
				{ Title = "Deep Warrior", Health = 85, Speed = 10, Damage = 10, Mesh = "89968451788292", Texture = "108961540842728", EvilMesh = "89968451788292", EvilTexture = "96101957156212", Size = Vector3.new(4.56, 6.42, 3.92) },
				{ Title = "Deep Brute", Health = 180, Speed = 8, Damage = 16, Mesh = "125779502536327", Texture = "110891323354697", EvilMesh = "127401151701922", EvilTexture = "97758228339403", Size = Vector3.new(8.45, 8.2, 6.75) },
			} },
			Raccoon = { Body = "Mesh", Stages = {
				{ Title = "Bandit", Health = 30, Speed = 12, Damage = 4, Mesh = "99080899202754", Texture = "125989942908624", Size = Vector3.new(2.6, 2.87, 3.44) },
				{ Title = "Coral Coon", Health = 80, Speed = 11, Damage = 9, Mesh = "124958753053770", Texture = "122468578819458", Size = Vector3.new(4.03, 3.55, 5) },
				{ Title = "Brute Coon", Health = 170, Speed = 9, Damage = 15, Mesh = "115918676213845", Texture = "119123581748577", Size = Vector3.new(7.68, 7.15, 5.53) },
			} },
		},
	},

	-- The Deep Lights (AlienService; brother A 2026-12-10 "aliens like the popular games"; research: 99 Nights, Dead Rails
	-- and 100 Days at Sea all have a UFO / alien night). Some nights a saucer rises from the sea over a crew raft, beams
	-- Deeplings onto the deck, then dips low with a red core (the tell): hit the core. Beaten = Coins for the crew.
	ALIENS = {
		Enabled = true, StartDelay = 15, -- which nights: Config.RAID_DAYS.Aliens (was FirstDay 2, Chance 0.45)
		Height = 34, DipHeight = 18, ArriveDist = 110, HoverSeconds = 8, DropEvery = 2.5, TellSeconds = 1.5, DipSeconds = 5,
		MaxAliens = 3, DeckHalf = Vector2.new(14, 14), Stage2Day = 6, Stage3Day = 15,
		Health = 60, HealthPerCrew = 25, HitBase = 10, HitRange = 16, HitCooldown = 0.4, Coins = 10,
		Mesh = "127386463372025", Texture = "102976194871315", Size = Vector3.new(33.0, 34.5, 33.2), -- ~1.52x larger saucer
		HumSound = "rbxassetid://1843867314", -- the night drone, slowed down
		-- The mothership (brother A 2026-12-10 "include mothership too"): hangs high over the bay on an alien night;
		-- the saucer comes out of its hatch and goes back in. Look only (can't be hit). Studio AI mesh.
		-- brother A 2026-12-10 "make ship higher but still in view to not clutter": high and far (~22 deg up), not overhead.
		Mother = { Enabled = true, Dist = 430, Height = 175, Size = Vector3.new(130, 130, 130),
			Mesh = "78291672037618", Texture = "111025492690117" },
		-- The arrival (brother A 2026-12-10, story.md 4e): cutscene "AlienArrive"; 3 saucers drop out of the hatch
		-- ReleaseGap s apart, glide (Glide = follow speed) into a ring Radius studs round the raft (Spin rad/s), circle,
		-- then take turns over the deck. Each has the old Health x HealthMult. Times match Cutscenes.AlienArrive.
		Cutscene = true,
		Trio = { Count = 3, Radius = 42, Spin = 0.35, Glide = 0.7, ReleaseGap = 0.7, GlideSeconds = 2.9, CircleSeconds = 3,
			HealthMult = 0.5 },
		-- Alive fight (2026-12-11, BOSS_LIFE). While it hovers it now also attacks between drops:
		--   Zap: a red circle follows a crewmate for ZapTrack s, stops, fills, then a beam zaps it.
		--   Laser: a red strip across the deck fills, then a laser sweeps along it (step off it or roll).
		--   Stage 3 (33 % health): Rain, a zap circle on every crewmate at once.
		-- At 66 % / 33 % it shakes and flashes (BOSS_LIFE.RoarSeconds); 3 hits in a row knock it crooked and it stays
		-- dipped BOSS_LIFE.Combo.ExtraOpen s longer.
		ZapRadius = 6, ZapTrack = 1, ZapTell = 1.5, ZapDamage = 12,
		LaserWidth = 6, LaserTell = 1.4, LaserSeconds = 0.8, LaserDamage = 14,
	},

	-- Stations (SupplyBenchService, brother A 2026-12-09): Workbench + Shredder on the core floor (junk -> crew store;
	-- crafting at the bench pays from it), Campfire on the hearth floor that you keep lit. Feeding it levels it up 1..6; a recipe's
	-- Tier above 0 = the campfire level it needs. While the fire is out the bench only crafts level 1.
	SUPPLY_MATERIALS = { "Plank", "Plastic", "Scrap", "Rope" }, -- the crew store (shredder output) and its board
	SUPPLY_STORE_MAX = 999, -- per material
	SHRED_PER_JUNK = 2, -- materials one Junk shreds into
	SHRED_OUTPUT = { Plank = 5, Plastic = 3, Scrap = 2 }, -- weights for what comes out
	SUPPLY_PROMPT_DISTANCE = 10, -- studs for the chest / fire prompts
	SUPPLY_USE_COOLDOWN = 0.25, -- seconds between a player's chest / fire uses
	FIRE_MAX_FUEL = 100,
	FIRE_START_FUEL = 60,
	FIRE_FUEL_PER_PLANK = 20, -- one Plank = this much fuel and this much towards the next level
	-- Burn (2026-12-11, brother A "fire burns longer"; was 0.4/s day, x2 night: a plank lasted 25 s at night and a full
	-- fire could not get through one day + night). Now: day 0.2/s, night 0.5/s. One plank = 100 s by day, 40 s at night;
	-- a whole night costs 45 (~2 planks); a full fire lasts 200 s of night (two nights) or a full day + night (81).
	FIRE_BURN_PER_SECOND = 0.2, -- by day: a full fire lasts 500 s
	FIRE_NIGHT_BURN_MULT = 2.5, -- at night 0.5/s: the fire works hardest in the dark
	FIRE_TICK_SECONDS = 1,
	FIRE_LEVEL_FED = { 0, 120, 320, 640, 1120, 1800 }, -- total fed to reach level 1..6 (Planks: 6, 16, 32, 56, 90). Doubled 2026-12-11 (brother A: "each fire level should be longer to get to"); was 0, 60, 160, 320, 560, 900

	-- The town around the deck (Places.luau, PlaceService, PlacesView; docs/map.md §9). Each place a client sees
	-- around its crew raft; buildings in Loot (or the Suburbs houses) can be broken into: hit them (E, hold) until
	-- they give way, loot drops into your bag, and they are whole again after LOOT_RESPAWN_SECONDS.
	-- Icon = what the compass shows (older emoji only, Roblox draws them); Title = the name under it when you look.
	-- Wrecked town (brother A 2026-12-09: "I don't think that would be floating above water and nothing wrecked").
	-- Sink = studs each place is lowered so its ground floor is under the sea (default PLACE_SINK_DEFAULT); the same on
	-- server (loot spots, Sal's roof, iguana perches) and client. PlacesView also wrecks the view (display only, same for
	-- everyone with a fixed seed): props knocked over or gone, a mud line where the water stood, junk floating around.
	PLACE_SINK_DEFAULT = 12,
	-- 2026-12-09 brother A "things should be a lot more drowned ... some locations almost like an island": each place
	-- sits so only its top part is above the sea; the tall ones (hotel, water slides, ferris wheel, school, mall) stick
	-- out like islands. Under each place: a sunken street (SunkenTown.luau) with chests to dive for.

	-- Sunken street (SunkenTown.luau, drawn by SunkenTownView.client, chests by ChestService)
	SUNKEN_HOUSES = 4, -- drowned houses on the sea floor around each place
	SUNKEN_RING = { 24, 70 }, -- studs past the place's edge where they stand
	SUNKEN_KEEP_CLEAR = 30, -- studs kept clear around other places and the raft
	SUNKEN_COLORS = { Color3.fromRGB(240, 190, 120), Color3.fromRGB(130, 200, 210), Color3.fromRGB(245, 160, 150), Color3.fromRGB(190, 220, 150), Color3.fromRGB(250, 230, 160) },
	-- Sunken house looks (SunkenTownView.client; brother A 2026-12-12 "make buildings look less plain"). Each house is
	-- one Studio AI mesh (SpecialMesh FileMesh, stretched to the house's size from SunkenTown) picked by its spot, tinted
	-- a little by its SUNKEN_COLORS colour and darkened (it is under the sea). Gameplay walls stay simple invisible parts
	-- (door gap where the mesh's door/window is). Draw = studs from the camera the house mesh is drawn; Detail = studs
	-- the kelp and lamp post are drawn (both x LiteShare once LiteMode is on). Mesh = generated id, Size = its generated
	-- size; DoorX = door centre as a share of the width (+X), DoorY = { bottom, top } shares of the height; Raised = a
	-- house on stilts (open underneath, solid body from Raised x height up; no walls to swim into). Remove a kind to drop it.
	SUNKEN_HOUSE_LOOK = {
		Draw = 260,
		Detail = 90,
		LiteShare = 0.5,
		Every = 0.4, -- seconds between distance checks
		Tint = 0.3, -- how much of the house colour goes into the mesh colours
		Darken = 0.82, -- under the sea: a bit darker
		Kinds = {
			{ Mesh = "rbxassetid://109324980492066", Texture = "rbxassetid://129554535527355", Size = Vector3.new(15.17, 15, 13.24), DoorX = 0, DoorY = { 0, 0.62 } }, -- pastel bungalow
			{ Mesh = "rbxassetid://71071159605840", Texture = "rbxassetid://133466786837360", Size = Vector3.new(19.6, 14.02, 20), DoorX = 0, DoorY = { 0, 0 }, Raised = 0.33, Tall = 1.2 }, -- raised beach house on pilings
			{ Mesh = "rbxassetid://75994006328178", Texture = "rbxassetid://90461590342776", Size = Vector3.new(16.01, 14, 12.7), DoorX = 0, DoorY = { 0.3, 0.78 } }, -- corner shop: in through the broken shop window
			{ Mesh = "rbxassetid://118827313794802", Texture = "rbxassetid://132502195914679", Size = Vector3.new(13.97, 17, 13.1), DoorX = 0.23, DoorY = { 0, 0.45 } }, -- two-storey with a balcony
		} :: { { Mesh: string, Texture: string, Size: Vector3, DoorX: number, DoorY: { number }, Raised: number?, Tall: number? } },
		Kelp = { Mesh = "rbxassetid://123569473851684", Texture = "rbxassetid://103916131299326", Size = Vector3.new(3, 5.44, 2.81), Count = 3, Scale = { 1.2, 2 } },
		-- The tip of a broken roof floating at the surface over each place's first (lockbox) house: from the boat it
		-- shows where a house is down below. Size = generated size; Scale = drawn x this; Sink = studs under the sea line.
		Roof = { Mesh = "rbxassetid://93832565580284", Texture = "rbxassetid://137496504573332", Size = Vector3.new(3.83, 1.5, 3.39), Scale = 3, Sink = 1.2 },
	},

	-- Air underwater (AirService; brother A 2026-12-09: learn underwater games). Like Raft / Subnautica, kid-gentle.
	AIR_SECONDS = 40, -- full breath
	AIR_TANK_SECONDS = 30, -- each Air Tank (from Hank) adds this; up to AIR_TANK_MAX
	AIR_TANK_MAX = 2,
	AIR_DEEP = { { Depth = 15, Rate = 1.5 }, { Depth = 26, Rate = 2.2 }, { Depth = 34, Rate = 3.5 } }, -- head this deep: crush pressure drains air faster (use SalvageSub!)
	AIR_REFILL_SECONDS = 2, -- surface: full again this fast
	AIR_DROWN_DAMAGE = 10, -- per second with no air left
	AIR_TICK = 0.25,
	-- Diving (Dive.client + AirService; brother A 2026-12-11 "dive mechanism ... or a scuba suit? Both"). While you
	-- swim, hold Dive (PC Ctrl or C, controller L2, phone the round 🤿 button) to swim down; let go and you float up.
	DIVE = {
		Speed = 14, -- studs a second down while held
		FloatUp = 5, -- (old: float up when let go; now you hover, Config.SWIM)
		FloatFrom = 2.5, -- studs under the surface: above this you just swim as normal
		Keys = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.C }, -- C does nothing on land (no emotes of our own)
		Pad = Enum.KeyCode.ButtonL2, -- nothing on land (B grabs, L3 runs)
		ScubaDrain = 6, -- Scuba Gear: air goes this many times slower
		ScubaSwim = 1.3, -- Scuba Gear: swim this much faster under water
		LowAir = 0.25, -- share of air left: bubbles turn red and the "swim up" cue shows
	},
	-- Better swimming (Swim.client + SwimService, brother A 2026-12-11: "a better swimming type of mechanism ... easier
	-- to fight underwater ... still some type of animation"). 2026-12-13 water feel: no more hovering, you glide and float gently up (Dive.client, Accel..BobSpeed below). Up
	-- and down on buttons (PC Space / C or Ctrl, controller A / L2, phone ⬆ ⬇ shown only under water); a burst kick
	-- (PC Shift, controller L3, phone 💨) that is also the dodge: the server sets player attribute Dodging for
	-- DodgeSeconds. Hits aim up and down at the nearest enemy in front (Aim*). Air vents (tag AirVent) refill air.
	SWIM = {
		UpSpeed = 12, -- studs a second up while Up is held (under water)
		HoverRise = 5, -- studs a second up while hovering with low air (DIVE.LowAir): the old float-up speed, so the
		-- last quarter of air (10 s of 40) lifts a kid 50 studs, more than LOOK_WATER_DEPTH: nobody drowns by letting go
		HoverFrom = 3, -- studs under the surface: deeper than this you hover; above it Roblox's own surface swim
		KickKeys = { Enum.KeyCode.LeftShift }, -- PC: Shift is Run on land, so "go fast" both ways
		KickPad = Enum.KeyCode.ButtonL3, -- controller: click the move stick (Run on land). B dodges on land.
		KickSpeed = 46, -- studs a second at the start of the kick
		KickSeconds = 0.35, -- kick push time (also the i-frames below)
		KickCooldown = 1.2, -- seconds between kicks, the same as the land dodge roll (server checks KickCooldown - 0.15)
		DodgeSeconds = 0.35, -- server: player attribute Dodging = true this long after a kick
		AimRange = 18, -- studs: hits under water look for a target this far
		AimCone = 55, -- degrees each side of where the camera looks
		LungeSpeed = 34, -- studs a second: a swing under water pulls you toward the target
		LungeSeconds = 0.18,
		LungeStop = 5, -- studs: stop the lunge this close (inside every enemy's hit range)
		CameraMinZoom = 13, -- studs: the camera stays at least this far back under water (third person only)
		-- Water feel (boss 2026-12-13 "actually looking like in water without swimming completely freely"; research in
		-- docs/research/study-swimming.md). Dive.client owns the body in the water: momentum and drag, strokes in pushes,
		-- a gentle float back up, and at the top you sit IN the water (head and shoulders out) bobbing with the waves.
		SpeedShare = 0.68, -- swim speed = land WalkSpeed x this (slower than walking, like every swim game)
		Accel = 2.2, -- how fast you reach swim speed (bigger = snappier). Under 3: you glide into it
		Drag = 2, -- how fast you slow down when you let go (bigger = stops sooner). Low: you drift on a bit
		StrokePulse = 0.4, -- each stroke pushes: speed swings +-40% round the average, in time with the stroke
		StrokeSeconds = 1.25, -- one stroke (push + glide)
		EntrySink = 10, -- studs a second down at most when you drop into the water (a fall in only dips you a few studs)
		Buoyancy = 2.2, -- studs a second you float back up under water when not holding Dive (low air: HoverRise)
		PitchDeadzone = 0.25, -- under water, swimming forward follows the camera up/down past this much tilt
		SurfaceSink = 0.9, -- studs the body's middle sits under the water top: head and shoulders out
		SurfaceCamLift = 2.5, -- studs the camera's focus lifts while you swim at the top (the camera stays over the waves)
		CamAbove = 0.8, -- studs: at the top the camera never sits closer than this over the water (SwimLook.client)
		SurfaceSpring = 5, -- how hard the water holds you at that height
		BobHeight = 0.22, -- studs up and down with the waves at the top
		BobSpeed = 0.45, -- bobs a second (slow and calm, like the waves)
		-- Foam round anyone swimming at the top (all players near you, SwimLook.client): a soft ring that stays round
		-- the body, plus ripples that open out (WaterFx rings), more often when swimming: a little wake.
		FoamRate = 1.2, -- ripples a second treading water
		FoamRateMoving = 4, -- ripples a second swimming
		FoamRing = 4.2, -- studs across, the ring that stays round the body
		FoamDistance = 140, -- studs from the camera: players further away get no foam (phones)
		BubbleRate = 2.5, -- little bubbles from your mouth a second while under water
		-- Studio AI generate_animation (R15), docs/assets.md
		Anims = {
			Stroke = "97647385058904", -- breaststroke loop: moving under water
			Tread = "95417489154470", -- tread water loop: hovering
			Kick = "82069703154719", -- one dolphin-kick dash
			Jab = "83225812580934", -- underwater forward jab with the weapon
		},
		-- Air vents: bubble streams from burst pipes on the sea floor (story.md "Air vents"). Map parts tagged AirVent
		-- (docs/map.md) plus VentsPerRaft code-built pipes round each raft (VentRing studs out).
		VentsPerRaft = 4,
		VentRing = { 25, 90 },
		VentMinDepth = 8, -- studs under the surface at least, so a code-built pipe never pokes out of the water
		VentRadius = 5, -- studs from the bubble column (sideways) that count as "in the bubbles"
		VentRefill = 12, -- air seconds a second while in the bubbles
		VentTick = 0.25,
	},
	-- Climb out of the water (ClimbOut.client + SwimService "Climb"; boss phone test 2026-12-12: "once in the water you
	-- can't get out"). Swimming next to an edge (raft, boat, dock, rock, any floor) whose top is no higher than
	-- MaxHeight above the sea: Jump (Space / A / the jump button) pulls you up onto it with a short climb. On a phone,
	-- swimming into it for AutoSeconds does it too. An ⬆ sign shows on the edge when you can. The server checks the
	-- spot (distance, height, a real floor there, cooldown) before the client moves.
	CLIMB_OUT = {
		-- 2026-12-13 boss "fix water easier to get out": longer reach, deeper, quicker pull-up, auto-climb on every
		-- device, and the ⬆ sign is a big button you can tap / click. Was Reach 4.5, MaxHeight 7, MaxDepth 4,
		-- Seconds 0.55, AutoSeconds 0.3, AutoTouchOnly true.
		Reach = 7, -- studs in front of you the edge may be
		MaxHeight = 8, -- studs above the sea surface the top may be (a boat side, a dock, the raft deck)
		MaxDepth = 6, -- studs under the surface you may be (deeper: swim up first)
		Seconds = 0.45, -- how long the pull-up takes
		Inward = 1.6, -- studs past the edge you land
		AutoSeconds = 0.2, -- swimming into the edge this long climbs by itself
		AutoTouchOnly = false, -- false = swimming into the edge climbs on PC and controller too
		SignSize = 64, -- px: the ⬆ sign (tap or click it to climb)
		Cooldown = 0.8, -- server: seconds between climbs
		Anim = "2510192778", -- Rthro climb (MOVE.Anims.climb), played fast for the pull-up
	},

	-- Player safety net (PlayerSafetyService; boss phone test 2026-12-13: "outer space or keep falling make restrictions
	-- from going thru things"). Anyone who ends up under the sea floor, far up in the sky, or falling too long is put
	-- back on the last solid spot they stood on (else their raft), with no death and nothing lost. Checked on the
	-- server every Tick. Below = studs under the sand's bottom (SURFACE - LOOK_WATER_DEPTH - LOOK_SEABED_THICK).
	PLAYER_SAFETY = {
		Tick = 0.25,
		Below = 6, -- studs under the bottom of the sea-floor sand: nothing is down there, so you went through
		Above = 900, -- studs over the sea: flung into the sky
		FallSpeed = 110, -- studs a second down ...
		FallSeconds = 2.5, -- ... this long without landing: falling forever
		SafeEvery = 0.5, -- seconds between "this is a solid spot" notes
		SafeRay = 5, -- studs under your middle a floor must be to count as solid
		Cooldown = 2, -- seconds between two put-backs
		ExitCheck = 0.6, -- client (BoatExit in SwimLook.client): seconds after leaving a boat seat it keeps you out of the hull
		MaxExitSpeed = 75, -- client: studs a second you may fly after leaving a seat (a hull push cannot fling you away; the crash throw is ~67)
		FloorGap = 3.2, -- client: diving stops pushing down this close above the sea floor (no pushing into the sand)
	},

	-- Chests (ChestService; Sea of Thieves / Fisch style). Coins buy things from Hank (TRADER_ITEMS).
	CHEST_TIERS = {
		-- 2026-12-09 brother A "coins way less easy, high amounts for longer play, not hardcore": a dive of 4-5 crates
		-- buys a Supply Drop; a Medkit takes a few dives over a couple of days.
		Crate = { Coins = { 2, 4 }, Respawn = 600, Hold = 0, Gives = "Slingshot", Color = Color3.fromRGB(196, 140, 80), Glow = Color3.fromRGB(255, 220, 150), Title = "Crate" },
		-- LockPickChance: after the first find, an opening also gives a Lock Pick this often (BOAT_THEFT)
		Lockbox = { Coins = { 6, 9 }, Respawn = 900, Hold = 0, Gives = "FlareGun", LockPickChance = 0.2,Color = Color3.fromRGB(70, 140, 220), Glow = Color3.fromRGB(120, 200, 255), Title = "Lockbox" },
		Safe = { Coins = { 18, 26 }, Respawn = 1500, Hold = 0.3, Gives = "PipeBlaster", LockPickChance = 0.5,Color = Color3.fromRGB(240, 190, 40), Glow = Color3.fromRGB(255, 220, 80), Title = "Gold Safe" },
		-- Dive locker (brother A 2026-12-09 "find something in the water that helps you breathe a lot longer"): in a
		-- sunken house at the places a diver would keep gear (DIVE_LOCKER_PLACES). Gives Scuba Gear once (kept for
		-- good: air lasts DIVE.ScubaDrain times longer); after that a few coins like a lockbox.
		Locker = { Coins = { 6, 9 }, Respawn = 900, Hold = 0.3, Gives = "ScubaGear", Color = Color3.fromRGB(240, 120, 30), Glow = Color3.fromRGB(80, 240, 255), Title = "Dive Locker" },
	},
	DIVE_LOCKER_PLACES = { "Pier", "WaterPark" },
	-- Loose loot on the sea floor (SeaLootService; brother A 2026-12-10: "add more loose loot in underwater locations
	-- and increase everything in water, more scarce the further from raft, others only in certain locations").
	-- Rings round each raft: lots close by, fewer far out. Swim over a thing to pick it up. Places add their own.
	SEA_LOOT = {
		-- a/map-wide: a 4th ring out to 420 (the near places moved out to ~340-390), so the longer swims have finds too.
		Rings = { { Inner = 22, Outer = 70, Count = 14 }, { Inner = 70, Outer = 150, Count = 9 }, { Inner = 150, Outer = 260, Count = 5 }, { Inner = 260, Outer = 420, Count = 5 } },
		Items = {
			{ Item = "Plank", Weight = 5, Amount = { 2, 4 } },
			{ Item = "Plastic", Weight = 4, Amount = { 1, 3 } },
			{ Item = "Rope", Weight = 2, Amount = { 1, 2 } },
			{ Item = "Scrap", Weight = 2, Amount = { 1, 2 } },
			{ Item = "Coins", Weight = 1, Amount = { 1, 2 } },
		},
		-- Only at the drowned places: better finds (this many per place, near its centre).
		PlaceCount = 5,
		PlaceItems = {
			{ Item = "Scrap", Weight = 4, Amount = { 2, 3 } },
			{ Item = "Coins", Weight = 3, Amount = { 3, 6 } },
			{ Item = "Rope", Weight = 2, Amount = { 2, 3 } },
			{ Item = "AirTank", Weight = 1, Amount = { 1, 1 } },
		},
		Respawn = 150, -- seconds before a picked spot has something again
		PickupDistance = 6,
		-- Floating on top (brother A 2026-12-11: "it can float basically showing what kind of location is below like a
		-- lot of food usually big popular restaurant, a lot of ammo mean popular ammunition store"): over each drowned
		-- place a little cluster of things bobbing on the surface tells you what's under there; more of them = a
		-- bigger place. Swim or boat into one to grab it. Our own versions of his examples: food cans over the food
		-- court / store / snack shacks, metal parts (Scrap, what weapons are made of; the game has no ammo) over the
		-- bus garage and fire station, planks over the houses, coconuts over the hotel gardens. Count = how many
		-- float there (kept low for phones).
		FloatPickup = 7, -- studs: close enough to grab a floating thing (on the surface or from a boat)
		Float = {
			Mall = { Count = 7, Items = { { Item = "FoodCan", Weight = 4, Amount = { 1, 1 } }, { Item = "Coins", Weight = 1, Amount = { 2, 3 } } } },
			SuperMart = { Count = 6, Items = { { Item = "FoodCan", Weight = 4, Amount = { 1, 1 } }, { Item = "Plastic", Weight = 2, Amount = { 1, 2 } } } },
			Pier = { Count = 4, Items = { { Item = "FoodCan", Weight = 3, Amount = { 1, 1 } }, { Item = "Rope", Weight = 1, Amount = { 1, 1 } } } },
			GasStation = { Count = 3, Items = { { Item = "FoodCan", Weight = 2, Amount = { 1, 1 } }, { Item = "Plastic", Weight = 2, Amount = { 1, 2 } } } },
			WaterPark = { Count = 3, Items = { { Item = "Plastic", Weight = 3, Amount = { 1, 2 } }, { Item = "FoodCan", Weight = 1, Amount = { 1, 1 } } } },
			PalmettoCourts = { Count = 4, Items = { { Item = "FoodCan", Weight = 2, Amount = { 1, 1 } }, { Item = "Plank", Weight = 2, Amount = { 2, 3 } } } },
			Suburbs = { Count = 4, Items = { { Item = "Plank", Weight = 3, Amount = { 2, 3 } }, { Item = "FoodCan", Weight = 1, Amount = { 1, 1 } } } },
			BusYard = { Count = 5, Items = { { Item = "Scrap", Weight = 4, Amount = { 1, 2 } }, { Item = "Rope", Weight = 1, Amount = { 1, 1 } } } },
			FireStation = { Count = 4, Items = { { Item = "Scrap", Weight = 2, Amount = { 1, 2 } }, { Item = "Rope", Weight = 2, Amount = { 1, 2 } } } },
			Gardens = { Count = 4, Items = { { Item = "Coconut", Weight = 3, Amount = { 1, 1 } }, { Item = "Plank", Weight = 1, Amount = { 2, 2 } } } },
			School = { Count = 3, Items = { { Item = "Plastic", Weight = 3, Amount = { 1, 2 } }, { Item = "Plank", Weight = 1, Amount = { 2, 2 } } } },
			Clinic = { Count = 3, Items = { { Item = "Plastic", Weight = 3, Amount = { 1, 2 } }, { Item = "Rope", Weight = 1, Amount = { 1, 1 } } } },
		},
	},
	CHEST_SHARE_DISTANCE = 60, -- crewmates this close get the same coins
	CHEST_PROMPT_DISTANCE = 12,
	CHEST_LID_SECONDS = 0.55, -- the lid swings open this long (ChestOpen.client), then a sparkle burst; the server lid follows
	CHEST_FLOOR_CRATES = 2, -- crates lying on the sea floor near each place (plus one in every sunken house)

	-- Hank's shop (CampService "Trade"). 2026-12-09 brother A: "no changing shelf, always the same things: either in
	-- bulk (helicopter drop) or rare, like the medkit to revive in 100 Days at Sea". Three cards, always the same.
	--   SupplyDrop: a helicopter flies over your raft and drops a crate (a loose thing: carry it, open it = materials
	--     into the crew store). Medkit: when you would fall (health under MEDKIT_SAVE_AT), it picks you right back up.
	-- 2026-12-10 brother A: "shops shouldn't be from missing NPCs ... shops should have way more and better UI based on
	-- story theme". The shop is now Captain Lou's swap boat (TraderService, story.md "Captain Lou"), moored near each
	-- raft. Three tabs (Tab), up to 5 cards each, no scrolling.
	TRADER_ITEMS = {
		-- 2026-12-12 (brother A: "the items in it, I want them changed or upgraded"): bigger bundles, cheaper
		-- lights and life-savers (darker nights make light matter), each card shows the item's own picture (Icons).
		-- Old -> new: Planks 10/6 -> 12/6, Plastic 6/8 same, Scrap 4/10 -> 5/10, Rope 3/8 same, Floors 2/10 -> 3/12,
		-- Torches 2/10 -> 3/10, Lantern 25 -> 20, Air Tank 40 -> 30, Medkit 70 -> 50. No Robux items.
		{ Item = "Plank", Amount = 12, Price = 6, Icon = "🌲", Label = "Planks", Tab = "Build" },
		{ Item = "Plastic", Amount = 6, Price = 8, Icon = "🧴", Label = "Plastic", Tab = "Build" },
		{ Item = "Scrap", Amount = 5, Price = 10, Icon = "⚙️", Label = "Scrap", Tab = "Build" },
		{ Item = "Rope", Amount = 3, Price = 8, Icon = "🧶", Label = "Rope", Tab = "Build" },
		{ Item = "Floor", Amount = 3, Price = 12, Icon = "🟫", Label = "Floors", Tab = "Build" },
		{ Item = "Lantern", Amount = 1, Price = 20, Icon = "🏮", Label = "Lantern", Tab = "Gear" },
		-- Boss 2026-12-14 (a/real-tools): "certain guns and weapons" only from the trader who comes every day.
		{ Item = "HarpoonGun", Amount = 1, Price = 60, Icon = "🔱", Label = "Harpoon", Tab = "Gear", Max = 1 },
		{ Item = "NailGun", Amount = 1, Price = 35, Icon = "📌", Label = "Nail Gun", Tab = "Gear", Max = 1 },
		{ Item = "BarnacleArmor", Amount = 1, Price = 90, Icon = "🐚", Label = "Armor", Tab = "Gear", Max = 1 },
		-- The gun counter at Sunny Bay Outdoors (a/guns-2, boss 2026-12-14; GunShopService). Shop = which counter sells it.
		{ Item = "Pistol", Amount = 1, Price = 50, Icon = "🔫", Label = "Pistol", Tab = "Guns", Max = 1, Shop = "GunShop" },
		{ Item = "PumpShotgun", Amount = 1, Price = 110, Icon = "🧨", Label = "Shotgun", Tab = "Guns", Max = 1, Shop = "GunShop" },
		{ Item = "ScopedRifle", Amount = 1, Price = 180, Icon = "🎯", Label = "Rifle", Tab = "Guns", Max = 1, Shop = "GunShop" },
		{ Item = "Scrap", Amount = 5, Price = 10, Icon = "⚙️", Label = "Ammo", Tab = "Guns", Shop = "GunShop" },
		{ Item = "SupplyDrop", Amount = 1, Price = 15, Icon = "🚁", Label = "Air Drop", Tab = "Survive" },
		{ Item = "AirTank", Amount = 1, Price = 30, Icon = "💨", Label = "Air Tank", Tab = "Survive" },
		{ Item = "ScubaGear", Amount = 1, Price = 120, Icon = "🤿", Label = "Scuba Gear", Tab = "Survive", Max = 1 },
		{ Item = "Medkit", Amount = 1, Price = 50, Icon = "💊", Label = "Medkit", Tab = "Survive" },
		-- Gull Training (brother A 2026-12-10: "your bird can catch fish, upgrading changes rarity"): each level makes
		-- the fish your gull dives for rarer (PET_FISH). Needs a gull; at most Max.
		{ Item = "GullTraining", Amount = 1, Price = 30, Icon = "🐟", Label = "Gull Training", Tab = "Survive", Max = 3 },
	},
	TRADER_TABS = { { Name = "Build", Icon = "🌲" }, { Name = "Gear", Icon = "🔱" }, { Name = "Survive", Icon = "❤️" },
		{ Name = "Guns", Icon = "🔫", Shop = "GunShop" } }, -- a tab with Shop only shows at that counter
	-- Sunny Bay Outdoors (a/guns-2, boss 2026-12-14; GunShopService): the town's hunting / fishing / camping store on
	-- Coastal Highway east of the gas station (docs/map.md §9). Built by code per crew town at Bearing / Distance
	-- (Distance x MAP_SPREAD in code, like CITY_GRID.ExtraClear). Raised sales floor FloorY above the sea; walk up the
	-- loading ramp to the gun counter at the back (prompt "Guns", within Distance studs).
	GUN_SHOP = { Enabled = true, Title = "Sunny Bay Outdoors", Bearing = 40, Distance = 260, Radius = 45, FloorY = 4,
		BuyDistance = 14 },
	-- Captain Lou's boat: this far from the raft core (studs, flat), on the raft's -Z side.
	TRADER_BOAT_OFFSET = Vector3.new(-18, 0, -62),
	TRADER_LOOK_LENGTH = 26, -- the Studio AI shrimp boat (TraderService) is scaled to this many studs bow to stern
	-- Captain Lou says hello (TraderLife.client; looks only, row 20 B part). Come within HelloRange of his boat: the
	-- boat toots once (AUDIO_SFX.Horn) and Lou waves; while you stay within TurnRange he turns to face you.
	TRADER_LIFE = {
		HelloRange = 45, -- studs from Lou: he notices you
		HornAgain = 0.2, -- after the first hello of the run: chance the horn toots again (he still waves; a/npc-voices)
		LeaveRange = 60, -- studs: you have left (next time you come back he says hello again)
		Cooldown = 90, -- seconds before the same boat says hello to you again
		TurnRange = 35, -- studs: Lou turns to face you
		TurnSpeed = 4, -- how fast he turns (higher = snappier)
		WaveAnim = "rbxassetid://507770239", -- Roblox's own R15 wave
	},
	-- Was also named SUPPLY_DROP, the same name as the sea drop's settings further down, so the later table replaced
	-- this one and opening a bought crate read the wrong table (found by reading, cloud Claude 2026-12-11).
	SUPPLY_CRATE = { Plank = 20, Plastic = 8, Scrap = 6, Rope = 2 }, -- what one crate holds (into the crew store)
	-- Boss 2026-12-11: "airdrops should be throwable and short scene of drop off". Buying one now puts an Air Drop in
	-- your bag; throw it from the bag (flare lands Throw studs in front of you), the helicopter drops the crate there
	-- and the thrower sees a short scene (Cutscenes "AirDrop"; Scene = false turns it off). Numbers: cloud Claude's pick.
	AIR_DROP = { Throw = 22, FlareSeconds = 0.8, Cooldown = 3, Scene = true, SceneDelay = 2.5 },
	SUPPLY_DROP_FLY_SECONDS = 9, -- the helicopter crosses the raft in this time
	MEDKIT_SAVE_AT = 8, -- health: below this a Medkit is used and you are back up
	MEDKIT_HEAL_TO = 70,
	MEDKIT_MAX = 3,
	TRADER_DISTANCE = 18, -- studs from Captain Lou to buy
	-- Lou comes and goes (brother A 2026-12-12: "he should not be here all the time ... coming and going depending on
	-- days"). By ServerDay: in port Here days, then off trading Away days (day 1-2 here, 3 away, 4-5 here, 6 away...).
	-- He sails out / in at dawn (SailSeconds over SailDistance studs). While away a buoy at his mooring shows ⛵ and one
	-- ☀️ per sunrise until he's back.
	TRADER_VISIT = { Here = 2, Away = 1, SailSeconds = 12, SailDistance = 260 },
	PLACE_WRECK_FALLEN = 0.14, -- chance a small prop (lamp, sign, chair, railing) is knocked over
	PLACE_WRECK_GONE = 0.06, -- ...or washed away
	PLACE_WRECK_LEAN = 0.2, -- ...or leans a bit
	PLACE_WRECK_SMALL = 9, -- studs: a part is a "small prop" when its biggest side is under this
	PLACE_WRECK_MUD_HEIGHT = 3, -- studs above the sea: parts lower than this get the mud line
	PLACE_WRECK_MUD = Color3.fromRGB(92, 84, 62), -- mud / algae tint below the line
	PLACE_WRECK_MUD_MIX = 0.38,
	PLACE_WRECK_FADE = 0.12, -- every plain part fades this much toward sun-bleached grey (a year in the sun and salt)
	PLACE_WRECK_FADE_TO = Color3.fromRGB(170, 162, 146),
	-- Building detail kit (BuildingDress.client + BuildingDressKit; brother A 2026-12-12 "can we make buildings look
	-- less plain"): every above-water building near the camera gets window frames (some boarded, some dark and broken),
	-- window awnings, a door frame when the ground floor is above the sea, roof trim, a dark waterline + lighter flood
	-- mark, moss/rust near the water, roof clutter (AC, water tank, dish, antenna, solar, laundry, tarp) and now and
	-- then a tire, driftwood or a laundry line between two buildings. Display only, client only, nothing collides or
	-- can be hit; same look for everyone (seed = building position). A building is found by name (Names -> Style),
	-- by the place's Loot list, by being a big box part, or by tag "Building" (attribute Style = House / Shop / Motel /
	-- Tall / Shack) that other code can add. Range = studs from the camera to the building's box; LiteMode halves
	-- Range, PerBuilding and Total. Meshes: Studio AI (docs/assets.md "Building detail kit"); Size = drawn size.
	BUILDING_DRESS = {
		Enabled = true,
		Range = 180,
		Hysteresis = 25, -- undressed only past Range + this (no flicker at the edge)
		Every = 0.3, -- seconds between checks
		NewPerCheck = 1, -- buildings dressed per check (spreads the work over frames)
		PerBuilding = 40, -- most pieces on one building
		Total = 260, -- most pieces drawn at once
		MeshTotal = 60, -- most Studio AI mesh pieces (~2-3k triangles each) drawn at once; over it a window is plain wall
		BreakInClear = 9, -- studs above the water / ground floor kept bare on break-in buildings (their hole and shake)
		MinSize = 8, -- studs: a building's box must be at least this wide (X and Z) and this tall above the sea
		FloorHeight = 9, -- studs per storey (window rows)
		WindowSpacing = 8, -- studs between window columns
		Window = Vector3.new(3, 4, 0.35), -- window frame size
		WindowOdds = { Window = 0.5, Boarded = 0.2, Broken = 0.15 }, -- the rest: plain wall
		LitPerBuilding = 2, -- warm windows (dark by day) per building
		LitBuildings = 4, -- at night: nearest buildings with warm windows
		LitLights = 3, -- at night: nearest warm windows that also get a PointLight
		LitColor = Color3.fromRGB(255, 170, 80),
		Night = { From = 18.3, To = 6 }, -- ClockTime (same as SCENERY_NIGHT_START / END)
		FloodMark = { 3.5, 6 }, -- studs above the sea where the water stood longest (lighter salt line)
		PromptClear = 7, -- studs kept clear around a ProximityPrompt / loot spot
		AwningColors = { Color3.fromRGB(60, 190, 180), Color3.fromRGB(255, 120, 100), Color3.fromRGB(255, 200, 70), Color3.fromRGB(90, 150, 230) },
		TrimColor = Color3.fromRGB(245, 240, 228),
		LaundryChance = 0.3, -- chance a building strings a line to a close neighbour (5-22 studs away)
		LaundryMax = 3, -- lines drawn at once
		HangChance = 0.5, -- chance of one tire / driftwood / tarp on a building
		WallVariants = true, -- big plain walls get the Studio AI materials (not on break-in buildings; off in LiteMode)
		WallLighten = 0.1, -- the materials are near-white (they keep the wall's colour); lift it this much toward white
		Variants = { House = "BD_WhiteSiding", Shack = "BD_WhiteSiding", Shop = "BD_WhiteStucco", Motel = "BD_WhiteStucco", Tall = "BD_WhiteStucco" },
		Meshes = {
			-- Blender kit (2026-12-12, Bld_*.fbx + Bld_Kit.png, assets.md): AC, Tank, Dish, Boarded, Laundry. Window, Tire and
			-- Driftwood keep the Studio AI meshes (the Blender ones are shaped / turned differently from how the kit places them).
			AC = { Mesh = "rbxassetid://89818971494129", Texture = "rbxassetid://137487116627785", Native = Vector3.new(3.8, 3.29, 4.616), Size = Vector3.new(4.2, 3.6, 5.0) },
			Tank = { Mesh = "rbxassetid://139030633662881", Texture = "rbxassetid://137487116627785", Native = Vector3.new(4.2, 9.45, 4.5), Size = Vector3.new(4.8, 10.6, 5.0) }, -- a tank on legs
			Dish = { Mesh = "rbxassetid://129011925065377", Texture = "rbxassetid://137487116627785", Native = Vector3.new(3.4, 3.907, 2.612), Size = Vector3.new(3.6, 4.2, 2.8) },
			Window = { Mesh = "rbxassetid://92862473066237", Texture = "rbxassetid://86291505322058", Native = Vector3.new(1.146, 1.49, 0.6), Size = Vector3.new(4.0, 5.2, 0.45) },
			Boarded = { Mesh = "rbxassetid://122025166678198", Texture = "rbxassetid://137487116627785", Native = Vector3.new(5.82, 6.175, 1), Size = Vector3.new(4.2, 4.8, 0.55) },
			Laundry = { Mesh = "rbxassetid://78185615585018", Texture = "rbxassetid://137487116627785", Native = Vector3.new(10.35, 6.4, 2), Size = Vector3.new(6.8, 4.4, 1.1) },
			Tire = { Mesh = "rbxassetid://108120585507151", Texture = "rbxassetid://134085757070164", Native = Vector3.new(2.967, 3, 1.09), Size = Vector3.new(3.2, 3.2, 1.2) },
			Driftwood = { Mesh = "rbxassetid://117823316248609", Texture = "rbxassetid://96446593027693", Native = Vector3.new(1.632, 1.5, 1.093), Size = Vector3.new(1.9, 6.0, 1.6) }, -- an upright stump mesh: laid on its side
		} :: { [string]: { Mesh: string, Texture: string, Native: Vector3, Size: Vector3 } },
		-- Real PBR looks of the Blender kit meshes (toy-look step 5, surfpbr.py BldKit, pbr-misc/v3): the same meshes
		-- re-UV'd, one shared map set (Shared.Looks.BldKit). The server loads them into ReplicatedStorage.DressPbr;
		-- the client clones those (else the SpecialMesh + Texture above). Set a kind to 0 for the old look.
		Pbr = { AC = 133043457286670, Tank = 97978726388009, Dish = 96320887904023, Boarded = 93527830552319, Laundry = 105016261316799 } :: { [string]: number },
		-- Name words -> style (first match wins; checked case-insensitive). Skip = not a building.
		Skip = { "WaterTower", "Lookout", "Truck", "Ambulance", "Bus", "Car", "Boat", "Sign", "Fence", "Tree", "Palm", "Pump", "Slide", "Wheel", "Lifeguard", "Canopy", "Dock", "Deck", "Bridge", "Crane", "Ramp", "Stair" },
		Names = {
			{ "Motel", "Motel" }, { "Hotel", "Motel" }, { "Apartment", "Motel" }, { "Courts", "Motel" }, { "TopFloor", "Motel" }, { "Quarters", "Motel" },
			{ "School", "Tall" }, { "Classroom", "Tall" }, { "Clinic", "Tall" }, { "Tower", "Tall" }, { "Building", "Tall" }, { "Mall", "Tall" }, { "DeptStore", "Tall" }, { "Gym", "Tall" }, { "Church", "Tall" },
			{ "Shop", "Shop" }, { "Store", "Shop" }, { "Mart", "Shop" }, { "Market", "Shop" }, { "Pharmacy", "Shop" }, { "Office", "Shop" }, { "Station", "Shop" }, { "Firehouse", "Shop" }, { "FoodCourt", "Shop" }, { "Aisles", "Shop" }, { "IceHouse", "Shop" }, { "Control", "Shop" },
			{ "Shack", "Shack" }, { "Shed", "Shack" }, { "Booth", "Shack" }, { "Garage", "Shack" }, { "Greenhouse", "Shack" }, { "Hut", "Shack" },
			{ "House", "House" }, { "Home", "House" }, { "Roof", "House" },
		} :: { { string } },
	},
	PLACE_DEBRIS_COUNT = 12, -- floating junk around each place (planks, barrels, tyres, coolers, roof sheets)
	PLACE_DEBRIS_BOB = 0.25, -- studs up and down
	PLACE_DEBRIS_RANGE = 650, -- studs: only junk this close to the camera bobs (phones)
	-- Where the MISSING board floats at the start (PlaceService): the near side of the gas station (Bearing 0, 200).
	-- The wake-up on the raft played on the real body, so crewmates see it (Studio AI animations, 2026-12-10):
	-- Lie = lying flat on the back, Rise = sits up, looks at the hands and around, stands up (WakeBlink.client).
	WAKE_ANIMS = { Lie = "rbxassetid://96957259319325", Rise = "rbxassetid://88305631841349" },
	-- Map spread (brother A 2026-12-10: "map should be a bit larger since it's more people"): every ACT1_PLACES
	-- Distance below, the PLACE_RINGS limits and MISSING_KNOWN_DISTANCE are multiplied by this once, at the end of
	-- this file, so all code sees the same spread-out town. 1 = the old size. Buildings keep their size.
	MAP_SPREAD = 1.65,
	-- Wider world (a/map-wide, brother A 2026-12-11: "increase the size of a map ... without everything being so
	-- cluttered"). Extra is multiplied into MAP_SPREAD at the end of this file (1.35 x 1.25 = 1.69): every place sits a
	-- quarter further from the town middle, so no two main places are closer than ~300 studs. The open sea past the
	-- farthest place (SEA_MARGIN) grew from 350 to 800, so the sailable world is ~1.5x as wide as before (room for new
	-- main places out there). Danger numbers that follow place distance (CAMP.Rescue.StageFar, HOLDOUTS.StageFar) are
	-- multiplied by Extra too, so a place is exactly as hard as before.
	MAP_WIDE = { Extra = 1.85 }, -- expanded world: spreads places and bosses far apart across the bay
	-- Far places drawn light (PlaceLod.client, a/map-wide). Each place your client draws (one Model per place in these
	-- workspace folders) is checked every Every s against the camera (flat studs from the place's edge):
	--   closer than Detail  = everything,
	--   Detail .. Hide      = only the big parts (biggest side >= SmallPart): the shape you see from afar stays,
	--                         props, signs, floating junk and small lights are packed away,
	--   past Hide           = the whole place is packed away (the compass and map still show it).
	-- Hysteresis studs stop flicker at a border; LiteMode (slow phones) multiplies both distances by LiteShare.
	-- At most MaxSwaps places change per check (nearest first), so a jump never costs one big frame.
	PLACE_LOD = {
		Enabled = true,
		Every = 0.5,
		SmallPart = 8,
		Hysteresis = 40,
		LiteShare = 0.65,
		MaxSwaps = 4,
		ZoomMax = 4, -- binoculars (narrow field of view) stretch both distances by up to this much
		Folders = {
			TownView = { Detail = 650, Hide = 1900 }, -- the town's places (PlacesView): far places still show from the town middle
			SunkenTownView = { Detail = 200, Hide = 420 }, -- drowned houses on the sea floor: only seen up close, under water
			OuterRing = { Detail = 650, Hide = 2600 }, -- the outer-ring places (OuterRingService): tall shapes stay on the skyline from home
			CityView = { Detail = 420, Hide = 1050 }, -- the street grid between places (CityView.client, CITY_GRID): one Model per block
		} :: { [string]: { Detail: number, Hide: number } },
	},
	-- Mini map (Minimap.client, brother A 2026-12-11 "a mini map available to find", then "mini map goes far top
	-- right"): round, in the top-right corner, turns with your view. Its width = screen height x Size, kept between
	-- MinPx and MaxPx (HudLayout and RunGoals line up under / beside it with the same rule: Config.MinimapPx).
	-- IconSize = share of the map; Range = studs from you to the rim (further sits on the rim). Tap it or M: the big map.
	-- Boss 2026-12-11: "pin is over map, map can be higher too". Top was 8 (under Roblox's top bar); -40 lifts the map,
	-- and everything lined up under it, into the empty space beside the top bar. The phone's pin button now sits
	-- left of the map (Ping.client), PinGap px away. Both numbers are cloud Claude's pick, NOT TESTED on a phone.
	-- a/map-wide: Range 500 -> 620, BigRange 1200 -> 2000 (the town is MAP_WIDE.Extra wider; the big map shows it all).
	MINIMAP = { Enabled = true, Right = 14, Top = -40, PinGap = 10, Size = 0.2, MinPx = 110, MaxPx = 170, IconSize = 0.17, Range = 620,
		BigSize = 0.82, BigIconSize = 0.065, BigRange = 2000, Every = 0.05, Slow = 0.25, HomeHide = 30,
		ShapeNear = 1.6, -- the mini map draws place outlines only within Range x ShapeNear of you
		-- Name tags that would overlap on the map (a/fixes-1: Pier and Seashell Apartments sit side by side): moved by
		-- this many icon sizes from the usual spot under the icon (X right, Y down). Apartments' name goes above it.
		NameNudge = { PalmettoCourts = Vector2.new(0, -1.65), Pier = Vector2.new(0.6, 0) } },
	-- The city drawn on both maps (MapDraw, brother A 2026-12-12: "a little structure of whatever city is right there ...
	-- roads on it, but not that much"; "undiscovered shows up from the icon, and you going there shows ... because you
	-- seen it"). Studs map straight to the map (no squeeze). Faint roads (drawn RoadStuds wide), pastel building
	-- footprints, the town as lighter shallow water, and every place's own outline (grey until the crew has been there).
	-- Districts = friendly beach-town names, big map only (Bearing / Distance like ACT1_PLACES, x MAP_SPREAD in code).
	MAP_DRAW = {
		Margin = 60, -- studs past the farthest town place on the big map
		FarPlaceRoom = 60, -- studs round a far place's centre kept on the big map
		MinStuds = 6, -- nothing drawn thinner than this
		RoadStuds = 16,
		Road = Color3.fromRGB(235, 245, 250),
		Causeway = Color3.fromRGB(255, 236, 190),
		RoadTransparency = 0.45,
		BuildingTransparency = 0.1,
		BuildingScale = 1.8, -- buildings drawn bigger than real: a phone map needs them to show
		Block = Color3.fromRGB(245, 232, 200), -- the faint sandy lot in each street-grid square
		BlockTransparency = 0.78,
		BlockInset = 14, -- studs from the road edge
		Shallow = Color3.fromRGB(150, 220, 235),
		ShallowTransparency = 0.55,
		-- a/map-shapes-2 (boss 2026-12-13: "map locations like the shape of the biome/location, already in grey on map
		-- until finding it"; spotted rings turned down: "no something more like what i asked for"): every place is ONE
		-- clean silhouette, the merged top-down outline of its big parts (floors, decks, roofs, walls; small props
		-- dropped), on both maps from the start. Not found (spotted or not) = flat grey; found = its own colour, icon and
		-- name. Both with the same even dark edge. Grey means "not found yet", never locked. Worked out once per redraw.
		ShapeMinArea = 150, -- studs² from above: a part smaller than this is a prop, not the outline
		ShapeMinShare = 0.015, -- ... and so is one under this share of the place's biggest part
		ShapeMaxParts = 80, -- the biggest this many parts make the outline
		ShapeCells = 30, -- the outline is worked out on a grid this many cells across the place (big map)
		ShapeCellsMini = 20, -- ... on the mini map
		ShapeClose = 1, -- cells: gaps this small between parts are filled (one piece, not crumbs)
		ShapeScale = 1.6, -- a place's shape is drawn this much bigger than real (it would hide under its icon; 2.2 overlapped)
		ShapeMinReach = 120, -- a small place's shape is blown up to at least this many studs round its centre (phones)
		FoundIconScale = 0.75, -- on the big map a found place's icon shrinks and stands on top of its shape like a pin
		ShapeDefaultRadius = 60,
		Unknown = Color3.fromRGB(150, 160, 174), -- not found yet: the grey silhouette
		Edge = Color3.fromRGB(38, 52, 72), -- the even dark edge round every silhouette
		EdgeCells = 1, -- edge width, in outline cells
		-- found: each place's own colour (bright, art-style.md); a place not listed takes its biggest parts' colour
		PlaceColors = {
			GasStation = Color3.fromRGB(255, 120, 70),
			WaterPark = Color3.fromRGB(70, 215, 235),
			MiniGolf = Color3.fromRGB(110, 210, 90),
			Pier = Color3.fromRGB(225, 175, 115),
			Suburbs = Color3.fromRGB(245, 150, 110),
			PalmettoCourts = Color3.fromRGB(255, 150, 170),
			BusYard = Color3.fromRGB(255, 205, 40),
			Mall = Color3.fromRGB(120, 175, 255),
			School = Color3.fromRGB(235, 120, 85),
			Gardens = Color3.fromRGB(150, 225, 110),
			FireStation = Color3.fromRGB(235, 60, 60),
			Clinic = Color3.fromRGB(160, 235, 215),
			SuperMart = Color3.fromRGB(70, 200, 160),
			DeepwellRig = Color3.fromRGB(255, 185, 50),
			Causeway = Color3.fromRGB(235, 225, 200),
			ShrimpDocks = Color3.fromRGB(110, 160, 230),
			SnowBiome = Color3.fromRGB(180, 236, 255),
		} :: { [string]: Color3 },
		LotColor = Color3.fromRGB(240, 220, 170),
		DistrictSize = 0.035, -- share of the big map's height
		DistrictTransparency = 0.35,
		Districts = {
			{ Name = "Old Town", Bearing = 8, Distance = 640 },
			{ Name = "Palm Heights", Bearing = 322, Distance = 600 },
			{ Name = "Marina", Bearing = 82, Distance = 520 },
			{ Name = "Boardwalk", Bearing = 125, Distance = 250 },
			{ Name = "Canal Row", Bearing = 188, Distance = 420 },
			{ Name = "Sunset Beach", Bearing = 262, Distance = 360 },
		} :: { { Name: string, Bearing: number, Distance: number } },
	},
	MISSING_BOARD_FIND = { Bearing = 12, Distance = 120 },
	-- Landmarks to explore (ExploreService, brother A 2026-12-10): tall, climbable, a view and a dated note at the top.
	-- Bearing/Distance like ACT1_PLACES (Distance x MAP_SPREAD), picked in empty gaps of the town plan (docs/map.md §9).
	LANDMARK_BASE_Y = 0, -- the sea line (places are built with Y 0 = the sea line)
	LANDMARKS = {
		-- a/map-wide: WaterTower 335/340 -> 343/410 and Church 25/330 -> 23/380, so each stands ~300 studs from the
		-- nearest place in the wider town (they were 250-290 from Palm Street / the gas station).
		WaterTower = { Bearing = 343, Distance = 410, Height = 44, Spots = 3,
			Note = "TOWN WATER LOG · MARCH 14 · 2:14 PM. The ground shook. Tank cracked. Deepwell trucks came for our spare pumps and drove them EAST. Why east?" },
		Lighthouse = { Bearing = 225, Distance = 300, Height = 46, StepRise = 1.1, StepTurn = 0.32, BeamSpeed = 0.9,
			Note = "KEEPER'S LOG · MARCH 14. Fun Day at the pier, the whole town there. 2:14 pm the sea shook. By night the water was at my door. Deepwell's boats sailed east with no lights on." },
		Church = { Bearing = 23, Distance = 380, Height = 34,
			Note = "WE RANG THIS BELL FOR 3 DAYS. No boats came. The radio says: we are dry, sail east. We're going. — Pastor Ray & 12 others" },
	},
	-- The outer ring (OuterRingService, a/map-wide part 2; brother A 2026-12-11: "adding also more main locations too
	-- without everything being so cluttered"; docs/map.md §9, story.md "The outer ring"). Four places out in the open-sea
	-- ring past the far places, each something a Gulf beach town has, where it would be: the drive-in on the highway north
	-- of town, the radio station's mast on the hill, the Coast Guard station on the Gulf point, the little airstrip on the
	-- flat land west. Built by code (no shared-place model), one per crew town. Distance is multiplied by MAP_SPREAD at the
	-- end of this file like ACT1_PLACES (1100-1250 -> ~1860-2110 studs). Radius = in-play studs (discovery, compass).
	-- Each has 2-3 chests (CHEST_TIERS) and one thing to do. ThingCooldown = s between two shows at one place.
	OUTER_RING = {
		Enabled = true,
		ThingCooldown = 25,
		ShowSeconds = 14, -- drive-in slides / radio tape / banner flight length
		FxRange = 900, -- studs from the camera: closer outer places turn their beacons / blink / spin (OuterRing.client)
		Places = {
			{ Name = "DriveIn", Title = "Starlite Drive-In", Icon = "🎬", Bearing = 344, Distance = 1250, Radius = 70, Outer = true },
			{ Name = "RadioStation", Title = "WAVE 98.1 Radio", Icon = "📻", Bearing = 34, Distance = 1250, Radius = 60, Outer = true },
			{ Name = "CoastGuard", Title = "Pelican Point Coast Guard", Icon = "🛟", Bearing = 140, Distance = 1100, Radius = 65, Outer = true },
			{ Name = "Airstrip", Title = "Sunny Bay Airstrip", Icon = "✈️", Bearing = 274, Distance = 1200, Radius = 70, Outer = true },
			{ Name = "SnowBiome", Title = "Christmas", Icon = "🎄", Bearing = 12, Distance = 1220, Radius = 210, Outer = true },
		} :: { any },
		-- what each place's screen / tape / banner says (story.md "The outer ring"); a few big words each
		DriveInSlides = {
			"🎬 FREE MOVIE NIGHT\nDEEPWELL FUN DAY",
			"⚠️ EMERGENCY ALERT\nMARCH 14 · 2:20 PM",
			"🌊 FLOOD! GO UP HIGH",
			"🏙️ DEEPWELL HOMES\nLIFE BEHIND THE WALL",
		},
		RadioLines = {
			"📻 \"WAVE 98.1. March 14, 2:30 pm.\"",
			"📻 \"Deepwell says: don't say flood.\"",
			"📻 \"I'm saying it. FLOOD. Go up high!\"",
		},
		Banner = "DEEPWELL FUN DAY · MARCH 14",
		CoastGuardTier = "Safe", -- the chest under the lifeboat once you lower it
	},
	-- Christmas Snow Biome & Frostbite Santa Boss (SantaBossService + SantaBoss.client; CineOrigins "OriginSanta")
	SANTA_BOSS = {
		Enabled = true,
		Place = "SnowBiome",
		BossId = "Santa",
		BossName = "Frostbite Santa",
		ModelAssetId = 137507447932633,
		CozyModelAssetId = 128186969275294,
		Scale = 2.2,
		PbrScale = 1.15, -- CreateMeshPartAsync mesh is already 18.19 studs tall (~20.9 studs at 1.15 vs 40 studs)
		BodySize = Vector3.new(12, 18, 10),
		WeakSize = Vector3.new(8.5, 9, 8),
		Health = 2400,
		PerPlayer = 600,
		WakeRange = 140,
		ArenaRadius = 175,
		LeaveGrace = 24,
		RetrySeconds = 18,
		RewardPearls = 18,
		RewardCoins = 45,
		Damage = 16,
		HeavyDamage = 24,
		WalkSpeed = 16,
		ChargeSpeed = 38,
		Telegraph = 1.3,
		WeakOpenSeconds = 4.2,
		AngryShare = 0.35,
		RadioLog = "🎄 Christmas: A cryo storm froze the cove solid — Frostbite Santa guards the lost gifts!",
	},
	-- Easter egg (brother A 2026-12-11; PeekService, Binoculars.client, story.md "Old Gus"): the water tower's
	-- binoculars give a zoomed view; keep Old Gus (on a roof far off to the EAST of the tower: the binoculars start
	-- out toward the town, so you have to turn and look east to find him; brother A 2026-12-11 "the npc is further
	-- away you have to look east") in the lens for StareSeconds and he catches you watching: looks around, red eyes,
	-- runs (and swims) at you, then hands you a cookie and goes home. Never hurts. Once per player per game.
	PEEK = {
		Name = "Old Gus",
		Line = "Hey, seen you looking there! Here's a cookie!",
		StareSeconds = 2, -- seconds the lens locks onto him before he notices (brother A 2026-12-12: "focuses on him for
		-- first 2s the easter egg activates")
		StareZoom = 10, -- zoom the binoculars must be at (x10 or closer) for him to notice (brother A: "specific zoom #")
		StareAngle = 3, -- (old) degrees from the middle of the lens; now anywhere in the lens counts and the lens pulls onto him
		HomeBearing = 90, -- compass bearing from the tower to his roof (90 = east; Places.Offset)
		HomeDistance = { 270, 300, 240, 330, 210 }, -- studs from the tower that way to try for his roof (was 95-210 toward town)
		HomeClear = 2, -- extra studs round his home that must be free of trunks, walls and props (brother A 2026-12-12: he "spawned" inside a palm)
		RecheckSeconds = 20, -- look at his spot again this long after he's placed (islets can be built after him); move if blocked
		ChaseSpeed = 18, -- a bit faster than walking (16), slower than running (SPRINT 24): you see him coming and can
		-- run for it, but running makes you thirsty and he never gives up (brother A: "he shouldn't get to you that fast")
		CatchRange = 9, -- studs (flat) = he reached you
		ChaseMax = 120, -- seconds; then he pops up right behind you
		Hunger = 10, -- the cookie's food
		ZoomFov = { 28, 5, 16 }, -- binocular view: widest, closest, start (degrees)
		LockSeconds = 1.1, -- his head locked on you before he bursts into a run
		OfferSeconds = 9, -- the cookie scene waits this long for "Take"; then he follows you with it
		FollowSpeed = 20, -- following you around (you walk 16)
		FollowGap = 8, -- studs he keeps from you (never in your way)
		FollowTeleport = 90, -- further than this (you sailed off): he pops up behind you
	},
	-- Looking through the binoculars (Binoculars.client; brother A 2026-12-11: look, zoom and close on every device,
	-- and lift them to the eyes / lower them as you start and stop).
	BINO = {
		RaiseSeconds = 0.35, -- arms up to the eyes before the lens view (and down again after)
		-- look anywhere (shift-lock style, boss 2026-12-14): no left / right limit any more
		MinPitch = -1.1, -- radians down
		MaxPitch = 0.9, -- radians up
		MouseSpeed = 1, -- mouse / touch turn x this, and slowed by the zoom (x2 turns half as fast as normal)
		StickSpeed = 2.2, -- controller: views per second at full stick
		PadDeadzone = 0.18, -- stick push that counts
		ZoomRate = 1.6, -- held zoom key / trigger: how fast (the whole range in about a second)
		-- the lens glint OTHER players see while someone looks (boss 2026-12-14: "a shine like ... games with snipers")
		GlintEvery = 1.5, -- seconds between flashes
		GlintFlash = 0.25, -- seconds one flash lasts
		GlintSize = 70, -- pixels across at the flash's peak (the same on screen near or far)
		GlintMaxDistance = 800, -- studs you can see it from
		GlintSeen = -0.2, -- only from in front of them (look direction . to you > this)
		ScopeLeave = 18, -- server: studs from the stand binoculars that end a look (others stop seeing it raised)
	},
	-- Place lookouts (B-AI, LookoutService; tasks "Explore round 2"): beside every ACT1_PLACES place, on the side facing
	-- the town middle, survivors built a little wooden lookout: a ladder up, a platform with a view and one dated note
	-- ("Read", shown by ExploreNote through Remotes.Explore). Gap = studs past the place's radius. Height = platform
	-- height above the sea line. Notes: place Name -> { Title, Text }; a place with no note gets no lookout.
	LOOKOUT = {
		Height = 30, -- the most a platform stands above the sea
		MinHeight = 12, -- the least (still a view over the water)
		PlaceShare = 0.6, -- platform = this share of its place's own height (Places.Top), so the place stays the tallest
		Gap = 8,
		MaxGap = 60, -- a place with no templates (radius 0) still gets its lookout this far out
		Notes = {
			GasStation = { Title = "Lookout note", Text = "DAY 2. We tied the boat to the gas pumps and climbed up here to look. Water everywhere. Smoke from the pier. — Dev & Jo" },
			WaterPark = { Title = "Lookout note", Text = "DAY 4. Splash Cove is just one big pool now. Kids think it's funny. We found the snack bar dry. Eat the chips first!" },
			MiniGolf = { Title = "Lookout note", Text = "DAY 5. A gator sleeps on hole 9 every afternoon. Don't swim between 2 and 5. Seriously. — the Golf Crew" },
			Pier = { Title = "Lookout note", Text = "MARCH 14, NIGHT. Got everyone off the wheel. The Deepwell men left in their boats before the wave. They KNEW. — Ride op. Tony" },
			Suburbs = { Title = "Lookout note", Text = "DAY 6. Palm Street is a canal now. We paddle house to house with the mail. No mail comes. Still, we try. — Mrs. Ortiz" },
			PalmettoCourts = { Title = "Lookout note", Text = "DAY 10. Sal says the aid crates are 'his' now. They are for EVERYONE. Take what you need, kids." },
			BusYard = { Title = "Lookout note", Text = "DAY 3. Bus 12's radio still works. A voice says: 'Dry land east. Follow the drops.' Then static." },
			Mall = { Title = "Lookout note", Text = "DAY 8. From the roof you can see a wall far to the EAST, with lights on it at night. Deepwell's houses. Lights mean dry." },
			School = { Title = "Lookout note", Text = "DAY 7. Taught class up here today. Lesson: how to read the stars to find EAST. — Ms. Park, 3rd grade" },
			Gardens = { Title = "Lookout note", Text = "DAY 20. Tomatoes ripe! Shared them with a passing raft. Their grandma took seeds. Good luck, Rose!" },
			FireStation = { Title = "Lookout note", Text = "DAY 1. Radio to all units: nobody answers. We're taking the truck's hoses for rafts. Stay safe out there. — Station 1" },
			Clinic = { Title = "Lookout note", Text = "DAY 9. Gave out the last bandages. A plane dropped a crate east of here. Going to find more. — Nurse Lee" },
			SuperMart = { Title = "Lookout note", Text = "DAY 12. Store's empty, gulls got the bread. Ice is long gone. Keep the cans, they float! — Manager Bo" },
		} :: { [string]: { Title: string, Text: string } },
	},
	-- Holdouts (cloud Claude 2026-12-11, user: "locations with a structure above water ... things that would be built if
	-- the story actually happened and based on what built it will have enemies"). A stilt deck beside a place, built by
	-- the people who stayed there (story.md "What really happens after a flood like this" + the lookout notes), with
	-- whoever moved in after they left east. HoldoutService builds them from plain parts, per crew town.
	-- Kind: a MUTANTS line ("Soggy" | "Crab" | "Raccoon") or "Iguana" | "Dog". Loot = the stash left on the deck
	-- (after the mutants are beaten; straight away for iguanas and dogs). All numbers are first picks, NOT play-tested.
	HOLDOUTS = {
		Enabled = true,
		Gap = 10, -- studs between the place's edge and the deck
		Side = 90, -- degrees round from the place's own bearing (the lookout stands on the town side, Hank-style camps on the raft side)
		DeckHeight = 5, -- deck top above the sea line
		DeckSize = Vector3.new(28, 1, 22),
		StageFar = { 260, 420 }, -- place distance where mutants start at stage 2 / stage 3 mixed in (same as CAMP.Rescue)
		Places = {
			Clinic = { Sign = "FIRST AID · FREE", Tarp = Color3.fromRGB(235, 235, 230), Trim = Color3.fromRGB(220, 60, 60), Kind = "Soggy", Count = 3, Loot = { Medkit = 1, Rope = 2, FlareGun = 1 } },
			WaterPark = { Sign = "SNACKS UP HERE!", Tarp = Color3.fromRGB(255, 200, 60), Trim = Color3.fromRGB(60, 170, 230), Kind = "Raccoon", Count = 3, Loot = { Cookie = 2, WaterBottle = 2 } },
			Mall = { Sign = "ROOF CLUB · WE SEE EAST", Tarp = Color3.fromRGB(90, 200, 170), Trim = Color3.fromRGB(250, 250, 245), Kind = "Crab", Count = 3, Loot = { Scrap = 4, Plastic = 4 } },
			School = { Sign = "SHELTER · PETS OK", Tarp = Color3.fromRGB(250, 170, 60), Trim = Color3.fromRGB(70, 120, 200), Kind = "Dog", Count = 2, Loot = { Plank = 6, Rope = 2 } },
			MiniGolf = { Sign = "GOLF CREW · NO GATORS", Tarp = Color3.fromRGB(120, 210, 90), Trim = Color3.fromRGB(255, 255, 255), Kind = "Iguana", Count = 3, Loot = { Plank = 6, Plastic = 3 } },
		} :: { [string]: { Sign: string, Tarp: Color3, Trim: Color3, Kind: string, Count: number, Loot: { [string]: number } } },
	},
	MISSING_BOARD_PER_SERVER = 2, -- boards floating at once in a server; each base takes one only once (PlaceService)
	MISSING_KNOWN_DISTANCE = 300, -- the board names places this close; farther ones say "???" until you go there
	-- Rings round the deck (B-AI, tasks row 53, map.md §9 "Rules for the layout"). A place's ring = the first ring whose
	-- MaxDistance its ACT1_PLACES Distance fits. Near = easy swim, Mid = take the boat, Far = open water and gators, so
	-- far break-ins pay more: each LOOT_DROPS amount is multiplied by LootMult (rounded). Label goes on the break-in
	-- prompt ("Sunny Bay Mall · Far").
	PLACE_RINGS = {
		{ Name = "Near", MaxDistance = 260, LootMult = 1, Label = "Near" },
		{ Name = "Mid", MaxDistance = 560, LootMult = 1.5, Label = "Mid" },
		{ Name = "Far", MaxDistance = math.huge, LootMult = 2, Label = "Far" },
	} :: { { Name: string, MaxDistance: number, LootMult: number, Label: string } },
	ACT1_PLACES = {
		{ Name = "GasStation", Sink = 14, Title = "Sunny Bay Gas", Icon = "⛽", Bearing = 0, Distance = 200, Loot = { "convenience-store" } },
		{ Name = "WaterPark", Sink = 24, Title = "Splash Cove", Icon = "💦", Bearing = 75, Distance = 230, Loot = { "snack-roof" } },
		{ Name = "MiniGolf", Sink = 18, Title = "Gator Golf", Icon = "⛳", Bearing = 285, Distance = 230, Loot = { "Flooded Ticket Booth Roof_001" } },
		{ Name = "Pier", Sink = 14, Title = "Sunny Bay Pier", Icon = "🎡", Bearing = 135, Distance = 400, Loot = { "SnackShack", "TicketBooth" } },
		{ Name = "Suburbs", Sink = 6, Title = "Palm Street", Icon = "🏡", Bearing = 320, Distance = 450, Built = "Suburbs" },
		-- Seashell Apartments (brother A 2026-12-09: "islands don't come out of nowhere ... like cities, a hood with a hood
		-- boss"): the flooded apartment blocks by the canal, where Big Sal keeps the aid crates (HOOD_BOSS, story.md).
		{ Name = "PalmettoCourts", Sink = 15, Title = "Seashell Apartments", Icon = "🏢", Bearing = 170, Distance = 300, Loot = { "CornerStore", "TopFloor" } },
		{ Name = "BusYard", Sink = 16, Title = "Sunny Bay Bus Yard", Icon = "🚌", Bearing = 300, Distance = 700, Loot = { "Office", "Garage" } }, -- B-AI: behind the school, past Palm Street (300 so the houses at 320 don't hide it)
		{ Name = "Mall", Sink = 22, Title = "Sunny Bay Mall", Icon = "🛍️", Bearing = 10, Distance = 800, Loot = { "FoodCourt", "DeptStore" } }, -- B-AI: downtown, tall + far; 10 not 0 so the gas station doesn't stand in front of it
		{ Name = "School", Sink = 22, Title = "Sunny Bay Elementary", Icon = "🏫", Bearing = 345, Distance = 660, Loot = { "Classrooms", "Gym" } }, -- B-AI: up the hill between Palm Street (320) and downtown; 345/660 keeps 80 studs from the Palm Street houses
		{ Name = "Gardens", Sink = 20, Title = "Seabreeze Hotel", Icon = "🌻", Bearing = 245, Distance = 450, Loot = { "Greenhouse", "GardenShed" } }, -- B-AI: beach hotel on Beach Road (WSW), Grandma Rose's rooftop garden; past Gator Golf, away from the canal side
		{ Name = "FireStation", Sink = 9, Title = "Sunny Bay Fire Station", Icon = "🚒", Bearing = 55, Distance = 380, Loot = { "Firehouse", "FireTruck" } }, -- B-AI: Station 1 on Coastal Highway east, the empty NE gap between Splash Cove (75) and the Stadium (30)
		{ Name = "Clinic", Sink = 26, Title = "Sunny Bay Clinic", Icon = "🏥", Bearing = 205, Distance = 480, Loot = { "Pharmacy", "Ambulance" } }, -- B-AI: by the canal, the empty SSW gap between Seashell Apartments (170) and the Seabreeze Hotel (245); ~290 from Seashell, ~320 from the hotel
		{ Name = "SuperMart", Sink = 8, Title = "Sunny Bay SuperMart", Icon = "🛒", Bearing = 105, Distance = 430, Loot = { "Aisles", "DeliveryTruck" } }, -- B-AI: on Ocean Drive, the empty ESE gap between Splash Cove (75) and the Pier (135); ~260 from Splash Cove, ~230 from the Pier
		-- Out on open water (A-AI 2026-12-11, brother A: "bigger map of water"; story.md "Far places"; built by
		-- tools/build-farplaces.luau at the sea line, so Sink 0). Far ring: past every town place, one per side.
		{ Name = "DeepwellRig", Sink = 0, Title = "Deepwell Rig 7", Icon = "🛢️", Bearing = 195, Distance = 1000, Loot = { "CrewQuarters", "ControlRoom" } }, -- the rig from the opening movie, out in the Gulf
		{ Name = "Causeway", Sink = 0, Title = "Sunny Bay Causeway", Icon = "🌉", Bearing = 88, Distance = 950, Loot = { "TollBooth", "StuckTruck" } }, -- the highway bridge east to the mainland, broken in the middle
		{ Name = "ShrimpDocks", Sink = 0, Title = "Batiste Shrimp Docks", Icon = "🦐", Bearing = 268, Distance = 900, Loot = { "FishMarket", "IceHouse" } }, -- Captain Lou's old docks, west along the coast
	},

	-- Old place names still painted on signs in the shared place: MapService swaps them in every sign's text at server
	-- start (Lua patterns, in order). 2026-12-12 (brother A: no names that sound "like a hood thing"): Palmetto Courts ->
	-- Seashell Apartments.
	MAP_SIGN_RENAMES = {
		{ "PALMETTO COURTS", "SEASHELL APARTMENTS" },
		{ "Palmetto Courts", "Seashell Apartments" },
		{ "PALMETTO", "SEASHELL" },
		{ "Palmetto", "Seashell" },
	} :: { { string } },

	-- Roads between places (B-AI; map.md §9 "Between places", RoadsView.client.luau). Display only, the same for
	-- every player (fixed seed). Each route is a straight line from one place centre to another; nothing is drawn
	-- inside a place's radius (+ ROUTE_PLACE_GAP) or within ROUTE_DECK_CLEAR of the raft core. Lamps light up at
	-- night with SCENERY_NIGHT_START / SCENERY_NIGHT_END.
	-- Kind "StreetLight" = half-sunk lamp posts (Coastal Highway); "Boardwalk" = pilings with a plank deck you
	-- can climb onto and rest on between swims (Beach Road).
	ACT1_ROUTES = {
		{ From = "GasStation", To = "Suburbs", Kind = "StreetLight" }, -- Coastal Highway, west
		{ From = "Suburbs", To = "BusYard", Kind = "StreetLight" }, -- Palm Street to the depot
		{ From = "GasStation", To = "Mall", Kind = "StreetLight" }, -- Main Street, up to downtown
		{ From = "MiniGolf", To = "WaterPark", Kind = "Boardwalk" }, -- Beach Road, behind the deck
		{ From = "WaterPark", To = "Pier", Kind = "Boardwalk" }, -- along the beach to the fun pier
		{ From = "Suburbs", To = "School", Kind = "StreetLight" }, -- Palm Street up the hill to the school
		{ From = "MiniGolf", To = "Gardens", Kind = "Boardwalk" }, -- Beach Road on west to the Seabreeze Hotel
		{ From = "GasStation", To = "FireStation", Kind = "StreetLight" }, -- Coastal Highway, east to Station 1
		{ From = "PalmettoCourts", To = "Clinic", Kind = "StreetLight" }, -- Canal Street, on from the apartments to the clinic
		{ From = "WaterPark", To = "SuperMart", Kind = "StreetLight" }, -- Ocean Drive, from Splash Cove down to the supermarket
		{ From = "SuperMart", To = "Causeway", Kind = "StreetLight" }, -- Ocean Drive on east, out to the causeway
		{ From = "Gardens", To = "ShrimpDocks", Kind = "Boardwalk" }, -- Beach Road on west, past the hotel to the shrimp docks
	} :: { { From: string, To: string, Kind: string } },
	ROUTE_STREETLIGHT_EVERY = 38, -- studs between lamp posts
	ROUTE_BOARDWALK_EVERY = 22, -- studs between boardwalk sections
	ROUTE_BOARDWALK_GAP_CHANCE = 0.25, -- chance a boardwalk section is gone (only its stumps stick out)
	ROUTE_LAMP_BROKEN_CHANCE = 0.2, -- chance a lamp post lost its head (no light)
	ROUTE_PLACE_GAP = 10, -- studs kept clear around each place's radius
	ROUTE_DECK_CLEAR = 90, -- studs kept clear around the raft core
	ROUTE_LAMP_LIGHT_EVERY = 2, -- every Nth working lamp gets a real light at night (phones: few lights)
	ROUTE_SEED = 1414, -- fixed seed: lean, broken lamps and missing planks look the same for everyone
	-- One flooded city (item 30, brother A: "the whole map should read as ONE flooded city, Sunny Bay, Florida, not
	-- scattered islands"; docs/map.md §12, CityView.client.luau). Display only, built on each client round its own crew's
	-- town centre on the town's compass (Places.NORTH / EAST), so the same avenues run past every place: sunken asphalt
	-- with a yellow centre line just under the water, lamp posts, green street signs at the corners, palms along the
	-- streets, a pastel flat-roofed shop or two per block (AC unit on the roof), two raised causeways, and junk trails
	-- drifting with the current from each place. Nothing is drawn inside a place (+ PlaceGap), a landmark or the deck
	-- clearing; places keep their own spots, so nothing plays differently. Fixed seed: everyone sees the same city.
	-- Avenues run north-south at East = AvenueStart + i x Spacing; streets east-west at North = StreetStart + i x Spacing.
	-- Coastal Highway (North 338) runs through the gas station; Main Street (East 0) runs up from the beach.
	CITY_GRID = {
		Enabled = true,
		Seed = 3141,
		Spacing = 360,
		Radius = 1920, -- scaled-up flooded coastal town footprint (wider open sailing channels)
		Avenues = { "GULF AVE", "MAIN ST", "HARBOR AVE" },
		AvenueStart = -1500,
		Streets = { "BAYSIDE DR", "BEACH RD", "COASTAL HWY" },
		StreetStart = -862,
		RoadWidth = 30,
		RoadLift = -0.35, -- solid weathered asphalt just beneath the shallow flood line (zero floating tape)
		RoadTransparency = 0,
		LineTransparency = 0.25,
		PlaceGap = 36,
		PlaceRadiusDefault = 120,
		LandmarkRadius = 80,
		ExtraClear = {
			{ Bearing = 30, Distance = 520, Radius = 210 },
			{ Bearing = 95, Distance = 550, Radius = 170 },
			{ Bearing = 180, Distance = 750, Radius = 130 },
			{ Bearing = 40, Distance = 260, Radius = 75 },
		},
		DeckClear = 140, -- generous open-water channel round the raft spawn
		LampEverySegment = 2,
		PalmsPerSegment = 2,
		BuildingsPerBlock = { 1, 1 },
		BuildingGap = 60,
		BuildingTop = { 14, 24 },
		Lift = { Seed = 7, SunkAt = 0.35, Sunk = 5, HillAt = 0.4, Hill = 6, Roll = 4, LeanShare = 0.08, LeanDeg = 5 },
		BuildingSize = { 44, 58 },
		Pastels = { Color3.fromRGB(232, 186, 174), Color3.fromRGB(168, 206, 194), Color3.fromRGB(238, 202, 166), Color3.fromRGB(236, 220, 162), Color3.fromRGB(172, 198, 218), Color3.fromRGB(228, 224, 212) },
		Causeways = {
			{ Line = "BEACH RD", From = 1000, To = 1540 },
			{ Line = "MAIN ST", From = -860, To = -160 },
			{ Line = "COASTAL HWY", From = -1500, To = -420, Height = 16 },
		},
		CausewayHeight = 7,
		CausewaySpan = 40,
		CausewayFallenChance = 0.12,
		-- Junk trails: from each town place, junk drifts with the current (the debris current) for TrailLength studs.
		TrailLength = 420,
		TrailEvery = 34,
		TrailWobble = 26,
		PalmMesh = { Mesh = "rbxassetid://78245187387355", Texture = "rbxassetid://75752430141954" },
		JunkMeshes = {
			Crate = { Mesh = "rbxassetid://91416495125237", Texture = "rbxassetid://136060734039313" },
			Tyre = { Mesh = "rbxassetid://123952389112123", Texture = "rbxassetid://139304107666695" },
		},
	},
	-- Organic Flooded Coastal Town (replaces artificial 11x9 checkerboard grid):
	-- Curved/angled flooded boulevards & broken highway overpasses + 14 large, multi-room, enterable & lootable
	-- coastal houses/shops shared between CityView.client (geometry + sunken seafloor) and PlaceService (server loot).
	COASTAL_TOWN = {
		SeafloorDepth = 18, -- studs below SEA where heavy sunken cars, crates, rubble & appliances rest
		Boulevards = {
			{
				Name = "BEACHFRONT BLVD",
				Kind = "Road",
				Width = 32,
				Points = { Vector2.new(-1180, -480), Vector2.new(-820, -240), Vector2.new(-460, -80), Vector2.new(-160, 180), Vector2.new(180, 420) },
			},
			{
				Name = "MAIN STREET",
				Kind = "Road",
				Width = 34,
				Points = { Vector2.new(-320, -960), Vector2.new(-120, -520), Vector2.new(80, -140), Vector2.new(260, 260), Vector2.new(480, 740) },
			},
			{
				Name = "HARBOR WAY",
				Kind = "Road",
				Width = 30,
				Points = { Vector2.new(260, -680), Vector2.new(620, -420), Vector2.new(980, -120), Vector2.new(1260, 260) },
			},
			{
				Name = "COASTAL OVERPASS",
				Kind = "Overpass",
				Width = 30,
				Height = 16,
				Points = { Vector2.new(-1420, 320), Vector2.new(-920, 360), Vector2.new(-420, 480), Vector2.new(140, 620) },
			},
			{
				Name = "LIGHTHOUSE POINT RD",
				Kind = "Road",
				Width = 26,
				Points = { Vector2.new(480, 740), Vector2.new(860, 920), Vector2.new(1240, 1080) },
			},
		},
		-- 14 large, multi-room, enterable & server-lootable houses and coastal shops across 5 neighborhoods.
		Houses = {
			-- Beachfront Villas (grand 2-story coastal homes)
			{ Id = "VillaCoral", Name = "Coral Villa", District = "Beachfront Villas", Kind = "Villa", E = -760, N = -310, Yaw = 32, W = 54, D = 42, H = 22, Color = Color3.fromRGB(234, 182, 168) },
			{ Id = "VillaPalm", Name = "Palm Terrace Villa", District = "Beachfront Villas", Kind = "Villa", E = -490, N = -190, Yaw = 26, W = 52, D = 40, H = 20, Color = Color3.fromRGB(238, 222, 174) },
			{ Id = "VillaSunset", Name = "Sunset Bay Villa", District = "Beachfront Villas", Kind = "Villa", E = -940, N = -110, Yaw = 18, W = 56, D = 44, H = 24, Color = Color3.fromRGB(178, 212, 224) },
			-- Downtown Main Street (enterable coastal shops & diner)
			{ Id = "SunnyDiner", Name = "Sunny Bay Diner", District = "Downtown Main Street", Kind = "Diner", E = -210, N = -420, Yaw = -18, W = 56, D = 38, H = 17, Color = Color3.fromRGB(218, 86, 78) },
			{ Id = "BayHardware", Name = "Bay Hardware & Tools", District = "Downtown Main Street", Kind = "Shop", E = 160, N = -220, Yaw = -22, W = 50, D = 40, H = 18, Color = Color3.fromRGB(162, 196, 178) },
			{ Id = "CoastalPharm", Name = "Coastal Pharmacy", District = "Downtown Main Street", Kind = "Shop", E = 190, N = 340, Yaw = -24, W = 48, D = 38, H = 18, Color = Color3.fromRGB(224, 228, 232) },
			{ Id = "MarinaMart", Name = "Marina Market", District = "Downtown Main Street", Kind = "Shop", E = 410, N = 590, Yaw = -26, W = 54, D = 42, H = 19, Color = Color3.fromRGB(236, 198, 146) },
			-- Industrial Harbor (enterable bait shop, gas station & depot)
			{ Id = "BaitShop", Name = "Captain's Bait & Tackle", District = "Industrial Harbor", Kind = "BaitShop", E = 540, N = -480, Yaw = 38, W = 48, D = 36, H = 16, Color = Color3.fromRGB(146, 184, 206) },
			{ Id = "HarborGas", Name = "Harbor Gas & Fuel", District = "Industrial Harbor", Kind = "GasStation", E = 860, N = -210, Yaw = 40, W = 54, D = 40, H = 17, Color = Color3.fromRGB(228, 176, 72) },
			{ Id = "DockDepot", Name = "Dockside Supply Depot", District = "Industrial Harbor", Kind = "Shop", E = 1140, N = 160, Yaw = 44, W = 58, D = 44, H = 22, Color = Color3.fromRGB(154, 162, 170) },
			-- Collapsed Overpass (roadside motel & service station)
			{ Id = "OverpassMotel", Name = "Gulfview Motel", District = "Collapsed Overpass", Kind = "Villa", E = -740, N = 480, Yaw = -12, W = 58, D = 40, H = 22, Color = Color3.fromRGB(232, 194, 166) },
			{ Id = "HighwayGarage", Name = "Highway Service Garage", District = "Collapsed Overpass", Kind = "GasStation", E = -260, N = 560, Yaw = -15, W = 52, D = 38, H = 17, Color = Color3.fromRGB(178, 186, 190) },
			-- Lighthouse Point (keeper cottages & boathouse)
			{ Id = "KeeperCottage", Name = "Keeper's Cottage", District = "Lighthouse Point", Kind = "Villa", E = 780, N = 980, Yaw = 24, W = 46, D = 36, H = 18, Color = Color3.fromRGB(236, 232, 222) },
			{ Id = "PointBoathouse", Name = "Point Boathouse", District = "Lighthouse Point", Kind = "BaitShop", E = 1160, N = 1120, Yaw = 28, W = 50, D = 38, H = 19, Color = Color3.fromRGB(164, 188, 198) },
		},
	},
	LOOT_MAX_HEALTH = 100, -- a building's health; each hit takes LOOT_HIT_DAMAGE
	LOOT_HIT_DAMAGE = 25, -- 4 hits to break in
	LOOT_HIT_HOLD = 0.5, -- seconds you hold E for one hit
	LOOT_HIT_COOLDOWN = 0.4, -- seconds between a player's hits
	LOOT_PROMPT_DISTANCE = 16, -- studs (buildings are big)
	LOOT_RESPAWN_SECONDS = 420, -- whole again after this (about a day)
	LOOT_DROPS = { -- rolled once per break-in: item = { min, max, chance }
		Plank = { 3, 6, 1 },
		Plastic = { 1, 3, 0.8 },
		Scrap = { 1, 3, 0.7 },
		Junk = { 1, 2, 0.5 },
		Rope = { 1, 1, 0.25 },
		Machete = { 1, 1, 0.05 }, -- rare gear (docs/gear.md); a second copy does nothing but you keep it
		HardHat = { 1, 1, 0.06 },
		Wetsuit = { 1, 1, 0.03 },
	},
	-- Finds that only some places have (brother A 2026-12-10 "find a radar that shows how many people are in the game,
	-- and a rare military radar that shows where everyone is"). item = { [place] = chance per break-in }; one copy is
	-- enough, so you never get a second. Radar: a boat radar (pier, marine shop at the gas station, mall electronics).
	-- MilitaryRadar: left by the National Guard at the school shelter (docs/story.md). Shown by Radar.client.
	-- Wallets (boss 2026-12-14: "you find wallets with money"): each break-in has Chance of a wallet left behind; it is
	-- opened on the spot for Coins[1]..Coins[2] coins (PlaceService; the loot pop-up says "Found a wallet: +N coins").
	WALLET = { Chance = 0.12, Coins = { 5, 25 } },
	LOOT_PLACE_DROPS = {
		Radar = { Pier = 0.15, GasStation = 0.08, Mall = 0.06 },
		MilitaryRadar = { School = 0.04 },
	} :: { [string]: { [string]: number } },
	RADAR_RANGE = 1500, -- a/map-wide: was 1200 -- studs from you to the edge of the army radar's screen (further players sit on the edge)

	-- HUD (client display only, design.md §8). The starter objectives are in "-- Objective card" below.
	HUD_CREW_MAX_SHOWN = 4, -- crew portraits, top-left under the Roblox bar

	-- Objective card + world beam (ObjectiveService, ideas.md #3). A top-left card shows one starter step and its reward;
	-- a light beam marks where to do it. The server watches the step and pays the reward; it all ends after day 3.
	-- Attr = Player attribute to watch (a trailing "*" adds up every attribute with that prefix), Need = target.
	-- A later step met counts the earlier ones as done. Steps already met when the save loads are skipped, no reward.
	-- Target = what the beam marks: "Debris" (nearest floating Plank), "Raft" (your raft's core), "Bench" (a bench on
	-- your raft), "Water" (a fishing spot by the raft). Button = HUD button that pulses (for steps with no world target).
	OBJECTIVE_STEPS = {
		-- Objectives = how to beat the game, in order (brother A 2026-12-10: "objectives basically the instructions to
		-- beating the game like the very popular ones"; research: docs/research/study-objectives-look-2026-12-10.md).
		-- Like the hits: one step at a time, an icon + a verb + a thing you can see, 3-6 words, a count when there is
		-- more than one (Count = false hides it), a reward pop. The first steps teach the loop (net -> shredder -> fire ->
		-- rod -> fish -> eat -> build -> night), the middle ones send you exploring, the last ones are the run's big goals.
		-- Attr forms: shared/GoalProgress.luau.
		{ Text = "🌊 Net planks into the shredder", Attr = "Raft:Store_Plank", Need = 4, Target = "Debris", Reward = { Plastic = 1 } },
		{ Text = "🔥 Drop a plank in the fire", Attr = "Raft:FireFed", Need = 20, Count = false, Target = "Fire", Reward = { Scrap = 1 } },
		{ Text = "🎣 Craft a fishing rod", Attr = "Item_FishingRod", Need = 1, Button = "Craft", Reward = { Scrap = 2 } },
		{ Text = "🐟 Catch a fish", Attr = "Fish_*", Need = 1, Target = "Water", Reward = { Plank = 3 } },
		{ Text = "🍗 Eat some food", Attr = "Meals", Need = 1, Target = "Fire", Reward = { Rope = 1 } }, -- cook in the pot by the fire
		{ Text = "🔨 Add a floor to your raft", Attr = "Raft#Pieces", Need = 10, Count = false, Target = "Bench", Reward = { Rope = 1 } }, -- starter raft = 9
		{ Text = "🌙 Survive the night", Attr = "RunDay", Need = 2, Count = false, Reward = { Plank = 4 } },
		{ Text = "🔥 Grow the fire to level 3", Attr = "Raft:FireLevel", Need = 3, Target = "Fire", Reward = { Scrap = 3 } },
		{ Text = "📋 Find the missing people board", Attr = "Raft:BoardFound", Need = 1, Target = "Place", Reward = { Rope = 2 } },
		{ Text = "🗺 Explore new places", Attr = "Raft:PlacesFound", Need = 5, Target = "Place", Reward = { Plastic = 4 } },
		{ Text = "🏠 Bring the missing people home", Attr = "Raft:Saved_*", Need = 3, Target = "Place", Reward = { Scrap = 4 } }, -- CAMPS.PerRaft
		{ Text = "🏗️ Build a Vehicle Slipway", Attr = "Item_VehicleSlipway", Need = 1, Button = "Craft", Reward = { Scrap = 5 } },
		{ Text = "👑 Beat Big Sal", Attr = "Raft:Beat_BigSal", Need = 1, Reward = { Scrap = 6 } },
		{ Text = "🤿 Find 4 Submarine parts", Attr = "Raft:SubParts", Need = 4, Target = "Place", Reward = { Rope = 4 } },
		{ Text = "🤿 Craft the Salvage Sub", Attr = "Item_SalvageSub", Need = 1, Button = "Craft", Reward = { Coins = 40 } },
		{ Text = "👑 Beat Neon", Attr = "Raft:Beat_Neon", Need = 1, Reward = { Plastic = 6 } },
		{ Text = "👑 Beat Shellback", Attr = "Raft:Beat_Boss1", Need = 1, Reward = { Scrap = 6 } },
		{ Text = "🏁 Survive 100 days!", Attr = "RunDay", Need = 100 },
		{ Text = "👑 Beat Iggy Rex", Attr = "Raft:Beat_Iggy", Need = 1, Reward = { Scrap = 8 } },
		{ Text = "👑 Beat Big Yellow", Attr = "Raft:Beat_BigYellow", Need = 1, Reward = { Scrap = 8 } },
	},
	OBJECTIVE_LAST_DAY = 999, -- the goals run the whole game now (was 3: a starter card only)
	OBJECTIVE_DISMISS_COOLDOWN = 1, -- seconds between "Dismiss" requests from one player
	-- Studio AI oil rig for the opening (mesh, texture, size): the Deepwell rig out at sea.
	CUTSCENE_RIG_MESH = { "82743867083736", "104490346213092", Vector3.new(28.4, 44, 28.4) },
	CUTSCENE_FOV = 70, -- default lens of a cutscene shot (a shot's Fov overrides; it pushes in 3 degrees)
	CUTSCENE_TYPE_SPEED = 32, -- caption letters per second (they type in; brother A 2026-12-09)
	OBJECTIVE_BEAM_ENABLED = false, -- brother A 2026-12-09: "no beacon" (the task card still says what to do)
	OBJECTIVE_BEAM_HEIGHT = 40, -- studs
	OBJECTIVE_BEAM_WIDTH = 0.7, -- studs: thin, so it points without covering the screen (brother A: clearer view)
	OBJECTIVE_BEAM_COLOR = Color3.fromRGB(255, 225, 120),
	OBJECTIVE_BEAM_HIDE_DISTANCE = 10, -- studs: the beam hides when you stand this close to its target
	OBJECTIVE_WATER_OFFSET = 14, -- studs off the raft core where the "Water" beam stands
	OBJECTIVE_DONE_SECONDS = 2.5, -- how long the card shows "Done! +reward" before the next step

	-- Rare-find callout (RareFindService, ideas.md #9). A rare catch / hooked item shows a rarity tag over the
	-- finder's head (everyone sees it), a feed line for every player and a card for the finder.
	-- Items not listed in RARE_ITEMS are Common. Rank decides what gets announced.
	RARE_RARITIES = {
		Uncommon = { Rank = 1, Color = Color3.fromRGB(110, 220, 120) },
		Rare = { Rank = 2, Color = Color3.fromRGB(80, 170, 255) },
		Epic = { Rank = 3, Color = Color3.fromRGB(190, 110, 255) },
		Legendary = { Rank = 4, Color = Color3.fromRGB(255, 190, 60) },
	},
	RARE_ITEMS = { -- item name -> rarity (fish from FISH_TYPES, debris from DEBRIS_TYPES)
		Catfish = "Uncommon",
		Eel = "Uncommon",
		Redfish = "Uncommon",
		RedSnapper = "Rare",
		Grouper = "Rare",
		Tuna = "Rare",
		MahiMahi = "Epic",
		Tarpon = "Legendary",
		Seagull = "Rare", -- rescuing the pet gull (PetService)
		Rope = "Rare", -- a drifting coil of rope (DEBRIS_TYPES); also craftable, but only hooked rope is announced
		Crate = "Epic", -- a loot crate off the random-event tanker (RandomEventService)
		Radar = "Rare",
		MilitaryRadar = "Legendary",
	},
	RARE_CALLOUT_MIN_RANK = 2, -- Rare and up are announced
	RARE_TAG_SECONDS = 6, -- how long the tag stays over the finder's head
	RARE_TAG_MAX_DISTANCE = 150, -- studs: other players see the tag from this far
	RARE_CARD_SECONDS = 5, -- how long the finder's card stays on screen (click to close sooner)
	RARE_DEBRIS_SPARKLE = true, -- rare debris sparkles while it drifts, so players spot it

	-- Ship's log (ShipsLogService, ideas.md #2). One journal on J: Tips, Log (auto-written by the server), Fish,
	-- Builds (Track pins a recipe's items on screen), Stats. The log is per player and not saved yet.
	SHIPSLOG_MAX_ENTRIES = 60, -- oldest log lines are dropped past this
	SHIPSLOG_REQUEST_COOLDOWN = 0.3, -- seconds between "Get" / "Track" requests from one player
	SHIPSLOG_TIPS = { -- Tips tab, in order
		"Hook floating planks and plastic: aim at them and press F.",
		"Craft a fishing rod (C), then cast with E. Keep the fish inside the bar.",
		"Eat fish from the fish logbook (H). Hunger and thirst drain all day.",
		"Hold a Floor, face the water, click to place.",
		"Feed the campfire wood to unlock more crafting.",
		"At night something drifts in disguised as a plank. Press V to hit it.",
		"Every 100 days you reach a harbor: a safe stop to rest.",
		"Track a build in the Builds tab to keep its items on screen.",
	},

	-- Guide tab of the ship's log (J): a picture glossary (brother A 2026-12-10: "a glossary, career stats"). One older
	-- emoji, a short name and at most 8 easy words each (lessons: newer emoji draw as a box). Display only, every entry
	-- shown from the start (nothing locked). TODO(brother): change any wording.
	GLOSSARY_GROUPS = { { Id = "Stuff", Title = "STUFF" }, { Id = "Raft", Title = "YOUR RAFT" }, { Id = "Creatures", Title = "CREATURES" },
		{ Id = "Bosses", Title = "BOSSES" }, { Id = "Places", Title = "PLACES" } },
	GLOSSARY = {
		{ Group = "Stuff", Icon = "🟫", Name = "Plank", Text = "Wood for floors, fire and tools." },
		{ Group = "Stuff", Icon = "🧴", Name = "Plastic", Text = "Floats by. Makes bottles and gear." },
		{ Group = "Stuff", Icon = "🔩", Name = "Scrap", Text = "Metal bits. Mimics drop it too." },
		{ Group = "Stuff", Icon = "➰", Name = "Rope", Text = "Ties builds together. Grab it!" },
		{ Group = "Stuff", Icon = "🛢️", Name = "Junk", Text = "Carry it to the shredder." },
		{ Group = "Stuff", Icon = "🐟", Name = "Fish", Text = "Catch it, cook it, eat it." },
		{ Group = "Stuff", Icon = "💎", Name = "Diamonds", Text = "Treasure you keep. Spend it on the Dock." },
		{ Group = "Raft", Icon = "🔥", Name = "Campfire", Text = "Keep it lit. Feed it wood." },
		{ Group = "Raft", Icon = "🔨", Name = "Workbench", Text = "Make tools and builds here." },
		{ Group = "Raft", Icon = "♻️", Name = "Shredder", Text = "Turns junk into crew stuff." },
		{ Group = "Raft", Icon = "🏮", Name = "Lantern", Text = "Light keeps night monsters away." },
		{ Group = "Raft", Icon = "🚤", Name = "Boats", Text = "Fast rides. Slow down near walls!" },
		{ Group = "Raft", Icon = "🤝", Name = "Crew", Text = "Friends on your raft. Up to 25." },
		{ Group = "Creatures", Icon = "👾", Name = "Mimic", Text = "Looks like a plank. Swims at you!" },
		{ Group = "Creatures", Icon = "👁️", Name = "Night Hunter", Text = "Red light in the dark. Stay by fire." },
		{ Group = "Creatures", Icon = "🧟", Name = "Soggy", Text = "Flood-sick people. Beat them to cure them." },
		{ Group = "Creatures", Icon = "🦀", Name = "Snapper", Text = "Grumpy crab. Grows if you wait." },
		{ Group = "Creatures", Icon = "🦝", Name = "Bandit", Text = "Wet raccoon. Grows if you wait." },
		{ Group = "Creatures", Icon = "🐊", Name = "Gator", Text = "Looks like a log. Watch for eyes." },
		{ Group = "Creatures", Icon = "🦎", Name = "Iguana", Text = "Climbs on roofs and rafts. Shoo!" },
		{ Group = "Creatures", Icon = "🐕", Name = "Stray Dog", Text = "Lost dog. Be kind, it may join you." },
		{ Group = "Creatures", Icon = "🐦", Name = "Gull", Text = "Flies over the raft. Food, if you catch it." },
		{ Group = "Bosses", Icon = "🦎", Name = "Iggy Rex", Text = "Lizard, crab and man. Day 100. Beat him to win!" },
		{ Group = "Bosses", Icon = "🦀", Name = "Shellback", Text = "The Scoreboard crab. Comes on day 50." },
		{ Group = "Bosses", Icon = "💪", Name = "Big Sal", Text = "Rules Seashell Apartments. Throws trash cans." },
		{ Group = "Bosses", Icon = "🦈", Name = "Fin", Text = "Backyard pool shark. Bring a Net!" }, -- FinService (Config.FIN)
		{ Group = "Bosses", Icon = "🚌", Name = "Big Yellow", Text = "Bus crab. Night only. Hit its back door!" }, -- BigYellowService
		{ Group = "Bosses", Icon = "📦", Name = "Big Lid", Text = "Chest mimic on the wreck. Hit the keyhole." },
		{ Group = "Places", Icon = "⛽", Name = "Sunny Bay Gas", Text = "Closest stop. Snacks inside." },
		{ Group = "Places", Icon = "💦", Name = "Splash Cove", Text = "Sunken water park. Slides poke out." },
		{ Group = "Places", Icon = "⛳", Name = "Gator Golf", Text = "Mini golf. Watch for gators!" },
		{ Group = "Places", Icon = "🏢", Name = "Seashell Apartments", Text = "Big Sal's apartments. Aid crates." },
		{ Group = "Places", Icon = "🎡", Name = "Sunny Bay Pier", Text = "Old pier with a big wheel." },
		{ Group = "Places", Icon = "🏡", Name = "Palm Street", Text = "Flooded houses. Stray dogs live here." },
		{ Group = "Places", Icon = "🌻", Name = "Seabreeze Hotel", Text = "Beach hotel with a roof garden." },
		{ Group = "Places", Icon = "🏫", Name = "Sunny Bay Elementary", Text = "School up the hill. A long trip." },
		{ Group = "Places", Icon = "🚌", Name = "Sunny Bay Bus Yard", Text = "Buses, a garage and stray dogs." },
		{ Group = "Places", Icon = "🛍️", Name = "Sunny Bay Mall", Text = "Farthest place. Best loot." },
		{ Group = "Places", Icon = "⚓", Name = "Lucky Gull", Text = "Half-sunk boat with gold. Big Lid guards it." },
	} :: { { Group: string, Icon: string, Name: string, Text: string } },

	-- Career tab of the ship's log (J): lifetime totals, saved (ProgressService state Stats; "Minutes" shows as time).
	CAREER_TILES = {
		{ Stat = "BestDay", Icon = "📅", Label = "Best day" },
		{ Stat = "Wins", Icon = "👑", Label = "Wins" },
		{ Stat = "Minutes", Icon = "⏱️", Label = "Time at sea" },
		{ Stat = "Nights", Icon = "🌙", Label = "Nights" },
		{ Stat = "Fish", Icon = "🐟", Label = "Fish caught" },
		{ Stat = "Monsters", Icon = "👾", Label = "Monsters beaten" },
		{ Stat = "Places", Icon = "🗺️", Label = "Places found" },
		{ Stat = "Bosses", Icon = "🦀", Label = "Bosses beaten" },
		{ Stat = "Rescues", Icon = "🏊", Label = "Helpers saved" },
		{ Stat = "Crafts", Icon = "🔨", Label = "Things made" },
		{ Stat = "Pearls", Icon = "💎", Label = "Diamonds" },
		{ Stat = "Badges", Icon = "🏅", Label = "Badges" },
	} :: { { Stat: string, Icon: string, Label: string } },

	-- Story (StoryService, ideas.md #4). Intro on a fresh run (day 1, no harbor yet), once per join; then one radio log
	-- each time a harbor starts a new Act. Lines also go into the ship's log. The full story and what each Act reveals:
	-- docs/story.md. Every text is "evidence" with a date or a source; each beat ends with what to do next.
	-- TODO(brother): change any wording you like (keep each Text short: about 120 letters fits one cutscene shot).
	-- Goals card after the opening movie (99 Nights' black "Survive 99 Nights / Finding the missing children will help"
	-- card, brother A's screenshots 2026-12-09): lines fade in one by one on black. IntroGoals.client.
	-- Three lines only (brother A 2026-12-11: "too much text ... have only 3 lines"); was 5 (two small sub-lines).
	INTRO_GOALS = {
		{ Text = "Survive 100 days" },
		{ Text = "Sail east to find Mom ❤" },
		{ Text = "Find missing people to help you" },
	},
	-- "What happened" comic pop-up at the Dock (StoryBoard.client; brother A 2026-12-10, like 99 Nights' opening
	-- board). Image = a press photo of what happened (Blender stills, art/blender/scripts/real/storyboard.py + the
	-- warm, grainy grade in tools/storyboard_grade.py, a/story-board-2 2026-12-13; docs/assets.md); Text = one line
	-- under it, at most 8 words, <b>bold</b> for the key words. Same panels on the Dock's news wall (LobbyWorld).
	STORY_BOARD = {
		Title = "SUNNY BAY · WHAT REALLY HAPPENED",
		Panels = {
			{ Image = "rbxassetid://120894745564155", Text = "<b>Deepwell</b> drilled too deep, far out at sea." },
			{ Image = "rbxassetid://80062852860624", Text = "March 14: <b>the sea rose</b> over town." },
			{ Image = "rbxassetid://124848105862558", Text = "At night, floating junk <b>has eyes!</b>" },
			{ Image = "rbxassetid://78704248687646", Text = "Mom went east. Last boats: <b>DAY 100</b>!" },
		},
	},
	STORY_BOARD_SECONDS = 14, -- the Dock's "what happened" board closes by itself this long after its panels are in
	-- Start of a run (the boss 2026-12-13: "the countdown fades the screen black"): the dome's last FadeAt seconds
	-- darken the screen, fully black at 0; the Survive card (INTRO_GOALS) shows on the black for Seconds; the film
	-- starts as it ends. The black holds until the film (or the wake-up) is on screen, at most Timeout seconds.
	-- Lines = seconds between the card's lines. No moving and no menus while it is black.
	-- Coming round after the film (WakeBlink, fixes-9): until the wake-up starts, the lids flutter open a crack on a soft
	-- blurry glow. Period = seconds per try; Crack = open share at rest; Peek = extra on each try; Grow = more per second;
	-- Max = never wider than this; Haze = glow see-through (0 = solid).
	WAKE_FLUTTER = { Period = 1.9, Crack = 0.01, Peek = 0.09, Grow = 0.012, Max = 0.16, Haze = 0.2 },
	INTRO_CARD = { FadeAt = 2, Seconds = 3, Lines = 0.35, Timeout = 20 },
	INTRO_GOALS_SECONDS = 3, -- how long the card stays (tap to skip; was 6.5, brother A 2026-12-12: shorter scenes)
	GAME_TITLE = "100 Days in Sunny Bay", -- the game's name (brother A, 2026-12-09); shown as the intro's title card. Roblox page name = brothers at publish.
	GAME_TITLE_TAGLINE = "Day 1", -- small line above the title card
	STORY_INTRO_PANELS = { -- shown in order; Speaker = small name above the caption in the intro cutscene.
		-- Young kids play: Text = one idea, at most ~8 easy words (CLAUDE.md). The dated Speaker carries the evidence.
		{ Title = "EMERGENCY ALERT · March 14", Speaker = "Emergency alert · March 14", Text = "Quake at Deepwell! The sea is coming!" },
		{ Title = "News clip · flood day 40", Speaker = "Channel 6 news · flood day 40", Text = "Still rising. And some driftwood moves..." },
		{ Title = "Palm Street · 2:18 pm", Speaker = "Palm Street · 2:18 pm", Text = "The wave pulled you and Mom apart!" },
		{ Title = "Radio · flood day 366", Speaker = "Mom · Last City radio", Text = "It's Mom! Boats leave day 100. Sail east!" },
		{ Title = "A year later · your raft", Speaker = "Your raft", Text = "Grab, fish, build. Hit planks that move!" },
	},
	-- The opening movie (Cutscenes.Defs.Intro; story.md "The opening"). Brother A 2026-12-09: "a cut scene before there
	-- was water in the town, showing the town, climax to getting flooded, like they get home trying to rush to family
	-- and it happens, and ending is you walking up on the raft". Scenes, not clips: each has a stage (Place, else your
	-- raft spot; + Offset; facing Face, anchor space) and a Set that CutsceneSets builds once and plays over all its
	-- shots (it times its action to the cuts). The dry town is built high above the sea (Offset) so nothing of today's
	-- flooded map shows. The last scene is always your raft (stage = your spawn spot, -z = east); the title card goes
	-- before its last shot and the last frame is the game camera behind you.
	-- Shot: T = seconds, Cam = { from, to, lookAt [, lookTo] } in stage space (x right, y up, -z out to sea; with
	-- lookTo the camera pans while it moves), Fov = lens (small = close-up), Fx = "Past" (warm day) | "Shake" (quake
	-- + rumble) | "Alert" (red pulse + alarm), Speaker = the small dated line over the caption, Text <= ~8 easy words.
	-- The movie look while a cutscene set lives (CutsceneSets cinema()): auto-focus blur, richer colour, sharper shadows.
	-- Movie cars (Studio AI generate_mesh, see docs/assets.md): 1 sedan, 2 SUV, 3 pickup (Hank's), 4 Mo's ice cream truck.
	-- Front = -z. Size = studs in the movie (a person is about 5 tall).
	CUTSCENE_CARS = {
		{ Mesh = "118486900864888", Texture = "115550830576554", Size = Vector3.new(5.9, 4, 9.6), Yaw = 0 },
		{ Mesh = "98666155734904", Texture = "137148770913639", Size = Vector3.new(5.6, 6, 8.7), Yaw = 0 },
		{ Mesh = "81612292185511", Texture = "80968211646509", Size = Vector3.new(6.3, 6.25, 10.2), Yaw = 0 },
		{ Mesh = "134571873151507", Texture = "105164135140387", Size = Vector3.new(6.7, 9.4, 10.1), Yaw = 0 },
	},
	CUTSCENE_CINEMA = { NearBlur = 0.25, FarBlur = 0.4, FocusRadius = 22, Contrast = 0.1, Saturation = 0.12, ShadowSoftness = 0.08, Specular = 1, Diffuse = 1 },

	STORY_OPENING = {
		-- The flood, as a film (A-AI 2026-12-12, cinema-1; the boss: "more like a movie not explained, camera movements,
		-- first person views, walking, running, breathe, grunts, clothing, water, all sfx, with dialogue"). One set
		-- ("Flood", CineOpening.luau) plays the whole scene and drives its own camera (SetCam): shots, first-person views,
		-- head bob, handheld, slow motion at the wave, focus pulls, light per shot, every sound. Each shot here is only its
		-- length, its id (CineOpening looks the choreography up by Id) and the one line someone says in it (no narrator).
		-- Text = the spoken line (<= 8 easy words); Speaker = who says it (the small name); Cast = the voice when the
		-- name alone would pick the wrong one (Mom at home is not Mom on the radio); SayAt = seconds into the shot.
		{ Set = "Flood", SetCam = true, Offset = Vector3.new(0, 500, 0), Face = Vector3.new(0, 0, -1), Shots = {
			{ Id = "Open", T = 3.5 }, -- crane down over the beach into the low gold sun; gulls, surf, kids, piano
			{ Id = "Walk", T = 5, Line = "mo_hi", Speaker = "Mo", Text = "Peach is back. Don't tell your mama.", Say = "There's my favorite customer. ...Peach is back. Don't tell your mama I gave you extra.", SayAt = 0.4 }, -- your eyes: walking home past Mo's ice cream truck
			{ Id = "Mom", T = 3, Line = "mom_dinner", Speaker = "Mom", Cast = "MomHome", Text = "Hey, slowpoke! Supper's gettin' cold!", SayAt = 0.5 }, -- long lens on the porch, she dries a plate
			{ Id = "Ripple", T = 2.5 }, -- the glass shivers, the truck jingle warbles, silence; the rig light blinks
			{ Id = "Quake", T = 3 }, -- your eyes: the ground lurches, hands up, a grunt (you_quake_grunt)
			{ Id = "Phone", T = 3.8, Line = "phone_alert", Speaker = "Phone", Cast = "Alert", Text = "Tsunami warning. Move to high ground. Now.", Say = "Emergency alert. Tsunami warning. Move to high ground. Now.", SayAt = 0.3 },
			{ Id = "Recede", T = 4, Line = "joe_run", Speaker = "Grandpa Joe", Text = "That ain't right... Kid! RUN!", Say = "Lord. That ain't right. ... Kid! RUN!", SayAt = 0.7 }, -- music cuts out before his line
			{ Id = "Turn", T = 2, Line = "you_mom", Speaker = "You", Text = "Mom?!", SayAt = 0.7 }, -- close on your face
			{ Id = "Run", T = 4, Line = "mom_run", Speaker = "Mom", Cast = "MomHome", Text = "Baby! Don't look back! Don't-", SayAt = 1.6 }, -- your eyes: sprinting; she runs barefoot toward you
			{ Id = "Back", T = 2.5 }, -- your eyes: a look back over your shoulder at the wall of water (it takes Mo and the street)
			{ Id = "Gate", T = 2.6, Line = "mom_hand", Speaker = "Mom", Cast = "MomHome", Text = "Take my hand! I got you-", SayAt = 0.3 }, -- cut off by the wave
			{ Id = "Reach", T = 1.8 }, -- your eyes: your hand, hers, the wave's shadow
			{ Id = "Hit", T = 2.2 }, -- slow motion: the wave comes down between you; muffled roar, a thump
			{ Id = "Under", T = 3 }, -- your eyes: under water, tumbling, bubbles; you_surface_gasp as you come up
			{ Id = "Surface", T = 3.5, Line = "mom_goback", Speaker = "Mom", Cast = "MomHome", Text = "Turn around! My {child}'s out there!", Say = "No- NO! Turn around! My {child}'s out there!", SayAt = 0.6 }, -- far away, fighting the lifeguard
			{ Id = "Drift", T = 3 }, -- crane up in the rain: her boat one way, you on a door the other
		} },
		{ Set = "Black", Shots = { { T = 2, Text = "One year later", Silent = true } } }, -- a title card, not a voice
		-- Your raft today: a Coast Guard rescue boat (the Dock's boats) brings you alongside (whichever side of your raft
		-- is clear); you walk over a plank to your spot; title; then the camera lands behind you.
		{ Set = "Raft", Shots = {
			-- Mom on the Last City radio: the big why (docs/story.md "Mom's story"; brother A 2026-12-12 "Mix 1 and 2")
			-- trimmed 2026-12-13 (the boss: "some of the moms explaining it is too long"): 13.5 s -> 9.5 s, same facts
			-- 2026-12-13 the boss picked ElevenLabs "Take 1" (14.7 s): the shots follow her words, each caption is what she says
			-- right then (her pauses: "Day three sixty-five" ends ~4.7 s, "blanket" ~6.8 s, "hundred days" ~9.8 s)
			{ T = 5, Fov = 60, Line = "mom_radio", Speaker = "Mom · radio", Text = "It's me again. Day 365.",
				Say = "...It's me again. Day three sixty-five. I still have your blue blanket. Last boats go in a hundred days. I'm not leaving without you. ...Come east.",
				Cam = { Vector3.new(-30, 42, 70), Vector3.new(-20, 30, 52), Vector3.new(0, 0, 0), Vector3.new(0, 0, -4) } },
			-- the same call goes on (one take; these only change the caption, the camera keeps drifting in)
			{ T = 2.6, Fov = 60, Speaker = "Mom · radio", Text = "I still have your blue blanket.", Silent = true,
				Cam = { Vector3.new(-20, 30, 52), Vector3.new(-14, 22, 40), Vector3.new(0, 0, 0), Vector3.new(0, 0, -4) } },
			{ T = 2.8, Fov = 60, Speaker = "Mom · radio", Text = "Last boats go in a hundred days.", Silent = true,
				Cam = { Vector3.new(-14, 22, 40), Vector3.new(-9, 16, 30), Vector3.new(0, 0, 0), Vector3.new(0, 0, -4) } },
			{ T = 4.6, Fov = 60, Speaker = "Mom · radio", Text = "I'm not leaving without you. Come east.", Silent = true,
				Cam = { Vector3.new(-9, 16, 30), Vector3.new(-6, 12, 23), Vector3.new(0, 0, 0), Vector3.new(0, 0, -4) } },
			-- the rescuer tosses you (out cold) onto your raft (CutsceneSets builders.Raft); then the black "Survive" card
			-- (IntroGoals) and the wake-up (WakeBlink)
			-- the rescuer is Captain Lou (brother A 2026-12-11: "better personalized actors, a part of the story"): the
			-- shrimper who stayed afloat; you meet him again later at his swap boat.
			{ T = 5.5, Fov = 55, Line = "lou_raft", Speaker = "Captain Lou", Text = "She's been callin' every night, kid.", Say = "Ah, shoot, Lou. ... She's been callin' every night, kid. Somebody oughta answer.",
				Cam = { Vector3.new(14, 20, 34), Vector3.new(9, 13, 24), Vector3.new(0, 1, 0) } },
		} },
	},
	-- The opening's Glowjaw glimpse (CutsceneSets builders.Raft; the boss 2026-12-13): as Lou sails off, its red lure and
	-- dark shape slide across the water between your raft and his boat, then sink. After = seconds after you land (you have
	-- sat up and your eyes are on the boat by then); Seconds on screen; Toward = how far along the raft-to-boat line it
	-- crosses (0.6 = a bit nearer the boat, clear of the raft's fire and rails); Out = at least this many studs past the
	-- raft's edge; Length = studs it swims across; Back = share of Length that starts on the near side (0.5 = centred);
	-- Depth = studs under the surface; LureSize = lure studs; body segments; lure colour.
	STORY_GLOWJAW_GLIMPSE = { After = 1.5, Seconds = 3, Toward = 0.6, Out = 10, Length = 16, Back = 0.5, Depth = 0.3, LureSize = 2, Segments = 5, LureColor = Color3.fromRGB(255, 60, 50) },
	-- The flood film's craft (CineOpening.luau + CineSound.luau; A-AI 2026-12-12 cinema-1). Every number a director
	-- would tune: lenses, how hard the camera bobs and shakes, the light of each part, the mix, and every sound.
	-- Sounds: free Creator Store audio (Pro Sound Effects / APM licensed by Roblox for every game + a few community
	-- uploads), each listed in docs/assets.md. Pitch > 1 makes a grown-up breath sound like a kid.
	-- Recorded voice lines for the films (brothers' pick 2026-12-12: ElevenLabs takes, uploaded as audio). Line id ->
	-- "rbxassetid://..."; a line that changes with the player's avatar has _F / _M / _N takes (StoryWords). Empty =
	-- not recorded yet: the line is spoken by Roblox text-to-speech (Config.VOICES) as before, so the film works either
	-- way. Script, emotion and length of every line: docs/voice-lines-opening.md. Efforts (_gasp, _grunt) are optional:
	-- when empty, the film's breath/grunt sounds play instead.
	CINEMA = {
		Voice = {
			mo_hi = "rbxassetid://85912631579578",
			mom_dinner = "rbxassetid://139388812589347",
			phone_alert = "rbxassetid://87910480288524",
			joe_run = "rbxassetid://139972052312138",
			you_mom_F = "rbxassetid://73027123620471",
			you_mom_M = "rbxassetid://111611439541919",
			you_mom_N = "rbxassetid://93144291010623",
			mom_run = "rbxassetid://112974295290320",
			mom_hand = "rbxassetid://73990005950531",
			mom_goback_F = "rbxassetid://127804814722308",
			mom_goback_M = "rbxassetid://136468805682947",
			mom_goback_N = "rbxassetid://79432441893308",
			mom_radio = "rbxassetid://124537129014621",
			lou_raft = "rbxassetid://97254255763381",
			you_quake_grunt_F = "", you_quake_grunt_M = "", you_quake_grunt_N = "",
			you_surface_gasp_F = "", you_surface_gasp_M = "", you_surface_gasp_N = "",
			-- GoalTalk ElevenLabs v3 takes
			gt_mom_30 = "rbxassetid://136608392600119",
			gt_mom_70 = "rbxassetid://85631041947156",
			gt_mom_90 = "rbxassetid://93117443327816",
			gt_mom_99 = "rbxassetid://124242550752486",
			gt_lou_25 = "rbxassetid://138161295461343",
			gt_lou_50 = "rbxassetid://94216409098713",
			gt_lou_75 = "rbxassetid://72472173978800",
			gt_juno_mom = "rbxassetid://128996883405901",
			tk_tasha_1 = "rbxassetid://95118207639160",
			tk_tasha_2 = "rbxassetid://86339193572107",
			gt_told_you_F = "rbxassetid://112931035762405",
			gt_told_you_M = "rbxassetid://75017750436652",
			gt_told_you_N = "rbxassetid://87720497653961",
		},
		VoiceVolume = 1, -- recorded lines' level on the film's bus
		-- Recorded radio lines (a "· radio" speaker, or a GoalTalk Radio line) sound like a radio: band-pass Low..High Hz
		-- (AudioFilter high-pass + low-pass), a little Honk (dB at 800-2000 Hz), Drive (AudioDistortion 0..1), a static
		-- click in and out (CUTSCENE_SFX.Radio), and the music/effects dip (Config.VOICE_DUCK) while she talks.
		Radio = { Low = 350, High = 3200, Honk = 3, Drive = 0.15, Gain = 1.4 },
	},
	-- People on the way (GoalTalkService + GoalTalk.client; A-AI 2026-12-12, boss "Yes, build it"; lines and recording
	-- notes: docs/voice-lines-goal.md). Every line: Cast (Config.VOICES key; "Player" = the speaker's own kid voice,
	-- "Helper" = that helper's voice), Say (the whole line, spoken), Text (the caption, <= 8 words), Radio (static).
	-- A recorded take goes in CINEMA.Voice[<id>] (helper lines: <id>_<helper>, e.g. gt_found_hank); none = TTS.
	-- NPC bases (brother A 2026-12-13: "NPCs are able to have like complete bases made out of the same things that we
	-- are able to make ... they basically made the biome change in that location"). NpcBaseService builds them in every
	-- crew's town from the player build pieces (RaftService.BuildPieceOn: same floors, same addons), one thing per
	-- floor, no signs. First one: the traders' floating market by the Mall, where Pearl trades.
	-- Rafts: small rafts tied together. At = the raft's spot in cells from the market centre (a small gap of RaftGap
	-- studs is left between rafts, tied with rope); Day = the crew's RunDay it appears (the market grows over a run);
	-- Pieces = { x, z, Piece } per floor: Piece = a FLOOR_ADDONS name, "Lantern" (a lantern on that floor) or "" (empty
	-- floor). People: who stands where (GoalTalkService asks NpcBaseService.SpotFor; their prompts stay the same).
	-- npc-bases-2 (boss 2026-12-13 "yes"): four more, one of each per crew's town (Kinds = build order). More Piece
	-- names: "Torch" (a candle torch, lit at night), a MACHINES name (CrabTrap, Grill: the machine's look, no prompt).
	-- Area = how the water round it changes (NpcBaseService + NpcBaseLook.client): Gulls / Divers / Butterflies / Fish
	-- (animated on clients), Buoys, Barrels (clean water barrels), Greens (floating plants), Calm (a smooth pale disc),
	-- Oil (a dark oily disc), Wreck (floating junk), Barricades (a ring of floating log walls), FloatCandles (lit at
	-- night), FishingSpot (FishingService: bites come sooner and bigger fish inside Radius), Smoke (from the Grill),
	-- Guards (raiders: MimicService.SpawnGuard, the Raider Nest's own guards; dead ones come back at dawn).
	-- Sound = a looped sound from the base (Id, Volume, Range). Line = a rope from lamp to lamp hung with fish.
	NPC_BASES = {
		Enabled = true,
		Kinds = { "Market", "Helpers", "Fishers", "Chapel", "Raiders" },
		Market = {
			Place = "Mall", -- beside this place (ACT1_PLACES Name)
			Turn = 40, -- degrees round the place from its town-facing side, clear of Main Street from the gas station
			Gap = 40, -- studs of open water between the place's edge and the market's middle
			FallbackRadius = 60, -- place radius when its templates are missing (test place)
			RaftGap = 1.5,
			People = { Pearl = { Raft = "Stall", Cell = { 1, 0 } } },
			Rafts = {
				{ Name = "Stall", At = { 0, 0 }, Day = 1, Pieces = { { 0, 0, "UpperDeck" }, { 1, 0, "" }, { 0, 1, "Lantern" }, { 1, 1, "BeachChair" } } },
				{ Name = "Store", At = { -1, 0 }, Day = 1, Pieces = { { 0, 0, "RainCatcher" }, { 0, 1, "Lantern" } } },
				{ Name = "Garden", At = { 2, 0 }, Day = 1, Pieces = { { 0, 0, "Lantern" }, { 0, 1, "PalmPot" } } },
				{ Name = "Dock", At = { 0, 2 }, Day = 10, Pieces = { { 0, 0, "Planter" }, { 1, 0, "Lantern" } } },
				{ Name = "Porch", At = { -1, 2 }, Day = 25, Pieces = { { 0, 0, "Flamingo" } } },
			},
			Lantern = { Light = Color3.fromRGB(255, 200, 120), Range = 28, Brightness = 2.4 },
			-- string lights between the lanterns, lit at night only
			Bulbs = { PerString = 8, Size = 0.8, Sag = 1.8, Colors = { Color3.fromRGB(255, 120, 120), Color3.fromRGB(255, 220, 110), Color3.fromRGB(120, 210, 255), Color3.fromRGB(150, 255, 150) } },
			Music = { Id = "rbxassetid://1848260695", Volume = 0.3, Range = 70 }, -- APM "Breezy Hawaii" (already logged, assets.md)
			Boats = { Count = 2, Radius = 44, Lap = 120, Colors = { Color3.fromRGB(240, 110, 90), Color3.fromRGB(70, 170, 220) } }, -- small rowboats drifting round it; Lap = seconds a circle
		},
		-- Rescued helpers' rooftop homes by Seashell Apartments (the "WE STAYED" roofs): homes under joined upper decks,
		-- gardens, a rain catcher, a grill to cook on. The water round it turns green and alive.
		Helpers = {
			Place = "PalmettoCourts",
			Turn = -20, -- clear of the boardwalk / street routes (ACT1_ROUTES)
			Gap = 36,
			FallbackRadius = 60,
			RaftGap = 1.5,
			People = {},
			Rafts = {
				{ Name = "Home", At = { 0, 0 }, Day = 1, Pieces = { { 0, 0, "UpperDeck" }, { 1, 0, "UpperDeck" }, { 0, 1, "BeachChair" }, { 1, 1, "" } } },
				{ Name = "Garden", At = { 2, 0 }, Day = 1, Pieces = { { 0, 0, "Planter" }, { 0, 1, "Planter" } } },
				{ Name = "Water", At = { -1, 0 }, Day = 1, Pieces = { { 0, 0, "RainCatcher" }, { 0, 1, "Lantern" } } },
				{ Name = "Kitchen", At = { 0, 2 }, Day = 1, Pieces = { { 0, 0, "Grill" }, { 1, 0, "" } } },
				{ Name = "Garden2", At = { 2, 2 }, Day = 12, Pieces = { { 0, 0, "Planter" }, { 1, 0, "PalmPot" } } },
				{ Name = "Porch", At = { -1, 2 }, Day = 30, Pieces = { { 0, 0, "Flamingo" } } },
			},
			Lantern = { Light = Color3.fromRGB(255, 210, 140), Range = 24, Brightness = 2 },
			Sound = { Id = "rbxassetid://9112870623", Volume = 0.25, Range = 70 }, -- PSE "Seagulls 1" (already logged)
			Area = {
				Gulls = { Count = 3, Radius = 26, Height = 22 },
				Butterflies = { Count = 6, Radius = 16 },
				Greens = { Count = 8, Radius = 40 },
				Barrels = { Count = 3, Radius = 30 },
			},
		},
		-- The fishers' dock by the pier, where Tasha waits for her boys: a long dock, crab traps, a grill smoking the
		-- catch, a line of drying fish. Fish jump round it, birds dive, buoys mark the traps; fishing there is better.
		Fishers = {
			Place = "Pier",
			Turn = -60, -- clear of the boardwalk / street routes (ACT1_ROUTES)
			Gap = 34,
			FallbackRadius = 60,
			RaftGap = 1.5,
			People = { Tasha = { Raft = "Dock", Cell = { 1, 0 } } },
			Rafts = {
				{ Name = "Dock", At = { 0, 0 }, Day = 1, Pieces = { { 0, 0, "Lantern" }, { 1, 0, "" }, { 2, 0, "CrabTrap" } } },
				{ Name = "Traps", At = { 0, 1 }, Day = 1, Pieces = { { 0, 0, "CrabTrap" }, { 1, 0, "" }, { 2, 0, "Lantern" } } },
				{ Name = "Smoke", At = { -1, 0 }, Day = 1, Pieces = { { 0, 0, "Grill" }, { 0, 1, "BeachChair" } } },
				{ Name = "Shed", At = { 3, 0 }, Day = 8, Pieces = { { 0, 0, "RainCatcher" }, { 0, 1, "Lantern" } } },
				{ Name = "Point", At = { 1, 2 }, Day = 20, Pieces = { { 0, 0, "Flagpole" } } },
			},
			Lantern = { Light = Color3.fromRGB(255, 220, 150), Range = 24, Brightness = 2 },
			Line = { PerString = 5, Sag = 1.6, Colors = { Color3.fromRGB(200, 210, 220), Color3.fromRGB(240, 150, 90), Color3.fromRGB(170, 190, 200) } }, -- drying fish on a rope
			Sound = { Id = "rbxassetid://9112870701", Volume = 0.3, Range = 80 }, -- PSE "Seagulls 2" (already logged)
			Area = {
				Fish = { Count = 4, Radius = 34 },
				Divers = { Count = 2, Radius = 30, Height = 26 },
				Gulls = { Count = 2, Radius = 36, Height = 30 },
				Buoys = { Count = 6, Radius = 34, Colors = { Color3.fromRGB(240, 80, 60), Color3.fromRGB(255, 200, 60) } },
				FishingSpot = { Radius = 70, BiteMult = 0.6, Big = 1.5 }, -- bites x0.6 the wait; big fish weight x (1 + Big x Food/40)
			},
		},
		-- Sister Grace's raft chapel by the Seabreeze Hotel: an altar under a roof deck, chairs facing it, candle torches,
		-- a rain catcher. The water is calm and pale, floating candles glow at night, a soft calm tune hums.
		Chapel = {
			Place = "Gardens",
			Turn = 80, -- clear of the boardwalk / street routes (ACT1_ROUTES)
			Gap = 34,
			FallbackRadius = 60,
			RaftGap = 1.5,
			People = { ["Sister Grace"] = { Raft = "Chapel", Cell = { 0, 0 } } },
			Rafts = {
				{ Name = "Chapel", At = { 0, 0 }, Day = 1, Pieces = { { 0, 0, "UpperDeck" }, { 1, 0, "Torch" }, { 0, 1, "BeachChair" }, { 1, 1, "BeachChair" } } },
				{ Name = "Water", At = { -1, 0 }, Day = 1, Pieces = { { 0, 0, "RainCatcher" }, { 0, 1, "Torch" } } },
				{ Name = "Pews", At = { 0, 2 }, Day = 10, Pieces = { { 0, 0, "BeachChair" }, { 1, 0, "Torch" } } },
				{ Name = "Garden", At = { 2, 0 }, Day = 25, Pieces = { { 0, 0, "Planter" }, { 0, 1, "Torch" } } },
			},
			Lantern = { Light = Color3.fromRGB(255, 190, 110), Range = 20, Brightness = 1.8 },
			Sound = { Id = "rbxassetid://1845456667", Volume = 0.22, Range = 70 }, -- APM "Oceans Of Calm" (already logged)
			Area = {
				Calm = { Radius = 46, Color = Color3.fromRGB(150, 215, 235) },
				FloatCandles = { Count = 8, Radius = 30 },
				Butterflies = { Count = 3, Radius = 14 },
			},
		},
		-- The raiders' fort by the Batiste Shrimp Docks: log walls with spikes, a lookout tower, a burning drum, stolen
		-- rowboats tied round it. Oily dark water, junk floating, a smoke column, a ring of floating barricades, no
		-- birds or fish. Its guards are Raider Nest raiders (no new enemy); bosses never come here.
		Raiders = {
			Place = "ShrimpDocks",
			Turn = -80, -- clear of the boardwalk / street routes (ACT1_ROUTES)
			Gap = 40,
			FallbackRadius = 60,
			RaftGap = 1.5,
			People = {},
			Rafts = {
				{ Name = "Fort", At = { 0, 0 }, Day = 1, Pieces = { { 0, 0, "Lookout" }, { 1, 0, "Palisade" }, { 0, 1, "Gate" }, { 1, 1, "Grill" } } },
				{ Name = "Wall", At = { -1, 0 }, Day = 1, Pieces = { { 0, 0, "Palisade" }, { 0, 1, "Palisade" } } },
				{ Name = "Flag", At = { 2, 0 }, Day = 15, Pieces = { { 0, 0, "Palisade" }, { 0, 1, "Flagpole" } } },
				{ Name = "Tower2", At = { 0, 2 }, Day = 35, Pieces = { { 0, 0, "Palisade" }, { 1, 0, "Lookout" } } },
			},
			Lantern = { Light = Color3.fromRGB(255, 120, 60), Range = 24, Brightness = 2 },
			Rope = Color3.fromRGB(110, 90, 60),
			Moored = { { -14, 10, 80, Color3.fromRGB(240, 110, 90) }, { 30, -10, 10, Color3.fromRGB(70, 170, 220) }, { 6, 32, 100, Color3.fromRGB(250, 210, 80) } }, -- stolen rowboats: x, z (studs from the centre), yaw, colour
			Sound = { Id = "rbxassetid://1843756318", Volume = 0.25, Range = 90 }, -- APM "Low Drone 27" (already logged)
			Area = {
				Oil = { Radius = 62, Color = Color3.fromRGB(30, 34, 40) },
				Wreck = { Count = 10, Radius = 50 },
				Barricades = { Count = 8, Radius = 72 },
				Smoke = true,
				Guards = { Count = 2, Leash = 36, Windup = 0.9 },
			},
		},
	},

	GOAL_TALK = {
		Enabled = true,
		WordsPerSecond = 2.6, -- how long a line is held before the next one (plus Gap)
		Gap = 0.5,
		RescueDelay = 2, -- seconds after a freed helper reaches the raft before the exchange starts
		Helpers = { Hank = "hank", Rosa = "rosa", ["Coach Dale"] = "dale", ["Nurse June"] = "june", ["Grandpa Joe"] = "joe", Mo = "mo" },
		Exchanges = { -- one per rescue, picked at random: told / find out / already know / doubt
			{ "gt_told_q", "gt_told_you", "gt_told_a" },
			{ "gt_found" },
			{ "gt_knew" },
			{ "gt_doubt" },
		},
		Radio = { [25] = "gt_lou_25", [30] = "gt_mom_30", [40] = "gt_juno_mom", [50] = "gt_lou_50", [70] = "gt_mom_70",
			[75] = "gt_lou_75", [90] = "gt_mom_90", [99] = "gt_mom_99" }, -- RunDay -> the call that day
		RadioDelay = 6, -- seconds into the day before the call
		PromptDistance = 12, -- talk / trade prompt reach
		TradeDistance = 18, -- the server refuses a Give from further away
		WarnRange = 28, -- a warner speaks when you pass this close (once per day each)
		TipPinSeconds = 600, -- a trader's map pin stays this long
		-- Who stands where: Place = Config.ACT1_PLACES Name (they stand on its highest roof, where people really waited),
		-- Look = NpcLooks name, Kind = Talker | Trader | Warner.
		People = {
			{ Name = "Sister Grace", Look = "Townie3", Voice = "Talk_Grace", Place = "Gardens", Kind = "Talker", Lines = { "tk_grace_1", "tk_grace_2" } },
			{ Name = "Ray", Look = "Townie4", Voice = "Talk_Ray", Place = "FireStation", Kind = "Talker", Lines = { "tk_ray_1", "tk_ray_2" } },
			{ Name = "Uncle Dwayne", Look = "Townie1", Voice = "Talk_Dwayne", Place = "Suburbs", Kind = "Talker", Lines = { "tk_dwayne_1", "tk_dwayne_2" } },
			{ Name = "Tasha", Look = "Townie2", Voice = "Talk_Tasha", Place = "Pier", Kind = "Talker", Lines = { "tk_tasha_1", "tk_tasha_2" } },
			{ Name = "Old Earl", Look = "Old Gus", Voice = "Talk_Earl", Place = "Clinic", Kind = "Talker", Lines = { "tk_earl_1", "tk_earl_2" } },
			{ Name = "Pearl", Look = "Townie5", Voice = "Talk_Pearl", Place = "Mall", Kind = "Trader", Wants = "Fish", Icon = "🐟", Ask = "tr_pearl_ask", Tips = { "Loot" } },
			{ Name = "Marcus", Look = "Townie6", Voice = "Talk_Marcus", Place = "WaterPark", Kind = "Trader", Wants = "WaterBottle", Icon = "💧", Ask = "tr_marcus_ask", Tips = { "Night", "Loot" } },
			{ Name = "Deb", Look = "Townie3", Voice = "Talk_Deb", Place = "GasStation", Kind = "Warner", Warns = "Storm" },
			{ Name = "Tony", Look = "Townie1", Voice = "Talk_Tony", Place = "SuperMart", Kind = "Warner", Warns = "Raiders" },
		},
		LootIcon = "💰",
		-- Less repeating (a/npc-voices): a talker who has told you all their Lines says a short "I know you" line after
		-- that; a trader asks once a day, then AgainLines; thanks / no come from a bag (LinePicker, never twice in a row).
		KnownLines = { "tk_known_1", "tk_known_2", "tk_known_3", "tk_known_4" },
		AgainLines = { "tr_again_1", "tr_again_2" },
		ThanksLines = { "tr_thanks_mom", "tr_thanks_2", "tr_thanks_3" },
		NoLines = { "tr_no", "tr_no_2" },
		Lines = {
			gt_told_q = { Cast = "Helper", Say = "Where you headed, kid?", Text = "Where you headed, kid?" },
			gt_told_you = { Cast = "Player", Say = "East. My mom's waiting.", Text = "East. My mom's waiting." },
			gt_told_a = { Cast = "Helper", Say = "The Last City? Heard they got boats... Count me in.", Text = "Heard they got boats... Count me in." },
			gt_found = { Cast = "Helper", Say = "That your mama on the radio? ...Then we best get movin'.", Text = "Your mama on the radio? Let's move." },
			gt_knew = { Cast = "Helper", Say = "You're goin' for the boats too, huh? Day one hundred. Everybody knows.", Text = "The boats, huh? Day 100. Everybody knows." },
			gt_doubt = { Cast = "Helper", Say = "A hundred days on a raft? ...Fine. Somebody's gotta keep you alive.", Text = "Fine. Somebody's gotta keep you alive." },
			gt_lou_25 = { Cast = "Lou", Radio = true, Say = "Quarter way, kid. She's still callin' every night.", Text = "Quarter way. She's still callin'." },
			gt_lou_50 = { Cast = "Lou", Radio = true, Say = "Halfway. Don't you quit on her.", Text = "Halfway. Don't you quit on her." },
			gt_lou_75 = { Cast = "Lou", Radio = true, Say = "Three quarters. I can almost see you from here.", Text = "Three quarters. Almost see you." },
			gt_juno_mom = { Cast = "Juno", Radio = true, Say = "Your mom came by the radio room again. Asked if anybody's seen a kid on a raft. I said yes.", Text = "Your mom asked about you. I said yes." },
			gt_mom_30 = { Cast = "Mom", Radio = true, Say = "You're doing it, baby. Seventy days. I'm right here.", Text = "You're doing it, baby. Seventy days." },
			gt_mom_70 = { Cast = "Mom", Radio = true, Say = "Thirty days... they're loading the first boats. I told them to wait for you.", Text = "Thirty days. I told them to wait." },
			gt_mom_90 = { Cast = "Mom", Radio = true, Say = "Ten days. Please hurry. I watch the water every morning.", Text = "Ten days. Please hurry." },
			gt_mom_99 = { Cast = "Mom", Radio = true, Say = "Tomorrow... I'll be on the dock. I'm not getting on without you.", Text = "Tomorrow. I'll be on the dock." },
			tk_grace_1 = { Cast = "Talk_Grace", Say = "My preacher says it's the end times... the Lord's comin' back.", Text = "My preacher says it's the end times." },
			tk_grace_2 = { Cast = "Talk_Grace", Say = "Whatever it is, baby, we look after each other till it's done.", Text = "We look after each other till it's done." },
			tk_ray_1 = { Cast = "Talk_Ray", Say = "End times nothin'. That oil rig did this.", Text = "End times nothin'. That oil rig did this." },
			tk_ray_2 = { Cast = "Talk_Ray", Say = "They drilled where they shouldn't. I welded on that rig. I heard it groanin'.", Text = "I welded on that rig. It groaned." },
			tk_dwayne_1 = { Cast = "Talk_Dwayne", Say = "They knew. Why else build a wall a year early?", Text = "They knew. Why build a wall early?" },
			tk_dwayne_2 = { Cast = "Talk_Dwayne", Say = "Ask yourself who's dry right now. Then ask who paid for it.", Text = "Who's dry right now? Who paid for it?" },
			tk_tasha_1 = { Cast = "Talk_Tasha", Say = "I just want to know my kids are dry somewhere.", Text = "I just want my kids dry somewhere." },
			tk_tasha_2 = { Cast = "Talk_Tasha", Say = "If you see two boys in red life vests... tell 'em Mama's on the pier.", Text = "Two boys, red vests. Mama's on the pier." },
			tk_earl_1 = { Cast = "Talk_Earl", Say = "Seen floods. Never seen water that glows.", Text = "Seen floods. Never water that glows." },
			tk_earl_2 = { Cast = "Talk_Earl", Say = "Somethin' came up from way down deep. Fish know it. They swim away.", Text = "Somethin' came up from way down deep." },
			tr_pearl_ask = { Cast = "Talk_Pearl", Say = "Got a fish for an old lady? I know things.", Text = "Got a fish? I know things." },
			tr_marcus_ask = { Cast = "Talk_Marcus", Say = "Trade you a bottle of water for what I saw?", Text = "Water for what I saw?" },
			tr_pearl_loot = { Cast = "Talk_Pearl", Say = "There's a stash nobody's touched. I marked it on your map.", Text = "A stash nobody's touched. On your map." },
			tr_marcus_loot = { Cast = "Talk_Marcus", Say = "Saw a building nobody's been in yet. I marked it on your map.", Text = "Nobody's been in there. On your map." },
			tr_marcus_night = { Cast = "Talk_Marcus", Say = "Tonight's gonna be bad. Light your fire early.", Text = "Tonight's gonna be bad. Fire early." },
			tr_no = { Cast = "Trader", Say = "Come back when you got somethin'.", Text = "Come back when you got somethin'." },
			tr_thanks_mom = { Cast = "Trader", Say = "Go get your mama, kid.", Text = "Go get your mama, kid." },
			tr_thanks_2 = { Cast = "Trader", Say = "Thanks, kid. You be safe.", Text = "Thanks, kid. Be safe." },
			tr_thanks_3 = { Cast = "Trader", Say = "Come see me tomorrow, kid.", Text = "Come see me tomorrow." },
			tr_no_2 = { Cast = "Trader", Say = "Nothin' to trade? Maybe tomorrow.", Text = "Nothin' to trade? Maybe tomorrow." },
			tr_again_1 = { Cast = "Trader", Say = "Back again? Got it for me?", Text = "Back again? Got it?" },
			tr_again_2 = { Cast = "Trader", Say = "Still lookin' to trade, kid?", Text = "Still lookin' to trade?" },
			tk_known_1 = { Cast = "Trader", Say = "Hey again, kid.", Text = "Hey again, kid." },
			tk_known_2 = { Cast = "Trader", Say = "Stay safe out there.", Text = "Stay safe out there." },
			tk_known_3 = { Cast = "Trader", Say = "Good to see you, kid.", Text = "Good to see you, kid." },
			tk_known_4 = { Cast = "Trader", Say = "Still here. Still waitin'.", Text = "Still here. Still waitin'." },
			wn_deb_storm = { Cast = "Talk_Deb", Say = "Sky's goin' green. Storm tonight. Tie everything down.", Text = "Storm tonight. Tie everything down." },
			wn_deb_calm = { Cast = "Talk_Deb", Say = "Quiet night tonight. Get some sleep, kid.", Text = "Quiet night tonight. Get some sleep." },
			wn_tony_raid = { Cast = "Talk_Tony", Say = "Saw boats with their lights out past the pier. Watch your stuff tonight.", Text = "Boats with lights out. Watch your stuff." },
			wn_any_mom = { Cast = "Trader", Say = "You're the one goin' east? Then be careful out there.", Text = "Goin' east? Be careful out there." },
		},
	},
	CINE_OPENING = {
		FpFov = 74, -- your eyes' lens (a little wide, like a real head-height camera)
		Bob = { Walk = { Rate = 1.9, Up = 0.09, Side = 0.05, Roll = 0.6 }, Run = { Rate = 3.1, Up = 0.24, Side = 0.11, Roll = 1.6 } }, -- steps/s, studs, degrees
		Handheld = { Calm = 0.15, Tense = 0.45, Danger = 1 }, -- camera-operator sway strength per mood (1 = running from a wave)
		SlowMo = 0.25, -- speed of the world while the wave comes down (Hit shot)
		WalkSpeed = 5, RunSpeed = 13, -- studs per second you move through the shots
		-- Mo's ice cream truck in the Walk shot (stage studs; the truck's long side along the street). Window = studs from
		-- the truck's centre to its serving-window side (+x faces the street); Floor = how high Mo stands inside it.
		-- Yaw = math.pi turns the truck round if its window is on the other side.
		MoTruck = { X = -13, Z = -8, Yaw = 0, Window = 3.35, Floor = 1.6 },
		-- The tsunami (CineOpening "The wave"; the boss 2026-12-13: "look like a curve and like an actual tsunami ... all
		-- be like actually like water"). One curved wall of water drawn as thin glass strips along a smooth side profile:
		-- sloped back, rounded crest, a lip that curls forward with Curl, a hollow face, foam (Snow) at the lip and toe.
		-- Strips = strips per curve (Lite = phones with LiteMode). Colors: Deep at the foot, Sea = the town's sea tiles,
		-- Lit = the light through the crest. Transparency/Reflectance = the glass of the back and crest; FaceMaterial = the
		-- face (big glass reads as sky, so the face is glossy Ice in water colours). Foam = the white water picture that
		-- scrolls up the face (ScrollUp studs/s) and inland on the flood (ScrollIn). Spray/FoamRate = particles a second.
		-- Kick = camera shake when it crashes (Hit), on top of the handheld.
		-- Scale (the boss 2026-12-13 "way higher"): x the old heights (30 tall at most: below the 38-stud condo); 2.35 =
		-- about 70 tall, nearly twice the condo and 7 ice cream trucks high.
		-- Solid wall (fixes-9, "reads like a band across the sky"): FaceDark = the face's colour low down (dark, so it reads
		-- as a mass of water); Thick = strip thickness (thick strips overlap, no gaps); Foot = the rolling tube of white water
		-- where it meets the street, as a share of its height; Mist/LiteMist = veil particles a second over the face and
		-- crest that hide the strip edges.
		Wave = { Scale = 2.35, Strips = 9, LiteStrips = 5, Thick = 2.6, Deep = Color3.fromRGB(14, 70, 125), Sea = Color3.fromRGB(32, 128, 180),
			Lit = Color3.fromRGB(80, 185, 200), FaceDark = Color3.fromRGB(8, 42, 84), FoamColor = Color3.fromRGB(240, 250, 255), Transparency = 0.03, Reflectance = 0.06, FaceMaterial = Enum.Material.Ice,
			Foam = "rbxassetid://81255514047351", FoamStuds = 24, FoamAlpha = 0.72, ScrollUp = 9, ScrollIn = 7,
			Spray = 160, LiteSpray = 50, FoamRate = 90, Kick = 3.2, Foot = 0.1, Mist = 45, LiteMist = 12 },
		-- Mo's last moment (the boss 2026-12-13): he runs from his truck late, looks back on "What the-" and the wave takes
		-- him. Leave = seconds into the Run shot he jumps down and runs; HitAt = seconds
		-- into the Back shot the wave reaches him (his speed is worked out from it); Look = seconds into Back his head turns.
		-- What the wave hits (CineOpening; the boss 2026-12-13): PalmBend = degrees a palm bends and holds; HousePush =
		-- studs a house's pieces wash inland; Riders = things carried in the front at once (Lite = phones); Splashes = foam
		-- bursts alive at once; LiteReach = phones only move things this far from Palm Street (studs); SoundGap = seconds
		-- between two cracks of the same kind.
		WaveHits = { PalmBend = 38, HousePush = 26, Riders = 36, LiteRiders = 12, Splashes = 10, LiteSplashes = 4, LiteReach = 60, SoundGap = 0.18 },
		-- Enabled = false (the boss 2026-12-13: "forget about that"): Mo runs from his truck with everyone at FleeSpeed
		-- studs/s and the wave takes him like everything else in its path (CineOpening "What the wave hits").
		Mo = { Enabled = false, FleeSpeed = 4.5, Leave = 3, HitAt = 1.55, Look = 0.55 },
		Music = { Calm = 0.5, Swell = 0.6, Warble = 0.8, Sad = "rbxassetid://9045879216", SadVolume = 0.5 }, -- "Yet the Sun Rose (30c)", APM: strings after the wave
		BusVolume = 1, DuckUnderLine = 0.55, -- the film's sounds dip to this share while someone speaks
		UnderCutoff = 650, -- Hz: under water everything above this is muffled (AudioFilter low-pass)
		-- The place's air (CineSound.Space): reverb decay (s) and wet level (dB) so sounds sit in the shot's space.
		Spaces = { Street = { Decay = 0.7, Wet = -20 }, Beach = { Decay = 0.4, Wet = -28 }, Under = { Decay = 2.2, Wet = -8 }, Sea = { Decay = 0.3, Wet = -30 } },
		Falloff = { [0] = 1, [15] = 0.7, [60] = 0.3, [200] = 0.08, [500] = 0 }, -- 3D sound level by distance (studs)
		-- Light per part of the film. Clock = the sun's hour (low = long gold light and rim-lit faces, brother A wants a
		-- sunset feel before the wave; the dated logs in the world still say 2:14 pm, the light is a film choice:
		-- docs/decisions.md). Tint/Brightness/Contrast/Saturation = colour grade; Haze = extra Atmosphere density.
		Light = {
			Golden = { Clock = 17.3, Tint = Color3.fromRGB(255, 226, 190), Brightness = 0.02, Contrast = 0.14, Saturation = 0.18, Haze = 0.05, Bloom = 0.9 },
			Storm = { Clock = 18.4, Tint = Color3.fromRGB(170, 185, 205), Brightness = -0.16, Contrast = 0.2, Saturation = -0.3, Haze = 0.25, Bloom = 0.3 },
			Under = { Clock = 17.3, Tint = Color3.fromRGB(90, 170, 175), Brightness = -0.12, Contrast = 0.05, Saturation = -0.1, Haze = 0.4, Bloom = 0.6 },
			Haze = { Tint = Color3.fromRGB(255, 240, 225), Brightness = 0.03, Contrast = 0.06, Saturation = 0.02, Haze = 0.18, Bloom = 0.6 }, -- morning on the raft
		},
		-- Name = { Id, Volume, Pitch (speed), Loop }. Played on the film's own bus (CineSound): a low-pass for under water,
		-- a dip under dialogue.
		Sounds = {
			Beach = { Id = "rbxassetid://9112747329", Volume = 0.55, Loop = true }, -- PSE "Beach Florida 7": promenade, distant surf, kids
			Gulls = { Id = "rbxassetid://9112870701", Volume = 0.8, Loop = true }, -- PSE "Seagulls 2"
			BreathCalm = { Id = "rbxassetid://8258601891", Volume = 0.35, Pitch = 1.15, Loop = true }, -- "Breathing_Sound_Light" (Tipic_faker)
			BreathRun = { Id = "rbxassetid://8258601662", Volume = 0.6, Pitch = 1.2, Loop = true }, -- "Breathing_Sound_Heavy" (Tipic_faker)
			BreathPanic = { Id = "rbxassetid://94952921557556", Volume = 0.6, Pitch = 1.15, Loop = true }, -- "BreathingFast" (Elitefrags20mobile)
			Gasp = { Id = "rbxassetid://9114029937", Volume = 0.8, Pitch = 1.15 }, -- PSE pained gasp: the sharp breath in
			Cough = { Id = "rbxassetid://9116461348", Volume = 0.55, Pitch = 1.3 }, -- PSE "Man Coughs": water out of your lungs
			Grunt = { Id = "rbxassetid://9120417632", Volume = 0.6, Pitch = 1.1 }, -- PSE effort grunt
			GruntBig = { Id = "rbxassetid://9125651619", Volume = 0.6, Pitch = 1.1 }, -- PSE short yell: the hit
			Cloth = { Id = "rbxassetid://136224586361044", Volume = 0.45 }, -- "Clothes Movement" (IzZDEMONZzI): one rustle
			ClothLoop = { Id = "rbxassetid://79022491459208", Volume = 0.35, Loop = true }, -- "Cloth Sounds": clothes flapping as you run
			Bag = { Id = "rbxassetid://9113678230", Volume = 0.35, Loop = true }, -- PSE "Camera Movement, shuffling in bag": your backpack bouncing
			Rumble = { Id = "rbxassetid://9112775165", Volume = 1 }, -- PSE "Earthquake Rumble 1"
			RigBoom = { Id = "rbxassetid://9113169432", Volume = 0.8 }, -- PSE "Artillery Distant": the rig bursts far out at sea
			CarAlarm = { Id = "rbxassetid://9113719335", Volume = 0.25, Loop = true }, -- PSE "Car Alarm Exterior Van Yelp"
			Buzz = { Id = "rbxassetid://75568314388208", Volume = 0.7 }, -- "Device Vibrate" (SmugLtAwesome)
			Alert = { Id = "rbxassetid://9114024787", Volume = 0.3 }, -- PSE "Damage Zone Alarm 2": every phone
			Screams = { Id = "rbxassetid://9118842685", Volume = 0.3 }, -- PSE "Scream Pass Bys 2": people running past
			Roar = { Id = "rbxassetid://9117143192", Volume = 0.2, Pitch = 0.55, Loop = true }, -- PSE "Ocean Surf 1", slowed: the wave building
			Surf = { Id = "rbxassetid://9126201551", Volume = 0.5, Pitch = 0.8, Loop = true }, -- PSE heavy surf: the wall of water close
			Crash = { Id = "rbxassetid://9120585530", Volume = 1, Pitch = 0.4 }, -- PSE big splash, very slow: the wave comes down
			Thunk = { Id = "rbxassetid://9119481909", Volume = 0.8, Pitch = 0.6 }, -- PSE "Splash Thunking Impact": you go under
			Under = { Id = "rbxassetid://9112889917", Volume = 1.2, Loop = true }, -- PSE "Underwater Ambience 1"
			Bubbles = { Id = "rbxassetid://9113604121", Volume = 0.6 }, -- PSE underwater bubbles
			Heart = { Id = "rbxassetid://9043365842", Volume = 0.7, Loop = true }, -- APM "Heartbeat 02 96BPM"
			Emerge = { Id = "rbxassetid://9126173160", Volume = 0.8 }, -- PSE "Water Burst Out Of Liquid": you break the surface
			Rain = { Id = "rbxassetid://9112794265", Volume = 0.6, Loop = true }, -- PSE "Heavy Rain 1"
			Thunder = { Id = "rbxassetid://9120018411", Volume = 0.7 }, -- PSE "Thunder Distant Rumble 1"
			Drips = { Id = "rbxassetid://74812895572921", Volume = 0.4, Loop = true }, -- "Water Droplets": wet clothes dripping
			Lap = { Id = "rbxassetid://9120572331", Volume = 0.8, Loop = true }, -- PSE "Water Lap Small Waves 1": waves on the raft
			Engine = { Id = "rbxassetid://9112750448", Volume = 0.5, Loop = true }, -- PSE "Bow Wash Slow Trolling": Captain Lou's boat
			WetFall = { Id = "rbxassetid://9113481033", Volume = 0.7 }, -- PSE "Body Fall Wet Tile": landing soaked on the planks
			WoodCrack = { Id = "rbxassetid://9120964780", Volume = 0.6 }, -- PSE "Wood Splinter 1": trees and houses giving way to the wave
			Glass = { Id = "rbxassetid://132457128699700", Volume = 0.55 }, -- "glass_shatter_07": windows bursting
			Metal = { Id = "rbxassetid://9118269934", Volume = 0.5, Pitch = 0.7 }, -- PSE hollow metal hit, low: cars and lamp posts
			-- Boss origin scenes (a/boss-origins, CineOrigins): the same game sounds, on the film's bus.
			TugHorn = { Id = "rbxassetid://9119077419", Volume = 0.6 }, -- PSE ship horn: Tootsie's TOOT
			BusHorn = { Id = "rbxassetid://9113467357", Volume = 0.5, Pitch = 1.5 }, -- Lou's horn, higher: a bus honk
			Claws = { Id = "rbxassetid://9113957586", Volume = 0.6 }, -- PSE crab claw clicks (also keys rattling, pitched up)
			Hiss = { Id = "rbxassetid://95722591785076", Volume = 0.5 }, -- lizard hiss / propane hiss
			Creak = { Id = "rbxassetid://125221257614505", Volume = 0.5 }, -- ElevenLabs SFX v3 raft creak
			Growl = { Id = "rbxassetid://9113980319", Volume = 0.6 }, -- PSE giant crab monster growl
			Splash = { Id = "rbxassetid://9120585252", Volume = 0.6 }, -- PSE big splash
			Knock = { Id = "rbxassetid://9113225986", Volume = 0.8, Pitch = 0.7 }, -- deep thud: something knocking on the hull
			FireWhoosh = { Id = "rbxassetid://9114446852", Volume = 0.7 }, -- PSE fire whoosh
			Zap = { Id = "rbxassetid://76772371343860", Volume = 0.5, Pitch = 1.1 }, -- ElevenLabs SFX v3 lightning crack
			Glow = { Id = "rbxassetid://9116394876", Volume = 0.6, Pitch = 0.6 }, -- PSE magic chime, low: the Hollow glow pulses
		},
	},
	STORY_RADIO = { -- [Act] = radio log heard when that Act begins at a harbor. Text = what happened and why; Next = what to do;
		-- Text / Next: one idea, at most ~8 easy words each (young kids). Log = the ship's log line (under ~110 letters)
		[2] = { Title = "Radio log · day 101", Text = "That scoreboard was a mimic from Deepwell!", Next = "Downtown next. Watch out at night!", NextCrew = "Downtown next, crew. Stick together!", Log = "Day 101, Juno: the mimics come from the Deepwell hole. Downtown is next." },
		[3] = { Title = "Radio log · day 201", Text = "Strange lights? Not ours. Stay away!", Next = "Sail past the airport. Keep going!", NextCrew = "Sail past the airport, crew!", Log = "Day 201, Juno: the east harbor is lost. Strange lights are not ours." },
		[4] = { Title = "Radio log · day 301", Text = "Hungry crews raid other crews now.", Next = "Guard your raft. The port is next!", NextCrew = "Guard your raft, crew. Port next!", Log = "Day 301, Juno: hungry crews raid crews. Guard your raft. The port is next." },
		[5] = { Title = "Radio log · day 401", Text = "Deepwell built our wall. Gates open for all!", Next = "100 days left. Sail east!", NextCrew = "100 days left. Sail east, crew!", Log = "Day 401, Juno: Deepwell built the wall. The gates are open. 100 days left." },
	},
	STORY_LOG_PREFIX = "Radio: ", -- ship's log line = prefix + the beat's Log (fallback: Title)
	STORY_RADIO_SECONDS = 12, -- a broadcast card closes itself after this long (click closes it sooner)
	STORY_REPLAY_COOLDOWN = 2, -- seconds between "Replay" requests from one player

	-- Story cutscenes (StoryService plays Cutscenes "Intro" / "ActII".."ActV" through CutsceneService; the panels and
	-- radio card above are the fallback when there is no raft or character to point the camera at).
	STORY_CUTSCENE_READ_SPEED = 15, -- caption letters a player reads per second (sets each shot's length)
	STORY_CUTSCENE_MIN_SHOT = 2.5, -- shortest story shot, seconds (was 4; brother A 2026-12-12 "scenes shouldn't take that long")
	STORY_CUTSCENE_MAX_SHOT = 5, -- longest story shot, seconds (was 8)
	STORY_RADIO_SPEAKER = "Juno · Last City radio", -- name above the radio line in the Act cutscenes
	STORY_INTRO_GATHER = 1, -- seconds the opening waits for crewmates landing in the same moment, so the crew watches it together
	STORY_INTRO_WAIT = 10, -- seconds the intro waits for the player's raft/character before falling back to panels

	-- Rescued pet (PetService, ideas.md #13). Now and then a gull stranded on a crate drifts past a raft where someone
	-- has no pet; hook it (F) to rescue it. It perches over your raft and every so often flies out to fetch the
	-- nearest floating debris for you. K sends it right away. Not saved yet (session only).
	-- TODO(brother): pet skins could be a fair Robux item (ideas.md #13); a dog too? Not built.
	PET_RESCUE_INTERVAL = 90, -- seconds between rescue rolls for each raft
	PET_RESCUE_CHANCE = 0.5, -- chance per roll that a stranded gull drifts in (daytime only)
	PET_PERCH_HEIGHT = 7, -- studs above the raft core where the gull sits
	PET_FETCH_INTERVAL = 35, -- seconds between fetch trips on its own
	PET_FETCH_RANGE = 60, -- studs from the perch: farthest debris it will go for
	PET_FETCH_AT_NIGHT = false, -- false = the gull stays perched at night (mimics are out)
	PET_FLY_SPEED = 16, -- studs per second
	PET_FETCH_MAX_SECONDS = 12, -- a trip out longer than this is given up (it flies back empty)
	PET_SEND_COOLDOWN = 15, -- seconds between K presses that send it out
	-- The gull fishes (brother A 2026-12-10): on a trip it dives for a fish instead of junk this often (always when no
	-- junk is near). Each Gull Training level multiplies the weight of a fish by (1 + RarityBoost * level) ^ rank, rank
	-- = 0 Common .. 4 Legendary (RARE_ITEMS), so training makes rare fish likelier.
	-- Boss 2026-12-11: "birds get too much fish and shouldnt auto go in bag they drop it near you". Chance was 0.5 and
	-- every dive caught one; now Chance 0.25 and a dive catches a fish only Catch of the time (cloud Claude's pick, not
	-- tested). The fish is dropped loose DropNear studs from its owner (remove DropNear = into the bag like before).
	-- Boss 2026-12-14: "it give us like so many ... it needs to just give us fish ... and drop it near us". OnlyFish =
	-- no junk trips (junk went straight into the bag as mystery items); a fish at most Every seconds apart and at most
	-- Max per Window seconds (1200 s = about one game day). The fish is the rod's own fish item and lies as a real fish.
	PET_FISH = { OnlyFish = true, Every = 180, Max = 4, Window = 1200, Chance = 0.25, Catch = 0.6, DropNear = 3, Range = 35, RarityBoost = 0.7, MaxLevel = 3 },
	-- The gull brings its catch to you (brother A's queue "the gull's catch"): carrying something, it flies to Above
	-- studs over its owner (Near studs counts as there; it gives up and drops after BackSeconds), drops it with a
	-- happy flap for HappySeconds (PetLook.client) and the item pops with a sparkle (ItemPop).
	PET_GIFT = { Above = 4, Near = 3, BackSeconds = 14, HappySeconds = 1.4 },
	-- A lively gull (brother A 2026-12-09: "bird isn't stationary, it talks too sometimes, have it do an action while
	-- not doing anything"): while perched it hops about the deck, circles the raft, rides your shoulder or hovers, a few
	-- seconds each; now and then it says a short line that fits the moment (shown as a bubble over it).
	-- Brother A 2026-12-10: "bird sits on shoulder when not working, as much": the shoulder is its main resting spot
	-- and it stays there longer (x PET_SHOULDER_STAY); hops/circles/hovers are short breaks.
	PET_IDLE_WEIGHTS = { Hop = 0.15, Circle = 0.1, Shoulder = 0.65 }, -- the rest = Hover
	PET_SHOULDER_STAY = 2.5,
	PET_SHOULDER_OFFSET = Vector3.new(0.8, 2.25, 0.15), -- right, up, back from your HumanoidRootPart (R15 shoulder top ~ 0.7, 1.37)
	PET_SHOULDER_SCALE = 0.6, -- the look shrinks while it sits there (at full PET_LOOK.Scale it's bigger than your head)
	PET_IDLE_MIN = 5, -- seconds per idle action, at least
	PET_IDLE_MAX = 11,
	PET_CIRCLE_RADIUS = 20,
	PET_FOLLOW_DISTANCE = 60, -- studs from the raft core: further than this, the gull follows its owner and fetches there
	PET_FOLLOW_HEIGHT = 7,
	-- Pet gull look (PetLook.client, detail pass row 63; looks only, PetService's block gull stays as the real thing,
	-- hidden on each client). Body = Studio AI gull with wings folded { MeshId, TextureId, size in mesh studs }, beak
	-- points -Z like the server gull (8000 tris max). Wings = which BIRD_LOOKS kind lends its flapping wings while it
	-- flies (Out / Back / Circle / Hover); folded away while it hops or rides a shoulder. Scale = size in game.
	-- Empty Body id = the old blocks.
	PET_LOOK = {
		Body = { "84623822364539", "107709975036999", Vector3.new(1.144, 1.6, 1.666) },
		Scale = 1.8,
		Wings = "Gull",
		WingScale = 1.5,
		FlapSpeed = 9, -- radians per second of flap
		-- Life (2026-12-11 creature life pass): on the deck it hops every HopEvery seconds and cocks its head; when it
		-- takes off it beats its wings hard for TakeOff seconds; in the air it banks into turns (Bank degrees max).
		HopEvery = { 2, 5 }, Hop = 0.6, HeadCock = 25, TakeOff = 0.8, Bank = 30,
	},
	PET_TALK_MIN = 50, -- seconds between gull calls (boss 2026-12-14: "it should just talk like once in a while")
	PET_TALK_MAX = 110,
	PET_TALK_TEXT = 0.15, -- share of those moments that show a tiny bubble; the rest are a real gull call (PET_CALL)
	-- The gull's own voice (Pet.client): a 3D AudioEmitter on the bird plays AUDIO_SFX.Gull takes (PSE "Seagull
	-- Squawks") at a normal in-world level, quieter with distance (Falloff: studs -> level). Drop = when it drops a fish.
	PET_CALL = { Volume = 0.7, DropVolume = 0.9, Pitch = { 0.95, 1.15 }, Falloff = { [0] = 1, [12] = 0.8, [40] = 0.35, [90] = 0.1, [140] = 0 } },
	PET_LINES = {
		Idle = { "Fish?", "Sail east!" },
		Night = { "Stay close!" },
		Hungry = { "Eat fish!", "Drink!" },
		Water = { "Swim back!" },
		Fetch = { "Fish!" },
	} :: { [string]: { string } },
	PET_REQUEST_COOLDOWN = 0.5, -- seconds between any "Pet" requests from one player

	-- The water goes down each Act (WaterLevelService, ideas.md #14). The server sets Player attribute "WaterStage"
	-- (1 = Act I, one per Act; the next one already on harbor day). The client draws a sea surface at deck height
	-- and a drowned city on both sides of the raft lane; each stage the city rises WATER_DROP_PER_STAGE studs out
	-- of the water and shows the old waterline stains. Each player sees their own crew's stage. Nothing collides.
	-- TODO(brother): real Terrain water + swimming, real ruin models (docs/art-needed.md).
	-- Swimmable sea (SeaService, brother A 2026-12-09 "all water should be swimmable"): real terrain water from the
	-- server over every raft slot and every place (+ margin), the Dock harbour, and every flat part named water/sea/pool.
	SEA_MARGIN = 800, -- studs of open water past the farthest place (a/map-wide: was 350; ~1.5x the sailable world)
	SEA_LOBBY_HALF = Vector2.new(320, 240), -- half size (X, Z) of the Dock's harbour water around LOBBY.Origin
	SEA_PART_DEPTH = 10, -- studs of water under a water part's top (pools, fountains, harbour parts)
	WATER_SHOW_SEA = true, -- false = no sea surface part (if the place gets real water)
	WATER_SURFACE_OFFSET = -0.7, -- 2026-12-10 (brother A: "raft should float on water, not too much water on them"): was -0.3, waves washed over the deck -- studs from RAFT_DECK_Y to the sea surface
	WATER_SEA_CENTER_X = 1000, -- the sea is 3x3 tiles of 2048 studs around this X (rafts sit along +X, z = 0)
	WATER_DROP_PER_STAGE = 14, -- studs the water goes down at each new stage
	WATER_DROP_SECONDS = 25, -- how long one drop takes on screen (snaps on join)
	WATER_RUIN_COUNT = 0, -- drowned towers at random spots: off (brother A 2026-12-09: "random blocks in water"; buildings stand only in the places of ACT1_PLACES)
	WATER_RUIN_SEED = 1953, -- same city for everyone
	WATER_RUIN_X_MIN = -1400, -- towers spread along X between these
	WATER_RUIN_X_MAX = 3400,
	WATER_RUIN_NEAR = 260, -- studs from the raft lane (z = 0) to the nearest towers
	WATER_RUIN_FAR = 1100, -- ... and to the farthest
	WATER_RUIN_PEAK_MIN = -50, -- tower top vs the sea in Act I (below 0 = still under; shows up in a later Act)
	WATER_RUIN_PEAK_MAX = 45,
	WATER_RUIN_DEPTH = 140, -- studs of tower under the Act I sea (keep it above the total drop)

	-- Bottles between servers (BottleService, ideas.md #15). N opens the bottle panel: pick one PRESET message
	-- (no free text, so it is safe for every age), pay BOTTLE_COST and throw it. It goes to other servers through
	-- MessagingService (and to this server's pool); there it drifts past a raft as debris item "Bottle" and the
	-- player who hooks it reads the note, signed only with the sender's Act and day (no names).
	-- When no player bottle is waiting, now and then an old bottle from before the flood drifts in instead.
	-- TODO(brother): change any wording you like. Only add to the END of BOTTLE_MESSAGES (servers send the index).
	BOTTLE_MESSAGES = {
		"Keep going. The Last City is real.",
		"We lost our raft twice. Build walls before night.",
		"The fish bite best at dawn.",
		"Something wears a plank's face at night. Don't trust a lone plank.",
		"Our crew made it past day 100. You can too.",
		"Hello from another raft! You are not alone out here.",
		"Rope is rare. Hook every coil you see.",
		"If you find this, wave at the next gull for us.",
		"Drink before you're thirsty. Eat before you're hungry.",
		"The water is going down. We saw rooftops today.",
		"Good luck, sailor.",
		"We named our raft after this bottle. Pass it on.",
	},
	-- Only story and tip bottles (brother A 2026-12-11: "remove random bottles not apart of story, and that aren't
	-- tips ... and remove the bottle tab on ui"): players no longer throw preset bottles to other servers. The notes
	-- below drift in instead: story notes from before and after the flood, and tip notes written by other survivors.
	BOTTLE_PLAYER_THROWS = false,
	BOTTLE_OLD_MESSAGES = { -- story notes, then tip notes (BottleService picks one at random)
		"Day 3 of the rain. The radio says stay home. We're going to the roof.",
		"Day 30. To whoever finds this: the north towers held longest. Head east.",
		"Day 9. Mum, we got on the ferry. Don't wait for us at the station.",
		"Day 12. The sirens stopped. Only the gulls now.",
		"If the water comes for the city, the city will float. That's what Dad says.",
		"Day 41. Built a raft from doors. Feels like a house that forgot its walls.",
		"Day 2. Dad works for the Deepwell. He says the quake was not their fault. He won't look at me.",
		"Day 55. Something that looked like a crate followed our boat all night. In the morning it was gone.",
		-- tips (a survivor's advice)
		"TIP: Drink every day! Put a Rain Catcher on your raft and it fills with water.",
		"TIP: Build walls before night. Things climb aboard in the dark.",
		"TIP: A plank that floats alone at night might be a mimic. Hook it from far away.",
		"TIP: Cook your fish on the fire. Raw fish makes you sick.",
		"TIP: Keep the fire going. Feed it planks and it keeps the dark away.",
		"TIP: Rescue the missing people. They help on your raft, even in boss fights!",
	},
	BOTTLE_COST = { Plastic = 1 }, -- items one throw costs (an empty plastic bottle)
	BOTTLE_THROW_COOLDOWN = 120, -- seconds between throws by one player
	BOTTLE_REQUEST_COOLDOWN = 0.5, -- seconds between any "Bottle" requests from one player
	BOTTLE_TOPIC = "DW_Bottles_v1", -- MessagingService topic (change the version if the payload changes)
	BOTTLE_POOL_MAX = 40, -- bottles a server keeps waiting to drift in (oldest dropped first)
	BOTTLE_SPAWN_INTERVAL = 60, -- seconds between drift-in rolls for each raft
	BOTTLE_SPAWN_CHANCE = 0.5, -- chance per roll that a waiting player bottle drifts in
	BOTTLE_OLD_CHANCE = 0.3, -- chance per roll of a story/tip bottle (was 0.15 when thrown player bottles came too)
	BOTTLE_MAX_PER_RAFT = 1, -- bottles drifting near one raft at a time

	-- Scenery spawner (Scenery.client.luau, docs/map.md §2). Client display only: clones MapScenery templates of the
	-- raft's Act (ReplicatedStorage.MapTemplates, Player attribute "WaterStage") and drifts them past the raft along
	-- the current, on both sides of the lane. Local to each player (workspace.SceneryView); nothing collides.
	SCENERY_ENABLED = false, -- drifting decor off (brother A 2026-12-09: "still random blocks in water"; pieces spawned as plain blocks before their meshes loaded). The sea has the places + islands of ACT1_PLACES and hookable debris.
	SCENERY_EVERY = 14, -- seconds between new pieces (±30% random); was 22 before "Fill the world"
	SCENERY_MAX = 24, -- pieces drifting at once for one player (phones: keep it low; kit pieces are 4-12 parts)
	SCENERY_DRIFT_SPEED = 1.2, -- studs per second; slow so far scenery reads as the raft sailing, not the sea flowing
	SCENERY_SPAWN_DISTANCE = 420, -- studs up-current of the raft core where a piece appears (removed as far down-current)
	SCENERY_LANE_CLEAR = 60, -- no part of a piece comes closer than this to the raft's lane (the current's line through the core)
	SCENERY_NEAR_MIN = 70, -- "Near" pieces: studs from the lane to the piece's edge
	SCENERY_NEAR_MAX = 120,
	SCENERY_FAR_MIN = 150, -- "Far" pieces (the drowned city starts at WATER_RUIN_NEAR = 260)
	SCENERY_FAR_MAX = 240,
	SCENERY_PREWARM = 14, -- pieces already on the way when you join (so the sea isn't empty at first)
	SCENERY_SET_PIECE_PAUSE = 900, -- no new pieces while a placed Landmark / Harbor is this close to the raft core
	-- Fill the world (Scenery.client.luau + SceneryKit.luau, art-style.md rule 10: every view from the raft shows >= 3
	-- things). Kit = code-built placeholder pieces for any Act (barrels, crates, tyres, buoys, lighthouse, wreck,
	-- bridge pylon, billboard). Clusters = a few pieces close together on one side, open water between them.
	SCENERY_KIT = true, -- mix the kit pieces in with the place's MapScenery templates
	SCENERY_PLACE_TEMPLATES = false, -- drift MapScenery buildings (roofs, school...) past too? No: they stand in their place now (ACT1_PLACES)
	SCENERY_KIT_ONLY = { "KitBarrels", "KitCrates", "KitTyres", "KitBuoyRed", "KitBuoyGreen", "KitPalms", "KitBoat" }, -- only floating things drift; no lighthouse/pylon/billboard/roofs at random spots
	SCENERY_PLACE_GAP = 20, -- studs drifting pieces keep from a place's footprint (they never float through a building)

	-- Raft station looks (B-AI, Studio AI generate_mesh): SupplyBenchService puts the mesh on the floor at the
	-- station's spot and hides the block parts named in Hide. Prompts, colliders, fire and boards stay on the blocks.
	-- Size = the mesh size in studs; Yaw = turn in degrees; Tilt = 0 or 90 (stands up a mesh that was generated lying
	-- on its back; then Size.Z is its height); Lift = extra height. Mesh "" = keep the blocks.
	STATION_MESHES = {
		Workbench = {
			Mesh = "rbxassetid://121642531356816", -- NanoBanana 3 -> Blender 3D PBR Workbench
			Texture = "rbxassetid://99133157428408",
			Size = Vector3.new(4.83, 5.60, 2.57),
			Yaw = 0,
			Tilt = 0,
			Lift = 0,
			Hide = { "Workbench", "BenchLeg", "Saw", "SawHandle", "Hammer", "HammerHead" },
		},
		Shredder = {
			Mesh = "rbxassetid://109739904981594", -- NanoBanana 3 -> Blender 3D PBR Shredder
			Texture = "rbxassetid://72690320639946",
			Size = Vector3.new(3.81, 6.02, 3.57),
			Yaw = 0,
			Tilt = 0,
			Lift = 0,
			Hide = { "Shredder", "ShredStripe", "Hopper", "HopperMouth", "Chute" },
		},
		Campfire = {
			Mesh = "rbxassetid://116490191982951", -- NanoBanana 3 -> Blender 3D PBR Campfire + Tripod
			Texture = "rbxassetid://111437583439084",
			Size = Vector3.new(6.2, 6.0, 6.2),
			Yaw = 0,
			Tilt = 0,
			Lift = 0,
			Hide = { "FireStone", "FireLog" },
		},
	} :: { [string]: { Mesh: string, Texture: string, Size: Vector3, Yaw: number, Tilt: number, Lift: number, Hide: { string } } },

	-- Studio AI meshes for kit pieces (SceneryKit.dressMeshes, art pass part 7). Key = "KitModel/PartName": every part
	-- with that name in that kit Model becomes the mesh (loaded once per client; plain part if it fails). Size = mesh
	-- size (default: the part's size, cylinders turned upright); Offset = mesh centre from the piece's Root (default:
	-- the part's place); Hide = other parts of that Model the mesh replaces. Remove an entry to go back to parts.
	SCENERY_KIT_MESHES = {
		["KitBarrels/Barrel"] = { Mesh = "rbxassetid://122071241721029", Texture = "rbxassetid://99560809295538" },
		["KitCrates/Crate"] = { Mesh = "rbxassetid://91416495125237", Texture = "rbxassetid://136060734039313" },
		["KitTyres/Tyre"] = { Mesh = "rbxassetid://123952389112123", Texture = "rbxassetid://139304107666695" }, -- part 8
		["KitTyres/Ring"] = { Mesh = "rbxassetid://116359666114546", Texture = "rbxassetid://103102959123506" },
		["KitBuoyRed/Float"] = { -- whole buoy (float + lattice tower); the Blink lamp stays on top
			Mesh = "rbxassetid://73614550504452",
			Texture = "rbxassetid://102756443378062",
			Size = Vector3.new(3.8, 7.6, 3.5),
			Offset = Vector3.new(0, 3.4, 0),
			Hide = { "Mast", "Cage" },
		},
		["KitBuoyGreen/Float"] = {
			Mesh = "rbxassetid://82388493938343",
			Texture = "rbxassetid://133876642365423",
			Size = Vector3.new(6.1, 7.6, 5.9),
			Offset = Vector3.new(0, 3.4, 0),
			Hide = { "Mast", "Cage" },
		},
		-- Drowned beach town (2026-12-09, brother A "improve the surroundings"): roof, palm tops, a sunk fishing boat.
		["KitRoof/Body"] = { Mesh = "rbxassetid://104970195057429", Texture = "rbxassetid://118857412533823" },
		["KitRoofFar/Body"] = { Mesh = "rbxassetid://104970195057429", Texture = "rbxassetid://118857412533823" },
		["KitPalms/Body"] = { Mesh = "rbxassetid://118291011122939", Texture = "rbxassetid://70549197429062" },
		["KitBoat/Body"] = { Mesh = "rbxassetid://122560026834133", Texture = "rbxassetid://103047826687415" },
	} :: { [string]: { Mesh: string, Texture: string?, Size: Vector3?, Offset: Vector3?, Hide: { string }? } },
	SCENERY_EDGE_MIN = 38, -- "Edge" pieces (small floating clutter): studs from the lane; debris spawns within +-25
	SCENERY_EDGE_MAX = 55,
	SCENERY_CLUSTER_CHANCE = 0.45, -- chance a new Near/Any/Far piece brings company on the same side
	SCENERY_CLUSTER_EXTRA = 2, -- most extra pieces in one cluster (Near/Any only)
	SCENERY_NIGHT_START = 18.3, -- ClockTime when scenery lamps light up (buoys and lighthouse blink)
	SCENERY_NIGHT_END = 6,
	-- Nightfall on phones: lamps switch on a few per frame instead of all in one frame (Scenery.client, RoadsView.client).
	NIGHT_LAMPS_PER_FRAME = 4,
	SCENERY_GULLS = 6, -- gulls circling over scenery by day (3 parts each)
	SCENERY_VIEW_RANGE = 700, -- studs: farthest piece counted in the SceneryView "InView" test attribute

	-- HUD compass strip (Compass.client.luau, design.md §8). Client display only: a strip under the day counter that
	-- scrolls with the camera heading and marks the way to the Last City and the next harbor (both ahead, up-current)
	-- with days left (from RunDay, ACT_LENGTH_DAYS, TOTAL_DAYS). "East" = against DEBRIS_CURRENT_DIRECTION (story: "Sail east").
	COMPASS_ENABLED = true, -- back on (brother A 2026-12-10: "what happened to compass"); was off 2026-12-09 (place icons only on the map)
	COMPASS_WIDTH = 420, -- pixels
	COMPASS_HEIGHT = 40, -- pixels (place icons and N/E/S/W)
	COMPASS_TOP = 8, -- screen pixels from the very top (brother A 2026-12-09: compass first, day under it, all higher)
	DAY_PILL_TOP = 56, -- screen pixels: the day pill sits right under the compass
	DISCOVERY_CHECK_SECONDS = 1, -- how often the server checks who reached a new place (DiscoveryService)
	DISCOVERY_FEED_TOP = 120, -- screen pixels: the crew "found a place" lines, top right
	DISCOVERY_FEED_SECONDS = 7,
	BOSS_BAR_TOP = 122, -- screen pixels: boss name + health bar, top centre (BossBar.client)
	BOSS_DIFFICULTY_NEAR = 160, -- studs: the small difficulty stars show this close to a boss
	NAME_SHOW_SECONDS = 15, -- the place name under the day shows this long when you arrive, then fades

	-- Place markers (PlaceMarkers.client.luau; brother A 2026-12-09): an icon + distance over every place and the raft,
	-- seen at any distance, hidden once you are there. Display only.
	MARKERS_ENABLED = true,
	MARKER_SIZE = 40, -- pixels
	MARKER_LIFT = 14, -- studs above the top of the place
	MARKER_DEFAULT_TOP = 30, -- studs, when the place model isn't loaded yet
	MARKER_HOME_ICON = "🏠", -- (unused: the home marker is a drawn orange-green house, HomeIcon.luau)
	MARKER_HOME_LIFT = 22, -- studs above the deck
	MARKER_HOME_HIDE = 45, -- studs: the raft marker hides when you are this close
	COMPASS_VIEW_DEGREES = 160, -- degrees of heading the strip shows edge to edge

	-- HUD mobile buttons (MobileHud.client.luau, design.md §8). Client display only, touch devices: action buttons
	-- in an arc around Roblox's jump button (same paths as the keys, via HudBus actions) and the right-edge menus
	-- folded into one expandable button. The server still checks every request.
	MOBILE_HUD_ENABLED = true,
	-- Aim assist for touch and controller players (AimAssist.client; never with mouse and keyboard). Range: studs
	-- within which the nearest enemy gets the ring and the turn (hit ranges are 9 to 12). TurnSeconds: how long the
	-- turn toward it takes when you swing. Display and facing only; the server still checks every hit.
	AIM_ASSIST = { Enabled = true, Range = 16, TurnSeconds = 0.15, RingPixels = 34 },
	MOBILE_HUD_BUTTON_SIZE = 64, -- pixels, action buttons (Roblox's jump button is 70 on phones, 120 on tablets)
	MOBILE_HUD_ARC_GAP = 18, -- pixels between the jump button's edge and the arc of action buttons
	MOBILE_HUD_MENU_SIZE = 52, -- pixels, the menu button and each menu entry
	MOBILE_HUD_CAST_RANGE = 0.7, -- 0..1 of FISH_CAST_RANGE: touch casts this far straight ahead of the camera
	-- Phone layout pass (brother A 2026-12-12, phone play-test: "too big, overlapping and crowded"). A "short" screen is
	-- judged by the viewport height, never by TouchEnabled (a landscape phone is ~360-430 high). Display only.
	UI_PHONE = {
		ShortHeight = 500, -- px: a viewport lower than this gets the phone layout
		InfoScaleDiv = 640, -- HUD read-only pieces (cards, bars, counters) scale = height / this ...
		InfoScaleMin = 0.6, -- ... but never below this
		ButtonScaleMin = 0.7, -- buttons you tap (tool bar, action arc) never go below this (thumb size)
		PanelFitY = 0.8, -- a full panel fills at most this much of a short screen's height ...
		PanelFitX = 0.7, -- ... and width (the side buttons stay in view)
		PanelFitYBig = 0.86, -- the same on a PC / tablet screen
		PanelFitXBig = 0.94,
		CloseMinPx = 48, -- a panel's X is at least this big on screen (a thumb)
		PanelOrder = 45, -- an open panel's ScreenGui draws above every HUD piece (cutscenes are 50)
		BackdropDim = 0.55, -- the dark layer behind an open panel (tap it to close the panel)
		ToastSeconds = 1.1, -- a short toast (gull, finds): pop, blink once, fade
		ToastGap = 8, -- px above the tool bar
		CueSizeShort = 30, -- px: edge cues (Help!, home) on a short screen (40 on a PC)
		MarkerScaleShort = 0.72, -- world markers (❗, 💀, home) on a short screen
		CentreFade = { X = 0.16, Y = 0.3, Low = 0.55 }, -- markers inside this ellipse round the player fade to `Low`
		HudFade = 0.75, -- a marker over a HUD piece fades to this (it also draws under the HUD)
		RaftPromptReach = 7, -- studs: raft prompts on touch (one bench, fire or shredder at a time)
		TapReach = 6, -- studs: a tap on a thing that is not the shown prompt only uses it this close
	},

	-- Random event (RandomEventService, ideas.md #8). When and which: Config.EVENTS below (a small one every 2-3 crew
	-- days, a big one about every 10). These are the Fog / Storm / Tanker numbers.
	EVENT_START_DELAY = 30, -- seconds after dawn the day's event check happens (a day is DAY_SECONDS long)
	EVENT_WARNING_SECONDS = 8, -- warning edge cue (EdgeWarn) before the event starts
	EVENT_FOG_SECONDS = 75, -- fog of mimics: how long the fog lasts
	EVENT_FOG_MIMICS = 3, -- mimics that come out of the fog (daylight); still-alive ones sink when it lifts
	EVENT_FOG_MIMIC_GAP = 15, -- seconds between them
	EVENT_FOG_DISTANCE = 70, -- studs you can see in the fog (client)
	EVENT_STORM_SECONDS = 60, -- storm length
	EVENT_STORM_WAVE_GAP = 6, -- seconds between waves
	EVENT_STORM_WAVE_DAMAGE = 15, -- each wave hits one raft piece that is not the core (Foundation has 100)
	EVENT_STORM_WASHUP = 6, -- debris pieces that wash up by the raft when the storm ends
	EVENT_TANKER_SECONDS = 60, -- a fuel tanker drifts past for this long
	EVENT_TANKER_DISTANCE = 55, -- studs sideways from the raft core where it passes
	EVENT_TANKER_PASS_LENGTH = 320, -- studs it travels while passing
	EVENT_TANKER_CRATES = 4, -- loot crates that float off it (debris item "Crate")
	EVENT_CRATE_SIDE = 18, -- studs sideways from the raft core where the crates float
	EVENT_CRATE_UPSTREAM = 80, -- crates drop while the tanker is this far (or less) up-current of the raft
	EVENT_CRATE_LOOT = { Scrap = 3, Plastic = 3, Rope = 1 }, -- items one crate gives
	-- Way more events (2026-12-11, brother A "way more events"; RandomEventService picks, SeaEventsService runs the new
	-- ones). One event at a time per raft. Each raft keeps two shuffled bags (raft attributes EventBagSmall /
	-- EventBagBig): a kind comes back only after every other kind of its bag had a turn. Weight = copies in the bag.
	EVENTS = {
		FirstDay = 2, -- the first small event can come on this crew day
		SmallEvery = { 2, 3 }, -- crew days from one small event to the next (min, max)
		BigFirstDay = 8, -- the first big event
		BigEvery = { 9, 11 }, -- crew days from one big event to the next
		Small = { Fog = 1, Storm = 1, LowTide = 1, ColdSnap = 1, RadioCall = 1, JellyBloom = 1, Gulls = 1, OilSlick = 1,
			DropGoneWrong = 1, TollBoat = 1, PowerBack = 1, LouStuck = 1 },
		Big = { Tanker = 1, DriftHouse = 1, LightFlyover = 1, Waterspout = 1, ParadeFloat = 1 },
		RewardRaftReach = 400, -- studs: crewmates further than this from the raft core get no share of a crew reward
		-- Every "Ring" / Stop / Start / Closest below is studs out from the raft's EDGE (SeaEventsService.raftReach), so
		-- nothing rises, stops or spawns under a big raft.
		-- Low tide morning: the sea pulls back and drowned things rise a bit out of the water, each with a loot sack.
		LowTide = {
			Seconds = 100,
			Spots = 4, -- things that rise (car roof, house roof, bus stop...)
			Ring = { 12, 45 }, -- studs out from the raft's edge
			Rise = 5, -- studs they come up
			RiseSeconds = 8,
			Loot = { { Scrap = 2 }, { Plastic = 2, Coins = 3 }, { Rope = 1 }, { Coins = 6 } }, -- one table per spot, in turn
		},
		-- Cold snap: a chilly blue morning; iguanas go stiff (IguanaService.SetCold) and are easy to catch.
		ColdSnap = {
			Seconds = 90,
			Radius = 900, -- studs from the raft core: iguanas this close are stiff
			IguanaSpeedMult = 0.2, -- a stiff iguana wanders this much slower
			HitRangeMult = 1.6, -- and can be bonked from further away
			CatchCoins = 4, -- coins for each stiff iguana you knock down
		},
		-- Drifting house (big): a whole house floats past, stops by the raft, then sinks. Search its rooms.
		DriftHouse = {
			Seconds = 140, -- the whole pass: drift in, stay, sink
			InSeconds = 25, -- drifting in
			SinkSeconds = 35, -- the last seconds it sinks
			From = 170, -- studs up-current where it appears
			Stop = 32, -- studs from the raft's edge to the house's centre where it stops (porch + ramp reach ~24 of them)
			SinkDepth = 24, -- studs it goes down before it is gone (deeper than the house is tall: the roof goes under)
			SearchSeconds = 1, -- hold the Search prompt this long
			Rooms = { -- one search spot per room
				{ Name = "Fridge", Loot = { Coins = 8, Plastic = 2 } },
				{ Name = "Dresser", Loot = { Rope = 1, Scrap = 2 } },
				{ Name = "ToyBox", Loot = { Coins = 12 } },
			},
		},
		-- Radio call: the raft radio crackles, a stranded helper calls from out at sea (CampService.Strand).
		RadioCall = {
			Seconds = 150, -- the call and its marker last this long (the helper waits on after it, on the MISSING board)
			Ring = { 100, 160 }, -- studs out from the raft's edge
		},
		-- Jelly bloom (at dusk): glowing jellyfish drift round the raft. Touching one stings; hook or net them.
		JellyBloom = {
			Seconds = 100,
			DuskClock = 16.6, -- waits for this hour (Lighting.ClockTime) before the warning
			Count = 8, -- jellies out at once
			Ring = { 4, 26 }, -- studs out from the raft's edge where they appear
			MaxSpawns = 16, -- jellies in one bloom at most (caught ones come back until then)
			StingRange = 3.5, -- studs from a jelly: a swimmer is stung
			StingDamage = 4,
			StingCooldown = 1.5, -- seconds between stings on one player
			CatchCoins = 3, -- coins for each jelly you hook or net
			Size = 2.6, -- studs across the bell
		},
		-- Gulls circling: a flock circles one spot; under the water there sits a crate.
		Gulls = {
			Seconds = 100,
			Ring = { 40, 90 }, -- studs out from the raft's edge
			Depth = 4, -- studs under the surface the crate sits
			Loot = { Coins = 10, Scrap = 2, Rope = 1 }, -- everyone on the raft gets it
			Birds = 6, -- (client) gulls in the flock; half in LiteMode
		},
		-- Oil on the water: a dark slick drifts at the raft. Boats are slow in it. Light it far away (needs a Torch).
		OilSlick = {
			Seconds = 100,
			Start = 110, -- studs out from the raft's edge where it appears (up-current)
			Closest = 30, -- it drifts toward the raft but its centre stops this far out from the raft's edge
			Radius = { 10, 28 }, -- studs: it spreads from the first to the second over the event
			Mult = 0.45, -- boat top speed inside it (BoatSim.SlickMult)
			SafeGap = 30, -- studs between the slick's edge and the raft's edge needed for a safe flash
			FlareDamage = 25, -- lit too close: every raft piece within the flash takes this
			Coins = 12, -- lit safely: everyone on the raft gets this
			Needs = "Torch", -- the item you need in your bag to light it
		},
		-- The next 7 (SeaEventsMoreService; story.md "Things the sea does").
		-- Drop gone wrong: the wind blows a supply drop (SupplyDropService) far off, sometimes onto a roof.
		DropGoneWrong = {
			Seconds = 170, -- covers the fall (SUPPLY_DROP.FallSeconds) and the wait (LifeSeconds); then it sinks
			RoofRing = { 70, 260 }, -- studs out from the raft's edge: a map roof (tag IguanaSpot) this far can catch it
			RoofChance = 0.7, -- a roof is used when there is one in reach this often
			RoofMaxHeight = 45, -- studs over the sea: higher roofs are skipped (a kid must be able to climb up to it)
			Ring = { 120, 200 }, -- else it lands on the water this far out (sometimes on a code-built half-sunk roof)
			Wind = 110, -- studs the wind pushes it sideways while it falls
		},
		-- Toll boat: two raiders (Soggies) in old causeway toll vests park a barge with a gate arm near the raft.
		-- Pay the bucket, beat them, or sneak to their junk net behind the boat out of the lamp's light.
		TollBoat = {
			Seconds = 160,
			From = 170, -- studs up-current where it appears
			InSeconds = 18,
			LeaveSeconds = 10, -- it motors off at the end (or once paid / beaten)
			Stop = 36, -- studs from the raft's edge to the barge's middle
			Toll = { Plastic = 2 }, -- what the bucket wants (cheap)
			PayLoot = { Plank = 3, Scrap = 2 }, -- paid: they cut their junk net loose for the whole crew
			FightLoot = { Coins = 15, Scrap = 3, Rope = 1 }, -- both beaten: their cash box, for the whole crew
			SackLoot = { { Coins = 4 }, { Scrap = 2 }, { Plastic = 2, Coins = 2 } }, -- sneaking: one sack each, to the grabber
			RaiderLine = "Soggy", -- MutantService line and stage of the two raiders
			RaiderStage = 1,
			Raiders = 2,
			LampRange = 46, -- studs: how far their lamp's light reaches
			LampHalfAngle = 26, -- degrees each side of the beam's middle
			LampSweep = 55, -- degrees it swings each side of the raft
			LampSpeed = 0.55, -- radians of swing per second
			ThrowEvery = 2.6, -- seconds between bottles while someone stands in the light
			ThrowSeconds = 1.1, -- a bottle's flight (time to step away)
			ThrowRadius = 4.5, -- studs: where it lands, this close = hit
			ThrowDamage = 6,
		},
		-- Light flyover (big, at dusk): a Deep Lights saucer crosses the sky and sweeps its beam over the raft. Anyone in
		-- the beam without a roof over them (or under the water) floats up and drops. Hidden all through = coins.
		LightFlyover = {
			Seconds = 85,
			DuskClock = 17.2, -- waits for this hour (Lighting.ClockTime)
			Height = 55, -- studs over the sea
			From = 360, -- studs away where it comes from / goes to
			InSeconds = 14,
			HoverSeconds = 22, -- sweeping the raft
			OutSeconds = 14,
			BeamRadius = 9,
			CoverRay = 60, -- studs up: anything solid over you this close is cover
			LiftSeconds = 2.4, -- you float up this long, then drop
			HideCoins = 10, -- everyone on the raft never caught by the beam
			Orbs = 3, -- glowing deep glass it drops as it leaves
			OrbCoins = 6,
			OrbRing = { 6, 24 }, -- studs out from the raft's edge
		},
		-- Waterspout (big): a twisting spout crosses the water past the raft. Too close = tossed; it flings junk out.
		Waterspout = {
			Seconds = 75,
			PassSeconds = 62, -- crossing the whole way
			Length = 460, -- studs it travels
			Gap = { 8, 18 }, -- studs between its path and the raft's edge at the closest
			Radius = 10, -- studs: a swimmer or boat this close is tossed
			Height = 80,
			TossDamage = 5,
			TossCooldown = 3,
			FlingNear = 110, -- studs from the raft's edge: while this close it flings junk
			FlingEvery = 2.2,
			FlingMax = 12, -- pieces of floating junk (DebrisService) it flings in all
		},
		-- The power is back (night): a far town's lights come on for a minute, east, toward the Last City. Story beat.
		PowerBack = {
			Seconds = 60,
			Distance = 1300, -- studs from the raft toward Places.EAST (past the causeway: the mainland coast)
			Width = 320, -- studs the town's lights spread across
			Lights = 36, -- (client) light dots; half in LiteMode
		},
		-- Lou is stuck: Captain Lou's skiff died while he salvaged a floating billboard; he waves from it. Help him.
		LouStuck = {
			Seconds = 150, -- not helped by then: he paddles home on his own
			Ring = { 90, 150 }, -- studs out from the raft's edge
			HelpSeconds = 1, -- hold "Help" this long
			Loot = { Coins = 12, Torch = 1 }, -- to the one who helps
			CrewLoot = { Coins = 5 }, -- and everyone on the raft
		},
		-- Parade float (big): the Shrimp Fest flamingo float drifts in with music and balloons; pop them for loot.
		ParadeFloat = {
			Seconds = 150,
			From = 230, -- studs up-current where it appears
			InSeconds = 22,
			LeaveSeconds = 16,
			Stop = 20, -- studs from the raft's edge to the float's middle (its front balloons hang within reach of the edge)
			Balloons = 10,
			PopReach = 14,
			BalloonLoot = { { Coins = 4 }, { Coins = 3, Plastic = 1 }, { Rope = 1 }, { Coins = 5 }, { Scrap = 2 } },
			Music = "rbxassetid://1848260695", -- APM "Breezy Hawaii" (AUDIO_MUSIC.Lobby): its old speaker still plays
			MusicVolume = 0.55,
		},
	},

	-- Cutscenes (CutsceneService, Cutscene.client; shots live in Shared/Cutscenes.luau)
	CUTSCENE_SYNC_DELAY = 0.6, -- seconds: a crew's cutscene starts this long after the server sends it, the same moment on every screen
	CUTSCENE_END_GRACE = 1.5, -- seconds after the last shot before the server ends it for everyone
	CUTSCENE_SKIP_COOLDOWN = 0.5, -- seconds between Skip requests from one player
	CUTSCENE_SKIP_DELAY = 1, -- seconds before the Skip button shows (stops accidental taps)
	-- The opening film once, then 6 seconds (brother A 2026-12-11, cutscene idea 6): your first run plays the whole
	-- film and Skip must be held this long (a stray tap can't lose the story); every run after plays "IntroShort"
	-- (your raft, Juno's line, the title, go). "Watch the film" on the Dock's news board plays the whole film again.
	CUTSCENE_SKIP_HOLD = 1,
	CUTSCENE_INTRO_EVERY_JOIN = true, -- boss 2026-12-14: whole opening film on every join (Skip for anyone who has seen it); false = old IntroShort for returning players
	CUTSCENE_BAR_HEIGHT = 0.12, -- letterbox bar height, share of the screen (top and bottom)
	COMPASS_UNKNOWN_SHOWN = 3, -- the compass shows only this many ❓ (nearest places not found yet); found ones always show
	CUTSCENE_RETURN_SECONDS = 1.1, -- the camera glides from the last shot back to you this long (Cutscene.client)
	CUTSCENE_FADE_TIME = 0.4, -- seconds for bars / captions to slide and fade
	-- Movie feel (brother A 2026-12-09: "cutscenes need sound and camera focus like a movie"). Free licensed Store audio
	-- (APM Music / Pro Sound Effects, docs/assets.md). Focus = depth of field on the shot's look-at point.
	-- Studio AI animations your character's stand-in plays in the opening movie (CutsceneSets.client).
	CUTSCENE_ANIMS = { Cheer = "77146949057450", Scared = "108177242793425", Wake = "122438483411375", Radio = "92964283785804",
		-- Roblox's own R15 moves (free for every game) + our action moves, so actors sit, walk, run, throw, hammer.
		Sit = "2506281703", Idle = "507766388", Run = "507767714", Walk = "507777826",
		Throw = "84997596699744", Hammer = "99529431165285",
		-- Everyday moves so townspeople act like people, not robots (brother A 2026-12-09): Studio AI generate_animation
		-- (assets.md) + Roblox's own R15 emotes (Dance, Laugh, Point).
		Lean = "84803726628254", Talk = "116035757803682", Clap = "139116118337096", Photo = "106510932126940",
		Speech = "108286476318452", Dance = "507771019", Laugh = "507770818", Point = "507770453",
		-- Lazy helpers (HELPER_JOBS.Slack) and Big Sal (HOOD_BOSS.Anims), Studio AI generate_animation 2026-12-10
		Slack = "103755596571699", WakeUp = "97766454581542",
		-- The opening film (cinema-1, 2026-12-12; the boss: "better movie animations"), Studio AI generate_animation:
		-- the quake flinch (stagger, arms out, cover the head), Mom's reach-and-grab over the gate, a panicked run with a
		-- look back, a trip and catch.
		Flinch = "70667709842319", Grab = "91727719585097", Flee = "116338024229150", Stumble = "75577545315934" },
	CUTSCENE_INTRO_MUSIC = "rbxassetid://9042149515", -- "Nostalgic Times (a)", APM: soft piano + strings
	CUTSCENE_MUSIC = "rbxassetid://9042150507", -- "Dark Piano Mystery (b)", APM: story beats and boss intros
	CUTSCENE_MUSIC_VOLUME = 0.45,

	-- Sound mix (brother A 2026-12-09: "fix all audio levels, high quality audio like popular games"). One mixer
	-- (Audio.luau): every sound plays in a group; groups set the balance, the music ducks under cutscenes and goes
	-- muffled underwater. All Pro Sound Effects / APM tracks from the Creator Store (licensed by Roblox for every game).
	AUDIO_GROUPS = { Music = 0.45, Ambience = 0.6, Sfx = 0.8, Voice = 1, Story = 1 }, -- Story = cutscene music + effects -- master volume per group

	-- Voices (A-AI 2026-12-12, brother A: "change voices in game too, clear and high quality and clean; story adapts to
	-- the player's gender"). Every spoken line goes through src/client/Voice.luau: Roblox text-to-speech -> EQ (mud cut,
	-- presence lift) -> compressor -> a touch of room (outdoors, bosses) or a radio band-pass + grit (radio, news, alerts)
	-- -> fader -> your speakers (or a 3D emitter on the speaker's head). Music and loud effects dip while a line plays.
	-- Engine voices (AudioTextToSpeech VoiceId, docs "list of artificial voices"): 1 UK man, 2 UK woman, 3 US man #1,
	-- 4 US woman #1, 5 US man #2, 6 US woman #2, 7 AU man, 8 AU woman, 9/10 retro, 11 host.
	-- Cast: VoiceId, Pitch (semitones -12..12), Speed (0.5..2), Preset (VOICE_PRESETS). Narrator / Player have _F/_M/_N
	-- versions picked from the player's StoryVoice ("F" | "M" | "N"; StoryVoiceService). Boss_<key> = BossVoices keys
	-- (a boss with no entry here uses its BossVoices VoiceId/Pitch/Speed with the "Boss" chain).
	VOICES = {
		Narrator_F = { VoiceId = "2", Pitch = 0, Speed = 0.95, Preset = "Clean" }, -- UK woman: the warmest storyteller voice
		Narrator_M = { VoiceId = "1", Pitch = -1, Speed = 0.95, Preset = "Clean" }, -- UK man: clear, calm storyteller
		Narrator_N = { VoiceId = "11", Pitch = 0, Speed = 0.95, Preset = "Clean" }, -- host voice: friendly, not a "he" or "she"
		Player_F = { VoiceId = "4", Pitch = 3, Speed = 1, Preset = "Clean" }, -- US woman #1 pitched up: a girl
		Player_M = { VoiceId = "3", Pitch = 4, Speed = 1, Preset = "Clean" }, -- US man #1 pitched up: a boy
		Player_N = { VoiceId = "11", Pitch = 3, Speed = 1, Preset = "Clean" }, -- host voice pitched up: a kid
		Juno = { VoiceId = "4", Pitch = 0, Speed = 0.95, Preset = "Radio" }, -- Last City radio: the crispest US woman
		Mom = { VoiceId = "2", Pitch = -1, Speed = 0.92, Preset = "Radio" }, -- your mom on Juno's radio: warm UK woman, a bit slower
		MomHome = { VoiceId = "2", Pitch = -1, Speed = 0.95, Preset = "Outdoor" }, -- Mom in person on flood day (the opening film): same warm voice, no radio
		News = { VoiceId = "5", Pitch = 0, Speed = 1, Preset = "Radio" }, -- Channel 6 anchor: steady US man
		Alert = { VoiceId = "9", Pitch = 0, Speed = 0.9, Preset = "Radio" }, -- emergency alert: the robot voice
		Lou = { VoiceId = "7", Pitch = -3, Speed = 0.92, Preset = "Outdoor" }, -- Captain Lou, old shrimper (AU man, lower)
		OldGus = { VoiceId = "1", Pitch = -5, Speed = 0.9, Preset = "Clean" }, -- Old Gus: old man, slow
		Townsfolk = { VoiceId = "7", Pitch = 0, Speed = 1, Preset = "Outdoor" }, -- people who turn back from mutants
		Rex = { VoiceId = "3", Pitch = -3, Speed = 0.9, Preset = "Outdoor" }, -- Iggy Rex as a man again (the pipe foreman)
		-- People on the way (GOAL_TALK.People)
		Talk_Grace = { VoiceId = "6", Pitch = -2, Speed = 0.9, Preset = "Outdoor" },
		Talk_Ray = { VoiceId = "5", Pitch = -2, Speed = 0.95, Preset = "Outdoor" },
		Talk_Dwayne = { VoiceId = "3", Pitch = -4, Speed = 0.9, Preset = "Outdoor" },
		Talk_Tasha = { VoiceId = "8", Pitch = 0, Speed = 0.95, Preset = "Outdoor" },
		Talk_Earl = { VoiceId = "1", Pitch = -6, Speed = 0.85, Preset = "Outdoor" },
		Talk_Pearl = { VoiceId = "2", Pitch = -3, Speed = 0.95, Preset = "Outdoor" },
		Talk_Marcus = { VoiceId = "7", Pitch = 1, Speed = 1.1, Preset = "Outdoor" },
		Talk_Deb = { VoiceId = "4", Pitch = -2, Speed = 1, Preset = "Outdoor" },
		Talk_Tony = { VoiceId = "5", Pitch = -4, Speed = 0.95, Preset = "Outdoor" },
		Helper_Hank = { VoiceId = "3", Pitch = -2, Speed = 1, Preset = "Outdoor" },
		Helper_Rosa = { VoiceId = "8", Pitch = 0, Speed = 1, Preset = "Outdoor" },
		Helper_CoachDale = { VoiceId = "5", Pitch = 0, Speed = 1.1, Preset = "Outdoor" },
		Helper_NurseJune = { VoiceId = "6", Pitch = 1, Speed = 0.95, Preset = "Outdoor" },
		Helper_GrandpaJoe = { VoiceId = "1", Pitch = -4, Speed = 0.88, Preset = "Outdoor" },
		Helper_Mo = { VoiceId = "3", Pitch = 2, Speed = 1.05, Preset = "Outdoor" },
		Boss_BigSal = { VoiceId = "5", Pitch = -5, Speed = 0.9, Preset = "Boss" },
		Boss_Shellback = { VoiceId = "9", Pitch = 2, Speed = 1.1, Preset = "BossRadio" }, -- a stadium PA: the radio sound fits
		Boss_Iggy = { VoiceId = "3", Pitch = -6, Speed = 0.95, Preset = "Boss" },
		Boss_BigLid = { VoiceId = "9", Pitch = -8, Speed = 0.85, Preset = "Boss" }, -- a greedy creaky chest
		Boss_OldToot = { VoiceId = "3", Pitch = -6, Speed = 0.8, Preset = "Boss" }, -- a sleepy old harbour tug
		Boss_Fin = { VoiceId = "11", Pitch = 4, Speed = 1.15, Preset = "Outdoor" }, -- a show-off at his own pool party
		Boss_Neon = { VoiceId = "11", Pitch = 3, Speed = 1.05, Preset = "BossRadio" }, -- the mall's old speaker on the sign
		Boss_BigMardi = { VoiceId = "9", Pitch = -2, Speed = 1.0, Preset = "BossRadio" }, -- the parade float's speaker
		Boss_Scorchbill = { VoiceId = "11", Pitch = -1, Speed = 1.1, Preset = "BossRadio" }, -- the airstrip tower radio
		Boss_SpecimenX = { VoiceId = "11", Pitch = -4, Speed = 0.9, Preset = "BossRadio" }, -- the Hatchery lab speaker
		-- Enemies (lines: shared EnemyVoices.luau; spoken by EnemyVoices.client through Voice.Grunt)
		Enemy_Soggy = { VoiceId = "7", Pitch = -9, Speed = 0.7, Preset = "Outdoor" }, -- slow, soggy groans
		Enemy_Raider = { VoiceId = "5", Pitch = -2, Speed = 1.15, Preset = "Outdoor" }, -- quick shouts
		Enemy_Deepling = { VoiceId = "10", Pitch = 7, Speed = 1.3, Preset = "Outdoor" }, -- little gurgles
		Enemy_Crab = { VoiceId = "9", Pitch = 11, Speed = 1.7, Preset = "Clean" }, -- tiny clicky chitter
		Enemy_Raccoon = { VoiceId = "11", Pitch = 10, Speed = 1.5, Preset = "Clean" }, -- squeaky chitter
		Enemy_Mimic = { VoiceId = "10", Pitch = 5, Speed = 0.8, Preset = "Boss" }, -- a creepy giggle with an echo
	},
	-- Level trim per VoiceId: each engine voice comes out at its own loudness (peaks 0.19-0.49 measured in Studio
	-- 2026-12-12), so every voice reaches the compressor at about the same level.
	VOICE_TRIM = { ["1"] = 1, ["2"] = 1.25, ["3"] = 1.6, ["4"] = 1.5, ["5"] = 1.9, ["6"] = 2.2, ["7"] = 1.2, ["8"] = 1.35,
		["9"] = 1.1, ["10"] = 1.1, ["11"] = 1 },
	-- Chains. Mud = EQ cut 180-450 Hz (dB); Air = lift above 2.5 kHz (dB); Room = reverb wet level (dB, nil = dry) and
	-- Decay (s); Radio = band-pass 350-3200 Hz; Drive = distortion grit 0..1.
	VOICE_PRESETS = {
		Clean = { Mud = -3, Air = 2.5 },
		Outdoor = { Mud = -3, Air = 2, Room = -24, Decay = 0.4 },
		Boss = { Mud = -2, Air = 2, Room = -15, Decay = 1.1 },
		Radio = { Mud = 0, Air = 0, Radio = true, Drive = 0.12 },
		BossRadio = { Mud = 0, Air = 0, Radio = true, Drive = 0.18, Room = -14, Decay = 1.4 },
	},
	VOICE_COMPRESSOR = { Threshold = -20, Ratio = 4, Attack = 0.005, Release = 0.15, MakeupGain = 6 },
	VOICE_DUCK = { Music = -8, Story = -6, Ambience = -5, Sfx = -3 }, -- dB dip per sound group while a line plays
	-- Spoken bubbles (VoiceBubbles.client; a/npc-voices, boss 2026-12-13 "less repetitive npc voices - especially if
	-- you interacted with them already"). The bubble always shows; only the voice is held back:
	-- NpcGap = seconds between two spoken bubbles of one person; LineGap = seconds before the same voice says the same
	-- words again; AfterHeard = chance a small-talk bubble is still spoken once you have heard that person (or talked,
	-- traded, been helped by them); 0 = only the first time.
	VOICE_LINES = { NpcGap = 25, LineGap = 300, AfterHeard = 0.3 },
	VOICE_3D = { Full = 12, Half = 60, Range = 100 }, -- studs: full volume, half volume, silent (people and helpers)
	-- Roblox limits text-to-speech: about 1 + 6 x players requests a minute for the whole game, 4 a second per player.
	-- Repeated lines stay loaded (no new request). Story lines always try; bosses need room in the budget; small talk
	-- keeps 3 spare. A failed load pauses non-story voices for VOICE_BACKOFF seconds; the caption still shows.
	VOICE_PER_MINUTE = 8,
	VOICE_BACKOFF = 15,
	VOICE_CACHE = 48, -- loaded lines kept for replays (story + the small set of enemy sounds)
	-- Enemy sounds (Voice.Grunt, EnemyVoices.client): only enemies this close to the camera, at most MaxAtOnce at a time,
	-- each enemy at most once per Cooldown s (Beaten always), the same kind + moment at most once per KindGap s;
	-- HurtChance of hits make a sound. Volume = loudness; MaxSeconds = longest a sound may play.
	ENEMY_VOICE = { Range = 60, MaxAtOnce = 2, Cooldown = 4, KindGap = 1.5, HurtChance = 0.5, Volume = 0.9, MaxSeconds = 2.5 },
	-- Story words for the player (shared StoryWords.luau): {they} {them} {their} {kid} (capitalised: {They} ...).
	STORY_WORDS = {
		F = { they = "she", them = "her", their = "her", kid = "girl", child = "girl" },
		M = { they = "he", them = "him", their = "his", kid = "boy", child = "boy" },
		N = { they = "they", them = "them", their = "their", kid = "kid", child = "baby" },
	},
	-- StoryVoiceService guesses from the avatar's body part names: only these whole words count; both kinds = no guess.
	STORY_VOICE_WORDS = {
		F = { woman = true, women = true, girl = true, female = true, lady = true, gal = true },
		M = { man = true, men = true, boy = true, male = true, guy = true, gentleman = true },
	},
	-- Music by moment (brother A 2026-12-11 "send them to the game": the picks from Roblox's own licensed packs, APM
	-- Music, sorted by most used; every id checked to load in Studio). Quiet under everything (Roblox's sound pages:
	-- music about 0.2). Day = a playlist with quiet gaps (DayGap seconds) so the sea and wind carry the scene between
	-- tracks. AudioMix.client picks the one that fits: Boss > Raid fight > underwater > Lobby > night > day.
	AUDIO_MUSIC = {
		Lobby = { Id = "rbxassetid://1848260695", Volume = 0.3 }, -- "Breezy Hawaii", APM: ukulele on the Dock
		Day = { Id = "rbxassetid://1839848880", Volume = 0.4 }, -- "Island Dawn", APM (first of the day playlist)
		DayList = { "rbxassetid://1839848880", "rbxassetid://1835287276", "rbxassetid://1836052528" }, -- Island Dawn, Calm Seas, Along The Shoreline
		Night = { Id = "rbxassetid://1845456667", Volume = 0.25 }, -- "Oceans Of Calm", APM: a safe night by the fire
		RaidNight = { Id = "rbxassetid://1843756318", Volume = 0.3 }, -- "Low Drone 27", APM: a raid night before they come
		Raid = { Id = "rbxassetid://9047425352", Volume = 0.32 }, -- "Drums of Battle", APM: raiders on the raft / boats in
		Boss = { Id = "rbxassetid://9043110758", Volume = 0.34 }, -- "Sea Monster", APM: a boss fight
		Under = { Id = "rbxassetid://1844643643", Volume = 0.28 }, -- "Deep Ocean", APM: diving
		Results = { Id = "rbxassetid://1836490797", Volume = 0.6 }, -- "Victory Fanfare 60", APM: after the win
	},
	AUDIO_DAY_GAP = { 60, 110 }, -- seconds of only sea and wind between day tracks
	AUDIO_RAID_NEAR = 160, -- studs: a raider this close (or raider boats coming) = fight music
	AUDIO_AMBIENCE = {
		Sea = { Id = "rbxassetid://9120572331", Volume = 1.5 }, -- PSE "Water Lap Small Waves 1": the sea round the raft
		Day = { Id = "rbxassetid://9112870701", Volume = 2 }, -- PSE "Seagulls 2" (distant): gulls by day only
		Night = { Id = "rbxassetid://9112764573", Volume = 2 }, -- crickets from the roofs
		NightWind = { Id = "rbxassetid://9113732046", Volume = 0.4 }, -- PSE "Cavernous Winds Empty Eerie Gusts Tonal 1"
		Under = { Id = "rbxassetid://9112889917", Volume = 4 }, -- PSE "Underwater Ambience 1"
		Wind = { Id = "rbxassetid://9114057128", Volume = 1.5 }, -- PSE "Desert Wind Whistley Light Gusts 2", soft, all day
		Dock = { Id = "rbxassetid://9120570661", Volume = 1.5 }, -- PSE "Water Lap Active 2": water under the Dock (lobby)
		DockCreak = { Id = "rbxassetid://9117340096", Volume = 0.15 }, -- PSE "Pier Light Dock Creak 3" (lobby)
		DockGulls = { Id = "rbxassetid://9112870623", Volume = 2 }, -- PSE "Seagulls 1" distant (lobby)
		Rain = { Id = "rbxassetid://9112794265", Volume = 0.6 }, -- PSE "Heavy Rain 1": storm nights
		Surf = { Id = "rbxassetid://9126201834", Volume = 0.4 }, -- PSE "Waves Long Rolling In ... Heavy Surf": storm nights
	},
	-- One-shots (Audio.Play). Ids = takes of the same sound, one picked at random each time (Roblox's sound pages:
	-- about three takes for a sound you hear a lot); Id stays the first take for code that reads one id.
	-- Seconds = cut it off after that long (a long recording where only the start is wanted).
	-- Group = "Music" for the short music stings (they follow the music volume, not the effects).
	-- 2026-12-11 sound pass (brother A "send them to the game"): @Roblox UI pack, Pro Sound Effects, APM; ids in docs/assets.md.
	AUDIO_SFX = {
		Splash = { Id = "rbxassetid://9120585530", Ids = { "rbxassetid://9120585530", "rbxassetid://9120585252" }, Volume = 0.5 }, -- PSE "Water Splash Big ... Dive In 3 / 1": into the water
		Hammer = { Id = "rbxassetid://9114756916", Ids = { "rbxassetid://9114756916", "rbxassetid://9114756004", "rbxassetid://9114755635", "rbxassetid://9114756724" }, Volume = 0.4, Seconds = 1.6 }, -- PSE "Hammer Nail Into Wood 25/7/1/22": placing / fixing a piece
		Board = { Id = "rbxassetid://9113466920", Volume = 0.35 }, -- PSE "Board Drops Wood Impacts Wobble 3": a floor set down
		Coin = { Id = "rbxassetid://9113849731", Ids = { "rbxassetid://9113849731", "rbxassetid://9113849583" }, Volume = 0.3, Seconds = 1.2 }, -- PSE "Coin Throws 2"
		Pickup = { Id = "rbxassetid://15675055424", Volume = 0.2, Seconds = 0.8 }, -- Roblox "Roblox_UI_Cute_Pop": an item into your bag
		Purchase = { Id = "rbxassetid://10066947742", Volume = 1 }, -- Roblox "RBLX UI Purchase": bought something
		UiClick = { Id = "rbxassetid://15675032796", Volume = 0.5 }, -- Roblox "Roblox_UI_Small_Click": any button (B-AI UiFeel)
		UiHover = { Id = "rbxassetid://10066931761", Ids = { "rbxassetid://10066931761", "rbxassetid://10066936758", "rbxassetid://10066942189" }, Volume = 0.3 }, -- Roblox "RBLX UI Hover 01-03"
		UiOpen = { Id = "rbxassetid://15675024286", Ids = { "rbxassetid://15675024286", "rbxassetid://15675012262" }, Volume = 0.15 }, -- Roblox "Roblox_UI_Whoosh_01 / 04": a menu opens
		UiClose = { Id = "rbxassetid://10066914500", Volume = 0.8 }, -- Roblox "RBLX UI Back": a menu closes
		UiDelete = { Id = "rbxassetid://15675075163", Volume = 0.35 }, -- Roblox "Roblox_UI_Delete": thrown away / dropped
		Bell = { Id = "rbxassetid://9114059123", Volume = 0.6, Seconds = 2 }, -- PSE "Desk Bell Rings 11": a meal is ready
		Hit = { Id = "rbxassetid://80147004921276", Ids = { "rbxassetid://80147004921276", "rbxassetid://114450505588638", "rbxassetid://104361471058931" }, Volume = 0.55 }, -- ElevenLabs SFX v3 melee hits
		HitBig = { Id = "rbxassetid://92353905665216", Volume = 0.75 }, -- ElevenLabs SFX v3 crunchy shell finisher
		Swing = { Id = "rbxassetid://92416361559435", Ids = { "rbxassetid://92416361559435", "rbxassetid://136986878381261" }, Volume = 0.4 }, -- ElevenLabs SFX v3 plank whooshes
		Whiff = { Id = "rbxassetid://92416361559435", Ids = { "rbxassetid://92416361559435", "rbxassetid://136986878381261" }, Volume = 0.4 }, -- ElevenLabs SFX v3 swing miss whooshes
		Hurt = { Id = "rbxassetid://9120417141", Ids = { "rbxassetid://9120417141", "rbxassetid://9120417632", "rbxassetid://9120416464", "rbxassetid://9120417581" }, Volume = 0.9 }, -- PSE "Video Game Effects 21/25/12/23": you get hurt
		Eat = { Id = "rbxassetid://9113138415", Volume = 1.5, Seconds = 1 }, -- PSE "Apple Chew 2" (the first second)
		Drink = { Id = "rbxassetid://9114172109", Ids = { "rbxassetid://9114172109", "rbxassetid://9114172114", "rbxassetid://9114171960", "rbxassetid://9114171955" }, Volume = 0.45 }, -- PSE "Drinking Cu Gulping 6/7/5/3"
		Cast = { Id = "rbxassetid://9119738197", Volume = 0.4, Pitch = 0.85 }, -- PSE swoosh: the rod casts
		Plop = { Id = "rbxassetid://9119479417", Volume = 0.15, Pitch = 1.5, Seconds = 1 }, -- PSE "Splashes Large Objects Thrown In Water 6", quiet and small: the line lands
		Nibble = { Id = "rbxassetid://9120312969", Volume = 0.9, Seconds = 1.5 }, -- PSE "Underwater Bubbles Small To Med Light 5": a bite
		Reel = { Id = "rbxassetid://9114451733", Ids = { "rbxassetid://9114451733", "rbxassetid://9114449412", "rbxassetid://9114451555" }, Volume = 0.25 }, -- PSE "Fishing Reel 5/19/1"
		FishOut = { Id = "rbxassetid://9126173160", Volume = 0.6, Seconds = 1.5 }, -- PSE "Water Burst Movement Out Of Liquid Splashing"
		Flop = { Id = "rbxassetid://9114447546", Ids = { "rbxassetid://9114447546", "rbxassetid://9114447775", "rbxassetid://9114447579" }, Volume = 0.25, Seconds = 1.2 }, -- PSE "Fish Flop Gooshy 1/5/2"
		Sparkle = { Id = "rbxassetid://9116394876", Volume = 1.5 }, -- PSE "Magic Glows ... Chiming Hits 2": a new / rare catch
		Revive = { Id = "rbxassetid://9116395089", Volume = 2 }, -- PSE "Magic Glows ... Chiming Hits 4": back up after being down
		Gull = { Id = "rbxassetid://9118858259", Ids = { "rbxassetid://9118858279", "rbxassetid://9118858265", "rbxassetid://9118858259" }, Volume = 0.8, Seconds = 2.5 }, -- PSE "Seagull Squawks 1/2/3"
		Creak = { Id = "rbxassetid://125221257614505", Volume = 0.35 }, -- ElevenLabs SFX v3 raft planks creaking
		Craft = { Id = "rbxassetid://9114769979", Ids = { "rbxassetid://9114769979", "rbxassetid://9114770237" }, Volume = 0.35, Seconds = 1.1 }, -- PSE "Handsaw Cuts Wood 6/4"
		CraftDone = { Id = "rbxassetid://9116785204", Volume = 1.2 }, -- PSE "Metal Ratchet Small Ratchet Clicks 13"
		Bolt = { Id = "rbxassetid://76772371343860", Volume = 0.8, Seconds = 3.3 }, -- ElevenLabs SFX v3 close lightning strike
		NightFar = { Id = "rbxassetid://91911220808373", Volume = 0.35 }, -- ElevenLabs SFX v3 distant night sea dread
		Enemy_Soggy = { Id = "rbxassetid://112606901883794", Ids = { "rbxassetid://112606901883794", "rbxassetid://99759966441541" }, Volume = 0.65 }, -- ElevenLabs SFX v3 soggy groans
		Enemy_Deepling = { Id = "rbxassetid://124031124945506", Ids = { "rbxassetid://124031124945506", "rbxassetid://86770600406604", "rbxassetid://127041118907578" }, Volume = 0.6 }, -- ElevenLabs SFX v3 deepling chirps
		Thunder = { Id = "rbxassetid://9120018411", Volume = 0.6, Seconds = 6 }, -- PSE "Thunder Distant Rumble 1"
		Alarm = { Id = "rbxassetid://9113584742", Volume = 0.35, Seconds = 3 }, -- PSE "Brass Hand Bell 1": raiders coming
		RadioStatic = { Id = "rbxassetid://14145843513", Volume = 0.35, Seconds = 1.5 }, -- the same radio static as CUTSCENE_SFX.Radio: the raft radio (radio call event)
		ShipHorn = { Id = "rbxassetid://9119077419", Volume = 0.4 }, -- PSE "Ship Horn Uss Constellation 2": raider boats sighted
		-- Short music stings (Group Music: follow the music volume).
		Nightfall = { Id = "rbxassetid://1841186475", Volume = 0.35, Group = "Music" }, -- APM "Goodnight Mr Uke" (5 s)
		DayDone = { Id = "rbxassetid://1848272088", Volume = 0.35, Group = "Music" }, -- APM "Breezy Hawaii - Tag2" (7 s): a day survived
		RaidWon = { Id = "rbxassetid://9038308445", Volume = 0.3, Group = "Music" }, -- APM "Trip to the Coast (sting)": raid beaten
		Down = { Id = "rbxassetid://9042970982", Volume = 0.3, Group = "Music", Seconds = 6 }, -- APM "Fade Into Black Sting": you are down
		Win = { Id = "rbxassetid://1836473422", Volume = 0.45, Group = "Music" }, -- APM "Victory Fanfare Sting" (10 s): you made it
		FinSting = { Id = "rbxassetid://1837737867", Volume = 0.45, Group = "Music" }, -- APM "Reveal the Sharks (sting)": Fin's fight starts (Fin.client)
		Chest = { Id = "rbxassetid://9120829478", Volume = 0.6 }, -- wood creak: a chest opens
		Bubbles = { Id = "rbxassetid://9113604121", Volume = 0.4 }, -- diving down
		-- Hit and creature sounds (brother A 2026-12-09: "no visual sounds like the hss, only sfx; grunts when hit, the
		-- length depends on what's being hit"): short grunt for a person, long groan for a Soggy, quick clicks for a crab.
		Yawn = { Id = "rbxassetid://134954058497351", Volume = 0.45 }, -- wake-up scene (CoolShk3d "male_yawn_1")
		Exhale = { Id = "rbxassetid://115965873098851", Volume = 0.4 }, -- wake-up scene (NNTTWW7 "Exhale")
		Whoosh = { Id = "rbxassetid://9114374050", Volume = 0.55 }, -- skipping a scene ("Fast Pass By Airy Whooshes Windy 10", ProSoundEffects)
		BoatBoost = { Id = "rbxassetid://9114374050", Volume = 0.5, Pitch = 0.8 }, -- the same airy whoosh, lower: a boat boosts
		Grunt = { Id = "rbxassetid://9120417632", Volume = 0.55 }, -- 0.4 s, Pro Sound Effects "Video Game Effects 25"
		GruntBig = { Id = "rbxassetid://9125651619", Volume = 0.55 }, -- 0.6 s, PSE short yelling burst (big hits)
		Gasp = { Id = "rbxassetid://9114029937", Volume = 0.5 }, -- 0.8 s, PSE pained gasp (a Soggy turns back)
		Groan = { Id = "rbxassetid://109819443674858", Volume = 0.5 }, -- 2.2 s, zombie groan (nightmaregamer410)
		CrabClick = { Id = "rbxassetid://9113957586", Volume = 0.6 }, -- 0.3 s, PSE crab claw clicks
		Squeak = { Id = "rbxassetid://106265129561095", Volume = 0.55 }, -- 0.2 s, small animal squeak (railfanning_matrix63)
		Hiss = { Id = "rbxassetid://95722591785076", Volume = 0.5 }, -- 1.8 s, snake hiss (Zelgraz), the iguana
		Growl = { Id = "rbxassetid://82717166507256", Volume = 0.5 }, -- 2 s, dog growl (nicenameforalt)
		Sniff = { Id = "rbxassetid://3136676504", Volume = 0.4 }, -- 1.8 s, dog sniffing (Zed_Fox)
		Clang = { Id = "rbxassetid://9116659157", Volume = 0.5 },
		LevelUp = { Id = "rbxassetid://9116394545", Volume = 2 }, -- PSE "Magic Glows ... Chiming Hits 1": the fire goes up a level
		Horn = { Id = "rbxassetid://9113467357", Volume = 0.45 }, -- 2.8 s, PSE boat horn short + long blast (Lou's hello)
		-- Letting go of a carried thing (brother A 2026-12-10: "drop in fire has a log in fire sfx, shredder a shredding
		-- sfx"); free Creator Store sounds, logged in docs/assets.md.
		FireLog = { Id = "rbxassetid://9120871244", Volume = 0.2 }, -- PSE "Wood Drop Wooden Log Fall 2" (+ FireWhoosh): wood into the fire
		FireWhoosh = { Id = "rbxassetid://9114446852", Volume = 0.4 }, -- PSE "Fire Whoosh 15": the fire takes the wood
		Shred = { Id = "rbxassetid://9117127625", Volume = 0.45, Pitch = 0.55 }, -- PSE "Nose Hair Trimmer 11", slowed to a grinder
		Store = { Id = "rbxassetid://9113563538", Volume = 0.6 }, -- PSE "Box Grab Department Store Type 19": into the store
		Chop = { Id = "rbxassetid://9120807060", Ids = { "rbxassetid://9120807060", "rbxassetid://9120808413", "rbxassetid://9126236679", "rbxassetid://9126237063" }, Volume = 0.55, Seconds = 1.2 }, -- PSE "Wood Chopping Exterior Single Hits 2/8", "Wood Chops ... Sharp Cracking Strikes 1"
		GlassBreak = { Id = "rbxassetid://132457128699700", Volume = 0.55 }, -- "glass_shatter_07" (windows, later)
		WoodBreak = { Id = "rbxassetid://9120964780", Volume = 0.55 }, -- PSE "Wood Splinter 1" (walls, later)
		-- Boss fights (2026-12-11 "better sfx", "fights first"; BossLife.client). Same licensed sounds, retuned:
		BossTell = { Id = "rbxassetid://9040280284", Volume = 0.45, Pitch = 0.7, Seconds = 1.4 }, -- deep wind-up whoosh: a red warning starts
		BossImpact = { Id = "rbxassetid://9112775165", Volume = 0.7, Pitch = 1.3, Seconds = 1.1 }, -- PSE earthquake rumble, short: the attack lands
		BossStagger = { Id = "rbxassetid://9116659157", Volume = 0.6, Pitch = 0.7 }, -- steel plate hit, low: 3 hits in a row
		BossZap = { Id = "rbxassetid://9126069838", Volume = 0.5, Pitch = 1.5, Seconds = 0.8 }, -- lightning crack, high: the saucer's beam
		BossWave = { Id = "rbxassetid://9120585530", Volume = 0.6, Pitch = 0.7 }, -- big splash, low: a water ring / shockwave
		Swoosh = { Id = "rbxassetid://9040280284", Volume = 0.35, Pitch = 1.6 }, -- an enemy's strike (the APM wave whoosh, sped up) -- 1.5 s, PSE steel plate hit (valves, fuses)
		-- Fight sounds (2026-12-11, brother A "fights first ... better sfx"): short, punchy, cartoon-bright; every id checked
		-- to load in Studio. FightSfx.Cue plays them with pitch wobble + cooldowns (Config.FIGHT_SFX). Ids in docs/assets.md.
		SwingLight = { Id = "rbxassetid://9119738197", Ids = { "rbxassetid://9119738197", "rbxassetid://9119738827", "rbxassetid://9119739198" }, Volume = 0.3, Pitch = 1.3 }, -- PSE swooshes, high: butter knife
		SwingHeavy = { Id = "rbxassetid://9119741246", Ids = { "rbxassetid://9119741246", "rbxassetid://9119741493", "rbxassetid://9119738197" }, Volume = 0.5, Pitch = 0.72 }, -- PSE swooshes, low: crowbar, wrench, a Soggy's oar
		HitFlesh = { Id = "rbxassetid://80147004921276", Ids = { "rbxassetid://80147004921276", "rbxassetid://114450505588638", "rbxassetid://104361471058931" }, Volume = 0.55 }, -- ElevenLabs SFX v3 oar-on-creature hits
		HitShell = { Id = "rbxassetid://9120490790", Ids = { "rbxassetid://9120490790", "rbxassetid://9120490666" }, Volume = 0.55, Seconds = 0.7 }, -- PSE "Walnuts Crunch Shell Crack Break 7 / 5": crabs
		HitWood = { Id = "rbxassetid://9120888980", Ids = { "rbxassetid://9120888980", "rbxassetid://9120888847", "rbxassetid://9120888730" }, Volume = 0.55 }, -- PSE "Wood Hits Board Impacts On Fence Post 7/5/3": mimics
		HitMetal = { Id = "rbxassetid://9118269934", Ids = { "rbxassetid://9118269934", "rbxassetid://9125819216" }, Volume = 0.45, Seconds = 0.9 }, -- PSE "Robot Impact Hollow Metal Hits Golf Club 3", "Robot Impact ... Metal Clangs 4" (comic): bosses
		HitFinisher = { Id = "rbxassetid://92353905665216", Volume = 0.7 }, -- ElevenLabs SFX v3 crunchy combo smash
		HitCrit = { Id = "rbxassetid://84561671025592", Volume = 0.35, Seconds = 1.1 }, -- APM "Fun Adventure - Hit2" (music hit): a big number
		Dodge = { Id = "rbxassetid://15675028888", Ids = { "rbxassetid://15675028888", "rbxassetid://15674975792" }, Volume = 0.45, Seconds = 0.6 }, -- Roblox "Roblox_UI_Whoosh_02 / 03": a dodge roll
		KnockDown = { Id = "rbxassetid://9113525391", Volume = 0.45 }, -- PSE "Body Impact 1" (big slams): you hit the deck
		TellWarn = { Id = "rbxassetid://15675085146", Volume = 0.35, Seconds = 0.7 }, -- Roblox "Roblox_UI_Indicator": an enemy winds up (red glow)
		Bite = { Id = "rbxassetid://9120490790", Volume = 0.45, Pitch = 1.25, Seconds = 0.5 }, -- the shell crunch, high and short: a small chomp
		ClawSnap = { Id = "rbxassetid://9113957586", Volume = 0.7, Pitch = 0.75 }, -- the PSE crab claw clicks, lower: a claw snaps
		EnemyPoof = { Id = "rbxassetid://9125640290", Ids = { "rbxassetid://9125640290", "rbxassetid://9116405618", "rbxassetid://9125641003" }, Volume = 0.5 }, -- PSE "Magic Poofs Short Breathy Bursts": an enemy is beaten
		DogYelp = { Id = "rbxassetid://9118862367", Volume = 0.45, Pitch = 1.4 }, -- PSE "Seahorse Whine 10" (Cartoon), high: a dog is hit
		DeeplingSqueak = { Id = "rbxassetid://106265129561095", Volume = 0.5, Pitch = 1.6 }, -- the Squeak, higher: a Deepling is hit
		GatorHiss = { Id = "rbxassetid://95722591785076", Volume = 0.55, Pitch = 0.7, Seconds = 1.2 }, -- the Hiss, deeper (gators, when they come)
		GlowjawGrowl = { Id = "rbxassetid://9125467848", Ids = { "rbxassetid://9125467848", "rbxassetid://9125475729" }, Volume = 0.55 }, -- PSE "Creature Growls Lion ... 3", "Creature Vocal Spider Growl ... 3": Glowjaw winds up
		GlowjawBite = { Id = "rbxassetid://9120490790", Volume = 0.65, Pitch = 0.7, Seconds = 0.6 }, -- the shell crunch, low: Glowjaw's jaw snaps
		BossRoar = { Id = "rbxassetid://132465554154633", Volume = 0.7, Seconds = 2.4 }, -- ElevenLabs SFX v3 giant crab boss roar
		BossSlam = { Id = "rbxassetid://9113225986", Ids = { "rbxassetid://9113225986", "rbxassetid://9113525391" }, Volume = 0.85, Pitch = 0.65 }, -- PSE giant axe thud / body slam, deep: a boss smash lands
		-- Shooters (GUNS): existing sounds, re-pitched.
		GunNail = { Id = "rbxassetid://9114756916", Volume = 0.35, Pitch = 1.9, Seconds = 0.3 }, -- the hammer tap, high and short: a nail pops out
		GunHarpoon = { Id = "rbxassetid://9113225986", Volume = 0.6, Pitch = 1.5, Seconds = 0.4 }, -- the axe thud, higher and short: the speargun's band THUNKs
		HarpoonZip = { Id = "rbxassetid://9119741246", Volume = 0.45, Pitch = 1.7, Seconds = 0.5 }, -- the whoosh, quick and high: the rope zips out
		GunFlare = { Id = "rbxassetid://9114446852", Volume = 0.55, Pitch = 1.3 }, -- the fire whoosh, higher: a flare fizzes up
		GunWater = { Id = "rbxassetid://9120585530", Volume = 0.45, Pitch = 1.35, Seconds = 0.8 }, -- a splash, quick: the water blast
		GunPipe = { Id = "rbxassetid://9113225986", Volume = 0.7, Pitch = 0.9 }, -- the axe thud, deep: the pipe blaster booms
		GunEmpty = { Id = "rbxassetid://15675032796", Volume = 0.6, Pitch = 0.6 }, -- a dry click: no Scrap
		-- a/guns-3: each new gun's own fire and hit sound (existing PSE ids, re-pitched; nothing new uploaded).
		GunPistol = { Id = "rbxassetid://9125819216", Volume = 0.45, Pitch = 2.3, Seconds = 0.25 }, -- the metal clang, high and short: a sharp pop
		GunShotgun = { Id = "rbxassetid://9113525391", Volume = 0.8, Pitch = 1.15, Seconds = 0.5 }, -- the body slam, punchy: a big BOOM
		GunRifle = { Id = "rbxassetid://9112775165", Volume = 0.65, Pitch = 2.4, Seconds = 0.55 }, -- the quake rumble, fast: a long CRACK that rolls
		GunBlorp = { Id = "rbxassetid://9114447546", Volume = 0.4, Pitch = 1.7, Seconds = 0.3 }, -- the gooshy fish flop, high: a wet BLORP
		HitBullet = { Id = "rbxassetid://9118269934", Volume = 0.3, Pitch = 1.8, Seconds = 0.3 }, -- the hollow metal hit, high: a bullet pings
		HitPellets = { Id = "rbxassetid://9120888980", Ids = { "rbxassetid://9120888980", "rbxassetid://9120888847" }, Volume = 0.35, Pitch = 1.4, Seconds = 0.3 }, -- wood hits, quick: pellets rattle
		HitGoo = { Id = "rbxassetid://9114447775", Volume = 0.4, Pitch = 0.9, Seconds = 0.5 }, -- a gooshy flop, low: the goo splats
		HitWater = { Id = "rbxassetid://9119479417", Volume = 0.3, Pitch = 1.8, Seconds = 0.6 }, -- the small throw-in splash, high: a shot hits the sea
		WeakSpotOpen = { Id = "rbxassetid://15675043410", Volume = 0.5 }, -- Roblox "Roblox_UI_Tonal_Stinger": the weak spot glows, hit it!
		BossPhase = { Id = "rbxassetid://1846902530", Volume = 0.4, Group = "Music" }, -- APM "Drama Sting 10" (brass stabs): the boss gets angry
		BossBeaten = { Id = "rbxassetid://1836473422", Volume = 0.45, Group = "Music" }, -- APM "Victory Fanfare Sting": a boss is beaten
	},
	-- Fight sound rules (FightSfx.luau / FightSounds.client). Gap = seconds before the same sound can play again on the
	-- same enemy; NameGap = before the same sound plays again anywhere (stops a crowd turning into noise).
	-- Weak spots (brother A 2026-12-12: "spots on enemies that you can hit that takes more damage"): a glowing bulb on
	-- mutants (on the head of a Soggy, on the back of a crab / raccoon) and on top of a mimic. The server checks where
	-- your swing met the enemy (HitMarkerService.Contact / WeakHit); a hit there does Multiplier times the damage, a
	-- bigger gold marker and a sting. Bosses keep their own weak spots (BossService).
	WEAK_SPOTS = {
		Multiplier = 1.75,
		Tolerance = 0.6, -- studs round the weak part that still count (aim wobble, lag)
		AimSlack = 1.5, -- studs round the enemy's box an aim point may be off and still be trusted
		AimReach = 22, -- studs from you: an aim point further than this is ignored (the closest point is used instead)
		Glow = Color3.fromRGB(255, 226, 70), -- the bulb's colour (bright yellow: "hit the shiny bit")
		Flash = Color3.fromRGB(255, 255, 255), -- what it flashes when hit
		MarkerScale = 1.5, -- the hit marker is this much bigger on a weak-spot hit
		MarkerColor = Color3.fromRGB(255, 220, 40),
	},
	FIGHT_SFX = {
		Wobble = 0.08, -- extra random pitch (+/-) on top of Audio's own, so repeats never sound robotic
		NameGap = 0.06,
		NameGapBy = { TellWarn = 0.18, HitCrit = 0.15, EnemyPoof = 0.1 }, -- longer same-sound gap anywhere (a crowd winding up = one ding, not six)
		BossNear = 250, -- studs: boss stings heard everywhere (phase, beaten) only play for players this close to that boss
		Gap = { HitFlesh = 0.12, HitShell = 0.12, HitWood = 0.12, HitMetal = 0.15, HitFinisher = 0.3, HitCrit = 0.4, TellWarn = 0.5,
			BossRoar = 6, BossSlam = 0.4, WeakSpotOpen = 1, BossPhase = 8, BossBeaten = 20, GlowjawGrowl = 2.5, DogYelp = 0.4,
			EnemyPoof = 0.5, Bite = 0.25, ClawSnap = 0.3, KnockDown = 1, Dodge = 0.25 },
		HearRange = 170, -- studs from the camera; further fight sounds are skipped (LiteMode: half)
		CritDamage = 25, -- your hit marker number this big = the crit sting
		FinisherWindow = 0.6, -- seconds after your combo finisher swing (COMBOS) that a hit gets the finisher thud
		-- Hit sound by what you hit: workspace folder, then a mutant's Line.
		HitByFolder = { Mimics = "HitWood", Iguanas = "HitFlesh", HoodBosses = "HitMetal", Dogs = "HitFlesh", NightHunters = "HitFlesh", Mutants = "HitFlesh", Boss = "HitMetal" }, -- Boss = a boss set piece (SetPieces)
		HitByLine = { Crab = "HitShell", Soggy = "HitFlesh", Raccoon = "HitFlesh", Deepling = "HitFlesh" },
		-- A mutant's own strike sound (on top of the shared whoosh).
		StrikeByLine = { Crab = "ClawSnap", Raccoon = "Bite", Deepling = "Bite", Soggy = "SwingHeavy" },
		-- Your swing by weapon (Config.GEAR_WEAPONS Name; anything else = "Swing").
		SwingByWeapon = { ButterKnife = "SwingLight", Spear = "Swing", Crowbar = "SwingHeavy", BoatHook = "Swing", Machete = "Swing", SalsWrench = "SwingHeavy" },
		-- A big boss attack's sound when it lands (BOSS_TELEGRAPH_SECONDS after it starts). Others: just the warning.
		BossImpact = { Slam = "BossSlam", Halftime = "BossSlam", TowerShake = "BossSlam", ClawSnap = "ClawSnap", Sweep = "SwingHeavy", TailSweep = "SwingHeavy", TongueGrab = "SwingHeavy" },
	},
	AUDIO_MUSIC_CUTSCENE_DUCK = 0.15, -- gameplay music share while a cutscene plays its own music
	CUTSCENE_SFX = {
		Shake = { Id = "rbxassetid://9112775165", Volume = 0.9, Seconds = 4 }, -- Earthquake Rumble 1, ProSoundEffects
		Alert = { Id = "rbxassetid://9114024787", Volume = 0.35, Seconds = 3.5 }, -- Damage Zone Alarm 2, ProSoundEffects
		Cut = { Id = "rbxassetid://9040280284", Volume = 0.25, Seconds = 1.4 }, -- "Powerful Wave" whoosh, APM
		Radio = { Id = "rbxassetid://14145843513", Volume = 0.3, Seconds = 0.9 }, -- radio static (santinoOX98)
	},
	-- Body animations (ActionAnims.luau; brother A "real animations for everything interactive"), Studio AI generate_animation,
	-- R15, published 2026-12-09. Prompts in docs/assets.md.
	ACTION_ANIMS = {
		-- Smoother remakes (brother A 2026-12-10, Studio AI generate_animation): { Id, From, To } plays only the
		-- action part of the clip (seconds). Old ids: Throw 84997596699744, Cast 81722424040026.
		Throw = { Id = "rbxassetid://74915395070697", From = 0.5, To = 2.6 }, -- net throw: wind up, step, overhand throw
		Cast = { Id = "rbxassetid://95664623391352", From = 0.55, To = 2.5 }, -- fishing cast with both hands
		Reel = { Id = "rbxassetid://116133350868520", From = 1.6, To = 4.3 }, -- reeling in a bite: lean back and pull
		Hammer = "rbxassetid://99529431165285", -- placing / repairing a raft piece
		Eat = "rbxassetid://73373137249563",
		Drink = "rbxassetid://123796460581041",
		Craft = "rbxassetid://136174424124834",
		Swing = "rbxassetid://86856138499345", -- hitting a monster (the big weapon swing, also the boss's Spray)
		Heal = "rbxassetid://136174424124834", -- using a Medkit: the Craft clip (hands busy at the chest = bandaging)
		StimUp = "rbxassetid://507770677", -- up after the Revive Shot: Roblox's default Cheer emote
	},
	-- How you move (Movement.client; brother A 2026-12-09: "more realistic, ragdoll, smoother, nothing janky,
	-- robotic or static"). Roblox's own Rthro animation pack (free for every game, made for natural motion)
	-- replaces the default stiff one; on top: lean into speed and turns, head looks where you look, a dip when you
	-- land, and a short ragdoll tumble after a big fall.
	MOVE = {
		Anims = {
			-- Standing still = ONE gentle idle, nothing else (brother A 2026-12-10/12: "keeps doing an animation").
			-- Roblox's plain R15 breathing idle (507766388, the default idle's main loop; 507766666 is its look-around), not the busy Rthro sway (2510196951) or its look-around (2510197257).
			-- Movement.client removes the Animate script's 2nd idle, so the loop never re-rolls or restarts.
			idle = { "507766388" },
			walk = { "2510202577" }, run = { "2510198475" }, -- (were stuck inside the comment above since 2026-12-10)
			jump = { "2510197830" }, fall = { "2510195892" }, climb = { "2510192778" },
			swim = { "2510199791" }, swimidle = { "2510201162" },
		},
		LeanForward = 9, -- degrees at full run
		LeanTurn = 10, -- degrees when turning hard
		HeadYaw = 55, -- degrees the head turns toward where the camera looks
		HeadPitch = 30,
		Smooth = 8, -- how fast lean/head follow (bigger = snappier)
		LandDip = 0.45, -- studs the body dips on a hard landing
		HardLand = 45, -- studs/s falling = a hard landing (dip)
		TumbleFall = 85, -- studs/s falling = the biggest landing dip (the ragdoll tumble was removed 2026-12-14)
	},
	CUTSCENE_FOCUS_RADIUS = 0.3, -- in-focus band = this share of the focus distance (at least 6 studs)

	-- Map templates and set pieces (MapService, docs/map.md)
	MAP_DRIFT_DISTANCE = 260, -- studs up-current a landmark / harbor starts from when it drifts in
	MAP_SINK_DEPTH = 70, -- studs a set piece sinks before it is removed

	-- Bosses (BossService, story.md §4). One fight per crew raft; starts on the crew's harbor day at the end of an Act.
	-- Apartment boss: Big Sal "the Super" at Seashell Apartments (HoodBossService; story.md "Seashell Apartments"). Studio AI meshes (assets.md).
	HOOD_BOSS = {
		Enabled = true,
		Place = "PalmettoCourts", -- ACT1_PLACES name
		SpotName = "SalSpot", -- part in the place model: where he stands
		Name = "Big Sal",
		MeshId = "91550372148168",
		TextureId = "119620020314682",
		Size = Vector3.new(16.0, 17.6, 13.7),
		CanMeshId = "123073385015754", -- barnacled trash can he throws
		CanTextureId = "71818847844378",
		WakeRange = 26, -- studs from him: walking up wakes him (a break-in at the Courts does too)
		LeashRange = 110, -- studs from his spot: crew further away is out of the fight
		Health = 2400, -- Mid-Tier boss: 2,400 HP + 60% Comeback second wind (~3,840 effective HP)
		Comeback = true,
		ComebackShare = 0.6,
		ComebackRegenSeconds = 5,
		ComebackFaster = 0.72,
		ComebackCutscene = "HoodBossRise",
		HitDamage = 12,
		Difficulty = 2,
		FirstAttackDelay = 3.8,
		NoticeDelay = 1.9,
		-- Rigged body + animations (makeover 2026-12-10, brother A: "make boss look busy until spotting avatar in cut
		-- scene, it needs animations"): Shared.Rigs.BigSalRig (Studio AI avatar). false = the old single mesh.
		Rig = true,
		-- remake-sal: the look = the rigged Blender super (BLENDER_MODELS key; BigSalSkin.client), as tall as Size.Y,
		-- feet on his spot; the old rig above stays the hit body (hidden on screen while the skin is drawn) and the
		-- fallback look if the model never loads. nil = the old rig. ValveUp / ValveBack: the valve from his middle
		-- (studs) so it sits on the Blender tank's flange.
		Look = "BigSal" :: string?,
		ValveUp = 1.4,
		ValveBack = 3.8,
		Anims = {
			Busy = "82479982614908", -- Studio AI: waters plants with a sweeping arm, scratches his belly (loops)
			Notice = "115644309115055", -- Studio AI: startled hop, points at you, stomps, fists up
			Toss = "84997596699744", -- the throw move (ACTION_ANIMS.Throw)
			Spray = "86856138499345", -- the big swing (weapon swing)
		},
		AttackEvery = 2.6, -- tighter mid-tier attack cadence
		Telegraph = 1.35, -- crisp red warning before each attack lands
		TossRadius = 6.5,
		TossDamage = 24,
		SprayLength = 46,
		SprayWidth = 8.5,
		SprayDamage = 18,
		SprayPush = 44,
		ValveOpenSeconds = 6,
		HitRange = 14,
		HitCooldown = 0.4,
		RetrySeconds = 45,
		IntroCutscene = "HoodBoss",
		Reward = { Scrap = 8, Plastic = 5, Rope = 3, SalsWrench = 1 },
		LogEntry = "Seashell Apartments. Big Sal gave us an aid list: MARCH 30 · ALL DROPS → DEEPWELL SITE B (THE WALL). The help went somewhere else.",
		WinLine = "Big Sal: \"I just wanted to keep them safe.\"",
		StompRadius = 15, StompTell = 1.25, StompDamage = 26,
		SprayEvery = 3,
		DoubleTossStage = 3, -- from this stage a toss throws two cans
		-- Sal's roof (a/bigsal-lair 2026-12-14, brother A: "make big sal like not under water he needs like a scene /
		-- base"; story.md "Sal's roof"): the place sinks so far (Sink 15) that his old roof was under the sea line, so the
		-- server builds his lair (server/SalLair.luau) round his spot: the top floor of his block out of the water, a
		-- plank deck on its front with two ramps to the water, his tank, throne, junk and string lights. DeckY = the
		-- deck's top above the sea line (Y 0); his spot X/Z still comes from SalSpot in the place (or FallbackBack studs
		-- behind the place centre, away from the raft, when the place has no SalSpot, e.g. a test place).
		-- HideInPlace: parts of the drawn place the lair stands in for (PlacesView.client removes them on screen).
		Lair = {
			Enabled = true,
			DeckY = 6,
			FallbackBack = 30,
			HideInPlace = { "BlockSal", "WaterTower", "AidCrates", "SalSpot" },
		},
		-- Belly Charge (lair 2026-12-14: "fights that move, not static"): a red lane to a player (at most ChargeMax
		-- studs, kept on his roof), he crouches for ChargeTell s (his Stomp clip), then thunders along it in
		-- ChargeSeconds and lands with a shockwave (ChargeRadius). Anyone in the lane or the ring takes ChargeDamage.
		-- He stays where he lands. ChargeChance = share of his non-spray attacks (more when you keep far away).
		ChargeMax = 26, ChargeWidth = 7, ChargeTell = 1.4, ChargeSeconds = 0.45, ChargeRadius = 8, ChargeDamage = 12,
		ChargeChance = 0.35,
	},
	-- Big Lid, the chest mimic on the Lucky Gull wreck (BigLidService + BigLid.client; story.md §4b, map.md
	-- "Map.Act1.Wreck"). One wreck + one Big Lid per crew raft, at Bearing/Distance (x MAP_SPREAD) from its town. It
	-- sits still like a normal chest until someone comes within WakeRange of the gold (or the chest), then fights only
	-- inside LeashRange of its spot. Every attack shows a red circle that fills up for Tell seconds (never under MinTell);
	-- after each attack the lid stays up and the keyhole glows OpenSeconds (never under MinOpen): hit it. Hits anywhere
	-- else on the chest bonk off. Health = HpPerPlayer x crew in the lair when it wakes (1..CREW_SIZE).
	-- Phases: at each At share of health it gets angrier: Speed multiplies tells, gaps and open windows; Moves = what it
	-- may do (each phase adds one). Tongue: jump over it (players in the air are missed).
	BIG_LID = {
		Enabled = true,
		-- "Not happened yet" (CLAUDE.md, brother A 2026-12-12): the wreck + Big Lid first show after the crew's first storm
		-- night ends (StormNightService sets this saved raft flag at dawn). nil = there from the start.
		AfterFlag = "Seen_Storm" :: string?,
		Name = "Big Lid",
		Difficulty = 2,
		Bearing = 180, -- like ACT1_PLACES (docs/map.md §9 "Treasure wreck"): south, out past Seashell Apartments
		Distance = 750, -- x MAP_SPREAD in BigLidService
		Fallback = true, -- no TreasureWreck template (a test place): build a small code wreck deck so the fight still works
		Rig = "BigLid", -- Shared.Rigs.CreatureParts key (its look until the Blender model below has loaded)
		-- remake-bigLid: the look = the rigged Blender pay chest (BLENDER_MODELS key; BigLid.client), built in the home
		-- space at play size (Root bone = home point), lid built open LookRestOpen degrees; LookLidSign turns a "more
		-- open" lid angle into the Lid bone's turn. nil (or not loaded yet) = the CreatureParts pieces.
		Look = "BigLid" :: string?,
		LookRestOpen = 20,
		LookLidSign = -1,
		Scale = 2.6, -- look size = CreatureParts size x Scale (~1.53x larger)
		LidRest = 38, -- degrees the lid mesh was made open (shut = -LidRest)
		WakeRange = 22, -- studs from a gold pile or the chest
		LeashRange = 80, -- studs from its spot: crew further away is out of the fight
		LeaveGrace = 4, -- seconds with nobody in the lair before it gives up and goes back to sleep (full health)
		RetrySeconds = 30, -- after a lost fight
		HpPerPlayer = 1600,
		HitDamage = 10, -- x weapon power (GearService.Damage, foe "Boss"); a butter knife needs ~15 keyhole hits alone
		HitRange = 13, -- studs from the keyhole
		BonkRange = 15, -- studs from the chest: a hit while the keyhole is dark bonks off (spark + clunk)
		HitCooldown = 0.4,
		NoticeDelay = 8.5, -- seconds into the intro it still sits like a chest (Cutscenes BigLid: 6.5 s origin + "just a chest"; was 5.5)
		FirstAttackDelay = 5.5, -- seconds after it wakes (the rest of the intro)
		Gap = 2.4, -- seconds between attacks (x Speed); it peeks, burps coins or sulks meanwhile
		OpenSeconds = 2.4,
		MinOpen = 1.2,
		MinTell = 0.8,
		Phases = {
			{ At = 1, Speed = 1, Moves = { "Snap", "Coins" } },
			{ At = 0.66, Speed = 0.85, Moves = { "Snap", "Coins", "Slam" } },
			{ At = 0.33, Speed = 0.72, Moves = { "Snap", "Slam", "Coins", "Tongue" } },
		},
		PhasePause = 2, -- seconds it roars at a new phase (no attacks; the keyhole stays dark)
		Snap = { Tell = 1.3, Reach = 20, Radius = 6, Damage = 14, Lunge = 0.35 }, -- bites at a player (one near the gold first)
		Slam = { Tell = 1.4, Radius = 13, Damage = 12, Push = 45 }, -- hops up and slams down round itself
		Coins = { Tell = 1.2, Count = 4, CountAngry = 6, Spread = 22, Radius = 4, Damage = 6, Push = 25, Fly = 0.6 },
		Tongue = { Tell = 1.3, Length = 24, Arc = 130, Damage = 10, Push = 35 }, -- a sweep in front: jump it
		Reward = { Coins = 60, Scrap = 6, Rope = 3, Medkit = 1 }, -- each fighter; bursts out of the chest (ItemPop)
		LogEntry = "Lucky Gull. Big Lid spat out a payroll tag: DEEPWELL RIG 7 · MOVE ALL FUNDS EAST · MARCH 14. They knew.",
		WinLine = "Big Lid: \"Burp... fine. Take it.\"",
		IntroCutscene = "BigLid",
		LiteEvery = 2, -- LiteMode: pose every Nth frame
		DrawRange = 320, -- studs: the look only animates when the camera is this close
	},
	-- Old Toot, the tugboat mimic boss in the middle of every big (3rd) Raider Nest (OldTootService + OldToot.client;
	-- story.md "Old Toot"; decisions.md 2026-12-13). Sleeps under the buoy ring; surfaces when the guards are beaten and
	-- a crew player comes close. Every attack shows a red warning first (BossKit.Tell; BossLife.client fills it). The
	-- weak spot is his smokestack top: it glows after a Honk or a Ram (out of puff). The nest chest stays locked while he
	-- is up (RaiderNestService.HoldChest). Beaten: a sad little toot and he sinks away backwards (silly, not hurt).
	OLD_TOOT = {
		Enabled = true,
		Name = "Old Toot",
		Difficulty = 2,
		Size = Vector3.new(12.5, 11, 26.5), -- ~1.56x larger tugboat boss
		Float = 1.2, -- studs: box middle above the sea line when surfaced
		StackAt = Vector3.new(0, 3.54, 1.66), -- studs from his box middle: the stack top (weak spot), on the remade Blender tug's stack (OldTootReal.json stack_top_from_box_mid_roblox x its play scale 1.02)
		Under = 14, -- studs: how deep he sleeps (a dark shape under the buoys)
		RiseSeconds = 2.5,
		WakeRange = 42, -- studs from the heart: a crew player this close (guards all beaten) wakes him
		LeashRange = 95, -- studs from the heart: crew further away is out of the fight
		-- Pushes stay small (a hop back, never off the deck into the sea: a fall sends you home and ends the fight).
		LeaveGrace = 8, -- seconds with nobody in the fight before he sinks back (full health)
		RetrySeconds = 20,
		HpPerPlayer = 2400, -- Mid-Late Tier tugboat mimic boss
		HitDamage = 10, -- x weapon power (GearService.Damage, foe "Boss")
		HitRange = 22, -- studs from the stack top (he floats in the middle; the decks are ~18 out)
		HitCooldown = 0.4,
		NoticeDelay = 6.6, -- seconds of the intro before the fight starts (Cutscenes OldToot: 4.6 s origin + the pop-up; was 4)
		RiseAt = 4.4, -- seconds into the intro he pops up (the pop-up shot; was 1.4 before the origin scene)
		FirstAttackDelay = 2,
		Gap = 2.6, -- seconds between attacks (x BossKit.Speed by stage)
		OpenSeconds = 2.6, -- the stack glows this long after a Honk / Ram
		Honk = { Tell = 1.4, Length = 34, Width = 8, Damage = 10, Push = 24, Near = 9 }, -- glides to Near studs of the ring, then a horn blast down a lane
		Toss = { Tell = 1.3, Radius = 5, Damage = 10, Fly = 0.55, Angry = 3 }, -- tyre bumpers onto circles (Angry = how many in stage 3)
		Ram = { Tell = 1.5, Stop = 9, Width = 9, Damage = 12, Push = 22, Seconds = 0.55 }, -- charges a lane, stops Stop studs short of the centre-to-deck line end
		Ring = { Tell = 1.5, Radius = 24, Damage = 8, Push = 18, FromStage = 2 }, -- spins: a wake wave round him (step back to the deck's far side)
		Reward = { Coins = 60, Scrap = 8, Rope = 4, Medkit = 1 }, -- each fighter (pops out of him)
		LogEntry = "Raider Nest. Old Toot sank away. His log: DEEPWELL PAID TRIPLE · PUSH BARGE 7 TO THE RIG · MARCH 14.",
		WinLine = "Old Toot: \"Toot... toot.\" He sinks away.",
		IntroCutscene = "OldToot",
		-- The look: the rigged Blender tug (BLENDER_MODELS.OldToot; remake-toot: art/blender/scripts/real/oldtoot.py +
		-- ranim.py tug clips) welded over his box on each client; until it loads (or if it never does), the server's
		-- plain-part tug shows. LookTurn = degrees to turn the skin if it faces the wrong way (the remake faces -Z).
		Look = "OldToot" :: string?,
		LookTurn = 0,
		-- The Blender tug's clips per move / mood (OldToot.client). Strike = seconds into the clip where it strikes
		-- (played so it lands when the red warning is full). Open = the loop while his stack glows (out of puff).
		Clips = {
			Moves = { Honk = { Clip = "Honk", Strike = 0.75 }, Toss = { Clip = "Toss", Strike = 0.6 },
				Ram = { Clip = "Ram", Strike = 0.54 }, Ring = { Clip = "WakeRing", Strike = 0.85 } },
			Moods = { Roar = "Roar", Taunt = "Roar", Stagger = "Weak" },
			Open = "Weak",
		},
	},
	-- The fire bosses (FireBossService + FireBoss.client; story.md "The fire bosses"; realism-6, the brother's AI:
	-- "start the new bosses"). One arena per crew raft, built by code, each boss "not happened yet" until its AfterFlag.
	-- Shared rules: every attack shows a red warning first (BossKit.Tell, BossLife.client fills it); the weak spot
	-- (tag BossWeakSpot, attribute Open) glows in a window after the right move or after the switch; hits = V, a weapon
	-- click or the phone Hit (HitRange), shooters too. Phases at Phases[i].At of health: faster and new moves; the last
	-- phase leaves burning patches (Hazard). Hp = HpPerPlayer x crew (1..CREW_SIZE).
	FIRE_BOSSES = {
		Enabled = true,
		Order = { "BigMardi", "Scorchbill", "SpecimenX" },
		BigMardi = {
			Name = "Big Mardi",
			Voice = "BigMardi", -- BossVoices key
			Model = "BigMardi", -- BLENDER_MODELS key (the look); not loaded = a part stand-in (FireBoss.client)
			Profile = "BigMardi", -- BONE_RIG profile
			-- "Not happened yet": the first time the crew's raft fire reaches RaftFireLevel its smoke drifts over the
			-- barn (SupplyBenchService sets this saved raft flag).
			AfterFlag = "Seen_RaftFire" :: string?,
			RaftFireLevel = 2,
			Arena = "Barn", -- the Krewe Float Barn (west side, past the shrimp docks; docs/map.md)
			Bearing = 252,
			Distance = 760, -- x MAP_SPREAD from the crew's town
			Difficulty = 3,
			LookLength = 52, -- ~1.53x larger Big Mardi
			BodySize = Vector3.new(14, 12.5, 24.5), -- scaled hitbox
			WeakOffset = Vector3.new(0, 6.8, -16.5), -- the real lizard head, from the body middle (-Z front)
			WeakSize = Vector3.new(4.6, 3.6, 4.8),
			WakeRange = 34,
			LeashRange = 95,
			LeaveGrace = 4,
			RetrySeconds = 30,
			HpPerPlayer = 2400,
			HitDamage = 10,
			HitRange = 15,
			BonkRange = 16,
			HitCooldown = 0.4,
			NoticeDelay = 2.0,
			FirstAttackDelay = 3.8,
			Gap = 1.75,
			MinTell = 0.75,
			PhasePause = 1.6,
			OpenSeconds = 1.4,
			OpenAfter = { Breath = 2.8 } :: { [string]: number },
			Phases = {
				{ At = 1, Speed = 1, Moves = { "Breath", "Tail", "Charge" } },
				{ At = 0.66, Speed = 0.82, Moves = { "Breath", "Tail", "Charge", "Beads" } },
				{ At = 0.33, Speed = 0.68, Moves = { "Breath", "Charge", "Beads", "Tail" }, Hazard = true },
			},
			Breath = { Tell = 1.3, Length = 32, Arc = 52, Damage = 26, Push = 24 },
			Tail = { Tell = 1.1, Radius = 16, Damage = 22, Push = 48 },
			Charge = { Tell = 1.2, Length = 36, Width = 10.5, Damage = 28, Push = 58, Seconds = 0.85 },
			Beads = { Tell = 1.1, Count = 6, Radius = 4.5, Damage = 14, Push = 22, Spread = 28 },
			-- The red GAS valve on the barn wall: the propane goes off, it chokes and flops, the head stays open Stun s.
			Switch = { Text = "Shut gas", Icon = "🔴", Hold = 0.6, Range = 10, Stun = 6, Cooldown = 22, NeedsUp = false },
			-- Last phase: the leaking tank drips burning puddles that stay (a tick hurts while you stand in one).
			Hazard = { Every = 4, Radius = 4.5, Seconds = 9, Damage = 5, Tick = 0.8, Max = 6 },
			Reward = { Coins = 80, Scrap = 8, Rope = 4, Medkit = 1 },
			LogEntry = "Krewe Float Barn. Big Mardi's sponsor plate: DEEPWELL · PROUD SPONSOR OF THE KREWE OF PELICANS.",
			WinLine = "Big Mardi slides into the bay. The paper head stays behind.",
			IntroCutscene = "BigMardiIntro",
			Clips = { -- Blender clips (ranim.py), played by FireBoss.client
				Idle = 71844694248058, Walk = 77129351059605, Attack = 92310766763172, Sweep = 98467502166944, Hit = 137823845356344, Phase = 120239896073310, Roar = 139911161341238, Weak = 74308461577592, Death = 80158501612020, -- ranim v2
			} :: { [string]: number }?,
			DrawRange = 420,
		},
		Scorchbill = {
			Name = "Scorchbill",
			Voice = "Scorchbill",
			Model = "Scorchbill",
			Profile = "Scorchbill",
			-- "Not happened yet": on a storm night lightning hits the airstrip tower (StormNightService sets this flag).
			AfterFlag = "Seen_TowerStrike" :: string?,
			Arena = "FuelPad", -- the airstrip's fuel pad, beside the Airstrip outer place (OUTER_RING Airstrip)
			AirstripBearing = 274,
			AirstripDistance = 1200, -- must match OUTER_RING Places Airstrip (raw studs, like OuterRingService)
			PadOffset = Vector3.new(78, 0, 0), -- from the Airstrip's base (-Z = toward town)
			Difficulty = 3,
			LookLength = 46, -- ~1.53x larger Scorchbill
			BodySize = Vector3.new(12.5, 14, 15.5),
			WeakOffset = Vector3.new(0, 2.2, -6.8), -- the soft pale chest
			WeakSize = Vector3.new(5.4, 4.8, 3.0),
			WakeRange = 34,
			LeashRange = 100,
			LeaveGrace = 4,
			RetrySeconds = 30,
			HpPerPlayer = 2600,
			HitDamage = 10,
			HitRange = 15,
			BonkRange = 15,
			HitCooldown = 0.4,
			NoticeDelay = 2.0,
			FirstAttackDelay = 3.8,
			Gap = 1.65,
			MinTell = 0.75,
			PhasePause = 1.6,
			OpenSeconds = 0,
			OpenAfter = { Gust = 1.8 } :: { [string]: number },
			Phases = {
				{ At = 1, Speed = 1, Moves = { "Dive", "Spit", "Gust" } },
				{ At = 0.66, Speed = 0.8, Moves = { "Dive", "Spit", "Gust", "Dive" } },
				{ At = 0.33, Speed = 0.66, Moves = { "Dive", "Spit", "Dive", "Gust" }, Hazard = true },
			},
			Dive = { Tell = 1.4, Length = 62, Width = 10.5, Damage = 28, Push = 54, Height = 26, Seconds = 1.0, Climb = 1.1 },
			Spit = { Tell = 1.2, Count = 5, Radius = 4.8, Damage = 18, Push = 22, Spread = 28, Height = 22 },
			Gust = { Tell = 1.1, Radius = 19, Damage = 14, Push = 72 },
			-- The RUNWAY LIGHTS switch is the real way in: pulled while she is up in the air (a Dive or a Spit), every
			-- runway light flashes, she is dazzled and crashes down: her chest glows for Stun seconds.
			Switch = { Text = "Runway lights", Icon = "💡", Hold = 0.6, Range = 10, Stun = 6, Cooldown = 12, NeedsUp = true },
			-- Last phase: the fuel tank burns; burning patches spread on the pad.
			Hazard = { Every = 3.5, Radius = 5, Seconds = 10, Damage = 5, Tick = 0.8, Max = 7 },
			Reward = { Coins = 80, Scrap = 8, Rope = 4, Medkit = 1 },
			LogEntry = "Airstrip fuel tank stencil: JET A · DEEPWELL CHARTER · SITE B RUN. The aid fuel went to Site B too.",
			WinLine = "Scorchbill flaps away over the sea, smoking.",
			IntroCutscene = "ScorchbillIntro",
			Clips = { -- Blender clips (ranim.py), played by FireBoss.client
				Idle = 132440328272727, Walk = 102796869695787, Attack = 98917650638911, Sweep = 105807367308121, Hit = 80070477274989, Phase = 91682750850249, Roar = 83694025175997, Weak = 79427871648036, Death = 98668138839582, -- ranim v2
			} :: { [string]: number }?,
			DrawRange = 460,
		},
		-- Specimen X, the Hatchery dragon (story.md "Specimen X"; the boss: "the dragon one too"). A three-way fight:
		-- it attacks the crew AND the aliens (any alien standing in one of its red warnings when it strikes takes
		-- Grunts.DragonDamage), while the aliens keep shooting at the crew (Grunts). The blue COOLANT valve on the tank
		-- freezes it (Switch): its throat sac glows. Shows after the crew's 3rd saucer win (AlienService: SaucerWins).
		SpecimenX = {
			Name = "Specimen X",
			Voice = "SpecimenX",
			Model = "SpecimenX",
			Profile = "SpecimenX",
			AfterFlag = "Seen_SaucerWin3" :: string?,
			SaucerWinsNeeded = 3,
			Arena = "Hatchery", -- the sandbar past the Lucky Gull wreck (BIG_LID Bearing 180): a little further out
			Bearing = 172,
			Distance = 900, -- x MAP_SPREAD from the crew's town
			Difficulty = 4,
			LookLength = 30,
			BodySize = Vector3.new(10, 9, 18),
			WeakOffset = Vector3.new(0, -0.5, -9.5), -- the glowing throat sac under its neck
			WeakSize = Vector3.new(3.2, 3.2, 3),
			WakeRange = 36,
			LeashRange = 100,
			LeaveGrace = 4,
			RetrySeconds = 30,
			HpPerPlayer = 3200,
			HitDamage = 10,
			HitRange = 15,
			BonkRange = 16,
			HitCooldown = 0.4,
			NoticeDelay = 2.0,
			FirstAttackDelay = 3.8,
			Gap = 1.7,
			MinTell = 0.8,
			PhasePause = 2,
			OpenSeconds = 0,
			OpenAfter = { Breath = 2.4 } :: { [string]: number }, -- it pants after a breath: the sac shows
			Phases = {
				{ At = 1, Speed = 1, Moves = { "Breath", "Tail", "Charge" } },
				{ At = 0.66, Speed = 0.85, Moves = { "Breath", "Tail", "Charge", "Spit", "Dive" } },
				{ At = 0.33, Speed = 0.72, Moves = { "Breath", "Charge", "Spit", "Dive" }, Hazard = true },
			},
			Breath = { Tell = 1.4, Length = 32, Arc = 50, Damage = 15, Push = 22 }, -- teal plasma
			Tail = { Tell = 1.2, Radius = 16, Damage = 12, Push = 45 },
			Charge = { Tell = 1.3, Length = 36, Width = 11, Damage = 16, Push = 55, Seconds = 0.9 },
			Spit = { Tell = 1.3, Count = 4, Radius = 4.5, Damage = 8, Push = 18, Spread = 28, Height = 0 }, -- hot gel
			Dive = { Tell = 1.6, Length = 60, Width = 11, Damage = 16, Push = 50, Height = 24, Seconds = 1.1, Climb = 1.2 },
			Gust = { Tell = 1.2, Radius = 18, Damage = 6, Push = 70 },
			Switch = { Text = "Coolant", Icon = "❄️", Hold = 0.6, Range = 10, Stun = 6, Cooldown = 20, NeedsUp = false },
			Hazard = { Every = 4, Radius = 4.5, Seconds = 9, Damage = 5, Tick = 0.8, Max = 6 }, -- hot gel puddles
			-- the alien crew: Count at a time, dropped from the saucer every Respawn s; each aims a red circle at a crew
			-- player (Tell s, Radius) then zaps it; one swing-hit takes HitDamage off their Health
			Grunts = { Count = 3, Health = 20, Respawn = 7, ShootEvery = 3.2, Tell = 1.0, Radius = 3.5, Damage = 6, Range = 46,
				Keep = 16, Speed = 9, DragonDamage = 40, Coins = 2 },
			Reward = { Coins = 100, Scrap = 10, Rope = 4, Medkit = 1 },
			LogEntry = "The Hatchery tank plate: SPECIMEN X · LINE 14-C · KEEP BELOW 4 °C. The core sample was alive.",
			WinLine = "Specimen X slumps into the shallows. The aliens flee!",
			StunLog = "Coolant! Specimen X froze: hit its glowing throat!",
			IntroCutscene = "SpecimenXIntro",
			-- Blender clips on its rig (ranim.py; the boss's rule): uploaded Animation ids; FireBoss.client plays them on the
			-- skin's Animator instead of the BoneRig waddle
			Clips = {
				Idle = 136710082327761, Walk = 74256281822016, Attack = 106038898720670, Sweep = 123114083237924, -- ranim v2
				Hit = 118299848509830, Phase = 116078271601001, Roar = 112879024867855, Weak = 73901387439266, Death = 125984839868735,
			} :: { [string]: number }?,
			DrawRange = 460,
		},
	},
	-- Fin, the backyard pool shark (FinService + Fin.client; story.md §4b "Fin"; brother A 2026-12-11 "add bosses",
	-- "underwater bosses too", "personality ... no static fighting"). The easy FIRST water fight. One pool per crew raft,
	-- in that crew's town (Bearing/Distance from the town centre, like a place). Fights only in its pool; never raids.
	-- Throw the Net (slot 1) on him: he gets tangled, rolls belly up by the rim and his pink gill glows: hit it.
	FIN = {
		Enabled = true,
		-- "Not happened yet": Fin's pool first shows after the crew's first big fish (FishingService sets this saved raft
		-- flag on a catch of RARE_FINDS rank >= BigFishRank). nil = there from the start.
		AfterFlag = "Seen_BigFish" :: string?,
		BigFishRank = 2, -- Rare and up (RARE_RARITIES ranks)
		Bearing = 290, Distance = 470, -- west of Palm Street, behind Gator Golf (clear of every place and road)
		PoolHalf = Vector2.new(26, 18), -- code-built pool (no BiomeBoss template): water half size X / Z
		HpPerPlayer = 550, MinHealth = 1000, MaxHealth = 2200,
		Difficulty = 1,
		WakeRange = 42,
		LeashRange = 110,
		RetrySeconds = 20,
		Size = Vector3.new(8.4, 8.0, 15.2),
		Look = "Fin" :: string?,
		LookLength = 25.0,
		CircleRadius = 11, CircleSpeed = 0.62,
		Telegraph = 1.0,
		Gap = { 2.6, 2.1, 1.7 },
		Phases = { 0.66, 0.33 },
		Patterns = {
			{ "Charge", "Slap", "Charge", "Float" },
			{ "Charge", "Dive", "Slap", "Float", "Charge" },
			{ "Dive", "Charge", "Charge", "Slap", "Float", "Dive" },
		},
		ChargeSpeed = 46, ChargeWidth = 6.5, ChargeDamage = 24, ChargePush = 42,
		SlapRadius = 10.5, SlapDamage = 18, SlapPush = 48,
		FloatTravel = 26, FloatSeconds = 1.0, FloatRadius = 5.2, FloatDamage = 14, FloatPush = 36,
		DiveDepth = 8, DiveSeconds = 2.2, BreachRadius = 8.5, BreachDamage = 26, BreachHeight = 9.5,
		NetReach = 5, -- extra studs on top of NET_RADIUS: a net this close to his middle tangles him
		TangleThrash = 1, -- seconds he thrashes in the net before rolling belly up
		GillSeconds = 4, -- the pink gill glows this long (>= 2) by the rim
		NetCooldown = 2.5, -- seconds after a gill window before a net can catch him again
		HitRange = 11, -- studs from the gill
		HitDamage = 20, HitCooldown = 0.35,
		AirRange = 14, -- underwater fighters this close to him get their air back while the gill glows (no drowning)
		FloatMesh = { Mesh = "128464467033973", Tex = "70539935262516", Size = Vector3.new(5.564, 5.362, 6), Scale = 1.3 }, -- Studio AI flamingo float
		IntroCutscene = "Fin",
		Reward = { Plank = 12, Scrap = 8, Plastic = 8, Rope = 4 },
		LogEntry = "Palm Street pool. Fin the shark: beaten! He sulks in the deep end now.",
		RadioLog = "Old radio, day 3: \"Bull sharks in flooded streets. Stay out of standing water.\" One got stuck in a pool.",
		WinLine = "Fin: \"Okay, okay... you win the pool.\"",
	},
	-- The update bosses (story.md "The update bosses"; the boss 2026-12-14: "build them but for a update"): Gulp,
	-- Pelly, Putt-Putt, Big Red, Cartzilla, The Keeper. HELD for a later update: Enabled stays false so a publish
	-- doesn't include them. In a test place, workspace:SetAttribute("UpdateBosses", true) turns them on (server and
	-- client both check UpdateBosses.On()). When off, nothing of theirs spawns, shows on the map or loads.
	UPDATE_BOSSES = {
		Enabled = true, -- ON (boss 2026-12-14: "do them ... includes everything inside of it")
		TestAttribute = "UpdateBosses",
		-- shared fight numbers (UpdateBossService): every move shows its tell first
		Telegraph = 1.15, AngryTell = 0.85, -- crisp telegraphs; enrages under 50% HP
		Gap = 2.3, AngryGap = 1.65,
		AngryShare = 0.5,
		WakeRange = 50, LeashRange = 150, LeaveGrace = 6, RetrySeconds = 25,
		HitRange = 9, HitDamage = 20, HitCooldown = 0.35,
		Bosses = {
			Gulp = {
				Name = "Gulp", Place = "WaterPark", Props = "WavePool", Look = "Gulp" :: string?,
				LairHalf = Vector2.new(46, 38), LairRise = 1.2, DeckColor = Color3.fromRGB(220, 210, 190), DeckMaterial = Enum.Material.Concrete,
				BodySize = Vector3.new(9, 6, 30), BodyOffset = Vector3.new(0, 3, 0), WeakSize = Vector3.new(6, 3, 8), WeakOffset = Vector3.new(0, 1.2, -2),
				Color = Color3.fromRGB(60, 66, 58), TiredSeconds = 4.5,
				HpPerPlayer = 1100, MinHealth = 2400, MaxHealth = 4800, Difficulty = 2,
				Moves = {
					WaveMaker = { Kind = "Ring", Radius = 22, Damage = 22, Push = 42, Jumpable = true, Seconds = 0.9 },
					SlideRush = { Kind = "Lane", Rush = true, Length = 60, Width = 10, Speed = 46, Damage = 28, Push = 48, ComboNext = "TailWhip", Weak = true },
					TailWhip = { Kind = "Ring", Radius = 19, Damage = 20, Push = 44, Seconds = 0.65 },
					RollSnap = { Kind = "Spots", Radius = 7.5, Damage = 24, Leap = true },
					SwampSurge = { Kind = "PowerUp", Henchmen = "Crab", Count = 2, Seconds = 1.4 },
				},
				Pattern = { "RollSnap", "SlideRush", "SwampSurge", "WaveMaker", "TailWhip", "SlideRush" },
				Reward = { Scrap = 14, Rope = 6, Medkit = 1, Coins = 45 },
				LogEntry = "Splash Cove. Gulp, the wave-pool gator: beaten!",
				ClueLog = "Splash Cove water log: MAR 14 2:30 PM pool turned purple. Deepwell truck pumped bay water IN.",
				ClueTitle = "Pool water log", ClueText = "MAR 14 · 2:30 PM\nPool turned PURPLE.\nDeepwell truck pumped bay water IN.",
			},
			Pelly = {
				Name = "Pelly", Place = "ShrimpDocks", Props = "IceHouse", Look = "Pelly" :: string?,
				LairHalf = Vector2.new(40, 34), LairRise = 6, DeckColor = Color3.fromRGB(170, 175, 180), DeckMaterial = Enum.Material.CorrodedMetal,
				BodySize = Vector3.new(14, 9, 12), BodyOffset = Vector3.new(0, 6, 0), WeakSize = Vector3.new(4, 4, 4), WeakOffset = Vector3.new(0, 4, -6),
				Color = Color3.fromRGB(150, 120, 90), TiredSeconds = 4,
				HpPerPlayer = 950, MinHealth = 2200, MaxHealth = 4200, Difficulty = 2,
				Moves = {
					DiveBomb = { Kind = "Spots", Radius = 8.5, Damage = 26, Leap = true, ComboNext = "WingGust", Weak = true },
					PouchScoop = { Kind = "Lane", Rush = true, Length = 50, Width = 8.5, Speed = 50, Damage = 18, Push = 62, ComboNext = "BeakSnap" },
					BeakSnap = { Kind = "Lane", Rush = false, Length = 34, Width = 12, Damage = 22, Push = 44, Seconds = 0.55 },
					WingGust = { Kind = "Lane", Rush = false, Length = 42, Width = 18, Damage = 14, Push = 72, Seconds = 1.2 },
					FrenzyCall = { Kind = "PowerUp", Henchmen = "Crab", Count = 2, Seconds = 1.4 },
				},
				Pattern = { "WingGust", "DiveBomb", "FrenzyCall", "PouchScoop", "DiveBomb" },
				Reward = { Scrap = 10, Rope = 8, Sardine = 6, Coins = 40 },
				LogEntry = "Shrimp Docks. Pelly, the giant pelican: beaten!",
				ClueLog = "Shrimp boat log: DEEPWELL PAID US TO DUMP OUR CATCH IN THE BAY MAR 13.",
				ClueTitle = "Shrimp boat log", ClueText = "MAR 13\nDeepwell PAID us to dump\nour catch in the bay.",
			},
			PuttPutt = {
				Name = "Putt-Putt", Place = "MiniGolf", Props = "Windmill", Look = "PuttPutt" :: string?,
				LairHalf = Vector2.new(42, 36), LairRise = 3, DeckColor = Color3.fromRGB(90, 160, 80), DeckMaterial = Enum.Material.Grass,
				BodySize = Vector3.new(16, 10, 18), BodyOffset = Vector3.new(0, 5, 0), WeakSize = Vector3.new(3, 3, 3), WeakOffset = Vector3.new(0, 2.5, -10),
				Color = Color3.fromRGB(90, 85, 60), TiredSeconds = 4.5,
				HpPerPlayer = 1200, MinHealth = 2800, MaxHealth = 5200, Difficulty = 2,
				Moves = {
					Snap = { Kind = "Spots", Radius = 7.5, Damage = 30, Leap = true, ComboNext = "SailSpin", Weak = true },
					SailSpin = { Kind = "Ring", Radius = 21, Damage = 22, Push = 46, Jumpable = true, Seconds = 1.2 },
					ShellCharge = { Kind = "Lane", Rush = true, Length = 56, Width = 11, Speed = 46, Damage = 26, Push = 52 },
					BallBurp = { Kind = "Spots", Radius = 5.5, Damage = 18, Count = 4 },
					Overdrive = { Kind = "PowerUp", Henchmen = "Raccoon", Count = 2, Seconds = 1.4 },
				},
				Pattern = { "BallBurp", "Snap", "Overdrive", "ShellCharge", "SailSpin", "Snap" },
				Reward = { Scrap = 16, Rope = 4, Medkit = 1, Coins = 45 },
				LogEntry = "Gator Golf. Putt-Putt, the windmill turtle: beaten!",
				ClueLog = "Scorecard: PAR 3 · MAR 14 · Deepwell Fun Day team \"RIG 7\".",
				ClueTitle = "Scorecard", ClueText = "MAR 14 · Fun Day\nTeam: RIG 7 (Deepwell)\nHole 9: OUT OF ORDER",
			},
			BigRed = {
				Name = "Big Red", Place = "FireStation", Props = "HoseTower", Look = "BigRed" :: string?,
				LairHalf = Vector2.new(44, 36), LairRise = 2, DeckColor = Color3.fromRGB(150, 150, 150), DeckMaterial = Enum.Material.Concrete,
				BodySize = Vector3.new(12, 10, 12), BodyOffset = Vector3.new(0, 5, 0), WeakSize = Vector3.new(4, 4, 4), WeakOffset = Vector3.new(0, 7, -3),
				Color = Color3.fromRGB(200, 60, 50), TiredSeconds = 4,
				HpPerPlayer = 1150, MinHealth = 2600, MaxHealth = 5000, Difficulty = 2, HomeZ = 10,
				Moves = {
					HoseLash = { Kind = "Lane", Rush = false, Length = 48, Width = 7.5, Damage = 24, Push = 48, Seconds = 0.7, ComboNext = "TentacleSlam" },
					TentacleSlam = { Kind = "Ring", Radius = 20, Damage = 22, Push = 46, Seconds = 0.7 },
					InkCloud = { Kind = "Cloud", Seconds = 3 },
					LadderSlam = { Kind = "Lane", Rush = false, Length = 38, Width = 5.5, Damage = 30, Push = 34, Seconds = 0.4, Weak = true },
					HydrantSurge = { Kind = "PowerUp", Henchmen = "Soggy", Count = 2, Seconds = 1.4 },
				},
				Pattern = { "HoseLash", "LadderSlam", "HydrantSurge", "InkCloud", "HoseLash", "LadderSlam" },
				Reward = { Scrap = 14, Rope = 8, Medkit = 1, Coins = 40 },
				LogEntry = "Fire Station. Big Red, the hose-tower octopus: beaten!",
				ClueLog = "Dispatch printout: DEEPWELL REQUESTS ALL UNITS AT PIER 1-5 PM. DO NOT RESPOND TO RIG 7.",
				ClueTitle = "Dispatch printout", ClueText = "MAR 14\nDEEPWELL: all units at pier 1-5 PM.\nDO NOT respond to RIG 7.",
			},
			Cartzilla = {
				Name = "Cartzilla", Place = "SuperMart", Props = "CartCorral", Look = "Cartzilla" :: string?,
				LairHalf = Vector2.new(46, 38), LairRise = 8, DeckColor = Color3.fromRGB(110, 110, 115), DeckMaterial = Enum.Material.Asphalt,
				BodySize = Vector3.new(14, 11, 14), BodyOffset = Vector3.new(0, 5.5, 0), WeakSize = Vector3.new(4, 4, 4), WeakOffset = Vector3.new(0, 5, 0),
				Color = Color3.fromRGB(180, 180, 185), TiredSeconds = 4.5,
				HpPerPlayer = 1250, MinHealth = 3000, MaxHealth = 5400, Difficulty = 2,
				Moves = {
					CartStampede = { Kind = "Lane", Rush = false, Length = 60, Width = 14, Damage = 26, Push = 54, Seconds = 1.0, ComboNext = "AisleSmash", Weak = true },
					AisleSmash = { Kind = "Ring", Radius = 18, Damage = 22, Push = 50, Seconds = 0.65 },
					CorralCrush = { Kind = "Ring", Radius = 19, Damage = 24, Push = 48, Seconds = 0.6 },
					PriceGun = { Kind = "Spots", Radius = 5.5, Damage = 14, Count = 4 },
					CleanupCrew = { Kind = "PowerUp", Henchmen = "Soggy", Count = 2, Seconds = 1.4 },
				},
				Pattern = { "PriceGun", "CartStampede", "CleanupCrew", "CorralCrush", "CartStampede" },
				Reward = { FoodCan = 4, WaterBottle = 4, Medkit = 2, Coins = 50 },
				LogEntry = "SuperMart. Cartzilla, the cart mimic: beaten!",
				ClueLog = "Aid manifest: SENT EAST BY DEEPWELL: 400 PALLETS. LEFT FOR SUNNY BAY: 12.",
				ClueTitle = "Aid manifest", ClueText = "SENT EAST BY DEEPWELL: 400 pallets\nLEFT FOR SUNNY BAY: 12",
			},
			Keeper = {
				Name = "The Keeper", Landmark = "Lighthouse", PlaceRadius = 22, FromPlace = 38, Props = "Gallery", Look = "Keeper" :: string?,
				LairHalf = Vector2.new(34, 30), LairRise = 4, DeckColor = Color3.fromRGB(130, 128, 120), DeckMaterial = Enum.Material.Slate,
				BodySize = Vector3.new(5, 12, 4), BodyOffset = Vector3.new(0, 6, 0), WeakSize = Vector3.new(2.5, 2.5, 2.5), WeakOffset = Vector3.new(0, 8, -1.6),
				Color = Color3.fromRGB(110, 140, 120), TiredSeconds = 4,
				HpPerPlayer = 1050, MinHealth = 2400, MaxHealth = 4400, Difficulty = 2,
				Moves = {
					LampSweep = { Kind = "Lane", Rush = false, Length = 52, Width = 8.5, Damage = 24, Push = 38, Seconds = 1.2, ComboNext = "HookLunge", Weak = true },
					HookLunge = { Kind = "Lane", Rush = true, Length = 46, Width = 9, Speed = 48, Damage = 22, Push = 46 },
					FogHorn = { Kind = "Ring", Radius = 19, Damage = 16, Push = 72, Seconds = 0.6 },
					Lantern = { Kind = "Spots", Radius = 6.5, Damage = 20, Count = 3 },
					BeaconOvercharge = { Kind = "PowerUp", Henchmen = "Soggy", Count = 2, Seconds = 1.4 },
				},
				Pattern = { "Lantern", "LampSweep", "BeaconOvercharge", "FogHorn", "LampSweep" },
				Reward = { Scrap = 10, Rope = 6, Medkit = 1, Coins = 40 },
				LogEntry = "Lighthouse. The Keeper is old Walt again. The light shines!",
				ClueLog = "Walt's log: Deepwell boats went EAST at 2:14 pm. They knew. Keep the light on for the rest.",
				ClueTitle = "Keeper's log", ClueText = "Deepwell boats went EAST at 2:14 pm.\nThey knew.\nKeep the light on for the rest.\n— Walt",
			},
		},
	},
	-- Big Yellow, the school-bus hermit crab (BigYellowService + BigYellow.client; story.md "Big Yellow"; the boss
	-- approved it 2026-12-13: "yes but blender realistic a bit shiny texture not smooth"). One per crew, in the back lot
	-- of its town's Sunny Bay Bus Yard (code-built: the lot, space 7 with the drag marks, the whiteboard, the shells).
	-- Asleep by day, roams the lot at night, fights at night only. Every attack shows its tell first.
	BIG_YELLOW = {
		Enabled = true,
		Place = "BusYard", -- ACT1_PLACES name: the lot is built next to it, on the side facing the raft
		PlaceRadius = 110, -- the place's radius when its template isn't in this place (a test place)
		FromPlace = 20, -- studs between the place's edge and the lot's edge
		FallbackBearing = 300, FallbackDistance = 900, -- no BusYard in ACT1_PLACES: from the raft
		LotHalf = Vector2.new(48, 38), -- lot half size (x across, z deep)
		LotRise = 0.9, -- the lot's top over the sea line (the high corner of the yard)
		HomeOffset = Vector3.new(4, 0, -12), -- where Bus 7 sleeps now (lot space; space 7 is at x 6, the back row)
		HomeYaw = 12, -- degrees: parked a bit crooked (it moved itself)
		BodySize = Vector3.new(13.0, 11.8, 43.0), -- ~1.5x larger bus hermit crab
		BodyOffset = Vector3.new(0, 9.8, -1.8),
		BellyOffset = Vector3.new(0, 8.8, 19.5), -- the weak spot: in the back emergency door
		BusLength = 45, -- scaled school-bus shell length
		Look = "BigYellow" :: string?, -- BLENDER_MODELS key (BigYellow.client); nil / not loaded = a simple block bus
		HpPerPlayer = 650, MinHealth = 1250, MaxHealth = 2800,
		Difficulty = 2,
		WakeRange = 55,
		LeashRange = 140,
		LeaveGrace = 5,
		RetrySeconds = 25,
		WalkSpeed = 10.5,
		Telegraph = 1.15,
		AngryTell = 0.85,
		Gap = { 2.5, 2.0, 1.6 },
		Phases = { 0.66, 0.33 }, -- health shares: it hides (Doors Shut), the last one makes it angry (double charge)
		Patterns = {
			{ "Charge", "Grab", "Charge", "Spin" },
			{ "Charge", "Spin", "Grab", "Charge" },
			{ "Charge", "Grab", "Spin", "Charge", "Charge" },
		},
		ChargeSpeed = 34, ChargeWidth = 10, ChargeLength = 70, ChargeDamage = 16, ChargePush = 45,
		TiredSeconds = 4.5, -- the back door hangs open this long after a charge: hit the belly
		GrabSpot = Vector3.new(6.5, 0, -15.5), -- where the claw lands (bus space: right of the nose)
		GrabRadius = 6.5, GrabDamage = 14, GrabPush = 36,
		SpinRadius = 17, SpinSeconds = 1.2, SpinDamage = 12, SpinPush = 40,
		HideSeconds = 7, Minions = 3, -- Doors Shut: little crabs (MutantService "Crab" stage 1)
		HitRange = 10, HitDamage = 20, HitCooldown = 0.35,
		ClangRange = 6, -- studs from the bus box: a hit there goes clang
		IntroCutscene = "BigYellow",
		Reward = { Scrap = 14, Rope = 6, Medkit = 1, Coins = 40 },
		LogEntry = "Bus Yard. Big Yellow, the bus crab: beaten!",
		ClueLog = "Bus 7's clipboard: MARCH 14 · 7:40 AM · ALL ROUTES TO PIER · GAS PAID BY DEEPWELL. Deepwell wanted every kid on the pier.",
		ClueTitle = "Bus driver's clipboard",
		ClueText = "MARCH 14 · 7:40 AM\nALL ROUTES TO PIER\nGAS PAID BY DEEPWELL",
		Whiteboard = "MAR 16 — WHO MOVED BUS 7??\nNobody has the keys.\nMAR 19 — 7 moved AGAIN.",
		RadioLog = "Old radio, day 2: \"Fish and Wildlife: crabs coming ashore in flooded streets. Leave them be.\"",
	},
	-- Neon, the giant glowing jellyfish (NeonService + Neon.client; story.md "Neon, the jelly on the mall sign"; brother A
	-- 2026-12-11: "underwater bosses too", "I want way more events and personality wise animations ... not static
	-- fighting"). Lives under the water by the Sunny Bay Mall, wrapped round the mall's sunken neon sign; never leaves
	-- its lair. Open from day 1 (nothing locked). Swim close to wake it. Every attack shows a yellow / glowing tell first.
	-- Weak spot: pull the switch on the sign (hold prompt) and the sign blasts light: Neon's top glows pink for
	-- OpenSeconds; hit it. Phases at 66% / 33% (Stages): faster attacks, more babies.
	NEON = {
		Enabled = true,
		-- "Not happened yet": Neon first shows after the crew's first saucer win (AlienService sets this saved raft flag).
		-- nil = there from the start.
		AfterFlag = "Seen_SaucerWin" :: string?,
		Name = "Neon",
		Place = "Mall", -- ACT1_PLACES name: the lair sits in front of this place, on the side facing the raft
		SpotName = "NeonSign", -- optional part in the Mall model (docs/map.md): where the sign stands (X/Z only)
		FromPlace = 40, -- no NeonSign part: studs past the place's edge toward the raft
		FallbackBearing = 10, -- no Mall in ACT1_PLACES: this bearing / distance from the raft
		FallbackDistance = 320,
		MinDepth = 30, -- studs of water the sign needs; shallower (a bank, an island) -> step DeepStep toward the raft, up to DeepTries
		DeepStep = 20,
		DeepTries = 8,
		InWaterAbove = 2, -- studs over the sea surface a crew root may be and still count as in the fight (a raft deck is higher)
		Scale = 2.2, -- look size x the generated mesh (CreatureParts.Neon, 9 studs tall) = about 20 studs tall
		-- remake-neon: the look = the rigged Blender moon jelly (BLENDER_MODELS key; Neon.client), built at its game size
		-- for Scale above (bell 14.4 wide, 20 tall, rim plane on the Body middle). nil (or not loaded yet) = the old
		-- CreatureParts "Neon" pieces.
		Look = "Neon" :: string?,
		HoverOverFloor = 20, -- studs: Neon's middle over the sea floor (kept CeilingGap under the surface)
		CeilingGap = 12,
		BoxSize = Vector3.new(14, 14, 14), -- the server's invisible body (aim, boss bar, lunge target)
		Health = 4500,
		HealthPerCrew = 900,
		Difficulty = 3,
		WakeRange = 45,
		LeashRange = 130,
		RetrySeconds = 40,
		IntroCutscene = "NeonIntro",
		NoticeDelay = 2.0,
		FirstAttackDelay = 3.8,
		Stages = { 0.66, 0.33 },
		AttackEvery = { 2.5, 2.0, 1.55 },
		Drift = 7.5,
		ZapTell = 1.15,
		ZapLength = 52,
		ZapWidth = 6.5,
		ZapDamage = 26,
		-- Pulse ring: a glowing ring spreads out flat at a swimmer's height; be above or below it
		RingTell = 1.2,
		RingSpeed = 20, -- studs a second
		RingMax = 55, -- studs: gone at this size
		RingBand = 3, -- studs: how thick the ring is (sideways)
		RingHalf = 2.5, -- studs: up or down this much and it misses you
		RingDamage = 10,
		-- Suck: it pulls the water in; swim away (a kick gets you out at once)
		SuckTell = 1.2,
		SuckSeconds = 3.5,
		SuckRange = 55, -- studs: swimmers this close are pulled
		SuckPull = 9, -- studs a second toward its mouth (normal swimming is faster)
		SuckCore = 9, -- studs from its mouth: stung every SuckTick
		SuckTick = 0.5,
		SuckDamage = 7,
		-- Baby jellies: little glowing jellies that drift after you and sting a little; one hit pops them
		Babies = { 3, 3, 4 }, -- dropped per Babies attack, per stage
		BabyMax = 6, -- alive at once
		BabySpeed = 7,
		BabyLife = 22, -- seconds, then they drift off
		BabySting = 5,
		BabyStingRange = 3.5,
		BabyHitRange = 12,
		-- The switch on the sign: the weak-spot window
		SwitchHold = 0.4, -- seconds to hold the prompt
		SwitchRange = 11, -- studs (prompt distance)
		SwitchCooldown = 7, -- seconds after a window ends before the switch works again
		OpenSeconds = { 4, 3.5, 3 }, -- the pink top glows this long, per stage (>= 2.5)
		HitDamage = 12,
		HitRange = 18, -- studs from the pink top
		HitCooldown = 0.4,
		Reward = { Plastic = 8, Scrap = 6, Rope = 3 },
		LogEntry = "Sunny Bay Mall. The jelly let go of the sign and swam out to sea, blinking like the big light over the bay. The sign's power box: DEEPWELL SPONSOR · NEVER SWITCH OFF.",
		WinLine = "💡 Neon swims home!",
		Pink = Color3.fromRGB(255, 120, 200),
	},
	-- Gear (GearService, docs/gear.md; brother A 2026-12-09 "starter weapon, all weapons and damage, all armor").
	-- Your best weapon is the one in your hand and your best armor is always worn: no choosing. Power multiplies
	-- every hit on mimics, iguanas and bosses; LootMult is break-in speed (Crowbar best). Cut = share of damage armor takes off.
	-- Mesh/Texture = Studio AI meshes (docs/assets.md); "" = a plain stand-in part. Length = studs along its long (Y) side.
	-- Grip = where your hand holds it, as a share of Length from the centre (-0.38 = near the bottom; + = the top end).
	GEAR_WEAPONS = {
		-- Starter (brother A 2026-12-10 "instead of spear to start off have a butter knife"): a butter knife, Studio AI
		-- mesh (lying along Z: GearService stands it up). The spear is now the first weapon you craft (CRAFT_RECIPES).
		{ Name = "ButterKnife", Title = "Butter Knife", Icon = "🍴", Power = 1, LootMult = 1, Starter = true, Mesh = "103878407405865", Texture = "133555179446621", Length = 2, Grip = -0.3, TipUp = true }, -- TipUp: its blade is at the mesh -Z end
		{ Name = "Spear", Title = "Fishing Spear", Icon = "🔱", Power = 1.4, LootMult = 1, Mesh = "107897375879109", Texture = "138643937763805", Length = 4.6, Grip = -0.15 },
		{ Name = "Crowbar", Title = "Crowbar", Icon = "🔧", Power = 1.7, LootMult = 2.5, Mesh = "139764452369090", Texture = "75419341006534", Length = 3.0, Grip = -0.38 }, -- polish pass 2026-12-11: a real crowbar (claw + wedge), was an orange stick
		{ Name = "BoatHook", Title = "Boat Hook", Icon = "🏑", Power = 2.1, LootMult = 1.2, Mesh = "138423423316886", Texture = "133899272297424", Length = 3.2, Grip = 0.4 },
		{ Name = "Machete", Title = "Machete", Icon = "🔪", Power = 2.7, LootMult = 1.5, Mesh = "137938088073167", Texture = "77787178876634", Length = 2.8, Grip = -0.38 },
		{ Name = "SalsWrench", Title = "Big Sal's Wrench", Icon = "🔧", Power = 3.5, LootMult = 2, Mesh = "80771429012063", Texture = "86839185177084", Length = 3.4, Grip = -0.38 },
	},
	GEAR_ARMOR = {
		{ Name = "LifeJacket", Title = "Life Jacket", Icon = "🦺", Cut = 0.1 },
		{ Name = "HardHat", Title = "Hard Hat", Icon = "⛑️", Cut = 0.2 },
		{ Name = "Wetsuit", Title = "Wetsuit", Icon = "🤿", Cut = 0.3 },
		{ Name = "BarnacleArmor", Title = "Barnacle Armor", Icon = "🐚", Cut = 0.4 },
	},
	-- Tiered boss armor (GearService.Damage): scales weapon damage against tougher bosses so starter gear
	-- cannot trivially cheese mid/late bosses, while remaining skill-beatable (never hard-locked; min 1 dmg).
	-- Boss tiers: 1 = Early/normal, 2 = Mid (Update Bosses, Big Sal), 3 = Late/Day 100 (Shellback, Iggy Rex).
	-- Weapon tiers: 0 = Starter, 1 = Crafted/Utility/Starter Blaster, 2 = Rare/Boss Melee & Dedicated Firearms.
	BOSS_ARMOR = {
		WeaponTier = {
			ButterKnife = 0,
			Paddle = 0,
			Spear = 1,
			Crowbar = 1,
			BoatHook = 1,
			Axe = 1,
			FlareGun = 1,
			NailGun = 1,
			HarpoonGun = 1,
			AlienBlaster = 1,
			Machete = 2,
			SalsWrench = 2,
			PipeBlaster = 2,
			Pistol = 2,
			PumpShotgun = 2,
			ScopedRifle = 2,
		},
		Multipliers = {
			[1] = { [0] = 1.0, [1] = 1.0, [2] = 1.0 },
			[2] = { [0] = 0.55, [1] = 0.85, [2] = 1.0 },
			[3] = { [0] = 0.35, [1] = 0.65, [2] = 1.0 },
		},
	},
	-- Real looks made in Blender (art/blender/scripts/real/tools2.py, FBX in SunnyBayUploads\tools3; 2026-12-14 boss:
	-- "every item looks like what it really is"). ToolLookService loads Model (an uploaded FBX asset id) once with
	-- InsertService and uses its MeshPart, TextureID = Texture. Model = 0: not uploaded yet -> the rod is a plain
	-- parts rod, the sack / jacket / armor are not drawn (as before).
	-- Rod: held like a weapon (Grip = share of its length from the centre; long side = +Y, tip up).
	-- Offset = the mesh's box centre from its authored origin (studs, Roblox axes; tools2.json "centre_roblox_xyz"):
	-- rod origin = the pole's axis, worn origin = the upper torso centre, sack origin = its belt loop top.
	-- Worn: made for a 2 x 1.6 x 1 upper torso, scaled to yours. Turn = degrees about Y if an upload faces wrong.
	-- Sack: hangs at the left hip, its belt loop at the top of the hip.
	TOOL_MODELS = {
		FishingRod = { Model = 109368933719624, Texture = "rbxassetid://100426025417375", Grip = -0.36, Offset = Vector3.new(-0.067, 0.025, -0.208), Turn = 0 },
		BigSack = { Model = 109594240714536, Texture = "rbxassetid://90979865208271", Offset = Vector3.new(0.011, -0.74, -0.037), Turn = 0 },
		LifeJacket = { Model = 131802348248637, Texture = "rbxassetid://97419051008945", Offset = Vector3.new(0, 0.065, -0.075), Turn = 0 },
		BarnacleArmor = { Model = 125934608577407, Texture = "rbxassetid://92228006427048", Offset = Vector3.new(0, 0.004, -0.001), Turn = 0 },
	},
	-- Real PBR held looks (boss 2026-12-14 "Upload all 14"; art/blender/scripts/real/heldpbr.py, SunnyBayUploads\pbr-held\v1).
	-- Server HeldPbr loads Model (FBX) once and dresses it with Shared.Looks.Held<Name> (colour, normal, roughness, metal
	-- maps). Used first by weapons + axe (GearService), rod / sack / jacket / armor (ToolLookService), Harpoon + Nail Gun
	-- (GunService) and the throw net (DebrisService); if it fails to load the older look above is used. Offset = the
	-- mesh's box centre from its authored origin (heldpbr.json). Remove a line to go back to the old look for that item.
	-- Written by tools/heldpbr-wire.py from the upload ids.
	HELD_PBR = {
		-- BEGIN heldpbr-wire (generated)
		Axe = { Model = 129102009512897, Offset = Vector3.new(-0.0, 0.015, -0.11) },
		BarnacleArmor = { Model = 138581922698154, Offset = Vector3.new(0.0, 0.008, 0.001) },
		BigSack = { Model = 128046186613812, Offset = Vector3.new(0.01, -0.744, -0.034) },
		BoatHook = { Model = 82702933360096, Offset = Vector3.new(-0.0, -0.01, -0.125) },
		ButterKnife = { Model = 97513252952226, Offset = Vector3.new(-0.025, -0.018, 0.0) },
		Crowbar = { Model = 115052492165780, Offset = Vector3.new(-0.0, -0.107, -0.276) },
		FishingRod = { Model = 113214463496549, Offset = Vector3.new(-0.069, 0.025, -0.208) },
		HarpoonGun = { Model = 73892096751529, Offset = Vector3.new(0.063, 0.177, -0.815) },
		LifeJacket = { Model = 78677287876801, Offset = Vector3.new(-0.0, 0.065, -0.075) },
		Machete = { Model = 106253052745267, Offset = Vector3.new(-0.0, 0.01, -0.07) },
		NailGun = { Model = 139718102717576, Offset = Vector3.new(-0.0, -0.01, -0.686) },
		Net = { Model = 136232484753866, Offset = Vector3.new(-0.007, -1.041, 0.0) },
		SalsWrench = { Model = 93617491140775, Offset = Vector3.new(-0.0, -0.05, -0.082) },
		Spear = { Model = 126051594425798, Offset = Vector3.new(-0.0, -0.175, 0.0) },
		-- END heldpbr-wire
	},
	-- Real PBR boats (toy-look step 2; art/blender/scripts/real/boatpbr.py, SunnyBayUploads\pbr-boats\v1). Server HeldPbr.Boat
	-- loads Model once (BoatService preloads at Start) and dresses it with Shared.Looks.Boat<Kind>; BoatService puts it at
	-- Offset (its box centre in boat space) and hides the part boat (still the collision). Seats = seat-part centres that
	-- move to the new benches/chair. Remove a line = the older look. Written by tools/boatpbr-wire.py.
	BOAT_PBR = {
		-- BEGIN boatpbr-wire (generated)
		Airboat = { Model = 139258548169754, Offset = Vector3.new(-0.0, 3.1, -0.24), Seats = { DriverSeat = Vector3.new(0, 2.8, 1.3), Seat1 = Vector3.new(-1.6, 1.4, -2.2), Seat2 = Vector3.new(0, 1.4, -2.2), Seat3 = Vector3.new(1.6, 1.4, -2.2) } },
		Dinghy = { Model = 135032054930845, Offset = Vector3.new(0.0, 1.2, -0.365) },
		JetSki = { Model = 103942545220937, Offset = Vector3.new(-0.0, 0.516, -0.405) },
		-- END boatpbr-wire
	} :: { [string]: { Model: number, Offset: Vector3, Seats: { [string]: Vector3 }? } },
	-- Held things sit in the fist and follow the hand (brother A 2026-12-14: "the hand holds an object. If it's a spear
	-- and the hand is down, the spear is going to be tilted"). Shared.HeldItem welds every held thing (players' weapons,
	-- axe, net, guns; Soggies' weapons) to the hand with these numbers; HeldPose.client bends the arm in third person.
	-- Palm = how far below the hand's centre the fist grips (share of the hand's height).
	-- Per item: Tilt = degrees the business end leans from straight out of the fist toward the elbow (+) or the
	-- fingers (-; a Soggy drags its pipe tip-down). Elbow / Shoulder = the idle arm bend (degrees forward) while
	-- holding it: a spear's tip leans forward-up from a low hand, heavy things (axe, Sal's wrench) rest on the
	-- shoulder; swings, carries and seats play over it. OffHand = share of the gun's length where the left hand
	-- holds it (IKControl on the left arm; two-handed guns only).
	HELD_ITEMS = {
		Palm = 0.3,
		PoseSeconds = 0.25, -- blend in / out
		Default = { Elbow = 20 },
		Items = {
			ButterKnife = { Elbow = 15 },
			Spear = { Elbow = 55, Shoulder = 8 },
			FishingRod = { Elbow = 45, Shoulder = 5 }, -- rod tip up and forward, like holding it before a cast
			BoatHook = { Elbow = 55, Shoulder = 8 },
			Crowbar = { Elbow = 30 },
			Machete = { Elbow = 30 },
			SalsWrench = { Elbow = 130, Shoulder = 18 },
			Axe = { Elbow = 125, Shoulder = 15 },
			Net = { Elbow = 10 },
			Gun = {}, -- Gun.client plays its own hold animation
			HarpoonGun = { OffHand = 0.55 },
			WaterCannon = { OffHand = 0.5 },
			PipeBlaster = { OffHand = 0.5 },
			-- a/guns-2: the pistol in one hand (Gun hold pose); long guns and the squishy blaster in two
			PumpShotgun = { OffHand = 0.6 },
			ScopedRifle = { OffHand = 0.55 },
			AlienBlaster = {}, -- barrel points forward from the fist; its face looks back at you
			Oar = { Tilt = -40 },
			Pipe = { Tilt = -40 },
			Anchor = { Tilt = -30 },
		},
	},
	OWNER_ADMIN = {
		Name = "Jalealking12",
		RequestCooldown = 0.15,
		WalkSpeed = 32,
		SpawnForward = 15,
		WaterDepth = 6,
		ScrapGrant = 1000,
		PearlGrant = 500,
		TestDays = { 1, 17, 50, 100 },
		MenuKey = Enum.KeyCode.F2,
		MutantSpawnRadius = 18,
		MutantSpawnOffset = Vector2.new(0, -8),
		GatorHealth = 100,
		TeleportHeight = 3,
		BossTeleportOffset = Vector3.new(0, 0, 18),
	},
	GEAR_SWING_ANIM = "86856138499345", -- Studio AI generate_animation: one-handed club swing, in place
	-- Combo swing clips (brother A 2026-12-09 "combat animations", Studio AI): COMBOS moves pick one by number.
	GEAR_COMBO_ANIMS = { "86856138499345", "97205761662929", "138790576571586" }, -- 1 swing, 2 backhand, 3 overhead smash
	-- Combos by weapon (brother A 2026-12-11: "combos depend on weapon in hand and controls only show combo if weapon is
	-- in hand"). Only with the weapon out (hotbar Fight slot): empty hands or a rod / net / axe / food = no combo.
	-- CombatFeelService counts landed hits (each within Window s of the last, + COMBAT_FEEL.ComboSlack); hit number
	-- Hits is the finisher: FinisherMult damage and FinisherShove studs of shove. The kind comes from the weapon the
	-- server says you own (GearService.WeaponOf), never from the client. Weapon.client plays Moves[step]:
	-- Anim = GEAR_COMBO_ANIMS clip, Speed = its play speed, Pose = a body move on top (ActionAnims.Strike: Poke, Lunge,
	-- Smash, Sweep, Spin, Cross). Swings stay GEAR_SWING_COOLDOWN apart (the servers take a hit every 0.4 s).
	-- Icon = the finisher picture on the combo pips above you (ComboHud.client).
	COMBOS = {
		ByWeapon = { ButterKnife = "Blade", Spear = "Pole", Crowbar = "Club", BoatHook = "Pole", Machete = "Blade", SalsWrench = "Heavy" },
		Kinds = {
			-- spear / pole: two quick pokes, then a long lunge forward
			Pole = { Hits = 3, Window = 0.6, FinisherMult = 1.45, FinisherShove = 5, Icon = "⚡", Moves = {
				{ Anim = 1, Speed = 2.2, Pose = "Poke" }, { Anim = 1, Speed = 2.2, Pose = "Poke" }, { Anim = 3, Speed = 1.5, Pose = "Lunge" },
			} },
			-- bat / pipe / club: two swings, then an overhead smash with a small ground shock
			Club = { Hits = 3, Window = 0.65, FinisherMult = 1.5, FinisherShove = 3.5, Icon = "💥", Moves = {
				{ Anim = 1, Speed = 1.6 }, { Anim = 2, Speed = 1.6 }, { Anim = 3, Speed = 1.25, Pose = "Smash" },
			} },
			-- anchor / heavy: a slow wide sweep, then a full spin
			Heavy = { Hits = 2, Window = 0.9, FinisherMult = 1.8, FinisherShove = 5.5, Icon = "🌀", Moves = {
				{ Anim = 2, Speed = 1.05, Pose = "Sweep" }, { Anim = 1, Speed = 1.2, Pose = "Spin" },
			} },
			-- blade / machete: three fast slashes, then a cross-cut
			Blade = { Hits = 4, Window = 0.55, FinisherMult = 1.35, FinisherShove = 3, Icon = "❌", Moves = {
				{ Anim = 1, Speed = 2.1 }, { Anim = 2, Speed = 2.1 }, { Anim = 1, Speed = 2.1 }, { Anim = 2, Speed = 1.7, Pose = "Cross" },
			} },
		},
		LungeSpeed = 34, -- studs/s forward during the Pole finisher's lunge (client, your own body)
		LungeTime = 0.16,
		ShockRadius = 7, -- studs: the Club finisher's ground ring (a look; the server's shove is the push)
	},
	-- Fight feel (A-AI 2026-12-11, brother A: "I don't want static fighting. It feels boring."). CombatFeelService
	-- (server: dodge i-frames, combo damage, enemy shove) + CombatFeel.client (roll, hit-stop, camera punch, sparks).
	COMBAT_FEEL = {
		-- Dodge roll: the sprint button twice fast (Shift Shift on PC, L3 L3 on a controller, 🏃 🏃 on phones).
		-- Same speed always; food + water (their average) stretch the roll: DodgeTime * MinScale (almost empty) up to
		-- DodgeTime * MaxScale (full). Both empty = no roll (brother A 2026-12-12).
		DodgeSpeed = 42, -- studs/s along the ground during the roll
		DodgeTime = 0.32, -- seconds the roll moves you (before the food/water scale)
		DodgeMinScale = 0.4,
		DodgeMaxScale = 1.25,
		DodgeIFrames = 0.35, -- seconds the server ignores hits on you (attribute "Dodging")
		DodgeSlack = 0.08, -- extra server seconds for the time the request takes to arrive
		DodgeCooldown = 1.2, -- seconds between rolls (the ring on the phone button)
		-- Combo: per weapon kind, see COMBOS (hits, window, finisher damage and shove).
		ComboSlack = 0.2, -- server: extra seconds for lag between hits
		ComboSameHit = 0.15, -- server: hits closer than this are the same swing (it hit two things)
		-- Impact (on the hitter's screen).
		HitStop = 0.06, -- seconds the swing pose freezes when it lands
		FinisherHitStop = 0.11,
		Punch = 0.35, -- camera kick (ActionAnims.Kick) on a landed hit
		FinisherPunch = 0.8,
		-- Enemy shove (server): studs a mutant / dog slides away from you (finisher: COMBOS FinisherShove). Bosses: none.
		Shove = 1.4,
		-- Getting hit.
		HurtMin = 2, -- health lost at once that counts as a hit (not hunger ticks)
		HurtPunch = 0.6,
		HurtKnockSpeed = 26, -- studs/s backward, for HurtKnockTime (only when PLAYER_KNOCKBACK is on)
		HurtKnockTime = 0.12,
	},
	-- Getting hurt never moves you (brother A 2026-12-14: "Just make the person die. Like, take damage instead of moving
	-- the character."). Off: boss/enemy/hazard hits, the waterspout toss and boat crashes only take health; hit sounds,
	-- red flash and camera jolt stay. true brings back every push (boss "Push" cues, hurt shove, toss, crash throw).
	PLAYER_KNOCKBACK = false,
	GEAR_FLINCH_ANIM = "101256906989364", -- plays when you lose health to a hit
	GEAR_SWING_COOLDOWN = 0.4, -- client: seconds between swing animations
	GEAR_SHOW_AFTER_SWING = 2.5, -- seconds the weapon stays in your hand after a V swing with another tool out

	-- Sprint (A-AI 2026-12-09): hold Shift (phones: the Run button) to run faster; running makes you thirsty about
	-- 3x and hungry 2x as fast, so you drink and eat more. Too thirsty (below MinThirst) = no running. Server decides.
	SPRINT = {
		Enabled = true,
		Speed = 24, -- WalkSpeed while running (walking = StarterPlayer.CharacterWalkSpeed, 16)
		ThirstMult = 2, -- was 3 (2026-12-11 thirst fix)
		HungerMult = 2,
		MinThirst = 10,
		MovingSpeed = 8, -- studs/s: drain only counts while you are actually moving
		FovKick = 6, -- camera widens a little while running (client)
	},
	-- Ledge hop (Vault.client, A-AI 2026-12-09): press jump right at a low wall or rail to hop over it, or onto a
	-- low ledge that's too deep to hop. Only walls between MinHeight and MaxHeight over your feet, with room above.
	-- A part with attribute NoVault = true is never hopped.
	VAULT = {
		Enabled = true,
		Reach = 3.5, -- studs in front of your body the wall must be
		MinHeight = 1.6, -- lower than this you just step or jump
		MaxHeight = 5.5,
		MaxThick = 4, -- thinner walls are hopped over; deeper ledges are climbed onto
		MaxDrop = 30, -- don't hop over a wall with a longer fall behind it
		Time = 0.45, -- seconds in the air (climb a bit longer)
		ClimbTime = 0.55,
		Cooldown = 0.5,
		AnimId = "80234713015652", -- Studio AI generate_animation, in place: "springs up, left hand down, swings both legs over"
		Hint = true,
	},
	BOSS_DRIFT_SECONDS = 6, -- the landmark drifts in around the raft before the intro cutscene
	BOSS_TELEGRAPH_SECONDS = 1.8, -- red warning before every attack lands
	BOSS_ATTACK_GAP = 2.5, -- seconds of quiet between attacks
	BOSS_HIT_RANGE = 13, -- studs from a player to an open weak spot to hit it
	BOSS_HIT_COOLDOWN = 0.5, -- seconds between a player's hits (same as mimics)
	BOSS_HIT_DAMAGE = 15, -- damage per hit on a weak spot
	BOSS_WEAK_SPOT_SCALE = 1.5, -- thicker, easier-to-hit weak spots on bosses
	-- "6 7" easter egg (brother A 2026-12-11: "add the 67"; docs/research/study-look-ui-vibes.md #9): when a hit lands, the
	-- Scoreboard's numbers spin and sometimes stop on 6 - 7. A meme: set Chance = 0 to turn it off.
	BOSS_SIX_SEVEN = { Chance = 0.2, SpinSeconds = 0.6, HoldSeconds = 2.5 },
	BOSS_LEASH = 150, -- studs from the raft core: farther players don't count as fighting
	BOSS_RETRY_SECONDS = 45, -- after a lost fight the boss comes back this long later
	BOSS_WAKE_HEALTH = 0.5, -- share of max health players respawn with after a lost fight
	BOSS_SINK_SECONDS = 5, -- the landmark sinks this long after the fight
	BOSS_RAID_SAFE = true, -- raids skip a raft with attribute BossFight (story.md: no Blood Tide during a boss)

	-- Act I boss: The Scoreboard (story.md §4). 3 fuse boxes (map.md §8); HP per fuse box = per player x players.
	BOSS1_NAME = "The Scoreboard",
	BOSS1_DIFFICULTY = 2, -- 1-3 stars, shown small in the top-right corner near the boss
	BOSS1_FUSE_HP_PER_PLAYER = 90, -- 6 hits each player in the fight
	BOSS1_PATTERN = { "Sweep", "Slam", "Sweep", "Slam", "Halftime", "Slam" }, -- repeats until it ends
	BOSS1_SWEEP_TRACK_SECONDS = 2, -- the red circle follows its target this long, then stops
	BOSS1_SWEEP_RADIUS = 6, -- studs, beam hit circle
	BOSS1_SWEEP_DAMAGE = 25,
	BOSS1_SLAM_WIDTH = 10, -- studs, width of the red strip under the arm (raft pieces are 12 wide)
	BOSS1_SLAM_DAMAGE = 35, -- to players in the strip
	BOSS1_SLAM_PIECE_DAMAGE = 40, -- to each raft piece in the strip, only if BOSS_HITS_RAFT
	-- Bosses don't raid (brother A 2026-12-11: "bosses dont raid, learn from games of who raids and who doesnt, and
	-- what attacks base and what doesnt"). In the hits a boss is fought at its own place and fights the players
	-- (99 Nights' Cultist King at its altar, 100 Days at Sea's bosses on their islands, Dead Rails' bosses at
	-- landmarks); only raiders on set nights go for the base. So a boss's slam hurts players, not your floors, and
	-- the mimics it calls at half-time go for players only. true = the old way (boss breaks raft pieces).
	BOSS_HITS_RAFT = false,
	BOSS1_STUCK_SECONDS = 4, -- the arm stays in the deck with its fuse box open this long
	BOSS1_HALFTIME_ADDS = 2, -- mimics called out of the water (+1 with 3 or more players)
	BOSS1_REWARD = { Plank = 20, Scrap = 15, Plastic = 10, Rope = 6 }, -- the Act I big crate, to every crew member there
	BOSS1_LOG = "Act I: the Scoreboard went dark.",

	-- Bosses by id (BossService; brother A 2026-12-11: "giant lizard 100", "mutated with human", "and crab"; story.md
	-- "Day 100 boss"). Each landmark template (tag Landmark) has attribute BossId; the fight looks up its boss here.
	-- Iggy Rex comes on day 100 and beating him wins the run; the Scoreboard became the mid-game boss (day 50).
	BOSS_DAY100 = "Iggy",
	-- Helpers join boss fights (story.md §4-up idea 4; BossService): rescued helpers on your raft help.
	-- Healer: once each new phase, everyone fighting gets full health. Thrower: ThrowDelay s after a weak spot opens he
	-- throws a ball at it (ThrowShare x one hit's damage). Lines show over the boss bar (BossHitArrow.client).
	-- Call a boss yourself (story.md §4-up ideas 1 + 5; ExploreService + BossService.Call): ring the church bell
	-- BellRings times within BellWindow seconds = the Scoreboard; the water tower siren = Iggy Rex. A beaten boss comes
	-- back as a rematch with one more star (max 3). Per star: Health x, attack Gap x (smaller = faster), Loot x.
	BOSS_CALL = {
		BellRings = 3,
		BellWindow = 12,
		Stars = {
			{ Health = 1, Gap = 1, Loot = 1 },
			{ Health = 1.4, Gap = 0.85, Loot = 1.6 },
			{ Health = 1.8, Gap = 0.7, Loot = 2.4 },
		},
	},
	BOSS_HELPERS = { Healer = "Nurse June", HealLine = "Hold still, sweetie! All better!", Thrower = "Coach Dale",
		ThrowLine = "Hustle! Right in the weak spot!", ThrowDelay = 1.2, ThrowSeconds = 0.7, ThrowShare = 1 },
	BOSS_MIDGAME = { Id = "Boss1", Day = 50, Delay = 25 }, -- comes this many seconds after that day's dawn
	BOSSES = {
		Boss1 = {
			Name = "The Scoreboard", Act = 1, Difficulty = 3, HpPerPlayer = 1600, Voice = "Shellback", Win = "BossWin1",
			-- one pattern per phase (phase = fuse boxes broken + 1, story.md §4-up idea 2); every Slam opens a fuse box.
			-- Phase 2 calls its little helpers more, phase 3 turns red and attacks faster (BossService.setPhase).
			Patterns = {
				{ "Sweep", "Slam", "Sweep", "Slam", "Halftime", "Slam" },
				{ "Halftime", "Sweep", "Slam", "Wave", "Halftime", "Slam" }, -- Wave: new in phase 2 (BOSS1_WAVE)
				{ "Slam", "Wave", "Sweep", "Halftime", "Slam", "Wave", "Sweep", "Slam" },
			},
			Reward = { Plank = 20, Scrap = 15, Plastic = 10, Rope = 6 },
			Log = "The Scoreboard went dark.",
		},
		Iggy = {
			Name = "Iggy Rex", Act = 1, Difficulty = 4, HpPerPlayer = 2100, Voice = "Iggy", Win = "BossWinIggy",
			Body = "Iggy", -- the Model inside the landmark that BossService moves (perch -> fight spot -> chin on the raft)
			-- one pattern per phase (phase = throat flaps broken + 1); every Tail Sweep ends with the throat open
			Patterns = {
				{ "TailSweep", "ClawSnap", "TongueGrab", "ClawSnap" },
				{ "TailSweep", "TowerShake", "TongueGrab", "ClawSnap" },
				{ "TailSweep", "ClawSnap", "TowerShake", "TongueGrab" },
			},
			Reward = { Plank = 30, Scrap = 20, Plastic = 15, Rope = 10 },
			Log = "Day 100: Iggy Rex turned back into Rex, the Deepwell pipe man.",
		},
	},
	-- Iggy Rex's attacks (BossService). Studs and seconds; every attack shows red for BOSS_TELEGRAPH_SECONDS first.
	IGGY = {
		TailWidth = 8.5, TailSeconds = 0.5, TailDamage = 32,
		JumpClear = 4.3, -- a player's root this high over the deck top is jumping: the tail passes under
		ChinGap = 3, ChinHeight = 3.5, -- the throat lands this far past the raft edge and this high over the deck
		PuffSeconds = 4.5, -- the throat flap glows (the weak spot) this long after a Tail Sweep
		WeakSpotsPerWindow = 2, -- expose two remaining throat flaps together
		ClawLength = 30, ClawWidth = 12, ClawDamage = 30,
		TongueTrack = 2, TongueRadius = 5, TongueHold = 3.5, TongueHits = 3, TongueDamage = 10,
		ShakeDrops = 4, ShakeRadius = 5, ShakeDamage = 15, ShakeIguanas = 2,
		AngrySpeed = 0.7, -- (not used since 2026-12-11: every boss speeds up per phase, BOSS_LIFE.PhaseSpeed)
		ShrinkSeconds = 2.5, -- beaten: he shrinks back down (the win cutscene shows it)
	},
	-- The Scoreboard's sea slam (BossService "Wave", phases 2-3): a red circle fills in the middle of the deck, then a
	-- water ring spreads out to Radius over Seconds. Jump (or roll) when it reaches you; Width = how thick the ring is.
	BOSS1_WAVE = { TellSize = 12, Radius = 50, Seconds = 1.3, Width = 5, Damage = 16 },
	-- Alive boss fights (brother A 2026-12-11: "boss fights and all fights are boring", "I don't want static fighting").
	-- One set of rules for every boss (server BossKit.luau; clients BossLife, BossSwing, NightHunter):
	--   MinTell: no red warning is ever shorter than this (young kids). Every warning fills up from the middle.
	--   Phases: health shares where a boss roars (RoarSeconds, no attacks), then attacks with gaps x PhaseSpeed[stage].
	--   Combo: Hits hits in a row (each within Window s of the last) = a big stagger: no attack for StaggerSeconds and
	--     the weak spot stays open ExtraOpen s longer (once per open weak spot).
	--   TauntChance: between attacks, the chance of a short show-off (TauntSeconds: claps, hat, fist, wobble).
	--   A player with attribute Dodging = true (the dodge roll) is never hurt by a boss.
	--   Poses: Big Sal / the saucer moods (BossLife.client), same keys as BOSS_SWING.Keys.
	BOSS_LIFE = {
		MinTell = 0.8,
		Phases = { 0.66, 0.33 },
		RoarSeconds = 1.8,
		PhaseSpeed = { 1, 0.85, 0.7 },
		Combo = { Hits = 10, Window = 3.0, StaggerSeconds = 1.1, ExtraOpen = 1.2 },
		TauntChance = 0.6,
		TauntSeconds = 1.6,
		FlashSeconds = 0.12,
		SoundRange = 220, -- studs from the camera: tell / impact / roar sounds
		Range = 300, -- studs from the camera: Sal / saucer poses (LiteMode: half)
		WaveSegments = 28, -- pieces in a water ring (client only)
		Poses = {
			Sal = {
				Taunt = { -- fist up and stomp (with his Notice animation)
					{ t = 0, Up = 0, Pitch = 0, Roll = 0 },
					{ t = 0.25, Up = 0.6, Pitch = -4, Roll = 0 },
					{ t = 0.5, Up = -0.3, Pitch = 2, Roll = 0, Shake = 1.5 },
					{ t = 0.8, Up = 0.6, Pitch = -4, Roll = 0 },
					{ t = 1.1, Up = -0.3, Pitch = 2, Roll = 0, Shake = 1.5 },
					{ t = 1.6, Up = 0, Pitch = 0, Roll = 0 },
				},
				Brow = { -- wipes his brow (the arm: BossLife.client), sways, tired
					{ t = 0, Up = 0, Pitch = 0, Roll = 0 },
					{ t = 0.5, Up = -0.3, Pitch = 4, Roll = 4 },
					{ t = 1.1, Up = -0.3, Pitch = 4, Roll = -4 },
					{ t = 1.6, Up = 0, Pitch = 0, Roll = 0 },
				},
				Windup = { -- the stomp: up on his toes, then crashes down
					{ t = 0, Up = 0, Pitch = 0, Roll = 0 },
					{ t = 1.2, Up = 2.2, Pitch = -6, Roll = 0, Shake = 0.6 },
					{ t = 1.4, Up = -0.8, Pitch = 4, Roll = 0, Shake = 3 },
					{ t = 2, Up = 0, Pitch = 0, Roll = 0 },
				},
				Roar = {
					{ t = 0, Up = 0, Pitch = 0, Shake = 0 },
					{ t = 0.4, Up = 1, Pitch = -10, Shake = 2.5 },
					{ t = 1.4, Up = 1, Pitch = -8, Shake = 2.5 },
					{ t = 1.8, Up = 0, Pitch = 0, Shake = 0 },
				},
				Stagger = {
					{ t = 0, Up = 0, Pitch = 0, Roll = 0 },
					{ t = 0.2, Up = -0.6, Pitch = 12, Roll = 10, Shake = 2 },
					{ t = 1, Up = -0.8, Pitch = 10, Roll = -10, Shake = 1 },
					{ t = 2.2, Up = 0, Pitch = 0, Roll = 0 },
				},
				Hit = { { t = 0, Up = 0, Pitch = 0 }, { t = 0.1, Up = -0.2, Pitch = 7, Shake = 1 }, { t = 0.45, Up = 0, Pitch = 0 } },
			},
			Saucer = {
				Taunt = { -- wobbles like it's laughing, lights blink
					{ t = 0, Up = 0, Pitch = 0, Roll = 0 },
					{ t = 0.25, Up = 1, Pitch = 10, Roll = 0 },
					{ t = 0.5, Up = 0, Pitch = -10, Roll = 0 },
					{ t = 0.75, Up = 1, Pitch = 0, Roll = 12 },
					{ t = 1, Up = 0, Pitch = 0, Roll = -12 },
					{ t = 1.6, Up = 0, Pitch = 0, Roll = 0 },
				},
				Roar = { -- shakes hard, lights flash
					{ t = 0, Up = 0, Pitch = 0, Shake = 0 },
					{ t = 0.4, Up = 3, Pitch = 0, Shake = 4 },
					{ t = 1.4, Up = 3, Pitch = 0, Shake = 4 },
					{ t = 1.8, Up = 0, Pitch = 0, Shake = 0 },
				},
				Stagger = { -- knocked crooked
					{ t = 0, Up = 0, Pitch = 0, Roll = 0 },
					{ t = 0.2, Up = -2, Pitch = 18, Roll = 14, Shake = 3 },
					{ t = 1.6, Up = -2.5, Pitch = 14, Roll = -10, Shake = 2 },
					{ t = 2.2, Up = 0, Pitch = 0, Roll = 0 },
				},
				Hit = { { t = 0, Up = 0, Roll = 0 }, { t = 0.1, Up = 0.6, Roll = 9, Shake = 2 }, { t = 0.45, Up = 0, Roll = 0 } },
			},
		},
	},

	-- Look pass (Look.client.luau, docs/art-style.md). Client display only: the client blends these keys by
	-- Lighting.ClockTime (DayCycleService: day 06->18, night 18->30) into Lighting, Atmosphere, Bloom, SunRays and a
	-- ColorCorrection named "LookGrade". Keys must be sorted by Time (0..24); it wraps around midnight.
	-- Fields: Ambient, Outdoor (OutdoorAmbient), Bright (Brightness), Shift (ColorShift_Top), Exposure
	-- (ExposureCompensation), Air (Atmosphere.Color), Decay (Atmosphere.Decay), Density, Haze, Glare, Tint, Sat, Contrast.
	-- Night lifted 2026-12-10 (brother A: "make night less dark"): brighter moonlit ambient, higher exposure, thinner air.
	-- And again 2026-12-10 (brother A: "night a bit more clear rather than complete black, better night sky"): thin haze
	-- so the stars and moon show through, a moonlit blue sea and horizon instead of black.
	-- Darker again 2026-12-12 (brother A: "Yes, darker nights"): night ambient 70,78,124 / outdoor 100,110,165 /
	-- bright 1.2 / exposure 0.42 -> 40,46,82 / 56,64,108 / 0.7 / 0.08. Moonlit dark blue, never black (phones still
	-- see the deck); fires, torches and lamps stand out much more. No vignette, no new effects (no FPS cost).
	-- Darker again 2026-12-12 (brother A: "night is the problem just needs darker to feel like night / scary"; day stays):
	-- 26,30,60 / 36,42,80 / 0.45 / -0.22, greyer colour, more contrast; thin haze kept so moon and stars still show.
	-- Brighter again 2026-12-14 (boss on a phone: "nights are way too dark cant see most cutscenes at night"): cool moonlight
	-- 72,84,128 / 96,110,160 / 1.0 / +0.05, thinner air (0.24), softer contrast (0.12), bigger moon: still blue, not day.
	-- Scary again 2026-12-14 (boss: "it just needs the scary night feel"): near stays lit (ambient -10%: 65,76,115 /
	-- 86,99,144), but the distance closes in: blue-black air 14,20,36 / decay 6,10,20, density 0.24 -> 0.38, haze 0.3 -> 0.45,
	-- contrast 0.12 -> 0.22, cold blue-green grade (tint 185,205,230, sat -0.15). Moon stays big and bright.
	LOOK_KEYS = {
		{ Time = 0, Ambient = Color3.fromRGB(65, 76, 115), Outdoor = Color3.fromRGB(86, 99, 144), Bright = 1.0, Shift = Color3.fromRGB(140, 160, 230), Exposure = 0.05, Air = Color3.fromRGB(14, 20, 36), Decay = Color3.fromRGB(6, 10, 20), Density = 0.38, Haze = 0.45, Glare = 0, Tint = Color3.fromRGB(185, 205, 230), Sat = -0.15, Contrast = 0.22 },
		{ Time = 5.4, Ambient = Color3.fromRGB(65, 76, 115), Outdoor = Color3.fromRGB(86, 99, 144), Bright = 1.0, Shift = Color3.fromRGB(140, 160, 230), Exposure = 0.05, Air = Color3.fromRGB(14, 20, 36), Decay = Color3.fromRGB(6, 10, 20), Density = 0.38, Haze = 0.45, Glare = 0, Tint = Color3.fromRGB(185, 205, 230), Sat = -0.15, Contrast = 0.22 },
		{ Time = 6.4, Ambient = Color3.fromRGB(150, 110, 120), Outdoor = Color3.fromRGB(190, 140, 140), Bright = 2.2, Shift = Color3.fromRGB(255, 150, 110), Exposure = 0.2, Air = Color3.fromRGB(255, 170, 140), Decay = Color3.fromRGB(194, 91, 170), Density = 0.3, Haze = 1.6, Glare = 0.6, Tint = Color3.fromRGB(255, 232, 222), Sat = 0.14, Contrast = 0.1 },
		{ Time = 8, Ambient = Color3.fromRGB(118, 112, 104), Outdoor = Color3.fromRGB(164, 156, 140), Bright = 3.2, Shift = Color3.fromRGB(255, 222, 168), Exposure = 0.03, Air = Color3.fromRGB(206, 230, 250), Decay = Color3.fromRGB(170, 212, 245), Density = 0.27, Haze = 0.7, Glare = 0.45, Tint = Color3.fromRGB(255, 244, 226), Sat = 0.18, Contrast = 0.16 }, -- warm golden sun, clear air (brother A 2026-12-11 "sunny bay should feel sunny in day"; was cool grey ambient 92,100,116, exposure -0.05, haze 1.2, sat 0.12: "sunny but grounded" 2026-12-10)
		{ Time = 16, Ambient = Color3.fromRGB(118, 112, 104), Outdoor = Color3.fromRGB(164, 156, 140), Bright = 3.2, Shift = Color3.fromRGB(255, 222, 168), Exposure = 0.03, Air = Color3.fromRGB(206, 230, 250), Decay = Color3.fromRGB(170, 212, 245), Density = 0.27, Haze = 0.7, Glare = 0.45, Tint = Color3.fromRGB(255, 244, 226), Sat = 0.18, Contrast = 0.16 }, -- warm golden sun, clear air (brother A 2026-12-11 "sunny bay should feel sunny in day"; was cool grey ambient 92,100,116, exposure -0.05, haze 1.2, sat 0.12: "sunny but grounded" 2026-12-10)
		{ Time = 17.5, Ambient = Color3.fromRGB(170, 110, 100), Outdoor = Color3.fromRGB(200, 130, 110), Bright = 2.1, Shift = Color3.fromRGB(255, 170, 120), Exposure = 0.2, Air = Color3.fromRGB(255, 138, 91), Decay = Color3.fromRGB(194, 91, 170), Density = 0.34, Haze = 2.2, Glare = 1.6, Tint = Color3.fromRGB(255, 226, 210), Sat = 0.16, Contrast = 0.12 },
		{ Time = 18.6, Ambient = Color3.fromRGB(110, 80, 120), Outdoor = Color3.fromRGB(130, 100, 150), Bright = 1.6, Shift = Color3.fromRGB(200, 110, 170), Exposure = 0.35, Air = Color3.fromRGB(150, 80, 140), Decay = Color3.fromRGB(70, 50, 110), Density = 0.32, Haze = 1.8, Glare = 0.4, Tint = Color3.fromRGB(235, 215, 245), Sat = 0.1, Contrast = 0.12 },
		{ Time = 19.6, Ambient = Color3.fromRGB(65, 76, 115), Outdoor = Color3.fromRGB(86, 99, 144), Bright = 1.0, Shift = Color3.fromRGB(140, 160, 230), Exposure = 0.05, Air = Color3.fromRGB(14, 20, 36), Decay = Color3.fromRGB(6, 10, 20), Density = 0.38, Haze = 0.45, Glare = 0, Tint = Color3.fromRGB(185, 205, 230), Sat = -0.15, Contrast = 0.22 },
	},
	-- Sky (Look.client; brother A 2026-12-10 "better night sky, stars, clouds"): more stars, a bigger moon, and real
	-- Terrain clouds that drift; cloud colour follows the time (white by day, pink at dusk, moonlit blue at night).
	LOOK_SKY = { Stars = 5000, MoonSize = 20, SunSize = 20, CloudCover = 0.45, CloudDensity = 0.45,
		CloudDay = Color3.fromRGB(255, 255, 255), CloudDusk = Color3.fromRGB(255, 196, 200), CloudNight = Color3.fromRGB(120, 132, 190),
		NightWater = Color3.fromRGB(18, 54, 96) }, -- the sea at night: a dark navy, far edge melts into the dark air (was 26,72,124 until 2026-12-14 scary pass)
	-- Mist around pick-ups (shared/Mist.luau; brother A 2026-12-10: sparkles only on rare things, a mist on the rest).
	MIST = { Texture = "rbxasset://textures/particles/smoke_main.dds", Glow = 0.5, Size = { 1.4, 3.2 }, Alpha = 0.72,
		Life = { 2.5, 4 }, Rise = { 0.3, 0.8 }, Rate = 2 },
	LOOK_BLOOM = { Intensity = 0.35, Size = 24, Threshold = 1.8 }, -- glints and lanterns glow, the rest does not (0.8 / 1.2 looked "cartoony pop", 2026-12-09)
	LOOK_FAR_BLUR = { FarIntensity = 0.25, FocusDistance = 120, InFocusRadius = 140 }, -- soft blur far away: hides the edge of what is loaded (brother A)
	LOOK_SUNRAYS = { Intensity = 0.07, Spread = 0.6 }, -- 2026-12-11 "feel sunny": was 0.04
	LOOK_EVENT_HOLD = 5, -- seconds after a Fog/Storm event ends before the look takes the atmosphere back (RandomEvent tweens it)
	-- Real Terrain water (waves) in a band around the raft lane, drawn by each client (local, no server cost). The
	-- old part sea from WaterLevel.client then sits LOOK_PART_SEA_DROP studs lower, painted as deep water.
	LOOK_TERRAIN_WATER = true,
	-- Underwater look (Underwater.client; brother A 2026-12-10 "too dark inside, improve underwater look, learn from
	-- popular underwater games"): a teal tint, a lift at night so you can still see, light shafts and drifting specks.
	UNDERWATER = {
		Tint = Color3.fromRGB(174, 228, 248), -- clear tropical coral lagoon turquoise-sapphire
		Saturation = 0.08,
		Contrast = 0.14,
		DayBrightness = 0.04,
		NightBrightness = 0.24, -- twilight bioluminescence & moonlight visibility
		NightTint = Color3.fromRGB(132, 198, 232),
		Shafts = 12, -- dramatic sunlit underwater god-rays
		Blur = 0.8, -- crisp visibility of distant Atlantis domes, rock arches & reefs
		WaterTransparency = 0.64, NightWaterTransparency = 0.44, -- vivid sunlit clarity below surface
		AirDensityK = 0.48, -- distant underwater cliffs & submerged skyline read cleanly
		Ripple = 0.025, RippleHz = 0.55,
	},
	LOOK_WATER_X = { -600, 3200 }, -- X range of the terrain water (rafts sit at X = slot * RAFT_SLOT_SPACING)
	LOOK_WATER_HALF_Z = 700, -- studs each side of the lane (z = 0)
	LOOK_WATER_DEPTH = 40, -- studs of water under the surface: deep enough for the drowned town to dive into (brother A 2026-12-09 "a lot more drowned", was 12)
	LOOK_PART_SEA_DROP = 12,
	-- Detailed raft wood (brother A 2026-12-09: "bit darker detailed wood"): a Studio AI MaterialVariant that Rojo
	-- puts in MaterialService (default.project.json; scripts can't make one at runtime). The ids below are only a
	-- record of it. Every WoodPlanks part on the raft and its stations uses it.
	-- Part colours tint it (white = the texture's own colours), so wood colours below are light tints.
	-- 2026-12-09 (brother A: "change wood, it looks so bad compared to other games"): new Studio AI texture
	-- "DeckGold1": golden cartoon boards with dark seams and nails, 6 studs a tile. Then brother A picked option 4 ("use the
	-- 4th wood option"): DeckGold3, ids below.
	-- The game's colour grade (LookGrade: +saturation, +contrast) makes it glow orange at full white, so pieces use
	-- a mid tint (RaftService COLORS) that lands on warm brown boards.
	LOOK_WOOD_VARIANT = {
		Name = "RaftPlanks",
		ColorMap = "rbxassetid://136065948925381",
		NormalMap = "rbxassetid://92094415611630",
		RoughnessMap = "rbxassetid://105196479096908",
		MetalnessMap = "rbxassetid://109870013040642",
		StudsPerTile = 6,
	},
	-- Warm sunlit honey-tan boardwalk plank decking & glowing Safe-Zone Perimeter Ring (RaftDeck / RaftTrim / RaftLook).
	RAFT_DECK_LOOK = {
		HoneyBase = Color3.fromRGB(186, 144, 98), -- sunlit honey-tan weathered boardwalk planks
		WarmthJitter = 7, -- max +/-7 subtle RGB plank tone variation (Develuper RandomizedLook) so boards look handcrafted
		SeamGroove = Color3.fromRGB(58, 38, 22), -- dark-brown recessed seam grooves between planks
		RimCurb = Color3.fromRGB(108, 72, 42), -- darker weathered timber perimeter rim curb on outer edges
		SteelGrate = Color3.fromRGB(78, 86, 98), -- riveted coastal steel/dark timber grating for Reinforced & 2nd deck
		HazardYellow = Color3.fromRGB(242, 196, 44),
		HazardBlack = Color3.fromRGB(28, 30, 34),
	},
	SAFE_ZONE_RING = {
		Enabled = true,
		Segments = 32,
		Padding = 10, -- studs beyond raft outer bounding radius
		FloatOffset = 0.35, -- studs above water surface
		CalmColor = Color3.fromRGB(255, 198, 76), -- warm amber/gold glow in calm weather
		AlertColor = Color3.fromRGB(255, 58, 52), -- pulsing crimson during raids / boss proximity
		OfflineColor = Color3.fromRGB(145, 108, 62), -- dimmed amber if Marina Generator is offline
		BossAlertRange = 135, -- studs: shifts ring to pulsing crimson when a boss is nearby
	},
	-- Raft floats (B-AI 2026-12-10, tasks.md "Look like 100 Days at Sea" part 1; RaftFloats.client): plastic drums
	-- under every open raft edge, peeking out past the deck so the raft reads as "floats on barrels". Looks only.
	RAFT_FLOATS = {
		PerEdge = 2, -- drums under each open side of a floor piece
		Radius = 1.15, -- studs
		Length = 3.4, -- studs, lying along the edge
		Out = 0.6, -- studs the drum's middle sits past the deck edge (so the side view shows it)
		Drop = 1.25, -- studs from the deck top down to the drum's middle (half in the water at sea level)
		Colors = { Color3.fromRGB(40, 110, 190), Color3.fromRGB(210, 70, 50), Color3.fromRGB(40, 110, 190), Color3.fromRGB(235, 180, 40) },
		Band = Color3.fromRGB(30, 34, 40), -- the dark rim at each drum end
	},
	LOOK_WATER_COLOR = Color3.fromRGB(10, 70, 132), -- 2026-12-10 brother A "water seems too light blue outside": deeper; was 12, 86, 160 -- -- deeper, less neon (2026-12-09 "too cartoony pop"); was 6, 88, 196 -- bright ocean blue with sun glints (brother A, 2026-12-09: "like 100 Days at Sea"; art-style.md)
	LOOK_DEEP_COLOR = Color3.fromRGB(22, 104, 176), -- was 20, 120, 210 -- matched to the clearer terrain water so no hard line shows at the horizon (2026-12-09)
	-- was 14, 96, 200; -- far water (the part sea): the same bright blue a little deeper, never navy
	LOOK_WATER_WAVE_SPEED = 8.5, -- 2026-12-16 rolling coastal swells that visibly move & catch sunlight/shadows
	LOOK_WATER_TRANSPARENCY = 0.3, -- 2026-12-11 brother A "make the actual entire water a bit less glassy see through": was 0.42 -- 2026-12-10: was 0.55 (the sand floor glowed through: too light) -- -- a bit see-through: the sand floor and sea life show (brother A 2026-12-09)
	LOOK_SEABED_THICK = 12, -- studs of sand under the terrain water. 2026-12-13 boss phone test ("keep falling"): was 4 (one voxel), a hard dive could slip through it into the void
	-- The sea floor is the drowned town (brother A 2026-12-09: "instead of sand underwater should be city floor, roads,
	-- sidewalks, everything"). SeaService lays a street grid in terrain over the open sea: Asphalt roads every Block
	-- studs (both ways), Concrete sidewalks along them, and the blocks between are yards (Ground) or parking lots
	-- (Pavement). SeaFloorView.client adds the paint (yellow lines, crosswalks), curbs and street things near you.
	-- A sea floor that is not flat (TerrainShapeService; A-AI 2026-12-13, boss "map not be like flat"). Round every
	-- place of each raft's town: a sandy shoal Shallow studs under the surface (you can wade in it) out to ShoalRing
	-- past the place's edge, a slope down to the deep floor SlopeMin..SlopeMax studs long (a drop-off where the noise
	-- passes DropOffAt), then a rolling floor (+-Relief studs, ReliefScale studs per bump) over ReliefRing studs, never
	-- shallower than MinDeep. Nothing changes within StartClear of a raft start spot (rafts, their air vents, deep water).
	TERRAIN_SHAPE = {
		Enabled = true,
		Shallow = 6, ShoalRing = 12, SlopeMin = 18, SlopeMax = 70, DropOffAt = 0.25,
		Relief = 10, ReliefScale = 70, ReliefRing = 120, MinDeep = 14,
		MinPlaceRadius = 40, MaxPlaceRadius = 160, StartClear = 115,
		UnderPlace = 2, -- the sand stays this far under the lowest part of a place (sunk rooms, loot spots stay open)
		Skip = { DeepwellRig = true }, -- the rig stands in deep water (Deeplings come up from there)
	},
	SEA_CITY = {
		Enabled = true,
		Block = 144, -- studs from one road's middle to the next (multiple of 4: terrain voxels)
		Road = 24, -- road width
		Walk = 8, -- sidewalk width each side
		LotShare = 0.35, -- share of blocks that are parking lots instead of yards
		ViewRadius = 360, -- studs round your raft the client paints lines and puts street things (wide non-crowded spread)
		PartBudget = 4500, -- max client seafloor decorative/prop parts on desktop (zero lag)
		MobileShare = 0.55, -- LiteMode / mobile scale for part budget, ViewRadius, and prop density
		AmbientCount = 220, -- 10x underwater ecosystem clusters across ViewRadius (desktop)
		LiteAmbientCount = 90, -- mobile / LiteMode ecosystem cluster count
		AnimStep = 0.12, -- seconds between ambient sea-life animation ticks (desktop)
		MobileAnimStep = 0.25, -- mobile / LiteMode animation step
		AnimReach = 175, -- studs from camera where ambient sea life animates (desktop)
		LiteAnimReach = 85, -- mobile / LiteMode animation cull radius
	},
	-- Studio AI meshes for sea-floor things (SeaFloorView.client); "" = built from parts. Size = studs.
	SEA_PROP_MESHES = {
		Car = { Mesh = "", Texture = "", Size = Vector3.new(6, 5, 12) },
		Bus = { Mesh = "", Texture = "", Size = Vector3.new(8, 9, 30) },
		Cart = { Mesh = "", Texture = "", Size = Vector3.new(2.6, 3.6, 3.6) },
		Boat = { Mesh = "", Texture = "", Size = Vector3.new(7, 5, 16) },
	} :: { [string]: { Mesh: string, Texture: string, Size: Vector3 } },
	-- Wave size and glints by the player's graphics quality (Look.client.luau; brother A 2026-12-09: "water movement
	-- less, better graphics depending on how high graphics in settings are"). Levels 1..10; Automatic = mid.
	LOOK_QUALITY_LOW = 3, -- this level and under = low
	LOOK_QUALITY_HIGH = 8, -- this level and over = high
	LOOK_QUALITY = {
		-- Rolling unlevel coastal swells catching sunlight & shadows (2026-12-16: lifted from flat 0.12/0.15)
		{ Shadows = false, LeafShadows = false, ShadowSoftness = 0.45, Bloom = false, FarBlur = false, WaveSize = 0.28, Reflectance = 0.12 }, -- low (phones)
		{ Shadows = true, LeafShadows = false, ShadowSoftness = 0.25, Bloom = true, FarBlur = true, WaveSize = 0.36, Reflectance = 0.16 }, -- mid
		{ Shadows = true, LeafShadows = true, ShadowSoftness = 0.15, Bloom = true, FarBlur = true, WaveSize = 0.44, Reflectance = 0.20 }, -- high
	},
	-- Cutscenes: thicker far haze + blur so the camera never sees where the world ends (brother A 2026-12-09).
	LOOK_CUTSCENE_DENSITY = 0.08, -- added to Atmosphere.Density
	-- Night cutscene boost (Look.client, 2026-12-14 "cant see most cutscenes at night"): while a cutscene plays at night
	-- (or its set holds a night hour), lift ambient + exposure and hang one soft moon light near the shot's focus.
	-- Look.client re-sets Lighting every tick, so the old look comes back by itself when the cutscene ends or is skipped.
	CUTSCENE_NIGHT_BOOST = { Ambient = Color3.fromRGB(40, 44, 60), Outdoor = Color3.fromRGB(50, 56, 76), Exposure = 0.35, Brightness = 0.6,
		LightBrightness = 1.6, LightRange = 50, LightColor = Color3.fromRGB(190, 210, 255), LightUp = 10 },
	-- Night fear cues (NightMood in Look.client, 2026-12-14 "scary night feel"), client only, night only:
	-- a quiet far-off sound every SoundEvery seconds (3D, Far studs away in a random direction), and a distant lightning
	-- flash on the horizon every FlashEvery seconds (brief Brightness/Exposure flicker; skipped in LiteMode).
	NIGHT_MOOD = { SoundEvery = { 25, 60 }, Far = 220, Volume = 0.35, RollOff = { 60, 400 },
		Sounds = { "rbxassetid://9117340096", "rbxassetid://9120585252", "rbxassetid://9113732046" }, -- dock creak, far splash, eerie gust (PSE, see SOUND tables)
		FlashEvery = { 60, 120 }, FlashExposure = 0.6, FlashBrightness = 1.2, FlashSeconds = 0.12, FlashTwice = 0.5 },
	LOOK_CUTSCENE_BLUR = { FarIntensity = 0.45, FocusDistance = 90, InFocusRadius = 90 },
	-- Faded paint for the drowned city (WaterLevel.client) instead of grey concrete.
	LOOK_RUIN_PAINT = {
		-- Mid-tone beach-town paint: the paler set turned white under the brighter sun (2026-12-09).
		Color3.fromRGB(226, 128, 110),
		Color3.fromRGB(88, 180, 168),
		Color3.fromRGB(232, 190, 90),
		Color3.fromRGB(110, 156, 220),
		Color3.fromRGB(214, 176, 140),
	},
	LOOK_RUIN_ROOF = Color3.fromRGB(196, 84, 64), -- red-brown broken top floors

	-- Look pass part 2 (RaftLook.client.luau), client display only: warm lanterns on the raft's outer corners that
	-- light up at night, and a little wood-chip puff when a raft piece is built.
	LOOK_LANTERN_MAX = 4, -- lanterns per raft (one per outer corner; a 1-piece raft gets one)
	LOOK_LANTERN_COLOR = Color3.fromRGB(255, 179, 71), -- #FFB347 (art-style.md)
	LOOK_LANTERN_GLASS = Color3.fromRGB(255, 128, 36), -- glowing glass; deeper orange so it stays warm under the night tint
	LOOK_LANTERN_RANGE = 16, -- studs of warm light around each lantern
	LOOK_LANTERN_BRIGHTNESS = 2.2, -- PointLight brightness at full night
	LOOK_LANTERN_ON = { 17.2, 19 }, -- ClockTime: lanterns fade in from the first to the second value
	LOOK_LANTERN_OFF = { 5, 6.8 }, -- ClockTime: lanterns fade out from the first to the second value
	LOOK_LANTERN_SHADOWS = false, -- shadows off: cheap on phones
	LOOK_BUILD_PUFF = 14, -- wood chips emitted when a piece appears (0 = off)

	-- Look pass part 3 (RaftLook.client.luau, art-style.md rule 4): nights are indigo (LOOK_KEYS night rows) and the
	-- raft core casts one big warm light so the deck stays bright while the dark is "out there". Same on/off ramp as
	-- the lanterns (LOOK_LANTERN_ON / LOOK_LANTERN_OFF). Client display only.
	LOOK_CORE_LIGHT_RANGE = 40, -- studs (Roblox max 60); covers a ~7x7 raft
	LOOK_CORE_LIGHT_BRIGHTNESS = 1, -- at full night (1.4 washed the deck out in the test)
	LOOK_CORE_LIGHT_HEIGHT = 9, -- studs above the core deck (higher = softer, wider pool)
	LOOK_CORE_LIGHT_COLOR = Color3.fromRGB(255, 190, 110), -- warm, a bit paler than the lanterns
	-- A little light at night (NightGlow.client; boss phone test 2026-12-12: "too black"). Nights stay dark; this only
	-- shows that things are there: a dim warm light round each player, small soft glows on lights and fires, pick-ups
	-- and enemy eyes, and in night cutscenes a key light plus a rim outline on the enemies so they read. Same on/off
	-- ramp as the lanterns (LOOK_LANTERN_ON / OFF). Client display only.
	NIGHT_GLOW = {
		Player = { Range = 13, Brightness = 0.75, Color = Color3.fromRGB(255, 200, 140) }, -- round every player (short, dim, warm)
		Range = 160, -- studs from the camera that things get a glow
		Max = 60, -- glows at once (phones)
		Lamp = { Size = 3.2, Alpha = 0.55 }, -- halo round a light or fire (its own colour)
		Pickup = { Size = 2.2, Alpha = 0.6, Color = Color3.fromRGB(255, 236, 170) },
		Eye = { Size = 0.9, Alpha = 0.2, Color = Color3.fromRGB(255, 70, 60) },
		Scan = 1, -- seconds between looks for new things
		-- Night cutscenes: a key light at what the shot looks at and a rim on each enemy in view.
		CutKey = { Range = 40, Brightness = 2.2, Color = Color3.fromRGB(215, 225, 255), Up = 8, Toward = 12 },
		CutRim = { Range = 30, Brightness = 2.5, Color = Color3.fromRGB(150, 210, 255), Outline = Color3.fromRGB(170, 225, 255), Fill = 0.72, Max = 8, Reach = 500 },
	},

	-- Rejoin after a disconnect (CrewService held seats, RejoinService, Rejoin.client.luau; docs/decisions.md).
	REJOIN_SEAT_SECONDS = 300, -- a crewmate who drops keeps their place in the crew (and hunger/thirst) this long
	REJOIN_CROSS_SERVER = true, -- remember the crew's server so another server can offer "Rejoin your crew?"
	REJOIN_MAP_NAME = "RejoinSeats_v1", -- MemoryStore sorted map: "u_<UserId>" -> the crew's server
	REJOIN_REQUEST_COOLDOWN = 1, -- seconds between Rejoin requests from one player
	REJOIN_RESTORE_DELAY = 0.5, -- after the rejoined character spawns, before hunger/thirst are put back
	RESUME_SECONDS = 600, -- left a run alone? come back within this many seconds: "Your raft is waiting!" (ResumeService)
	RESUME_OFFER_DELAY = 2, -- seconds on the Dock before that offer shows (the Dock loads first)

	-- Fresh run each server (SaveService, design.md §1/§4, docs/decisions.md). Every join starts at day 1; only
	-- treasures are saved (Pearls, best day, wins, Fish Index, Ship's Log, pet, tutorial done).
	RUN_WIN_DAY = 100, -- beating the Act I boss on this day = "YOU WIN! 100 DAYS"
	PEARLS_PER_DAY = 1, -- Pearls each crew member gets at every dawn, times the multiplier below
	PEARLS_MULT_EVERY_DAYS = 10, -- the dawn multiplier goes up by 1 every this many days (day 1-9 ×1, 10-19 ×2, ...)
	PEARLS_MULT_MAX = 10, -- the multiplier stops growing here
	PEARLS_WIN_BONUS = 100, -- Pearls for each crew member when the crew wins at day 100
	PEARLS_ENDING_BONUS = 500, -- Pearls for reaching the Last City (TOTAL_DAYS)
	RUN_CHOICE_SECONDS = 60, -- the captain can press KEEP GOING / BACK TO DOCK this long after a win; then it keeps going
	RUN_CHOICE_COOLDOWN = 1, -- seconds between RunChoice requests from one player

	-- Iguanas (IguanaService, story.md "Iguanas"; B-AI). Small land pests on dry roofs: by day they wander, hiss
	-- when you come close, run at you and nip for low damage. One hit (V / mobile Hit) flops them into the water.
	-- They sit on the roofs of the places below (template parts tagged IguanaSpot, else the flat roof parts of the
	-- place's Loot buildings), on any workspace part tagged IguanaSpot (drifter decks; attribute Count = how many),
	-- and now and then on an edge piece of your own raft. No loot: pests, not a farm.
	IGUANA_PLACES = { Pier = 6, Suburbs = 10, GasStation = 4, School = 8, Mall = 8, BusYard = 6, PalmettoCourts = 10, Gardens = 8 }, -- place Name -> iguanas there
	IGUANA_WAKE_RANGE = 160, -- a player this close to a place (flat studs from its centre) wakes its iguanas
	IGUANA_SLEEP_RANGE = 240, -- nobody this close for IGUANA_SLEEP_SECONDS: the place's iguanas are removed
	IGUANA_SLEEP_SECONDS = 10,
	IGUANA_RESPAWN_SECONDS = 90, -- a flopped iguana comes back after this long (if someone is still near)
	IGUANA_MAX_TOTAL = 120, -- never more iguanas than this in the server
	IGUANA_PERCH_MIN_AREA = 30, -- a roof part needs at least this top area (studs²) to hold an iguana
	IGUANA_NOTICE_RANGE = 16, -- a player this close (and level with the roof) makes it hiss
	IGUANA_HISS_SECONDS = 0.9, -- the tell: it hisses this long before it runs
	IGUANA_GIVE_UP_RANGE = 26, -- it stops chasing past this distance
	IGUANA_VERTICAL_RANGE = 6, -- players more than this above/below the roof are ignored
	IGUANA_WALK_SPEED = 2.5, -- studs/s wandering
	IGUANA_RUN_SPEED = 14, -- studs/s chasing (was 11, too easy; boss 2026-12-14 "quicker monsters"). A player walks 16: you can run away
	IGUANA_NIP_RANGE = 3.2,
	IGUANA_NIP_DAMAGE = 5, -- low damage
	IGUANA_NIP_COOLDOWN = 1.6,
	-- A-AI 2026-12-10 (playtest: one iguana on the raft downed an idle player in ~30 s on day 1): a pest, never a killer.
	IGUANA_NIPS_PER_CHASE = 3, -- then it runs off and rests
	IGUANA_REST_SECONDS = 10, -- won't notice anyone this long after a chase
	IGUANA_MIN_HEALTH = 20, -- its nips never take you below this
	IGUANA_HIT_RANGE = 10, -- how close you must be to bonk one
	-- Sky birds (BirdService; brother A 2026-12-09 "other birds in the sky you can catch with the starter weapon,
	-- turns into food when killed"). By day a few Gulf birds circle each raft and swoop low now and then; hit one in
	-- reach (V / Hit) and it drops a 🍗 drumstick on the deck or the water: pick it up and you eat it.
	BIRD_PER_RAFT = 3,
	BIRD_KINDS = {
		Gull = { Weight = 5, Health = 1, Food = 10, Size = 1, Body = Color3.fromRGB(245, 245, 245), Wing = Color3.fromRGB(150, 155, 165), Beak = Color3.fromRGB(250, 200, 50) },
		Cormorant = { Weight = 3, Health = 2, Food = 14, Size = 1.15, Body = Color3.fromRGB(40, 40, 46), Wing = Color3.fromRGB(30, 30, 36), Beak = Color3.fromRGB(240, 170, 60) },
		Pelican = { Weight = 2, Health = 3, Food = 24, Size = 1.6, Body = Color3.fromRGB(150, 120, 90), Wing = Color3.fromRGB(110, 90, 70), Beak = Color3.fromRGB(250, 190, 90) },
	} :: { [string]: { Weight: number, Health: number, Food: number, Size: number, Body: Color3, Wing: Color3, Beak: Color3 } },
	-- Studio AI bird meshes (body + 2 wings, so wings flap). Off = offset from the body, in mesh studs; Scale = size in
	-- game. Their beaks point +Z (Bird.client turns them round). Missing kind = built from parts.
	-- Sky birds drawn as one ready-made bird whose own wings flap (shared/BirdRig, brother A 2026-12-10: "actual wings
	-- flap not added ones"). Scale: 1 = an 11-stud wingspan. Color = plain colour (no feathers); Tint = feathers tinted.
	-- A kind missing here falls back to BIRD_LOOKS below.
	BIRD_RIG = {
		-- realism-1: the Blender herring gull (BLENDER_MODELS.Gull, 4.5-stud span); FallbackScale/Color if it never loads
		Gull = { Blender = "Gull", Scale = 1, Span = 4.5, FallbackScale = 0.4, Color = Color3.fromRGB(246, 248, 252),
			-- realism-7 Blender clips (ranim.py gull mode): Fly = one wing beat, scrubbed by BirdRig.Pose from its flap value
			-- (wrist folds on the upstroke); Glide = shallow V, head looks round; blended by how hard it flaps
			Clips = { Fly = 81140859585774, Glide = 105509608008454 } },
		Cormorant = { Scale = 0.42, Tint = Color3.fromRGB(90, 190, 180) },
		Pelican = { Scale = 0.55, Tint = Color3.fromRGB(255, 225, 170) },
	} :: { [string]: any },
	BIRD_FLAP = { Speed = 9, SwoopSpeed = 5, Size = 0.9, SwoopSize = 0.3, Bank = 35, Glide = 0.4, Range = 150 }, -- wing beats (radians/s) and how far
	-- 2026-12-10 brother A "birds look dull, new birds better wings": brighter Studio AI birds (one generation each,
	-- split into body + left wing + right wing; docs/assets.md). BeakForward = the beak is at the mesh's -Z already
	-- (no half turn in Bird.client).
	BIRD_LOOKS = {
		Gull = { Scale = 2.1, BeakForward = true, Body = { "130527232311014", "118206624326560", Vector3.new(0.527, 0.843, 1.403) },
			L = { "112421720932512", "103762603777795", Vector3.new(0.863, 0.888, 0.569), Vector3.new(-0.505, 0.535, -0.095) },
			R = { "131732407280724", "90217042066355", Vector3.new(0.866, 0.888, 0.568), Vector3.new(0.505, 0.535, -0.095) } },
		Cormorant = { Scale = 1.9, BeakForward = true, Body = { "132479754462448", "76889976669510", Vector3.new(0.529, 0.960, 1.853) },
			L = { "112154112408499", "121957772013718", Vector3.new(1.120, 0.908, 0.614), Vector3.new(-0.505, 0.565, 0.07) },
			R = { "130396102245886", "131645169983256", Vector3.new(1.122, 0.906, 0.617), Vector3.new(0.505, 0.565, 0.07) } },
		Pelican = { Scale = 1.75, BeakForward = true, Body = { "73586810908239", "74659120071473", Vector3.new(0.758, 1.159, 2.614) },
			L = { "139892457217602", "93781777960839", Vector3.new(1.377, 1.262, 1.220), Vector3.new(-0.778, 0.589, 0.093) },
			R = { "134612934451782", "133574984556964", Vector3.new(1.378, 1.262, 1.219), Vector3.new(0.780, 0.589, 0.093) } },
	} :: { [string]: any },
	BIRD_HIGH = { 45, 70 }, -- studs over the deck they circle at (brother A 2026-12-09: "keep birds higher in the air")
	BIRD_LOW = 4.5, -- studs over the deck at the bottom of a swoop (in reach)
	BIRD_SWOOP_EVERY = { 14, 26 }, -- seconds between swoops (now and then one dives down into reach)
	BIRD_SWOOP_SECONDS = 4.5,
	BIRD_RING = { 20, 45 }, -- studs from the raft core they circle
	BIRD_HIT_RANGE = 12,
	-- Slingshot (brother A 2026-12-10: "weapon to catch birds but have to be found or crafted"): crafted at the bench
	-- (CRAFT_RECIPES) or found in your first Crate (CHEST_TIERS.Crate.Gives). With it, V / Hit shoots a pebble at a bird
	-- up to Range studs away (when no other creature is close). Power = damage per pebble (a gull has 1 health).
	SLINGSHOT = { Range = 90, Power = 1, PebbleSeconds = 0.3 },
	-- Shooters (brother A 2026-12-12 "Send all five"; GunService, Gun.client, GunLook). One hotbar slot "Gun" (key -):
	-- it shows the shooter you hold; tap the slot again for your next one (after the last: put away). Click / the big
	-- phone button / R2 shoots (hold = keep shooting). Each shot costs a little Scrap from the bag: one Scrap every
	-- ShotsPerScrap shots (no ammo counter; with no Scrap it clicks and the Scrap icon pops up). The server checks it all:
	-- owns it, holds it, cooldown, Range, line of sight (its own ray from your head to your aim), Scrap.
	-- Power = damage like a weapon's Power (x the enemy's own hit damage; weak spots and bosses as usual; no combos).
	-- Push = studs an enemy slides away (mutants, dogs); KnockOff = a mimic on the raft is knocked into the water.
	-- Pull (harpoon) = a hit crate / floating thing is dragged to you; a shot into the sea may spear a fish (FishChance).
	-- Flare = the shot hangs a bright flare where it lands for FlareSeconds: a light circle (shared Light.luau, mimics stay
	-- out, Glowjaw can't come in) and Glowjaw within ScareRadius dives away for ScareSeconds.
	-- Get: Harpoon Gun and Nail Gun from Captain Lou (TRADER_ITEMS; the Water Cannon was cut 2026-12-14); Flare Gun found in your first Lockbox and
	-- in holdout camps; Pipe Blaster found in a Gold Safe (rare, far out). Never a day lock.
	-- Raft defenses (a/city-defense, A-AI 2026-12-14; boss: "a water cannon... what is that? This is a city theme base.
	-- Something that can attach to the floor like a cannon, but for a city"). Both are salvaged from Sunny Bay, crafted at
	-- the bench and bolted to one raft floor (FLOOR_ADDONS; X takes it back). Any crewmate on that raft walks up and taps
	-- the prompt (E / the phone button); the server decides everything (DeckDefenseService).
	-- Pump = the Sunny Bay fire department's portable pump: a strong water jet from the brass nozzle. It aims at the
	--   nearest enemy within Range and within Cone degrees of where you face (or straight ahead): up to MaxTargets get
	--   Push (no damage); a mimic on the raft is knocked into the sea (KnockOff); fire patches in reach go out.
	-- Flare = a marine flare mortar (boats carry one): shoots a red flare up High studs over the raft; it burns Seconds,
	--   lights Radius studs (Light.luau: mimics stay out) and Glowjaw within Scare studs dives away (NightHunterService).
	-- Mesh / Texture = the Blender look (art/blender/scripts/real/deck_defense.py); "" = the code-built part look.
	DECK_DEFENSE = {
		Pump = { Title = "Deck Pump Hose", Icon = "🚒", Name = "DeckPump", Power = 0, Push = 16, KnockOff = true, Range = 36,
			Cone = 55, MaxTargets = 3, Cooldown = 0.6, Use = 7, Sound = "GunWater", Color = Color3.fromRGB(140, 215, 255),
			Model = 76664185120404, Mesh = "", Texture = "rbxassetid://118369074077752", MeshSize = Vector3.new(3.78, 2.23, 2.4), NozzleY = 2.45 },
		Flare = { Title = "Flare Launcher", Icon = "🎆", Cooldown = 45, Seconds = 30, High = 40, Radius = 34, Scare = 60, Use = 7,
			Sound = "GunFlare", Model = 90830373908700, Mesh = "", Texture = "rbxassetid://80013528956744", MeshSize = Vector3.new(2, 3.15, 2.33) },
	},
	GUNS = {
		Starting = nil :: string?, -- players no longer spawn with AlienBlaster; must find/earn it in-world
		List = {
			{ Name = "HarpoonGun", Title = "Harpoon", Icon = "🔱", Power = 1.8, Push = 0, Range = 60, Cooldown = 0.9, ShotsPerScrap = 1,
				Speed = 140, Underwater = true, Pull = true, FishChance = 0.4, Sound = "GunHarpoon", Color = Color3.fromRGB(255, 200, 60) ,
				Model = 88360469695477, Texture = "rbxassetid://111694813011247" }, -- Blender look (FBX MeshPart, grip at origin); parts if it fails
			{ Name = "NailGun", Title = "Nail Gun", Icon = "📌", Power = 0.65, Push = 0.5, Range = 50, Cooldown = 0.2, ShotsPerScrap = 5,
				Speed = 220, Sound = "GunNail", Color = Color3.fromRGB(220, 230, 240) },
			{ Name = "FlareGun", Title = "Flare Gun", Icon = "🎆", Power = 0.8, Push = 1, Range = 70, Cooldown = 2.2, ShotsPerScrap = 1,
				Speed = 90, Flare = true, Sound = "GunFlare", Color = Color3.fromRGB(255, 90, 60) },
			{ Name = "PipeBlaster", Title = "Pipe Blaster", Icon = "💥", Power = 3.2, Push = 12, Range = 22, Cooldown = 1.1, ShotsPerScrap = 1,
				Speed = 160, KnockOff = true, Sound = "GunPipe", Color = Color3.fromRGB(255, 150, 40) },
			-- Gun counter at Sunny Bay Outdoors (a/guns-2, boss 2026-12-14; GUN_SHOP, TRADER_ITEMS Shop = "GunShop").
			-- Pistol: fast, all-round starter. Pump Shotgun: Pellets rays in a SpreadDegrees cone (each target is hit
			-- once, at full Power: the spread makes it easy up close, not stronger). Scoped Rifle: hardest, farthest;
			-- hold right mouse / L2 / the 🎯 button to look down the scope (Scope below).
			{ Name = "Pistol", Title = "Pistol", Icon = "🔫", Power = 2.0, Push = 1, Range = 60, Cooldown = 0.42, ShotsPerScrap = 4,
				Speed = 260, Sound = "GunPistol", Color = Color3.fromRGB(255, 225, 120), Kick = 0.25,
				Model = 126046128456324, Texture = "rbxassetid://81189681688744", NormalMap = "rbxassetid://106394724531427", RoughMap = "rbxassetid://137488231566504", -- guns2/v7 (SunnyBayUploads/guns2/v7/ids.txt)
				MeshOffset = Vector3.new(0, 0.095, -0.38), HandAt = Vector3.new(0, 0.05, 0.16) },
			{ Name = "PumpShotgun", Title = "Shotgun", Icon = "🧨", Power = 4.2, Push = 8, Range = 20, Cooldown = 1.05, ShotsPerScrap = 2,
				Speed = 200, Pellets = 6, SpreadDegrees = 7, KnockOff = true, Sound = "GunShotgun", Color = Color3.fromRGB(255, 170, 70),
				Kick = 0.8, Model = 75663890224762, Texture = "rbxassetid://117207368702325", NormalMap = "rbxassetid://71385628524763", RoughMap = "rbxassetid://85408747163576",
				MeshOffset = Vector3.new(-0.058, 0.341, -0.844), HandAt = Vector3.new(0, 0.3, 0.22),
				OffHandAt = Vector3.new(0, 0.14, -1.6) }, -- guns2/PumpShotgun.fbx
			{ Name = "ScopedRifle", Title = "Rifle", Icon = "🎯", Power = 6.0, Push = 3, Range = 120, Cooldown = 1.45, ShotsPerScrap = 2,
				Speed = 420, Scoped = true, Sound = "GunRifle", Color = Color3.fromRGB(255, 245, 200), Kick = 0.6,
				Model = 83249269817664, Texture = "rbxassetid://93792745252509", NormalMap = "rbxassetid://125171127653711", RoughMap = "rbxassetid://131072492975340",
				MeshOffset = Vector3.new(-0.097, 0.581, -1.168), HandAt = Vector3.new(0, 0.3, 0.12),
				OffHandAt = Vector3.new(0, 0.24, -1.1) }, -- guns2/ScopedRifle.fbx
			-- The starter Alien Blaster is always available: alive, no Scrap. Each shot
			-- adds 1 heat; at Overheat.Shots it is too hot (panicked face, steam) for Overheat.CoolSeconds; heat drops
			-- by itself while you don't shoot. Faces: AlienBlasterFace.client.
			{ Name = "AlienBlaster", Title = "Blorp Blaster", Icon = "👽", Power = 1.05, Push = 2, Range = 70, Cooldown = 0.22, ShotsPerScrap = 0,
				NoAmmo = true, Speed = 240, Sound = "GunBlorp", Color = Color3.fromRGB(90, 255, 170), Kick = 0.2, AppearanceScale = 1,
				Model = 113161875798945, Texture = "rbxassetid://138971145771333", NormalMap = "rbxassetid://123065169119323", RoughMap = "rbxassetid://76259623217345", -- guns2/v7 body (ids.txt)
				MeshOffset = Vector3.new(-0.001, 0.631, -0.634), HandAt = Vector3.new(0, 0.02, 0.05), -- HandAt / OffHandAt: guns2.json grip_ / offhand_
				-- v7 sculpted heads, one per mood (GunService welds all 5, AlienBlasterFace shows one). At = head centre and Eyes =
				-- { centre, radius } in grip space (guns2.json centre_ / eye_at); Blink and Yawn have closed eyes (no eyeballs).
				Heads = {
					Idle = { Model = 133754549441631, Texture = "rbxassetid://73936794378327", NormalMap = "rbxassetid://110694577207292", RoughMap = "rbxassetid://73737427722914", At = Vector3.new(0, 1.079, 0.138), Eyes = { { Vector3.new(-0.207, 1.071, 0.473), 0.139 }, { Vector3.new(0.207, 1.071, 0.473), 0.139 } } },
					Mad = { Model = 131129089988444, Texture = "rbxassetid://121196625079408", NormalMap = "rbxassetid://111389330374485", RoughMap = "rbxassetid://92905326373629", At = Vector3.new(0, 1.074, 0.174), Eyes = { { Vector3.new(-0.224, 1.093, 0.472), 0.127 }, { Vector3.new(0.224, 1.093, 0.472), 0.127 } } },
					Panic = { Model = 107508023871043, Texture = "rbxassetid://130787926221039", NormalMap = "rbxassetid://136941652990095", RoughMap = "rbxassetid://78372462884185", At = Vector3.new(0, 1.078, 0.137), Eyes = { { Vector3.new(-0.199, 1.088, 0.469), 0.15 }, { Vector3.new(0.199, 1.088, 0.469), 0.15 } } },
					Blink = { Model = 74603174425641, Texture = "rbxassetid://114251288785335", NormalMap = "rbxassetid://87661559530882", RoughMap = "rbxassetid://78489474987569", At = Vector3.new(0, 1.078, 0.138), Eyes = nil },
					Yawn = { Model = 81561447306749, Texture = "rbxassetid://92166869544722", NormalMap = "rbxassetid://120805198689652", RoughMap = "rbxassetid://138999040980390", At = Vector3.new(0, 1.071, 0.144), Eyes = nil },
				},
				Eye = { Model = 105003707051020, Texture = "rbxassetid://123439449589879", NormalMap = "rbxassetid://122200520196383", RoughMap = "rbxassetid://108330237695111" }, -- one eyeball, 0.2 studs = radius 0.1
				FaceImages = nil }, -- old 2D face pictures (unused since the v7 heads)
		},
		Glob = { Cooldown = 3.5, Range = 55, FlightSeconds = 0.62, ArcHeight = 7, ChargeSeconds = 0.45, Power = 3.2, Push = 12,
			WeakSpotMultiplier = 2, LaunchSpeed = 42, LaunchUp = 18, ChargeColor = Color3.fromRGB(110, 255, 130) },
		BlorpQuipSeconds = 2,
		BlasterFace = {
			CrunchSeconds = 0.08,
			SettleSeconds = 0.22,
			BreathRate = 2.4,
			BreathAmp = 0.032,
			WalkBobAmp = 0.03,
			WalkTiltDeg = 4.5,
			ShotTiltDeg = -9,
			ShotPulseDecay = 0.16,
			PanicWobbleRate = 28,
			PanicWobbleAmp = 0.055,
			YawnTiltDeg = 7,
			EyeTrackSpeed = 14,
			NozzleOpenScale = 1.38,
			NozzleOpenSpeed = 18,
			NozzleCloseSpeed = 9,
			NozzleShootHold = 0.22,
		},
		Overheat = { Shots = 12, CoolSeconds = 3, CoolPerSecond = 4 }, -- Alien Blaster: shots to overheat; heat lost per second resting
		-- Scoped Rifle zoom (Gun.client), like the binoculars (BINO): field of view while scoped, blend time, mouse slowed
		-- by the zoom.
		Scope = { Fov = 22, BlendSeconds = 0.18, MouseSlow = true },
		Key = Enum.KeyCode.Minus, -- PC hotbar key (the bar reads Q 1-9 0 -)
		CooldownSlack = 0.85, -- the server accepts a shot this share of the cooldown early (lag)
		EmptySound = "GunEmpty",
		FlareSeconds = 25, FlareRadius = 18, FlareFall = 0.35, -- studs/s it sinks while it burns
		ScareRadius = 30, ScareSeconds = 25,
		-- The harpoon's line (a/real-tools, boss 2026-12-14 "it don't got a string with a hook"): the barbed bolt flies
		-- out on a rope, sticks, then reels in. Loot / fish come back to you; an enemy is held HoldSeconds; a wall, boat
		-- or big debris (anchored or heavier than HeavyMass) at least ZipMin away pulls you over at ZipSpeed studs/s,
		-- stopping ZipStop studs short, for at most ZipSeconds (Gun.client; gentle, never a fling).
		Harpoon = { StickSeconds = 0.25, ReelSpeed = 70, HoldSeconds = 1.2, ZipMin = 10, ZipSpeed = 45, ZipStop = 4,
			ZipSeconds = 1.6, HeavyMass = 400, RopeColor = Color3.fromRGB(235, 225, 190), RopeWidth = 0.08 },
		FishItem = "Sardine", -- what a harpoon shot into the sea brings back
		FishCooldown = 4, -- seconds between harpoon fish
		HoldAnim = "rbxassetid://507768375", -- Roblox's own R15 "tool hold" pose (arm out front) while a shooter is out
		Recoil = { HarpoonGun = 6, NailGun = 2, FlareGun = 8, WaterCannon = 5, PipeBlaster = 14, Pistol = 4, PumpShotgun = 16,
			ScopedRifle = 11, AlienBlaster = 3 }, -- degrees the body snaps back
		-- The gun itself reacts in the hand (boss 2026-12-14 "how it's getting pushed back... not too hard... shoot like a
		-- ray gun"; Gun.client gunReact): Kick[gun] = { studs it slides back, degrees the muzzle tips up }, out in KickOut
		-- seconds, eased back in Settle seconds. Ray[gun]: a bright bolt Beam muzzle -> hit (Width studs, fades in Seconds),
		-- a bigger glowing muzzle flash (Flash x) and a soft light pulse through the gun's body (Pulse brightness).
		-- Looks only, client side, pooled (cheap on phones); crewmates' guns react too.
		React = {
			KickOut = 0.04, Settle = 0.2,
			Kick = { Pistol = { 0.12, 7 }, PumpShotgun = { 0.26, 11 }, ScopedRifle = { 0.2, 8 }, PipeBlaster = { 0.26, 10 },
				NailGun = { 0.04, 2 }, HarpoonGun = { 0.1, 4 }, FlareGun = { 0.14, 7 }, AlienBlaster = { 0.1, 5 } },
			Ray = { AlienBlaster = { Width = 0.75, Seconds = 0.2, Flash = 2.5, Pulse = 4.2, Core = Color3.fromRGB(220, 255, 255), Color = Color3.fromRGB(70, 245, 255) } },
		},
		AimLockAngle = 40, -- degrees off straight ahead the phone / controller aim ring still locks on (within the gun's Range)
		ProjectilePool = 12, -- tracer parts each client keeps and reuses
		-- Each gun's own shot look (boss 2026-12-14: "not a regular nine millimeter bullet"): a casing kicked out (colour,
		-- size), muzzle smoke, the tracer's trail (colour, seconds, width), the impact (Sparks / Splat) and Goo = a
		-- wobbling blob. Looks only (pooled parts + Trails, light on phones); the server decides every hit.
		-- a/guns-3: HitSound (AUDIO_SFX) where it lands; WaterSplash = WaterFx.Splash power when it lands on the sea
		-- (the shot stops at the top of the water and splashes; HitWater plays). HitGap: seconds between hit sounds (pellets).
		HitWaterSound = "HitWater", HitGap = 0.08,
		-- The ammo look by gun (held gun's magazine / shells / canister and the gun counter's ammo boxes; GunLook, GunShopService).
		AmmoLook = { Brass = Color3.fromRGB(230, 180, 70), Shell = Color3.fromRGB(210, 40, 40), Goo = Color3.fromRGB(110, 255, 90),
			Dark = Color3.fromRGB(45, 48, 56) },
		ShotFx = {
			Pistol = { Casing = Color3.fromRGB(230, 180, 70), CasingSize = Vector3.new(0.22, 0.1, 0.1), Trail = Color3.fromRGB(255, 230, 120),
				TrailLife = 0.08, TrailWidth = 0.12, Impact = "Sparks",
				HitSound = "HitBullet", WaterSplash = 0.15 },
			PumpShotgun = { Casing = Color3.fromRGB(210, 40, 40), CasingSize = Vector3.new(0.38, 0.16, 0.16), Smoke = true,
				Trail = Color3.fromRGB(255, 190, 110), TrailLife = 0.06, TrailWidth = 0.08, Impact = "Sparks",
				HitSound = "HitPellets", WaterSplash = 0.1 },
			ScopedRifle = { Casing = Color3.fromRGB(230, 180, 70), CasingSize = Vector3.new(0.34, 0.1, 0.1), Trail = Color3.fromRGB(255, 250, 220),
				TrailLife = 0.2, TrailWidth = 0.1, Impact = "Sparks",
				HitSound = "HitBullet", WaterSplash = 0.25 },
			AlienBlaster = { Trail = Color3.fromRGB(90, 255, 170), TrailLife = 0.25, TrailWidth = 0.35, Goo = true, Impact = "Splat",
				HitSound = "HitGoo", WaterSplash = 0.2 },
		},
	},
	BIRD_HIT_COOLDOWN = 0.4,
	BIRD_RESPAWN = 20, -- seconds before a new bird comes
	-- Glowjaw, the night hunter (NightHunterService; story.md §4d; brother A 2026-12-09 "a monster that finds you at
	-- night"). One per played raft, only at night. Picks a crewmate standing in the dark (Light.IsLit false), follows
	-- them, cannot enter light. In reach: the lure turns red for TellSeconds, then it bites. Hit it to send it under.
	NIGHT_HUNTER = {
		Enabled = true,
		Health = 18, -- night 1, one player: weapon Power worth of hits to beat it (grows each night: Scale below; was 6)
		Speed = 9, -- studs/s (walking is 16: you can get back to the light)
		Reach = 7, -- bite reach
		TellSeconds = 1.1, -- red lure before a bite
		Damage = 18,
		BiteCooldown = 3,
		UnderSeconds = 70, -- after it is sent under, it comes back this much later (that night)
		AngrierPerReturn = 0.15, -- each return: this much faster
		Coins = 4, -- coins for the crewmate who sends it under
		HitRange = 12,
		HitCooldown = 0.4,
		StartDelay = 25, -- seconds after night falls before it shows up
		-- Alive fight (2026-12-11, BOSS_LIFE). In reach it bites; a bit further out it lunges along a red strip (step
		-- aside or roll); every SplashEvery attack it slaps its tail: a red ring round it, get out. After an attack it
		-- circles you for CircleSeconds, lure wiggling (the taunt). At 66 % / 33 % health it thrashes (RoarSeconds) and
		-- gets faster (speed / BOSS_LIFE.PhaseSpeed). 3 hits in a row stun it (BOSS_LIFE.Combo.StaggerSeconds).
		LungeRange = 20, LungeTell = 1.2, LungeLength = 22, LungeWidth = 6, LungeDamage = 14, LungeSeconds = 0.35,
		LungeCooldown = 7,
		SplashEvery = 3, SplashRadius = 9, SplashTell = 1.2, SplashDamage = 10,
		CircleSeconds = 2, CircleRadius = 11, CircleSpeed = 1.3, -- rad/s round you
		-- Stronger every night (glowjaw-scale 2026-12-14, the boss: "getting stronger by the night ... too easy to kill,
		-- especially with the starter weapon"). Night = the crew's highest RunDay (1..MaxNight). Health above is night 1
		-- for one player (Butter Knife Power 1: 12 hits to make it flee, 18 to beat it).
		Scale = {
			MaxNight = 100, -- no more growth after this night
			HealthPerNight = 0.08, -- max health x (1 + this x (night - 1))
			CrewHealth = 0.15, -- x (1 + this per extra crewmate out at sea)
			DamagePerNight = 0.04, DamageMaxMult = 3, -- bite / lunge / splash / wave damage x (1 + this x (night - 1)), at most x3
			FasterPerNight = 0.004, SpeedMaxMult = 1.4, -- swim speed
			PausePerNight = 0.006, PauseMinMult = 0.5, -- bite / lunge cooldowns and circling time get this much shorter
			-- It flees (dives away) the first time it drops to RetreatAt of its health, heals RetreatHeal of its max and
			-- comes back RetreatSeconds later. The next time it can be beaten (then UnderSeconds, as before).
			RetreatAt = 0, RetreatHeal = 0, RetreatSeconds = 0, RetreatCoins = 0,
			-- From WaveNight: every WaveEvery-th attack is a big tail wave, a wide red strip toward you (edge of the raft).
			WaveNight = 20, WaveEvery = 4, WaveTell = 1.4, WaveLength = 26, WaveWidth = 10, WaveDamage = 12,
			-- From HelperNight 1 small glowing helper comes up with it (2 from TwoHelpersNight). Bite only, red circle tell.
			HelperNight = 50, TwoHelpersNight = 75, HelperHealth = 0.12, -- of Glowjaw's max health
			HelperScale = 0.4, HelperSpeed = 10, HelperReach = 5, HelperTell = 1.1, HelperDamage = 6, HelperCooldown = 3.5,
			HelperCoins = 1,
		},
	},
	-- SeaService start-up terrain build: studs per terrain call, and ms of work per server frame before it yields.
	SEA_BUILD_CHUNK = 128,
	SEA_BUILD_BUDGET_MS = 6,
	-- After the opening movie ("Intro"), the wake-up + goals card run on the client: stay safe this long after it.
	INTRO_SAFE_AFTER = 20,
	-- Glowjaw danger edges (NightHunter.client): red screen edges only while it hunts you AND is close (studs).
	-- Banner: within this, its two glowing eyes show at the screen edge on its side (EdgeWarn) and a fire cue points to light.
	NIGHT_HUNTER_EDGE = { Far = 40, Near = 12, Banner = 30, Thick = 0.2, MaxOpacity = 0.7 },
	IGUANA_HIT_COOLDOWN = 0.4,
	IGUANA_RAFT_CHECK_SECONDS = 60, -- by day, every this long each raft in play may get one iguana on an edge piece
	IGUANA_RAFT_CHANCE = 0, -- brother A 2026-12-11: lizards never spawn on (or get onto) your base; was 0.25
	IGUANA_SWIM_SECONDS = 4, -- knocked into the water it swims away this long, then it's gone
	IGUANA_SWIM_SPEED = 5,
	IGUANA_TICK_SECONDS = 0.1, -- how often the server moves them
	-- Iguana look (B-AI, Studio AI generate_mesh): the mesh stands on the feet pivot facing -Z; the block body stays
	-- as the invisible hit box. Mesh "" = keep the green blocks. Size = mesh size in studs; Yaw = turn in degrees.
	IGUANA_MESH = {
		-- Polish pass (A-AI 2026-12-11, user: "better graphics on enemies more polished/detailed"): a more detailed
		-- Studio AI iguana (8000 tris, big eyes, striped tail, orange crest). Old blocky one: 116196485853566.
		Mesh = "rbxassetid://138541819134857",
		Texture = "rbxassetid://101293606323341",
		Size = Vector3.new(1.52, 2.2, 2.36),
		Yaw = 0,
		Lift = 0,
	} :: { Mesh: string, Texture: string, Size: Vector3, Yaw: number, Lift: number },
	-- Blender iguana over the old look (a/blender-2, IguanaSkin.client; BLENDER_MODELS.Iguana). Looks only.
	IGUANA_SKIN = {
		Enabled = true,
		Length = 6, -- studs, nose to tail tip (the old Studio AI one was a 2.4-stud blob sitting up)
		Lift = 0, -- studs up from the server's feet pivot
		RunSpeed = 7, -- studs/s: faster than this = the Run gait
	},
	-- Iguana moves without a rig (the server poses the model): a waddle while walking, rearing up during the hiss.
	IGUANA_WADDLE_DEGREES = 12, -- side-to-side body swing while walking
	IGUANA_WADDLE_BOB = 0.12, -- studs up on each step
	IGUANA_WADDLE_RATE_WALK = 9, -- swing speed (radians/s) wandering
	IGUANA_WADDLE_RATE_RUN = 22, -- swing speed chasing
	IGUANA_HISS_REAR_DEGREES = 18, -- head up during the hiss (the tell)
	IGUANA_HISS_PIVOT_BACK = 0.6, -- it rears up on its back legs (studs behind the centre)

	-- Stray dogs (DogService, story.md "Stray dogs"; B-AI, Dogs v1). They live on the roofs of the places below like
	-- iguanas (same perches). Near a player with no tame food: growl (eyes red, the tell), chase, bite. Near a player
	-- holding a TameFoods meal in hand (Dogs v2: a grilled fish in the Food slot): sniff and wag; hold E (prompt) to
	-- feed it and it becomes yours (Follow / Stay / Attack).
	-- Hits (V / Hit) take HitBase x weapon power off Health; at 0 it jumps into the sea and swims off.
	DOGS = {
		-- place Name -> strays there. a/blender-2 (boss: "no dogs after about 12 places"): dogs where they would
		-- really be in a flooded beach town: on the house roofs of Palm Street (yards), the apartment roof at
		-- Seashell Apartments, the gas station (the first place most crews reach), the hotel, the pier and the bus yard.
		-- Was { Suburbs = 2, BusYard = 2 } (the nearest one 450 studs out).
		Places = { GasStation = 4, PalmettoCourts = 7, Suburbs = 10, Gardens = 5, Pier = 4, BusYard = 7 } :: { [string]: number },
		-- Homes: chance a new stray there is a "Lost pet" (Kinds.Pet: friendly, wags, can't be hit, feed it to keep it).
		PetPlaces = { Suburbs = 0.6, PalmettoCourts = 0.5, Gardens = 0.4, GasStation = 0.5 } :: { [string]: number },
		WakeRange = 160, -- a player this close to a place wakes its strays (like IGUANA_WAKE_RANGE)
		SleepRange = 240,
		SleepSeconds = 10,
		RespawnSeconds = 180, -- a stray that swam off or was tamed is replaced after this long ("kind of rare")
		MaxTotal = 60, -- never more dogs (wild + tame) than this in the server
		Health = 40, -- paddle hits 15: 3 hits; crowbar 2
		HitBase = 15, -- through GearService.Damage
		HitRange = 10,
		HitCooldown = 0.4,
		NoticeRange = 18,
		GrowlSeconds = 1.0, -- the tell: growl with red eyes this long before it runs
		GiveUpRange = 30,
		VerticalRange = 6,
		WalkSpeed = 3,
		RunSpeed = 14, -- a player walks 16: you can get away
		BiteRange = 3.6,
		BiteDamage = 8, -- iguana nip 5 x 1.5 (rounded up)
		BiteCooldown = 1.4,
		TameFoods = { "GrilledFish" }, -- Dogs v2: a cooked meal in your hand (FoodService), not raw fish from the bag
		TameHoldSeconds = 1, -- the E prompt hold
		TameRange = 9,
		MaxPerPlayer = 2,
		FollowSpeed = 18, -- tame dogs trot a bit faster than you walk
		FollowDistance = 4, -- studs behind you
		CatchUpDistance = 70, -- farther than this from you (Follow): it pops next to you
		CmdCooldown = 0.3,
		-- Dogs v2 "Attack" (B-AI 2026-12-11): a tame dog in Attack mode runs at the nearest wild dog or iguana within
		-- AttackRange of its owner and bites it; nothing near = it follows like Follow. It never bites players or rafts.
		AttackRange = 30, -- studs from the OWNER (so it never runs off far away)
		AttackVertical = 8, -- the target's feet at most this far above/below the owner's feet
		AttackSpeed = 20, -- a bit faster than Follow
		AttackBiteRange = 3.6,
		AttackDamage = 15, -- vs a wild dog (Health 40: 3 bites); one bite flops an iguana (like a player's hit)
		AttackCooldown = 1.0,
		TickSeconds = 0.1,
		TrotDegrees = 6, -- body rock while moving (no rig: the server poses it)
		TrotBob = 0.18,
		TrotRate = 14,
		GrowlCrouchDegrees = 10, -- head down during the growl
		-- Look: Studio AI mesh standing on the feet pivot facing -Z; "" = the brown blocks. Eye = where the red
		-- eyes sit (from the feet pivot, -Z = front).
		Mesh = "rbxassetid://125354720681583",
		Texture = "rbxassetid://132694019524699",
		MeshSize = Vector3.new(1.6, 2.5, 2.9),
		MeshYaw = 0,
		Eye = Vector3.new(0.24, 1.95, -1.3),
		-- Dogs v2 kinds (B-AI 2026-12-11). Each stray rolls one by Weight. A kind's numbers replace Health / BiteDamage /
		-- RunSpeed / AttackDamage above (missing = the value above); Scale = model size; Collar = a coloured collar
		-- block (nil = none) so a Hound reads different at a glance. Tame dogs keep their kind (Hound bites harder).
		Kinds = {
			Mutt = { Weight = 75, Title = "Stray dog", Scale = 1 },
			-- Weight 0 = never rolled: only placed at homes (PetPlaces). Friendly = never growls or bites, can't be hit.
			Pet = { Weight = 0, Title = "Lost pet", Scale = 0.85, Friendly = true, Collar = Color3.fromRGB(60, 140, 255) },
			Hound = { Weight = 25, Title = "Big hound", Scale = 1.35, Health = 70, BiteDamage = 12, RunSpeed = 13,
				AttackDamage = 22, Collar = Color3.fromRGB(200, 40, 40) },
		} :: { [string]: { Weight: number, Title: string, Scale: number, Health: number?, BiteDamage: number?,
			RunSpeed: number?, AttackDamage: number?, Collar: Color3?, Friendly: boolean? } },
	},

	-- Raft machines v1 (B-AI 2026-12-09, docs/gear.md "Machines on the raft"; MachineService). Built at the Machine
	-- Board on the Hearth floor; paid from the crew store first, then the builder's bag; each sits on a free plain
	-- floor near the fire (removing that floor removes it). Every Every seconds a machine makes 1 (up to Cap).
	-- Rain Catcher: "Drink" = SurvivalService.Drink(Drink). Crab Trap: "Pull trap" = 1 roll of Loot into your bag
	-- (fish and junk only: no new item kinds, design.md §3b.8). Tier = campfire level needed to build it.
	MACHINES = {
		-- Rain Catcher: also crafted at the bench and placed on a floor (FLOOR_ADDONS.RainCatcher, 2026-12-11). Was Plastic 6 /
		-- Every 60; cheaper and faster with the thirst fix (brother A: "thirst kills too quickly for how hard it is to find water").
		RainCatcher = { Title = "Rain Catcher", Icon = "💧", Cost = { Plastic = 4, Rope = 1 }, Tier = 1, Max = 2, Every = 45, Cap = 3, Drink = 30 },
		CrabTrap = { Title = "Crab Trap", Icon = "🦀", Cost = { Plank = 6, Rope = 2 }, Tier = 2, Max = 3, Every = 120, Cap = 2,
			Loot = { { Item = "Sardine", Weight = 45 }, { Item = "Mackerel", Weight = 30 }, { Item = "Junk", Weight = 25 } } },
		-- Magnet (boss 2026-12-14: "like 100 days has a crab trap that catches food and other things like metal magnet"):
		-- the Crab Trap's twin, a horseshoe magnet on a rope over the edge. "Pull magnet" = 1 roll of Loot (Scrap) into
		-- your bag, made every Every seconds (up to Cap). Slower than the trap: scrap builds metal walls and machines.
		Magnet = { Title = "Magnet", Icon = "🧲", Cost = { Scrap = 5, Rope = 2 }, Tier = 2, Max = 2, Every = 150, Cap = 2,
			Loot = { { Item = "Scrap", Weight = 100 } } },
		-- Grill (machines v2): "Grill fish" takes your SMALLEST fish (FISH_TYPES Food) and you eat Food x Grill. Just for
		-- you (the Pot shares your best fish 2x with the crew). Cap 1 / Every = it heats up again Every seconds.
		Grill = { Title = "Grill", Icon = "🔥", Cost = { Scrap = 4, Plank = 3 }, Tier = 1, Max = 2, Every = 20, Cap = 1, Grill = 3 },
	} :: { [string]: any },
	GRILL_COOK_SECONDS = 6, -- the fish sizzles this long, then a grilled fish lies on the rack to tap and eat
	-- Machine models (B-AI 2026-12-09, Studio AI generate_mesh, assets.md). The mesh stands on the floor piece at
	-- MeshSize and replaces the placeholder parts named in Hide; the other placeholder parts (tarp, coals, buoy) stay.
	-- Mesh = "" = placeholder parts only. If a mesh fails to load, the placeholder parts show.
	MACHINE_MODELS = {
		RainCatcher = { Mesh = "rbxassetid://138531857238243", Texture = "rbxassetid://115896080991133",
			MeshSize = Vector3.new(2.6, 3.4, 2.6), Hide = { "Barrel", "Water" } },
		CrabTrap = { Mesh = "rbxassetid://118566806999354", Texture = "rbxassetid://85880587236872",
			MeshSize = Vector3.new(2.6, 2.4, 3.4), Hide = { "Cage", "Bait" } },
		Grill = { Mesh = "rbxassetid://132187865690219", Texture = "rbxassetid://113986598328016",
			MeshSize = Vector3.new(2.6, 2.9, 2.6), Hide = { "Drum", "Leg" },
			Levels = {
				[2] = { Mesh = "rbxassetid://84423441035292", Texture = "rbxassetid://117902469760316", MeshSize = Vector3.new(2.1, 3.2, 2.4) },
				[3] = { Mesh = "rbxassetid://75621054659047", Texture = "rbxassetid://112176487620169", MeshSize = Vector3.new(4.2, 4, 2.4) },
			} },
		-- Row 59 machines (B-AI 2026-12-10): models ready before their code. Hide = {}: A-AI's placeholder parts
		-- pick the names. Levels[n] = the look at machine level n (bigger, shinier); level 1 = the row itself.
		-- Code: `local look = (row.Levels and row.Levels[level]) or row` (a level with no entry keeps the row's look).
		WaterStill = { Mesh = "rbxassetid://137168101507807", Texture = "rbxassetid://97409749542820",
			MeshSize = Vector3.new(3, 2.9, 2.3), Hide = {},
			Levels = {
				[2] = { Mesh = "rbxassetid://124434703226394", Texture = "rbxassetid://72486855987577", MeshSize = Vector3.new(2.6, 4, 1.6) },
				[3] = { Mesh = "rbxassetid://137689554348529", Texture = "rbxassetid://110048275386215", MeshSize = Vector3.new(3.3, 4.6, 3.3) },
			} },
		CatchNet = { Mesh = "rbxassetid://92077042395583", Texture = "rbxassetid://124406940087453",
			MeshSize = Vector3.new(3.4, 2.85, 1.5), Hide = {},
			Levels = {
				[2] = { Mesh = "rbxassetid://91200790016993", Texture = "rbxassetid://132663157667327", MeshSize = Vector3.new(3.3, 3.2, 4.1) },
				[3] = { Mesh = "rbxassetid://109180749333713", Texture = "rbxassetid://137444446905034", MeshSize = Vector3.new(2, 4.8, 3.5) },
			} },
		Radio = { Mesh = "rbxassetid://103251131437907", Texture = "rbxassetid://132757658809328",
			MeshSize = Vector3.new(2.1, 3.2, 1.2), Hide = {},
			Levels = {
				[2] = { Mesh = "rbxassetid://73883948723225", Texture = "rbxassetid://70371811366020", MeshSize = Vector3.new(3.3, 3.9, 1.9) },
				[3] = { Mesh = "rbxassetid://113316513584298", Texture = "rbxassetid://129510154509693", MeshSize = Vector3.new(3, 4.8, 2.8) },
			} },
	} :: { [string]: { Mesh: string, Texture: string, MeshSize: Vector3, Hide: { string },
		Levels: { [number]: { Mesh: string, Texture: string, MeshSize: Vector3 } }? } },
	MACHINE_FLOOR_TYPES = { Foundation = true, Reinforced = true } :: { [string]: boolean }, -- floors a machine may sit on
	MACHINE_USE_DISTANCE = 10,
	MACHINE_USE_COOLDOWN = 0.5,

	-- Lobby "The Dock" (brother A 2026-12-09: "a lobby where everyone can press play and join a countdown before
	-- their game starts"; design.md §4b). You arrive on the Dock; each raft slip is a boat: walk onto one to join it
	-- (up to Seats), a countdown starts, at 0 the boat's players become one crew and sail out to their raft.
	-- Phase 1: the Dock is in the same server. Phase 2 (brothers: publish a lobby place) teleports instead.
	LOBBY = {
		GhostTransparency = 0.7, -- players of another party in the same Private dome show this see-through (LobbyGhosts)
		Enabled = true,
		Origin = Vector3.new(0, 0, -6000), -- where the Dock's Anchor goes (docs/map.md: Map.Lobby)
		Seats = 5, -- players per 🔒 Private dome (= max crew, = CREW_SIZE); brother A 2026-12-11: "x/5 private and x/25 public"
		Countdown = 20, -- 🌊 EVERYONE pad: seconds after the first player steps in
		-- One run per server (brother A 2026-12-11: "a crew shouldn't be able to sail into a server run that already
		-- started unless it's been less than 25s and isn't at max capacity"). The first crew to sail starts the run
		-- (and the day clock at morning, day 1); other domes can still sail for JoinWindow seconds (their countdown is
		-- cut to fit), so everyone is at most that far behind. After that a dome (or PLAY) sends you to a new server.
		JoinWindow = 25,
		RunMax = nil :: number?, -- most players in one run; nil = the server's MaxPlayers
		PrivateCountdown = 10, -- 🔒 PRIVATE pad (you + Roblox friends)
		FullCountdown = 3, -- a full private pad leaves this soon
		EveryoneSeats = 25, -- the Everyone pad: up to this many sail together, each with their own crew (no auto crews, 2026-12-12)
		-- Lobby v2 (design.md §4c; brother A: "domes should be way larger to fit amount of people able to be in one
		-- run"): a dome fits ~40 standing players.
		PadRadius = 18, -- studs: the pad's size and "inside the dome"
		PadX = { -26, 26 }, -- centered closer to the Marina Hub focal axis so both domes are immediately visible on spawn
		PadZ = 34, -- the quay line, by the water (-Z = the sea)
		UseTemplate = false, -- true = clone B-AI's old Map.Lobby.Dock template instead of the code-built marina (LobbyWorld)
		SpawnZ = 122, -- spawn line on the plaza, facing the domes and the sea (was 92; moved back 2026-12-12 so the
		-- boards, Jobs booth and news wall fit in front of it: Front)
		-- Lobby things ahead of the spawn, outside the two boardwalks, turned to face it (studs; z is plaza depth).
		Front = { BoardX = 80, BoardZ = 70, BoothX = 50, BoothZ = 92, WallX = 58, WallZ = 92 },
		-- The Classes ring on the plaza (brother A 2026-12-14): walk in to pick a class. Radius = studs to the glowing rim;
		-- the see-through shield wall is WallHeight tall, in bands from the bottom up with these transparencies (the fade).
		JobRing = { Radius = 7, WallHeight = 9, WallFade = { 0.15, 0.35, 0.55, 0.72, 0.88 }, Color = Color3.fromRGB(110, 215, 255), Diamonds = 5, DiamondSize = 1.1 },
		BoardSeconds = 8, -- the Dock's leaderboard swaps between Best Day and Wins this often
		BoardRefresh = 120, -- seconds between global leaderboard reads (OrderedDataStore budget)
		BoardRows = 5,
	},

	-- Daily Diamonds (a/daily-diamonds, boss 2026-12-13: "favorite and like game pop ups in lobby when opening a monster
	-- chest for daily Diamonds"). DailyChestService + DailyChest.client. Diamonds = the Dock's 💎 currency (saved as
	-- "Pearls"; it buys Crew Jobs). A friendly monster chest on the plaza: each player opens it once per real UTC day
	-- (saved in Progress.ChestDay). After the reward a plain "Love the game?" card may show (favorite star + like
	-- thumbs-up); the Diamonds never depend on it, and returning players only (not the very first visit).
	DAILY_CHEST = {
		Enabled = true,
		-- Diamonds per daily open: a random amount (boss 2026-12-13: "20-150 diamonds a day"), rolled on the server.
		-- Bands = { min, max, weight }: small amounts common, 150 rare so it feels like a jackpot (average about 47).
		Roll = { { 20, 40, 55 }, { 41, 80, 30 }, { 81, 149, 13 }, { 150, 150, 2 } },
		Jackpot = 100, -- this many or more: bigger burst, a win sound and a big hop
		X = 0, Z = 97, -- studs from the Dock anchor: straight ahead of the spawn deck, between the two boardwalks
		Width = 4.2, -- chest width in studs
		PromptDistance = 11,
		LoveCard = true, -- show the favorite / like invitation after the reward (at most once a day: the chest is daily)
		LoveDelay = 2.4, -- seconds after opening before the card shows (after the Diamonds land)
		Icon = "rbxassetid://128269184923152", -- v2 (2026-12-14, blue-tinted eyes, crisp; old 89246715787502) the Diamond picture (Blender render diamond_render.png, art/blender/scripts/real/diamond.py); "rbxassetid://0" = emoji 💎
	},

	-- One-time redeemable lobby codes (server-validated in JobsService & ProgressService, grants Diamonds / Pearls).
	CODES = {
		SUNNYBAY = 50,
		DAY100 = 100,
		BLORP = 75,
		GULLY = 25,
		SAILEAST = 25,
	} :: { [string]: number },

	-- 7-Day Daily Login Streak (server-authoritative 24h cooldown in JobsService).
	DAILY_GIFT = {
		CooldownSeconds = 86400,
		GraceSeconds = 172800, -- 48h before streak resets to Day 1
		Reward = 50,
		Days = {
			{ Day = 1, Title = "Join Gift 🎁", Icon = "🎁", Pearls = 50, Desc = "Join Present: +50 💎" },
			{ Day = 2, Title = "Day 2", Icon = "🦀", Pearls = 35, Companion = "SunnyCrab", Desc = "Sunny Crab + 35 💎" },
			{ Day = 3, Title = "Day 3", Icon = "💎", Pearls = 60, Desc = "+60 💎" },
			{ Day = 4, Title = "Day 4", Icon = "📦", Pearls = 85, Desc = "Supply Box: 85 💎" },
			{ Day = 5, Title = "Day 5", Icon = "💎", Pearls = 110, Desc = "+110 💎" },
			{ Day = 6, Title = "Day 6", Icon = "💎", Pearls = 150, Desc = "+150 💎" },
			{ Day = 7, Title = "Day 7 🎁", Icon = "👑", Pearls = 250, Companion = "Pelican", Desc = "Big Present: 250 💎 + Pelican" },
		},
		Day30 = { Day = 30, Title = "DAY 30 MEGA GIFT", Icon = "🎄", Pearls = 1000, Companion = "BabyBlorp", Desc = "🎄 1,000 💎 + Baby Blorp!" },
	},

	-- Sunny Bay 3D Follower Companions (JobsService + CompanionFollower.client)
	COMPANIONS = {
		{ Id = "SunnyCrab", Title = "Sunny Crab", Icon = "🦀", Stars = 1, Color = Color3.fromRGB(235, 86, 58), Accent = Color3.fromRGB(255, 198, 92), PerkText = "+5% scrap & loot", Shape = "Crab" },
		{ Id = "ReefTurtle", Title = "Reef Turtle", Icon = "🐢", Stars = 2, Color = Color3.fromRGB(58, 168, 102), Accent = Color3.fromRGB(165, 224, 130), PerkText = "+12% underwater breath", Shape = "Turtle" },
		{ Id = "Pelican", Title = "Pelican", Icon = "🦤", Stars = 2, Color = Color3.fromRGB(246, 244, 236), Accent = Color3.fromRGB(248, 178, 52), PerkText = "+10% faster fishing", Shape = "Bird" },
		{ Id = "MiniShark", Title = "Mini Shark", Icon = "🦈", Stars = 3, Color = Color3.fromRGB(82, 138, 186), Accent = Color3.fromRGB(224, 238, 248), PerkText = "+10% swim speed", Shape = "Shark" },
		{ Id = "NeonJelly", Title = "Neon Jelly", Icon = "🪼", Stars = 4, Color = Color3.fromRGB(115, 235, 255), Accent = Color3.fromRGB(210, 120, 255), PerkText = "+15% night glow", Shape = "Jelly" },
		{ Id = "BabyBlorp", Title = "Baby Blorp", Icon = "👽", Stars = 4, Color = Color3.fromRGB(78, 245, 168), Accent = Color3.fromRGB(255, 92, 148), PerkText = "+12% blaster cooling", Shape = "Blorp" },
		{ Id = "CoralGolem", Title = "Coral Golem", Icon = "🪸", Stars = 5, Color = Color3.fromRGB(245, 118, 138), Accent = Color3.fromRGB(120, 230, 200), PerkText = "+15 max health", Shape = "Golem" },
		{ Id = "LavaSnail", Title = "Lava Snail", Icon = "🐌", Stars = 5, Color = Color3.fromRGB(255, 112, 38), Accent = Color3.fromRGB(255, 218, 68), PerkText = "+15% burn damage", Shape = "Snail" },
	} :: { { Id: string, Title: string, Icon: string, Stars: number, Color: Color3, Accent: Color3, PerkText: string, Shape: string } },

	COMPANION_CRATES = {
		{ Id = "HarborCrate", Title = "Harbor Crate", Icon = "📦", Price = 40, Color = Color3.fromRGB(168, 118, 72),
			Drops = { { Id = "SunnyCrab", Odds = 40 }, { Id = "ReefTurtle", Odds = 30 }, { Id = "Pelican", Odds = 25 }, { Id = "MiniShark", Odds = 5 } } },
		{ Id = "ReefCrate", Title = "Reef Crate", Icon = "🐚", Price = 80, Color = Color3.fromRGB(48, 174, 198),
			Drops = { { Id = "ReefTurtle", Odds = 30 }, { Id = "Pelican", Odds = 25 }, { Id = "MiniShark", Odds = 30 }, { Id = "NeonJelly", Odds = 10 }, { Id = "CoralGolem", Odds = 5 } } },
		{ Id = "SunkenCrate", Title = "Sunken Crate", Icon = "⚓", Price = 140, Color = Color3.fromRGB(56, 86, 148),
			Drops = { { Id = "MiniShark", Odds = 30 }, { Id = "NeonJelly", Odds = 25 }, { Id = "BabyBlorp", Odds = 25 }, { Id = "CoralGolem", Odds = 12.5 }, { Id = "LavaSnail", Odds = 7.5 } } },
		{ Id = "AlienCrashCrate", Title = "Alien Crash Crate", Icon = "🛸", Price = 200, Color = Color3.fromRGB(82, 214, 148),
			Drops = { { Id = "NeonJelly", Odds = 30 }, { Id = "BabyBlorp", Odds = 30 }, { Id = "CoralGolem", Odds = 22.5 }, { Id = "LavaSnail", Odds = 17.5 } } },
	} :: { { Id: string, Title: string, Icon: string, Price: number, Color: Color3, Drops: { { Id: string, Odds: number } } } },

	-- Sunny Bay Charms (rotating shop + Tier I / II / III upgrades)
	CHARM_SHOP = {
		RotateSeconds = 1800, -- rotates every 30 minutes
		StockCount = 4,
	},
	CHARMS = {
		{ Id = "HookCharm", Title = "Hook Charm", Icon = "🪝", Price = 55, UpgradePrices = { 70, 150 },
			Tiers = { "+10% hook range", "+20% hook range", "+32% hook range & speed" } },
		{ Id = "BladeCharm", Title = "Blade Charm", Icon = "🗡️", Price = 70, UpgradePrices = { 85, 180 },
			Tiers = { "+8% melee damage", "+16% melee damage", "+25% melee damage" } },
		{ Id = "HearthCharm", Title = "Hearth Charm", Icon = "🔥", Price = 65, UpgradePrices = { 80, 165 },
			Tiers = { "+15% warmth & burn", "+28% warmth & burn", "+42% warmth & burn" } },
		{ Id = "TurboFinCharm", Title = "Turbo Fin Charm", Icon = "🐬", Price = 75, UpgradePrices = { 90, 190 },
			Tiers = { "+10% swim speed", "+20% swim speed", "+32% swim speed" } },
		{ Id = "RifleCharm", Title = "Rifle Charm", Icon = "🎯", Price = 90, UpgradePrices = { 110, 220 },
			Tiers = { "+8% faster fire rate", "+16% faster fire rate", "+25% faster fire rate" } },
		{ Id = "BoatCharm", Title = "Boat Charm", Icon = "⛵", Price = 85, UpgradePrices = { 105, 210 },
			Tiers = { "+10% boat speed", "+20% boat speed", "+30% boat speed" } },
	} :: { { Id: string, Title: string, Icon: string, Price: number, UpgradePrices: { number }, Tiers: { string } } },

	-- Create Party Hardcore Challenge Tiers 1-6 (LobbyService + Create Party modal)
	PARTY_TIERS = {
		{ Tier = 1, Name = "Rough Tide", EnemyHp = 1.2, Hunger = 1.1, DiamondMult = 1.25 },
		{ Tier = 2, Name = "Storm Surge", EnemyHp = 1.4, Hunger = 1.2, DiamondMult = 1.5 },
		{ Tier = 3, Name = "Reef Terror", EnemyHp = 1.65, Hunger = 1.35, DiamondMult = 1.75 },
		{ Tier = 4, Name = "Abyssal Night", EnemyHp = 1.9, Hunger = 1.5, DiamondMult = 2.0 },
		{ Tier = 5, Name = "Maelstrom", EnemyHp = 2.2, Hunger = 1.65, DiamondMult = 2.25 },
		{ Tier = 6, Name = "Sunny Bay Hell", EnemyHp = 2.6, Hunger = 1.85, DiamondMult = 2.5 },
	} :: { { Tier: number, Name: string, EnemyHp: number, Hunger: number, DiamondMult: number } },

	-- Lobby day and night (brother A 2026-12-09: "time can change in lobby"; LobbySky.client.luau). Display only:
	-- while you stand on the Dock (player attribute InLobby) your client runs its own slow clock instead of the sea's
	-- DayCycleService clock, the same for everyone on the Dock (it counts from server time). Look.client blends the
	-- sky colours from it as usual. A full Dock day = DaySeconds of light + NightSeconds of dark.
	LOBBY_SKY = {
		Enabled = true,
		DaySeconds = 240, -- 06:00 -> 18:00 on the Dock
		NightSeconds = 90, -- 18:00 -> 06:00 on the Dock (short: the Dock is a nice place to wait)
		Offset = 0.35, -- 0..1: where in the Dock day the clock starts at server time 0 (0.35 = early afternoon)
		-- brother A 2026-12-10: the Dock follows each player's own clock (LobbySky.client). { real hour, sky ClockTime }:
		-- the real day is mostly morning light, a quick golden dusk, real night = night.
		LocalTime = true,
		RealToSky = { { 0, 0 }, { 5, 4.6 }, { 6.5, 6.7 }, { 8, 8 }, { 17, 10.5 }, { 18.5, 17.9 }, { 20, 20.3 }, { 24, 24 } },
	},

	-- Crew jobs (classes), picked on the Dock (brother A 2026-12-09: "many more jobs, each a character, 3 levels, a
	-- Jobs shop with mannequins"; research: docs/research/study-lobbies-classes.md). JobsService sells them for
	-- Sea Glass 💎 (the main currency, saved as player attribute Pearls; brother A 2026-12-11 "yes if that's the currency") and saves each job's level (1-3); the first FREE_JOBS are free at level 1.
	-- The last pick is saved and is the default next time.
	-- Price[n] = Sea Glass to get level n. Levels[n] = the perks at that level (GearService.ClassOf returns it):
	--   BiteMult (<1: fish bite sooner), LootMult (break in faster), DamageMult (hit harder), HealthBonus (+max
	--   health in the run), Starter = { Item = amount } given when the boat leaves the Dock (InventoryService names).
	-- Look = the mannequin / picker character (src/shared/JobLook): Shirt, Pants, Skin, Hat (Cap, Helmet, Bucket,
	-- Beanie, Wide, Top, Hood, Band), HatColor, Tool (Rod, Axe, Shield, Box, Tank, Ring, Pan, Lamp, Wrench, Rope,
	-- Bag, Stick, Map), ToolColor.
	CLASS_DEFAULT = "Salvager",
	-- Real characters for the classes (brother A 2026-12-10: "upgrade all classes characters like popular games"):
	-- the Studio AI avatars' mesh data lives in src/shared/Rigs/ClassRigs.luau (a generated avatar can't be loaded by
	-- id); JobsService builds them for the showcase pedestals and the Classes picker; a class without one keeps the
	-- JobLook block figure.
	FREE_JOBS = 3,
	JOB_BUY_COOLDOWN = 0.5, -- seconds between two buy requests from one player
	-- Job outfit (JobsService + JobLook.Dress): the picked class hero's pieces on your own avatar (see Enabled).
	JOB_OUTFIT = {
		-- Off (brother A 2026-12-10): "the player's avatar should be their avatar; only in-game attachments are worn
		-- (armor etc.)". The job still gives its starter items and health; GearService armor still shows.
		-- On again 2026-12-12 (brother A: each class "an in-game look when chosen"), the 12-10 rule kept: only pieces are
		-- added (the class hero's hat, face bit, cape or scarf and tool on the back: CLASS_HEROES Gear); your own clothes,
		-- colours, hair and face never change. Worn from the moment you pick the class, on the Dock and at sea.
		Enabled = true,
		-- your own accessories put away only while a class piece sits in the same spot (Enum.AccessoryType names):
		-- a class hat puts away your hats, a cape your back items. Hair always stays.
		HideForHat = { "Hat" },
		Hats = false, -- boss 2026-12-13: "remove the hats on avatars" (no job hat on players; your own hats stay on)
		HideForCape = { "Back" },
		HatFit = 0.95, -- job hats are made for a 2-wide head; scale = head width / 2 * HatFit (was 1.15: too big on real heads)
		HatMin = 0.6, -- never narrower than this
		-- boss 2026-12-14: "remove the big yellow circle thing" (the Lifeguard's orange ring, a flat disc sticking out of
		-- your back; the other classes' back tools are the same plain blocks): no class tool on players' backs.
		BackTool = false,
		BackOffset = Vector3.new(0, 0, 0.65), -- tool on the back, from the torso centre (+z = behind)
		BackTilt = 30, -- degrees the back tool leans, like a slung rod
	},
	JOBS_SHOP = {
		Offset = Vector3.new(0, 0, 26), -- open curved showcase pavilion centered behind the spawn deck, facing the sea
		ArcRadius = 28, -- semi-circle radius for the 8 elevated 3D class pedestals
		ArcDegrees = 132, -- wide sunlit semi-circle arc with generous spacing and clear sightlines
		PedestalHeight = 2.2, -- elevated 3D podium height
		Spacing = 9.5,
		PromptReach = 9.5, -- "Inspect / Pick" prompt distance at each pedestal
	},
	CLASS_SHOP = {
		RotateSeconds = 7200, -- rotates featured/in-stock paid classes every 2 hours (UTC synced)
		StockCount = 8, -- 8 paid classes in stock per rotation (free starters & owned classes always equippable)
	},
	-- 24 Iconic Sunny Bay Survival Classes (Free -> 1,500 💎, 1-5★ rarity).
	-- 8 Featured = true classes stand on the sunlit Marina pedestals; all 24 are browsable & 3D-previewable in the Boathouse Roster.
	CLASSES = {
		-- 1-2★ Starters
		{ Id = "Salvager", RigId = "Scavenger", Title = "Salvager", Icon = "🧲", Stars = 1, Featured = true, Price = { 0 }, SkipPrice = { 0, 40, 80, 140 },
			Accent = Color3.fromRGB(245, 165, 55), Prop = "Crate", Pose = "ShoulderRest",
			Look = { Shirt = Color3.fromRGB(168, 114, 66), Pants = Color3.fromRGB(74, 64, 54), Skin = Color3.fromRGB(218, 162, 122), Vest = Color3.fromRGB(115, 78, 46), Hat = "CatEars", HatColor = Color3.fromRGB(224, 96, 54), Tool = "Axe", ToolColor = Color3.fromRGB(185, 190, 200) },
			Levels = {
				{ LootMult = 1.3, NetSpeedMult = 1.2, Starter = { Crowbar = 1, Scrap = 2 } },
				{ LootMult = 1.5, NetSpeedMult = 1.35, Starter = { Crowbar = 1, Scrap = 4 } },
				{ LootMult = 1.75, NetSpeedMult = 1.5, Starter = { Crowbar = 1, Scrap = 6, Plank = 2 } },
				{ LootMult = 2.0, NetSpeedMult = 1.7, HealthBonus = 15, Starter = { Crowbar = 1, Scrap = 8, Plank = 4 } },
			} },
		{ Id = "Diver", RigId = "Diver", Title = "Diver", Icon = "🤿", Stars = 2, Featured = true, Price = { 0 }, SkipPrice = { 0, 40, 80, 140 },
			Accent = Color3.fromRGB(45, 200, 235), Prop = "Tank", Pose = "HarpoonRest",
			Look = { Shirt = Color3.fromRGB(28, 42, 62), Pants = Color3.fromRGB(24, 34, 50), Skin = Color3.fromRGB(232, 192, 160), Vest = Color3.fromRGB(36, 175, 215), Hat = "DivingHelm", HatColor = Color3.fromRGB(218, 174, 68), Tool = "Spear", ToolColor = Color3.fromRGB(45, 200, 235) },
			Levels = {
				{ SwimSpeedMult = 1.2, BreathMult = 1.4, LootMult = 1.15, Starter = { AirTank = 1 } },
				{ SwimSpeedMult = 1.35, BreathMult = 1.7, LootMult = 1.3, Starter = { AirTank = 2 } },
				{ SwimSpeedMult = 1.5, BreathMult = 2.0, LootMult = 1.45, Starter = { AirTank = 2, Rope = 2 } },
				{ SwimSpeedMult = 1.65, BreathMult = 2.4, LootMult = 1.65, HealthBonus = 15, Starter = { AirTank = 3, Rope = 3 } },
			} },
		{ Id = "Engineer", RigId = "Mechanic", Title = "Engineer", Icon = "🔧", Stars = 2, Price = { 0 }, SkipPrice = { 0, 45, 90, 150 },
			Accent = Color3.fromRGB(255, 145, 50), Prop = "Toolbox", Pose = "WrenchPose",
			Look = { Shirt = Color3.fromRGB(62, 98, 154), Pants = Color3.fromRGB(48, 72, 114), Skin = Color3.fromRGB(168, 118, 86), Vest = Color3.fromRGB(235, 138, 42), Hat = "HardHat", HatColor = Color3.fromRGB(245, 185, 42), Tool = "Wrench", ToolColor = Color3.fromRGB(190, 196, 208) },
			Levels = {
				{ CraftDiscount = 0.15, StructureHealthMult = 1.25, HealthBonus = 10, Starter = { Scrap = 4, Plank = 3 } },
				{ CraftDiscount = 0.25, StructureHealthMult = 1.45, HealthBonus = 20, Starter = { Scrap = 6, Plank = 5 } },
				{ CraftDiscount = 0.35, StructureHealthMult = 1.7, HealthBonus = 30, Starter = { Scrap = 8, Plank = 6 } },
				{ CraftDiscount = 0.45, StructureHealthMult = 2.0, HealthBonus = 40, Starter = { Scrap = 10, Plank = 8 } },
			} },
		{ Id = "Medic", RigId = "Medic", Title = "Medic", Icon = "💊", Stars = 2, Price = { 60 }, SkipPrice = { 0, 50, 100, 160 },
			Accent = Color3.fromRGB(245, 80, 110), Prop = "Medkit", Pose = "MedicHold",
			Look = { Shirt = Color3.fromRGB(242, 246, 250), Pants = Color3.fromRGB(82, 172, 184), Skin = Color3.fromRGB(240, 200, 170), Vest = Color3.fromRGB(228, 56, 74), Hat = "Band", HatColor = Color3.fromRGB(232, 55, 72), Tool = "Box", ToolColor = Color3.fromRGB(232, 55, 72) },
			Levels = {
				{ HealMult = 1.25, ReviveSpeedMult = 1.35, HealthBonus = 15, Starter = { Medkit = 1 } },
				{ HealMult = 1.45, ReviveSpeedMult = 1.6, HealthBonus = 30, Starter = { Medkit = 2 } },
				{ HealMult = 1.7, ReviveSpeedMult = 1.9, HealthBonus = 45, Starter = { Medkit = 2, Sardine = 2 } },
				{ HealMult = 2.0, ReviveSpeedMult = 2.3, HealthBonus = 60, Starter = { Medkit = 3, Sardine = 3 } },
			} },
		{ Id = "Chef", Title = "Chef", Icon = "🍳", Stars = 2, Featured = true, Price = { 90 }, SkipPrice = { 0, 50, 100, 165 },
			Accent = Color3.fromRGB(255, 198, 86), Prop = "Crate", Pose = "WrenchPose",
			Look = { Shirt = Color3.fromRGB(248, 246, 242), Pants = Color3.fromRGB(48, 48, 56), Skin = Color3.fromRGB(224, 172, 134), Vest = Color3.fromRGB(215, 62, 58), Hat = "ChefToque", HatColor = Color3.fromRGB(252, 252, 255), Tool = "Skillet", ToolColor = Color3.fromRGB(52, 54, 62) },
			Levels = {
				{ CookMult = 2.0, HungerSlow = 0.2, HealthBonus = 10, Starter = { Sardine = 3 } },
				{ CookMult = 2.0, HungerSlow = 0.3, HealMult = 1.2, HealthBonus = 20, Starter = { Sardine = 5 } },
				{ CookMult = 2.5, HungerSlow = 0.4, HealMult = 1.35, HealthBonus = 30, Starter = { Sardine = 6, Medkit = 1 } },
				{ CookMult = 3.0, HungerSlow = 0.5, HealMult = 1.5, HealthBonus = 45, Starter = { Sardine = 8, Medkit = 2 } },
			} },

		-- 3★ Mid-Tier
		{ Id = "Torchbearer", RigId = "Lamplighter", Title = "Torchbearer", Icon = "🔥", Stars = 3, Price = { 140 }, SkipPrice = { 0, 55, 110, 175 },
			Accent = Color3.fromRGB(255, 175, 55), Prop = "Lantern", Pose = "TorchRaise",
			Look = { Shirt = Color3.fromRGB(92, 58, 124), Pants = Color3.fromRGB(48, 36, 64), Skin = Color3.fromRGB(246, 210, 180), Vest = Color3.fromRGB(185, 105, 38), Hat = "Hood", HatColor = Color3.fromRGB(64, 42, 86), Tool = "Lamp", ToolColor = Color3.fromRGB(255, 192, 72) },
			Levels = {
				{ FireBurnMult = 1.35, LightRadiusMult = 1.25, ShadowResist = 0.2, Foe = "Mimic", FoeMult = 1.4, Starter = { Torch = 1 } },
				{ FireBurnMult = 1.6, LightRadiusMult = 1.45, ShadowResist = 0.35, Foe = "Mimic", FoeMult = 1.7, Starter = { Torch = 2 } },
				{ FireBurnMult = 1.9, LightRadiusMult = 1.7, ShadowResist = 0.5, Foe = "Mimic", FoeMult = 2.0, Starter = { Torch = 2, Lantern = 1 } },
				{ FireBurnMult = 2.25, LightRadiusMult = 2.0, ShadowResist = 0.65, Foe = "Mimic", FoeMult = 2.3, Starter = { Torch = 3, Lantern = 1 } },
			} },
		{ Id = "Harpooner", Title = "Harpooner", Icon = "⚓", Stars = 3, Price = { 180 }, SkipPrice = { 0, 60, 120, 185 },
			Accent = Color3.fromRGB(250, 204, 45), Prop = "Target", Pose = "HarpoonRest",
			Look = { Shirt = Color3.fromRGB(238, 186, 36), Pants = Color3.fromRGB(54, 66, 78), Skin = Color3.fromRGB(198, 146, 108), Vest = Color3.fromRGB(218, 162, 24), Hat = "Souwester", HatColor = Color3.fromRGB(242, 190, 38), Tool = "HeavyHarpoon", ToolColor = Color3.fromRGB(185, 198, 212) },
			Levels = {
				{ DamageMult = 1.18, WeakSpotMult = 1.3, BiteMult = 0.8, Foe = "Boss", FoeMult = 1.45, Starter = { BoatHook = 1, Rope = 2 } },
				{ DamageMult = 1.3, WeakSpotMult = 1.5, BiteMult = 0.72, Foe = "Boss", FoeMult = 1.7, Starter = { BoatHook = 1, Rope = 4 } },
				{ DamageMult = 1.45, WeakSpotMult = 1.75, BiteMult = 0.65, Foe = "Boss", FoeMult = 2.0, Starter = { BoatHook = 1, Rope = 6 } },
				{ DamageMult = 1.6, WeakSpotMult = 2.0, BiteMult = 0.55, Foe = "Boss", FoeMult = 2.35, HealthBonus = 25, Starter = { BoatHook = 1, Rope = 8 } },
			} },
		{ Id = "Buccaneer", Title = "Buccaneer", Icon = "🏴‍☠️", Stars = 3, Featured = true, Price = { 240 }, SkipPrice = { 0, 65, 130, 195 },
			Accent = Color3.fromRGB(228, 68, 76), Prop = "Crate", Pose = "ShoulderRest",
			Look = { Shirt = Color3.fromRGB(168, 36, 46), Pants = Color3.fromRGB(42, 38, 46), Skin = Color3.fromRGB(212, 160, 122), Vest = Color3.fromRGB(48, 36, 34), Hat = "PlumedTricorn", HatColor = Color3.fromRGB(38, 32, 36), Tool = "Cutlass", ToolColor = Color3.fromRGB(214, 222, 232) },
			Levels = {
				{ ChestLootMult = 1.35, LootMult = 1.25, DamageMult = 1.15, Starter = { Coins = 25, Scrap = 3 } },
				{ ChestLootMult = 1.55, LootMult = 1.4, DamageMult = 1.25, Starter = { Coins = 45, Scrap = 5 } },
				{ ChestLootMult = 1.8, LootMult = 1.6, DamageMult = 1.4, Starter = { Coins = 70, Scrap = 8 } },
				{ ChestLootMult = 2.1, LootMult = 1.85, DamageMult = 1.55, HealthBonus = 25, Starter = { Coins = 100, Scrap = 10 } },
			} },
		{ Id = "Commando", Title = "Commando", Icon = "🎖️", Stars = 3, Price = { 300 }, SkipPrice = { 0, 70, 140, 210 },
			Accent = Color3.fromRGB(92, 220, 118), Prop = "Target", Pose = "CrossChest",
			Look = { Shirt = Color3.fromRGB(58, 76, 54), Pants = Color3.fromRGB(44, 54, 42), Skin = Color3.fromRGB(184, 134, 98), Vest = Color3.fromRGB(42, 48, 44), Hat = "NVGHelm", HatColor = Color3.fromRGB(52, 64, 50), Tool = "Carbine", ToolColor = Color3.fromRGB(64, 72, 68) },
			Levels = {
				{ GunCooldownMult = 0.85, AmmoSaveChance = 0.2, DamageMult = 1.15, Starter = { Scrap = 6 } },
				{ GunCooldownMult = 0.78, AmmoSaveChance = 0.3, DamageMult = 1.28, Starter = { Scrap = 9 } },
				{ GunCooldownMult = 0.7, AmmoSaveChance = 0.42, DamageMult = 1.42, Starter = { Scrap = 12 } },
				{ GunCooldownMult = 0.62, AmmoSaveChance = 0.55, DamageMult = 1.58, HealthBonus = 30, Starter = { Scrap = 15 } },
			} },

		-- 4★ High-Tier
		{ Id = "Admiral", RigId = "Captain", Title = "Admiral", Icon = "⚓", Stars = 4, Featured = true, Price = { 400 }, SkipPrice = { 0, 80, 160, 240 },
			Accent = Color3.fromRGB(95, 165, 255), Prop = "Helm", Pose = "Salute",
			Look = { Shirt = Color3.fromRGB(22, 40, 84), Pants = Color3.fromRGB(242, 244, 248), Skin = Color3.fromRGB(142, 98, 70), Vest = Color3.fromRGB(240, 198, 72), Hat = "AdmiralCap", HatColor = Color3.fromRGB(248, 250, 255), Tool = "Saber", ToolColor = Color3.fromRGB(240, 200, 78) },
			Levels = {
				{ CrewAuraMult = 1.12, BoatSpeedMult = 1.2, HealthBonus = 20, DamageMult = 1.12, Starter = { Lantern = 1, Coins = 25 } },
				{ CrewAuraMult = 1.2, BoatSpeedMult = 1.32, HealthBonus = 35, DamageMult = 1.2, Starter = { Lantern = 1, Coins = 45 } },
				{ CrewAuraMult = 1.28, BoatSpeedMult = 1.45, HealthBonus = 50, DamageMult = 1.3, Starter = { Lantern = 1, Coins = 65 } },
				{ CrewAuraMult = 1.38, BoatSpeedMult = 1.6, HealthBonus = 65, DamageMult = 1.4, Starter = { Lantern = 2, Coins = 90 } },
			} },
		{ Id = "AbyssKnight", Title = "Abyss Knight", Icon = "🛡️", Stars = 4, Price = { 500 }, SkipPrice = { 0, 90, 175, 260 },
			Accent = Color3.fromRGB(64, 224, 255), Prop = "Helm", Pose = "CrossChest",
			Look = { Shirt = Color3.fromRGB(32, 48, 82), Pants = Color3.fromRGB(26, 36, 62), Skin = Color3.fromRGB(36, 46, 68), Vest = Color3.fromRGB(48, 68, 112), Hat = "CrestedHelm", HatColor = Color3.fromRGB(44, 62, 102), Tool = "Claymore", ToolColor = Color3.fromRGB(92, 228, 255) },
			Levels = {
				{ DamageReduction = 0.3, HealthBonus = 35, DamageMult = 1.2, Starter = { Scrap = 6 } },
				{ DamageReduction = 0.36, HealthBonus = 55, DamageMult = 1.32, Starter = { Scrap = 9 } },
				{ DamageReduction = 0.42, HealthBonus = 75, DamageMult = 1.46, Starter = { Scrap = 12 } },
				{ DamageReduction = 0.5, HealthBonus = 100, DamageMult = 1.62, Starter = { Scrap = 16 } },
			} },
		{ Id = "PyroMage", Title = "Pyro Mage", Icon = "🔥", Stars = 4, Featured = true, Price = { 600 }, SkipPrice = { 0, 95, 185, 280 },
			Accent = Color3.fromRGB(255, 112, 42), Prop = "Lantern", Pose = "TorchRaise",
			Look = { Shirt = Color3.fromRGB(92, 28, 28), Pants = Color3.fromRGB(48, 20, 24), Skin = Color3.fromRGB(42, 24, 26), Vest = Color3.fromRGB(245, 118, 38), Hat = "MageCowl", HatColor = Color3.fromRGB(118, 30, 28), Tool = "FlameStaff", ToolColor = Color3.fromRGB(255, 128, 36) },
			Levels = {
				{ BurnDamage = 1.35, FireBurnMult = 1.5, LightRadiusMult = 1.4, Foe = "Mimic", FoeMult = 1.6, Starter = { Torch = 2 } },
				{ BurnDamage = 1.6, FireBurnMult = 1.8, LightRadiusMult = 1.65, Foe = "Mimic", FoeMult = 1.9, Starter = { Torch = 3 } },
				{ BurnDamage = 1.9, FireBurnMult = 2.15, LightRadiusMult = 1.9, Foe = "Mimic", FoeMult = 2.2, Starter = { Torch = 3, Lantern = 1 } },
				{ BurnDamage = 2.25, FireBurnMult = 2.5, LightRadiusMult = 2.2, Foe = "Mimic", FoeMult = 2.6, HealthBonus = 30, Starter = { Torch = 4, Lantern = 1 } },
			} },
		{ Id = "CryoWarden", Title = "Cryo Warden", Icon = "❄️", Stars = 4, Price = { 650 }, SkipPrice = { 0, 100, 195, 290 },
			Accent = Color3.fromRGB(130, 232, 255), Prop = "Tank", Pose = "HarpoonRest",
			Look = { Shirt = Color3.fromRGB(64, 126, 178), Pants = Color3.fromRGB(44, 88, 134), Skin = Color3.fromRGB(178, 224, 248), Vest = Color3.fromRGB(145, 226, 255), Hat = "FrostCrown", HatColor = Color3.fromRGB(155, 234, 255), Tool = "IceTrident", ToolColor = Color3.fromRGB(150, 238, 255) },
			Levels = {
				{ ChillSlow = 0.25, DamageReduction = 0.2, DamageMult = 1.22, HealthBonus = 25, Starter = { AirTank = 1 } },
				{ ChillSlow = 0.35, DamageReduction = 0.26, DamageMult = 1.35, HealthBonus = 40, Starter = { AirTank = 2 } },
				{ ChillSlow = 0.45, DamageReduction = 0.32, DamageMult = 1.5, HealthBonus = 55, Starter = { AirTank = 2, Medkit = 1 } },
				{ ChillSlow = 0.55, DamageReduction = 0.4, DamageMult = 1.68, HealthBonus = 75, Starter = { AirTank = 3, Medkit = 1 } },
			} },

		-- 5★ Mythic Prestige
		{ Id = "TideTitan", Title = "Tide Titan", Icon = "🔱", Stars = 5, Featured = true, Price = { 800 }, SkipPrice = { 0, 120, 230, 340 },
			Accent = Color3.fromRGB(255, 214, 72), Prop = "Helm", Pose = "TorchRaise",
			Look = { Shirt = Color3.fromRGB(24, 96, 134), Pants = Color3.fromRGB(20, 66, 98), Skin = Color3.fromRGB(196, 152, 118), Vest = Color3.fromRGB(242, 196, 64), Hat = "LaurelCrown", HatColor = Color3.fromRGB(255, 212, 68), Tool = "StormTrident", ToolColor = Color3.fromRGB(90, 235, 255) },
			Levels = {
				{ SwimSpeedMult = 1.5, BreathMult = 2.0, DamageMult = 1.35, Foe = "Boss", FoeMult = 1.8, HealthBonus = 40, Starter = { AirTank = 2 } },
				{ SwimSpeedMult = 1.7, BreathMult = 2.4, DamageMult = 1.5, Foe = "Boss", FoeMult = 2.1, HealthBonus = 60, Starter = { AirTank = 2, Coins = 40 } },
				{ SwimSpeedMult = 1.9, BreathMult = 2.8, DamageMult = 1.7, Foe = "Boss", FoeMult = 2.45, HealthBonus = 80, Starter = { AirTank = 3, Coins = 65 } },
				{ SwimSpeedMult = 2.15, BreathMult = 3.2, DamageMult = 1.95, Foe = "Boss", FoeMult = 2.85, HealthBonus = 110, Starter = { AirTank = 3, Coins = 100 } },
			} },
		{ Id = "BlorpTrooper", RigId = "Robot", Title = "Blorp Trooper", Icon = "👽", Stars = 5, Price = { 950 }, SkipPrice = { 0, 135, 250, 380 },
			Accent = Color3.fromRGB(85, 255, 165), Prop = "PlasmaCell", Pose = "CrossChest",
			Look = { Shirt = Color3.fromRGB(36, 56, 78), Pants = Color3.fromRGB(26, 38, 56), Skin = Color3.fromRGB(62, 198, 178), Vest = Color3.fromRGB(85, 255, 158), Hat = "BioVisor", HatColor = Color3.fromRGB(85, 255, 158), Tool = "Blaster", ToolColor = Color3.fromRGB(85, 255, 158) },
			Levels = {
				{ GunCooldownMult = 0.78, HeatCoolMult = 1.55, AmmoSaveChance = 0.3, Foe = "Alien", FoeMult = 1.8, Starter = { Scrap = 8 } },
				{ GunCooldownMult = 0.7, HeatCoolMult = 1.85, AmmoSaveChance = 0.45, Foe = "Alien", FoeMult = 2.15, Starter = { Scrap = 12 } },
				{ GunCooldownMult = 0.62, HeatCoolMult = 2.2, AmmoSaveChance = 0.6, Foe = "Alien", FoeMult = 2.55, Starter = { Scrap = 16 } },
				{ GunCooldownMult = 0.54, HeatCoolMult = 2.6, AmmoSaveChance = 0.75, Foe = "Alien", FoeMult = 3.0, HealthBonus = 45, Starter = { Scrap = 20 } },
			} },
		{ Id = "Dreadnought", Title = "Dreadnought", Icon = "🤖", Stars = 5, Featured = true, Price = { 1200 }, SkipPrice = { 0, 160, 300, 450 },
			Accent = Color3.fromRGB(255, 148, 52), Prop = "PlasmaCell", Pose = "CrossChest",
			Look = { Shirt = Color3.fromRGB(48, 54, 66), Pants = Color3.fromRGB(36, 40, 50), Skin = Color3.fromRGB(42, 48, 58), Vest = Color3.fromRGB(255, 142, 48), Hat = "ExoHelm", HatColor = Color3.fromRGB(58, 66, 82), Tool = "ExoCannon", ToolColor = Color3.fromRGB(255, 148, 52) },
			Levels = {
				{ DamageReduction = 0.35, ShieldRegen = 2.5, HealthBonus = 60, DamageMult = 1.35, Starter = { Scrap = 10, Plank = 6 } },
				{ DamageReduction = 0.42, ShieldRegen = 4.0, HealthBonus = 90, DamageMult = 1.55, Starter = { Scrap = 14, Plank = 8 } },
				{ DamageReduction = 0.5, ShieldRegen = 6.0, HealthBonus = 125, DamageMult = 1.75, Starter = { Scrap = 18, Plank = 10 } },
				{ DamageReduction = 0.58, ShieldRegen = 8.5, HealthBonus = 160, DamageMult = 2.0, Starter = { Scrap = 22, Plank = 12, Medkit = 2 } },
			} },
		-- 8 Additional Rotating Classes (expanding roster to 24 distinct classes, Free -> 1,500 💎)
		{ Id = "Angler", Title = "Angler", Icon = "🎣", Stars = 1, Price = { 50 }, SkipPrice = { 0, 40, 80, 140 },
			Accent = Color3.fromRGB(96, 198, 152), Prop = "Crate", Pose = "HarpoonRest",
			Look = { Shirt = Color3.fromRGB(88, 134, 112), Pants = Color3.fromRGB(92, 82, 66), Skin = Color3.fromRGB(224, 174, 138), Vest = Color3.fromRGB(168, 138, 92), Hat = "Wide", HatColor = Color3.fromRGB(192, 162, 114), Tool = "Stick", ToolColor = Color3.fromRGB(150, 108, 66) },
			Levels = {
				{ BiteMult = 0.72, LootMult = 1.15, Starter = { FishingRod = 1, Sardine = 2 } },
				{ BiteMult = 0.62, LootMult = 1.25, Starter = { FishingRod = 1, Sardine = 4 } },
				{ BiteMult = 0.52, LootMult = 1.35, Starter = { FishingRod = 1, Sardine = 6 } },
				{ BiteMult = 0.42, LootMult = 1.5, HealthBonus = 15, Starter = { FishingRod = 1, Sardine = 8 } },
			} },
		{ Id = "Lifeguard", Title = "Lifeguard", Icon = "🏊", Stars = 2, Price = { 110 }, SkipPrice = { 0, 50, 100, 160 },
			Accent = Color3.fromRGB(255, 86, 76), Prop = "Medkit", Pose = "Salute",
			Look = { Shirt = Color3.fromRGB(235, 62, 56), Pants = Color3.fromRGB(248, 224, 72), Skin = Color3.fromRGB(214, 158, 118), Vest = Color3.fromRGB(245, 72, 62), Hat = "Cap", HatColor = Color3.fromRGB(235, 62, 56), Tool = "Box", ToolColor = Color3.fromRGB(235, 62, 56) },
			Levels = {
				{ SwimSpeedMult = 1.25, ReviveSpeedMult = 1.4, HealMult = 1.2, Starter = { Medkit = 1 } },
				{ SwimSpeedMult = 1.4, ReviveSpeedMult = 1.7, HealMult = 1.35, Starter = { Medkit = 2 } },
				{ SwimSpeedMult = 1.55, ReviveSpeedMult = 2.0, HealMult = 1.55, Starter = { Medkit = 2, AirTank = 1 } },
				{ SwimSpeedMult = 1.7, ReviveSpeedMult = 2.4, HealMult = 1.8, HealthBonus = 30, Starter = { Medkit = 3, AirTank = 2 } },
			} },
		{ Id = "Smuggler", Title = "Smuggler", Icon = "💰", Stars = 3, Price = { 210 }, SkipPrice = { 0, 65, 125, 195 },
			Accent = Color3.fromRGB(238, 182, 64), Prop = "Crate", Pose = "ShoulderRest",
			Look = { Shirt = Color3.fromRGB(76, 52, 42), Pants = Color3.fromRGB(42, 36, 34), Skin = Color3.fromRGB(204, 152, 114), Vest = Color3.fromRGB(112, 74, 46), Hat = "Cap", HatColor = Color3.fromRGB(58, 42, 34), Tool = "Cutlass", ToolColor = Color3.fromRGB(224, 192, 92) },
			Levels = {
				{ ChestLootMult = 1.4, LootMult = 1.35, Starter = { Coins = 35, Crowbar = 1 } },
				{ ChestLootMult = 1.6, LootMult = 1.55, Starter = { Coins = 60, Crowbar = 1 } },
				{ ChestLootMult = 1.85, LootMult = 1.75, Starter = { Coins = 90, Crowbar = 1 } },
				{ ChestLootMult = 2.2, LootMult = 2.0, HealthBonus = 25, Starter = { Coins = 130, Crowbar = 1 } },
			} },
		{ Id = "DeepDiver", Title = "Deep Diver", Icon = "🫧", Stars = 3, Price = { 340 }, SkipPrice = { 0, 75, 150, 230 },
			Accent = Color3.fromRGB(64, 178, 255), Prop = "Tank", Pose = "HarpoonRest",
			Look = { Shirt = Color3.fromRGB(24, 48, 82), Pants = Color3.fromRGB(18, 34, 62), Skin = Color3.fromRGB(214, 172, 140), Vest = Color3.fromRGB(56, 174, 245), Hat = "DivingHelm", HatColor = Color3.fromRGB(82, 168, 224), Tool = "Spear", ToolColor = Color3.fromRGB(92, 232, 255) },
			Levels = {
				{ SwimSpeedMult = 1.35, BreathMult = 1.9, DamageMult = 1.15, Starter = { AirTank = 2 } },
				{ SwimSpeedMult = 1.5, BreathMult = 2.3, DamageMult = 1.28, Starter = { AirTank = 2, Rope = 3 } },
				{ SwimSpeedMult = 1.65, BreathMult = 2.7, DamageMult = 1.42, Starter = { AirTank = 3, Rope = 4 } },
				{ SwimSpeedMult = 1.85, BreathMult = 3.2, DamageMult = 1.6, HealthBonus = 35, Starter = { AirTank = 4, Rope = 5 } },
			} },
		{ Id = "StormCaller", Title = "Storm Caller", Icon = "⚡", Stars = 4, Price = { 460 }, SkipPrice = { 0, 90, 175, 260 },
			Accent = Color3.fromRGB(145, 120, 255), Prop = "Lantern", Pose = "TorchRaise",
			Look = { Shirt = Color3.fromRGB(52, 42, 98), Pants = Color3.fromRGB(32, 26, 62), Skin = Color3.fromRGB(228, 192, 162), Vest = Color3.fromRGB(132, 108, 245), Hat = "MageCowl", HatColor = Color3.fromRGB(58, 46, 114), Tool = "StormTrident", ToolColor = Color3.fromRGB(168, 145, 255) },
			Levels = {
				{ DamageMult = 1.24, LightRadiusMult = 1.35, Foe = "Mimic", FoeMult = 1.6, Starter = { Lantern = 1 } },
				{ DamageMult = 1.38, LightRadiusMult = 1.6, Foe = "Mimic", FoeMult = 1.9, Starter = { Lantern = 1, Scrap = 6 } },
				{ DamageMult = 1.55, LightRadiusMult = 1.85, Foe = "Mimic", FoeMult = 2.2, Starter = { Lantern = 2, Scrap = 8 } },
				{ DamageMult = 1.75, LightRadiusMult = 2.1, Foe = "Mimic", FoeMult = 2.6, HealthBonus = 40, Starter = { Lantern = 2, Scrap = 12 } },
			} },
		{ Id = "Valkyrie", Title = "Valkyrie", Icon = "🪶", Stars = 4, Price = { 720 }, SkipPrice = { 0, 110, 210, 320 },
			Accent = Color3.fromRGB(255, 224, 112), Prop = "Helm", Pose = "Salute",
			Look = { Shirt = Color3.fromRGB(232, 232, 240), Pants = Color3.fromRGB(64, 72, 92), Skin = Color3.fromRGB(238, 198, 168), Vest = Color3.fromRGB(245, 202, 74), Hat = "CrestedHelm", HatColor = Color3.fromRGB(238, 200, 82), Tool = "Claymore", ToolColor = Color3.fromRGB(255, 226, 118) },
			Levels = {
				{ DamageMult = 1.3, SwimSpeedMult = 1.3, HealthBonus = 35, Starter = { Medkit = 1, Scrap = 5 } },
				{ DamageMult = 1.45, SwimSpeedMult = 1.45, HealthBonus = 55, Starter = { Medkit = 2, Scrap = 8 } },
				{ DamageMult = 1.62, SwimSpeedMult = 1.6, HealthBonus = 75, Starter = { Medkit = 2, Scrap = 12 } },
				{ DamageMult = 1.82, SwimSpeedMult = 1.8, HealthBonus = 100, Starter = { Medkit = 3, Scrap = 15 } },
			} },
		{ Id = "KrakenSlayer", Title = "Kraken Slayer", Icon = "🐙", Stars = 5, Price = { 1050 }, SkipPrice = { 0, 145, 275, 420 },
			Accent = Color3.fromRGB(198, 72, 255), Prop = "Target", Pose = "HarpoonRest",
			Look = { Shirt = Color3.fromRGB(48, 30, 68), Pants = Color3.fromRGB(30, 20, 44), Skin = Color3.fromRGB(192, 146, 112), Vest = Color3.fromRGB(178, 72, 235), Hat = "CrestedHelm", HatColor = Color3.fromRGB(68, 36, 98), Tool = "HeavyHarpoon", ToolColor = Color3.fromRGB(204, 96, 255) },
			Levels = {
				{ DamageMult = 1.38, WeakSpotMult = 1.5, Foe = "Boss", FoeMult = 2.0, HealthBonus = 45, Starter = { BoatHook = 1, Scrap = 8 } },
				{ DamageMult = 1.55, WeakSpotMult = 1.75, Foe = "Boss", FoeMult = 2.35, HealthBonus = 70, Starter = { BoatHook = 1, Scrap = 12 } },
				{ DamageMult = 1.75, WeakSpotMult = 2.05, Foe = "Boss", FoeMult = 2.75, HealthBonus = 95, Starter = { BoatHook = 1, Scrap = 16 } },
				{ DamageMult = 2.0, WeakSpotMult = 2.4, Foe = "Boss", FoeMult = 3.2, HealthBonus = 130, Starter = { BoatHook = 1, Scrap = 20 } },
			} },
		{ Id = "SolarSovereign", Title = "Solar Sovereign", Icon = "☀️", Stars = 5, Price = { 1500 }, SkipPrice = { 0, 180, 340, 500 },
			Accent = Color3.fromRGB(255, 214, 62), Prop = "Lantern", Pose = "TorchRaise",
			Look = { Shirt = Color3.fromRGB(235, 178, 42), Pants = Color3.fromRGB(154, 86, 28), Skin = Color3.fromRGB(238, 198, 152), Vest = Color3.fromRGB(255, 214, 68), Hat = "LaurelCrown", HatColor = Color3.fromRGB(255, 216, 68), Tool = "FlameStaff", ToolColor = Color3.fromRGB(255, 218, 76) },
			Levels = {
				{ DamageMult = 1.45, BurnDamage = 1.5, ShieldRegen = 3.0, CrewAuraMult = 1.2, HealthBonus = 70, Starter = { Lantern = 2, Coins = 60 } },
				{ DamageMult = 1.65, BurnDamage = 1.8, ShieldRegen = 5.0, CrewAuraMult = 1.3, HealthBonus = 105, Starter = { Lantern = 2, Coins = 90 } },
				{ DamageMult = 1.88, BurnDamage = 2.15, ShieldRegen = 7.5, CrewAuraMult = 1.4, HealthBonus = 140, Starter = { Lantern = 3, Coins = 130 } },
				{ DamageMult = 2.15, BurnDamage = 2.6, ShieldRegen = 10.0, CrewAuraMult = 1.55, HealthBonus = 180, Starter = { Lantern = 3, Coins = 180, Medkit = 2 } },
			} },
	} :: { { Id: string, RigId: string?, Title: string, Icon: string, Stars: number, Featured: boolean?, Price: { number }, SkipPrice: { number }?, Accent: Color3?, Prop: string?, Pose: string?, Look: { [string]: any }, Levels: { { [string]: any } } } },

	CLASS_HEROES = {
		Salvager = { Hero = "Scrap Kat", Line = "Finders keepers, every haul!", Pose = "Wave",
			Gear = { Hat = "CatEars", HatColor = Color3.fromRGB(255, 145, 70) } },
		Diver = { Hero = "Bubbles", Line = "Deep breath... down we go!", Pose = "Salute",
			Gear = { Hat = "DivingHelm", HatColor = Color3.fromRGB(218, 174, 68), Face = "Goggles" } },
		Engineer = { Hero = "Sparky", Line = "Bolt it. Build it stronger.", Pose = "Thumbs",
			Gear = { Hat = "HardHat", HatColor = Color3.fromRGB(245, 185, 42), Face = "Goggles" } },
		Medic = { Hero = "Doc Daisy", Line = "Stay up — I got you!", Pose = "Heart",
			Gear = { Hat = "Band", HatColor = Color3.fromRGB(240, 70, 110) } },
		Chef = { Hero = "Chef Roux", Line = "Double portions, zero hunger!", Pose = "Thumbs",
			Gear = { Hat = "ChefToque", HatColor = Color3.fromRGB(252, 252, 255), Scarf = Color3.fromRGB(215, 62, 58) } },
		Torchbearer = { Hero = "Wisp", Line = "Keep the flame alive.", Pose = "Lantern",
			Gear = { Hat = "Hood", HatColor = Color3.fromRGB(70, 40, 100), Cape = Color3.fromRGB(60, 35, 90) } },
		Harpooner = { Hero = "Old Barnacle", Line = "Storm's up. Steady the line!", Pose = "Point",
			Gear = { Hat = "Souwester", HatColor = Color3.fromRGB(242, 190, 38), Face = "Beard" } },
		Buccaneer = { Hero = "Red Vance", Line = "Every chest in the bay is mine!", Pose = "Point",
			Gear = { Hat = "PlumedTricorn", HatColor = Color3.fromRGB(38, 32, 36), Face = "Patch", Cape = Color3.fromRGB(132, 28, 36) } },
		Commando = { Hero = "Ghost-6", Line = "Eyes green. Reloads fast.", Pose = "Point",
			Gear = { Hat = "NVGHelm", HatColor = Color3.fromRGB(52, 64, 50), Face = "Mask" } },
		Admiral = { Hero = "Adm. Marlo", Line = "Full speed ahead, Sunny Bay!", Pose = "Salute",
			Gear = { Hat = "AdmiralCap", HatColor = Color3.fromRGB(248, 250, 255), Face = "Shades", Cape = Color3.fromRGB(22, 40, 84) } },
		AbyssKnight = { Hero = "Sir Trench", Line = "Steel holds where wood breaks.", Pose = "Salute",
			Gear = { Hat = "CrestedHelm", HatColor = Color3.fromRGB(44, 62, 102), Face = "CyanEyes", Cape = Color3.fromRGB(24, 42, 78) } },
		PyroMage = { Hero = "Cinder", Line = "Let the tide burn bright!", Pose = "Lantern",
			Gear = { Hat = "MageCowl", HatColor = Color3.fromRGB(118, 30, 28), Face = "FlameEyes", Cape = Color3.fromRGB(96, 24, 24) } },
		CryoWarden = { Hero = "Glacier", Line = "Freeze the deep in its tracks.", Pose = "Point",
			Gear = { Hat = "FrostCrown", HatColor = Color3.fromRGB(155, 234, 255), Face = "FrostEyes", Cape = Color3.fromRGB(52, 118, 174) } },
		TideTitan = { Hero = "Thalassa", Line = "Command the storm and sea!", Pose = "Salute",
			Gear = { Hat = "LaurelCrown", HatColor = Color3.fromRGB(255, 212, 68), Face = "StormEyes", Cape = Color3.fromRGB(22, 88, 128) } },
		BlorpTrooper = { Hero = "B0-LRP", Line = "Overcharged plasma. Zero overheat.", Pose = "Robot",
			Gear = { Hat = "BioVisor", HatColor = Color3.fromRGB(85, 255, 158), Face = "Visor" } },
		Dreadnought = { Hero = "Titan-09", Line = "Exo-shields online. Unstoppable.", Pose = "Robot",
			Gear = { Hat = "ExoHelm", HatColor = Color3.fromRGB(58, 66, 82), Face = "Visor" } },
		Angler = { Hero = "Sunny Pete", Line = "First cast, biggest catch!", Pose = "Wave",
			Gear = { Hat = "Wide", HatColor = Color3.fromRGB(192, 162, 114) } },
		Lifeguard = { Hero = "Bay Watch", Line = "Nobody goes under on my watch!", Pose = "Salute",
			Gear = { Hat = "Cap", HatColor = Color3.fromRGB(235, 62, 56), Face = "Shades" } },
		Smuggler = { Hero = "Slick Finn", Line = "I know where the good crates sink.", Pose = "Point",
			Gear = { Hat = "Cap", HatColor = Color3.fromRGB(58, 42, 34), Face = "Shades" } },
		DeepDiver = { Hero = "Abyssal Sam", Line = "Zero light, zero fear.", Pose = "Salute",
			Gear = { Hat = "DivingHelm", HatColor = Color3.fromRGB(82, 168, 224) } },
		StormCaller = { Hero = "Tempest", Line = "Ride the thunder!", Pose = "Lantern",
			Gear = { Hat = "MageCowl", HatColor = Color3.fromRGB(58, 46, 114), Face = "StormEyes", Cape = Color3.fromRGB(48, 36, 98) } },
		Valkyrie = { Hero = "Freya", Line = "Wings over Sunny Bay!", Pose = "Salute",
			Gear = { Hat = "CrestedHelm", HatColor = Color3.fromRGB(238, 200, 82), Cape = Color3.fromRGB(218, 178, 62) } },
		KrakenSlayer = { Hero = "Vex", Line = "Bring me the biggest boss!", Pose = "Point",
			Gear = { Hat = "CrestedHelm", HatColor = Color3.fromRGB(68, 36, 98), Face = "CyanEyes", Cape = Color3.fromRGB(52, 24, 78) } },
		SolarSovereign = { Hero = "Helios", Line = "The sun never sets on Sunny Bay!", Pose = "Salute",
			Gear = { Hat = "LaurelCrown", HatColor = Color3.fromRGB(255, 216, 68), Face = "FlameEyes", Cape = Color3.fromRGB(198, 118, 26) } },
	} :: { [string]: { Hero: string, Line: string, Pose: string, Gear: { [string]: any } } },

	-- Class level-up quests (brother A 2026-12-10: "can only be upgraded if you do quests based on level"): levelling a
	-- class to level 2 / 3 needs its quest done (free since 2026-12-11: the hits level classes by doing, not paying). Each class has the stat that fits it; Goals[1] is for
	-- level 2, Goals[2] for level 3. Lifetime stats (ProgressService) or BestDay. Buying level 1 needs no quest.
	CLASS_QUESTS = {
		Fish = { Icon = "🐟", Text = "Catch {n} fish", Goals = { 20, 60, 120 } },
		Monsters = { Icon = "👾", Text = "Beat {n} monsters", Goals = { 10, 35, 80 } },
		Nights = { Icon = "🌙", Text = "Survive {n} nights", Goals = { 5, 15, 35 } },
		Places = { Icon = "🗺️", Text = "Find {n} places", Goals = { 4, 12, 25 } },
		BestDay = { Icon = "📅", Text = "Reach day {n}", Goals = { 10, 25, 50 } },
	} :: { [string]: { Icon: string, Text: string, Goals: { number } } },
	CLASS_QUEST_STAT = {
		Salvager = "Places",
		Diver = "Places",
		Engineer = "BestDay",
		Medic = "Nights",
		Chef = "Fish",
		Torchbearer = "Nights",
		Harpooner = "Fish",
		Buccaneer = "Places",
		Commando = "Monsters",
		Admiral = "BestDay",
		AbyssKnight = "Monsters",
		PyroMage = "Nights",
		CryoWarden = "Monsters",
		TideTitan = "BestDay",
		BlorpTrooper = "Monsters",
		Dreadnought = "BestDay",
		Angler = "Fish",
		Lifeguard = "Nights",
		Smuggler = "Places",
		DeepDiver = "Places",
		StormCaller = "Nights",
		Valkyrie = "Monsters",
		KrakenSlayer = "Monsters",
		SolarSovereign = "BestDay",
	} :: { [string]: string },

	-- Run goals (brother A 2026-12-09: "amount found x/x ... only like 2 categories that everyone can complete in the
	-- full run or speed run"). Shown top-left in the game: 🗺️ places found x/N (DiscoveryService, raft attribute
	-- PlacesFound) and 👑 bosses beaten x/N (raft attribute Beat_<BossId>, set by BossService/HoodBossService).
	RUN_GOAL_BOSSES = { "Iggy", "Boss1", "BigSal", "BigLid", "Fin", "Neon", "BigMardi", "Scorchbill", "SpecimenX", "BigYellow" },

	-- Lobby world props (LobbyWorld, Studio AI meshes; docs/assets.md): { mesh, texture, size }.
	-- Trees with real leaves (a/leafy-trees, Blender trees.py; TreeLook.luau): one shared model per kind, loaded once by
	-- the server, cloned for every tree. Trunk/Leaves = SurfaceAppearances in Shared.Looks. Foot = where the trunk's
	-- foot sits across the trunk mesh box (fraction of its size, X/Z; the palm leans). Old looks stay as the fallback.
	TREES = {
		Palm = { Model = 104503978334812, Trunk = "PalmTrunk", Leaves = "PalmLeaves", Foot = Vector3.new(0.308, 0, 0.038) },
		Oak = { Model = 78101310125745, Trunk = "OakTrunk", Leaves = "OakLeaves", Foot = Vector3.new(0.043, 0, 0.027) },
	},
	TREE_USE = { -- where the new trees go (false = keep the old look there)
		Lobby = true, -- the lobby beach palms (LobbyWorld)
		Islets = true, -- the palm islets you chop (ChopService)
		Streets = true, -- the street palms in town (CityView); every OakEvery-th street tree is a live oak
		OakEvery = 3,
		Cutscene = true, -- the opening movie's palms and garden trees (CutsceneSets)
		Scenery = true, -- the drowned palms drifting past at sea (SceneryKit KitPalms; false = old palm-tops mesh)
	},
	-- KitPalms at sea (SceneryKit): Count palms per clump, Spread = studs from the middle, Height = whole tree,
	-- Above = studs of it left above the sea (fronds + a bit of trunk), Tilt = most degrees a trunk leans.
	SCENERY_PALMS = { Count = 4, Spread = { 2.5, 6 }, Height = { 18, 25 }, Above = { 8, 12 }, Tilt = 12 },
	LOBBY_MESHES = {
		Palm = { "84860281154701", "115999181414496", Vector3.new(12, 12.17, 11.2) },
		Lifeguard = { "99113702158609", "137301954863957", Vector3.new(9.89, 13.87, 10) },
		Ferry = { "131356969849006", "73205621321111", Vector3.new(8.43, 12, 15.68) },
		Shack = { "135812913244231", "119852233481637", Vector3.new(12.35, 14, 9.52) },
	} :: { [string]: { any } },

	-- Daily quests (ProgressService; design.md §4c). Every day (UTC) 3 quests are picked from the pool, the same for
	-- everyone. Stat = what counts (ProgressService stats: Fish, Nights, Monsters, Places, Day = highest run day).
	-- Text: at most ~5 easy words. Claim on the Dock for Pearls.
	QUESTS_PER_DAY = 3,
	QUESTS = {
		{ Id = "Fish5", Icon = "🐟", Text = "Catch 5 fish", Stat = "Fish", Goal = 5, Pearls = 15 },
		{ Id = "Fish12", Icon = "🎣", Text = "Catch 12 fish", Stat = "Fish", Goal = 12, Pearls = 35 },
		{ Id = "Night1", Icon = "🌙", Text = "Survive a night", Stat = "Nights", Goal = 1, Pearls = 15 },
		{ Id = "Night3", Icon = "🌙", Text = "Survive 3 nights", Stat = "Nights", Goal = 3, Pearls = 40 },
		{ Id = "Mon3", Icon = "👾", Text = "Beat 3 monsters", Stat = "Monsters", Goal = 3, Pearls = 20 },
		{ Id = "Mon10", Icon = "⚔️", Text = "Beat 10 monsters", Stat = "Monsters", Goal = 10, Pearls = 45 },
		{ Id = "Place1", Icon = "🗺️", Text = "Find a new place", Stat = "Places", Goal = 1, Pearls = 15 },
		{ Id = "Place3", Icon = "🧭", Text = "Find 3 places", Stat = "Places", Goal = 3, Pearls = 40 },
		{ Id = "Day5", Icon = "📅", Text = "Reach day 5", Stat = "Day", Goal = 5, Pearls = 30 },
	} :: { { Id: string, Icon: string, Text: string, Stat: string, Goal: number, Pearls: number } },

	-- Badges (ProgressService): earned once, kept forever, shown grey until then. Stat as above plus BestDay, Wins,
	-- Shellback, BigSal (bosses beaten). Lifetime totals, not one run.
	BADGES = {
		{ Id = "Day10", Group = "Days", Icon = "📅", Title = "Day 10", Text = "Survive 10 days", Stat = "BestDay", Goal = 10, Stars = 1 },
		{ Id = "Day30", Group = "Days", Icon = "📅", Title = "Day 30", Text = "Survive 30 days", Stat = "BestDay", Goal = 30, Stars = 2 },
		{ Id = "Day50", Group = "Days", Icon = "🗓️", Title = "Day 50", Text = "Survive 50 days", Stat = "BestDay", Goal = 50, Stars = 3 },
		{ Id = "Day100", Group = "Days", Icon = "🏆", Title = "Day 100", Text = "Survive 100 days", Stat = "BestDay", Goal = 100, Stars = 5 },
		{ Id = "Shellback", Group = "Fights", Icon = "🦀", Title = "Crab Cracker", Text = "Beat Shellback", Stat = "Shellback", Goal = 1, Stars = 3 },
		{ Id = "Iggy", Group = "Fights", Icon = "🦎", Title = "Lizard Tamer", Text = "Beat Iggy Rex", Stat = "Iggy", Goal = 1, Stars = 3 },
		{ Id = "BigSal", Group = "Fights", Icon = "💪", Title = "Roof Boss", Text = "Beat Big Sal", Stat = "BigSal", Goal = 1, Stars = 4 },
		{ Id = "Fin", Group = "Fights", Icon = "🦈", Title = "Pool Champ", Text = "Beat Fin", Stat = "Fin", Goal = 1, Stars = 2 },
		{ Id = "Neon", Group = "Fights", Icon = "💡", Title = "Light Diver", Text = "Beat Neon", Stat = "Neon", Goal = 1, Stars = 4 },
		{ Id = "BigYellow", Group = "Fights", Icon = "🚌", Title = "Bus Stop", Text = "Beat Big Yellow", Stat = "BigYellow", Goal = 1, Stars = 3 },
		{ Id = "Santa", Group = "Fights", Icon = "🎅", Title = "Toy Savior", Text = "Beat Frostbite Santa", Stat = "Santa", Goal = 1, Stars = 4 },
		{ Id = "Fish25", Group = "Finds", Icon = "🐟", Title = "Fisher", Text = "Catch 25 fish", Stat = "Fish", Goal = 25, Stars = 1 },
		{ Id = "Fish100", Group = "Finds", Icon = "🐋", Title = "Big Fisher", Text = "Catch 100 fish", Stat = "Fish", Goal = 100, Stars = 3 },
		{ Id = "Mon25", Group = "Fights", Icon = "👾", Title = "Brave", Text = "Beat 25 monsters", Stat = "Monsters", Goal = 25, Stars = 2 },
		{ Id = "Night10", Group = "Days", Icon = "🌙", Title = "Night Owl", Text = "Survive 10 nights", Stat = "Nights", Goal = 10, Stars = 1 },
		{ Id = "Places10", Group = "Finds", Icon = "🗺️", Title = "Explorer", Text = "Find 10 places", Stat = "Places", Goal = 10, Stars = 2 },
		{ Id = "Win", Group = "Fights", Icon = "👑", Title = "Winner", Text = "Win a run", Stat = "Wins", Goal = 1, Stars = 5 },
		-- Crew, rescue, craft and challenge badges (brother A 2026-12-10 "yes add badges", from the river-raft hit's book)
		{ Id = "Rescue1", Group = "Crew", Icon = "🏊", Title = "Lifeguard", Text = "Save a helper", Stat = "Rescues", Goal = 1, Stars = 1 },
		{ Id = "Rescue5", Group = "Crew", Icon = "🦸", Title = "Hero", Text = "Save 5 helpers", Stat = "Rescues", Goal = 5, Stars = 3 },
		{ Id = "CrewUp", Group = "Crew", Icon = "🤝", Title = "Crew Up", Text = "Sail with a friend", Stat = "CrewSails", Goal = 1, Stars = 1 },
		{ Id = "Solo10", Group = "Crew", Icon = "🧭", Title = "Lone Sailor", Text = "Day 10 alone", Stat = "Solo10", Goal = 1, Stars = 4 },
		{ Id = "Craft10", Group = "Finds", Icon = "🔨", Title = "Handy", Text = "Craft 10 things", Stat = "Crafts", Goal = 10, Stars = 1 },
		{ Id = "Craft50", Group = "Finds", Icon = "🛠️", Title = "Builder", Text = "Craft 50 things", Stat = "Crafts", Goal = 50, Stars = 3 },
	} :: { { Id: string, Group: string, Icon: string, Title: string, Text: string, Stat: string, Goal: number, Stars: number } }, -- Stars 1..5 = how hard (99 Nights badge stars)

	-- Christmas calendar (ProgressService "Advent"; brother A's reference game 2026-12-09). In December one door opens
	-- each day you play, free (no Robux), for Tickets. A missed day is never lost: you just open the next door the next
	-- time you come (one per day). Door 24 is the big one. Dates are UTC.
	ADVENT = {
		Month = 12,
		Tickets = { 10, 10, 15, 10, 15, 30, 10, 15, 15, 20, 15, 40, 15, 20, 20, 25, 20, 50, 20, 25, 25, 30, 40, 150 },
	},

	-- Badge book category tabs, in order (LobbyExtras Medallion Book): Survival, Islands & Bosses, Combat, Raft & Craft.
	BADGE_GROUPS = {
		{ Id = "Days", Title = "Survival", Icon = "🏕️" },
		{ Id = "Finds", Title = "Islands & Bosses", Icon = "🗺️" },
		{ Id = "Fights", Title = "Combat", Icon = "⚔️" },
		{ Id = "Crew", Title = "Raft & Craft", Icon = "⛵" },
	},

	-- (CODES merged above near LOBBY.DAILY_GIFT)

	-- Gator look (src/shared/GatorLook.luau, B-AI): the Act I water hunter's model and its rigless moves. A-AI's
	-- HunterService builds gators with GatorLook.Build() and poses them each step with GatorLook.Pose(). Studio AI mesh
	-- (docs/assets.md); blocks are the fallback when it can't load. All sizes in studs; the model pivot is the waterline.
	GATOR_LOOK = {
		Mesh = "rbxassetid://80029352027073",
		Texture = "rbxassetid://78182499119862",
		Size = Vector3.new(4.5, 2.95, 14.2), -- ~1.5x larger Florida canal alligator; faces -Z
		FloatDepth = 0.75, -- body centre this far under the water: only the eyes and back bumps show ("a log")
		EyeOffset = Vector3.new(0.45, 0.86, -2.75), -- right eye from body centre (left eye mirrors X); the tell
		EyeSize = 0.4, -- glowing balls over the mesh's eyes (1.25x when angry)
		EyeCalm = Color3.fromRGB(255, 214, 70), -- yellow
		EyeAngry = Color3.fromRGB(255, 40, 30), -- red = it is coming for you
		Bob = 0.12, -- float: up/down studs
		BobSeconds = 3.2,
		SwimWiggleDegrees = 9, -- swim: side-to-side yaw, like the tail pushing
		SwimWiggleSeconds = 0.7,
		LungeSeconds = 0.55, -- lunge: head rears up and the body thrusts forward
		LungeRise = 1.1,
		LungePitchDegrees = 24,
		LungeForward = 3.5,
		BonkedSeconds = 1.6, -- bonked: a roll and a dip under, then back up
		BonkedRollDegrees = 150,
		BonkedDip = 1.8,
	},
	-- Florida Canal Alligators (HunterService; story.md §4c): lurks like a log in canals & shallow water, eyes flash red
	-- before snapping at swimmers (never attacks the raft or boats; toss/hold fish to calm; bonk nose to scatter).
	HUNTER_GATOR = {
		Enabled = true,
		MaxPerTown = 4,
		RespawnSeconds = 75,
		Health = 65,
		NoticeRange = 46,
		AttackRange = 5.5,
		TellSeconds = 0.65,
		BiteDamage = 14,
		BiteCooldown = 1.6,
		FloatSpeed = 4.5,
		ChaseSpeed = 20,
		CalmSeconds = 35,
		RaftKeepClear = 42, -- stays outside the raft Safe-Zone Ring
		Coins = 8,
	},
	-- 100-Day Coastal Milestone Escalations (SaveService dawn milestones) & Zyonic Friend Salvage Bonus
	DAY_MILESTONES = {
		[10] = { Title = "🌦️ DAY 10: TROPICAL SQUALL", Sub = "Storm surges wash up rare Sub Frame salvage!", Coins = 25, Pearls = 5 },
		[25] = { Title = "🐊 DAY 25: GATOR & RED TIDE", Sub = "Deep landmarks open for Sub Dome salvage!", Coins = 45, Pearls = 10 },
		[50] = { Title = "🦀 DAY 50: SCOREBOARD SIEGE", Sub = "Shellback rises! Defeat bosses for the Sonar Rig.", Coins = 75, Pearls = 15 },
		[75] = { Title = "🌀 DAY 75: CAT-5 HURRICANE", Sub = "Deepwell Abyssal Trench opens for the Sub Core!", Coins = 100, Pearls = 25 },
	},
	FRIEND_BONUS = { PerFriend = 0.10, MaxBonus = 0.40 },

	-- The whale (tasks.md row 73 extra 4; WhaleService + WhaleLook.client) ---------------------------------------
	-- In daylight, every CheckSeconds each played raft past its cooldown rolls Chance; a whale then swims under it.
	WHALE = {
		CheckSeconds = 60,
		Chance = 0.2, -- per check once the cooldown is over (about one whale per 15 min of daylight play)
		CooldownSeconds = 600, -- min seconds between whales at one raft (also before the first one)
		PassSeconds = 32, -- the whole pass, edge to edge
		HalfLength = 150, -- studs from the raft core to each end of the path
		SpoutAt = 0.5, -- fraction of the pass when it is under the raft: spout + gift
		DeepY = 22, -- studs under the surface at the ends of the path (LOOK_WATER_DEPTH is 40)
		ShallowY = 6, -- studs under the surface right under the raft (its back's centre)
		Length = 46, -- body length in studs (client look)
		Color = Color3.fromRGB(52, 66, 86), -- blue-grey back
		BellyColor = Color3.fromRGB(170, 176, 180),
		SpoutSeconds = 3,
		BannerRange = 260, -- clients within this of the path's middle see "A whale!"
		Gift = { Scrap = 4, Plastic = 4, Rope = 2 }, -- what everyone on the raft gets when one opens it
		GiftSize = Vector3.new(2.6, 2, 2.6),
		GiftColor = Color3.fromRGB(150, 110, 70),
		GiftOffset = 5, -- studs from the raft core
		GiftReach = 10,
		GiftSeconds = 240, -- unopened gifts sink after this
	},

	-- Dawn chest (tasks.md row 73 extra 5; DawnChestService) ---------------------------------------------------
	-- Every dawn (IsNight true -> false) each played raft gets a small chest on its deck. Whoever opens it gives
	-- everyone on that raft Coins × the day multiplier + one roll from Extras.
	DAWN_CHEST = {
		Coins = 4, -- base coins per player (a sunken Crate gives 2-4)
		MultEveryDays = 10, -- multiplier = floor(RunDay / this) + 1 (same idea as the dawn Pearls)
		MultMax = 5,
		Extras = { -- one of these, by weight, Amount × multiplier (capped at MaxExtra)
			{ Item = "Rope", Amount = 1, Weight = 3 },
			{ Item = "WaterBottle", Amount = 1, Weight = 3 },
			{ Item = "Floor", Amount = 1, Weight = 2 },
			{ Item = "Torch", Amount = 1, Weight = 2 },
		},
		MaxExtra = 3,
		Size = Vector3.new(2.4, 1.6, 1.8),
		Color = Color3.fromRGB(205, 150, 70),
		BandColor = Color3.fromRGB(255, 214, 120), -- glowing band: reads as "morning gold"
		Offset = 6, -- studs from the raft core
		Reach = 10,
		Seconds = 300, -- unopened chests sink after this (before the next night)
	},

	-- Storm night (tasks.md row 88 extra 2, B-AI): some nights a storm comes instead of the mimics/aliens.
	-- Rain + lightning, waves crack edge pieces; survive it and dawn brings a rainbow and a bigger dawn chest.
	STORM_NIGHT = {
		Enabled = true,
		FirstDay = 4, -- crew RunDay from which storms can come (the first nights are for learning the mimics)
		Chance = 0.2, -- per night per raft, once the cooldown is over
		CooldownNights = 3, -- nights after a storm before the next one can roll
		WarnSeconds = 4, -- storm edge cue (RandomEvent.client) before the first wave
		WaveGap = 8, -- seconds between waves (each hits one edge piece, never the core)
		WaveDamage = 12, -- per wave (Foundation has 100); a 90 s night = ~10 waves spread over the edge
		BoltGap = { 6, 12 }, -- seconds between lightning strikes (look only, they hit the sea 40-120 studs out)
		BoltDistance = { 40, 120 },
		WashUp = 6, -- debris that washes up by the raft at dawn
		ChestCoinsMult = 2, -- the dawn chest after a storm: coins x this
		ChestExtraBonus = 2, -- and this many more of its extra item (MaxExtra still caps it, + this)
		RainbowSeconds = 45, -- how long the dawn rainbow stays (client)
	},

	-- Ping wheel (tasks.md row 31 gap list, B-AI, PingService + Ping.client): tap T = "Look" pin where you aim;
	-- hold T = a wheel of 4 pins (move the mouse toward one, let go). Phones: the 📍 button opens the wheel and the
	-- pin goes where the camera looks. Only your crew sees it. The server checks kind, range and cooldown.
	PING = {
		Enabled = true,
		Key = Enum.KeyCode.T,
		HoldSeconds = 0.25, -- hold T longer than this = the wheel; shorter = a quick "Look" pin
		Cooldown = 1, -- seconds between two pins from one player
		MaxRange = 300, -- studs from your character to the pinned spot
		Seconds = 6, -- how long a pin stays
		Order = { "Look", "Danger", "Loot", "Help" }, -- wheel: top, right, bottom, left
		Kinds = {
			Look = { Icon = "👀", Label = "Look", Color = Color3.fromRGB(90, 190, 255) },
			Danger = { Icon = "⚠️", Label = "Danger!", Color = Color3.fromRGB(255, 80, 70) },
			Loot = { Icon = "💎", Label = "Loot", Color = Color3.fromRGB(255, 205, 70) },
			Help = { Icon = "🆘", Label = "Help me!", Color = Color3.fromRGB(120, 230, 120), AtSelf = true }, -- on you
		},
	},

	-- Deck footsteps (tasks.md row 31 gap list, B-AI, Footsteps.client; look/sound only, no server): every walking
	-- player's feet make a sound that fits what they stand on: wood creaks on the raft, clanks on metal, crunch on
	-- concrete, soft on sand/grass, splashes in shallow water. Replaces Roblox's one plain "Running" sound.
	-- Free Creator Store sounds, logged in docs/assets.md (art-needed.md: brothers may swap them).
	FOOTSTEPS = {
		Enabled = true,
		StrideWalk = 4.2, -- studs walked per step sound
		StrideRunBonus = 1.6, -- extra studs per step at full sprint (longer strides)
		MinSpeed = 1.5, -- studs/s: slower than this = standing, no steps
		HearRange = 90, -- only characters this close to your camera make steps (saves sounds on phones)
		Volume = 0.35, -- master; other players' steps are 3D and fade with distance
		Sets = {
			Wood = {
				Ids = { "rbxassetid://116028889166618", "rbxassetid://75982487060381", "rbxassetid://92705710431057", "rbxassetid://76286399907074" },
				Volume = 1,
			}, -- "footstep wood 1-4" (Robloxmastermanyay)
			Metal = { Ids = { "rbxassetid://9125818616" }, Volume = 0.45, Pitch = 1.35 }, -- PSE "Robot Footsteps Walking Slowly Metal Surface 1", quick
			Stone = { Ids = { "rbxassetid://87061775498714" }, Volume = 0.9 }, -- "Concrete Footstep" (IDogeffI)
			Soft = {
				Ids = { "rbxassetid://129956418693357", "rbxassetid://110522236020035", "rbxassetid://135037154891351" },
				Volume = 0.9,
			}, -- "footstep grass 1/3/4" (Robloxmastermanyay)
			Sand = { Ids = { "rbxassetid://98912102275037" }, Volume = 0.9 }, -- "Sand Footstep" (Alexander366352wewq)
			Water = {
				Ids = { "rbxassetid://127535679679925", "rbxassetid://131880769929031", "rbxassetid://96891952448950" },
				Volume = 0.8,
			}, -- "Water Footstep 1-3" (MaxedPerfection)
			Wet = {
				Ids = { "rbxassetid://98772482753024", "rbxassetid://108154489692324", "rbxassetid://90146335498049" },
				Volume = 0.85,
			}, -- ElevenLabs SFX v3 wet deck footsteps
		},
		-- Enum.Material name -> set. Anything not listed uses Default.
		Materials = {
			WoodPlanks = "Wood", Wood = "Wood", Fabric = "Wood",
			Metal = "Metal", CorrodedMetal = "Metal", DiamondPlate = "Metal", Foil = "Metal",
			Concrete = "Stone", Brick = "Stone", Cobblestone = "Stone", Slate = "Stone", Granite = "Stone",
			Pavement = "Stone", Asphalt = "Stone", Rock = "Stone", Basalt = "Stone", Marble = "Stone", Limestone = "Stone",
			Grass = "Soft", LeafyGrass = "Soft", Ground = "Soft", Mud = "Soft", Carpet = "Soft",
			Sand = "Sand", Sandstone = "Sand", Salt = "Sand",
			Water = "Water",
		},
		Default = "Wood", -- plastic decks, crates and odd parts sound like the raft
	},

	-- UI feel (tasks.md row 31 gap list, B-AI, UiFeel.client; look/sound only, no server): every button ticks when
	-- pressed (softer tick on mouse-over), and a new item's picture pops up where you stand and flies to the Backpack
	-- button, which bumps. Sounds: AUDIO_SFX.UiClick / UiHover. Free Creator Store sounds (docs/assets.md).
	UI_FEEL = {
		ClickGap = 0.05, -- seconds between two click ticks
		HoverGap = 0.08, -- seconds between two mouse-over ticks
		IconSize = 46, -- px, the flying picture
		Rise = 40, -- px it pops up before flying
		Hang = 0.25, -- seconds it waits before flying
		FlySeconds = 0.45,
		BagBump = 1.18, -- the Backpack button grows to this, then back
		MaxFlying = 6, -- more at once are skipped (big hauls)
		StartQuiet = 4, -- seconds after join with no flying (the save loads the whole bag)
		Skip = { Coins = true } :: { [string]: boolean }, -- coins have their own counter and chime
	},

	-- Supply drop (tasks.md row 73 extra 1, AI-picked, SupplyDropService): by day now and then a crate on a parachute
	-- with red smoke falls into the sea near a played raft. Everyone sees the marker; the first player to reach it and
	-- open it gets the loot for their whole raft. One drop at a time in the server.
	SUPPLY_DROP = {
		FirstWaitSeconds = 480, -- no drop in the first 8 minutes of the server
		CooldownSeconds = 420, -- at least 7 minutes between drops
		CheckSeconds = 60,
		Chance = 0.25, -- per check once the cooldown is over (daylight only)
		MinDistance = 70, -- studs from the raft core where it lands: a short swim or dinghy trip
		MaxDistance = 150,
		FallHeight = 160, -- starts this high over the sea
		FallSeconds = 14,
		LifeSeconds = 150, -- unopened crates sink after landing + this
		Reach = 10,
		Coins = 6, -- per player on the opener's raft, × the day multiplier (DAWN_CHEST.MultEveryDays/MultMax)
		Rolls = 3, -- loot rolls, each Amount × multiplier (capped at MaxEach)
		Loot = {
			{ Item = "Plank", Amount = 4, Weight = 3 },
			{ Item = "Scrap", Amount = 3, Weight = 3 },
			{ Item = "Plastic", Amount = 3, Weight = 2 },
			{ Item = "Rope", Amount = 2, Weight = 2 },
			{ Item = "WaterBottle", Amount = 1, Weight = 2 },
			{ Item = "Torch", Amount = 1, Weight = 1 },
		},
		MaxEach = 10,
		CrateSize = Vector3.new(3, 2.4, 3),
		CrateColor = Color3.fromRGB(120, 140, 90), -- army green
		ChuteColor = Color3.fromRGB(235, 70, 55), -- red canopy, seen from far
		SmokeColor = Color3.fromRGB(255, 70, 50),
		MarkerDistance = 1500, -- the billboard shows to this far
	},
	-- Treasure bottle (B-AI, tasks row 85 extra 3; TreasureBottleService, story.md "Treasure bottles"): by day a
	-- bottle bobs near a raft; a crew member reads it, a red buoy marks a chest Depth studs under the sea; dive and open
	-- it for Coins x the day multiplier (DAWN_CHEST.MultEveryDays/MultMax) + loot for everyone on that raft.
	TREASURE_BOTTLE = {
		FirstWaitSeconds = 300, -- no bottle for a raft in its first 5 minutes
		CooldownSeconds = 540, -- per raft: at least 9 minutes after the last bottle/treasure ended
		CheckSeconds = 60,
		Chance = 0.3, -- per check once the cooldown is over (daylight only)
		BottleMinDistance = 25, -- studs from the raft core: a short swim
		BottleMaxDistance = 55,
		BottleLifeSeconds = 180, -- an unread bottle drifts away after this
		BottleMarkerDistance = 220,
		TreasureMinDistance = 90, -- studs from the raft core to the red buoy
		TreasureMaxDistance = 200,
		TreasureLifeSeconds = 300, -- the chest is gone after this if nobody opens it
		Depth = 14, -- studs under the sea surface (LOOK_WATER_DEPTH is 40)
		Reach = 10,
		MarkerDistance = 1200,
		Coins = 10, -- per player on the raft, x the day multiplier
		Rolls = 2,
		Loot = {
			{ Item = "Rope", Amount = 2, Weight = 3 },
			{ Item = "Scrap", Amount = 3, Weight = 3 },
			{ Item = "Plastic", Amount = 3, Weight = 2 },
			{ Item = "WaterBottle", Amount = 1, Weight = 2 },
			{ Item = "Torch", Amount = 1, Weight = 1 },
		},
		MaxEach = 10,
		-- Notes inside the bottles (all ages; who wrote them: story.md "Treasure bottles").
		Notes = {
			"Day 9. Our boat got too heavy, so we dropped Grandpa's tackle box right here. Take it if you need it. Go east! - the Ortiz family",
			"To whoever finds this: the lifeguards hid a spare kit under the red buoy. We're following the supply drops east. - Splash Cove crew",
			"Day 21. Sal wanted our crate, so we dropped it over the side and marked it. Fair's fair: it's yours now. - Nurse Lee",
			"Kid's map! X = where I dropped my coin jar off the bus roof. Don't tell my brother. - Danny, age 9",
			"Deepwell's men left in a hurry and threw a box overboard. It's tied to a red float. Whatever they hid, use it well. - the pier radio op",
		},
	},
	-- Brother A's kept ideas (A-AI 2026-12-12, branch a/kept-ideas).
	-- Well fed (SurvivalService): hunger AND thirst both at least Above (share of max) = "WellFed": a soft gold glow
	-- on you (WellFed.client), health comes back RegenMult x as fast and the dodge roll (our stamina) recharges in
	-- DodgeCooldownMult of its time (COMBAT_FEEL.DodgeCooldown).
	-- Raft tiers (kept idea 4): floor pieces needed for each look of the raft's edge (RaftService sets raft attribute
	-- RaftTier, RaftTrim.client draws it, looks only, no collisions). The starter raft is 9 pieces.
	RAFT_TIERS = {
		{ Pieces = 0, Name = "Rope" }, -- posts with a rope between them
		{ Pieces = 14, Name = "Rail" }, -- a plank rail on posts
		{ Pieces = 22, Name = "Painted", Trim = Color3.fromRGB(40, 170, 200), Stripe = Color3.fromRGB(255, 120, 90) }, -- painted rail + trim
	},
	-- Daily bottle (kept idea 5): every dawn, DelaySeconds later, one glowing gift bottle drifts by each raft at sea
	-- (BottleService). Hook it: a paper note and one gift from Gifts for the one who hooked it.
	DAILY_BOTTLE = {
		Enabled = true,
		DelaySeconds = 15,
		Gifts = {
			{ Item = "Plank", Amount = 3 },
			{ Item = "Rope", Amount = 2 },
			{ Item = "Scrap", Amount = 2 },
			{ Item = "FoodCan", Amount = 1 },
			{ Item = "Coins", Amount = 15 },
		},
		Notes = { "Good morning! For your raft.", "Keep going east! A little help.", "From one raft to another.", "You're doing great. Here!" },
	},
	-- Run recap card (kept idea 6): when a crew's run ends (BACK TO DOCK, the Last City) each member gets a paper card:
	-- days lived, fish caught, bosses beaten and the best moment. Boss names for "Beat <name>!".
	RUN_RECAP = {
		ShowSeconds = 20,
		BossNames = { Boss1 = "Shellback", BigSal = "Big Sal", Iggy = "Iggy Rex", BigLid = "Big Lid", Fin = "Fin", Neon = "Neon", BigYellow = "Big Yellow" },
	},
	-- Fog days (kept idea 11): some mornings (Chance, never day 1) start in thick, still fog that lifts at ClearAt
	-- (share of the daytime). DayCycleService sets workspace attribute "FogDay"; Look.client blends the air to
	-- Density/Haze/Color; no sea event starts while it lasts (RandomEventService waits): an eerie calm.
	FOG_DAY = { Chance = 0.2, ClearAt = 0.35, Density = 0.62, Haze = 2.6, Color = Color3.fromRGB(196, 204, 210), BlendSeconds = 6 },
	-- Pet hats and tricks (kept idea 10): opening a chest while you have a gull finds a hat for it now and then
	-- (FindChance; a different hat each time, not a bag item). Press the gull button (K / 🐦 / controller) when there
	-- is nothing for it to fetch and it does a backflip instead (TrickSeconds long, TrickCooldown between).
	PET_HAT = {
		FindChance = 0.3,
		TrickSeconds = 1.1,
		TrickCooldown = 1.6,
		Hats = { "Captain", "TopHat", "Crown", "Flower" }, -- looks in PetLook.client
	},
	WELL_FED = { Above = 0.8, RegenMult = 3, DodgeCooldownMult = 0.6 },
	-- Warm by the fire (SurvivalService): at night, within Radius studs of your raft's lit campfire = "Warm": you heal
	-- HealPerSec (even when hungry) and glow warm orange (WellFed.client).
	FIRE_WARM = { Radius = 16, HealPerSec = 1.5 },
	-- Nothing alive goes through things (boss 2026-12-13, SolidService). Walkers (tame dogs, helpers, mimics/raiders,
	-- mutants) check each step with a ray at knee height: a wall stops them or they slide along it; a ledge lower than
	-- Climb studs they step onto. Their feet snap to the ground under them (StepUp above, MaxDrop below; no ground =
	-- they don't walk off, or swim at the sea when the service allows it). The safety net (every NetSeconds, one loop)
	-- puts any creature that ends up under FloorY or farther than WorldLimit from the centre back at its last good spot.
	-- Folders = the workspace folders it watches; SwimFolders/FlyFolders are meant to move freely (fish, Glowjaw,
	-- saucers, gulls): the net still catches them under the floor, but no step checks.
	SOLID = {
		TownGround = true, -- tame dogs' steps also stand on the client-drawn town's roofs (SolidService ghost town; a/fixes-1)
		Knee = 1.6, -- studs above the feet the wall ray runs
		Radius = 1.2, -- studs kept between a body and a wall
		Climb = 2.5, -- a ledge this high (from the feet) is stepped onto, not a wall
		StepUp = 3, -- ground snap looks this far above the feet
		MaxDrop = 14, -- and this far below; deeper = a cliff (it stops at the edge)
		FloorY = -110, -- under the sea floor (about -41): fell out of the world
		WorldLimit = 40000, -- studs from the world centre (flat)
		NetSeconds = 2,
		GoodEvery = 2, -- seconds between "last good spot" saves
		Folders = {
			"Mimics", "Dogs", "Pets", "Mutants", "Iguanas", "NightHunters", "Birds", "BigYellows", "OldToots",
			"HoodBosses", "BigLids", "FireBosses", "NeonBoss", "NeonBabies", "Aliens", "Whales",
		},
		Exceptions = { "NightHunters", "Birds", "Aliens", "Whales", "FinPools", "NeonBabies" }, -- swim/fly by design
		-- Feet on the ground (boss 2026-12-14: "some npcs were in air if on top of roof or something"):
		-- SolidService.Feet / StandOn put a person or creature on the real surface under its spot when it appears.
		-- The town's buildings are drawn on clients only, so the server keeps an invisible copy of them to cast against.
		Spawn = {
			Up = 40, -- look this high above the spot first: a roof over it = it stands ON the roof, never under it
			Down = 70, -- and this far below the spot
			Search = { 3, 6, 10, 16 }, -- nothing solid under it: try rings this far out (8 ways each), else skip it
			Ways = 8,
			SeeThrough = 0.95, -- parts this see-through (or more) are not ground
			Foliage = { "leaf", "leaves", "palm", "frond", "tree", "kelp", "bush", "grass", "flower", "weed", "vine", "fern" },
			RecheckSeconds = 4, -- people kept standing: their feet are put back on the surface this often while idle
			RecheckGap = 0.4, -- studs between feet and surface that count as standing in the air (or sunk in)
		},
	},
	-- Break-ins (boss 2026-12-13, SolidService): boards over a doorway, glass in a window, a stuck door. Hold the prompt
	-- (or tap) close enough and the server breaks it: pieces fly and fade, the gap stays open until the place resets.
	BREAK_IN = {
		Range = 9, -- studs from the barrier
		Cooldown = 0.6, -- seconds between tries per player
		HoldSeconds = 0, -- prompt hold
		Hits = { Boards = 1, Glass = 1, Door = 1 }, -- tries to break it (1 clean press)
		PieceSeconds = 2.2, -- debris fades out in this long
		ReopenSeconds = 300, -- boards / windows come back after this long so the town doesn't empty out (0 = stay open)
		FloodCurrent = {
			Radius = 24, -- underwater swimmers near an opened door feel the rush
			Seconds = 1.5,
			Tick = 0.1,
			Acceleration = 18, -- studs per second squared toward the doorway and into the room
			MaxInterior = 5, -- stop pulling once a player is this far inside
		},
	},
}

-- MAP_SPREAD (above): spread the town out once, here, so every service and client reads the same numbers.
-- a/map-wide: the wider world's Extra first, and the danger rings that follow place distance with it.
Config.MAP_SPREAD *= Config.MAP_WIDE.Extra
for _, stageFar in { Config.CAMP.Rescue.StageFar, Config.HOLDOUTS.StageFar } :: { { number } } do
	for i, d in stageFar do
		stageFar[i] = math.floor(d * Config.MAP_WIDE.Extra + 0.5)
	end
end
for _, entry in Config.ACT1_PLACES :: { any } do
	entry.Distance = math.floor(entry.Distance * Config.MAP_SPREAD + 0.5)
end
for _, entry in Config.OUTER_RING.Places do -- the outer ring spreads with the town (Radius is already in play studs)
	entry.Distance = math.floor(entry.Distance * Config.MAP_SPREAD + 0.5)
end
for _, ring in Config.PLACE_RINGS do
	if ring.MaxDistance ~= math.huge then
		ring.MaxDistance *= Config.MAP_SPREAD
	end
end
Config.MISSING_KNOWN_DISTANCE *= Config.MAP_SPREAD

-- Every class level carries its backpack size (shown as a perk in the Jobs shop; JobLook.PerkLines).
for _, c in Config.CLASSES do
	for i, level in c.Levels do
		(level :: any).Backpack = Config.BACKPACK_LEVEL_SLOTS[i]
	end
end

-- The mini map's width in px for a screen this high (Minimap, HudLayout and RunGoals line up with it).
(Config :: any).MinimapPx = function(viewHeight: number): number
	local M = Config.MINIMAP
	return if M.Enabled then math.floor(math.clamp(viewHeight * M.Size, M.MinPx, M.MaxPx)) else 0
end

-- The game's own UI icons (A-AI 2026-12-13, a/game-icons; boss: "too many android emojis in game after lobby").
-- Two sprite sheets of 8x8 sticker icons (bright fill, dark outline baked in), drawn by art/icons/make_icons.py.
-- Icons.Put / Icons.Set (shared/Icons.luau) pick a cell; IconSwap.client.luau turns emoji in run UI text into these.
-- To redraw one: change its function in art/icons/icons_a.py or icons_b.py, run make_icons.py, upload the sheet
-- (creator 108805097) and change the id here. Cells: Name = { sheet, x px, y px }.
Config.ICON_SHEETS = {
	A = "rbxassetid://101111801609527", -- GameIconsSheetA: survival, items, tools, actions
	B = "rbxassetid://119652131428166", -- GameIconsSheetB: raft pieces, food, boats, creatures, effects, people
} :: { [string]: string }
Config.ICON_CELL = 128
Config.ICON_SWAP = {
	Enabled = true, -- false: the run UI shows system emoji again (the old look)
	WaitForLoad = false, -- true: keep the emoji until the icon picture has loaded (use while a new sheet is in review)
	InlineMaxChars = 16, -- "🔥 Level 3": a short line keeps its emoji as an icon in front of the words; longer lines just lose the emoji
}
Config.ICON_CELLS = {
	Health = { "A", 0, 0 },
	Food = { "A", 128, 0 },
	Water = { "A", 256, 0 },
	Fire = { "A", 384, 0 },
	Ember = { "A", 512, 0 },
	Plank = { "A", 640, 0 },
	Plastic = { "A", 768, 0 },
	Scrap = { "A", 896, 0 },
	Rope = { "A", 0, 128 },
	Fish = { "A", 128, 128 },
	FishRed = { "A", 256, 128 },
	Eel = { "A", 384, 128 },
	Bag = { "A", 512, 128 },
	Hammer = { "A", 640, 128 },
	Wrench = { "A", 768, 128 },
	Book = { "A", 896, 128 },
	Letter = { "A", 0, 256 },
	Crew = { "A", 128, 256 },
	Map = { "A", 256, 256 },
	Crown = { "A", 384, 256 },
	Gamepad = { "A", 512, 256 },
	Medal = { "A", 640, 256 },
	Calendar = { "A", 768, 256 },
	Scroll = { "A", 896, 256 },
	Headphones = { "A", 0, 384 },
	Axe = { "A", 128, 384 },
	Knife = { "A", 256, 384 },
	Rod = { "A", 384, 384 },
	Net = { "A", 512, 384 },
	Trident = { "A", 640, 384 },
	Sword = { "A", 768, 384 },
	Hand = { "A", 896, 384 },
	Fist = { "A", 0, 512 },
	Run = { "A", 128, 512 },
	Gull = { "A", 256, 512 },
	Mask = { "A", 384, 512 },
	Dash = { "A", 512, 512 },
	ArrowUp = { "A", 640, 512 },
	ArrowDown = { "A", 768, 512 },
	Coins = { "A", 896, 512 },
	Diamond = { "A", 0, 640 },
	Star = { "A", 128, 640 },
	Gift = { "A", 256, 640 },
	Crate = { "A", 384, 640 },
	Medkit = { "A", 512, 640 },
	Lock = { "A", 640, 640 },
	Unlock = { "A", 768, 640 },
	Check = { "A", 896, 640 },
	Cross = { "A", 0, 768 },
	Plus = { "A", 128, 768 },
	Question = { "A", 256, 768 },
	Exclaim = { "A", 384, 768 },
	Warning = { "A", 512, 768 },
	Skull = { "A", 640, 768 },
	Moon = { "A", 768, 768 },
	Sun = { "A", 896, 768 },
	Hourglass = { "A", 0, 896 },
	Pin = { "A", 128, 896 },
	Eyes = { "A", 256, 896 },
	Speedboat = { "A", 384, 896 },
	Sailboat = { "A", 512, 896 },
	Anchor = { "A", 640, 896 },
	Radio = { "A", 768, 896 },
	Floor = { "B", 0, 0 },
	Brick = { "B", 128, 0 },
	Lantern = { "B", 256, 0 },
	Barrier = { "B", 384, 0 },
	Tower = { "B", 512, 0 },
	Shield = { "B", 640, 0 },
	Door = { "B", 768, 0 },
	Ladder = { "B", 896, 0 },
	Flag = { "B", 0, 128 },
	Palm = { "B", 128, 128 },
	Umbrella = { "B", 256, 128 },
	Sprout = { "B", 384, 128 },
	Tomato = { "B", 512, 128 },
	Coconut = { "B", 640, 128 },
	Can = { "B", 768, 128 },
	Cookie = { "B", 896, 128 },
	Stew = { "B", 0, 256 },
	Cup = { "B", 128, 256 },
	Seat = { "B", 256, 256 },
	JetSki = { "B", 384, 256 },
	Airboat = { "B", 512, 256 },
	GasCan = { "B", 640, 256 },
	Helicopter = { "B", 768, 256 },
	AirTank = { "B", 896, 256 },
	Crab = { "B", 0, 384 },
	Lizard = { "B", 128, 384 },
	Shark = { "B", 256, 384 },
	Bulb = { "B", 384, 384 },
	StopSign = { "B", 512, 384 },
	Feather = { "B", 640, 384 },
	Tag = { "B", 768, 384 },
	Valve = { "B", 896, 384 },
	Shell = { "B", 0, 512 },
	Trash = { "B", 128, 512 },
	Radar = { "B", 256, 512 },
	Boom = { "B", 384, 512 },
	Sparkle = { "B", 512, 512 },
	Bolt = { "B", 640, 512 },
	Wave = { "B", 768, 512 },
	Splash = { "B", 896, 512 },
	Bubble = { "B", 0, 640 },
	Snow = { "B", 128, 640 },
	Ufo = { "B", 256, 640 },
	Alien = { "B", 384, 640 },
	Bell = { "B", 512, 640 },
	House = { "B", 640, 640 },
	Bus = { "B", 768, 640 },
	Lifebuoy = { "B", 896, 640 },
	Siren = { "B", 0, 768 },
	Party = { "B", 128, 768 },
	Trophy = { "B", 256, 768 },
	Swim = { "B", 384, 768 },
	Help = { "B", 512, 768 },
	Point = { "B", 640, 768 },
	Talk = { "B", 768, 768 },
	Camera = { "B", 896, 768 },
	Sleep = { "B", 0, 896 },
	Target = { "B", 128, 896 },
	BrokenHeart = { "B", 256, 896 },
	LifeJacket = { "B", 384, 896 },
	Nail = { "B", 512, 896 },
	Toolbox = { "B", 640, 896 },
	Paw = { "B", 768, 896 },
	Key = { "B", 896, 896 },
} :: { [string]: { any } }

return Config
