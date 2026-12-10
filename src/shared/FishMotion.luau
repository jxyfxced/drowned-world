--!strict
-- Where a hooked fish sits on the reel bar (0 = bottom, 1 = top) at time t seconds into the reel.
-- The server makes the pattern and sends it to the client; both run Position() with the same
-- numbers, so the client draws the fish smoothly and the server still decides the catch.
--
-- B-AI 2026-12-10 "fishing fight" (Config.FISH_FIGHT): a pattern also holds pulls: moments the fish fights and darts
-- hard up or down. Stronger fish (higher Speed) pull more often. Pulling() says if one is on; FishingService builds
-- line tension when you keep the zone on a pulling fish (let go for a moment, or the line snaps).

local FishMotion = {}

export type Pull = { at: number, dur: number, dir: number }

export type Pattern = {
	freqs: { number },
	phases: { number },
	pulls: { Pull }?,
	pullSize: number?,
}

local AMPLITUDES = { 0.26, 0.14, 0.07 } -- sum < 0.5, so the fish stays on the bar

-- fight: Config.FISH_FIGHT (or nil for the old calm pattern); maxSeconds: how long pulls are made for.
function FishMotion.NewPattern(speed: number, rng: Random, fight: any?, maxSeconds: number?): Pattern
	local freqs, phases = {}, {}
	for i = 1, #AMPLITUDES do
		freqs[i] = (0.4 + rng:NextNumber() * 0.5) * i * speed
		phases[i] = rng:NextNumber() * math.pi * 2
	end
	local pattern: Pattern = { freqs = freqs, phases = phases }
	if fight and fight.Enabled then
		local pulls: { Pull } = {}
		local every = fight.PullEvery / math.max(speed, 0.1)
		local t = fight.FirstPullAfter
		while t < (maxSeconds or 30) do
			local dur = fight.PullSeconds[1] + rng:NextNumber() * (fight.PullSeconds[2] - fight.PullSeconds[1])
			table.insert(pulls, { at = t, dur = dur, dir = if rng:NextNumber() < 0.5 then -1 else 1 })
			t += dur + every * (1 - fight.PullJitter + rng:NextNumber() * 2 * fight.PullJitter)
		end
		pattern.pulls = pulls
		pattern.pullSize = fight.PullSize
	end
	return pattern
end

-- The pull going on at time t (nil if the fish is calm), and how far into it (0..1).
function FishMotion.PullAt(pattern: Pattern, t: number): (Pull?, number)
	for _, p in pattern.pulls or {} do
		if t >= p.at and t < p.at + p.dur then
			return p, (t - p.at) / p.dur
		elseif p.at > t then
			break
		end
	end
	return nil, 0
end

function FishMotion.Pulling(pattern: Pattern, t: number): boolean
	return (FishMotion.PullAt(pattern, t)) ~= nil
end

function FishMotion.Position(pattern: Pattern, t: number): number
	local y = 0.5
	for i, amp in AMPLITUDES do
		y += amp * math.sin(pattern.freqs[i] * t + pattern.phases[i])
	end
	local pull, a = FishMotion.PullAt(pattern, t)
	if pull then
		y += pull.dir * (pattern.pullSize or 0) * math.sin(a * math.pi) -- a smooth dart out and back
	end
	return math.clamp(y, 0, 1)
end

-- Is the fish inside a catch zone centred at zoneCentre with height zoneSize?
function FishMotion.InZone(fishY: number, zoneCentre: number, zoneSize: number): boolean
	return math.abs(fishY - zoneCentre) <= zoneSize / 2
end

return FishMotion
