--!strict
-- Fin, the backyard pool shark (story.md §4b "Fin"; docs/map.md "Map.Act1.Suburbs.FinPool"; Config.FIN).
-- The easy FIRST water fight. One pool per crew raft, in that crew's town (Bearing / Distance from the town centre).
-- The lair is the shared place's BiomeBoss template (tag BiomeBoss, attribute Boss = "Fin") with its static shark
-- taken out; without it (test place) a small pool is built from parts. Fin only fights in his pool; he never raids.
--
-- He circles fin-up (ripples, a music sting when the fight starts). Every attack shows a tell first (C.Telegraph s:
-- he turns to you, a red strip / circle, the client draws a water bulge line):
--   Charge - rushes along a lane across the pool.            Slap  - swims to the rim and tail-slaps a splash wave.
--   Float  - shoves the flamingo float into you.              Dive  - goes deep (only bubbles show), then breaches.
-- The Net (slot 1, DebrisService.NetLanded) landing on him tangles him: he thrashes, rolls belly up by the rim nearest
-- the thrower and his pink gill glows for C.GillSeconds: hit it (V, a click / tap on it, the mobile Hit button). While
-- it glows, underwater fighters near him get their air back. Phases at 66% / 33%: he sulks into the deep end first.
-- Beaten: dizzy belly up; each fighter gets C.Reward + a Ship's Log line, the raft gets Beat_Fin (run goal, trophy).
-- Nobody hurts a player whose attribute Dodging is true; GearService.Hurt skips players in cutscenes / just spawned.
--
-- Replicated: workspace.FinPools.<raft name> (the lair) with Model "Fin" (tag BossBar): attributes BossName, Health,
--   MaxHealth, Difficulty, RaftName, BossActive, BossState ("Sleep"|"Intro"|"Fight"|"Won"), Move (pose name for the
--   look), MoveAt (server time), LaneFrom / LaneTo (Vector3, during a charge tell). Parts: "Hitbox" (moved by the server,
--   invisible), "Gill" (attribute Open). Lair attribute PoolCentre (Vector3), PoolHalf (Vector2).
-- Remotes.Fin: client -> server "Hit". Server -> client: "Push" (velocity), "Fx" (kind, position), "Sting",
--   "Won" (line, reward table, position), "Hit" (ok, reason).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local Cutscenes = require(Shared:WaitForChild("Cutscenes"))
local BossVoices = require(Shared:WaitForChild("BossVoices"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService")) :: any
local InventoryService = require(Services:WaitForChild("InventoryService")) :: any
local ShipsLogService = require(Services:WaitForChild("ShipsLogService")) :: any
local CutsceneService = require(Services:WaitForChild("CutsceneService")) :: any
local HitMarkerService = require(Services:WaitForChild("HitMarkerService")) :: any
local GearService = require(Services:WaitForChild("GearService")) :: any
local BossVoiceService = require(Services:WaitForChild("BossVoiceService")) :: any
local DebrisService = require(Services:WaitForChild("DebrisService")) :: any
local AirService = require(Services:WaitForChild("AirService")) :: any

local FinService = {}

local C = (Config :: any).FIN
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local STEP = 0.05
local RED = Color3.fromRGB(255, 40, 30)
local SWIM_Y = SURFACE - 1.3 -- his middle while he swims fin-up

type Pool = {
	raft: Model,
	lair: Model,
	fin: Model,
	box: BasePart,
	gill: BasePart,
	float: Model?,
	centre: CFrame, -- pool centre at the surface, -Z toward the raft
	half: Vector2,
	state: string,
	health: number,
	maxHealth: number,
	phase: number,
	step: number,
	pos: Vector3,
	yaw: number,
	roll: number,
	pitch: number,
	angle: number,
	busy: boolean,
	tangled: boolean,
	sulk: boolean,
	netReadyAt: number,
	nextAttack: number,
	nextFlourish: number,
	retryAt: number,
	token: number,
	saidLow: boolean,
	telegraphs: { BasePart },
	beatConn: RBXScriptConnection?,
}

local folder: Folder
local remote: RemoteEvent
local pools: { [Model]: Pool } = {}
local activeFighters: { [Pool]: { [Player]: boolean } } = {}
local lastHit: { [Player]: number } = {}

-- Helpers -------------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function aliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end

local function crew(pool: Pool): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") ~= true and RaftService.GetPlayRaft(p) == pool.raft then
			table.insert(list, p)
		end
	end
	return list
end

local function fighters(pool: Pool): { Player }
	local list = {}
	for _, p in crew(pool) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(pool.centre.Position)).Magnitude <= C.LeashRange then
			table.insert(list, p)
		end
	end
	return list
end

local function clearFighters(pool: Pool)
	local set = activeFighters[pool]
	if not set then
		return
	end
	local raftName = pool.raft.Name
	for p in set do
		if p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
			p:SetAttribute("ActiveBossRaft", nil)
		end
	end
	activeFighters[pool] = nil
end

local function syncFighters(pool: Pool)
	if pool.state ~= "Fight" then
		clearFighters(pool)
		return
	end
	local raftName = pool.raft.Name
	local current: { [Player]: boolean } = {}
	for _, p in fighters(pool) do
		current[p] = true
		if p:GetAttribute("ActiveBossRaft") ~= raftName then
			p:SetAttribute("ActiveBossRaft", raftName)
		end
	end
	local prev = activeFighters[pool]
	if prev then
		for p in prev do
			if not current[p] and p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
				p:SetAttribute("ActiveBossRaft", nil)
			end
		end
	end
	activeFighters[pool] = current
end

-- Pool space: x across, z along (+z = the deep end, away from the raft).
local function toLocal(pool: Pool, world: Vector3): Vector3
	return pool.centre:PointToObjectSpace(world)
end

local function toWorld(pool: Pool, x: number, z: number, y: number?): Vector3
	local p = pool.centre:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(p.X, y or SWIM_Y, p.Z)
end

local function clampIn(pool: Pool, world: Vector3, margin: number): Vector3
	local l = toLocal(pool, world)
	local hx, hz = math.max(1, pool.half.X - margin), math.max(1, pool.half.Y - margin)
	return toWorld(pool, math.clamp(l.X, -hx, hx), math.clamp(l.Z, -hz, hz), world.Y)
end

-- The rim point nearest `world` (pool space edge), and the way from it into the pool.
local function rimNear(pool: Pool, world: Vector3): (Vector3, Vector3)
	local l = toLocal(pool, world)
	local hx, hz = pool.half.X, pool.half.Y
	local x, z = math.clamp(l.X, -hx, hx), math.clamp(l.Z, -hz, hz)
	local dx, dz = hx - math.abs(x), hz - math.abs(z)
	local inward: Vector3
	if dx < dz then
		x = if l.X >= 0 then hx else -hx
		inward = Vector3.new(if x > 0 then -1 else 1, 0, 0)
	else
		z = if l.Z >= 0 then hz else -hz
		inward = Vector3.new(0, 0, if z > 0 then -1 else 1)
	end
	return toWorld(pool, x, z, SURFACE), pool.centre:VectorToWorldSpace(inward)
end

local function yawOf(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

local function place(pool: Pool)
	local cf = CFrame.new(pool.pos) * CFrame.Angles(0, pool.yaw, 0) * CFrame.Angles(pool.pitch, 0, 0) * CFrame.Angles(0, 0, pool.roll)
	pool.box.CFrame = cf
	local s: Vector3 = C.Size
	pool.gill.CFrame = cf * CFrame.new(-s.X / 2 + 0.2, 0.1, -s.Z * 0.22)
end

local function setMove(pool: Pool, move: string)
	pool.fin:SetAttribute("Move", move)
	pool.fin:SetAttribute("MoveAt", workspace:GetServerTimeNow())
end

local function say(pool: Pool, moment: string)
	BossVoiceService.Say("Fin", moment, pool.box)
end

local function fx(pool: Pool, kind: string, at: Vector3)
	for _, p in crew(pool) do
		remote:FireClient(p, "Fx", kind, at)
	end
end

local function telegraph(pool: Pool, size: Vector3, cf: CFrame, shape: Enum.PartType): BasePart
	local part = Instance.new("Part")
	part.Name = "Telegraph"
	part.Shape = shape
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = RED
	part.Transparency = 0.45
	part:SetAttribute("RaftName", pool.raft.Name)
	part.Parent = pool.lair
	table.insert(pool.telegraphs, part)
	return part
end

local function circle(pool: Pool, at: Vector3, radius: number): BasePart
	return telegraph(pool, Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(at.X, SURFACE + 0.15, at.Z) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
end

local function strip(pool: Pool, from: Vector3, to: Vector3, width: number): BasePart
	local a, b = flat(from), flat(to)
	local len = math.max(1, (b - a).Magnitude)
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(Vector3.new(mid.X, SURFACE + 0.15, mid.Z), Vector3.new(b.X, SURFACE + 0.15, b.Z) + Vector3.new(0, 0, 1e-3))
	return telegraph(pool, Vector3.new(width, 0.2, len), cf, Enum.PartType.Block)
end

local function clearTelegraphs(pool: Pool)
	for _, t in pool.telegraphs do
		t:Destroy()
	end
	table.clear(pool.telegraphs)
end

local function setGill(pool: Pool, open: boolean)
	pool.gill:SetAttribute("Open", open)
end

local function setState(pool: Pool, state: string)
	pool.state = state
	local active = if state == "Fight" then true else nil
	pool.fin:SetAttribute("BossState", state)
	pool.fin:SetAttribute("BossActive", active)
	pool.lair:SetAttribute("BossActive", active)
	pool.fin:SetAttribute("Health", pool.health)
	pool.fin:SetAttribute("MaxHealth", pool.maxHealth)
	if state == "Fight" then
		syncFighters(pool)
	else
		clearFighters(pool)
	end
end

-- Hurts one player once per attack (a set of already-hit players). Never a dodging player.
local function hurt(pool: Pool, p: Player, amount: number, push: Vector3, hitSet: { [Player]: boolean })
	if RaftService.GetPlayRaft(p) ~= pool.raft then
		return
	end
	if hitSet[p] or p:GetAttribute("Dodging") == true or GearService.IsSafe(p) then
		return
	end
	local root, hum = aliveRoot(p)
	if not root or not hum then
		return
	end
	hitSet[p] = true
	local was = hum.Health
	GearService.Hurt(hum, amount)
	remote:FireClient(p, "Push", push)
	if was > 0 and hum.Health <= 0 then
		say(pool, "PlayerDown")
	end
end

-- Fighters near the water (in it, or on the rim): not someone up on a roof.
local function nearWater(root: BasePart): boolean
	return root.Position.Y < SURFACE + 6
end

-- Moving him: one STEP at a time toward `target` at `speed`, turning to face the way he swims. Returns true when there.
local function swimTo(pool: Pool, target: Vector3, speed: number, dt: number, face: boolean?): boolean
	local gap = target - pool.pos
	local d = gap.Magnitude
	if d < 0.05 then
		return true
	end
	local step = math.min(d, speed * dt)
	pool.pos += gap.Unit * step
	local f = flat(gap)
	if face ~= false and f.Magnitude > 0.3 then
		local want = yawOf(f.Unit)
		local delta = (want - pool.yaw + math.pi) % (2 * math.pi) - math.pi
		pool.yaw += delta * math.min(1, dt * 6)
	end
	return step >= d - 1e-3
end

local function turnTo(pool: Pool, at: Vector3, dt: number, rate: number)
	local f = flat(at - pool.pos)
	if f.Magnitude > 0.3 then
		local delta = (yawOf(f.Unit) - pool.yaw + math.pi) % (2 * math.pi) - math.pi
		pool.yaw += delta * math.min(1, dt * rate)
	end
end

-- Waits `seconds` while running `each(dt)` every STEP; false if a tangle (or the fight ending) cut it short.
local function hold(pool: Pool, my: number, seconds: number, each: ((number) -> ())?): boolean
	local t0 = os.clock()
	local last = t0
	while os.clock() - t0 < seconds do
		task.wait(STEP)
		if pool.token ~= my or pool.state ~= "Fight" then
			return false
		end
		local now = os.clock()
		if each then
			each(now - last)
		end
		last = now
		place(pool)
	end
	return true
end

local function pickTarget(pool: Pool): (Player?, BasePart?)
	local list = {}
	for _, p in fighters(pool) do
		local root = aliveRoot(p)
		if root and nearWater(root) then
			table.insert(list, p)
		end
	end
	if #list == 0 then
		return nil, nil
	end
	local p = list[math.random(1, #list)]
	return p, (aliveRoot(p))
end

-- Attacks -------------------------------------------------------------------------------------------------------

-- Farthest point along `dir` from `from` that stays inside the pool (margin 3).
local function laneEnd(pool: Pool, from: Vector3, dir: Vector3): Vector3
	local best = from
	for d = 2, 80, 2 do
		local p = from + dir * d
		local l = toLocal(pool, p)
		if math.abs(l.X) > pool.half.X - 3 or math.abs(l.Z) > pool.half.Y - 3 then
			break
		end
		best = p
	end
	return best
end

local function charge(pool: Pool, my: number, target: BasePart)
	local dir = flat(target.Position - pool.pos)
	dir = if dir.Magnitude > 0.5 then dir.Unit else pool.centre.LookVector
	local from = pool.pos
	local to = laneEnd(pool, from, dir)
	if (to - from).Magnitude < 8 then -- too close to the wall: back off to the middle first
		local mid = toWorld(pool, 0, 0)
		if not hold(pool, my, 1, function(dt)
			swimTo(pool, mid, 20, dt)
		end) then
			return
		end
		dir = flat(target.Position - pool.pos)
		dir = if dir.Magnitude > 0.5 then dir.Unit else pool.centre.LookVector
		from = pool.pos
		to = laneEnd(pool, from, dir)
	end
	pool.fin:SetAttribute("LaneFrom", from)
	pool.fin:SetAttribute("LaneTo", to)
	setMove(pool, "Tell")
	local reach = C.Size.Z / 2 + 1 -- his body sticks out past the lane ends: the red strip shows all of it
	local mark = strip(pool, from - dir * reach, to + dir * reach, C.ChargeWidth)
	say(pool, "Attack")
	local back = from - dir * 1.5
	if not hold(pool, my, C.Telegraph, function(dt)
		turnTo(pool, pool.pos + dir, dt, 10)
		swimTo(pool, back, 3, dt, false)
	end) then
		return
	end
	mark:Destroy()
	pool.fin:SetAttribute("LaneFrom", nil)
	pool.fin:SetAttribute("LaneTo", nil)
	setMove(pool, "Charge")
	local hitSet: { [Player]: boolean } = {}
	local side = Vector3.new(-dir.Z, 0, dir.X)
	hold(pool, my, (to - pool.pos).Magnitude / C.ChargeSpeed + 0.1, function(dt)
		swimTo(pool, to, C.ChargeSpeed, dt, false)
		for _, p in fighters(pool) do
			local root = aliveRoot(p)
			if root and nearWater(root) then
				local rel = flat(root.Position - pool.pos)
				if math.abs(rel:Dot(side)) <= C.ChargeWidth / 2 + 0.5 and math.abs(rel:Dot(dir)) <= reach then
					local away = if rel:Dot(side) >= 0 then side else -side
					hurt(pool, p, C.ChargeDamage, (away + dir).Unit * C.ChargePush + Vector3.new(0, 18, 0), hitSet)
				end
			end
		end
	end)
	fx(pool, "Splash", Vector3.new(pool.pos.X, SURFACE, pool.pos.Z))
end

local function slap(pool: Pool, my: number, target: BasePart)
	local rim, inward = rimNear(pool, target.Position)
	local spot = Vector3.new(rim.X, SWIM_Y, rim.Z) + inward * 6
	setMove(pool, "Swim")
	if not hold(pool, my, 1.6, function(dt)
		swimTo(pool, spot, 24, dt)
	end) then
		return
	end
	setMove(pool, "SlapTell")
	local mark = circle(pool, rim, C.SlapRadius)
	if not hold(pool, my, C.Telegraph, function(dt)
		turnTo(pool, pool.pos + inward, dt, 8) -- head into the pool: the tail is at the rim
	end) then
		return
	end
	mark:Destroy()
	setMove(pool, "Slap")
	fx(pool, "Wave", rim)
	local hitSet: { [Player]: boolean } = {}
	for _, p in fighters(pool) do
		local root = aliveRoot(p)
		if root and nearWater(root) and (flat(root.Position) - flat(rim)).Magnitude <= C.SlapRadius then
			local away = flat(root.Position - pool.pos)
			away = if away.Magnitude > 0.1 then away.Unit else -inward
			hurt(pool, p, C.SlapDamage, away * C.SlapPush + Vector3.new(0, 22, 0), hitSet)
		end
	end
	hold(pool, my, 0.6)
end

local function floatShove(pool: Pool, my: number, target: BasePart): boolean
	local float = pool.float
	if not float or not float.Parent then
		return false
	end
	local fpos = float:GetPivot().Position
	local dir = flat(target.Position - fpos)
	dir = if dir.Magnitude > 0.5 then dir.Unit else pool.centre.LookVector
	local behind = Vector3.new(fpos.X, SWIM_Y, fpos.Z) - dir * 5
	setMove(pool, "Swim")
	if not hold(pool, my, 1.8, function(dt)
		swimTo(pool, behind, 22, dt)
	end) then
		return true
	end
	local stop = clampIn(pool, fpos + dir * C.FloatTravel, 3)
	setMove(pool, "Nudge")
	local mark = strip(pool, fpos, stop, C.FloatRadius * 2)
	if not hold(pool, my, C.Telegraph, function(dt)
		turnTo(pool, pool.pos + dir, dt, 10)
	end) then
		return true
	end
	mark:Destroy()
	setMove(pool, "Shove")
	local start = float:GetPivot()
	local hitSet: { [Player]: boolean } = {}
	local t0 = os.clock()
	hold(pool, my, C.FloatSeconds, function()
		local a = math.clamp((os.clock() - t0) / C.FloatSeconds, 0, 1)
		local e = 1 - (1 - a) ^ 2
		local at = fpos:Lerp(Vector3.new(stop.X, fpos.Y, stop.Z), e)
		float:PivotTo(CFrame.new(at) * start.Rotation * CFrame.Angles(0, e * 2, 0))
		local finAt = Vector3.new(at.X, SWIM_Y, at.Z) - dir * 5
		pool.pos = finAt
		for _, p in fighters(pool) do
			local root = aliveRoot(p)
			if root and nearWater(root) and (flat(root.Position) - flat(at)).Magnitude <= C.FloatRadius then
				hurt(pool, p, C.FloatDamage, dir * C.FloatPush + Vector3.new(0, 16, 0), hitSet)
			end
		end
	end)
	return true
end

local function dive(pool: Pool, my: number, target: BasePart)
	setMove(pool, "Dive")
	local deep = SURFACE - C.DiveDepth
	if not hold(pool, my, 0.6, function(dt)
		swimTo(pool, Vector3.new(pool.pos.X, deep, pool.pos.Z), 14, dt, false)
		pool.pitch = math.rad(25)
	end) then
		return
	end
	pool.pitch = 0
	local follow = C.DiveSeconds - C.Telegraph
	if not hold(pool, my, math.max(0.3, follow), function(dt)
		local t = clampIn(pool, Vector3.new(target.Position.X, deep, target.Position.Z), 3)
		swimTo(pool, t, 15, dt)
	end) then
		return
	end
	local spot = clampIn(pool, Vector3.new(pool.pos.X, deep, pool.pos.Z), 3)
	local mark = circle(pool, spot, C.BreachRadius)
	setMove(pool, "Rise")
	if not hold(pool, my, C.Telegraph, function(dt)
		swimTo(pool, spot, 6, dt, false)
	end) then
		return
	end
	mark:Destroy()
	setMove(pool, "Breach")
	fx(pool, "Breach", Vector3.new(spot.X, SURFACE, spot.Z))
	local hitSet: { [Player]: boolean } = {}
	for _, p in fighters(pool) do
		local root = aliveRoot(p)
		if root and nearWater(root) and (flat(root.Position) - flat(spot)).Magnitude <= C.BreachRadius then
			local away = flat(root.Position - spot)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			hurt(pool, p, C.BreachDamage, away * 30 + Vector3.new(0, 30, 0), hitSet)
		end
	end
	local t0 = os.clock()
	local fly = 1.1
	hold(pool, my, fly, function()
		local a = math.clamp((os.clock() - t0) / fly, 0, 1)
		pool.pos = Vector3.new(spot.X, SWIM_Y + math.sin(a * math.pi) * C.BreachHeight, spot.Z)
		pool.pitch = math.rad(70) * (1 - 2 * a)
	end)
	pool.pitch = 0
	fx(pool, "Splash", Vector3.new(spot.X, SURFACE, spot.Z))
end

local function attack(pool: Pool)
	local my = pool.token
	local _, target = pickTarget(pool)
	if target then
		local pattern = C.Patterns[math.clamp(pool.phase, 1, #C.Patterns)]
		pool.step = pool.step % #pattern + 1
		local kind = pattern[pool.step]
		if kind == "Charge" then
			charge(pool, my, target)
		elseif kind == "Slap" then
			slap(pool, my, target)
		elseif kind == "Float" then
			if not floatShove(pool, my, target) then
				charge(pool, my, target)
			end
		elseif kind == "Dive" then
			dive(pool, my, target)
		end
	end
	if pool.token == my then
		clearTelegraphs(pool)
		pool.pitch = 0
		pool.fin:SetAttribute("LaneFrom", nil)
		pool.fin:SetAttribute("LaneTo", nil)
		setMove(pool, "Circle")
		pool.busy = false
		pool.nextAttack = os.clock() + C.Gap[math.clamp(pool.phase, 1, #C.Gap)]
	end
end

-- Net, gill, win -----------------------------------------------------------------------------------------------

local function phaseOf(pool: Pool): number
	local share = pool.health / math.max(1, pool.maxHealth)
	local phase = 1
	for _, s in C.Phases do
		if share <= s then
			phase += 1
		end
	end
	return phase
end

local function win(pool: Pool)
	pool.token += 1
	clearTelegraphs(pool)
	setGill(pool, false)
	pool.busy = true
	pool.health = 0
	setState(pool, "Won")
	setMove(pool, "Dizzy")
	pool.raft:SetAttribute("Beat_Fin", true) -- run goal 👑 + trophy (TrophyService) + badge (ProgressService)
	say(pool, "Beaten")
	local at = pool.box.Position + Vector3.new(0, 3, 0)
	for _, p in crew(pool) do
		GearService.GrantPostBossShield(p)
	end
	for _, p in fighters(pool) do
		for item, n in C.Reward do
			InventoryService.Add(p, item, n)
		end
		ShipsLogService.AddEntry(p, C.LogEntry)
		remote:FireClient(p, "Won", C.WinLine, C.Reward, at)
	end
	-- Dizzy belly up, then he drifts to the deep end and stays there, sulking.
	task.spawn(function()
		local deepEnd = toWorld(pool, 0, pool.half.Y - 6, SURFACE - 0.8)
		pool.roll = math.pi
		local t0 = os.clock()
		while pool.state == "Won" and pool.lair.Parent and os.clock() - t0 < 6 do
			swimTo(pool, deepEnd, 4, STEP)
			place(pool)
			task.wait(STEP)
		end
	end)
end

local function tangle(pool: Pool, by: Player)
	pool.token += 1
	local my = pool.token
	clearTelegraphs(pool)
	pool.fin:SetAttribute("LaneFrom", nil)
	pool.fin:SetAttribute("LaneTo", nil)
	pool.busy = true
	pool.tangled = true
	pool.pitch = 0
	setMove(pool, "Tangled")
	say(pool, "Hurt")
	fx(pool, "Splash", Vector3.new(pool.pos.X, SURFACE, pool.pos.Z))
	local root = aliveRoot(by)
	local rim, inward = rimNear(pool, if root then root.Position else pool.pos)
	local spot = Vector3.new(rim.X, SURFACE - 0.6, rim.Z) + inward * 4.5
	local ok = hold(pool, my, C.TangleThrash, function(dt)
		pool.pos = Vector3.new(pool.pos.X, SURFACE - 0.8, pool.pos.Z)
		pool.yaw += math.sin(os.clock() * 30) * dt * 6
	end) and hold(pool, my, 0.9, function(dt)
		pool.roll = math.min(math.pi, pool.roll + dt * math.pi / 0.7)
		swimTo(pool, spot, 14, dt, false)
		turnTo(pool, pool.pos + inward:Cross(Vector3.yAxis), dt, 4) -- side-on to the rim: belly up, the gill faces you
	end)
	if ok then
		pool.roll = math.pi
		setMove(pool, "Belly")
		setGill(pool, true)
		ok = hold(pool, my, C.GillSeconds, function(dt)
			swimTo(pool, spot, 6, dt, false)
			pool.pos = Vector3.new(pool.pos.X, SURFACE - 0.6 + math.sin(os.clock() * 3) * 0.15, pool.pos.Z)
			-- Air bubbles round him: nobody drowns fighting by the gill.
			for _, p in fighters(pool) do
				local r = aliveRoot(p)
				if r and p:GetAttribute("Underwater") == true and (r.Position - pool.pos).Magnitude <= C.AirRange then
					p:SetAttribute("Air", AirService.MaxAir(p))
				end
			end
		end)
	end
	if pool.token ~= my then
		return -- beaten (win took over) or the fight ended
	end
	setGill(pool, false)
	pool.tangled = false
	pool.netReadyAt = os.clock() + C.NetCooldown
	if pool.state ~= "Fight" then
		return
	end
	setMove(pool, "Shake") -- shakes the net off
	hold(pool, my, 0.7, function(dt)
		pool.roll = math.max(0, pool.roll - dt * math.pi / 0.6)
	end)
	pool.roll = 0
	if pool.sulk and pool.token == my then
		-- Hurt pride: he sulks into the deep end, then comes back faster (the next phase).
		pool.sulk = false
		setMove(pool, "Sulk")
		say(pool, "Low")
		local deepEnd = toWorld(pool, 0, pool.half.Y - 5, SURFACE - 3)
		hold(pool, my, 2.4, function(dt)
			swimTo(pool, deepEnd, 9, dt)
		end)
	end
	if pool.token == my and pool.state == "Fight" then
		setMove(pool, "Circle")
		pool.busy = false
		pool.nextAttack = os.clock() + 1.4
	end
end

local function onNet(player: Player, centre: any)
	if typeof(centre) ~= "Vector3" then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local pool = raft and pools[raft]
	if not pool or pool.state ~= "Fight" or pool.tangled or os.clock() < pool.netReadyAt then
		return
	end
	if pool.pos.Y < SURFACE - 4 then
		return -- deep in a dive: the net misses (only bubbles there)
	end
	if (flat(centre) - flat(pool.pos)).Magnitude > Config.NET_RADIUS + C.NetReach then
		return
	end
	task.spawn(tangle, pool, player)
end

local function onRequest(player: Player, action: any)
	if action ~= "Hit" then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local pool = raft and pools[raft]
	if not pool or pool.state ~= "Fight" then
		return
	end
	local now = os.clock()
	if now - (lastHit[player] or 0) < C.HitCooldown then
		return
	end
	lastHit[player] = now
	local root = aliveRoot(player)
	if not root then
		remote:FireClient(player, "Hit", false, "dead")
		return
	end
	if pool.gill:GetAttribute("Open") ~= true then
		remote:FireClient(player, "Hit", false, "closed")
		return
	end
	if (root.Position - pool.gill.Position).Magnitude > C.HitRange then
		remote:FireClient(player, "Hit", false, "far")
		return
	end
	local damage = GearService.Damage(player, C.HitDamage, "Boss")
	pool.health = math.max(0, pool.health - damage)
	pool.fin:SetAttribute("Health", pool.health)
	HitMarkerService.Show(player, pool.gill.Position, damage)
	remote:FireClient(player, "Hit", true, "hit")
	if pool.health <= 0 then
		win(pool)
		return
	end
	local phase = phaseOf(pool)
	if phase > pool.phase then
		pool.phase = phase
		pool.sulk = true
		pool.fin:SetAttribute("FinPhase", phase) -- not "Phase": BossBar paints Phase 2 orange (a boss back from 0)
	end
	if not pool.saidLow and pool.health <= pool.maxHealth * BossVoices.LowShare then
		pool.saidLow = true
		say(pool, "Low")
	else
		say(pool, "Hurt")
	end
end

-- Fight flow -------------------------------------------------------------------------------------------------------

local function reset(pool: Pool)
	pool.token += 1
	clearTelegraphs(pool)
	setGill(pool, false)
	pool.busy, pool.tangled, pool.sulk, pool.saidLow = false, false, false, false
	pool.roll, pool.pitch = 0, 0
	pool.phase, pool.step = 1, 0
	pool.health = pool.maxHealth
	pool.fin:SetAttribute("FinPhase", nil)
	pool.fin:SetAttribute("LaneFrom", nil)
	pool.fin:SetAttribute("LaneTo", nil)
	setState(pool, "Sleep")
	setMove(pool, "Circle")
	pool.retryAt = os.clock() + C.RetrySeconds
end

local function startFight(pool: Pool)
	local n = math.max(1, #fighters(pool))
	pool.maxHealth = math.clamp(C.HpPerPlayer * n, C.MinHealth, C.MaxHealth)
	pool.health = pool.maxHealth
	pool.phase, pool.step = 1, 0
	pool.busy, pool.tangled, pool.sulk, pool.saidLow = false, false, false, false
	pool.netReadyAt = 0
	pool.nextAttack = os.clock() + 2
	setState(pool, "Fight")
	setMove(pool, "Circle")
	for _, p in fighters(pool) do
		remote:FireClient(p, "Sting")
		if p:GetAttribute("FinHeard") ~= true then
			p:SetAttribute("FinHeard", true) -- once per server visit: the radio warning that explains him (story.md §4b)
			ShipsLogService.AddEntry(p, C.RadioLog)
		end
	end
	say(pool, "Wake")
end

local function wake(pool: Pool, by: Player)
	if pool.state ~= "Sleep" or os.clock() < pool.retryAt then
		return
	end
	setState(pool, "Intro")
	CutsceneService.PlayForCrew(by, C.IntroCutscene, pool.centre)
	-- Show-off during the intro: a tail wave, then a spin.
	setMove(pool, "Wave")
	task.delay(3, function()
		if pool.state == "Intro" then
			setMove(pool, "Spin")
		end
	end)
	task.delay(math.max(1, Cutscenes.Length(C.IntroCutscene) - 0.3), function()
		if pool.state == "Intro" and pool.lair.Parent then
			startFight(pool)
		end
	end)
end

local function circleStep(pool: Pool, dt: number, speed: number)
	pool.angle += speed * dt
	local rx = math.min(C.CircleRadius * 1.4, pool.half.X - 5)
	local rz = math.min(C.CircleRadius, pool.half.Y - 5)
	local want = toWorld(pool, math.cos(pool.angle) * rx, math.sin(pool.angle) * rz)
	swimTo(pool, want, 16, dt)
	pool.roll += (0 - pool.roll) * math.min(1, dt * 4)
	pool.pitch = 0
end

local function anyoneNear(pool: Pool, range: number): Player?
	for _, p in crew(pool) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(pool.centre.Position)).Magnitude <= range then
			return p
		end
	end
	return nil
end

local function mainLoop(pool: Pool)
	local last = os.clock()
	local nextCheck = 0
	while pool.lair.Parent do
		local now = os.clock()
		local dt = math.min(0.2, now - last)
		last = now
		if pool.state == "Sleep" then
			if not anyoneNear(pool, 260) then
				task.wait(1) -- nobody to see him: rest
				last = os.clock()
				continue
			end
			circleStep(pool, dt, C.CircleSpeed * 0.6)
			place(pool)
			if now >= nextCheck then
				nextCheck = now + 0.5
				local by = anyoneNear(pool, C.WakeRange)
				if by then
					wake(pool, by)
				end
			end
		elseif pool.state == "Intro" then
			circleStep(pool, dt, C.CircleSpeed * 0.8)
			place(pool)
		elseif pool.state == "Fight" then
			if now >= nextCheck then
				nextCheck = now + 0.5
				syncFighters(pool)
				if #fighters(pool) == 0 then
					reset(pool)
					continue
				end
			end
			if not pool.busy then
				circleStep(pool, dt, C.CircleSpeed * (1 + (pool.phase - 1) * 0.3))
				place(pool)
				if now >= pool.nextFlourish then
					pool.nextFlourish = now + math.random(55, 90) / 10
					setMove(pool, if math.random() < 0.5 then "Spin" else "Wave") -- the show-off
					task.delay(1.2, function()
						local m = pool.fin:GetAttribute("Move")
						if not pool.busy and (m == "Spin" or m == "Wave") then
							setMove(pool, "Circle")
						end
					end)
				end
				if now >= pool.nextAttack then
					pool.busy = true
					task.spawn(attack, pool)
				end
			end
		end
		task.wait(STEP)
	end
end

-- Building the lair -----------------------------------------------------------------------------------------------

local function findTemplate(): Model?
	for _, m in CollectionService:GetTagged("BiomeBoss") do
		if m:IsA("Model") and m:GetAttribute("Boss") == "Fin" and not m:IsDescendantOf(folder) then
			return m
		end
	end
	return nil
end

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.Parent = parent
	return p
end

-- The flamingo float: a Studio AI mesh (Config FIN.FloatMesh, docs/assets.md). Look only: it never blocks anyone.
local function buildFloat(parent: Instance, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "FlamingoFloat"
	local look = C.FloatMesh
	local size: Vector3 = look.Size * look.Scale
	local p = newPart(m, "Float", size, at * CFrame.new(0, size.Y / 2 - 0.9, 0), Color3.fromRGB(255, 120, 170))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://" .. look.Mesh
	mesh.TextureId = "rbxassetid://" .. look.Tex
	mesh.Scale = Vector3.one * look.Scale
	mesh.Parent = p
	m.PrimaryPart = p
	m.Parent = parent
	return m
end

-- A small backyard pool from parts (no BiomeBoss template, e.g. the test place): coping to stand on, tiled walls,
-- glowing pool lights, a lifeguard chair + red flag, a diving board, an umbrella, the sign and a house roof behind.
local function buildFallback(lair: Model, centre: CFrame, half: Vector2)
	local hx, hz = half.X, half.Y
	local top = SURFACE + 0.6
	local white = Color3.fromRGB(245, 245, 238)
	local tile = Color3.fromRGB(90, 215, 230)
	local depth = 12
	local function at(x: number, y: number, z: number): CFrame
		return centre * CFrame.new(x, y - centre.Position.Y, z)
	end
	-- coping (walkable) and walls
	newPart(lair, "Coping", Vector3.new(hx * 2 + 8, 1, 4), at(0, top - 0.5, -hz - 2), white, Enum.Material.Concrete, true)
	newPart(lair, "Coping", Vector3.new(hx * 2 + 8, 1, 4), at(0, top - 0.5, hz + 2), white, Enum.Material.Concrete, true)
	newPart(lair, "Coping", Vector3.new(4, 1, hz * 2), at(-hx - 2, top - 0.5, 0), white, Enum.Material.Concrete, true)
	newPart(lair, "Coping", Vector3.new(4, 1, hz * 2), at(hx + 2, top - 0.5, 0), white, Enum.Material.Concrete, true)
	newPart(lair, "Wall", Vector3.new(hx * 2, depth, 1), at(0, SURFACE - depth / 2, -hz - 0.5), tile, Enum.Material.SmoothPlastic, true)
	newPart(lair, "Wall", Vector3.new(hx * 2, depth, 1), at(0, SURFACE - depth / 2, hz + 0.5), tile, Enum.Material.SmoothPlastic, true)
	newPart(lair, "Wall", Vector3.new(1, depth, hz * 2), at(-hx - 0.5, SURFACE - depth / 2, 0), tile, Enum.Material.SmoothPlastic, true)
	newPart(lair, "Wall", Vector3.new(1, depth, hz * 2), at(hx + 0.5, SURFACE - depth / 2, 0), tile, Enum.Material.SmoothPlastic, true)
	newPart(lair, "Floor", Vector3.new(hx * 2, 1, hz * 2), at(0, SURFACE - depth, 0), Color3.fromRGB(120, 225, 235), Enum.Material.SmoothPlastic, true)
	for _, x in { -hx * 0.5, hx * 0.5 } do
		local lamp = newPart(lair, "PoolLight", Vector3.new(2, 1.2, 0.4), at(x, SURFACE - 3, -hz + 0.1), Color3.fromRGB(170, 255, 250), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(90, 240, 230)
		light.Range = 22
		light.Brightness = 2
		light.Parent = lamp
	end
	-- patio on the far side + enclosed poolside privacy walls (leaving the twin front EntryRamps clear)
	newPart(lair, "Patio", Vector3.new(hx * 2 + 8, 1, 10), at(0, top - 0.5, hz + 9), Color3.fromRGB(196, 140, 90), Enum.Material.WoodPlanks, true)
	local fenceColor = Color3.fromRGB(232, 224, 206)
	for _, sx in { -1, 1 } do
		newPart(lair, "PoolFenceSide", Vector3.new(1.2, 4.6, hz * 2 + 8), at(sx * (hx + 4.4), top + 2.3, 0), fenceColor, Enum.Material.WoodPlanks, true)
		newPart(lair, "PoolFenceFront", Vector3.new(hx * 0.36, 4.4, 1.2), at(sx * (hx * 0.82), top + 2.2, -hz - 3.4), fenceColor, Enum.Material.WoodPlanks, true)
	end
	newPart(lair, "PoolFenceFrontMid", Vector3.new(hx * 0.42, 4.4, 1.2), at(0, top + 2.2, -hz - 3.4), fenceColor, Enum.Material.WoodPlanks, true)
	-- lifeguard chair + red flag (raft side corner)
	local cx, cz = -hx - 2, -hz - 2
	for _, o in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		newPart(lair, "ChairLeg", Vector3.new(0.4, 7, 0.4), at(cx + o.X * 1.2, top + 3.5, cz + o.Y * 1.2), white, Enum.Material.Wood)
	end
	newPart(lair, "ChairSeat", Vector3.new(3, 0.5, 3), at(cx, top + 7, cz), Color3.fromRGB(240, 70, 60), Enum.Material.Wood, true)
	newPart(lair, "FlagPole", Vector3.new(0.3, 12, 0.3), at(cx - 3, top + 6, cz), white, Enum.Material.Metal)
	newPart(lair, "Flag", Vector3.new(0.1, 2, 3), at(cx - 3, top + 11, cz - 1.6), Color3.fromRGB(235, 40, 40), Enum.Material.Fabric)
	-- Harbor-framed shark warning sign on the lifeguard chair, facing the raft
	newPart(lair, "SignFrame", Vector3.new(7.4, 3.4, 0.45), at(cx + 4.2, top + 3.8, cz - 1.6), Color3.fromRGB(82, 56, 36), Enum.Material.Wood)
	local sign = newPart(lair, "SignBoard", Vector3.new(6.6, 2.7, 0.55), at(cx + 4.2, top + 3.8, cz - 1.6), Color3.fromRGB(244, 236, 218), Enum.Material.WoodPlanks)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(300, 130)
	gui.Parent = sign
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(210, 36, 32)
	text.Text = "NO SWIMMING!\nSHARK IN POOL"
	text.Parent = gui
	-- Bitten surfboard lying on the coping + wide timber entry ramps from the sea
	newPart(lair, "BittenBoard", Vector3.new(2.4, 0.35, 7.6), at(hx - 3, top + 0.25, -hz - 1.8) * CFrame.Angles(0, math.rad(24), 0), Color3.fromRGB(246, 204, 62), Enum.Material.SmoothPlastic)
	for _, rx in { -hx * 0.45, hx * 0.45 } do
		local ramp = Instance.new("WedgePart")
		ramp.Name = "EntryRamp"
		ramp.Size = Vector3.new(9, 3.4, 8)
		ramp.CFrame = at(rx, top - 2.0, -hz - 7.5)
		ramp.Color = Color3.fromRGB(134, 98, 64)
		ramp.Material = Enum.Material.WoodPlanks
		ramp.Anchored, ramp.CanCollide = true, true
		ramp.Parent = lair
	end
	-- diving board (deep end side)
	newPart(lair, "DivingBoard", Vector3.new(2.4, 0.45, 10), at(hx * 0.4, top + 1.2, hz - 2.5), Color3.fromRGB(60, 140, 235), Enum.Material.SmoothPlastic, true)
	newPart(lair, "BoardStand", Vector3.new(2.2, 1.5, 2.2), at(hx * 0.4, top + 0.3, hz + 2.5), white, Enum.Material.Concrete, true)
	-- umbrella on the patio
	newPart(lair, "UmbrellaPole", Vector3.new(0.35, 9, 0.35), at(-hx + 4, top + 4.5, hz + 9), white, Enum.Material.Metal)
	local cap = newPart(lair, "Umbrella", Vector3.new(0.65, 10, 10), at(-hx + 4, top + 9, hz + 9) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 200, 60), Enum.Material.Fabric)
	cap.Shape = Enum.PartType.Cylinder
	-- Scaled-up coastal house & cabana behind the pool with textured siding, timber trim & pitched slate roof
	local roofAt = at(0, top + 6, hz + 26)
	local houseWall = newPart(lair, "HouseWall", Vector3.new(44, 10, 18), roofAt * CFrame.new(0, -1, 0), Color3.fromRGB(246, 198, 166), Enum.Material.Plaster, true)
	houseWall.MaterialVariant = "BD_WhiteSiding"
	newPart(lair, "HouseEaves", Vector3.new(46, 0.9, 20), roofAt * CFrame.new(0, 4.3, 0), white, Enum.Material.Wood, true)
	for s = -1, 1, 2 do
		local roof = newPart(lair, "Roof", Vector3.new(46, 7.5, 10.5), roofAt * CFrame.new(0, 8.2, s * 4.8) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0), Color3.fromRGB(186, 82, 68), Enum.Material.Slate, true)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Wedge
		mesh.Parent = roof
	end
end

local function stripTags(root: Instance)
	for _, d in root:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
	for _, tag in CollectionService:GetTags(root) do
		CollectionService:RemoveTag(root, tag)
	end
end

local function build(raft: Model): Pool?
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	local origin = Vector3.new(x, 0, z)
	local town = Places.TownOf(raft) or origin
	local c = town + Places.Offset(C.Bearing, C.Distance)
	local toward = flat(origin - c)
	local centre = CFrame.lookAt(Vector3.new(c.X, SURFACE, c.Z), Vector3.new(c.X, SURFACE, c.Z) + (if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis))
	local half: Vector2 = C.PoolHalf

	local lair = Instance.new("Model")
	lair.Name = raft.Name
	lair:SetAttribute("RaftName", raft.Name)
	lair:SetAttribute("BossFightRaft", raft.Name)
	local float: Model? = nil
	local waterArea = 0
	local template = findTemplate()
	if template then
		local copy = template:Clone()
		stripTags(copy)
		local oldFin = copy:FindFirstChild("Fin")
		if oldFin then
			oldFin:Destroy() -- the static shark: our Fin swims instead
		end
		local anchor = copy.PrimaryPart or copy:FindFirstChild("Anchor", true) :: BasePart?
		local markers = copy:FindFirstChild("Markers")
		local spawnMark = markers and markers:FindFirstChild("BossSpawn")
		if anchor and anchor:IsA("BasePart") then
			local rel = anchor.CFrame:ToObjectSpace(copy:GetPivot())
			local poolAt = if spawnMark and spawnMark:IsA("BasePart") then anchor.CFrame:PointToObjectSpace(spawnMark.Position) else Vector3.new(0, 0.4, 90)
			local anchorCF = centre * CFrame.new(-poolAt.X, -0.4, -poolAt.Z)
			copy:PivotTo(anchorCF * rel)
		else
			copy:PivotTo(centre)
		end
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				local n = string.lower(d.Name)
				if string.find(n, "water", 1, true) then
					d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
					if d.Size.X * d.Size.Z > waterArea then -- the biggest water part is the pool
						waterArea = d.Size.X * d.Size.Z
						half = Vector2.new(math.max(8, d.Size.X / 2), math.max(8, d.Size.Z / 2))
					end
				end
			end
			if not float and string.find(string.lower(d.Name), "flamingo", 1, true) and d:IsA("Model") then
				float = d
			end
		end
		if float then
			for _, d in float:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				end
			end
		end
		copy.Name = "Yard"
		copy.Parent = lair
	else
		buildFallback(lair, centre, half)
	end
	if not float then
		float = buildFloat(lair, centre * CFrame.new(-half.X * 0.45, 0.2, half.Y * 0.3))
	end

	local fin = Instance.new("Model")
	fin.Name = "Fin"
	fin.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- hit box and gill stream in together (Fin.client needs both)
	local box = newPart(fin, "Hitbox", C.Size, centre, Color3.fromRGB(80, 160, 230))
	box.Transparency = 1
	box.CanQuery = true -- clicks / taps can find him
	local gill = newPart(fin, "Gill", Vector3.new(1.8, 1.8, 1.8), centre, Color3.fromRGB(255, 120, 190), Enum.Material.Neon)
	gill.Shape = Enum.PartType.Ball
	gill.Transparency = 1 -- Fin.client draws the glow
	gill:SetAttribute("Open", false)
	fin.PrimaryPart = box
	fin:SetAttribute("BossName", "Fin")
	fin:SetAttribute("Difficulty", C.Difficulty)
	fin:SetAttribute("RaftName", raft.Name)
	fin:SetAttribute("BossFightRaft", raft.Name)
	fin.Parent = lair
	lair:SetAttribute("PoolCentre", centre.Position)
	lair:SetAttribute("PoolHalf", half)
	lair:SetAttribute("PoolYaw", select(2, centre:ToOrientation()))
	lair.Parent = folder
	CollectionService:AddTag(fin, "BossBar")

	local pool: Pool = {
		raft = raft, lair = lair, fin = fin, box = box, gill = gill, float = float,
		centre = centre, half = half, state = "Sleep", health = C.MinHealth, maxHealth = C.MinHealth,
		phase = 1, step = 0, pos = Vector3.new(c.X, SWIM_Y, c.Z), yaw = 0, roll = 0, pitch = 0, angle = 0,
		busy = false, tangled = false, sulk = false, netReadyAt = 0, nextAttack = 0, nextFlourish = 0,
		retryAt = 0, token = 0, saidLow = false, telegraphs = {},
	}
	setState(pool, "Sleep")
	setMove(pool, "Circle")
	place(pool)
	-- A new run (Beat_Fin cleared): he is back in his pool, ready again.
	pool.beatConn = raft:GetAttributeChangedSignal("Beat_Fin"):Connect(function()
		if raft:GetAttribute("Beat_Fin") == nil and pool.state == "Won" then
			reset(pool)
			pool.retryAt = 0
		end
	end)
	task.spawn(mainLoop, pool)
	return pool
end

local function ensure(raft: Model)
	if pools[raft] or not raft.Parent then
		return
	end
	local flag = C.AfterFlag
	if typeof(flag) == "string" and raft:GetAttribute(flag) ~= true then
		return -- not happened yet for this crew (Config AfterFlag)
	end
	local pool = build(raft)
	if pool then
		pools[raft] = pool
	end
end

local function drop(raft: Model)
	local pool = pools[raft]
	if pool then
		pool.token += 1
		clearFighters(pool)
		pool.state = "Gone"
		if pool.beatConn then
			pool.beatConn:Disconnect()
		end
		pool.lair:Destroy()
		pools[raft] = nil
	end
end

function FinService.Init()
	if not C.Enabled then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "FinPools"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Fin"
	remote.Parent = remotes
end

function FinService.Start()
	if not C.Enabled then
		return
	end
	remote.OnServerEvent:Connect(onRequest)
	DebrisService.NetLanded:Connect(onNet)
	local rafts = workspace:WaitForChild("Rafts")
	local function watch(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.defer(ensure, raft)
		local flag = C.AfterFlag
		if typeof(flag) == "string" then
			raft:GetAttributeChangedSignal(flag):Connect(function()
				ensure(raft)
			end)
		end
		for _, attr in { "OriginZ", "TownZ" } do
			raft:GetAttributeChangedSignal(attr):Connect(function()
				drop(raft)
				ensure(raft)
			end)
		end
	end
	for _, r in rafts:GetChildren() do
		watch(r)
	end
	rafts.ChildAdded:Connect(watch)
	rafts.ChildRemoved:Connect(function(r)
		if r:IsA("Model") then
			drop(r)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
		for _, set in activeFighters do
			set[p] = nil
		end
	end)
end

return FinService
