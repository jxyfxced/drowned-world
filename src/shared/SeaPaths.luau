--!strict
-- Where the moving sea events are at a server time (workspace:GetServerTimeNow()). SeaEventsMoreService decides the
-- path and checks the danger with it; SeaEventsMore.client draws the look with the same numbers, so what you see is
-- what the server checks. The numbers live as attributes on the event's "EventSpot" part:
--   Light flyover: T0, CX, CZ (the raft core), DX, DZ (unit direction it flies), R (sweep size), From, Y, In, Hover, Out
--   Waterspout:    T0, AX, AZ (start), BX, BZ (end), Y, Pass (seconds), W (wiggle studs)

local SeaPaths = {}

local function num(inst: Instance, name: string): number
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else 0
end

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

-- The saucer's middle, and whether its beam is down (only while it sweeps the raft).
function SeaPaths.Flyover(spot: Instance, now: number): (Vector3, boolean)
	local t = now - num(spot, "T0")
	local core = Vector3.new(num(spot, "CX"), 0, num(spot, "CZ"))
	local d = Vector3.new(num(spot, "DX"), 0, num(spot, "DZ"))
	local side = Vector3.new(-d.Z, 0, d.X)
	local from, r, y = num(spot, "From"), num(spot, "R"), num(spot, "Y")
	local inS, hover, out = math.max(0.1, num(spot, "In")), math.max(0.1, num(spot, "Hover")), math.max(0.1, num(spot, "Out"))
	local p: Vector3
	local beam = false
	if t < inS then
		local k = ease(math.clamp(t / inS, 0, 1))
		p = core - d * from * (1 - k)
	elseif t < inS + hover then
		-- a slow figure-eight over the deck: the beam crosses every part of the raft
		local a = (t - inS) / hover * math.pi * 2
		p = core + side * math.sin(a) * r + d * math.sin(2 * a) * r * 0.5
		beam = true
	else
		local k = math.clamp((t - inS - hover) / out, 0, 1)
		p = core + d * from * k * k
	end
	return Vector3.new(p.X, y + math.sin(t * 1.3) * 1.2, p.Z), beam
end

-- The spout's foot on the water.
function SeaPaths.Spout(spot: Instance, now: number): Vector3
	local t = now - num(spot, "T0")
	local a = Vector3.new(num(spot, "AX"), 0, num(spot, "AZ"))
	local b = Vector3.new(num(spot, "BX"), 0, num(spot, "BZ"))
	local k = math.clamp(t / math.max(1, num(spot, "Pass")), 0, 1)
	local along = b - a
	local perp = if along.Magnitude > 1e-3 then Vector3.new(-along.Z, 0, along.X).Unit else Vector3.zero
	local p = a:Lerp(b, k) + perp * math.sin(t * 0.35) * num(spot, "W")
	return Vector3.new(p.X, num(spot, "Y"), p.Z)
end

-- The toll boat's lamp: which way its light points (flat unit vector). Attributes on the boat model: LampT0, LampDX,
-- LampDZ (toward the raft), LampSweep (radians each side), LampSpeed (radians of swing per second).
function SeaPaths.LampDir(boat: Instance, now: number): Vector3
	local a = math.sin((now - num(boat, "LampT0")) * num(boat, "LampSpeed")) * num(boat, "LampSweep")
	local x, z = num(boat, "LampDX"), num(boat, "LampDZ")
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(x * c + z * s, 0, -x * s + z * c)
end

return SeaPaths
