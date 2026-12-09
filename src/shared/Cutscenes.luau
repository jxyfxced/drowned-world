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
			shot(Vector3.new(0, 34, -118), Vector3.new(0, 30, -90), Vector3.new(0, 30, 114), 3.5, "A drowned stadium. The lights are still on."),
			shot(Vector3.new(-20, 22, 58), Vector3.new(-8, 18, 70), Vector3.new(0, 34, 114), 3, "The scoreboard is watching you.", "Juno (radio)"),
			shot(Vector3.new(14, 6, -14), Vector3.new(6, 5, -8), Vector3.new(0, 40, 104), 3.5, "THE SCOREBOARD. Dodge the red, then hit the glowing fuse boxes."),
		},
	},
	-- Act I boss beaten: the board goes dark and sinks.
	BossWin1 = {
		Shots = {
			shot(Vector3.new(-30, 20, 40), Vector3.new(-10, 14, 50), Vector3.new(0, 26, 114), 3, "The Scoreboard went dark."),
			shot(Vector3.new(0, 30, -60), Vector3.new(0, 40, -90), Vector3.new(0, 0, 0), 3, "Good work, crew. The harbor is close now.", "Juno (radio)"),
		},
	},
} :: { [string]: Def }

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
