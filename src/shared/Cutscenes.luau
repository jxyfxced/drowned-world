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
	FovTo: number?, -- optional end lens (field of view, degrees); default pushes in gently from Fov
	Ease: string?, -- camera curve: "Sine" (default) | "Quad" | "Out" | "Continuous" (Cutscene.client)
	Transition: string?, -- transition INTO this shot: "Cut" | "Glide" | "Dip" (Cutscene.client)
	Sway: number?, -- organic handheld micro-sway multiplier (0 = locked-off, 1 = full breathing)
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

-- Optional cinematography tuning on a Shot (lens push/pull, easing curve, cut transition, micro-sway).
local function cine(s: Shot, fov: number?, fovTo: number?, ease: string?, transition: string?, sway: number?): Shot
	if fov ~= nil then
		s.Fov = fov
	end
	if fovTo ~= nil then
		s.FovTo = fovTo
	end
	if ease ~= nil then
		s.Ease = ease
	end
	if transition ~= nil then
		s.Transition = transition
	end
	if sway ~= nil then
		s.Sway = sway
	end
	return s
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
			cine(shot(Vector3.new(14, 5, -20), Vector3.new(12, 6, -18), Vector3.new(-10, 44, 0), 2.2, "Air drop coming!"), 66, 63, "Sine"),
			cine(shot(Vector3.new(-14, 6, -18), Vector3.new(-10, 5, -14), Vector3.new(0, 12, 0), 3.3, "Supplies! Open the crate."), 58, 56, "Out", "Cut"),
		},
	},
	-- Seamless Boss Reveal Cutscenes (~3.6s max): Wide Establishing -> motivated 45°+ Tight Low-Angle Hero Cut, then right into combat.
	Boss1 = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(44, 28, -36), Vector3.new(36, 24, -26), Vector3.new(0, 18, 55), 1.9, "SHELLBACK RISES!", "Shellback"), 66, 64, "Sine"),
			cine(shot(Vector3.new(-24, 10, -4), Vector3.new(-12, 11, -14), Vector3.new(0, 20, 55), 1.7, "Watch its charge-up — aim for the head!"), 54, 56, "Out", "Cut"),
		},
	},
	HoodBoss = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(24, 15, -24), Vector3.new(20, 13.5, -20), Vector3.new(0, 8, 0), 1.9, "HEY! Nobody takes my crates!", "Big Sal"), 66, 64, "Sine"),
			cine(shot(Vector3.new(-11, 5.5, -13), Vector3.new(-7, 6.5, -12), Vector3.new(0, 10, 0), 1.7, "Interrupt his wind-up to stagger him!"), 54, 52, "Out", "Cut"),
		},
	},
	-- Tight, seamless 2-shot pre-fight boss encounter cutscenes (~3.8s):
	-- Shot 1 = Wide Establishing lair/emergence -> Shot 2 = motivated 65°+ Low-Angle Hero Cut into combat.
	NeonIntro = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(-24, 16, -26), Vector3.new(-19, 18, -22), Vector3.new(0, 20, 0), 2.0, "The blinking mall sign woke a giant jelly!", "Juno (radio)"), 68, 65, "Sine"),
			cine(shot(Vector3.new(14, 9, -15), Vector3.new(10, 11, -13), Vector3.new(0, 19, 0), 1.8, "Pull the switch and strike when it's exposed!"), 54, 56, "Out", "Cut"),
		},
	},
	BigMardiIntro = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(-16, 9, -16), Vector3.new(-13, 8, -13), Vector3.new(0, 6, 0), 1.9, "A giant lizard crawled inside the dragon float!", "Juno (radio)"), 66, 64, "Sine"),
			cine(shot(Vector3.new(9, 4.2, -10), Vector3.new(6.5, 4.8, -8.5), Vector3.new(0, 7, 1), 1.9, "LET THE GOOD TIMES BURN!", "Big Mardi", "Shake"), 52, 50, "Out", "Cut"),
		},
	},
	ScorchbillIntro = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(18, 24, -4), Vector3.new(14, 22, 0), Vector3.new(0, 19, 21), 1.9, "The fuel leak mutated the airstrip heron!", "Juno (radio)"), 66, 64, "Sine"),
			cine(shot(Vector3.new(-11, 14, 7), Vector3.new(-8, 15, 9), Vector3.new(0, 20, 21), 1.9, "SKRAAA! Cleared to BURN!", "Scorchbill", "Shake"), 52, 50, "Out", "Cut"),
		},
	},
	SpecimenXIntro = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(15, 13, -4), Vector3.new(12, 11.5, 0), Vector3.new(0, 9, 16), 1.9, "Core sample 14-C broke out of the hatchery tank!", "Juno (radio)"), 66, 64, "Sine"),
			cine(shot(Vector3.new(-9, 6.2, 5), Vector3.new(-6.5, 6.8, 7), Vector3.new(0, 9.5, 15), 1.9, "SPECIMEN AWAKE!", "Lab Speaker", "Shake"), 52, 50, "Out", "Cut"),
		},
	},
	-- Big Sal's comeback (HoodBossService, Config HOOD_BOSS.Comeback): he drinks from his tank and gets back up.
	HoodBossRise = {
		Shots = {
			cine(shot(Vector3.new(8, 9.5, -18), Vector3.new(6, 8.5, -14), Vector3.new(0, 7, 0), 1.9, "Sal drinks from his water tank...", "Big Sal"), 60, 58, "Sine"),
			cine(shot(Vector3.new(-10, 5.5, -11), Vector3.new(-8, 7.5, -10), Vector3.new(0, 9.5, 0), 1.8, "He's back up — finish him!"), 54, 52, "Out", "Cut"),
		},
	},
	BigLid = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(13, 9, -20), Vector3.new(10, 8, -17), Vector3.new(0, 4, 0), 1.9, "Something oozed into the Lucky Gull's pay chest..."), 65, 63, "Sine"),
			cine(shot(Vector3.new(-9, 3.8, -11), Vector3.new(-7, 4.5, -9.5), Vector3.new(0, 5.5, 0), 1.9, "MINE! ALL MINE!", "Big Lid", "Shake"), 52, 50, "Out", "Cut"),
		},
	},
	OldToot = {
		Quiet = true,
		Shots = {
			cine(shot(Vector3.new(-22, 12, -32), Vector3.new(-17, 10.5, -27), Vector3.new(0, 5, 0), 1.9, "Tootsie sank in the flood... and woke up angry."), 66, 64, "Sine"),
			cine(shot(Vector3.new(14, 5.5, -18), Vector3.new(10.5, 6.2, -15), Vector3.new(0, 6, 0), 1.9, "OLD TOOT! The raiders' tugboat!", "Old Toot", "Shake"), 54, 52, "Out", "Cut"),
		},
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
		Shots = {
			cine(shot(Vector3.new(36, 48, 36), Vector3.new(28, 52, 44), Vector3.new(0, 62, 108), 2.0, "IGGY REX! Half lizard, half crab... half man?!"), 68, 65, "Sine"),
			cine(shot(Vector3.new(-24, 24, 48), Vector3.new(-18, 22, 42), Vector3.new(0, 44, 100), 1.9, "Watch the tail sweep — aim for the head!", "Juno (radio)"), 56, 58, "Out", "Cut"),
		},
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
	-- FULL original game-start story intro cutscene (Config.STORY_OPENING): never trimmed!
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
			-- Continuous radio push-in shots: keep velocity & lens continuous across caption beats (zero stop-start or FOV pop).
			local contCount = #list
			if contCount > 1 then
				for k, cs in list do
					local baseFov = cs.Fov or 60
					cs.Fov = baseFov - (k - 1) * 1.2
					cs.FovTo = baseFov - k * 1.2
					cs.Ease = "Continuous"
					if k > 1 then
						cs.Transition = "Glide"
					end
				end
			end
			-- A title card like a film (motivated 65°+ eastern ocean aerial sweep, never a same-axis zoom-out),
			-- then a clean cut to medium right-rear settling smoothly behind you into the game camera.
			local fin = scene.Shots[#scene.Shots]
			if Config.GAME_TITLE then
				table.insert(list, cine(shot(V(52, 34, 24), V(44, 38, -6), V(0, 4, -20), 2.5, Config.GAME_TITLE, Config.GAME_TITLE_TAGLINE), 68, 66, "Sine", "Cut", 0.35))
			end
			table.insert(list, cine(shot(you + V(13, 7.5, 11), you + V(0, 6, 14), you + V(0, 2.5, 0), math.max(fin.T, 4.5), fin.Text, fin.Speaker or scene.Speaker), 58, 64, "Out", "Cut"))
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

	-- Every run after the first (StoryService, Config.CUTSCENE_SKIP_HOLD note): 6 seconds. Wide establishing raft ->
	-- motivated 60°+ eastern horizon title sweep -> medium right-rear settling behind you (zero zoom ping-pong).
	local juno = scenes[#scenes].Shots[1]
	local short: { Shot } = {
		cine(shot(V(-36, 36, 56), V(-24, 28, 44), V(0, 2, 0), 3, juno.Text, juno.Speaker), 64, 61, "Sine"), -- Mom on the radio (was Juno)
	}
	short[1].Line, short[1].Cast, short[1].Say = juno.Line, juno.Cast, juno.Say -- her recorded take here too (Config.CINEMA.Voice)
	if Config.GAME_TITLE then
		table.insert(short, cine(shot(V(46, 26, 18), V(38, 28, -8), V(0, 4, -22), 2, Config.GAME_TITLE, Config.GAME_TITLE_TAGLINE), 66, 64, "Sine", "Cut", 0.35))
	end
	table.insert(short, cine(shot(you + V(12, 7, 10), you + V(0, 6, 14), you + V(0, 2.5, 0), if Config.GAME_TITLE then 1.5 else 3.5, "Sail east!"), 58, 65, "Out", "Cut"))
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
		cine(shot(Vector3.new(-15, 10, -21), Vector3.new(-12, 8.5, -17), Vector3.new(0, 1, 0), 2.4, "Ta-daa! I'm Fin! My pool!", "Fin"), 66, 64, "Sine", "Dip"),
		cine(shot(Vector3.new(9, 3.6, -11), Vector3.new(6.5, 3.2, -9), Vector3.new(0, 1, 0), 2.2, "Net him ⚓. Hit the pink gill!"), 54, 52, "Out", "Cut"),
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
			local s = cine(shot(Vector3.new(10, 8, 12), Vector3.new(7, 7, 8), Vector3.new(0, 1, -26), 2.6, "A light on the water... not a boat!"), 66, 64, "Sine", "Dip")
			s.Set, s.At, s.SetSeconds, s.Marks = "GlowjawNear", Vector3.new(0, 0, -26), 4.8, { 0, 2.6 }
			return s
		end)(),
		(function(): Shot
			local s = cine(shot(Vector3.new(-9, 4.5, 4), Vector3.new(-6.5, 4, 1), Vector3.new(0, 1, -22), 2.2, "Stay in the light! Hit it!"), 55, 53, "Out", "Cut")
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

-- Frostbite Santa's origin & fight intro (SantaBossService, Frostbite Cove Snow Biome):
-- Origin (12.0s): Santa sneaks into a cozy Christmas Eve living room with presents -> cryo steam line bursts with
-- freezing sapphire mist -> Santa shields the gifts, grows into giant Frostbite Santa -> revealed on the icy cliff.
-- Then at Frostbite Cove (anchor = Santa's arena centre, -Z = toward the crew dock): dramatic reveal + weak-spot tip.
Cutscenes.Defs.OriginSanta = {
	Quiet = true,
	Shots = origin("OriginSanta", {
		{ 3.0, V3(8, 5.2, 8), V3(3, 4.6, 4.5), V3(2, 3.2, -5.5), V3(4, 3.2, -5.5), 58 },
		{ 2.8, V3(6.5, 3.0, 1.5), V3(3.8, 3.4, -1.0), V3(2.0, 2.2, -4.5), V3(3.5, 2.6, -5.0), 54 },
		{ 3.4, V3(0.5, 2.4, 3.2), V3(-2.5, 4.5, 6.2), V3(3.5, 4.2, -4.8), V3(3.5, 5.2, -4.8), 64 },
		{ 2.8, V3(-78, 7, -18), V3(-83, 9.5, -13), V3(-90, 5.5, 0), nil, 60 },
	}),
}
Cutscenes.Defs.OriginSanta.Shots[2].Fx = "Shake"
Cutscenes.Defs.OriginSanta.Shots[3].Fx = "Shake"
Cutscenes.Defs.OriginSanta.Shots[4].Transition = "Dip"

Cutscenes.Defs.IntroSanta = {
	Quiet = true,
	Shots = {
		cine(shot(Vector3.new(-22, 11, -30), Vector3.new(-16, 9, -24), Vector3.new(0, 7, 0), 2.1, "FROSTBITE SANTA!", "Santa"), 66, 62, "Sine"),
		cine(shot(Vector3.new(14, 7.5, 18), Vector3.new(9, 8.2, 14), Vector3.new(0, 7.5, 2), 1.9, "Dodge the frozen gifts — hit his glowing ice pack!"), 54, 52, "Out", "Cut"),
	},
}

Cutscenes.Defs.Santa = {
	Quiet = true,
	Shots = join(Cutscenes.Defs.OriginSanta.Shots, Cutscenes.Defs.IntroSanta.Shots),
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
				cine(shot(V(-9, 5.5, -10), V(-6.5, 4.6, -8.5), V(0, 2.2, 0), 2.2, `I'm {h.Name}! Thank you!`, h.Name), 62, 60, "Sine"),
				cine(shot(V(2.4, 3.7, -8.2), V(1.4, 3.4, -6.8), V(0, 2.6, 0), 2.4, h.Job or "See you at the raft!", h.Name), 54, 52, "Out", "Cut"),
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
				withSet(shot(V(-18, 8, -44) * k, V(-10, 6, -26) * k, V(0, 5, 4) * k, 2.8), "UB_" .. id .. "_1", Z),
				withSet(shot(V(10, 4.5, -22) * k, V(6, 5, -14) * k, V(0, 6, 4) * k, 2.6), "UB_" .. id .. "_2", Z, 52),
				withSet(shot(V(0, 3.5, -20) * k, V(0, 5.5, -28) * k, V(0, 7, 2) * k, 3.0, nil, nil, "Shake"), "UB_" .. id .. "_3", Z),
				withSet(shot(V(18, 14, -36) * k, V(12, 16, -42) * k, V(0, 7, 0) * k, 2.6), "UB_" .. id .. "_4", Z),
			},
		}
		Cutscenes.Defs["Intro" .. id] = {
			Shots = {
				cine(shot(V(-22, 11, -30) * k, V(-17, 9.5, -25) * k, V(0, 6, 0) * k, 2.4, nil, nil, "Shake"), 66, 64, "Sine"),
				cine(shot(V(12, 4.8, -16) * k, V(9, 5.2, -13.5) * k, V(0, 4, 0) * k, 2.6, "Dodge red. Hit the glow!"), 54, 52, "Out", "Cut"),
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
