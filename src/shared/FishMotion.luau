--!strict
-- Where a hooked fish sits on the reel bar (0 = bottom, 1 = top) at time t seconds into the reel.
-- The server makes the pattern and sends it to the client; both run Position() with the same
-- numbers, so the client draws the fish smoothly and the server still decides the catch.

local FishMotion = {}

export type Pattern = {
	freqs: { number },
	phases: { number },
}

local AMPLITUDES = { 0.26, 0.14, 0.07 } -- sum < 0.5, so the fish stays on the bar

function FishMotion.NewPattern(speed: number, rng: Random): Pattern
	local freqs, phases = {}, {}
	for i = 1, #AMPLITUDES do
		freqs[i] = (0.4 + rng:NextNumber() * 0.5) * i * speed
		phases[i] = rng:NextNumber() * math.pi * 2
	end
	return { freqs = freqs, phases = phases }
end

function FishMotion.Position(pattern: Pattern, t: number): number
	local y = 0.5
	for i, amp in AMPLITUDES do
		y += amp * math.sin(pattern.freqs[i] * t + pattern.phases[i])
	end
	return math.clamp(y, 0, 1)
end

-- Is the fish inside a catch zone centred at zoneCentre with height zoneSize?
function FishMotion.InZone(fishY: number, zoneCentre: number, zoneSize: number): boolean
	return math.abs(fishY - zoneCentre) <= zoneSize / 2
end

return FishMotion
