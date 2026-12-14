--!strict
-- Cutscene definitions, shared by CutsceneService (server: how long each one lasts) and
-- Cutscene.client.luau (client: camera, letterbox, captions).
--
-- Every camera position is relative to the cutscene's anchor, a CFrame the server picks when it plays one
-- (the crew raft, a boss, a landmark). So the same cutscene works wherever the raft is.
--
-- Add a cutscene: Cutscenes.Defs.<Id> = { Shots = { shot(...), ... } }. Ids: letters and digits (boss ids "Boss1".."Boss5" = the landmark's BossId).
--   shot(from, to, lookAt, duration, caption?, speaker?)
--     from / to: camera position at the start / end of the shot (studs, anchor space: +Y up, -Z = anchor's front)
--     lookAt:    the point the camera looks at during the whole shot (anchor space)
--     caption:   text at the bottom; speaker: small name above it (optional)

export type Shot = {
	From: CFrame,
	To: CFrame,
	Duration: number,
	Caption: string?,
	CaptionCrew: string?, -- said instead of Caption when you have crewmates (crew wording; Cutscene.client)
	Speaker: string?,
	Fx: string?, -- "Past" | "Shake" | "Alert" (Cutscene.client): old-film colour, camera shake, red flash
	Focus: Vector3?, -- anchor-space point the lens focuses on (movie depth of field); shot() sets it to lookAt
	Set: string?, -- props/actors CutsceneSets (client) builds for this shot, e.g. "Party", "Wave"
	At: Vector3?, -- anchor-space spot the Set is built round (the place, or the look-at point)
	Stage: CFrame?, -- anchor-space stage of a scene (x right, y up, -z out to sea); sets build in its space
	SetSeconds: number?, -- how long the set lives (the whole scene, all its shots)
	Marks: { number }?, -- seconds into the scene each of its shots starts (sets time their action to them)
	SetKeep: boolean?, -- this shot continues the scene before it: keep its set
	Fov: number?, -- lens (field of view, degrees); default Config.CUTSCENE_FOV. Small = close-up / long lens
	SetCam: boolean?, -- the set drives the camera (its CineCam / CineFov values; CineOpening): From/To are only a fallback
	ShotId: string?, -- the shot's name in its scene (the set looks its choreography up by it)
	Cast: string?, -- voice for the line (Config.VOICES key) when the Speaker name would pick the wrong one
	SayAt: number?, -- seconds into the shot the line is spoken (default 0)
	Silent: boolean?, -- a title card: shown, never spoken
	Say: string?, -- the whole line as spoken (the caption may be a trimmed version)
	Line: string?, -- recorded voice line id (Config.CINEMA.Voice); TTS when it has no take yet
}

export type Def = { Shots: { Shot }, Music: string?, SinkAt: number?, Quiet: boolean? } -- Quiet: no whoosh on each cut (the film scores its own cuts) -- Music: a sound id; default Config.CUTSCENE_MUSIC. SinkAt: (boss wins) seconds in when the landmark starts to sink
type Beat = { Title: string, Text: string, Speaker: string?, Next: string? }

local V3 = Vector3.new

local function shot(from: Vector3, to: Vector3, lookAt: Vector3, duration: number, caption: string?, speaker: string?, fx: string?): Shot
	return {
		From = CFrame.lookAt(from, lookAt),
		To = CFrame.lookAt(to, lookAt),
		Duration = duration,
		Caption = caption,
		Speaker = speaker,
		Fx = fx,
		Focus = lookAt,
	}
end

-- A shot that builds set `set` round `at` (anchor space), e.g. the crew posed on the raft (CutsceneSets "Crew...").
local function withSet(s: Shot, set: string, at: Vector3, fov: number?): Shot
	s.Set = set
	s.At = at
	s.Fov = fov
	return s
end

-- Boss origin scenes (a/boss-origins; the boss: "cut some bosses cutscene in half and replacing with a scene of how
-- they were made/mutated"). The first half of a boss intro is a short silent film of how it became what it is, played
-- on a set CineOrigins (client) builds high above the anchor (ORIGIN_UP), so nothing of today's world is in the shot.
-- Each entry = { seconds, from, to, lookAt, lookTo?, fov? } in stage space (x right, y up, -z forward); lookTo pans.
-- No captions: shown, not explained. The set lives over all the shots; Marks tell it when each one starts.
local ORIGIN_UP = 500
type OriginShot = { any }
local function origin(set: string, list: { OriginShot }): { Shot }
	local stage = CFrame.new(0, ORIGIN_UP, 0)
	local out: { Shot } = {}
	local total, marks = 0, {}
	for _, o in list do
		local from, to, look = stage * (o[2] :: Vector3), stage * (o[3] :: Vector3), stage * (o[4] :: Vector3)
		local s = shot(from, to, look, o[1] :: number)
		if o[5] then
			s.To = CFrame.lookAt(to, stage * (o[5] :: Vector3))
			s.Focus = stage * (o[5] :: Vector3)
		end
		s.Fov = o[6] :: number?
		table.insert(marks, total)
		total += o[1] :: number
		table.insert(out, s)
	end
	out[1].Set, out[1].At, out[1].Stage, out[1].SetSeconds, out[1].Marks = set, stage.Position, stage, total, marks
	for i = 2, #out do
		out[i].SetKeep = true
	end
	return out
end
-- origin shots, then the boss's own intro shots
local function join(a: { Shot }, b: { Shot }): { Shot }
	local out = table.clone(a)
	for _, s in b do
		table.insert(out, s)
	end
	return out
end

local Cutscenes = {}

Cutscenes.Defs = {
	-- Short test cutscene (Studio debug hook and placeholder for story beats). 3 shots around the anchor.
	Test = {
		Shots = {
			shot(Vector3.new(0, 40, 60), Vector3.new(0, 25, 40), Vector3.new(0, 0, 0), 3, "The water never went back down."),
			shot(Vector3.new(-30, 8, -10), Vector3.new(30, 8, -10), Vector3.new(0, 4, 0), 3, "Keep the raft afloat. Keep each other alive.", "Radio"),
			shot(Vector3.new(0, 6, 20), Vector3.new(0, 60, 120), Vector3.new(0, 0, 0), 3, "The Last City is out there."),
		},
	},
	-- A thrown Air Drop (boss 2026-12-11 "short scene of drop off"; CarryService "AirDrop"). Anchor = where the flare
	-- landed (no turn). The helicopter comes from -X at 45 studs up and lets the crate go right over the anchor
	-- about 2 s into this scene; the crate floats down for 4 s. Not tested: timing and angles are a first guess.
	AirDrop = {
		Shots = {
			shot(Vector3.new(14, 5, -20), Vector3.new(12, 6, -18), Vector3.new(-10, 44, 0), 2.2, "Air drop coming!"),
			shot(Vector3.new(16, 8, -24), Vector3.new(13, 5, -18), Vector3.new(0, 14, 0), 3.3, "Supplies! Open the crate."),
		},
	},
	-- Act I boss intro (story.md §4). Anchor = the stadium's Anchor (raft core); the scoreboard stands at +Z,
	-- camera spots from the stadium's CameraShot parts (map.md §8). Origin first (7.5 s): the flooded stadium, a little
	-- hermit crab grows in the glowing water, the scoreboard falls, it rises on the giant crab's back. Was 11.5 s, now 13.5 s.
	Boss1 = {
		Quiet = true,
		Shots = join(origin("OriginShellback", {
			{ 1.8, V3(22, 10, 32), V3(16, 9, 22), V3(0, 12, -30) },
			{ 1.8, V3(3, 0.9, 4), V3(2, 0.8, 2.2), V3(0, 0.6, -3), nil, 55 },
			{ 2.0, V3(18, 6, 2), V3(15, 5, -4), V3(0, 8, -34) },
			{ 1.9, V3(0, 2, -8), V3(0, 3, -12), V3(0, 10, -36) },
		}), {
			-- Arrival (story.md Act I "Arrival"): it swats a dolphin out of the air on its way in (CutsceneSets DolphinSnap)
			(function(): Shot
				local s = shot(Vector3.new(26, 12, -46), Vector3.new(18, 15, -38), Vector3.new(-40, 40, 60), 3, "It swats a dolphin out of the air!")
				s.Set = "DolphinSnap"
				s.At = Vector3.new(-55, 0, 64)
				s.Fov = 75
				return s
			end)(),
			withSet(shot(Vector3.new(5, 7.5, -15), Vector3.new(3, 6.8, -12), Vector3.new(0, 22, 100), 3, "THE SCOREBOARD! Dodge red. Hit glowing boxes!"), "CrewReady", Vector3.new(0, 0, -5)),
		}),
	},
	-- Apartment boss intro (story.md "Seashell Apartments"). Anchor = Big Sal's spot on his roof, facing the raft side (-Z).
	-- Origin (story.md "Seashell Apartments"): Sal leans over the roof at dusk, pulls up a bucket of glowing canal
	-- water, drinks it (his eyes), barnacles push out of his arms, and Big Sal stands up with the glowing tank.
	-- Then his intro, cut down: busy (NoticeDelay = origin 7 s + 1.6), he spots you, the tip. Was 9.5 s, now 12.2 s.
	HoodBoss = {
		Quiet = true,
		Shots = join(origin("OriginSal", {
			{ 1.6, V3(4, 6, 2), V3(3, 5, -4), V3(0, -6, -24) },
			{ 1.4, V3(-3, 0.5, -17), V3(-2.5, 1.5, -16.5), V3(0, 3, -13), nil, 50 },
			{ 1.4, V3(0, 5.6, -12.2), V3(0, 4.95, -12.9), V3(0, 4.1, -13.6), nil, 60 },
			{ 1.4, V3(6, 2, -8), V3(5, 2.6, -9.5), V3(0, 3.5, -12), nil, 55 },
			{ 1.2, V3(1, 3, -1), V3(0.5, 4, -3), V3(0, 7, -12), nil, 65 },
		}), {
			shot(Vector3.new(14, 9, -12), Vector3.new(10, 8.5, -9), Vector3.new(0, 7, 0), 1.6, "🎵 La la la, my crates... 🎵", "Big Sal"),
			shot(Vector3.new(4, 9, -20), Vector3.new(2, 8, -14), Vector3.new(0, 8, 0), 2, "HEY! Nobody takes my crates!", "Big Sal"),
			shot(Vector3.new(-8, 12, 14), Vector3.new(-4, 11, 10), Vector3.new(0, 8, 0), 1.6, "Dodge red. Hit the glowing valve!"),
		}),
	},
	-- Neon intro (NeonService; story.md "Neon, the jelly on the mall sign"). Anchor = the sign's foot on the sea floor,
	-- -Z = the side facing the raft. Origin first (6.4 s): the flood, a little moon jelly drifts to the blinking sign
	-- and grows blink by blink. Then the reveal (NEON.NoticeDelay = 9: it turns angry as the tip starts) and the tip.
	-- Was 10 s, now 11.6 s.
	NeonIntro = {
		Quiet = true,
		Shots = join(origin("OriginNeon", {
			{ 1.6, V3(-10, 6, -32), V3(-8, 8, -27), V3(0, 16, 0) },
			{ 1.6, V3(4, 14, -15), V3(3, 15, -12.5), V3(0, 15, -6), nil, 55 },
			{ 1.6, V3(-12, 19, -17), V3(-10, 20, -14), V3(0, 21, 0) },
			{ 1.6, V3(0, 4, -42), V3(0, 6, -35), V3(0, 20, 0) },
		}), {
			shot(Vector3.new(-16, 17, -28), Vector3.new(-10, 20, -21), Vector3.new(0, 20, 0), 2.6, "A giant jelly! It eats the light.", "Juno (radio)"),
			shot(Vector3.new(16, 9, -16), Vector3.new(13, 8, -12), Vector3.new(10, 5, -2), 2.6, "Pull the switch. Hit the pink top!"),
		}),
	},
	-- Big Mardi wakes (FireBossService, Config FIRE_BOSSES.BigMardi). Anchor = the barn floor middle, -Z = the open
	-- doors. Origin first (7 s): the escaped lizard crawls into the dragon float in the flood, its eye opens behind the
	-- paper eye, the propane catches. Then the reveal, the wake (NoticeDelay 9.2) and the tip. Was 11 s, now 13.8 s.
	BigMardiIntro = {
		Quiet = true,
		Shots = join(origin("OriginMardi", {
			{ 1.7, V3(5, 0.9, 6), V3(3.5, 0.8, 3), V3(0, 0.6, -6), nil, 55 },
			{ 1.8, V3(-9, 4, 2), V3(-8, 4.5, -1), V3(0, 4, -12) },
			{ 1.7, V3(2.6, 7.6, -35), V3(2.2, 7.4, -33.6), V3(1.6, 7.2, -31), nil, 50 },
			{ 1.8, V3(16, 7, -8), V3(13, 6, -12), V3(0, 6, -26) },
		}), {
			shot(Vector3.new(-12, 5, -8), Vector3.new(-8, 6, -4), Vector3.new(0, 6, 0), 2.2, "A real lizard under the dragon!", "Juno (radio)"),
			shot(Vector3.new(0, 6, -14), Vector3.new(0, 7, -10), Vector3.new(0, 6, 2), 2.2, "LET THE GOOD TIMES BURN!", "Big Mardi", "Shake"),
			shot(Vector3.new(20, 7, -20), Vector3.new(24, 7, -16), Vector3.new(31, 5, -8), 2.4, "Dodge fire. Shut gas. Hit head!"),
		}),
	},
	-- Scorchbill wakes (FireBossService, Config FIRE_BOSSES.Scorchbill). Anchor = the fuel pad middle, -Z = toward town.
	-- Origin first (7 s): the heron snatches an iguana off the tank, fuel leaks into the glowing water, lightning, the
	-- wyvern rises out of the fire. Then the reveal, the wake (NoticeDelay 9.2) and the tip. Was 11 s, now 13.8 s.
	ScorchbillIntro = {
		Quiet = true,
		Shots = join(origin("OriginScorch", {
			{ 1.7, V3(12, 17, -2), V3(9, 16, -7), V3(0, 15, -20) },
			{ 1.8, V3(-6, 1.2, -2), V3(-5, 1.6, -5), V3(0, 1, -14) },
			{ 1.7, V3(-26, 11, 16), V3(-22, 10, 12), V3(0, 12, -20) },
			{ 1.8, V3(5, 4, -4), V3(4, 5, -7), V3(0, 16, -20) },
		}), {
			shot(Vector3.new(8, 20, 2), Vector3.new(5, 21, 8), Vector3.new(0, 20, 21), 2.2, "A heron... with lizard scales?", "Juno (radio)"),
			shot(Vector3.new(0, 14, -6), Vector3.new(0, 16, 0), Vector3.new(0, 19, 21), 2.2, "SKRAAA! Cleared to BURN!", "Scorchbill", "Shake"),
			shot(Vector3.new(-20, 6, -40), Vector3.new(-24, 6, -36), Vector3.new(-29, 3, -29), 2.4, "She flies? Lights on! Hit chest!"),
		}),
	},
	-- Specimen X wakes (FireBossService, Config FIRE_BOSSES.SpecimenX). Anchor = the sandbar middle, -Z = toward town.
	-- Origin first (7 s): a saucer lifts core sample 14-C off Rig 7, the blob grows in the Hatchery tank, its eye opens,
	-- the glass cracks. Then the aliens at work, the wake (NoticeDelay 10.2) and the tip. Was 11.5 s, now 14 s.
	SpecimenXIntro = {
		Quiet = true,
		Shots = join(origin("OriginSpecX", {
			{ 1.7, V3(12, 5, 10), V3(9, 5, 6), V3(0, 8, -6) },
			{ 1.8, V3(-90, 5, 8), V3(-88, 5, 6), V3(-80, 6, -10) },
			{ 1.7, V3(-80, 7, -3), V3(-80, 6.6, -4.5), V3(-80, 6, -10), nil, 55 },
			{ 1.8, V3(-78, 6.3, -4.6), V3(-78.6, 6.4, -5.3), V3(-80, 6.2, -10), nil, 45 },
		}), {
			shot(Vector3.new(6, 9, 2), Vector3.new(4, 10, 6), Vector3.new(0, 9, 18), 2.2, "A dragon... in a tank!", "Juno (radio)"),
			shot(Vector3.new(0, 7, -6), Vector3.new(0, 9, -2), Vector3.new(0, 9, 14), 2.2, "SPECIMEN AWAKE!", "Lab Speaker", "Shake"),
			shot(Vector3.new(-16, 6, -6), Vector3.new(-14, 6, 0), Vector3.new(-7, 3, 12), 2.6, "It hits them too! Coolant, then the glow!"),
		}),
	},
	-- Big Sal's comeback (HoodBossService, Config HOOD_BOSS.Comeback): he drinks from his tank and gets back up.
	HoodBossRise = {
		Shots = {
			shot(Vector3.new(0, 10, -20), Vector3.new(0, 8, -13), Vector3.new(0, 7, 0), 2, "Sal drinks from his water tank...", "Big Sal"),
			shot(Vector3.new(-15, 5, -9), Vector3.new(-10, 13, -15), Vector3.new(0, 9, 0), 2, "He's back up! Hit the valve again!"),
		},
	},
	-- Big Lid wakes (BigLidService, Config BIG_LID). Anchor = the chest's spot on the deck (bottom middle), -Z = its
	-- front. Origin first (6.5 s): something knocks on the Lucky Gull's hull, glowing water pours in, a mimic oozes into
	-- the pay chest, the chest grows on the wreck. Then "just a chest" (NoticeDelay 8.5), MINE, the tip. Was 10.5 s, now 12.7 s.
	BigLid = {
		Quiet = true,
		Shots = join(origin("OriginBigLid", {
			{ 1.6, V3(4, 4, 6), V3(3, 3.5, 3), V3(0, 1.5, -6) },
			{ 1.6, V3(-4, 2.4, -1), V3(-3.5, 2.6, -2.5), V3(-7, 2, -8) },
			{ 1.7, V3(2.2, 0.9, -1), V3(1.6, 0.9, -2.6), V3(0, 1, -6), nil, 55 },
			{ 1.6, V3(176, 10, 40), V3(180, 9, 36), V3(200, 6, 22) },
		}), {
			shot(Vector3.new(7, 6, -17), Vector3.new(5, 6, -13), Vector3.new(0, 4, 0), 2, "Just an old chest... right?"),
			shot(Vector3.new(0, 7, -21), Vector3.new(0, 8, -16), Vector3.new(0, 6, 0), 2.2, "MINE! ALL MINE!", "Big Lid", "Shake"),
			shot(Vector3.new(-11, 11, -19), Vector3.new(-8, 10, -15), Vector3.new(0, 4, 0), 2, "Dodge red. Hit the glowing keyhole!"),
		}),
	},
	-- Old Toot surfaces in a big raider nest (OldTootService, Config OLD_TOOT). Anchor = the nest heart at the sea line,
	-- -Z = toward the crew raft. Origin (story.md "Old Toot", 4.6 s): Tootsie pushes barge 7 out, the flood rolls her
	-- under, she wakes on the glowing bottom with a face. Then he pops up (OLD_TOOT.RiseAt 4.4, NoticeDelay 6.6) and the
	-- tip. Was 6.5 s, now 8.4 s.
	OldToot = {
		Quiet = true,
		Shots = join(origin("OriginToot", {
			{ 1.6, V3(-26, 6, 4), V3(-24, 5, -2), V3(0, 3, -18) },
			{ 1.6, V3(18, 4, -4), V3(16, 2.5, -8), V3(0, 0, -14) },
			{ 1.4, V3(3, -20, -28), V3(1.5, -20.5, -25), V3(0, -20.5, -14), nil, 55 },
		}), {
			shot(Vector3.new(0, 6, -30), Vector3.new(0, 7, -24), Vector3.new(0, 4, 0), 2, "OLD TOOT! The raiders' tugboat!", "Old Toot", "Shake"),
			shot(Vector3.new(-14, 12, -30), Vector3.new(-10, 11, -26), Vector3.new(0, 5, 0), 1.8, "Dodge red. Hit the glowing stack!"),
		}),
	},
	-- Act I boss beaten: the board goes dark and sinks.
	-- The board goes dark; under the sea it sinks into the deep while the Deepwell badge floats up past you (story.md
	-- §6 "Underwater shots"); then your crew cheers on the raft. The landmark starts to sink at SinkAt (BossService).
	BossWin1 = {
		SinkAt = 2.5,
		Shots = {
			shot(Vector3.new(-30, 20, 40), Vector3.new(-10, 14, 50), Vector3.new(0, 26, 114), 2.5, "It's dark! The scoreboard goes out."),
			withSet(shot(Vector3.new(-50, -11, 38), Vector3.new(-42, -15, 50), Vector3.new(-10, -20, 96), 3.5, "It sinks deep. A badge floats up!"), "BadgeRise", Vector3.new(-30, 0, 100), 70),
			withSet(shot(Vector3.new(4, 9, -19), Vector3.new(1.5, 8, -15), Vector3.new(0, 3.5, -5), 3, "Scoreboard down! Next: day 100!", "Juno (radio)"), "CrewCheer", Vector3.new(0, 0, -5), 60),
		},
	},
	-- Day 100 boss intro (story.md "Day 100 boss"). Anchor = the water tower's Anchor (raft core); the tower stands at
	-- +Z ~122, Iggy Rex waits on its tank (Perch) and jumps down to +Z ~80 when the fight starts.
	-- Origin (8 s): Rex goes down the drain pipe to shut the valve, the glowing water fills it with him, the iguanas and
	-- the crabs, they float together, then the lizard-man climbs the tower. Then the reveal and the tip. Was 10.5 s, now 13.4 s.
	Iggy = {
		Quiet = true,
		Shots = join(origin("OriginIggy", {
			{ 1.8, V3(2, 5, -12), V3(1.5, 5, -26), V3(0, 3, -42) },
			{ 1.6, V3(3.5, 4.5, -35), V3(2.8, 4.3, -36.2), V3(0, 4, -40), nil, 55 },
			{ 1.6, V3(-4, 3, -40.5), V3(-3.6, 3.4, -39.6), V3(0, 4, -10) },
			{ 1.5, V3(6, 5, -30), V3(-6, 6, -31), V3(0, 5, -35) },
			{ 1.5, V3(190, 3, 40), V3(192, 5, 34), V3(200, 24, 0) },
		}), {
			shot(Vector3.new(16, 52, 50), Vector3.new(12, 56, 60), Vector3.new(0, 66, 108), 2.6, "IGGY REX! Half lizard, half crab... half man?!"),
			withSet(shot(Vector3.new(5, 7.5, -15), Vector3.new(3, 6.8, -12), Vector3.new(0, 30, 90), 2.8, "Jump the tail! Hit the glowing throat!", "Juno (radio)"), "CrewReady", Vector3.new(0, 0, -5)),
		}),
	},
	-- Iggy Rex beaten: he shrinks (BossService), the lizard and crab fall away and Rex the pipe man sits on your raft
	-- edge, tired. His line is the Act I clue; then the crew cheers.
	BossWinIggy = {
		SinkAt = 7,
		Shots = {
			shot(Vector3.new(-26, 18, 30), Vector3.new(-18, 12, 44), Vector3.new(0, 16, 80), 2.5, "He's shrinking!"),
			withSet(shot(Vector3.new(-6, 6, 1), Vector3.new(-4, 5, 4), Vector3.new(0, 3, 9), 2.5, "It's Rex, the pipe man! A man again!"), "RexSits", Vector3.new(0, 0, 9), 55),
			withSet(shot(Vector3.new(3, 5, 3), Vector3.new(2, 4.6, 5), Vector3.new(0, 3.6, 9), 4.5, "We drilled too deep. Get to the Last City and tell them.", "Rex"), "RexSits", Vector3.new(0, 0, 9), 50),
			withSet(shot(Vector3.new(4, 9, -19), Vector3.new(1.5, 8, -15), Vector3.new(0, 3.5, -5), 2.5, "YOU DID IT! Day 100!", "Juno (radio)"), "CrewCheer", Vector3.new(0, 0, -5), 60),
		},
	},
	-- After the day 100 win, the captain's choice (SaveService.onRunChoice). Anchor = the crew raft, -Z = east.
	RunLeave = { -- KEEP GOING: the way east is open
		Shots = {
			shot(Vector3.new(34, 26, 44), Vector3.new(24, 20, 26), Vector3.new(0, 4, -60), 2.5, "The way east is open!"),
			shot(Vector3.new(-8, 9, -34), Vector3.new(-4, 10, -52), Vector3.new(0, 3, 0), 3, "You made it out. Keep sailing east!", "Juno (radio)"),
			withSet(shot(Vector3.new(0, 10, 20), Vector3.new(0, 12, 22), Vector3.new(0, 0, -40), 2, "ACT II: DOWNTOWN", "Coming next"), "Black", Vector3.new(0, 0, 0)),
		},
	},
	RunStay = { -- BACK TO DOCK: Captain Lou tows you home
		Shots = {
			shot(Vector3.new(-30, 14, -20), Vector3.new(-26, 12, 0), Vector3.new(0, 3, 0), 3.5, "I'll tow you home, {kid}.", "Captain Lou"),
			shot(Vector3.new(30, 30, 40), Vector3.new(36, 34, 56), Vector3.new(0, 0, 0), 3.5, "Sunny Bay is safe. For now."),
			withSet(shot(Vector3.new(0, 10, 20), Vector3.new(0, 12, 22), Vector3.new(0, 0, -40), 2, "Back to the Dock!"), "Black", Vector3.new(0, 0, 0)),
		},
	},
	-- Alien night arrival (AlienService.run, story.md 4e). Anchor = the crew raft, -Z facing the mothership (430 studs
	-- out, 175 up). Times match Config.ALIENS: mother 5 s, saucers out + glide 5 s, circle 3 s, first drop 3 s.
	AlienArrive = {
		Shots = {
			shot(Vector3.new(8, 5, 16), Vector3.new(5, 6, 12), Vector3.new(0, 190, -430), 5, "A mothership is coming!"),
			shot(Vector3.new(22, 10, 30), Vector3.new(26, 16, 20), Vector3.new(0, 70, -190), 5, "Three saucers fly out!"),
			shot(Vector3.new(-75, 55, 45), Vector3.new(-55, 60, -55), Vector3.new(0, 28, 0), 3, "They circle our raft!"),
			withSet(shot(Vector3.new(18, 13, 22), Vector3.new(13, 10, 15), Vector3.new(0, 12, 0), 3, "First alien drops! Hit it!"), "CrewScared", Vector3.new(0, 0, 8)),
		},
	},
} :: { [string]: Def }

-- Story cutscenes (StoryService). Words come from Config `-- Story` (STORY_INTRO_PANELS, STORY_RADIO), so a wording
-- change needs no code here. Anchor = the crew raft, turned so -Z points "east" (the way the crew sails).
do
	local Config = require(script.Parent:WaitForChild("Config")) :: any

	-- Seconds to read a caption: by length, between STORY_CUTSCENE_MIN_SHOT and STORY_CUTSCENE_MAX_SHOT.
	local function readTime(text: string): number
		return math.clamp(#text / Config.STORY_CUTSCENE_READ_SPEED, Config.STORY_CUTSCENE_MIN_SHOT, Config.STORY_CUTSCENE_MAX_SHOT)
	end

	local V = Vector3.new
	-- The opening (Config.STORY_OPENING): scenes on stages (a Place, or a spot round your raft; the dry town before the
	-- flood is built high above the sea), then your raft today; the last frame is where you stand when it ends (or when
	-- you skip). Anchor -Z = east (StoryService).
	local Places = require(script.Parent:WaitForChild("Places")) :: any
	local TownWide = require(script.Parent:WaitForChild("TownWide")) :: any
	local toAnchor = CFrame.lookAt(Vector3.zero, Places.EAST)
	local function placeAt(name: string?): Vector3?
		for _, entry in Places.List() do
			if entry.Name == name then
				return toAnchor:VectorToObjectSpace(Places.Offset(entry.Bearing, entry.Distance))
			end
		end
		return nil
	end
	local you = toAnchor:VectorToObjectSpace(Config.RAFT_CORE_SPAWN_OFFSET) -- where you appear on the raft
	local intro: { Shot } = {}
	-- Cam = { from, to, look [, lookTo] } in stage space: with lookTo the camera pans while it moves (tracking).
	type SceneShot = { T: number, Cam: { Vector3 }?, Text: string?, Speaker: string?, Fov: number?, Fx: string?, Id: string?, Cast: string?, SayAt: number?, Silent: boolean?, Line: string?, Say: string? }
	type Scene = { Place: string?, Offset: Vector3?, Face: Vector3?, Set: string?, SetCam: boolean?, Fx: string?, Speaker: string?, Shots: { SceneShot } }
	local scenes = Config.STORY_OPENING :: { Scene }
	for i, scene in scenes do
		local last = i == #scenes
		local at: Vector3, stage: CFrame
		if last then
			-- Your raft today: the stage is your spawn spot, -z = east (the way you sail).
			at = you
			stage = CFrame.lookAt(you, you + V(0, 0, -1))
		else
			-- The stage faces out to sea: away from the raft, unless the scene says (Face, anchor space).
			at = (placeAt(scene.Place) or you) + (scene.Offset or Vector3.zero)
			local out = scene.Face or Vector3.new(at.X, 0, at.Z)
			if out.Magnitude < 1 then
				out = V(0, 0, -1)
			end
			stage = CFrame.lookAt(at, at + out.Unit)
		end
		local list: { Shot } = {}
		for j, sh in scene.Shots do
			if last and j == #scene.Shots then
				break -- the last shot of the movie is the title card + the game camera (below)
			end
			local cam = sh.Cam or { V(-10, 8, 16), V(-6, 6, 11), V(0, 3, 0) }
			if scene.Set == "Town" then -- the wide street (TownWide): cameras move with the town
				local wide = {}
				for k, v in cam do
					wide[k] = TownWide.P(v)
				end
				cam = wide
			end
			local s = shot(stage * cam[1], stage * cam[2], stage * cam[3], sh.T, sh.Text, sh.Speaker or scene.Speaker, sh.Fx or scene.Fx)
			if cam[4] then
				s.To = CFrame.lookAt(stage * cam[2], stage * cam[4])
				s.Focus = stage * cam[4]
			end
			s.Fov = sh.Fov
			s.SetCam, s.ShotId, s.Cast, s.SayAt, s.Silent, s.Line, s.Say = scene.SetCam, sh.Id, sh.Cast, sh.SayAt, sh.Silent, sh.Line, sh.Say
			table.insert(list, s)
		end
		if last then
			-- A title card like a film, then down behind you: the last frame is the game camera.
			local fin = scene.Shots[#scene.Shots]
			if Config.GAME_TITLE then
				table.insert(list, shot(V(0, 40, 90), V(0, 70, 140), V(0, 0, 0), 2.5, Config.GAME_TITLE, Config.GAME_TITLE_TAGLINE))
			end
			table.insert(list, shot(you + V(8, 9, 20), you + V(0, 6, 14), you + V(0, 2.5, 0), math.max(fin.T, 4.5), fin.Text, fin.Speaker or scene.Speaker))
			list[#list].Line, list[#list].Cast, list[#list].Say = fin.Line, fin.Cast, fin.Say
		end
		-- The scene's set is built on its first shot and lives over all of them (marks = when each shot starts).
		local total, marks = 0, {}
		for _, s in list do
			table.insert(marks, total)
			total += s.Duration
		end
		for j, s in list do
			if j == 1 then
				s.Set, s.At, s.Stage, s.SetSeconds, s.Marks = scene.Set, at, stage, total, marks
			else
				s.SetKeep = true
			end
			table.insert(intro, s)
		end
	end
	Cutscenes.Defs.Intro = { Shots = intro, Music = Config.CUTSCENE_INTRO_MUSIC, Quiet = true }

	-- Every run after the first (StoryService, Config.CUTSCENE_SKIP_HOLD note): 6 seconds. Your raft and Juno's
	-- line, the title card, then down behind you. No set to build: you already stand on your raft.
	local juno = scenes[#scenes].Shots[1]
	local short: { Shot } = {
		shot(V(-30, 42, 70), V(-20, 30, 52), V(0, 0, 0), 3, juno.Text, juno.Speaker), -- Mom on the radio (was Juno)
	}
	short[1].Line, short[1].Cast, short[1].Say = juno.Line, juno.Cast, juno.Say -- her recorded take here too (Config.CINEMA.Voice)
	if Config.GAME_TITLE then
		table.insert(short, shot(V(0, 40, 90), V(0, 70, 140), V(0, 0, 0), 2, Config.GAME_TITLE, Config.GAME_TITLE_TAGLINE))
	end
	table.insert(short, shot(you + V(8, 9, 20), you + V(0, 6, 14), you + V(0, 2.5, 0), if Config.GAME_TITLE then 1.5 else 3.5, "Sail east!"))
	Cutscenes.Defs.IntroShort = { Shots = short, Music = Config.CUTSCENE_INTRO_MUSIC }

	-- ActII..ActV: the raft from above with the Act's title, the radio log while looking east, then what to do next (Next).
	local ROMAN = { "I", "II", "III", "IV", "V" }
	for act, beat in Config.STORY_RADIO :: { [number]: Beat } do
		local roman = ROMAN[act]
		if roman then
			local shots = {
				shot(V(0, 70, 90), V(0, 40, 55), V(0, 0, 0), 2, `ACT {roman}`, beat.Title),
				shot(V(-14, 8, 22), V(14, 11, 18), V(0, 8, -300), readTime(beat.Text), beat.Text, Config.STORY_RADIO_SPEAKER),
			}
			if beat.Next then -- last caption = what to do next (story.md "Evidence")
				local nextShot = shot(V(0, 18, 34), V(0, 26, 50), V(0, 6, -200), readTime(beat.Next), beat.Next, "What now")
				nextShot.CaptionCrew = (beat :: any).NextCrew -- a crew hears it as a crew (story.md "Crews that meet at sea")
				table.insert(shots, nextShot)
			end
			Cutscenes.Defs["Act" .. roman] = { Shots = shots }
		end
	end
end

-- Fin's intro (FinService, story.md §4b "Fin"). Anchor = the pool centre at the water, -Z = toward the raft. He
-- circles fin-up, waves his tail (shot 2), spins (shot 3); the fight starts as it ends.
-- Origin first (6.6 s, story.md "Fin"): the surge carries a young shark up Palm Street and over the fence into the
-- pool; the water drops and he is trapped; at night the pool glows and he grows. Was 8.8 s, now 11.2 s.
Cutscenes.Defs.Fin = {
	Quiet = true,
	Shots = join(origin("OriginFin", {
		{ 1.6, V3(-8, 3.5, -1), V3(-6, 3.8, -3), V3(0, 2, -22) },
		{ 1.6, V3(8, 1.5, 12), V3(7, 2, 10), V3(0, 3, -2) },
		{ 1.7, V3(0, 14, 16), V3(2, 13, 13), V3(0, 0, 5) },
		{ 1.7, V3(-7, 0.8, 6), V3(-5.5, 1.2, 6.5), V3(0, -0.4, 5), nil, 55 },
	}), {
		shot(Vector3.new(7, 4, -15), Vector3.new(5, 3.5, -11), Vector3.new(0, 1, 0), 2.4, "Ta-daa! I'm Fin! My pool!", "Fin"),
		shot(Vector3.new(-14, 10, -22), Vector3.new(-9, 8, -16), Vector3.new(0, 0, 0), 2.2, "Net him ⚓. Hit the pink gill!"),
	}),
}

-- Glowjaw's intro (new with a/boss-origins; NightHunterService plays it the first night a player meets one, once per
-- visit). Origin (6.6 s, story.md §4d): the eel comes out of the Deepwell pipe, its lure turns into a lantern, a lone
-- swimmer heads for a light far off, the light goes out. Then at your raft (anchor = the raft at the sea line, -Z =
-- where it comes from): the "lantern" on the water, the tip. 11.4 s.
Cutscenes.Defs.Glowjaw = {
	Quiet = true,
	Shots = join(origin("OriginGlowjaw", {
		{ 1.6, V3(8, 4, 10), V3(6, 5, 6), V3(0, 4, -8) },
		{ 1.7, V3(3, 7.5, 22), V3(1.6, 7, 18.5), V3(0, 6.5, 13), nil, 50 },
		{ 1.6, V3(302, 41.6, 6), V3(301.5, 41.3, 2), V3(300, 41, -60), nil, 50 },
		{ 1.7, V3(296, 30, -56), V3(297, 31, -60), V3(300, 38, -82) },
	}), {
		(function(): Shot
			local s = shot(Vector3.new(6, 6, 8), Vector3.new(4, 5.5, 5), Vector3.new(0, 1, -26), 2.6, "A light on the water... not a boat!")
			s.Set, s.At, s.SetSeconds, s.Marks = "GlowjawNear", Vector3.new(0, 0, -26), 4.8, { 0, 2.6 }
			return s
		end)(),
		(function(): Shot
			local s = shot(Vector3.new(-8, 8, 12), Vector3.new(-6, 7, 9), Vector3.new(0, 1, -22), 2.2, "Stay in the light! Hit it!")
			s.SetKeep = true
			return s
		end)(),
	}),
}

-- Big Yellow's intro (BigYellowService, story.md "Big Yellow"). Anchor = the ground under the middle of the bus,
-- -Z = its front. Wide on the parked bus as its headlights come on, close on the crab face and claw under the hood
-- (it honks), then round the back: the emergency door is where to hit. The fight starts as it ends.
-- Origin first (7 s, story.md "Big Yellow"): the surge brings the little crabs ashore, one drinks the glowing water, it
-- outgrows a can, a bucket, a car door, and at night Bus 7 lurches up with its headlights on. Was 8.8 s, now 11.2 s.
Cutscenes.Defs.BigYellow = {
	Quiet = true,
	Shots = join(origin("OriginBigYellow", {
		{ 1.6, V3(2, 0.9, 4), V3(1.4, 0.7, 2), V3(0, 0.3, -4), nil, 55 },
		{ 1.3, V3(-17.5, 1.6, 2), V3(-18, 1.3, 0.6), V3(-20, 0.6, -3), nil, 55 },
		{ 1.3, V3(-37, 3.2, 4.5), V3(-38, 2.7, 3), V3(-40, 1.4, -3) },
		{ 1.3, V3(25, 4.5, 5), V3(24, 4, 3.2), V3(20, 2.2, -3) },
		{ 1.5, V3(48, 4, -38), V3(50, 4.5, -35), V3(60, 4, -20) },
	}), {
		shot(Vector3.new(6, 6, -30), Vector3.new(4, 5, -25), Vector3.new(0, 4, -15), 2.2, "It's a giant hermit crab!", "Lil Kev"),
		shot(Vector3.new(14, 9, 30), Vector3.new(10, 8, 25), Vector3.new(0, 5, 13), 2, "Dodge the charge. Hit the back door!"),
	}),
}

-- Rescued helpers (CampService, story.md "Trapped helpers"): "Rescue<Name without spaces>", two short shots. Anchor =
-- the helper's feet, turned so the helper faces anchor -Z (the camera starts in front of the face).
do
	local Config = require(script.Parent:WaitForChild("Config")) :: any
	local V = Vector3.new
	for _, h in Config.CAMP.Helpers do
		local id = "Rescue" .. string.gsub(h.Name, "[^%w]", "")
		Cutscenes.Defs[id] = {
			Shots = {
				shot(V(1.8, 3.8, -9), V(0.8, 3.4, -7.2), V(0, 2.6, 0), 2.2, `I'm {h.Name}! Thank you!`, h.Name),
				shot(V(-9, 6, -8), V(-6, 4.5, -10), V(0, 2, 0), 2.4, h.Job or "See you at the raft!", h.Name),
			},
		}
	end
end

-- Total length of a cutscene in seconds (0 if the id is unknown).
-- The update bosses (held: UpdateBossService only plays these when Config.UPDATE_BOSSES is on; story.md "The update
-- bosses"). Origin<Id>: 4 acted shots, no words (works muted): the animal as it was, the purple water, the animal
-- growing on screen (shake), the reveal. Sets "UB_<Id>_1..4" are built by UpdateBosses.client. Intro<Id>: the short
-- fight intro, one 4-word line. Anchor = the boss's home (feet), -Z = its front (toward the raft).
do
	local V = Vector3.new
	local SIZE = { Gulp = 1.0, Pelly = 1.0, PuttPutt = 1.0, BigRed = 0.9, Cartzilla = 0.9, Keeper = 0.6 }
	for id, k in SIZE do
		local Z = V(0, 0, 0)
		Cutscenes.Defs["Origin" .. id] = {
			Shots = {
				withSet(shot(V(-26, 12, -34) * k, V(-20, 9, -27) * k, V(0, 2, 0) * k, 3), "UB_" .. id .. "_1", Z),
				withSet(shot(V(7, 3, -9) * k, V(5, 2.4, -7) * k, V(0, 1.5, 0) * k, 3), "UB_" .. id .. "_2", Z, 50),
				withSet(shot(V(0, 2, -16) * k, V(0, 4, -24) * k, V(0, 5, 0) * k, 3.6, nil, nil, "Shake"), "UB_" .. id .. "_3", Z),
				withSet(shot(V(22, 22, -52) * k, V(15, 27, -62) * k, V(0, 8, 0) * k, 3), "UB_" .. id .. "_4", Z),
			},
		}
		Cutscenes.Defs["Intro" .. id] = {
			Shots = {
				shot(V(-10, 5, -26) * k, V(-7, 6, -20) * k, V(0, 6, 0) * k, 2.4, nil, nil, "Shake"),
				shot(V(14, 8, -30) * k, V(10, 7, -24) * k, V(0, 3, 0) * k, 2.6, "Dodge red. Hit the glow!"),
			},
		}
	end
end

function Cutscenes.Length(id: string): number
	local def = Cutscenes.Defs[id]
	if not def then
		return 0
	end
	local total = 0
	for _, s in def.Shots do
		total += s.Duration
	end
	return total
end

return Cutscenes
