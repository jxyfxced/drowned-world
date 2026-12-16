--!strict
-- The update bosses (story.md "The update bosses"; Config.UPDATE_BOSSES; a/new-bosses 2026-12-14): Gulp (Splash Cove),
-- Pelly (Batiste Shrimp Docks), Putt-Putt (Gator Golf), Big Red (Fire Station), Cartzilla (SuperMart), The Keeper
-- (Lighthouse). HELD for a later update: nothing here runs unless UpdateBosses.On() (Config.UPDATE_BOSSES.Enabled, or
-- in Studio workspace attribute "UpdateBosses" = true, which can be set while the game runs).
--
-- One data-driven fight loop for all six (each boss's moves, sizes and story bits are in Config.UPDATE_BOSSES.Bosses):
--   Idle  - sits in its home: an above-water lair built from parts next to its place, on the side facing the raft.
--   Wake  - a crew player within WakeRange: the first time per run the crew sees the boss's origin film (Cutscenes
--           "Origin<Id>"), then the short fight intro ("Intro<Id>"); later visits only the intro.
--   Fight - moves from the boss's Pattern, each shows its tell first (a red lane / ring / spots, Telegraph seconds):
--             Lane  - a red lane toward a player; Rush = the boss charges down it, else a sweep along it hurts.
--             Ring  - a red ring round the boss; Jumpable = jump it, else step out.
--             Spots - red circles on players (and near them); they land there.
--             Cloud - looks only (ink, fog): the client darkens the screen edge for a few seconds.
--           After the move marked Weak the boss is tired for TiredSeconds: its weak spot (part "Weak", tag
--           BossWeakSpot, attribute Open) glows; only hits there count. Angry under AngryShare: faster tells.
--           Bosses never raid: they only hurt players (GearService.Hurt), never raft floors.
--   Won   - Beat_<Id> on the raft (TrophyService gives the trophy), loot + Ship's Log + the clue note for each fighter;
--           the boss does its beaten pose (Keeper: turns back into old Walt) and stays calm ("Gone").
--   Lost  - no fighter near for LeaveGrace s: full health, back to Idle.
-- Replicated: workspace.UpdateBosses.<raft name>.<Id> (Model "Lair") holds the boss Model (tag BossBar, Atomic) with
--   attributes BossId, BossName, Health, MaxHealth, State ("Idle"|"Intro"|"Fight"|"Won"), Move, MoveAt, MoveTell, Home
--   (CFrame), Angry; parts "Body" (hit box) and "Weak" (weak spot).
-- Remotes.UpdateBoss: client -> server "Hit", bossId. Server -> client "Push" v; "Fx" kind, at, bossId; "Hit" ok, reason;
--   "Won" reward, at.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local Cutscenes = require(Shared:WaitForChild("Cutscenes"))
local UpdateBosses = require(Shared:WaitForChild("UpdateBosses"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService")) :: any
local InventoryService = require(Services:WaitForChild("InventoryService")) :: any
local ShipsLogService = require(Services:WaitForChild("ShipsLogService")) :: any
local CutsceneService = require(Services:WaitForChild("CutsceneService")) :: any
local HitMarkerService = require(Services:WaitForChild("HitMarkerService")) :: any
local GearService = require(Services:WaitForChild("GearService")) :: any
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow"))

local UpdateBossService = {}

local U = (Config :: any).UPDATE_BOSSES
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local STEP = 0.05
local RED = Color3.fromRGB(255, 40, 30)

type Boss = {
	id: string,
	c: any,
	raft: Model,
	lair: Model,
	model: Model,
	body: BasePart,
	weak: BasePart,
	centre: CFrame, -- lair centre on its top surface, -Z = toward the raft
	half: Vector2,
	top: number,
	home: CFrame,
	pos: Vector3,
	yaw: number,
	state: string,
	health: number,
	maxHealth: number,
	step: number,
	busy: boolean,
	nextAttack: number,
	retryAt: number,
	token: number,
	lastNear: number,
	telegraphs: { BasePart },
}

local folder: Folder? = nil
local remote: RemoteEvent? = nil
local bosses: { [Model]: { [string]: Boss } } = {}
local lastHit: { [Player]: number } = {}
local started = false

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

local function crew(b: Boss): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") ~= true and RaftService.GetPlayRaft(p) == b.raft then
			table.insert(list, p)
		end
	end
	return list
end

local function near(b: Boss, range: number): { Player }
	local list = {}
	for _, p in crew(b) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(b.centre.Position)).Magnitude <= range then
			table.insert(list, p)
		end
	end
	return list
end

local function fighters(b: Boss): { Player }
	return near(b, b.c.LeashRange or U.LeashRange)
end

local function homeCF(b: Boss): CFrame
	return CFrame.new(b.pos) * CFrame.Angles(0, b.yaw, 0)
end

local function place(b: Boss)
	local cf = homeCF(b)
	b.body.CFrame = cf * CFrame.new(b.c.BodyOffset)
	b.weak.CFrame = cf * CFrame.new(b.c.WeakOffset)
	b.model:SetAttribute("Home", cf)
end

local function setMove(b: Boss, move: string, tell: number?)
	b.model:SetAttribute("Move", move)
	b.model:SetAttribute("MoveAt", workspace:GetServerTimeNow())
	b.model:SetAttribute("MoveTell", tell or 0)
end

local function fx(b: Boss, kind: string, at: Vector3?)
	local r = remote
	if not r then
		return
	end
	for _, p in near(b, 320) do
		r:FireClient(p, "Fx", kind, at or b.body.Position, b.id)
	end
end

local function setState(b: Boss, state: string)
	b.state = state
	b.model:SetAttribute("State", state)
	b.model:SetAttribute("BossActive", if state == "Fight" then true else nil)
	b.model:SetAttribute("Health", b.health)
	b.model:SetAttribute("MaxHealth", b.maxHealth)
end

local function telegraph(b: Boss, size: Vector3, cf: CFrame, shape: Enum.PartType): BasePart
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
	part.Parent = b.lair
	table.insert(b.telegraphs, part)
	return part
end

local function circle(b: Boss, at: Vector3, radius: number): BasePart
	return telegraph(b, Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(at.X, b.top + 0.12, at.Z) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
end

local function strip(b: Boss, from: Vector3, to: Vector3, width: number): BasePart
	local a, c = flat(from), flat(to)
	local len = math.max(1, (c - a).Magnitude)
	local mid = (a + c) / 2
	local y = b.top + 0.12
	return telegraph(b, Vector3.new(width, 0.2, len), CFrame.lookAt(Vector3.new(mid.X, y, mid.Z), Vector3.new(c.X, y, c.Z) + Vector3.new(0, 0, 1e-3)), Enum.PartType.Block)
end

local function clearTelegraphs(b: Boss)
	for _, t in b.telegraphs do
		t:Destroy()
	end
	table.clear(b.telegraphs)
end

local function hurt(b: Boss, p: Player, amount: number, push: Vector3, hitSet: { [Player]: boolean })
	if hitSet[p] or p:GetAttribute("Dodging") == true or GearService.IsSafe(p) then
		return
	end
	local root, hum = aliveRoot(p)
	if not root or not hum then
		return
	end
	hitSet[p] = true
	GearService.Hurt(hum, amount)
	if remote then
		(remote :: RemoteEvent):FireClient(p, "Push", push)
	end
end

local function toLocal(b: Boss, world: Vector3): Vector3
	return b.centre:PointToObjectSpace(world)
end

local function toWorld(b: Boss, x: number, z: number): Vector3
	local p = b.centre:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(p.X, b.top, p.Z)
end

local function clampIn(b: Boss, world: Vector3, margin: number): Vector3
	local l = toLocal(b, world)
	local hx, hz = math.max(1, b.half.X - margin), math.max(1, b.half.Y - margin)
	return toWorld(b, math.clamp(l.X, -hx, hx), math.clamp(l.Z, -hz, hz))
end

local function yawOf(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

local function turnTo(b: Boss, at: Vector3, dt: number, rate: number)
	local f = flat(at - b.pos)
	if f.Magnitude > 0.3 then
		local delta = (yawOf(f.Unit) - b.yaw + math.pi) % (2 * math.pi) - math.pi
		b.yaw += delta * math.min(1, dt * rate)
	end
end

local function hold(b: Boss, my: number, seconds: number, each: ((number) -> ())?): boolean
	local t0 = os.clock()
	local last = t0
	while os.clock() - t0 < seconds do
		task.wait(STEP)
		if b.token ~= my or b.state ~= "Fight" then
			return false
		end
		local now = os.clock()
		if each then
			each(now - last)
		end
		last = now
		place(b)
	end
	return true
end

local function pickTarget(b: Boss): BasePart?
	local list = {}
	for _, p in fighters(b) do
		local root = aliveRoot(p)
		if root and root.Position.Y < b.top + 16 then
			table.insert(list, root)
		end
	end
	if #list == 0 then
		return nil
	end
	return list[math.random(1, #list)]
end

local function tell(b: Boss): number
	return if b.model:GetAttribute("Angry") == true then U.AngryTell else U.Telegraph
end

-- Moves ---------------------------------------------------------------------------------------------------------------

local function moveName(m: any, fallback: string?): string
	if m and typeof(m.Name) == "string" and m.Name ~= "" then
		return m.Name
	end
	return if typeof(fallback) == "string" and fallback ~= "" then fallback else "Attack"
end

local function lane(b: Boss, my: number, m: any, target: BasePart, key: string?)
	local name = moveName(m, key)
	local dir = flat(target.Position - b.pos)
	dir = if dir.Magnitude > 0.5 then dir.Unit else -b.centre.LookVector
	local to = clampIn(b, b.pos + dir * m.Length, 4)
	setMove(b, name .. "Tell", tell(b))
	strip(b, b.pos, to, m.Width)
	b.yaw = yawOf(dir)
	fx(b, name .. "Tell")
	if not hold(b, my, tell(b)) then
		return
	end
	clearTelegraphs(b)
	setMove(b, name)
	fx(b, name)
	local hitSet: { [Player]: boolean } = {}
	local from = b.pos
	local seconds = if m.Rush then (to - from).Magnitude / (m.Speed or 40) else (m.Seconds or 0.6)
	local t0 = os.clock()
	hold(b, my, math.max(0.3, seconds), function()
		local a = math.clamp((os.clock() - t0) / math.max(0.3, seconds), 0, 1)
		if m.Rush then
			b.pos = from:Lerp(to, a)
		end
		local seg = flat(to - from)
		for _, p in fighters(b) do
			local root = aliveRoot(p)
			if root and root.Position.Y < b.top + 8 then
				local rel = flat(root.Position - from)
				local along = rel:Dot(seg.Unit)
				local side = (rel - seg.Unit * along).Magnitude
				local reach = if m.Rush then seg.Magnitude * a else seg.Magnitude
				if along >= -2 and along <= reach + 2 and side <= m.Width / 2 then
					hurt(b, p, m.Damage, seg.Unit * (m.Push or 40) + Vector3.new(0, 16, 0), hitSet)
				end
			end
		end
	end)
end

local function ring(b: Boss, my: number, m: any, key: string?)
	local name = moveName(m, key)
	setMove(b, name .. "Tell", tell(b))
	circle(b, b.pos, m.Radius)
	fx(b, name .. "Tell")
	if not hold(b, my, tell(b)) then
		return
	end
	clearTelegraphs(b)
	setMove(b, name, m.Seconds or 0.8)
	fx(b, name)
	local hitSet: { [Player]: boolean } = {}
	hold(b, my, m.Seconds or 0.8, function()
		for _, p in fighters(b) do
			local root, hum = aliveRoot(p)
			if root and hum and (flat(root.Position) - flat(b.pos)).Magnitude <= m.Radius and root.Position.Y < b.top + 7
				and (not m.Jumpable or hum.FloorMaterial ~= Enum.Material.Air) then
				local away = flat(root.Position - b.pos)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				hurt(b, p, m.Damage, away * (m.Push or 40) + Vector3.new(0, 16, 0), hitSet)
			end
		end
	end)
end

local function spots(b: Boss, my: number, m: any, target: BasePart, key: string?)
	local name = moveName(m, key)
	local list = { clampIn(b, target.Position, 3) }
	for i = 2, m.Count or 1 do
		local a = math.random() * 2 * math.pi
		table.insert(list, clampIn(b, target.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * (8 + 4 * i), 3))
	end
	turnTo(b, target.Position, 1, 10)
	setMove(b, name .. "Tell", tell(b))
	for _, at in list do
		circle(b, at, m.Radius)
	end
	fx(b, name .. "Tell", list[1])
	if not hold(b, my, tell(b)) then
		return
	end
	clearTelegraphs(b)
	setMove(b, name)
	if m.Leap then -- the boss itself lands on the first spot (Pelly's dive, Big Red's ladder, the Snap)
		local d = flat(list[1] - b.pos)
		if d.Magnitude > 6 then
			b.pos = Vector3.new(list[1].X, b.pos.Y, list[1].Z) - d.Unit * 6
		end
	end
	local hitSet: { [Player]: boolean } = {}
	for _, at in list do
		fx(b, name, at)
		for _, p in fighters(b) do
			local root = aliveRoot(p)
			if root and (flat(root.Position) - flat(at)).Magnitude <= m.Radius and root.Position.Y < b.top + 9 then
				local away = flat(root.Position - at)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				hurt(b, p, m.Damage, away * (m.Push or 30) + Vector3.new(0, 18, 0), hitSet)
			end
		end
	end
	hold(b, my, 0.6)
end

local function cloud(b: Boss, my: number, m: any, key: string?)
	local name = moveName(m, key)
	setMove(b, name, m.Seconds or 3)
	fx(b, name)
	hold(b, my, 1.2)
end

local function tired(b: Boss, my: number)
	setMove(b, "Weak", b.c.TiredSeconds)
	b.weak:SetAttribute("Open", true)
	fx(b, "Weak")
	hold(b, my, b.c.TiredSeconds)
	if b.token == my then
		b.weak:SetAttribute("Open", false)
	end
end

local function attack(b: Boss)
	local my = b.token
	local target = pickTarget(b)
	if target then
		local pattern = b.c.Pattern
		b.step = b.step % #pattern + 1
		local moveKey = pattern[b.step]
		local m = b.c.Moves[moveKey]
		if m then
			if m.Kind == "Lane" then
				lane(b, my, m, target, moveKey)
			elseif m.Kind == "Ring" then
				ring(b, my, m, moveKey)
			elseif m.Kind == "Spots" then
				spots(b, my, m, target, moveKey)
			else
				cloud(b, my, m, moveKey)
			end
			if b.token == my and m.Weak then
				tired(b, my)
			end
		end
	end
	if b.token == my then
		clearTelegraphs(b)
		setMove(b, "Idle")
		b.busy = false
		local angry = b.model:GetAttribute("Angry") == true
		b.nextAttack = os.clock() + (if angry then U.AngryGap else U.Gap)
	end
end

-- Hits and the end ----------------------------------------------------------------------------------------------------

local function clueNote(b: Boss, at: Vector3)
	local old = b.lair:FindFirstChild("Clue")
	if old then
		old:Destroy()
	end
	local board = Instance.new("Part")
	board.Name = "Clue"
	board.Size = Vector3.new(1.6, 0.15, 2.2)
	board.CFrame = CFrame.new(at.X, b.top + 0.1, at.Z) * CFrame.Angles(0, math.rad(20), 0)
	board.Anchored = true
	board.CanCollide = false
	board.Color = Color3.fromRGB(245, 240, 225)
	board.Material = Enum.Material.SmoothPlastic
	board.Parent = b.lair
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Read"
	prompt.ObjectText = b.c.ClueTitle
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	prompt.Triggered:Connect(function(player)
		local ex = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Explore")
		if ex and ex:IsA("RemoteEvent") then
			ex:FireClient(player, "Note", b.c.ClueTitle, b.c.ClueText)
		end
	end)
end

local function win(b: Boss)
	b.token += 1
	clearTelegraphs(b)
	b.weak:SetAttribute("Open", false)
	b.busy = true
	b.health = 0
	setState(b, "Won")
	b.model:SetAttribute("Angry", nil)
	setMove(b, "Death")
	fx(b, "Beaten")
	b.raft:SetAttribute("Beat_" .. b.id, true) -- trophy (TrophyService, Config.BOSS_TROPHY)
	local at = b.body.Position + Vector3.new(0, 4, 0)
	for _, p in fighters(b) do
		for item, n in b.c.Reward do
			InventoryService.Add(p, item, n)
		end
		ShipsLogService.AddEntry(p, b.c.LogEntry)
		ShipsLogService.AddEntry(p, b.c.ClueLog)
		if remote then
			(remote :: RemoteEvent):FireClient(p, "Won", b.c.Reward, at)
		end
	end
	clueNote(b, b.pos + homeCF(b).RightVector * 8)
end

local staggerAccum: { [Model]: number } = {}
local function onHit(player: Player, id: any, hitPart: Instance?, hitPos: Vector3?)
	local raft = RaftService.GetPlayRaft(player)
	local set = raft and bosses[raft]
	local b = set and typeof(id) == "string" and set[id]
	if not b or b.state ~= "Fight" then
		return
	end
	local gun = ShotNow.Gun(player)
	local t = os.clock()
	if not gun and t - (lastHit[player] or 0) < U.HitCooldown then
		return
	end
	if not gun then
		lastHit[player] = t
	end
	local r = aliveRoot(player)
	if not r then
		return
	end
	local bodyPos = b.body.Position
	local hitAt = hitPos or bodyPos
	if gun or (r.Position - bodyPos).Magnitude <= U.HitRange + b.body.Size.Magnitude * 0.65 then
		-- Direct body/head/limb combat (zero floating target-circle gimmick):
		local lname = if hitPart then string.lower(hitPart.Name) else ""
		local isHead = lname:find("head") ~= nil or lname:find("jaw") ~= nil or hitAt.Y > bodyPos.Y + b.body.Size.Y * 0.25
		local baseDmg = GearService.Damage(player, U.HitDamage, "Boss")
		local damage = math.round(baseDmg * (if isHead then 1.5 else 1))
		b.health = math.max(0, b.health - damage)
		b.model:SetAttribute("Health", b.health)
		HitMarkerService.Show(player, hitAt, damage, nil, isHead)
		if remote then
			(remote :: RemoteEvent):FireClient(player, "Hit", true, if isHead then "crit" else "hit")
		end
		-- Damage-driven Stagger / Interrupt: sustained damage (~16% MaxHealth) staggers & interrupts charge-up
		staggerAccum[b.model] = (staggerAccum[b.model] or 0) + damage
		if b.health <= 0 then
			staggerAccum[b.model] = nil
			win(b)
		elseif staggerAccum[b.model] >= math.max(40, b.maxHealth * 0.16) then
			staggerAccum[b.model] = 0
			clearTelegraphs(b)
			b.busy = false
			b.nextAttack = os.clock() + 1.8
			b.model:SetAttribute("Mood", "Stagger")
			b.model:SetAttribute("MoodAt", workspace:GetServerTimeNow())
			setMove(b, "Hurt")
			fx(b, "Stagger", hitAt)
		elseif b.health <= b.maxHealth * U.AngryShare and b.model:GetAttribute("Angry") ~= true then
			b.model:SetAttribute("Angry", true)
			fx(b, "Angry")
		end
	end
end

-- Flow ----------------------------------------------------------------------------------------------------------------

local function reset(b: Boss)
	b.token += 1
	clearTelegraphs(b)
	b.weak:SetAttribute("Open", false)
	b.busy = false
	b.step = 0
	b.health = b.maxHealth
	b.model:SetAttribute("Angry", nil)
	b.pos = b.home.Position
	b.yaw = select(2, b.home:ToOrientation())
	setState(b, "Idle")
	setMove(b, "Idle")
	place(b)
	b.retryAt = os.clock() + U.RetrySeconds
end

local function startFight(b: Boss)
	local n = math.max(1, #fighters(b))
	b.maxHealth = math.clamp(b.c.HpPerPlayer * n, b.c.MinHealth, b.c.MaxHealth)
	b.health = b.maxHealth
	b.step, b.busy = 0, false
	b.nextAttack = os.clock() + 1.5
	b.lastNear = os.clock()
	setState(b, "Fight")
	setMove(b, "Idle")
end

local function wake(b: Boss, by: Player)
	if b.state ~= "Idle" or os.clock() < b.retryAt then
		return
	end
	setState(b, "Intro")
	setMove(b, "Roar")
	local seen = b.raft:GetAttribute("SeenOrigin_" .. b.id) == true
	local length = 0
	if not seen then
		b.raft:SetAttribute("SeenOrigin_" .. b.id, true)
		b.model:SetAttribute("Origin", true) -- the client hides the boss while its origin film plays (the film has its own)
		CutsceneService.PlayForCrew(by, "Origin" .. b.id, b.home)
		length += Cutscenes.Length("Origin" .. b.id)
	end
	task.delay(length, function()
		b.model:SetAttribute("Origin", nil)
		if b.state == "Intro" and b.lair.Parent then
			CutsceneService.PlayForCrew(by, "Intro" .. b.id, b.home)
			task.delay(math.max(1, Cutscenes.Length("Intro" .. b.id) - 0.3), function()
				if b.state == "Intro" and b.lair.Parent then
					startFight(b)
				end
			end)
		end
	end)
end

local function mainLoop(b: Boss)
	local last = os.clock()
	local nextCheck = 0
	while b.lair.Parent do
		local now = os.clock()
		local dt = math.min(0.2, now - last)
		last = now
		if b.state == "Idle" or b.state == "Won" then
			if now >= nextCheck then
				nextCheck = now + 0.5
				if b.state == "Idle" then
					for _, p in near(b, b.c.WakeRange or U.WakeRange) do
						wake(b, p)
						break
					end
				end
			end
			task.wait(0.25)
			continue
		elseif b.state == "Fight" then
			if now >= nextCheck then
				nextCheck = now + 0.5
				if #fighters(b) > 0 then
					b.lastNear = now
				elseif now - b.lastNear > U.LeaveGrace then
					reset(b)
					continue
				end
			end
			if not b.busy then
				local target = pickTarget(b)
				if target then
					turnTo(b, target.Position, dt, 2.5)
				end
				place(b)
				if now >= b.nextAttack then
					b.busy = true
					task.spawn(attack, b)
				end
			end
		end
		task.wait(STEP)
	end
end

-- Building a lair -----------------------------------------------------------------------------------------------------

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- The props that say where you are (each a few parts, light for phones). Lair space: x across, -z toward the raft.
local PROPS: { [string]: (Model, CFrame, Vector2) -> () } = {
	WavePool = function(m, c, h) -- the wave-pool deck: blue pool tiles, a slide tower with a curling slide, the gate sign
		part(m, "Pool", Vector3.new(h.X * 1.2, 0.3, h.Y * 0.8), c * CFrame.new(0, 0.05, 6), Color3.fromRGB(70, 190, 230), Enum.Material.Glass).Transparency = 0.25
		local tower = part(m, "SlideTower", Vector3.new(8, 22, 8), c * CFrame.new(h.X - 6, 11, h.Y - 6), Color3.fromRGB(250, 200, 60), Enum.Material.Metal)
		tower.CanCollide = true
		for i = 0, 5 do
			part(m, "Slide", Vector3.new(4, 1, 8), c * CFrame.new(h.X - 12 - i * 5, 19 - i * 3.4, h.Y - 8 - i * 3) * CFrame.Angles(math.rad(-22), math.rad(-25), 0), Color3.fromRGB(40, 140, 240), Enum.Material.Plastic)
		end
		part(m, "Sign", Vector3.new(7, 4, 0.4), c * CFrame.new(-h.X + 5, 3, -h.Y + 3), Color3.fromRGB(255, 255, 255))
	end,
	IceHouse = function(m, c, h) -- the ice-house roof: a tin roof, the nest of nets and buoys, piled shrimp boxes
		part(m, "Nest", Vector3.new(16, 3, 16), c * CFrame.new(0, 1.2, h.Y - 10), Color3.fromRGB(120, 100, 70), Enum.Material.Fabric, Enum.PartType.Cylinder).CFrame = c * CFrame.new(0, 1.2, h.Y - 10) * CFrame.Angles(0, 0, math.rad(90))
		for i = 1, 6 do
			local a = i / 6 * 2 * math.pi
			part(m, "Buoy", Vector3.new(2, 2, 2), c * CFrame.new(math.cos(a) * 8, 2.6, h.Y - 10 + math.sin(a) * 8), if i % 2 == 0 then Color3.fromRGB(255, 120, 30) else Color3.fromRGB(250, 250, 250), Enum.Material.Plastic, Enum.PartType.Ball)
		end
		part(m, "Vent", Vector3.new(3, 5, 3), c * CFrame.new(-h.X + 6, 2.5, 4), Color3.fromRGB(170, 170, 165), Enum.Material.Metal).CanCollide = true
	end,
	Windmill = function(m, c, h) -- the mini-golf hill: felt greens, a flag, the empty windmill crater on hole 9
		part(m, "Green", Vector3.new(h.X * 1.4, 0.3, h.Y * 1.2), c * CFrame.new(0, 0.05, 0), Color3.fromRGB(70, 180, 70), Enum.Material.Fabric)
		part(m, "Crater", Vector3.new(0.4, 18, 18), c * CFrame.new(-h.X + 14, 0.1, h.Y - 14) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 70, 50), Enum.Material.Mud, Enum.PartType.Cylinder)
		part(m, "FlagPole", Vector3.new(0.3, 7, 0.3), c * CFrame.new(h.X - 6, 3.5, -h.Y + 8), Color3.fromRGB(240, 240, 240))
		part(m, "Flag", Vector3.new(0.1, 1.6, 2.4), c * CFrame.new(h.X - 6, 6.2, -h.Y + 9.2), Color3.fromRGB(250, 60, 50))
	end,
	HoseTower = function(m, c, h) -- the station's back apron: the hose-drying tower, a ladder truck, hoses on the ground
		local t = part(m, "HoseTower", Vector3.new(9, 30, 9), c * CFrame.new(0, 15, h.Y - 6), Color3.fromRGB(180, 70, 50), Enum.Material.Brick)
		t.CanCollide = true
		part(m, "Truck", Vector3.new(8, 7, 22), c * CFrame.new(-h.X + 8, 3.5, 0), Color3.fromRGB(210, 30, 30), Enum.Material.Metal).CanCollide = true
		part(m, "Ladder", Vector3.new(2, 0.6, 24), c * CFrame.new(-h.X + 8, 8, -4) * CFrame.Angles(math.rad(12), 0, 0), Color3.fromRGB(200, 200, 200), Enum.Material.Metal)
		for i = 1, 4 do
			part(m, "Hose", Vector3.new(0.8, 0.8, 14), c * CFrame.new(-6 + i * 3, 0.4, -4 + i * 2) * CFrame.Angles(0, i * 0.6, 0), Color3.fromRGB(230, 200, 120), Enum.Material.Fabric, Enum.PartType.Cylinder)
		end
	end,
	CartCorral = function(m, c, h) -- the roof parking deck: lines, the cart-return shelter, the aid pallets under a tarp
		for i = -3, 3 do
			part(m, "Line", Vector3.new(0.4, 0.05, 12), c * CFrame.new(i * 8, 0.05, -h.Y + 10), Color3.fromRGB(250, 250, 250))
		end
		part(m, "Corral", Vector3.new(14, 6, 0.5), c * CFrame.new(h.X - 10, 3, h.Y - 8), Color3.fromRGB(200, 40, 40), Enum.Material.Metal)
		part(m, "Pallets", Vector3.new(10, 4, 8), c * CFrame.new(-h.X + 8, 2, h.Y - 8), Color3.fromRGB(70, 110, 190), Enum.Material.Fabric).CanCollide = true
	end,
	Gallery = function(m, c, h) -- the keeper's yard under the lighthouse: rocks, a rail, the keeper's hut, the cistern
		for i = 1, 8 do
			local a = i / 8 * 2 * math.pi
			part(m, "Rail", Vector3.new(0.5, 3.5, 0.5), c * CFrame.new(math.cos(a) * (h.X - 2), 1.75, math.sin(a) * (h.Y - 2)), Color3.fromRGB(240, 240, 240), Enum.Material.Metal)
		end
		part(m, "Hut", Vector3.new(10, 8, 8), c * CFrame.new(-h.X + 8, 4, h.Y - 7), Color3.fromRGB(240, 235, 220), Enum.Material.WoodPlanks).CanCollide = true
		part(m, "Cistern", Vector3.new(5, 4, 5), c * CFrame.new(h.X - 6, 2, h.Y - 6), Color3.fromRGB(110, 110, 105), Enum.Material.Concrete, Enum.PartType.Cylinder).CFrame = c * CFrame.new(h.X - 6, 2, h.Y - 6) * CFrame.Angles(0, 0, math.rad(90))
	end,
}

local function lairSpot(raft: Model, c: any): (CFrame?, number?)
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil, nil
	end
	local origin = Vector3.new(x, 0, z)
	local town = Places.TownOf(raft) or origin
	local half: Vector2 = c.LairHalf
	local pc: Vector3
	local r = c.PlaceRadius or 80
	if c.Landmark then
		local L = (Config :: any).LANDMARKS[c.Landmark]
		pc = town + Places.Offset(L.Bearing, L.Distance * Config.MAP_SPREAD)
	else
		local e = Places.Get(c.Place)
		if e then
			pc = town + Places.Offset(e.Bearing, e.Distance)
			local rr = Places.Radius(e)
			if rr > 1 then
				r = rr
			end
		else
			pc = origin + Places.Offset(c.FallbackBearing or 0, 600)
		end
	end
	local toward = flat(origin - pc)
	local dir = if toward.Magnitude > 1 then toward.Unit else -Places.NORTH
	local centre = pc + dir * (r + (c.FromPlace or 20) + half.Y)
	local top = SURFACE + (c.LairRise or 1)
	return CFrame.lookAt(Vector3.new(centre.X, top, centre.Z), Vector3.new(centre.X, top, centre.Z) + dir), top
end

local function build(raft: Model, id: string, c: any): Boss?
	local centre, top = lairSpot(raft, c)
	if not centre or not top or not folder then
		return nil
	end
	local half: Vector2 = c.LairHalf * 1.32 -- scaled-up lair arena matching the larger world & boss
	local raftFolder = (folder :: Folder):FindFirstChild(raft.Name) or Instance.new("Folder")
	raftFolder.Name = raft.Name
	raftFolder.Parent = folder
	local lair = Instance.new("Model")
	lair.Name = id
	local deck = part(lair, "Deck", Vector3.new(half.X * 2, 4, half.Y * 2), centre * CFrame.new(0, -2, 0), c.DeckColor, c.DeckMaterial)
	deck.CanCollide = true
	local fn = PROPS[c.Props]
	if fn then
		fn(lair, centre, half)
	end
	local home = centre * CFrame.new(0, 0, c.HomeZ or 6)

	local model = Instance.new("Model")
	model.Name = "Boss"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local body = part(model, "Body", c.BodySize * 1.35, home, c.Color) -- scaled-up imposing boss hitbox
	body.Transparency = 1
	body.CanCollide = false
	body.CanQuery = true
	local weak = part(model, "Weak", c.WeakSize, home, Color3.fromRGB(255, 150, 110), Enum.Material.Neon, Enum.PartType.Ball)
	weak.Transparency = 1
	weak.CanCollide = false
	weak.CanQuery = false
	weak:SetAttribute("Open", false)
	model.PrimaryPart = body
	model:SetAttribute("BossScale", 1.35)
	model:SetAttribute("BossId", id)
	model:SetAttribute("BossName", c.Name)
	model:SetAttribute("Difficulty", c.Difficulty or 2)
	model:SetAttribute("RaftName", raft.Name)
	model.Parent = lair
	lair.Parent = raftFolder
	CollectionService:AddTag(model, "BossBar")

	local b: Boss = {
		id = id, c = c, raft = raft, lair = lair, model = model, body = body, weak = weak, centre = centre, half = half,
		top = top, home = home, pos = home.Position, yaw = select(2, home:ToOrientation()), state = "Idle",
		health = c.MinHealth, maxHealth = c.MinHealth, step = 0, busy = false, nextAttack = 0, retryAt = 0, token = 0,
		lastNear = 0, telegraphs = {},
	}
	setState(b, if raft:GetAttribute("Beat_" .. id) == true then "Won" else "Idle")
	setMove(b, if b.state == "Won" then "Death" else "Idle")
	place(b)
	task.spawn(mainLoop, b)
	return b
end

local function ensure(raft: Model)
	if bosses[raft] or not raft.Parent then
		return
	end
	local set = {}
	for id, c in U.Bosses do
		local b = build(raft, id, c)
		if b then
			set[id] = b
		end
	end
	bosses[raft] = set
end

local function drop(raft: Model)
	local set = bosses[raft]
	if set then
		for _, b in set do
			b.token += 1
			b.lair:Destroy()
		end
		bosses[raft] = nil
		local f = folder and (folder :: Folder):FindFirstChild(raft.Name)
		if f then
			f:Destroy()
		end
	end
end

local function begin()
	if started then
		return
	end
	started = true
	local f = Instance.new("Folder")
	f.Name = "UpdateBosses"
	f.Parent = workspace
	folder = f
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local rf = Instance.new("Folder")
		rf.Name = "Remotes"
		rf.Parent = ReplicatedStorage
		remotes = rf
	end
	local r = Instance.new("RemoteEvent")
	r.Name = "UpdateBoss"
	r.Parent = remotes
	remote = r
	r.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if action == "Hit" then
			onHit(player, id)
		end
	end)
	-- Direct hit detection on ANY part of an Update Boss's body, head, or limbs (guns, Blorp Blaster, melee)
	ShotNow.Register("UpdateBoss", function(inst: Instance): Instance?
		for _, set in bosses do
			for _, b in set do
				if b.state == "Fight" and inst:IsDescendantOf(b.model) then
					return inst
				end
			end
		end
		return nil
	end, function(player: Player, target: Instance, at: Vector3)
		local raft = RaftService.GetPlayRaft(player)
		for id, b in (raft and bosses[raft]) or {} do
			if target:IsDescendantOf(b.model) then
				onHit(player, id, target, at)
				break
			end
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
	for _, raft in rafts:GetChildren() do
		watch(raft)
	end
	rafts.ChildAdded:Connect(watch)
	rafts.ChildRemoved:Connect(function(raft)
		if raft:IsA("Model") then
			drop(raft)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
	end)
	-- Studio test hook: ServerStorage.UpdateBossDebug:Invoke(player, id, what): "tp" next to it, "fight" now, "win".
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "UpdateBossDebug"
		hook.OnInvoke = function(player: Player, id: string, what: string?)
			local raft = RaftService.GetPlayRaft(player)
			local b = raft and bosses[raft] and bosses[raft][id]
			if not b then
				return false
			end
			if what == "fight" then
				b.retryAt = 0
				if b.state == "Idle" then
					startFight(b)
				end
			elseif what == "win" then
				if b.state == "Fight" then
					win(b)
				end
			else
				local root = aliveRoot(player)
				if root then
					root.CFrame = CFrame.new(b.centre.Position - b.centre.LookVector * (b.half.Y - 4) + Vector3.new(0, 4, 0))
				end
			end
			return true
		end
		hook.Parent = game:GetService("ServerStorage")
	end
end

function UpdateBossService.Init() end

function UpdateBossService.Start()
	if not U then
		return
	end
	if UpdateBosses.On() then
		begin()
	elseif RunService:IsStudio() then -- a tester can turn them on while the game runs
		workspace:GetAttributeChangedSignal(U.TestAttribute):Connect(function()
			if UpdateBosses.On() then
				begin()
			end
		end)
	end
end

return UpdateBossService
