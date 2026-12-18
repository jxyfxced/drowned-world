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
local CanAct = require(Shared:WaitForChild("CanAct"))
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
local MutantService = require(Services:WaitForChild("MutantService")) :: any
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow"))
local BossKit = require((Services.Parent :: Instance):WaitForChild("BossKit"))
local BiomeWorld = require((Services.Parent :: Instance):WaitForChild("BiomeWorld")) :: any

local UpdateBossService = {}

local U = (Config :: any).UPDATE_BOSSES
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local STEP = 0.05
local RED = Color3.fromRGB(255, 40, 30)
local BOSS_SCALE = UpdateBosses.BOSS_SCALE
local GROUND_CLEARANCE = UpdateBosses.GROUND_CLEARANCE

local FLOOR_PART_NAMES: { [string]: boolean } = {
	Deck = true,
	OrganicPlazaDisc = true,
	Green = true,
	Pool = true,
	PoolCoping = true,
	Crater = true,
	Nest = true,
	Line = true,
	SlimeScar = true,
}

type Boss = {
	id: string,
	c: any,
	raft: Model,
	lair: Model,
	model: Model,
	body: BasePart,
	colBody: BasePart,
	weak: BasePart,
	centre: CFrame, -- lair centre on its top surface, -Z = toward the raft
	half: Vector2,
	top: number,
	scale: number,
	bodyOffset: Vector3,
	weakOffset: Vector3,
	bottomOffset: number,
	footprintRadius: number,
	floors: { Instance },
	obstacles: { BasePart },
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
local activeFighters: { [Boss]: { [Player]: boolean } } = {}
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

local function clearFighters(b: Boss)
	local set = activeFighters[b]
	if not set then
		return
	end
	local raftName = b.raft.Name
	for p in set do
		if p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
			p:SetAttribute("ActiveBossRaft", nil)
		end
	end
	activeFighters[b] = nil
end

local function syncFighters(b: Boss)
	if b.state ~= "Fight" then
		clearFighters(b)
		return
	end
	local raftName = b.raft.Name
	local current: { [Player]: boolean } = {}
	for _, p in fighters(b) do
		current[p] = true
		if p:GetAttribute("ActiveBossRaft") ~= raftName then
			p:SetAttribute("ActiveBossRaft", raftName)
		end
	end
	local prev = activeFighters[b]
	if prev then
		for p in prev do
			if not current[p] and p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
				p:SetAttribute("ActiveBossRaft", nil)
			end
		end
	end
	activeFighters[b] = current
end

local function floorTopAt(b: Boss, worldPos: Vector3): number
	return BossKit.FloorY(worldPos, b.floors, b.top, 12, 24)
end

local function homeCF(b: Boss): CFrame
	local floorY = floorTopAt(b, b.pos)
	b.pos = Vector3.new(b.pos.X, floorY, b.pos.Z)
	return CFrame.new(b.pos.X, floorY + GROUND_CLEARANCE, b.pos.Z) * CFrame.Angles(0, b.yaw, 0)
end

local function place(b: Boss)
	local floorY = floorTopAt(b, b.pos)
	b.pos = Vector3.new(b.pos.X, floorY, b.pos.Z)
	local footCF = CFrame.new(b.pos.X, floorY + GROUND_CLEARANCE, b.pos.Z) * CFrame.Angles(0, b.yaw, 0)
	b.body.CFrame = footCF * CFrame.new(b.bodyOffset)
	b.weak.CFrame = footCF * CFrame.new(b.weakOffset)
	b.colBody.CFrame = b.body.CFrame * CFrame.Angles(0, 0, math.rad(90))
	-- Guarantee scaled bounding-box bottom stays cleanly at or above floorTopY + GROUND_CLEARANCE
	local bbCF, bbSize = b.model:GetBoundingBox()
	local minY = bbCF.Position.Y - bbSize.Y * 0.5
	local targetMinY = floorY + GROUND_CLEARANCE
	if minY < targetMinY then
		local lift = Vector3.new(0, targetMinY - minY, 0)
		b.body.CFrame += lift
		b.weak.CFrame += lift
		b.colBody.CFrame += lift
	end
	b.model:SetAttribute("Home", footCF)
	b.model:SetAttribute("FloorTopY", floorY)
	b.model:SetAttribute("BottomOffset", b.bottomOffset)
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
	local active = if state == "Fight" then true else nil
	b.model:SetAttribute("State", state)
	b.model:SetAttribute("BossActive", active)
	b.lair:SetAttribute("BossActive", active)
	b.colBody.CanCollide = (state ~= "Won")
	b.model:SetAttribute("Health", b.health)
	b.model:SetAttribute("MaxHealth", b.maxHealth)
	if state == "Fight" then
		syncFighters(b)
	else
		clearFighters(b)
	end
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
	part:SetAttribute("RaftName", b.raft.Name)
	part.Parent = b.lair
	table.insert(b.telegraphs, part)
	return part
end

local function circle(b: Boss, at: Vector3, radius: number): BasePart
	local y = floorTopAt(b, at) + 0.14
	return telegraph(b, Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
end

local function strip(b: Boss, from: Vector3, to: Vector3, width: number): BasePart
	local a, c = flat(from), flat(to)
	local len = math.max(1, (c - a).Magnitude)
	local mid = (a + c) / 2
	local y = math.max(floorTopAt(b, from), floorTopAt(b, to)) + 0.14
	return telegraph(b, Vector3.new(width, 0.2, len), CFrame.lookAt(Vector3.new(mid.X, y, mid.Z), Vector3.new(c.X, y, c.Z) + Vector3.new(0, 0, 1e-3)), Enum.PartType.Block)
end

local function clearTelegraphs(b: Boss)
	for _, t in b.telegraphs do
		t:Destroy()
	end
	table.clear(b.telegraphs)
end

local function hurt(b: Boss, p: Player, amount: number, push: Vector3, hitSet: { [Player]: boolean })
	if RaftService.GetPlayRaft(p) ~= b.raft then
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
	local dealt = GearService.Hurt(hum, amount)
	if dealt > 0 and Config.PLAYER_KNOCKBACK and remote and push.Magnitude > 0.1 then
		(remote :: RemoteEvent):FireClient(p, "Push", push)
	end
end

local function toLocal(b: Boss, world: Vector3): Vector3
	return b.centre:PointToObjectSpace(world)
end

local function toWorld(b: Boss, x: number, z: number): Vector3
	local p = b.centre:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(p.X, floorTopAt(b, p), p.Z)
end

local function avoidObstacles(b: Boss, world: Vector3): Vector3
	local pos = world
	local r = b.footprintRadius
	for _, obs in b.obstacles do
		if not obs.Parent then
			continue
		end
		local rel = obs.CFrame:PointToObjectSpace(pos)
		local ex = obs.Size.X * 0.5 + r
		local ez = obs.Size.Z * 0.5 + r
		if math.abs(rel.X) < ex and math.abs(rel.Z) < ez then
			local dx = ex - math.abs(rel.X)
			local dz = ez - math.abs(rel.Z)
			if dx < dz then
				rel = Vector3.new(if rel.X >= 0 then ex else -ex, rel.Y, rel.Z)
			else
				rel = Vector3.new(rel.X, rel.Y, if rel.Z >= 0 then ez else -ez)
			end
			local pushed = obs.CFrame:PointToWorldSpace(rel)
			pos = Vector3.new(pushed.X, pos.Y, pushed.Z)
		end
	end
	return pos
end

local function clampIn(b: Boss, world: Vector3, margin: number): Vector3
	local pad = math.max(margin, b.footprintRadius + 2)
	local pos = avoidObstacles(b, world)
	local l = toLocal(b, pos)
	local hx, hz = math.max(1, b.half.X - pad), math.max(1, b.half.Y - pad)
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
			b.pos = clampIn(b, from:Lerp(to, a), 4)
		end
		local seg = flat(to - from)
		local segLen = seg.Magnitude
		local segDir = if segLen > 0.05 then seg.Unit else dir
		for _, p in fighters(b) do
			local root = aliveRoot(p)
			if root and root.Position.Y < b.top + 8 then
				local rel = flat(root.Position - from)
				local along = rel:Dot(segDir)
				local side = (rel - segDir * along).Magnitude
				local reach = if m.Rush then segLen * a else segLen
				if along >= -2 and along <= reach + 2 and side <= m.Width / 2 then
					hurt(b, p, m.Damage, segDir * (m.Push or 40) + Vector3.new(0, 16, 0), hitSet)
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
	if m.Leap then -- the boss physically leaps onto the first spot (Pelly's dive, Big Red's ladder, the Snap)
		local startPos = b.pos
		local d = flat(list[1] - startPos)
		if d.Magnitude > 6 then
			local landPos = clampIn(b, Vector3.new(list[1].X, b.top, list[1].Z) - d.Unit * 6, 4)
			b.yaw = yawOf(d.Unit)
			local t0 = os.clock()
			local leapDur = 0.28
			if not hold(b, my, leapDur, function()
				local alpha = math.clamp((os.clock() - t0) / leapDur, 0, 1)
				b.pos = clampIn(b, startPos:Lerp(landPos, alpha), 4)
			end) then
				return
			end
			b.pos = landPos
			place(b)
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

local function henchmanGroup(b: Boss): string
	return "UB_" .. b.raft.Name .. "_" .. b.id
end

local function spawnEmergingHenchmen(b: Boss, line: string, count: number)
	local group = henchmanGroup(b)
	local slots = math.max(0, 4 - MutantService.Alive(group))
	local spawnCount = math.min(count, slots)
	if spawnCount <= 0 then
		return
	end
	local myTok = b.token
	for i = 1, spawnCount do
		local ang = b.yaw + (i / math.max(1, spawnCount)) * math.pi * 2 + math.random() * 0.6
		local targetWorld = clampIn(b, b.pos + Vector3.new(math.cos(ang) * 16, 0, math.sin(ang) * 16), 4)
		local floorY = floorTopAt(b, targetWorld)
		local loc = toLocal(b, targetWorld)
		local off = Vector2.new(loc.X, loc.Z)
		local baseAreaCF = CFrame.new(b.centre.Position.X, floorY, b.centre.Position.Z) * b.centre.Rotation
		local area = {
			cf = baseAreaCF * CFrame.new(0, -4.5, 0),
			half = Vector2.new(math.max(18, b.half.X - 12), math.max(18, b.half.Y - 12)),
		}
		circle(b, targetWorld, 3.8)
		local m = MutantService.Spawn(line, 1, area, group, off)
		if m and m:IsA("Model") then
			m:SetAttribute("PlayersOnly", true)
			-- Emerge smoothly upward out of the cave floor via area.cf so MutantService step placement doesn't fight PivotTo
			task.spawn(function()
				for step = 1, 11 do
					if not m.Parent or b.token ~= myTok then
						return
					end
					local alpha = step / 11
					local ease = 1 - (1 - alpha) ^ 3
					area.cf = baseAreaCF * CFrame.new(0, -4.5 * (1 - ease), 0)
					task.wait(0.05)
				end
				area.cf = baseAreaCF
			end)
		end
	end
end

local function powerUp(b: Boss, my: number, m: any, key: string?)
	local name = moveName(m, key)
	setMove(b, name .. "Tell", tell(b))
	fx(b, "Angry")
	if not hold(b, my, tell(b)) then
		return
	end
	clearTelegraphs(b)
	setMove(b, "Roar", m.Seconds or 1.2)
	b.model:SetAttribute("PoweredUp", true)
	spawnEmergingHenchmen(b, m.Henchmen or "Crab", m.Count or 2)
	hold(b, my, m.Seconds or 1.2)
end

local function executeMove(b: Boss, my: number, m: any, target: BasePart, moveKey: string)
	if m.Kind == "Lane" then
		lane(b, my, m, target, moveKey)
	elseif m.Kind == "Ring" then
		ring(b, my, m, moveKey)
	elseif m.Kind == "Spots" then
		spots(b, my, m, target, moveKey)
	elseif m.Kind == "PowerUp" then
		powerUp(b, my, m, moveKey)
	else
		cloud(b, my, m, moveKey)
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
			executeMove(b, my, m, target, moveKey)
			local comboWeak = false
			if b.token == my and m.ComboNext then
				local nextKey = m.ComboNext
				local nextMove = b.c.Moves[nextKey]
				local pause = if b.model:GetAttribute("Angry") == true then 0.18 else 0.25
				if nextMove and hold(b, my, pause) then
					local t2 = pickTarget(b) or (if target.Parent then target else nil)
					if t2 then
						executeMove(b, my, nextMove, t2, nextKey)
						comboWeak = nextMove.Weak == true
					end
				end
			end
			if b.token == my and (m.Weak or comboWeak) then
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
	MutantService.Clear(henchmanGroup(b))
	b.weak:SetAttribute("Open", false)
	b.busy = true
	b.health = 0
	setState(b, "Won")
	b.model:SetAttribute("Angry", nil)
	b.model:SetAttribute("PoweredUp", nil)
	b.model:SetAttribute("Mood", nil)
	setMove(b, "Death")
	fx(b, "Beaten")
	b.raft:SetAttribute("Beat_" .. b.id, true) -- trophy (TrophyService, Config.BOSS_TROPHY)
	local at = b.body.Position + Vector3.new(0, 4, 0)
	for _, p in crew(b) do
		GearService.GrantPostBossShield(p)
	end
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
	clueNote(b, clampIn(b, b.pos + homeCF(b).RightVector * 8, 2))
end

local function isFiniteVec3(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6
end

local staggerAccum: { [Model]: number } = {}
local function onHit(player: Player, id: any, hitPart: Instance?, hitPos: Vector3?)
	if typeof(id) ~= "string" then
		return
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or not CanAct.Check(player) then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local set = raft and bosses[raft]
	local b = set and set[id]
	if not b or b.state ~= "Fight" then
		return
	end
	local gun = ShotNow.Gun(player)
	local t = os.clock()
	if not gun and t - (lastHit[player] or -math.huge) < U.HitCooldown then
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
	local hitAt = if isFiniteVec3(hitPos) then (hitPos :: Vector3) else bodyPos
	if gun or (r.Position - bodyPos).Magnitude <= U.HitRange + b.body.Size.Magnitude * 0.65 then
		-- Direct body/head/limb combat (zero floating target-circle gimmick):
		local lname = if hitPart then string.lower(hitPart.Name) else ""
		local isHead = lname:find("head") ~= nil or lname:find("jaw") ~= nil or hitAt.Y > bodyPos.Y + b.body.Size.Y * 0.25
		local baseDmg = GearService.Damage(player, U.HitDamage, "Boss", 2)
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
		elseif staggerAccum[b.model] >= math.max(120, b.maxHealth * 0.35) then
			staggerAccum[b.model] = 0
			b.token += 1 -- cancel any in-flight attack/charge-up coroutine cleanly
			local stagTok = b.token
			clearTelegraphs(b)
			b.weak:SetAttribute("Open", false)
			b.busy = true
			b.nextAttack = os.clock() + 1.05
			b.model:SetAttribute("Mood", "Stagger")
			b.model:SetAttribute("MoodAt", workspace:GetServerTimeNow())
			setMove(b, "Hurt")
			fx(b, "Stagger", hitAt)
			task.delay(0.85, function()
				if b.token == stagTok and b.lair.Parent then
					b.model:SetAttribute("Mood", nil)
					if b.state == "Fight" then
						b.busy = false
						setMove(b, "Idle")
					end
				end
			end)
		elseif b.health <= b.maxHealth * U.AngryShare and b.model:GetAttribute("Angry") ~= true then
			b.model:SetAttribute("Angry", true)
			fx(b, "Angry")
		end
	end
end

-- Flow ----------------------------------------------------------------------------------------------------------------

local function reset(b: Boss)
	b.token += 1
	staggerAccum[b.model] = nil
	clearTelegraphs(b)
	MutantService.Clear(henchmanGroup(b))
	b.weak:SetAttribute("Open", false)
	b.busy = false
	b.step = 0
	b.health = b.maxHealth
	b.model:SetAttribute("Angry", nil)
	b.model:SetAttribute("PoweredUp", nil)
	b.model:SetAttribute("Mood", nil)
	b.pos = b.home.Position
	b.yaw = select(2, b.home:ToOrientation())
	setState(b, "Idle")
	setMove(b, "Idle")
	place(b)
	b.retryAt = os.clock() + U.RetrySeconds
end

local function startFight(b: Boss)
	staggerAccum[b.model] = 0
	local n = math.max(1, #fighters(b))
	b.maxHealth = math.clamp(b.c.HpPerPlayer * n, b.c.MinHealth, b.c.MaxHealth)
	b.health = b.maxHealth
	b.step, b.busy = 0, false
	b.model:SetAttribute("PoweredUp", nil)
	b.model:SetAttribute("Mood", nil)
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
		if b.lair.Parent then
			b.model:SetAttribute("Origin", nil)
		end
		if b.state == "Intro" and b.lair.Parent then
			local watcher = if by.Parent then by else crew(b)[1]
			if watcher then
				CutsceneService.PlayForCrew(watcher, "Intro" .. b.id, b.home)
			end
			task.delay(Cutscenes.Length("Intro" .. b.id), function()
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
						if p:GetAttribute("InCutscene") == nil then
							wake(b, p)
							break
						end
					end
				end
			end
			task.wait(0.25)
			continue
		elseif b.state == "Fight" then
			if now >= nextCheck then
				nextCheck = now + 0.5
				syncFighters(b)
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
					local toTarget = flat(target.Position - b.pos)
					local dist = toTarget.Magnitude
					if dist > 14 then
						local chaseSpeed = b.c.ChaseSpeed or 11
						local stepDist = math.min(chaseSpeed * dt, dist - 12)
						b.pos = clampIn(b, b.pos + toTarget.Unit * stepDist, 4)
					end
				end
				place(b)
				if now >= b.nextAttack then
					local anyReady = false
					for _, p in fighters(b) do
						if p:GetAttribute("InCutscene") == nil then
							anyReady = true
							break
						end
					end
					if anyReady then
						b.busy = true
						task.spawn(attack, b)
					else
						b.nextAttack = now + 0.25
					end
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

local function lairSign(parent: Instance, cf: CFrame, w: number, h: number, bg: Color3, fg: Color3, text: string)
	local TIMBER = Color3.fromRGB(82, 56, 36)
	local IRON = Color3.fromRGB(48, 52, 58)
	part(parent, "SignFrame", Vector3.new(w + 1.2, h + 1.2, 0.55), cf, TIMBER, Enum.Material.Wood)
	local board = part(parent, "SignBoard", Vector3.new(w, h, 0.72), cf * CFrame.new(0, 0, -0.06), bg, Enum.Material.WoodPlanks)
	for _, sx in { -w / 2 - 0.3, w / 2 + 0.3 } do
		part(parent, "SignPost", Vector3.new(0.75, 7.2, 0.75), cf * CFrame.new(sx, -2.4, 0.15), TIMBER, Enum.Material.Wood).CanCollide = true
		part(parent, "SignBolt", Vector3.new(0.65, 0.65, 0.8), cf * CFrame.new(sx, h / 2 + 0.25, 0), IRON, Enum.Material.Metal)
		part(parent, "SignBolt", Vector3.new(0.65, 0.65, 0.8), cf * CFrame.new(sx, -h / 2 - 0.25, 0), IRON, Enum.Material.Metal)
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = board
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = fg
		lbl.Text = text
		lbl.Parent = sg
	end
end

-- Richly textured, story-driven coastal boss lairs (Sunny Bay Harbor quality: zero plain untextured blocks).
local PROPS: { [string]: (Model, CFrame, Vector2) -> () } = {
	WavePool = function(m, c, h) -- Flooded waterpark wave-pool: tiled basin, steel slide tower, curling slide, lifeguard stand & slime scars
		local pool = part(m, "Pool", Vector3.new(h.X * 1.35, 0.35, h.Y * 0.85), c * CFrame.new(0, 0.08, 6), Color3.fromRGB(58, 184, 224), Enum.Material.Glass)
		pool.Transparency = 0.25
		part(m, "PoolCoping", Vector3.new(h.X * 1.42, 0.7, h.Y * 0.92), c * CFrame.new(0, -0.1, 6), Color3.fromRGB(224, 218, 204), Enum.Material.Concrete, nil).CanCollide = true
		-- Steel slide tower with cross-bracing & striped platform
		local tx, tz = h.X - 8, h.Y - 8
		for _, ox in { -4, 4 } do
			for _, oz in { -4, 4 } do
				part(m, "TowerLeg", Vector3.new(1.2, 28, 1.2), c * CFrame.new(tx + ox, 14, tz + oz), Color3.fromRGB(224, 178, 48), Enum.Material.Metal).CanCollide = true
			end
		end
		part(m, "TowerDeck", Vector3.new(10.5, 1.0, 10.5), c * CFrame.new(tx, 26, tz), Color3.fromRGB(142, 104, 68), Enum.Material.WoodPlanks).CanCollide = true
		part(m, "TowerCanopy", Vector3.new(11.5, 0.8, 11.5), c * CFrame.new(tx, 32, tz), Color3.fromRGB(218, 72, 62), Enum.Material.Fabric)
		-- Continuous curved fiberglass waterpark slide plunging smoothly into the pool + concrete/rusted piers down to seabed
		local slideColor = Color3.fromRGB(28, 172, 245)
		local trimColor = Color3.fromRGB(246, 204, 48)
		local rustColor = Color3.fromRGB(108, 72, 54)
		for i = 0, 12 do
			local t0, t1 = i / 13, (i + 1) / 13
			local a0, a1 = t0 * math.rad(140) - math.rad(15), t1 * math.rad(140) - math.rad(15)
			local r = 13.5
			local p0 = Vector3.new(tx - 16 + math.cos(a0) * r, 22 * (1 - t0) ^ 1.2 + 1.5, tz - 12 + math.sin(a0) * r)
			local p1 = Vector3.new(tx - 16 + math.cos(a1) * r, 22 * (1 - t1) ^ 1.2 + 1.5, tz - 12 + math.sin(a1) * r)
			local segCF = CFrame.lookAt((p0 + p1) * 0.5, p1)
			local segLen = (p1 - p0).Magnitude + 1.1
			part(m, "SlideFloor", Vector3.new(5.6, 0.7, segLen), c * segCF, slideColor, Enum.Material.SmoothPlastic).CanCollide = true
			for _, side in { -2.9, 2.9 } do
				part(m, "SlideWall", Vector3.new(0.45, 2.0, segLen), c * (segCF * CFrame.new(side, 0.9, 0)), trimColor, Enum.Material.SmoothPlastic).CanCollide = true
			end
			if i % 3 == 0 then
				local colH = math.max(p0.Y + 46, 48)
				part(m, "SlideSupportPier", Vector3.new(1.5, colH, 1.5), c * CFrame.new(p0.X, p0.Y - colH * 0.5 - 0.3, p0.Z), rustColor, Enum.Material.CorrodedMetal).CanCollide = true
			end
		end
		part(m, "SlideDeck", Vector3.new(6.8, 1.2, 6.8), c * CFrame.new(tx - 16 + math.cos(math.rad(-15)) * 13.5, 22.5, tz - 12 + math.sin(math.rad(-15)) * 13.5), Color3.fromRGB(140, 146, 152), Enum.Material.Concrete).CanCollide = true
		-- Wet deck tide puddles (clean ocean splash look) & Harbor-framed warning sign
		for i = 1, 3 do
			local pud = part(m, "SplashPuddle", Vector3.new(0.15, 7 + i * 2, 7 + i * 2), c * CFrame.new(-10 + i * 9, 0.1, -h.Y * 0.3) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(64, 178, 218), Enum.Material.Glass, Enum.PartType.Cylinder)
			pud.Transparency = 0.32
		end
		lairSign(m, c * CFrame.new(-h.X + 9, 4.8, -h.Y + 4), 11, 3.6, Color3.fromRGB(36, 68, 92), Color3.fromRGB(246, 238, 212), "TIDAL WAVE POOL · CLOSED")
	end,
	IceHouse = function(m, c, h) -- Flooded seafood ice-house roof: corrugated tin deck, huge woven net-and-buoy nest, fish crates & crane
		local nest = part(m, "Nest", Vector3.new(3.6, 22, 22), c * CFrame.new(0, 1.6, h.Y - 13) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(118, 94, 64), Enum.Material.Fabric, Enum.PartType.Cylinder)
		nest.CanCollide = true
		for i = 1, 8 do
			local a = i / 8 * 2 * math.pi
			part(m, "Buoy", Vector3.new(2.6, 2.6, 2.6), c * CFrame.new(math.cos(a) * 11, 3.0, h.Y - 13 + math.sin(a) * 11), if i % 2 == 0 then Color3.fromRGB(238, 112, 34) else Color3.fromRGB(242, 238, 228), Enum.Material.Plastic, Enum.PartType.Ball)
		end
		-- Rusted dock crane & stacked wooden shrimp crates
		part(m, "CraneMast", Vector3.new(2.4, 24, 2.4), c * CFrame.new(-h.X + 8, 12, h.Y - 10), Color3.fromRGB(198, 142, 36), Enum.Material.CorrodedMetal).CanCollide = true
		part(m, "CraneBoom", Vector3.new(2.0, 2.0, 22), c * CFrame.new(-h.X + 12, 22, h.Y - 18) * CFrame.Angles(math.rad(16), math.rad(25), 0), Color3.fromRGB(198, 142, 36), Enum.Material.CorrodedMetal)
		for i = 0, 2 do
			part(m, "ShrimpCrate", Vector3.new(4.8, 3.6, 4.8), c * CFrame.new(h.X - 9, 1.8 + i * 3.6, 4 + (i % 2) * 2.5) * CFrame.Angles(0, math.rad(i * 15), 0), Color3.fromRGB(156, 114, 72), Enum.Material.WoodPlanks).CanCollide = true
		end
		lairSign(m, c * CFrame.new(-h.X + 11, 4.8, -h.Y + 4), 12, 3.6, Color3.fromRGB(42, 74, 96), Color3.fromRGB(246, 238, 212), "BAYSIDE ICE HOUSE · PIER 4")
	end,
	Windmill = function(m, c, h) -- Flooded mini-golf hill: turf green, shattered windmill foundation crater, timber bridge & hole-9 flag
		part(m, "Green", Vector3.new(h.X * 1.45, 0.35, h.Y * 1.25), c * CFrame.new(0, 0.08, 0), Color3.fromRGB(64, 158, 72), Enum.Material.Grass)
		part(m, "Crater", Vector3.new(0.6, 24, 24), c * CFrame.new(-h.X + 16, 0.15, h.Y - 16) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(84, 66, 48), Enum.Material.Mud, Enum.PartType.Cylinder)
		-- Broken red-and-white windmill blades lying smashed beside the crater
		part(m, "SmashedBlade", Vector3.new(3.2, 0.5, 18), c * CFrame.new(-h.X + 18, 0.8, h.Y - 26) * CFrame.Angles(math.rad(6), math.rad(34), 0), Color3.fromRGB(204, 66, 56), Enum.Material.WoodPlanks).CanCollide = true
		part(m, "FlagPole", Vector3.new(0.45, 12, 0.45), c * CFrame.new(h.X - 8, 6, -h.Y + 10), Color3.fromRGB(240, 236, 224), Enum.Material.Metal)
		part(m, "Flag", Vector3.new(0.15, 2.4, 3.8), c * CFrame.new(h.X - 8, 10.5, -h.Y + 11.8), Color3.fromRGB(232, 54, 46), Enum.Material.Fabric)
		lairSign(m, c * CFrame.new(h.X - 12, 4.8, -h.Y + 4), 12, 3.6, Color3.fromRGB(48, 104, 62), Color3.fromRGB(252, 238, 180), "SUNNY PUTT · HOLE 9")
	end,
	HoseTower = function(m, c, h) -- Brick firehouse apron: tall brick hose tower, detailed ladder truck, uncoiled hoses & scorch scars
		local t = part(m, "HoseTower", Vector3.new(12, 38, 12), c * CFrame.new(0, 19, h.Y - 9), Color3.fromRGB(162, 66, 52), Enum.Material.Brick)
		t.CanCollide = true
		part(m, "TowerTrim", Vector3.new(13.4, 1.4, 13.4), c * CFrame.new(0, 38.2, h.Y - 9), Color3.fromRGB(232, 224, 208), Enum.Material.Concrete)
		-- Detailed wrecked fire truck (body, cab, windshield, chrome bumper, extendable ladder, beacons)
		local trCF = c * CFrame.new(-h.X + 11, 0, 0)
		part(m, "TruckBody", Vector3.new(9.5, 7.6, 20), trCF * CFrame.new(0, 4.4, 3), Color3.fromRGB(196, 36, 32), Enum.Material.Metal).CanCollide = true
		part(m, "TruckCab", Vector3.new(9.2, 7.0, 7.2), trCF * CFrame.new(0, 4.1, -10.5), Color3.fromRGB(214, 44, 38), Enum.Material.Metal).CanCollide = true
		part(m, "TruckGlass", Vector3.new(8.2, 2.6, 0.4), trCF * CFrame.new(0, 5.4, -14.1), Color3.fromRGB(36, 54, 70), Enum.Material.Glass)
		part(m, "TruckBeacon", Vector3.new(4.2, 0.9, 1.2), trCF * CFrame.new(0, 8.1, -10.5), Color3.fromRGB(255, 74, 58), Enum.Material.Neon)
		part(m, "Ladder", Vector3.new(2.8, 0.8, 28), trCF * CFrame.new(0, 9.6, -2) * CFrame.Angles(math.rad(14), 0, 0), Color3.fromRGB(206, 210, 214), Enum.Material.DiamondPlate)
		for i = 1, 4 do
			part(m, "Hose", Vector3.new(1.0, 1.0, 16), c * CFrame.new(-6 + i * 3.5, 0.5, -4 + i * 2) * CFrame.Angles(0, i * 0.6, 0), Color3.fromRGB(224, 194, 118), Enum.Material.Fabric, Enum.PartType.Cylinder)
		end
		lairSign(m, c * CFrame.new(h.X - 11, 4.8, -h.Y + 4), 12, 3.6, Color3.fromRGB(156, 36, 32), Color3.fromRGB(252, 236, 188), "STATION 7 · FIRE APRON")
	end,
	CartCorral = function(m, c, h) -- Rooftop market parking deck: weathered lane stripes, steel cart corral, tarp aid pallets & skid marks
		for i = -4, 4 do
			part(m, "Line", Vector3.new(0.5, 0.08, 16), c * CFrame.new(i * 9, 0.06, -h.Y + 12), Color3.fromRGB(238, 234, 218), Enum.Material.Concrete)
		end
		-- Steel tubular cart corral shelter
		local cc = c * CFrame.new(h.X - 13, 0, h.Y - 10)
		part(m, "CorralBack", Vector3.new(16, 7.5, 0.6), cc * CFrame.new(0, 3.75, 4), Color3.fromRGB(186, 44, 40), Enum.Material.Metal).CanCollide = true
		part(m, "CorralRoof", Vector3.new(17, 0.6, 9), cc * CFrame.new(0, 7.6, 0), Color3.fromRGB(148, 154, 160), Enum.Material.DiamondPlate)
		part(m, "Pallets", Vector3.new(12, 5.2, 9.5), c * CFrame.new(-h.X + 10, 2.6, h.Y - 10), Color3.fromRGB(58, 102, 178), Enum.Material.Fabric).CanCollide = true
		part(m, "PalletWood", Vector3.new(12.6, 0.7, 10.2), c * CFrame.new(-h.X + 10, 0.35, h.Y - 10), Color3.fromRGB(142, 104, 66), Enum.Material.WoodPlanks)
		lairSign(m, c * CFrame.new(-h.X + 12, 4.8, -h.Y + 4), 12, 3.6, Color3.fromRGB(44, 66, 94), Color3.fromRGB(246, 238, 212), "ROOFTOP PARKING · DECK B")
	end,
	Gallery = function(m, c, h) -- Lighthouse keeper's yard: broken stone seawalls, shattered crates, rusted winch machinery, pitched hut & cistern
		-- Broken weathered stone seawall segments & bent wrought-iron rails around the gallery rim
		for i = 1, 10 do
			local a = i / 10 * 2 * math.pi
			local tilt = if i % 3 == 0 then math.rad(18) else 0
			part(m, "Rail", Vector3.new(0.75, 4.4, 0.75), c * CFrame.new(math.cos(a) * (h.X - 2.5), 2.1, math.sin(a) * (h.Y - 2.5)) * CFrame.Angles(tilt, 0, tilt * 0.6), Color3.fromRGB(224, 220, 208), Enum.Material.CorrodedMetal)
			if i % 2 == 0 then
				part(m, "BrokenSeawall", Vector3.new(9.5, 3.6, 2.4), c * CFrame.new(math.cos(a) * (h.X - 1.5), 1.8, math.sin(a) * (h.Y - 1.5)) * CFrame.Angles(0, -a + math.pi / 2, math.rad((i % 3 - 1) * 4)), Color3.fromRGB(118, 122, 114), Enum.Material.Slate).CanCollide = true
			end
		end
		-- Textured keeper's cottage with storm-damaged pitched roof, broken rafters & warm porch lantern
		local hutCF = c * CFrame.new(-h.X + 12, 0, h.Y - 11)
		local hut = part(m, "Hut", Vector3.new(14, 10.5, 11.5), hutCF * CFrame.new(0, 5.25, 0), Color3.fromRGB(236, 228, 212), Enum.Material.WoodPlanks)
		hut.CanCollide = true
		hut.MaterialVariant = "BD_WhiteSiding"
		part(m, "HutRoofL", Vector3.new(12.5, 4.8, 7.8), hutCF * CFrame.new(-3.9, 12.6, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(132, 68, 56), Enum.Material.Slate, Enum.PartType.Wedge)
		part(m, "HutRoofR", Vector3.new(8.2, 4.8, 7.8), hutCF * CFrame.new(3.9, 12.6, 2.0) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(132, 68, 56), Enum.Material.Slate, Enum.PartType.Wedge)
		part(m, "HutRafter", Vector3.new(7.0, 0.55, 0.65), hutCF * CFrame.new(3.2, 12.2, -3.5) * CFrame.Angles(0, 0, math.rad(-26)), Color3.fromRGB(84, 58, 38), Enum.Material.Wood)
		-- Rusted lighthouse fog-winch machinery + generator box + shattered supply crates + ribbed steel drum
		local machCF = c * CFrame.new(h.X - 12, 0, h.Y - 12)
		part(m, "WinchBase", Vector3.new(7.5, 3.8, 5.2), machCF * CFrame.new(0, 1.9, 0), Color3.fromRGB(118, 74, 48), Enum.Material.CorrodedMetal).CanCollide = true
		part(m, "WinchDrum", Vector3.new(4.2, 2.8, 2.8), machCF * CFrame.new(0, 4.4, 0), Color3.fromRGB(68, 74, 80), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
		part(m, "WinchPipe", Vector3.new(0.8, 7.5, 0.8), machCF * CFrame.new(3.0, 3.75, 1.8), Color3.fromRGB(96, 62, 42), Enum.Material.CorrodedMetal)
		for i, off in { Vector3.new(-h.X + 24, 1.6, h.Y - 7), Vector3.new(-h.X + 27.5, 1.5, h.Y - 10), Vector3.new(h.X - 22, 1.6, -h.Y + 12) } do
			part(m, "ShatteredCrate", Vector3.new(3.6, 3.2, 3.4), c * CFrame.new(off) * CFrame.Angles(0, math.rad(i * 27), math.rad(i * 4)), Color3.fromRGB(144, 102, 60), Enum.Material.WoodPlanks).CanCollide = true
		end
		local cis = part(m, "Cistern", Vector3.new(6.0, 8.2, 8.2), c * CFrame.new(h.X - 10, 3.0, 2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(118, 118, 112), Enum.Material.Concrete, Enum.PartType.Cylinder)
		cis.CanCollide = true
		lairSign(m, c * CFrame.new(h.X - 11, 4.8, -h.Y + 4), 13, 3.8, Color3.fromRGB(48, 62, 74), Color3.fromRGB(252, 238, 188), "LIGHTHOUSE GALLERY · KEEP OUT")
	end,
}

local function lairSpot(raft: Model, c: any): (CFrame?, number?)
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil, nil
	end
	local origin = Vector3.new(x, 0, z)
	local town = Places.TownOf(raft) or origin
	local half: Vector2 = c.LairHalf * 3.25
	local pc: Vector3
	local r = c.PlaceRadius or 80
	if c.Landmark then
		local L = (Config :: any).LANDMARKS and (Config :: any).LANDMARKS[c.Landmark]
		if L then
			pc = town + Places.Offset(L.Bearing, L.Distance * Config.MAP_SPREAD)
		else
			pc = origin + Places.Offset(c.FallbackBearing or 0, 600)
		end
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
	local centre = pc + dir * (r + (c.FromPlace or 20) + 55 + half.Y)
	local top = SURFACE + (c.LairRise or 1)
	return CFrame.lookAt(Vector3.new(centre.X, top, centre.Z), Vector3.new(centre.X, top, centre.Z) + dir), top
end

local function build(raft: Model, id: string, c: any): Boss?
	local centre, top = lairSpot(raft, c)
	if not centre or not top or not folder then
		return nil
	end
	local half: Vector2 = c.LairHalf * 3.25 -- massive open-world biome & enclosed cave lair with wide ocean separation
	local raftFolder = (folder :: Folder):FindFirstChild(raft.Name) or Instance.new("Folder")
	raftFolder.Name = raft.Name
	raftFolder.Parent = folder
	local lair = Instance.new("Model")
	lair.Name = id
	lair:SetAttribute("RaftName", raft.Name)
	lair:SetAttribute("BossFightRaft", raft.Name)
	local deckDiam = math.min(half.X, half.Y) * 1.55
	local deck = part(lair, "Deck", Vector3.new(4.5, deckDiam, deckDiam), centre * CFrame.new(0, -2.25, 0) * CFrame.Angles(0, 0, math.rad(90)), c.DeckColor, c.DeckMaterial, Enum.PartType.Cylinder)
	deck.CanCollide = true
	-- Circular interior floor sits cleanly inside the sculpted Terrain island (no overhanging rectangular forcefield underwater!)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(lair, "CornerPost", Vector3.new(1.5, 9, 1.5), centre * CFrame.new(sx * (half.X - 1.2), 4.5, sz * (half.Y - 1.2)), Color3.fromRGB(82, 56, 36), Enum.Material.Wood).CanCollide = true
			local glow = part(lair, "CornerLamp", Vector3.new(1.2, 1.5, 1.2), centre * CFrame.new(sx * (half.X - 1.2), 9.6, sz * (half.Y - 1.2)), Color3.fromRGB(255, 214, 136), Enum.Material.Neon)
			if sz < 0 then
				local pl = Instance.new("PointLight")
				pl.Color = Color3.fromRGB(255, 214, 136)
				pl.Range = 42
				pl.Brightness = 1.6
				pl.Shadows = false
				pl.Parent = glow
			end
		end
		-- Twin entry ramps on the raft-facing (-Z) edge
		local ramp = part(lair, "EntryRamp", Vector3.new(10, 4.2, 10), centre * CFrame.new(sx * (half.X * 0.45), -2.0, -half.Y - 5.0), Color3.fromRGB(132, 96, 62), Enum.Material.WoodPlanks, Enum.PartType.Wedge)
		ramp.CanCollide = true
	end
	-- Dedicated boss lair walls (taller enclosed walls + twin front entrance gates; roofed for indoor/industrial lairs)
	local fn = PROPS[c.Props]
	if fn then
		fn(lair, centre, half)
	end
	BiomeWorld.BuildCoastalBossMap(lair, id, centre, half, SURFACE)

	-- Classify walkable floor surfaces vs tall collidable obstacles so bosses stay strictly on top of the floor
	-- and never spawn inside or wedge against walls, towers, trucks, huts, or crates.
	local floors: { Instance } = {}
	local obstacles: { BasePart } = {}
	for _, d in lair:GetDescendants() do
		if d:IsA("BasePart") then
			if FLOOR_PART_NAMES[d.Name] then
				table.insert(floors, d)
			elseif d.CanCollide and d.Name ~= "EntryRamp" and (d.Position.Y + d.Size.Y * 0.5) > top + 2.0 then
				table.insert(obstacles, d)
			end
		end
	end

	local scale = BOSS_SCALE
	local bodySize = c.BodySize * scale
	local bodyOffset = Vector3.new(
		c.BodyOffset.X * scale,
		math.max(c.BodyOffset.Y * scale, bodySize.Y * 0.5),
		c.BodyOffset.Z * scale
	)
	local weakSize = c.WeakSize * scale
	local weakOffset = Vector3.new(
		c.WeakOffset.X * scale,
		math.max(c.WeakOffset.Y * scale, weakSize.Y * 0.5),
		c.WeakOffset.Z * scale
	)
	local footprintRadius = math.clamp(math.max(bodySize.X, bodySize.Z) * 0.28, 3.5, 11)

	local rawHome = centre * CFrame.new(0, 0, c.HomeZ or 6)
	local spawnFloorY = BossKit.FloorY(rawHome.Position, floors, top, 12, 24)
	local home = CFrame.new(rawHome.Position.X, spawnFloorY, rawHome.Position.Z) * rawHome.Rotation

	local model = Instance.new("Model")
	model.Name = "Boss"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local body = part(model, "Body", bodySize, home * CFrame.new(bodyOffset), c.Color) -- scaled-up imposing boss hitbox
	body.Transparency = 1
	body.CanCollide = false
	body.CanQuery = true
	local colDiam = math.max(5.5, math.min(bodySize.X, bodySize.Z) * 0.78)
	local colBody = part(model, "CollisionBody", Vector3.new(bodySize.Y * 0.92, colDiam, colDiam), home * CFrame.new(bodyOffset) * CFrame.Angles(0, 0, math.rad(90)), c.Color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	colBody.Transparency = 1
	colBody.CanCollide = true
	colBody.CanQuery = false
	colBody.CanTouch = false
	colBody.CastShadow = false
	local weak = part(model, "Weak", weakSize, home * CFrame.new(weakOffset), Color3.fromRGB(255, 150, 110), Enum.Material.Neon, Enum.PartType.Ball)
	weak.Transparency = 1
	weak.CanCollide = false
	weak.CanQuery = false
	weak:SetAttribute("Open", false)
	model.PrimaryPart = body
	local bottomOffset = BossKit.GroundOffset(model)
	model:SetAttribute("BossScale", scale)
	model:SetAttribute("BossId", id)
	model:SetAttribute("BossName", c.Name)
	model:SetAttribute("Difficulty", c.Difficulty or 2)
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("BossFightRaft", raft.Name)
	model:SetAttribute("FloorTopY", spawnFloorY)
	model:SetAttribute("BottomOffset", bottomOffset)
	model.Parent = lair
	lair.Parent = raftFolder
	CollectionService:AddTag(model, "BossBar")

	local b: Boss = {
		id = id, c = c, raft = raft, lair = lair, model = model, body = body, colBody = colBody, weak = weak, centre = centre, half = half,
		top = top, scale = scale, bodyOffset = bodyOffset, weakOffset = weakOffset, bottomOffset = bottomOffset,
		footprintRadius = footprintRadius, floors = floors, obstacles = obstacles,
		home = home, pos = home.Position, yaw = select(2, home:ToOrientation()), state = "Idle",
		health = c.MinHealth, maxHealth = c.MinHealth, step = 0, busy = false, nextAttack = 0, retryAt = 0, token = 0,
		lastNear = 0, telegraphs = {},
	}
	b.pos = clampIn(b, b.pos, 4)
	b.home = CFrame.new(b.pos) * home.Rotation
	setState(b, if raft:GetAttribute("Beat_" .. id) == true then "Won" else "Idle")
	setMove(b, if b.state == "Won" then "Death" else "Idle")
	place(b)
	if b.state == "Idle" then
		-- Spawn ambient guard henchmen along the boss lair & approach so territory feels alive before/between attacks
		local guardLine = "Crab"
		if c.Moves then
			for _, mv in c.Moves do
				if mv.Henchmen then
					guardLine = mv.Henchmen
					break
				end
			end
		end
		task.defer(spawnEmergingHenchmen, b, guardLine, 3)
	end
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
			MutantService.Clear(henchmanGroup(b))
			clearFighters(b)
			staggerAccum[b.model] = nil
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
		if typeof(action) == "string" and action == "Hit" and typeof(id) == "string" then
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
		for _, set in activeFighters do
			set[p] = nil
		end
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
