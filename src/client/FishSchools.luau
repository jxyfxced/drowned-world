--!strict
-- Swimming fish schools on the sea floor (brother A 2026-12-11: fish swimming "needs to be real"). Looks only, client
-- side; the catch stays FishingService's. SeaFloorView calls Add() where a school lives and Clear() when it rebuilds.
-- How a school swims (Config.FISH_LOOK):
--   * a leader point wanders round the school's home on smooth curves (it turns at TurnRate, never snaps);
--   * it glides at cruise speed, then now and then bursts forward for a moment (the tails beat fast, then go still);
--   * every fish steers to its own place round the leader and keeps Spacing from the others, so it turns on its own
--     curve a little after the leader and the school stretches and bunches like a real one;
--   * a player swimming within StareRange sometimes (StareChance, rolled once per approach) makes the school stop,
--     hover and turn every fish to face them; within StartleRange the school darts away, then calms down and comes home.
-- Cheap for phones: one Heartbeat loop for every school, one workspace:BulkMoveTo a frame, only schools within Range
-- of the camera move (LiteRange once LiteMode is on), and at most MaxFish fish (LiteMaxFish) are ever made.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FishLook = require(script.Parent:WaitForChild("FishLook"))

local C = Config.FISH_LOOK

type Swimmer = {
	fish: FishLook.Fish,
	slot: Vector3, -- place round the leader (leader space, -Z ahead)
	pos: Vector3,
	yaw: number,
	speed: number,
	phase: number,
	wag: number, -- how hard the tail swings now (follows the school's burst / glide)
}

type School = {
	home: Vector3,
	radius: number,
	pos: Vector3,
	yaw: number,
	speed: number,
	goal: Vector3,
	nextBurst: number,
	burstUntil: number,
	fleeUntil: number,
	fleeYaw: number,
	stareRoll: boolean?, -- nil = not rolled for this approach yet
	staring: Vector3?, -- who the school is staring at this frame
	swimmers: { Swimmer },
	rng: Random,
}

local schools: { School } = {}
local fishCount = 0

local FishSchools = {}

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function yawOf(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z) -- the fish faces -Z
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

local function turnToward(yaw: number, want: number, maxStep: number): number
	return yaw + math.clamp(wrap(want - yaw), -maxStep, maxStep)
end

local function pickGoal(s: School): Vector3
	local a = s.rng:NextNumber(0, math.pi * 2)
	local d = s.rng:NextNumber(0.3, 1) * s.radius
	return s.home + Vector3.new(math.cos(a) * d, s.rng:NextNumber(-2, 2), math.sin(a) * d)
end

-- A school of one look at `at` (open water a few studs over the floor). Returns false when the fish cap is reached.
function FishSchools.Add(parent: Instance, at: Vector3, rng: Random): boolean
	local cap = if lite() then C.LiteMaxFish else C.MaxFish
	local count = rng:NextInteger(C.SchoolSize[1], C.SchoolSize[2])
	count = math.min(count, cap - fishCount)
	if count < 3 then
		return false
	end
	local kinds = C.SchoolKinds :: { string }
	local kind = kinds[rng:NextInteger(1, #kinds)]
	local m = Instance.new("Model")
	m.Name = "FishSchool"
	local yaw = rng:NextNumber(-math.pi, math.pi)
	local s: School = {
		home = at,
		radius = rng:NextNumber(10, 20),
		pos = at,
		yaw = yaw,
		speed = C.Cruise,
		goal = at,
		nextBurst = os.clock() + rng:NextNumber(C.BurstEvery[1], C.BurstEvery[2]),
		burstUntil = 0,
		fleeUntil = 0,
		fleeYaw = 0,
		swimmers = {},
		rng = Random.new(rng:NextInteger(1, 1000000000)),
	}
	s.goal = pickGoal(s)
	-- Places in loose rows behind and beside the leader, a bit up and down: a school, not a line.
	local sp = C.Spacing
	for i = 1, count do
		local row = math.floor((i - 1) / 3)
		local col = ((i - 1) % 3) - 1
		local slot = Vector3.new(
			col * sp + rng:NextNumber(-0.4, 0.4) * sp,
			rng:NextNumber(-0.6, 0.6) * sp,
			row * sp * 0.9 + rng:NextNumber(-0.3, 0.3) * sp
		)
		local fish = FishLook.Build(kind, m, rng:NextNumber(0.85, 1.15))
		local start = at + CFrame.Angles(0, yaw, 0):VectorToWorldSpace(slot)
		table.insert(s.swimmers, {
			fish = fish,
			slot = slot,
			pos = start,
			yaw = yaw,
			speed = C.Cruise,
			phase = rng:NextNumber(0, math.pi * 2),
			wag = 0.6,
		})
	end
	fishCount += count
	m.Parent = parent
	table.insert(schools, s)
	-- First pose so a far school (one that never moves) still looks right.
	for _, w in s.swimmers do
		FishLook.Pose(w.fish, CFrame.new(w.pos) * CFrame.Angles(0, w.yaw, 0), w.phase, 0.5, 0.5)
	end
	return true
end

-- Forgets every school (their models go with the caller's folder).
function FishSchools.Clear()
	table.clear(schools)
	fishCount = 0
end

-- Who can startle a school: every player's body in the water (cheap: a handful of players).
local threats: { Vector3 } = {}
local function gatherThreats()
	table.clear(threats)
	for _, plr in Players:GetPlayers() do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(threats, root.Position)
		end
	end
end

local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

local function stepSchool(s: School, dt: number, now: number)
	-- The nearest player: close = startle (dart straight away), a bit further = maybe stop and stare.
	local near: Vector3? = nil
	local near2 = math.huge
	for _, p in threats do
		local d = s.pos - p
		local m2 = d:Dot(d)
		if m2 < near2 then
			near, near2 = p, m2
		end
	end
	if near and near2 < C.StartleRange * C.StartleRange then
		local d = s.pos - near
		if now >= s.fleeUntil then
			s.fleeYaw = yawOf(Vector3.new(d.X, 0, d.Z) + Vector3.new(0.01, 0, 0))
		end
		s.fleeUntil = now + C.StartleSeconds
		s.goal = pickGoal(s)
	end
	local fleeing = now < s.fleeUntil
	s.staring = nil
	if near and near2 < C.StareRange * C.StareRange then
		if s.stareRoll == nil then
			s.stareRoll = s.rng:NextNumber() < C.StareChance
		end
		if s.stareRoll and not fleeing then
			s.staring = near
		end
	elseif near2 > (C.StareRange * 1.4) ^ 2 then
		s.stareRoll = nil -- gone: roll again next time someone comes near
	end
	local staring = s.staring
	-- Burst and glide.
	if not fleeing and now >= s.nextBurst then
		s.burstUntil = now + C.BurstSeconds
		s.nextBurst = now + C.BurstSeconds + s.rng:NextNumber(C.BurstEvery[1], C.BurstEvery[2])
	end
	local bursting = now < s.burstUntil
	-- Steer the leader on a curve toward its goal (or away from the threat).
	local toGoal = s.goal - s.pos
	if Vector3.new(toGoal.X, 0, toGoal.Z).Magnitude < 3 then
		s.goal = pickGoal(s)
		toGoal = s.goal - s.pos
	end
	local wantYaw = if fleeing then s.fleeYaw
		elseif staring then yawOf(Vector3.new(staring.X - s.pos.X, 0, staring.Z - s.pos.Z) + Vector3.new(0.01, 0, 0))
		else yawOf(toGoal)
	local turn = C.TurnRate * (if fleeing then 3 elseif bursting then 1.5 else 1)
	s.yaw = turnToward(s.yaw, wantYaw, turn * dt)
	local wantSpeed = if fleeing then C.StartleSpeed elseif staring then 0 elseif bursting then C.Burst else C.Cruise
	s.speed += (wantSpeed - s.speed) * math.min(1, dt * (if wantSpeed > s.speed then 6 else 1.5))
	local fwd = Vector3.new(-math.sin(s.yaw), 0, -math.cos(s.yaw))
	local y = s.pos.Y + math.clamp(toGoal.Y, -1, 1) * dt
	s.pos = Vector3.new(s.pos.X, math.clamp(y, s.home.Y - 4, s.home.Y + 4), s.pos.Z) + fwd * s.speed * dt
	-- Gone too far after a dart: head home.
	if not fleeing and (s.pos - s.home).Magnitude > s.radius * 2.5 then
		s.goal = s.home
	end

	local lead = CFrame.new(s.pos) * CFrame.Angles(0, s.yaw, 0)
	local spread = if fleeing then 1.7 else 1
	local wagWant = if fleeing then 1.2 elseif staring then 0.12 elseif bursting then 1 else 0.35
	local sep = C.Spacing * 0.8
	local sep2 = sep * sep
	local list = s.swimmers
	for i, w in list do
		local target = lead:PointToWorldSpace(w.slot * spread)
		local to = target - w.pos
		-- Keep apart from the others in the school.
		local push = Vector3.zero
		for j, o in list do
			if j ~= i then
				local d = w.pos - o.pos
				local m2 = d:Dot(d)
				if m2 < sep2 and m2 > 1e-4 then
					push += d.Unit * (sep - math.sqrt(m2))
				end
			end
		end
		local dir = to + push * 2
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local want = if flat.Magnitude > 0.4 then yawOf(flat) else s.yaw
		if staring then
			-- Hover in place round the leader, each fish turned to look right at you.
			want = yawOf(Vector3.new(staring.X - w.pos.X, 0, staring.Z - w.pos.Z) + Vector3.new(0.01, 0, 0))
			w.yaw = turnToward(w.yaw, want, C.StareTurn * dt)
			w.speed += (0 - w.speed) * math.min(1, dt * 4)
			w.pos += dir * math.min(1, dt * 0.8)
		else
			w.yaw = turnToward(w.yaw, want, C.TurnRate * 2.5 * (if fleeing then 2 else 1) * dt)
			-- Speed: the school's, plus a little to catch up to its place (slower when it is ahead of it).
			local ahead = -(lead:VectorToObjectSpace(to)).Z
			local ws = math.clamp(s.speed + ahead * 1.2, s.speed * 0.4, s.speed * 1.6 + 2)
			w.speed += (ws - w.speed) * math.min(1, dt * 4)
			local wf = Vector3.new(-math.sin(w.yaw), 0, -math.cos(w.yaw))
			w.pos += wf * w.speed * dt + Vector3.new(0, (to.Y + push.Y) * math.min(1, dt * 2), 0)
		end
		-- Tail: beats faster the faster it swims; a glide lets it go nearly still.
		w.wag += (wagWant - w.wag) * math.min(1, dt * 3)
		w.phase += dt * math.pi * 2 * C.WagHz * (0.6 + w.speed / C.Cruise * 0.5)
		-- Lean into the turn a little.
		local bank = math.clamp(wrap(want - w.yaw), -0.6, 0.6) * 0.4
		local root = CFrame.new(w.pos) * CFrame.Angles(0, w.yaw, 0) * CFrame.Angles(0, 0, bank)
		FishLook.Pose(w.fish, root, w.phase, w.wag, 0.3 + w.wag * 0.5, bulkParts, bulkCFs)
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	if #schools == 0 then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	dt = math.min(dt, 0.1)
	local here = cam.CFrame.Position
	local range = if lite() then C.LiteRange else C.Range
	local now = os.clock()
	gatherThreats()
	table.clear(bulkParts)
	table.clear(bulkCFs)
	for _, s in schools do
		if (s.pos - here).Magnitude <= range then
			stepSchool(s, dt, now)
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

return FishSchools
