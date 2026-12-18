--!strict
-- BoatSim: the boats' arcade water physics and their look on the waves, shared by the server (BoatService, which
-- decides where a boat really is) and every client (BoatView.client: the driver's own screen runs it from their own
-- stick at once, then eases toward the server; everyone else's screen glides between the server's updates).
-- Boat rework (brother A 2026-12-11: "movement, the boat itself, etc everything is slop rn").
--
-- State: pos (sea-level point under the hull), yaw, vel (flat), yawRate, thr (smoothed throttle -1..1),
-- steer (smoothed steer -1..1), bumpAt (server time of the last bump), roll (smoothed lean).
-- Step(state, info, throttleIn, steerIn, dt, free, boost?) moves it (boost = top-speed multiplier while boosting:
-- full throttle and a hard pull). free(from, dir, dist) returns nil when the way is open, else the wall's normal (BoatSim.Free does the raycasts). On a bump only the part of the speed going into the wall
-- bounces back, so scraping along a shore just slides along it. The hull won't swing into a wall when turning.
-- Returns speedFrac, fwd, side, impact (speed into the wall this step, 0 when no bump).
-- Pose(state, info, now, seaY) is where the hull sits on the waves: bob, nose up with speed, lean into turns,
-- little slaps on the chop when fast, a shake after a bump. now = workspace:GetServerTimeNow(), so every screen
-- bobs the same boat the same way.

local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent:WaitForChild("Config"))
local CityObstacles = require(script.Parent:WaitForChild("CityObstacles"))

local BoatSim = {}

-- An oil slick on the water (SeaEventsService "OilSlick"; parts tagged "OilSlick" with attributes Radius and Mult)
-- drags the hull: the top speed there is Mult of the normal one. 1 = no slick here.
-- The tagged parts are kept in a list by signals (Step runs every frame: no GetTagged table each time).
local slicks: { Instance } = {}
local slicksWatched = false
local function watchSlicks()
	slicksWatched = true
	slicks = CollectionService:GetTagged("OilSlick")
	CollectionService:GetInstanceAddedSignal("OilSlick"):Connect(function(inst: Instance)
		if not table.find(slicks, inst) then
			table.insert(slicks, inst)
		end
	end)
	CollectionService:GetInstanceRemovedSignal("OilSlick"):Connect(function(inst: Instance)
		local i = table.find(slicks, inst)
		if i then
			table.remove(slicks, i)
		end
	end)
end

function BoatSim.SlickMult(pos: Vector3): number
	if not slicksWatched then
		watchSlicks()
	end
	if #slicks == 0 then
		return 1
	end
	local mult = 1
	for _, slick in slicks do
		if slick:IsA("BasePart") then
			local r = slick:GetAttribute("Radius")
			local m = slick:GetAttribute("Mult")
			if typeof(r) == "number" and typeof(m) == "number" then
				local d = Vector3.new(pos.X - slick.Position.X, 0, pos.Z - slick.Position.Z).Magnitude
				if d <= r then
					mult = math.min(mult, m)
				end
			end
		end
	end
	return mult
end

export type State = {
	pos: Vector3,
	yaw: number,
	vel: Vector3,
	yawRate: number,
	thr: number,
	steer: number,
	bumpAt: number,
	roll: number,
	depth: number,
	diveRate: number,
}

function BoatSim.New(pos: Vector3, yaw: number): State
	return { pos = pos, yaw = yaw, vel = Vector3.zero, yawRate = 0, thr = 0, steer = 0, bumpAt = 0, roll = 0, depth = 0, diveRate = 0 }
end

local function look(yaw: number): (Vector3, Vector3)
	local l = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	return l, Vector3.new(-l.Z, 0, l.X)
end
BoatSim.Look = look

export type Free = (Vector3, Vector3, number) -> Vector3?

function BoatSim.Step(s: State, info: any, throttleIn: number, steerIn: number, dt: number, free: Free, boost: number?, diveIn: number?): (number, number, number, number)
	local H = Config.BOAT_HANDLING
	dt = math.min(dt, 0.1)
	-- boost (Config.BOAT_BOOST): full throttle, a higher top speed and a hard pull for the short burst
	local boostMult = boost or 1
	local boosting = boostMult > 1
	if boosting then
		throttleIn = 1
	end
	boostMult *= BoatSim.SlickMult(s.pos) -- thick oil slows every boat (both the driver's screen and the server)
	-- keys and sticks ease in (a key press is not a jolt), and let go a little faster
	local thrRate = if math.abs(throttleIn) > math.abs(s.thr) then H.ThrottleIn else H.ThrottleOut
	s.thr += math.clamp(throttleIn - s.thr, -thrRate * dt, thrRate * dt)
	s.steer += (steerIn - s.steer) * math.min(1, dt * H.SteerEase)
	local fwdDir, right = look(s.yaw)
	local fwd = s.vel:Dot(fwdDir)
	local side = s.vel:Dot(right)
	local target = s.thr * (if s.thr < 0 then info.Speed * H.ReverseShare else info.Speed * boostMult)
	local accel
	if s.thr ~= 0 and math.sign(target) ~= math.sign(fwd) and math.abs(fwd) > 1 then
		accel = info.Accel * H.BrakeMult -- pulling back while moving: brakes hard
	elseif boosting and target > fwd then
		accel = info.Accel * Config.BOAT_BOOST.AccelMult -- the boost kicks in hard
	elseif math.abs(fwd) > info.Speed + 0.5 then
		accel = info.Accel -- a boost just ended: settle back to the normal top speed quickly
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
	if math.abs(s.yawRate) > 0.02 then
		-- don't swing the bow or stern into a pier or the shore (an end already stuck may still turn free)
		local half = info.Size.Z / 2 + 1.2 -- free() checks water at dist - 1.2 = the bow or stern tip
		local newYaw = s.yaw + s.yawRate * dt
		local oldLook, newLook = fwdDir, look(newYaw)
		local hit = (free(s.pos, newLook, half) ~= nil and free(s.pos, oldLook, half) == nil)
			or (free(s.pos, -newLook, half) ~= nil and free(s.pos, -oldLook, half) == nil)
		if hit then
			s.yawRate = 0
		end
	end
	s.yaw += s.yawRate * dt
	-- part of the speed carries on sideways as the nose swings: a turn throws the stern out
	local newFwd, newRight = look(s.yaw)
	side += s.yawRate * fwd * H.CarveSlide * dt
	side = math.clamp(side, -info.Speed * H.MaxSlide, info.Speed * H.MaxSlide)
	s.vel = newFwd * fwd + newRight * side
	local impact = 0
	local move = s.vel * dt
	if move.Magnitude > 1e-3 then
		local dir = move.Unit
		local normal = free(s.pos + dir * (info.Size.Z / 2), dir, move.Magnitude + 1.2)
		if normal then
			-- bounce only the part going into the wall; the rest slides along it
			local n = Vector3.new(normal.X, 0, normal.Z)
			n = if n.Magnitude > 1e-3 then n.Unit else -dir
			local into = s.vel:Dot(n)
			if into < 0 then
				s.vel -= (1 + Config.BOAT_BOUNCE) * into * n
				impact = -into
			else
				impact = 0.01
			end
		else
			s.pos += move
		end
	end
	-- the lean follows the turn and the slide, smoothly
	local wantRoll = s.yawRate * speedFrac * H.LeanTurn + side / info.Speed * H.LeanSlide
	s.roll += (wantRoll - s.roll) * math.min(1, dt * 4)
	-- submersible diving & surfacing (SalvageSub)
	if info.Submersible then
		local S = Config.SALVAGE_SUB
		local diveAxis = if typeof(diveIn) == "number" and diveIn == diveIn then math.clamp(diveIn, -1, 1) else 0
		local wantVy = diveAxis * S.DiveSpeed
		s.diveRate += (wantVy - s.diveRate) * math.min(1, dt * 6)
		if math.abs(s.diveRate) < 0.05 and diveAxis == 0 then
			s.diveRate = 0
		end
		s.depth = math.clamp(s.depth + s.diveRate * dt, S.MinDepth, 0)
		if (s.depth <= S.MinDepth and s.diveRate < 0) or (s.depth >= 0 and s.diveRate > 0) then
			s.diveRate = 0
		end
	else
		s.depth = 0
		s.diveRate = 0
	end
	return speedFrac, fwd, side, impact
end

-- Is anything solid in the way (land, buildings, rafts; not people, loot, or the boats' own see-through bits)?
local aheadParams = RaycastParams.new()
aheadParams.FilterType = Enum.RaycastFilterType.Exclude
aheadParams.IgnoreWater = true
local baseSkip: { Instance } = {}
local baseAt = -math.huge
local function skipList(): { Instance }
	local now = os.clock()
	if now - baseAt > 1 then -- people, loot and the boats folder, rebuilt once a second
		baseAt = now
		table.clear(baseSkip)
		local boats = workspace:FindFirstChild("Boats")
		if boats then
			table.insert(baseSkip, boats)
		end
		for _, p in game:GetService("Players"):GetPlayers() do
			if p.Character then
				table.insert(baseSkip, p.Character)
			end
		end
		local sea = workspace:FindFirstChild("SeaLoot")
		if sea then
			table.insert(baseSkip, sea)
		end
	end
	return baseSkip
end

-- Is this spot open water? The first solid thing straight down must be the terrain's water: not terrain land, and
-- not a flat sand island, dock or deck built from parts (those sit too low for Blocked's ray to see).
local downParams = RaycastParams.new()
downParams.FilterType = Enum.RaycastFilterType.Exclude
-- The lowest point of a part (its world box), to tell a bridge deck overhead from a dock at the water line.
local function bottomY(p: BasePart): number
	local cf, s = p.CFrame, p.Size
	local _, _, _, _, _, _, r10, r11, r12 = cf:GetComponents()
	return cf.Y - 0.5 * (math.abs(r10) * s.X + math.abs(r11) * s.Y + math.abs(r12) * s.Z)
end

-- Hard XZ exclusion around every raft in workspace.Rafts so boats/ships never spawn on or climb onto any raft.
local function hitRaftNormal(at: Vector3, margin: number): Vector3?
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return nil
	end
	for _, r in rafts:GetChildren() do
		if r:IsA("Model") then
			local cf, sz = r:GetBoundingBox()
			local loc = cf:PointToObjectSpace(at)
			local hx, hz = sz.X * 0.5 + margin, sz.Z * 0.5 + margin
			if math.abs(loc.X) <= hx and math.abs(loc.Z) <= hz then
				local dx, dz = hx - math.abs(loc.X), hz - math.abs(loc.Z)
				local localNormal = if dx < dz
					then Vector3.new(if loc.X >= 0 then 1 else -1, 0, 0)
					else Vector3.new(0, 0, if loc.Z >= 0 then 1 else -1)
				local wn = cf:VectorToWorldSpace(localNormal)
				return Vector3.new(wn.X, 0, wn.Z).Unit
			end
		end
	end
	return nil
end

function BoatSim.OpenWater(at: Vector3, seaY: number): boolean
	if hitRaftNormal(at, 4.5) ~= nil then
		return false
	end
	downParams.FilterDescendantsInstances = skipList()
	for _ = 1, 6 do -- look past see-through bits (leaves, signs) and bridges overhead to what is solid
		local hit = workspace:Raycast(Vector3.new(at.X, seaY + 12, at.Z), Vector3.new(0, -24, 0), downParams)
		if not hit then
			return false
		elseif hit.Instance == workspace.Terrain then
			return hit.Material == Enum.Material.Water
		elseif hit.Instance.CanCollide and hit.Position.Y > seaY - 1.5
			and bottomY(hit.Instance :: BasePart) < seaY + Config.BOAT_HANDLING.Headroom then
			return false -- a solid part at the water line: an island, dock or raft (a causeway deck overhead is fine)
		end
		downParams:AddToFilter(hit.Instance)
	end
	return false
end

-- The normal of the solid thing in the way, or nil.
function BoatSim.Blocked(model: Instance, from: Vector3, dir: Vector3, dist: number): Vector3?
	local raftNorm = hitRaftNormal(from + dir * dist, 4.0) or hitRaftNormal(from + dir * (dist * 0.5), 4.0)
	if raftNorm then
		return raftNorm
	end
	aheadParams.FilterDescendantsInstances = skipList()
	aheadParams:AddToFilter(model)
	for _ = 1, 4 do -- look past see-through bits (nets, signs, meshes) to what is solid
		local hit = workspace:Raycast(from + Vector3.new(0, 1.2, 0), dir * dist, aheadParams)
		if not hit then
			return nil
		elseif hit.Instance.CanCollide then
			return hit.Normal
		end
		aheadParams:AddToFilter(hit.Instance)
	end
	return nil
end

-- For submersibles (SalvageSub): find the seafloor / solid floor height below `seaY` at `at` (ignores water).
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.IgnoreWater = true

function BoatSim.SeafloorY(at: Vector3, seaY: number, minDepth: number): number
	floorParams.FilterDescendantsInstances = skipList()
	local maxDrop = math.abs(minDepth) + 28
	for _ = 1, 6 do
		local hit = workspace:Raycast(Vector3.new(at.X, seaY + 2, at.Z), Vector3.new(0, -maxDrop, 0), floorParams)
		if not hit then
			return seaY + minDepth - 20
		elseif hit.Instance == workspace.Terrain or hit.Instance.CanCollide then
			if hit.Position.Y <= seaY + 0.5 then
				return hit.Position.Y
			end
			floorParams:AddToFilter(hit.Instance)
		else
			floorParams:AddToFilter(hit.Instance)
		end
	end
	return seaY + minDepth - 20
end

-- Clamp a submersible's depth offset strictly between MinDepth (above seafloor) and 0 (sea surface).
function BoatSim.ClampDepth(at: Vector3, depth: number, seaY: number): number
	if typeof(depth) ~= "number" or depth ~= depth or math.abs(depth) > 1e5 then
		return 0
	end
	local S = Config.SALVAGE_SUB
	local floorY = BoatSim.SeafloorY(at, seaY, S.MinDepth)
	local minAllowed = math.clamp(floorY + (S.FloorClearance or 4) - (seaY + S.WaterlineOffset), S.MinDepth, 0)
	return math.clamp(depth, math.max(S.MinDepth, minAllowed), 0)
end

-- The free() Step wants: nothing in the way and open water just past the nose (the shore's normal is "back").
-- city: optional, the server's boats only: the levee and pillar boxes (CityObstacles) the server has no parts for.
function BoatSim.Free(model: Instance, seaY: number, city: (() -> { any }?)?): Free
	return function(nose: Vector3, dir: Vector3, dist: number): Vector3?
		local wall = BoatSim.Blocked(model, nose, dir, dist)
		if wall then
			return wall
		end
		local boxes = city and city()
		if boxes then
			local n = CityObstacles.Hit(boxes, nose, dir, dist)
			if n then
				return n
			end
		end
		local tip = nose + dir * (dist - 1.2)
		if not BoatSim.OpenWater(tip, seaY) then
			-- a low shore: guess its slant from which side still has water, so a glancing touch only slides along
			local side = Vector3.new(-dir.Z, 0, dir.X)
			local reach = dist - 1.2
			local leftOpen = BoatSim.OpenWater(nose + (dir + side * 0.6).Unit * reach, seaY)
			local rightOpen = BoatSim.OpenWater(nose + (dir - side * 0.6).Unit * reach, seaY)
			if leftOpen and not rightOpen then
				return (-dir + side).Unit
			elseif rightOpen and not leftOpen then
				return (-dir - side).Unit
			end
			return -dir
		end
		return nil
	end
end

-- Where the hull sits this frame. seaY = the hull's resting height.
function BoatSim.Pose(s: State, info: any, now: number, seaY: number): CFrame
	local H = Config.BOAT_HANDLING
	local fwdDir = look(s.yaw)
	local fwd = s.vel:Dot(fwdDir)
	local speedFrac = math.clamp(math.abs(fwd) / info.Speed, 0, 1)
	local px, pz = s.pos.X, s.pos.Z
	if info.Submersible then
		local S = Config.SALVAGE_SUB
		local depth = math.clamp(s.depth or 0, S.MinDepth, 0)
		local surfaceFactor = math.clamp(1 + depth / 4, 0, 1)
		local baseY = seaY + S.WaterlineOffset + depth
		local swell = (math.sin(now * 1.4 + px * 0.03) * 0.14 + math.sin(now * 0.8 + pz * 0.04) * 0.07) * surfaceFactor
		local divePitch = math.clamp((s.diveRate or 0) / math.max(S.DiveSpeed, 1), -1, 1) * 0.22
		local pitch = divePitch + math.sin(now * 1.0 + pz * 0.03) * 0.02 * surfaceFactor
		local roll = math.sin(now * 1.1 + px * 0.03) * 0.025 * surfaceFactor + s.roll * 0.55
		return CFrame.new(px, baseY + swell, pz) * CFrame.Angles(0, s.yaw, 0) * CFrame.Angles(pitch, 0, roll)
	end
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
