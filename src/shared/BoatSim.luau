--!strict
-- BoatSim: the boats' arcade water physics and their look on the waves, shared by the server (BoatService, which
-- decides where a boat really is) and every client (BoatView.client: the driver's own screen runs it from their own
-- stick at once, then eases toward the server; everyone else's screen glides between the server's updates).
-- Boat rework (brother A 2026-12-11: "movement, the boat itself, etc everything is slop rn").
--
-- State: pos (sea-level point under the hull), yaw, vel (flat), yawRate, thr (smoothed throttle -1..1),
-- steer (smoothed steer -1..1), bumpAt (server time of the last bump), roll (smoothed lean).
-- Step(state, info, throttleIn, steerIn, dt, free) moves it. free(from, dir, dist) says whether the water ahead is
-- open (BoatSim.Free does the raycasts); on a bump the boat bounces back. Returns speedFrac, fwd, side, bumped.
-- Pose(state, info, now, seaY) is where the hull sits on the waves: bob, nose up with speed, lean into turns,
-- little slaps on the chop when fast, a shake after a bump. now = workspace:GetServerTimeNow(), so every screen
-- bobs the same boat the same way.

local Config = require(script.Parent:WaitForChild("Config"))

local BoatSim = {}

export type State = {
	pos: Vector3,
	yaw: number,
	vel: Vector3,
	yawRate: number,
	thr: number,
	steer: number,
	bumpAt: number,
	roll: number,
}

function BoatSim.New(pos: Vector3, yaw: number): State
	return { pos = pos, yaw = yaw, vel = Vector3.zero, yawRate = 0, thr = 0, steer = 0, bumpAt = 0, roll = 0 }
end

local function look(yaw: number): (Vector3, Vector3)
	local l = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	return l, Vector3.new(-l.Z, 0, l.X)
end
BoatSim.Look = look

function BoatSim.Step(s: State, info: any, throttleIn: number, steerIn: number, dt: number, free: (Vector3, Vector3, number) -> boolean): (number, number, number, boolean)
	local H = Config.BOAT_HANDLING
	dt = math.min(dt, 0.1)
	-- keys and sticks ease in (a key press is not a jolt), and let go a little faster
	local thrRate = if math.abs(throttleIn) > math.abs(s.thr) then H.ThrottleIn else H.ThrottleOut
	s.thr += math.clamp(throttleIn - s.thr, -thrRate * dt, thrRate * dt)
	s.steer += (steerIn - s.steer) * math.min(1, dt * H.SteerEase)
	local fwdDir, right = look(s.yaw)
	local fwd = s.vel:Dot(fwdDir)
	local side = s.vel:Dot(right)
	local target = s.thr * (if s.thr < 0 then info.Speed * H.ReverseShare else info.Speed)
	local accel
	if s.thr ~= 0 and math.sign(target) ~= math.sign(fwd) and math.abs(fwd) > 1 then
		accel = info.Accel * H.BrakeMult -- pulling back while moving: brakes hard
	elseif math.abs(target) > math.abs(fwd) then
		accel = info.Accel * (1 - 0.45 * math.clamp(math.abs(fwd) / info.Speed, 0, 1)) -- strong pull, softer near top speed
	else
		accel = info.Accel * H.CoastMult -- off the throttle: water drag glides it down
	end
	fwd += math.clamp(target - fwd, -accel * dt, accel * dt)
	side *= math.exp(-info.Grip * dt) -- the hull grips the water; the rest slides (drift)
	local speedFrac = math.clamp(math.abs(fwd) / info.Speed, 0, 1)
	-- turning: some on the spot, best at middle speed, a bit wider at full speed
	local turnCurve = H.TurnStill + (1 - H.TurnStill) * math.sin(math.min(speedFrac * 1.6, 1) * math.pi / 2) - speedFrac * H.TurnTopLoss
	local wantRate = -s.steer * info.Turn * turnCurve * (if fwd < -0.5 then -1 else 1)
	s.yawRate += (wantRate - s.yawRate) * math.min(1, dt * H.TurnEase)
	s.yaw += s.yawRate * dt
	-- part of the speed carries on sideways as the nose swings: a turn throws the stern out
	local newFwd, newRight = look(s.yaw)
	side += s.yawRate * fwd * H.CarveSlide * dt
	s.vel = newFwd * fwd + newRight * side
	local bumped = false
	local move = s.vel * dt
	if move.Magnitude > 1e-3 then
		local dir = move.Unit
		if not free(s.pos + dir * (info.Size.Z / 2), dir, move.Magnitude + 1.2) then
			s.vel = -s.vel * Config.BOAT_BOUNCE
			bumped = true
		else
			s.pos += move
		end
	end
	-- the lean follows the turn and the slide, smoothly
	local wantRoll = s.yawRate * speedFrac * H.LeanTurn + side / info.Speed * H.LeanSlide
	s.roll += (wantRoll - s.roll) * math.min(1, dt * 4)
	return speedFrac, fwd, side, bumped
end

-- Is this spot open water (terrain water at the surface, not land)?
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
function BoatSim.OpenWater(at: Vector3, seaY: number): boolean
	waterParams.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(at.X, seaY + 12, at.Z), Vector3.new(0, -24, 0), waterParams)
	return hit ~= nil and hit.Material == Enum.Material.Water
end

-- Is anything solid in the way (land, buildings, rafts; not people, loot, or the boats' own see-through bits)?
local aheadParams = RaycastParams.new()
aheadParams.FilterType = Enum.RaycastFilterType.Exclude
aheadParams.IgnoreWater = true
function BoatSim.Blocked(model: Instance, from: Vector3, dir: Vector3, dist: number): boolean
	local Players = game:GetService("Players")
	local skip: { Instance } = { model }
	local boats = workspace:FindFirstChild("Boats")
	if boats then
		table.insert(skip, boats)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local sea = workspace:FindFirstChild("SeaLoot")
	if sea then
		table.insert(skip, sea)
	end
	for _ = 1, 4 do -- look past see-through bits (nets, signs, meshes) to what is solid
		aheadParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(from + Vector3.new(0, 1.2, 0), dir * dist, aheadParams)
		if not hit then
			return false
		elseif hit.Instance.CanCollide then
			return true
		end
		table.insert(skip, hit.Instance)
	end
	return false
end

-- The free() Step wants: nothing in the way and open water just past the nose.
function BoatSim.Free(model: Instance, seaY: number): (Vector3, Vector3, number) -> boolean
	return function(nose: Vector3, dir: Vector3, dist: number): boolean
		return not BoatSim.Blocked(model, nose, dir, dist) and BoatSim.OpenWater(nose + dir * (dist - 1.2), seaY)
	end
end

-- Where the hull sits this frame. seaY = the hull's resting height.
function BoatSim.Pose(s: State, info: any, now: number, seaY: number): CFrame
	local H = Config.BOAT_HANDLING
	local fwdDir = look(s.yaw)
	local fwd = s.vel:Dot(fwdDir)
	local speedFrac = math.clamp(math.abs(fwd) / info.Speed, 0, 1)
	local px, pz = s.pos.X, s.pos.Z
	-- slow swell, plus quick small slaps on the chop when going fast (planing)
	local swell = math.sin(now * 1.6 + px * 0.04) * 0.16 + math.sin(now * 0.9 + pz * 0.05) * 0.08
	local chop = math.sin(now * 9 + px * 0.3) * 0.06 * speedFrac
	local lift = speedFrac * H.PlaneLift -- rides up on the water when fast
	local since = now - s.bumpAt
	local shake = if since < 0.45 then math.sin(since * 70) * 0.06 * (1 - since / 0.45) else 0
	local pitch = speedFrac * H.NoseUp * (if fwd >= 0 then 1 else -1)
		+ math.sin(now * 1.1 + pz * 0.04) * 0.025
		+ math.sin(now * 7 + px * 0.2) * 0.015 * speedFrac
		+ math.clamp(s.thr - speedFrac, 0, 1) * H.SquatPitch -- the nose lifts as you punch it
		+ shake
	local roll = math.sin(now * 1.3 + px * 0.03) * 0.035 + s.roll
	return CFrame.new(px, seaY + swell + chop + lift, pz) * CFrame.Angles(0, s.yaw, 0) * CFrame.Angles(pitch, 0, roll)
end

return BoatSim
