--!strict
-- Big Yellow, the school-bus hermit crab (story.md "Big Yellow"; Config.BIG_YELLOW; a/big-yellow 2026-12-13).
-- One per crew raft, in the back lot of that crew's Sunny Bay Bus Yard (ACT1_PLACES "BusYard"): the lot is built here
-- from parts (the shared place's bus yard is drowned; the back lot by the highway ramp is the high corner), on the side
-- of the yard facing the raft, with the yard clues: parking space 7 empty with two drag marks to where Bus 7 sits now,
-- the dispatcher's whiteboard on the lot booth ("WHO MOVED BUS 7??", Read prompt), and the "shells" it tried on (a
-- dented trash can, a car door, a kiddie pool) with crab tracks. Nothing is locked: it is there from day 1.
--
--   Sleep - by day Bus 7 sits parked, doors shut, a little snore. A hit only makes it honk and pull in tighter.
--   Roam  - at night the headlights come on and it wanders the lot looking for food (a happy toot now and then).
--           A crew player within WakeRange wakes it: the crew sees the intro cutscene, then the fight starts.
--   Fight - every attack shows its tell first (red lane / circle / ring, C.Telegraph seconds):
--             Charge - headlights flash twice + honk, a red lane, then it scuttles down the lane. Afterwards it is out
--                      of breath (TiredSeconds): the back emergency door swings open and the soft belly (part "Belly",
--                      tag BossWeakSpot, attribute Open) shows: hit it. Hitting the metal bus only goes clang.
--             Grab   - the front door folds open, a red circle fills where the claw lands.
--             Spin   - the STOP arm flips out, a red ring round it, it spins once (jump it or step back).
--           At two-thirds and one-third health it hides: doors slam, lights off, little crabs come out (MutantService
--           "Crab" stage 1, the simple version of "hermit crabs in bottle caps"); it can't be hurt while hiding.
--           Angry at one-third: red headlights, the horn blares, it charges twice in a row.
--   Won   - dizzy, a sad honk, it grabs the kiddie pool for its new shell and crawls off into the water. Each fighter:
--           C.Reward, Ship's Log lines (win + the clipboard clue), the clipboard note; raft Beat_BigYellow (run goal,
--           trophy "Bus Stop Sign" by TrophyService). A clipboard stays on the lot (Read prompt).
--   Lost  - nobody of the crew near for LeaveGrace s: full health again, back to Roam / Sleep, RetrySeconds later.
-- Lil Kev (a kid on the bus yard office roof) narrates through BossVoices "BigYellow" (captions only: no voice yet).
--
-- Replicated: workspace.BigYellows.<raft name> (Model) holds "Lot" and the boss Model "BigYellow" (tag BossBar,
--   streamed Atomic): attributes BossName, Health, MaxHealth, Difficulty, RaftName, BossActive, State ("Sleep"|"Roam"|
--   "Intro"|"Fight"|"Won"|"Gone"), Home (CFrame: the ground under the middle of the bus, -Z = its front), Move ("Idle"|
--   "Walk"|"ChargeTell"|"Charge"|"Weak"|"GrabTell"|"Grab"|"SpinTell"|"Spin"|"Hide"|"Hidden"|"Roar"|"Flinch"|"Death"),
--   MoveAt, MoveTell, Angry (bool), Lights (bool). Parts "Body" (invisible hit box) and "Belly" (weak spot).
-- Remotes.BigYellow: client -> server "Hit". Server -> client "Push" velocity; "Fx" kind, at ("Honk"|"Toot"|"Blare"|
--   "Sad"|"Flash"|"Clang"|"Slam"|"Thud"); "Hit" ok, reason; "Won" reward, at.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
local MutantService = require(Services:WaitForChild("MutantService")) :: any
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow"))
local BiomeWorld = require((Services.Parent :: Instance):WaitForChild("BiomeWorld")) :: any

local BigYellowService = {}

local C = (Config :: any).BIG_YELLOW
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local STEP = 0.05
local RED = Color3.fromRGB(255, 40, 30)

type Bus = {
	raft: Model,
	lair: Model,
	model: Model,
	body: BasePart,
	belly: BasePart,
	pool: Model?,
	lot: CFrame, -- lot centre on its top surface, -Z = toward the raft
	half: Vector2,
	top: number,
	home: CFrame, -- where Bus 7 sleeps (ground)
	pos: Vector3,
	yaw: number,
	state: string,
	health: number,
	maxHealth: number,
	phase: number,
	step: number,
	busy: boolean,
	nextAttack: number,
	retryAt: number,
	token: number,
	saidLow: boolean,
	hidden: boolean,
	lastNear: number,
	roamAt: number,
	roamTo: Vector3?,
	telegraphs: { BasePart },
	group: string,
	beatConn: RBXScriptConnection?,
}

local folder: Folder
local remote: RemoteEvent
local buses: { [Model]: Bus } = {}
local activeFighters: { [Bus]: { [Player]: boolean } } = {}
local lastHit: { [Player]: number } = {}
local heardKev: { [Player]: number } = {}

-- Helpers -------------------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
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

local function crew(bus: Bus): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") ~= true and RaftService.GetPlayRaft(p) == bus.raft then
			table.insert(list, p)
		end
	end
	return list
end

local function near(bus: Bus, range: number): { Player }
	local list = {}
	for _, p in crew(bus) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(bus.lot.Position)).Magnitude <= range then
			table.insert(list, p)
		end
	end
	return list
end

local function fighters(bus: Bus): { Player }
	return near(bus, C.LeashRange)
end

local function clearFighters(bus: Bus)
	local set = activeFighters[bus]
	if not set then
		return
	end
	local raftName = bus.raft.Name
	for p in set do
		if p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
			p:SetAttribute("ActiveBossRaft", nil)
		end
	end
	activeFighters[bus] = nil
end

local function syncFighters(bus: Bus)
	if bus.state ~= "Fight" then
		clearFighters(bus)
		return
	end
	local raftName = bus.raft.Name
	local current: { [Player]: boolean } = {}
	for _, p in fighters(bus) do
		current[p] = true
		if p:GetAttribute("ActiveBossRaft") ~= raftName then
			p:SetAttribute("ActiveBossRaft", raftName)
		end
	end
	local prev = activeFighters[bus]
	if prev then
		for p in prev do
			if not current[p] and p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
				p:SetAttribute("ActiveBossRaft", nil)
			end
		end
	end
	activeFighters[bus] = current
end

local function homeCF(bus: Bus): CFrame
	return CFrame.new(bus.pos) * CFrame.Angles(0, bus.yaw, 0)
end

local function place(bus: Bus)
	local cf = homeCF(bus)
	bus.body.CFrame = cf * CFrame.new(C.BodyOffset)
	bus.belly.CFrame = cf * CFrame.new(C.BellyOffset)
	bus.model:SetAttribute("Home", cf)
end

local function setMove(bus: Bus, move: string, tell: number?)
	bus.model:SetAttribute("Move", move)
	bus.model:SetAttribute("MoveAt", workspace:GetServerTimeNow())
	bus.model:SetAttribute("MoveTell", tell or 0)
end

local function say(bus: Bus, moment: string)
	BossVoiceService.Say("BigYellow", moment, bus.body)
end

local function fx(bus: Bus, kind: string, at: Vector3?)
	for _, p in near(bus, 320) do
		remote:FireClient(p, "Fx", kind, at or bus.body.Position)
	end
end

local function setBelly(bus: Bus, open: boolean)
	bus.belly:SetAttribute("Open", open)
end

local function setState(bus: Bus, state: string)
	bus.state = state
	local active = if state == "Fight" then true else nil
	bus.model:SetAttribute("State", state)
	bus.model:SetAttribute("BossActive", active)
	bus.lair:SetAttribute("BossActive", active)
	bus.model:SetAttribute("Health", bus.health)
	bus.model:SetAttribute("MaxHealth", bus.maxHealth)
	bus.model:SetAttribute("Lights", state == "Roam" or state == "Intro" or state == "Fight")
	bus.body.CanCollide = state == "Sleep" -- by day you can hop on its roof; awake it never traps anyone
	if state == "Fight" then
		syncFighters(bus)
	else
		clearFighters(bus)
	end
end

local function telegraph(bus: Bus, size: Vector3, cf: CFrame, shape: Enum.PartType): BasePart
	local part = Instance.new("Part")
	part.Name = "Telegraph"
	part.Shape = shape
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = RED
	part.Transparency = 0.45
	part:SetAttribute("RaftName", bus.raft.Name)
	part.Parent = bus.lair
	table.insert(bus.telegraphs, part)
	return part
end

local function circle(bus: Bus, at: Vector3, radius: number): BasePart
	return telegraph(bus, Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(at.X, bus.top + 0.12, at.Z) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
end

local function strip(bus: Bus, from: Vector3, to: Vector3, width: number): BasePart
	local a, b = flat(from), flat(to)
	local len = math.max(1, (b - a).Magnitude)
	local mid = (a + b) / 2
	local y = bus.top + 0.12
	local cf = CFrame.lookAt(Vector3.new(mid.X, y, mid.Z), Vector3.new(b.X, y, b.Z) + Vector3.new(0, 0, 1e-3))
	return telegraph(bus, Vector3.new(width, 0.2, len), cf, Enum.PartType.Block)
end

local function clearTelegraphs(bus: Bus)
	for _, t in bus.telegraphs do
		t:Destroy()
	end
	table.clear(bus.telegraphs)
end

local function onGround(hum: Humanoid): boolean
	return hum.FloorMaterial ~= Enum.Material.Air
end

local function hurt(bus: Bus, p: Player, amount: number, push: Vector3, hitSet: { [Player]: boolean })
	if RaftService.GetPlayRaft(p) ~= bus.raft then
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
		say(bus, "PlayerDown")
	end
end

-- Lot space: x across, z along (+z = the back of the lot, away from the raft).
local function toLocal(bus: Bus, world: Vector3): Vector3
	return bus.lot:PointToObjectSpace(world)
end

local function toWorld(bus: Bus, x: number, z: number): Vector3
	local p = bus.lot:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(p.X, bus.top, p.Z)
end

local function clampIn(bus: Bus, world: Vector3, margin: number): Vector3
	local l = toLocal(bus, world)
	local hx, hz = math.max(1, bus.half.X - margin), math.max(1, bus.half.Y - margin)
	return toWorld(bus, math.clamp(l.X, -hx, hx), math.clamp(l.Z, -hz, hz))
end

local function yawOf(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

local function turnTo(bus: Bus, at: Vector3, dt: number, rate: number)
	local f = flat(at - bus.pos)
	if f.Magnitude > 0.3 then
		local delta = (yawOf(f.Unit) - bus.yaw + math.pi) % (2 * math.pi) - math.pi
		bus.yaw += delta * math.min(1, dt * rate)
	end
end

-- One STEP toward `target` at `speed`; turns to face the way it walks unless face = false. True when there.
local function walkTo(bus: Bus, target: Vector3, speed: number, dt: number, face: boolean?): boolean
	local gap = flat(target - bus.pos)
	local d = gap.Magnitude
	if d < 0.1 then
		return true
	end
	local step = math.min(d, speed * dt)
	bus.pos += gap.Unit * step
	if face ~= false then
		turnTo(bus, target, dt, 4)
	end
	return step >= d - 1e-3
end

-- Waits `seconds`, running each(dt) every STEP; false if the fight ended / a new token took over.
local function hold(bus: Bus, my: number, seconds: number, each: ((number) -> ())?): boolean
	local t0 = os.clock()
	local last = t0
	while os.clock() - t0 < seconds do
		task.wait(STEP)
		if bus.token ~= my or bus.state ~= "Fight" then
			return false
		end
		local now = os.clock()
		if each then
			each(now - last)
		end
		last = now
		place(bus)
	end
	return true
end

local function pickTarget(bus: Bus): BasePart?
	local list = {}
	for _, p in fighters(bus) do
		local root = aliveRoot(p)
		if root and root.Position.Y < bus.top + 14 then
			table.insert(list, root)
		end
	end
	if #list == 0 then
		return nil
	end
	return list[math.random(1, #list)]
end

-- Attacks -------------------------------------------------------------------------------------------------------------

local function laneEnd(bus: Bus, from: Vector3, dir: Vector3): Vector3
	local best = from
	for d = 2, C.ChargeLength, 2 do
		local p = from + dir * d
		local l = toLocal(bus, p)
		if math.abs(l.X) > bus.half.X - 6 or math.abs(l.Z) > bus.half.Y - 6 then
			break
		end
		best = p
	end
	return best
end

local function chargeOnce(bus: Bus, my: number, target: BasePart, tell: number): boolean
	local dir = flat(target.Position - bus.pos)
	dir = if dir.Magnitude > 0.5 then dir.Unit else -bus.lot.LookVector
	-- back off toward the middle first if the wall is too close in front
	if (laneEnd(bus, bus.pos, dir) - bus.pos).Magnitude < 14 then
		local mid = toWorld(bus, 0, 0)
		if not hold(bus, my, 1.2, function(dt)
			walkTo(bus, mid, 14, dt)
		end) then
			return false
		end
		setMove(bus, "Idle")
		dir = flat(target.Position - bus.pos)
		dir = if dir.Magnitude > 0.5 then dir.Unit else -bus.lot.LookVector
	end
	local from = bus.pos
	local to = laneEnd(bus, from, dir)
	local reach = C.BusLength / 2
	setMove(bus, "ChargeTell", tell)
	fx(bus, if bus.phase >= 3 then "Blare" else "Honk")
	fx(bus, "Flash")
	local mark = strip(bus, from - dir * 2, to + dir * reach, C.ChargeWidth)
	say(bus, "Attack")
	if not hold(bus, my, tell, function(dt)
		turnTo(bus, bus.pos + dir, dt, 9)
	end) then
		return false
	end
	mark:Destroy()
	setMove(bus, "Charge")
	local hitSet: { [Player]: boolean } = {}
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local ok = hold(bus, my, (to - bus.pos).Magnitude / C.ChargeSpeed + 0.1, function(dt)
		walkTo(bus, to, C.ChargeSpeed, dt, false)
		for _, p in fighters(bus) do
			local root = aliveRoot(p)
			if root and root.Position.Y < bus.top + 11 then
				local rel = flat(root.Position - bus.pos)
				if math.abs(rel:Dot(side)) <= C.ChargeWidth / 2 + 0.5 and math.abs(rel:Dot(dir)) <= reach then
					local away = if rel:Dot(side) >= 0 then side else -side
					hurt(bus, p, C.ChargeDamage, (away + dir).Unit * C.ChargePush + Vector3.new(0, 20, 0), hitSet)
				end
			end
		end
	end)
	fx(bus, "Thud", bus.body.Position)
	return ok
end

local function charge(bus: Bus, my: number, target: BasePart)
	if not chargeOnce(bus, my, target, C.Telegraph) then
		return
	end
	if bus.phase >= 3 then -- angry: a second charge right away
		local t2 = pickTarget(bus) or target
		if not chargeOnce(bus, my, t2, C.AngryTell) then
			return
		end
	end
	-- out of breath: the back door swings open, the belly shows
	setMove(bus, "Weak", C.TiredSeconds)
	setBelly(bus, true)
	say(bus, "Tired")
	hold(bus, my, C.TiredSeconds)
	if bus.token == my then
		setBelly(bus, false)
	end
end

local function grab(bus: Bus, my: number, target: BasePart)
	-- the claw comes out of the front door (its right side): turn so the claw spot lands on the target
	local off: Vector3 = C.GrabSpot
	local ang = math.atan2(off.X, -off.Z)
	local dist = off.Magnitude
	setMove(bus, "Walk")
	if not hold(bus, my, 1.6, function(dt)
		local f = flat(target.Position - bus.pos)
		if f.Magnitude > 0.5 then
			local want = yawOf(f.Unit) + ang
			local delta = (want - bus.yaw + math.pi) % (2 * math.pi) - math.pi
			bus.yaw += delta * math.min(1, dt * 5)
			local gap = f.Magnitude - dist
			if math.abs(gap) > 2 then
				bus.pos = clampIn(bus, bus.pos + f.Unit * math.clamp(gap, -1, 1) * 10 * dt, 8)
			end
		end
	end) then
		return
	end
	local spot = homeCF(bus) * off
	setMove(bus, "GrabTell", C.Telegraph)
	local mark = circle(bus, spot, C.GrabRadius)
	say(bus, "Attack")
	if not hold(bus, my, C.Telegraph) then
		return
	end
	mark:Destroy()
	setMove(bus, "Grab")
	fx(bus, "Thud", spot)
	local hitSet: { [Player]: boolean } = {}
	for _, p in fighters(bus) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(spot)).Magnitude <= C.GrabRadius and root.Position.Y < bus.top + 9 then
			local away = flat(root.Position - bus.pos)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			hurt(bus, p, C.GrabDamage, away * C.GrabPush + Vector3.new(0, 18, 0), hitSet)
		end
	end
	hold(bus, my, 0.9)
end

local function spin(bus: Bus, my: number)
	setMove(bus, "SpinTell", C.Telegraph)
	local mark = circle(bus, bus.pos, C.SpinRadius)
	fx(bus, "Honk")
	if not hold(bus, my, C.Telegraph) then
		return
	end
	mark:Destroy()
	setMove(bus, "Spin", C.SpinSeconds)
	local hitSet: { [Player]: boolean } = {}
	local y0 = bus.yaw
	local t0 = os.clock()
	hold(bus, my, C.SpinSeconds, function()
		local a = math.clamp((os.clock() - t0) / C.SpinSeconds, 0, 1)
		bus.yaw = y0 + a * a * (3 - 2 * a) * 2 * math.pi
		for _, p in fighters(bus) do
			local root, hum = aliveRoot(p)
			if root and hum and onGround(hum) and (flat(root.Position) - flat(bus.pos)).Magnitude <= C.SpinRadius
				and root.Position.Y < bus.top + 6 then
				local away = flat(root.Position - bus.pos)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				hurt(bus, p, C.SpinDamage, away * C.SpinPush + Vector3.new(0, 16, 0), hitSet)
			end
		end
	end)
	bus.yaw = y0
	hold(bus, my, 0.4)
end

local function hide(bus: Bus, my: number)
	bus.hidden = true
	setBelly(bus, false)
	setMove(bus, "Hide")
	fx(bus, "Slam")
	bus.model:SetAttribute("Lights", false)
	say(bus, "Hide")
	local area = { cf = CFrame.new(bus.pos.X, bus.top, bus.pos.Z), half = Vector2.new(16, 16) }
	for i = 1, C.Minions do
		local a = (i / C.Minions) * 2 * math.pi
		pcall(MutantService.Spawn, "Crab", 1, area, bus.group, Vector2.new(math.cos(a) * 12, math.sin(a) * 12))
	end
	if hold(bus, my, 1.0) then
		setMove(bus, "Hidden")
		hold(bus, my, C.HideSeconds - 1)
	end
	if bus.token == my and bus.state == "Fight" then
		bus.hidden = false
		bus.model:SetAttribute("Lights", true)
		setMove(bus, "Roar")
		fx(bus, if bus.phase >= 3 then "Blare" else "Honk")
		if bus.phase >= 3 then
			bus.model:SetAttribute("Angry", true)
			say(bus, "Angry")
		end
		hold(bus, my, 1.6)
	end
end

local function attack(bus: Bus)
	local my = bus.token
	local target = pickTarget(bus)
	if target then
		local pattern = C.Patterns[math.clamp(bus.phase, 1, #C.Patterns)]
		bus.step = bus.step % #pattern + 1
		local kind = pattern[bus.step]
		if kind == "Charge" then
			charge(bus, my, target)
		elseif kind == "Grab" then
			grab(bus, my, target)
		else
			spin(bus, my)
		end
	end
	if bus.token == my then
		clearTelegraphs(bus)
		setMove(bus, "Idle")
		bus.busy = false
		bus.nextAttack = os.clock() + C.Gap[math.clamp(bus.phase, 1, #C.Gap)]
	end
end

-- Hits, phases, win ---------------------------------------------------------------------------------------------------

local function phaseOf(bus: Bus): number
	local share = bus.health / math.max(1, bus.maxHealth)
	local phase = 1
	for _, s in C.Phases do
		if share <= s then
			phase += 1
		end
	end
	return phase
end

local function clipboard(bus: Bus, at: Vector3)
	local old = bus.lair:FindFirstChild("Clipboard")
	if old then
		old:Destroy()
	end
	local board = Instance.new("Part")
	board.Name = "Clipboard"
	board.Size = Vector3.new(1.6, 0.15, 2.2)
	board.CFrame = CFrame.new(at.X, bus.top + 0.1, at.Z) * CFrame.Angles(0, math.rad(20), 0)
	board.Anchored = true
	board.CanCollide = false
	board.Color = Color3.fromRGB(150, 104, 60)
	board.Material = Enum.Material.Wood
	board.Parent = bus.lair
	local paper = board:Clone()
	paper.Name = "Paper"
	paper.Size = Vector3.new(1.3, 0.05, 1.7)
	paper.Color = Color3.fromRGB(245, 240, 225)
	paper.Material = Enum.Material.SmoothPlastic
	paper.CFrame = board.CFrame * CFrame.new(0, 0.1, 0.1)
	paper.Parent = board
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Read"
	prompt.ObjectText = "Bus driver's clipboard"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	prompt.Triggered:Connect(function(player)
		local ex = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Explore")
		if ex and ex:IsA("RemoteEvent") then
			ex:FireClient(player, "Note", C.ClueTitle, C.ClueText)
		end
	end)
end

local function win(bus: Bus)
	bus.token += 1
	local my = bus.token
	clearTelegraphs(bus)
	setBelly(bus, false)
	MutantService.Clear(bus.group)
	bus.busy = true
	bus.hidden = false
	bus.health = 0
	setState(bus, "Won")
	bus.model:SetAttribute("Angry", nil)
	setMove(bus, "Death")
	fx(bus, "Sad")
	bus.raft:SetAttribute("Beat_BigYellow", true) -- run goal 👑 + trophy (TrophyService) + badge (ProgressService)
	say(bus, "Beaten")
	local at = bus.body.Position + Vector3.new(0, 4, 0)
	local ex = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Explore")
	for _, p in crew(bus) do
		GearService.GrantPostBossShield(p)
	end
	for _, p in fighters(bus) do
		for item, n in C.Reward do
			InventoryService.Add(p, item, n)
		end
		ShipsLogService.AddEntry(p, C.LogEntry)
		ShipsLogService.AddEntry(p, C.ClueLog)
		remote:FireClient(p, "Won", C.Reward, at)
		if ex and ex:IsA("RemoteEvent") then
			task.delay(5, function()
				if p.Parent then
					ex:FireClient(p, "Note", C.ClueTitle, C.ClueText)
				end
			end)
		end
	end
	clipboard(bus, bus.pos + homeCF(bus).RightVector * 6)
	-- the silly exit: dizzy, then it walks to the kiddie pool, puts it on its roof and crawls off into the water
	task.spawn(function()
		task.wait(2.6)
		local pool = bus.pool
		if bus.token ~= my or bus.state ~= "Won" then
			return
		end
		setMove(bus, "Walk")
		if pool and pool.Parent then
			local pp = pool:GetPivot().Position
			local t0 = os.clock()
			while bus.token == my and os.clock() - t0 < 6 and not walkTo(bus, Vector3.new(pp.X, bus.top, pp.Z), C.WalkSpeed, STEP) do
				place(bus)
				task.wait(STEP)
			end
			fx(bus, "Toot")
		end
		local out = bus.lot.Position + (flat(bus.pos - bus.lot.Position).Unit * (bus.half.Magnitude + 40))
		local t0 = os.clock()
		while bus.token == my and os.clock() - t0 < 9 do
			walkTo(bus, Vector3.new(out.X, bus.pos.Y, out.Z), C.WalkSpeed, STEP)
			local l = toLocal(bus, bus.pos)
			if math.abs(l.X) > bus.half.X or math.abs(l.Z) > bus.half.Y then
				bus.pos -= Vector3.new(0, 2.2 * STEP, 0) -- off the lot edge: down into the water
			end
			place(bus)
			if pool and pool.Parent then
				pool:PivotTo(homeCF(bus) * CFrame.new(0, 11.2, 3) * CFrame.Angles(0, 0, math.sin(os.clock() * 4) * 0.06))
			end
			task.wait(STEP)
		end
		if bus.token == my then
			setState(bus, "Gone")
			if pool then
				pool.Parent = nil
			end
		end
	end)
end

local function onHit(player: Player)
	local raft = RaftService.GetPlayRaft(player)
	local bus = raft and buses[raft]
	if not bus then
		return
	end
	local gun = ShotNow.Gun(player)
	local t = os.clock()
	if not gun and t - (lastHit[player] or 0) < C.HitCooldown then
		return
	end
	if not gun then
		lastHit[player] = t
	end
	local r = aliveRoot(player)
	if not r then
		return
	end
	local rel = bus.body.CFrame:PointToObjectSpace(r.Position)
	local half = bus.body.Size / 2
	local closest = bus.body.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z)))
	local byBody = (r.Position - closest).Magnitude <= C.ClangRange
	if bus.state == "Sleep" then -- a poke by day: honk, pull in tighter
		if byBody and not gun then
			setMove(bus, "Flinch")
			fx(bus, "Honk")
			if math.random() < 0.5 then
				say(bus, "Poke")
			end
			task.delay(0.8, function()
				if bus.state == "Sleep" then
					setMove(bus, "Idle")
				end
			end)
		end
		return
	end
	if bus.state ~= "Fight" then
		return
	end
	local open = bus.belly:GetAttribute("Open") == true and not bus.hidden
	if gun and not open then
		return
	end
	if open and (gun or (r.Position - bus.belly.Position).Magnitude <= C.HitRange) then
		local damage = GearService.Damage(player, C.HitDamage, "Boss")
		bus.health = math.max(0, bus.health - damage)
		bus.model:SetAttribute("Health", bus.health)
		HitMarkerService.Show(player, bus.belly.Position, damage, nil, true)
		remote:FireClient(player, "Hit", true, "hit")
		if bus.health <= 0 then
			win(bus)
			return
		end
		local phase = phaseOf(bus)
		if phase > bus.phase then
			bus.phase = phase
			bus.model:SetAttribute("BusPhase", phase)
			bus.token += 1 -- cuts the tired window short: it hides now
			clearTelegraphs(bus)
			setBelly(bus, false)
			bus.busy = true
			local my = bus.token
			task.spawn(function()
				hide(bus, my)
				if bus.token == my then
					bus.busy = false
					bus.nextAttack = os.clock() + 1
				end
			end)
		elseif not bus.saidLow and bus.health <= bus.maxHealth * BossVoices.LowShare then
			bus.saidLow = true
			say(bus, "Low")
		else
			say(bus, "Hurt")
		end
	elseif byBody then
		fx(bus, "Clang", closest)
		remote:FireClient(player, "Hit", false, if bus.hidden then "hiding" else "metal")
		if math.random() < 0.3 then
			say(bus, "Clang")
		end
	end
end

-- Fight flow ------------------------------------------------------------------------------------------------------------

local function reset(bus: Bus)
	bus.token += 1
	clearTelegraphs(bus)
	setBelly(bus, false)
	MutantService.Clear(bus.group)
	bus.busy, bus.saidLow, bus.hidden = false, false, false
	bus.phase, bus.step = 1, 0
	bus.health = bus.maxHealth
	bus.model:SetAttribute("BusPhase", nil)
	bus.model:SetAttribute("Angry", nil)
	setState(bus, if isNight() then "Roam" else "Sleep")
	setMove(bus, "Idle")
	bus.retryAt = os.clock() + C.RetrySeconds
end

local function startFight(bus: Bus)
	local n = math.max(1, #fighters(bus))
	bus.maxHealth = math.clamp(C.HpPerPlayer * n, C.MinHealth, C.MaxHealth)
	bus.health = bus.maxHealth
	bus.phase, bus.step = 1, 0
	bus.busy, bus.saidLow, bus.hidden = false, false, false
	bus.nextAttack = os.clock() + 1.5
	bus.lastNear = os.clock()
	setState(bus, "Fight")
	setMove(bus, "Idle")
	for _, p in fighters(bus) do
		if p:GetAttribute("BigYellowHeard") ~= true then
			p:SetAttribute("BigYellowHeard", true) -- once per visit: the radio note that explains the crabs
			ShipsLogService.AddEntry(p, C.RadioLog)
		end
	end
	say(bus, "Wake")
end

local function wake(bus: Bus, by: Player)
	if bus.state ~= "Roam" or os.clock() < bus.retryAt then
		return
	end
	setState(bus, "Intro")
	setMove(bus, "Roar")
	fx(bus, "Honk")
	fx(bus, "Flash")
	CutsceneService.PlayForCrew(by, C.IntroCutscene, homeCF(bus))
	task.delay(math.max(1, Cutscenes.Length(C.IntroCutscene) - 0.3), function()
		if bus.state == "Intro" and bus.lair.Parent then
			startFight(bus)
		end
	end)
end

local function anyoneNear(bus: Bus, range: number): Player?
	for _, p in crew(bus) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(bus.pos)).Magnitude <= range then
			return p
		end
	end
	return nil
end

local function stepRoam(bus: Bus, dt: number, now: number)
	if not bus.roamTo or now >= bus.roamAt then
		if bus.roamTo and math.random() < 0.35 then
			fx(bus, "Toot") -- found something to eat
		end
		bus.roamTo = clampIn(bus, toWorld(bus, (math.random() * 2 - 1) * bus.half.X, (math.random() * 2 - 1) * bus.half.Y), 16)
		bus.roamAt = now + math.random(70, 110) / 10
		setMove(bus, "Walk")
	end
	local to = bus.roamTo :: Vector3
	if walkTo(bus, to, C.WalkSpeed * 0.6, dt) and bus.model:GetAttribute("Move") == "Walk" then
		setMove(bus, "Idle")
	end
end

local function mainLoop(bus: Bus)
	local last = os.clock()
	local nextCheck = 0
	while bus.lair.Parent and bus.state ~= "Gone" do
		local now = os.clock()
		local dt = math.min(0.2, now - last)
		last = now
		if bus.state == "Sleep" or bus.state == "Roam" then
			local someone = anyoneNear(bus, 320)
			if not someone then
				task.wait(1)
				last = os.clock()
				continue
			end
			if bus.state == "Sleep" then
				if isNight() then
					setState(bus, "Roam")
					setMove(bus, "Roar") -- wakes up: lights on, a stretch
					fx(bus, "Toot")
					bus.roamTo, bus.roamAt = nil, now + 2.5
				elseif (flat(bus.pos) - flat(bus.home.Position)).Magnitude > 0.5 then
					if bus.model:GetAttribute("Move") ~= "Walk" then
						setMove(bus, "Walk")
					end
					if walkTo(bus, bus.home.Position, C.WalkSpeed * 0.6, dt) then
						bus.yaw = select(2, bus.home:ToOrientation())
						setMove(bus, "Idle")
					end
					place(bus)
				end
			else
				if not isNight() then
					setState(bus, "Sleep") -- dawn: back to its spot (walks there in the Sleep branch)
				elseif now >= bus.roamAt or bus.roamTo then
					stepRoam(bus, dt, now)
					place(bus)
				end
			end
			if now >= nextCheck then
				nextCheck = now + 0.5
				for _, p in near(bus, 140) do -- Lil Kev calls out from the office roof as you come by
					if not heardKev[p] or now - heardKev[p] > 240 then
						heardKev[p] = now
						BossVoiceService.Say("BigYellow", if bus.state == "Sleep" then "Day" else "Night", bus.body, { p })
					end
				end
				if bus.state == "Roam" then
					local by = anyoneNear(bus, C.WakeRange)
					if by then
						wake(bus, by)
					end
				end
			end
		elseif bus.state == "Intro" then
			turnTo(bus, (function(): Vector3
				local p = anyoneNear(bus, 200)
				local r = p and aliveRoot(p)
				return if r then r.Position else bus.pos - bus.lot.LookVector
			end)(), dt, 2)
			place(bus)
		elseif bus.state == "Fight" then
			if now >= nextCheck then
				nextCheck = now + 0.5
				syncFighters(bus)
				if #fighters(bus) > 0 then
					bus.lastNear = now
				elseif now - bus.lastNear > C.LeaveGrace then
					reset(bus)
					continue
				end
			end
			if not bus.busy then
				local target = pickTarget(bus)
				if target then
					turnTo(bus, target.Position, dt, 2.5)
				end
				place(bus)
				if now >= bus.nextAttack then
					bus.busy = true
					task.spawn(attack, bus)
				end
			end
		end
		task.wait(STEP)
	end
end

-- Building the lot ------------------------------------------------------------------------------------------------------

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

local function label(p: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font?, px: Vector2?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = px or Vector2.new(200, 200)
	gui.LightInfluence = 1
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = font or Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = gui
end

local function tracks(lot: Model, at: CFrame, n: number)
	for i = 1, n do
		local s = if i % 2 == 0 then 0.7 else -0.7
		newPart(lot, "CrabTrack", Vector3.new(0.45, 0.06, 0.3), at * CFrame.new(s, 0.03, -i * 1.1) * CFrame.Angles(0, (i % 3) * 0.3, 0),
			Color3.fromRGB(58, 48, 38), Enum.Material.Mud)
	end
end

local function buildLot(lair: Model, lot: CFrame, half: Vector2, top: number): Model?
	local m = Instance.new("Model")
	m.Name = "Lot"
	local hx, hz = half.X, half.Y
	local function at(x: number, y: number, z: number): CFrame
		return lot * CFrame.new(x, y, z)
	end
	local asphalt = Color3.fromRGB(70, 70, 74)
	local white = Color3.fromRGB(236, 232, 214)
	newPart(m, "Asphalt", Vector3.new(hx * 2, 10, hz * 2), at(0, -5, 0), asphalt, Enum.Material.Asphalt, true)
	-- Organic Terrain landmass & underwater coral/kelp shelves down to seabed (zero floating flat baseplate!)
	BiomeWorld.SculptIsland(lot, half, SURFACE, lot.Position.Y, Enum.Material.Asphalt, Enum.Material.Concrete, 10, 8, 707)
	BiomeWorld.PopulateSeabed(m, lot, hx + 10, SURFACE, 708)
	for s = -1, 1, 2 do
		newPart(m, "Curb", Vector3.new(hx * 2 + 2, 0.8, 1), at(0, 0.4, s * (hz + 0.5)), Color3.fromRGB(200, 196, 182), Enum.Material.Concrete, true)
		newPart(m, "Curb", Vector3.new(1, 0.8, hz * 2), at(s * (hx + 0.5), 0.4, 0), Color3.fromRGB(200, 196, 182), Enum.Material.Concrete, true)
		-- Enclosed bus-yard perimeter fence walls (side + front wings, leaving the twin EntryRamps clear)
		newPart(m, "LotFenceSide", Vector3.new(1.4, 5.2, hz * 2), at(s * (hx - 0.7), 2.6, 0), Color3.fromRGB(116, 122, 128), Enum.Material.CorrodedMetal, true)
		newPart(m, "LotFenceFront", Vector3.new(hx * 0.34, 4.8, 1.4), at(s * (hx * 0.83), 2.4, -hz + 0.7), Color3.fromRGB(116, 122, 128), Enum.Material.CorrodedMetal, true)
	end
	newPart(m, "LotFenceBack", Vector3.new(hx * 2, 5.2, 1.4), at(0, 2.6, hz - 0.7), Color3.fromRGB(116, 122, 128), Enum.Material.CorrodedMetal, true)
	newPart(m, "LotFenceFrontMid", Vector3.new(hx * 0.44, 4.8, 1.4), at(0, 2.4, -hz + 0.7), Color3.fromRGB(116, 122, 128), Enum.Material.CorrodedMetal, true)
	-- the overflow row at the back: spaces 5..8, 12 wide, 32 long
	local back0, back1 = hz - 34, hz - 2
	for i, x in { -24, -12, 0, 12, 24 } do
		newPart(m, "Line", Vector3.new(0.4, 0.06, back1 - back0), at(x, 0.03, (back0 + back1) / 2), white, Enum.Material.SmoothPlastic)
		if i <= 4 then
			local num = newPart(m, "SpaceNumber", Vector3.new(4, 0.06, 4), at(x + 6, 0.035, back0 + 3) * CFrame.Angles(0, math.pi, 0), white)
			num.Transparency = 1
			label(num, Enum.NormalId.Top, tostring(i + 4), white, Enum.Font.GothamBlack)
		end
	end
	newPart(m, "StopLine", Vector3.new(48, 0.06, 0.5), at(0, 0.03, back0), white)
	-- space 7 is empty: two deep drag marks lead from it to where Bus 7 sleeps now
	local homeL: Vector3 = C.HomeOffset
	for s = -1, 1, 2 do
		local a = Vector3.new(6 + s * 3, 0.04, back1 - 6)
		local b = Vector3.new(homeL.X + s * 3, 0.04, homeL.Z + C.BusLength / 2 - 1)
		local len = (b - a).Magnitude
		newPart(m, "DragMark", Vector3.new(0.8, 0.08, len), CFrame.lookAt(lot:PointToWorldSpace((a + b) / 2), lot:PointToWorldSpace(b)),
			Color3.fromRGB(48, 40, 32), Enum.Material.Mud)
	end
	-- puddles (a flooded lot, the sea a step away)
	for _, p in { Vector3.new(-30, 0, -20), Vector3.new(20, 0, -26), Vector3.new(-8, 0, 10) } do
		local pd = newPart(m, "Puddle", Vector3.new(0.06, 9, 9), at(p.X, 0.03, p.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 110, 130), Enum.Material.SmoothPlastic)
		pd.Shape = Enum.PartType.Cylinder
		pd.Transparency = 0.45
		pd.Reflectance = 0.2
	end
	-- the dispatch booth with the whiteboard (front left corner), upgraded with coastal stucco, timber trim & iron bolts
	local booth = at(-hx + 8, 0, -hz + 9)
	local boothBody = newPart(m, "Booth", Vector3.new(10, 10, 8.5), booth * CFrame.new(0, 5, 0), Color3.fromRGB(240, 236, 226), Enum.Material.Plaster, true)
	boothBody.MaterialVariant = "BD_WhiteStucco"
	newPart(m, "BoothRoof", Vector3.new(11.8, 0.8, 10.2), booth * CFrame.new(0, 10.4, 0), Color3.fromRGB(54, 108, 178), Enum.Material.Metal, true)
	newPart(m, "BoothTrim", Vector3.new(12.2, 0.6, 10.6), booth * CFrame.new(0, 9.8, 0), Color3.fromRGB(82, 56, 36), Enum.Material.Wood)
	-- Wide timber entry ramps from the sea + wrecked bus-stop awning + warning barricade
	for _, rx in { -hx * 0.45, hx * 0.45 } do
		local ramp = Instance.new("WedgePart")
		ramp.Name = "EntryRamp"
		ramp.Size = Vector3.new(10, 3.8, 9)
		ramp.CFrame = at(rx, -1.8, -hz - 4.5)
		ramp.Color = Color3.fromRGB(134, 98, 64)
		ramp.Material = Enum.Material.WoodPlanks
		ramp.Anchored, ramp.CanCollide = true, true
		ramp.Parent = m
	end
	local stopSign = newPart(m, "YardWarnFrame", Vector3.new(12.5, 3.4, 0.5), at(0, 3.2, -hz + 1.5), Color3.fromRGB(82, 56, 36), Enum.Material.Wood)
	local stopBoard = newPart(m, "YardWarn", Vector3.new(11.6, 2.6, 0.6), at(0, 3.2, -hz + 1.5), Color3.fromRGB(238, 188, 38), Enum.Material.WoodPlanks)
	label(stopBoard, Enum.NormalId.Front, "BUS YARD B · DANGER", Color3.fromRGB(28, 22, 18), Enum.Font.GothamBlack, Vector2.new(520, 120))
	local _ = stopSign
	local sign = newPart(m, "BoothSign", Vector3.new(6.8, 1.4, 0.25), booth * CFrame.new(0, 8.8, 4.4), Color3.fromRGB(250, 200, 30), Enum.Material.WoodPlanks)
	label(sign, Enum.NormalId.Back, "BUS LOT B", Color3.fromRGB(30, 30, 30), Enum.Font.GothamBlack, Vector2.new(500, 100))
	local wb = newPart(m, "Whiteboard", Vector3.new(0.2, 3.4, 5), booth * CFrame.new(4.1, 4.4, 0), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic)
	label(wb, Enum.NormalId.Right, C.Whiteboard, Color3.fromRGB(30, 50, 160), Enum.Font.PermanentMarker, Vector2.new(500, 340))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Read"
	prompt.ObjectText = "Dispatch whiteboard"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = wb
	prompt.Triggered:Connect(function(player)
		local ex = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Explore")
		if ex and ex:IsA("RemoteEvent") then
			ex:FireClient(player, "Note", "Dispatch whiteboard", C.Whiteboard)
		end
	end)
	-- the shells it tried on, each with crab tracks
	local can = at(-18, 0, back0 + 14) * CFrame.Angles(0, 0.4, math.rad(12))
	local canP = newPart(m, "TrashCan", Vector3.new(4.2, 3.4, 3.4), can * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 96, 70), Enum.Material.CorrodedMetal, true)
	canP.Shape = Enum.PartType.Cylinder
	tracks(m, at(-18, 0, back0 + 10), 6)
	local door = at(18, 0, back0 + 15) * CFrame.Angles(0, -0.5, math.rad(-14))
	newPart(m, "CarDoor", Vector3.new(4.4, 3.2, 0.35), door * CFrame.new(0, 1.7, 0), Color3.fromRGB(180, 40, 40), Enum.Material.Metal, true)
	newPart(m, "CarDoorWindow", Vector3.new(3.2, 1.2, 0.4), door * CFrame.new(0.3, 2.6, 0), Color3.fromRGB(40, 50, 56), Enum.Material.Glass)
	tracks(m, at(18, 0, back0 + 11), 6)
	local pool = Instance.new("Model")
	pool.Name = "KiddiePool"
	local pc = at(hx - 9, 0, -hz + 12)
	local rim = newPart(pool, "PoolRim", Vector3.new(1.4, 7, 7), pc * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 160, 240), Enum.Material.SmoothPlastic, true)
	rim.Shape = Enum.PartType.Cylinder
	local water = newPart(pool, "PoolWater", Vector3.new(0.2, 6.2, 6.2), pc * CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 220, 250), Enum.Material.Glass)
	water.Shape = Enum.PartType.Cylinder
	water.Transparency = 0.3
	local fish = newPart(pool, "PoolFish", Vector3.new(0.25, 1.2, 2.2), pc * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0.6, 0), Color3.fromRGB(255, 200, 60), Enum.Material.SmoothPlastic)
	fish.Shape = Enum.PartType.Block
	pool.PrimaryPart = rim
	pool.Parent = m
	tracks(m, at(hx - 13, 0, -hz + 17), 6)
	-- two yard lights so the night fight is easy to see
	for _, c in { Vector2.new(-hx + 2, hz - 2), Vector2.new(hx - 2, -hz + 2) } do
		newPart(m, "LightPole", Vector3.new(0.6, 18, 0.6), at(c.X, 9, c.Y), Color3.fromRGB(90, 90, 96), Enum.Material.Metal, true)
		local lamp = newPart(m, "Lamp", Vector3.new(2.4, 0.6, 1.2), at(c.X, 18.2, c.Y), Color3.fromRGB(255, 236, 190), Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 120
		light.Range = 60
		light.Brightness = 4
		light.Color = Color3.fromRGB(255, 226, 170)
		light.Parent = lamp
	end
	m.Parent = lair
	return pool
end

local function lotSpot(raft: Model): (CFrame?, number?)
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil, nil
	end
	local origin = Vector3.new(x, 0, z)
	local town = Places.TownOf(raft) or origin
	local half: Vector2 = C.LotHalf
	local e = Places.Get(C.Place)
	local centre: Vector3
	if e then
		local pc = town + Places.Offset(e.Bearing, e.Distance)
		local toward = flat(origin - pc)
		local dir = if toward.Magnitude > 1 then toward.Unit else -Places.NORTH
		local r = Places.Radius(e)
		centre = pc + dir * ((if r > 1 then r else C.PlaceRadius) + C.FromPlace + half.Y)
	else
		centre = origin + Places.Offset(C.FallbackBearing, C.FallbackDistance)
	end
	local toward = flat(origin - centre)
	local face = if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis
	local top = SURFACE + C.LotRise
	return CFrame.lookAt(Vector3.new(centre.X, top, centre.Z), Vector3.new(centre.X, top, centre.Z) + face), top
end

local function build(raft: Model): Bus?
	local lot, top = lotSpot(raft)
	if not lot or not top then
		return nil
	end
	local half: Vector2 = C.LotHalf
	local lair = Instance.new("Model")
	lair.Name = raft.Name
	lair:SetAttribute("RaftName", raft.Name)
	lair:SetAttribute("BossFightRaft", raft.Name)
	local pool = buildLot(lair, lot, half, top)
	local homeL: Vector3 = C.HomeOffset
	local home = lot * CFrame.new(homeL.X, 0, homeL.Z) * CFrame.Angles(0, math.rad(C.HomeYaw), 0)

	local model = Instance.new("Model")
	model.Name = "BigYellow"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- body + belly arrive together (BigYellow.client waits)
	local body = newPart(model, "Body", C.BodySize, home, Color3.fromRGB(250, 190, 30))
	body.Transparency = 1
	body.CanQuery = true
	local belly = newPart(model, "Belly", Vector3.new(3, 4.5, 1.6), home, Color3.fromRGB(255, 150, 110), Enum.Material.Neon)
	belly.Shape = Enum.PartType.Ball
	belly.Transparency = 1 -- the skin shows the belly; BigYellow.client adds a soft glow when it opens
	belly.CanQuery = true
	belly:SetAttribute("Open", false)
	CollectionService:AddTag(belly, "BossWeakSpot")
	model.PrimaryPart = body
	model:SetAttribute("BossName", "Big Yellow")
	model:SetAttribute("Difficulty", C.Difficulty)
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("BossFightRaft", raft.Name)
	model.Parent = lair
	lair.Parent = folder
	CollectionService:AddTag(model, "BossBar")

	local bus: Bus = {
		raft = raft, lair = lair, model = model, body = body, belly = belly, pool = pool, lot = lot, half = half, top = top,
		home = home, pos = home.Position, yaw = select(2, home:ToOrientation()), state = "Sleep", health = C.MinHealth,
		maxHealth = C.MinHealth, phase = 1, step = 0, busy = false, nextAttack = 0, retryAt = 0, token = 0, saidLow = false,
		hidden = false, lastNear = 0, roamAt = 0, roamTo = nil, telegraphs = {}, group = "BigYellow_" .. raft.Name,
	}
	setState(bus, "Sleep")
	setMove(bus, "Idle")
	place(bus)
	bus.beatConn = raft:GetAttributeChangedSignal("Beat_BigYellow"):Connect(function()
		if raft:GetAttribute("Beat_BigYellow") == nil and (bus.state == "Won" or bus.state == "Gone") then
			-- a new run: Bus 7 is back in its spot (rebuilt so the kiddie pool is back too)
			task.defer(function()
				local r = bus.raft
				BigYellowService._drop(r)
				BigYellowService._ensure(r)
			end)
		end
	end)
	task.spawn(mainLoop, bus)
	return bus
end

local function ensure(raft: Model)
	if buses[raft] or not raft.Parent then
		return
	end
	local bus = build(raft)
	if bus then
		buses[raft] = bus
		if raft:GetAttribute("Beat_BigYellow") == true then
			setState(bus, "Gone") -- already beaten this run (a rejoin): it moved out
			if bus.pool then
				bus.pool.Parent = nil
			end
			bus.pos -= Vector3.new(0, 40, 0)
			place(bus)
			clipboard(bus, bus.home.Position)
		end
	end
end

local function drop(raft: Model)
	local bus = buses[raft]
	if bus then
		bus.token += 1
		clearFighters(bus)
		bus.state = "Gone"
		MutantService.Clear(bus.group)
		if bus.beatConn then
			bus.beatConn:Disconnect()
		end
		bus.lair:Destroy()
		buses[raft] = nil
	end
end
BigYellowService._ensure = ensure
BigYellowService._drop = drop

function BigYellowService.Init()
	if not C.Enabled then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "BigYellows"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "BigYellow"
	remote.Parent = remotes
	-- Shooters (GunService): a shot on the open belly lands like a hit (your own raft's Big Yellow only).
	ShotNow.Register("BigYellow", function(inst: Instance): Instance?
		for _, bus in buses do
			if bus.belly == inst then
				return inst
			end
		end
		return nil
	end, function(player: Player, target: Instance, _at: Vector3)
		local raft = RaftService.GetPlayRaft(player)
		local bus = raft and buses[raft]
		if bus and bus.belly == target then
			onHit(player)
		end
	end)
end

function BigYellowService.Start()
	if not C.Enabled then
		return
	end
	remote.OnServerEvent:Connect(function(player: Player, action: any)
		if action == "Hit" then
			onHit(player)
		end
	end)
	local rafts = workspace:WaitForChild("Rafts")
	local function watch(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.defer(ensure, raft)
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
		heardKev[p] = nil
		for _, set in activeFighters do
			set[p] = nil
		end
	end)
	-- Studio test hook: ServerStorage.BigYellowDebug:Invoke(player, what): "tp" puts the player on the lot by the
	-- bus, "fight" starts the fight now (any time of day), "win" beats it. Everything the client needs is in the
	-- model's attributes (State, Move, Home), so the client sees each of these like a real one.
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "BigYellowDebug"
		hook.OnInvoke = function(player: Player, what: string?)
			local raft = RaftService.GetPlayRaft(player)
			local bus = raft and buses[raft]
			local root = aliveRoot(player)
			if not bus then
				return false
			end
			if what == "fight" then
				bus.retryAt = 0
				if bus.state == "Sleep" or bus.state == "Roam" then
					setState(bus, "Roam")
					startFight(bus)
				end
			elseif what == "win" then
				if bus.state == "Fight" then
					win(bus)
				end
			elseif root then
				root.CFrame = CFrame.new(bus.pos + (bus.pos - bus.lot.Position).Unit * 0 - bus.lot.LookVector * 30 + Vector3.new(0, 4, 0))
			end
			return true
		end
		hook.Parent = game:GetService("ServerStorage")
	end
end

return BigYellowService
