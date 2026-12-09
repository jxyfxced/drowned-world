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
	Speaker: string?,
	Fx: string?, -- "Past" | "Shake" | "Alert" (Cutscene.client): old-film colour, camera shake, red flash
	Focus: Vector3?, -- anchor-space point the lens focuses on (movie depth of field); shot() sets it to lookAt
	Set: string?, -- props/actors CutsceneSets (client) builds for this shot, e.g. "Party", "Wave"
	At: Vector3?, -- anchor-space spot the Set is built round (the place, or the look-at point)
}

export type Def = { Shots: { Shot }, Music: string? } -- Music: a sound id; default Config.CUTSCENE_MUSIC
type Beat = { Title: string, Text: string, Speaker: string?, Next: string? }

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
	-- Act I boss intro (story.md §4). Anchor = the stadium's Anchor (raft core); the scoreboard stands at +Z,
	-- camera spots from the stadium's CameraShot parts (map.md §8).
	Boss1 = {
		Shots = {
			shot(Vector3.new(0, 34, -118), Vector3.new(0, 30, -90), Vector3.new(0, 30, 114), 4, "Old stadium. Scoreboard stuck on MARCH 14."),
			shot(Vector3.new(-20, 22, 58), Vector3.new(-8, 18, 70), Vector3.new(0, 34, 114), 4, "That's no scoreboard. It's a mimic!", "Juno (radio)"),
			shot(Vector3.new(14, 6, -14), Vector3.new(6, 5, -8), Vector3.new(0, 40, 104), 4, "THE SCOREBOARD! Dodge red. Hit glowing boxes!"),
		},
	},
	-- Hood boss intro (story.md "Palmetto Courts"). Anchor = Big Sal's spot on his roof, facing the raft side (-Z).
	HoodBoss = {
		Shots = {
			shot(Vector3.new(-40, 26, -70), Vector3.new(-20, 18, -50), Vector3.new(0, 6, 0), 3, "Palmetto Courts. They stayed when the water came.", "Painted on the roof"),
			shot(Vector3.new(10, 9, -22), Vector3.new(4, 8, -16), Vector3.new(0, 8, 0), 3, "BIG SAL! \"Nobody takes my crates!\""),
			shot(Vector3.new(-8, 12, 14), Vector3.new(-4, 11, 10), Vector3.new(0, 8, 0), 3, "Dodge red. Hit the glowing valve!"),
		},
	},
	-- Big Sal's comeback (HoodBossService, Config HOOD_BOSS.Comeback): he drinks from his tank and gets back up.
	HoodBossRise = {
		Shots = {
			shot(Vector3.new(0, 10, -20), Vector3.new(0, 8, -13), Vector3.new(0, 7, 0), 2.5, "Sal drinks from his water tank...", "Big Sal"),
			shot(Vector3.new(-15, 5, -9), Vector3.new(-10, 13, -15), Vector3.new(0, 9, 0), 2.5, "He's back up! Hit the valve again!"),
		},
	},
	-- Act I boss beaten: the board goes dark and sinks.
	BossWin1 = {
		Shots = {
			shot(Vector3.new(-30, 20, 40), Vector3.new(-10, 14, 50), Vector3.new(0, 26, 114), 4, "It's dark! A Deepwell badge floats up."),
			shot(Vector3.new(0, 30, -60), Vector3.new(0, 40, -90), Vector3.new(0, 0, 0), 4, "Keep that badge. The harbor is safe!", "Juno (radio)"),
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
	-- The opening (Config.STORY_OPENING): the camera flies over the real drowned town (Places), then lands behind you
	-- on the raft, so the last frame is where you stand when it ends (or when you skip). Anchor -Z = east (StoryService).
	local Places = require(script.Parent:WaitForChild("Places")) :: any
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
	-- Camera moves when a beat has no Place: wide alert, skim the water, look east, title.
	local around = {
		{ V(0, 170, 140), V(0, 120, 70), V(0, 0, -120) }, -- high over the town: the alert
		{ V(-70, 3, -40), V(50, 3, -40), V(0, 1, -75) }, -- skimming the water: driftwood
		{ V(0, 10, 30), V(0, 16, 12), V(0, 12, -600) }, -- from behind the raft, looking east (the radio)
	}
	local intro: { Shot } = {}
	local beats = Config.STORY_OPENING :: { { Place: string?, Fx: string?, Speaker: string, Text: string, Set: string?, Hold: number?, Cam: { Vector3 }?, Near: boolean? } }
	local n = 0
	for i, beat in beats do
		local d = math.max(readTime(beat.Text), beat.Hold or 0)
		local at = placeAt(beat.Place)
		local before = #intro
		if i == #beats then
			-- Title card like a film, then down behind you: the last frame is the game camera.
			if Config.GAME_TITLE then
				table.insert(intro, shot(V(0, 40, 90), V(0, 70, 140), V(0, 0, 0), 3, Config.GAME_TITLE, Config.GAME_TITLE_TAGLINE))
			end
			table.insert(intro, shot(you + V(8, 9, 20), you + V(0, 6, 14), you + V(0, 2.5, 0), math.max(d, 4.5), beat.Text, beat.Speaker))
		elseif at and beat.Near then
			-- Close on you at the place (the actor stands at its centre).
			table.insert(intro, shot(at + V(-16, 9, 30), at + V(-8, 6, 18), at + V(0, 4, 0), d, beat.Text, beat.Speaker, beat.Fx))
		elseif at then
			local close = beat.Fx == "Shake"
			local from = at + (if close then V(45, 8, 35) else V(-20, 30, 110))
			local to = at + (if close then V(32, 9, 24) else V(-8, 20, 65))
			table.insert(intro, shot(from, to, at + V(0, 16, 0), d, beat.Text, beat.Speaker, beat.Fx))
		elseif beat.Cam then
			table.insert(intro, shot(beat.Cam[1], beat.Cam[2], beat.Cam[3], d, beat.Text, beat.Speaker, beat.Fx))
		else
			n += 1
			local m = around[math.min(n, #around)]
			table.insert(intro, shot(m[1], m[2], m[3], d, beat.Text, beat.Speaker, beat.Fx))
		end
		-- The beat's props go on its own shot (the last one added), built round the place or the look-at spot.
		local last = intro[#intro]
		if beat.Set and #intro > before then
			last.Set = beat.Set
			last.At = if at then at elseif i == #beats or beat.Set == "Radio" then you else last.Focus
		end
	end
	Cutscenes.Defs.Intro = { Shots = intro, Music = Config.CUTSCENE_INTRO_MUSIC }

	-- ActII..ActV: the raft from above with the Act's title, the radio log while looking east, then what to do next (Next).
	local ROMAN = { "I", "II", "III", "IV", "V" }
	for act, beat in Config.STORY_RADIO :: { [number]: Beat } do
		local roman = ROMAN[act]
		if roman then
			local shots = {
				shot(V(0, 70, 90), V(0, 40, 55), V(0, 0, 0), 3, `ACT {roman}`, beat.Title),
				shot(V(-14, 8, 22), V(14, 11, 18), V(0, 8, -300), readTime(beat.Text), beat.Text, Config.STORY_RADIO_SPEAKER),
			}
			if beat.Next then -- last caption = what to do next (story.md "Evidence")
				table.insert(shots, shot(V(0, 18, 34), V(0, 26, 50), V(0, 6, -200), readTime(beat.Next), beat.Next, "What now"))
			end
			Cutscenes.Defs["Act" .. roman] = { Shots = shots }
		end
	end
end

-- Total length of a cutscene in seconds (0 if the id is unknown).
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
