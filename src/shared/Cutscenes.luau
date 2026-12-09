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
}

export type Def = { Shots: { Shot } }
type Beat = { Title: string, Text: string, Speaker: string?, Next: string? }

local function shot(from: Vector3, to: Vector3, lookAt: Vector3, duration: number, caption: string?, speaker: string?): Shot
	return {
		From = CFrame.lookAt(from, lookAt),
		To = CFrame.lookAt(to, lookAt),
		Duration = duration,
		Caption = caption,
		Speaker = speaker,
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
	local panels = Config.STORY_INTRO_PANELS :: { Beat }
	-- One camera move per intro panel (more panels than moves reuse the last one).
	local introMoves = {
		{ V(0, 140, 190), V(0, 85, 120), V(0, 0, -40) }, -- high over the empty sea, sinking down
		{ V(-70, 4, -30), V(70, 4, -30), V(0, 2, -60) }, -- skimming the water: what floats
		{ V(0, 9, 26), V(0, 13, 8), V(0, 8, -300) }, -- from behind the raft, looking east (the radio)
		{ V(28, 10, 28), V(-28, 13, 26), V(0, 2, 0) }, -- around the raft: this is yours
	}
	local intro: { Shot } = {}
	for i, beat in panels do
		-- Title card like a film: after the "what happened" panels, before the last one (what to do now).
		if i == #panels and i > 1 and Config.GAME_TITLE then
			table.insert(intro, shot(V(0, 30, 70), V(0, 60, 110), V(0, 0, 0), 3, Config.GAME_TITLE, Config.GAME_TITLE_TAGLINE))
		end
		local m = introMoves[math.min(i, #introMoves)]
		local speaker = beat.Speaker or beat.Title
		table.insert(intro, shot(m[1], m[2], m[3], readTime(beat.Text), beat.Text, speaker))
	end
	Cutscenes.Defs.Intro = { Shots = intro }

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
