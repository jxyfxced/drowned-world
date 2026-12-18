--!strict
-- Christmas Snow Biome ("Frostbite Cove") & Frostbite Santa boss (SantaBossService; Config.SANTA_BOSS).
-- Per crew raft: builds a snowy glacier & frozen harbor in workspace.SnowBiomes.<Raft>_FrostbiteCove at
-- TownOf(raft) + Places.Offset(12, 1220), streamed PersistentPerPlayer to that crew.
-- When a crew player approaches within WakeRange: plays OriginSanta (first time per run) + IntroSanta, then
-- runs server-authoritative boss attacks with BossTell telegraphs: CandySlam (Lane / Phase 2+ Double Combo),
-- FrostGifts (Spots), GlacierCharge (Dash Lane), BlizzardSpin (Jumpable Ring), CryoCrabSummon (Snow Crab
-- henchmen). Weak spot ("Weak" = reactor_sack_geom on back) opens during recovery windows and accepts both
-- melee (Remotes.SantaBoss "Hit") and gun/AlienBlaster shots (ShotNow.Register).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CanAct = require(Shared:WaitForChild("CanAct"))
local Places = require(Shared:WaitForChild("Places"))
local Cutscenes = require(Shared:WaitForChild("Cutscenes"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService")) :: any
local InventoryService = require(Services:WaitForChild("InventoryService")) :: any
local SaveService = require(Services:WaitForChild("SaveService")) :: any
local ShipsLogService = require(Services:WaitForChild("ShipsLogService")) :: any
local CutsceneService = require(Services:WaitForChild("CutsceneService")) :: any
local HitMarkerService = require(Services:WaitForChild("HitMarkerService")) :: any
local GearService = require(Services:WaitForChild("GearService")) :: any
local ProgressService = require(Services:WaitForChild("ProgressService")) :: any
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow")) :: any
local BossKit = require((Services.Parent :: Instance):WaitForChild("BossKit")) :: any
local BiomeWorld = require((Services.Parent :: Instance):WaitForChild("BiomeWorld")) :: any

local SantaBossService = {}

local C = (Config :: any).SANTA_BOSS
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local STEP = 0.05
local V = Vector3.new
local C3 = Color3.fromRGB

local SNOW = C3(234, 246, 255)
local ICE = C3(172, 224, 246)
local GLACIER = C3(132, 188, 224)
local WOOD = C3(122, 78, 48)
local PINE = C3(28, 108, 62)
local FROST = C3(115, 220, 255)
local RED = C3(255, 42, 34)

type Henchman = {
	model: Model,
	body: BasePart,
	pos: Vector3,
	yaw: number,
	health: number,
	maxHealth: number,
	state: string, -- "Emerge" | "Chase" | "Tell" | "Beaten"
	busy: boolean,
	nextAttack: number,
	token: number,
}

type Arena = {
	raft: Model,
	biome: Model,
	boss: Model,
	body: BasePart,
	colBody: BasePart,
	weak: BasePart,
	centre: CFrame,
	topY: number,
	pos: Vector3,
	yaw: number,
	home: CFrame,
	state: string, -- "Idle" | "Intro" | "Fight" | "Won"
	health: number,
	maxHealth: number,
	phase: number,
	step: number,
	busy: boolean,
	weakOpen: boolean,
	nextAttack: number,
	lastNear: number,
	retryAt: number,
	token: number,
	fighters: { [Player]: boolean },
	telegraphs: { BasePart },
	henchmen: { Henchman },
}

local rootFolder: Folder? = nil
local remote: RemoteEvent? = nil
local arenas: { [Model]: Arena } = {}
local lastHit: { [Player]: number } = {}
local lastMe: { [Player]: number } = {}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local function crewOf(raft: Model): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		if p.Parent == Players and p:GetAttribute("InLobby") ~= true and RaftService.GetPlayRaft(p) == raft then
			table.insert(out, p)
		end
	end
	return out
end

local function share(model: Model, raft: Model)
	if not model.Parent then
		return
	end
	local want: { [Player]: boolean } = {}
	for _, p in crewOf(raft) do
		want[p] = true
		pcall(function()
			model:AddPersistentPlayer(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		if not want[p] then
			pcall(function()
				model:RemovePersistentPlayer(p)
			end)
		end
	end
end

local function aliveRoot(p: Player): (BasePart?, Humanoid?)
	local ch = p.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return root, hum
	end
	return nil, nil
end

local function onGround(hum: Humanoid): boolean
	local st = hum:GetState()
	return st ~= Enum.HumanoidStateType.Jumping and st ~= Enum.HumanoidStateType.Freefall
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function setState(a: Arena, state: string)
	a.state = state
	a.boss:SetAttribute("State", state)
	a.boss:SetAttribute("BossActive", state == "Fight" or state == "Intro")
	if a.colBody then
		a.colBody.CanCollide = (state ~= "Won")
	end
end

local function setMove(a: Arena, move: string, tell: number?)
	a.boss:SetAttribute("Move", move)
	a.boss:SetAttribute("MoveAt", workspace:GetServerTimeNow())
	a.boss:SetAttribute("MoveTell", tell or 0)
end

local function setWeak(a: Arena, open: boolean)
	a.weakOpen = open
	a.weak:SetAttribute("Open", open)
	a.boss:SetAttribute("WeakOpen", open)
end

local function clearTelegraphs(a: Arena)
	for _, t in a.telegraphs do
		if t.Parent then
			t:Destroy()
		end
	end
	table.clear(a.telegraphs)
end

local function clearHenchmen(a: Arena)
	for _, h in a.henchmen do
		h.token += 1
		if h.model.Parent then
			h.model:Destroy()
		end
	end
	table.clear(a.henchmen)
end

local function fx(a: Arena, kind: string, at: Vector3?, extra: any?)
	if not remote then
		return
	end
	for _, p in crewOf(a.raft) do
		remote:FireClient(p, "Fx", kind, at or a.pos, a.boss, extra)
	end
end

local function place(a: Arena)
	local cf = CFrame.new(a.pos) * CFrame.Angles(0, a.yaw, 0)
	local bodyY = C.BodySize.Y * 0.5
	a.body.CFrame = cf * CFrame.new(0, bodyY, 0)
	if a.colBody then
		a.colBody.CFrame = a.body.CFrame * CFrame.Angles(0, 0, math.rad(90))
	end
	-- Weak spot (reactor sack on back +Z in boss front -Z space, slightly left)
	a.weak.CFrame = cf * CFrame.new(-3.2, bodyY + 1.8, 3.6)
	a.boss:SetAttribute("At", cf)
end

local function clampInArena(a: Arena, pos: Vector3): Vector3
	local c = flat(a.centre.Position)
	local d = flat(pos) - c
	local maxR = (C.ArenaRadius or 86) - 10
	if d.Magnitude > maxR then
		d = d.Unit * maxR
	end
	return V(c.X + d.X, a.topY, c.Z + d.Z)
end

local function hold(a: Arena, my: number, secs: number): boolean
	local endAt = os.clock() + secs
	while os.clock() < endAt do
		if a.token ~= my or a.state ~= "Fight" or not a.biome.Parent then
			return false
		end
		task.wait(0.05)
	end
	return a.token == my and a.state == "Fight" and a.biome.Parent ~= nil
end

local function nearPlayers(a: Arena, range: number): { Player }
	local out = {}
	for _, p in crewOf(a.raft) do
		local r = aliveRoot(p)
		if r and (flat(r.Position) - flat(a.pos)).Magnitude <= range then
			table.insert(out, p)
		end
	end
	return out
end

local function pickTarget(a: Arena): BasePart?
	local best: BasePart? = nil
	local bestD = math.huge
	for p in a.fighters do
		if p.Parent == Players then
			local r = aliveRoot(p)
			if r then
				local d = (flat(r.Position) - flat(a.pos)).Magnitude
				if d < bestD then
					bestD = d
					best = r
				end
			end
		end
	end
	return best
end

local function hurtPlayer(a: Arena, p: Player, dmg: number, push: Vector3, hitSet: { [Player]: boolean }?)
	if hitSet then
		if hitSet[p] then
			return
		end
		hitSet[p] = true
	end
	local r, hum = aliveRoot(p)
	if not (r and hum and BossKit.CanHurt(hum) and not GearService.IsSafe(p)) then
		return
	end
	local dealt = GearService.Hurt(hum, dmg)
	if dealt > 0 and Config.PLAYER_KNOCKBACK and remote and push.Magnitude > 0.1 then
		remote:FireClient(p, "Push", push)
	end
end

local function makeTell(a: Arena, size: Vector3, cf: CFrame, shape: Enum.PartType?, tellSec: number): Part
	local p = part(a.biome, "Tell", size, cf, RED, Enum.Material.Neon, shape)
	p.Transparency = 0.52
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	local actual = BossKit.Tell(p, tellSec)
	table.insert(a.telegraphs, p)
	return p
end

local function turnToward(a: Arena, targetPos: Vector3, dt: number, rate: number)
	local dir = flat(targetPos - a.pos)
	if dir.Magnitude < 0.2 then
		return
	end
	local targetYaw = math.atan2(-dir.X, -dir.Z)
	local diff = (targetYaw - a.yaw + math.pi) % (2 * math.pi) - math.pi
	a.yaw += diff * math.min(1, dt * rate)
end

-- Snow Crab Henchmen -----------------------------------------------------------------------------------------------

local function placeHenchman(h: Henchman)
	local cf = CFrame.new(h.pos) * CFrame.Angles(0, h.yaw, 0)
	h.body.CFrame = cf * CFrame.new(0, 1.4, 0)
	h.model:SetAttribute("At", cf)
end

local function setHenchmanState(h: Henchman, state: string)
	h.state = state
	h.model:SetAttribute("State", state)
	h.model:SetAttribute("StateAt", workspace:GetServerTimeNow())
end

local function aliveHenchmenCount(a: Arena): number
	local n = 0
	for _, h in a.henchmen do
		if h.model.Parent and h.state ~= "Beaten" then
			n += 1
		end
	end
	return n
end

local function spawnSnowCrab(a: Arena, atPos: Vector3)
	if aliveHenchmenCount(a) >= 4 then
		return
	end
	local crab = Instance.new("Model")
	crab.Name = "SnowCrab"
	crab.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local maxHp = if a.phase >= 3 then 160 elseif a.phase == 2 then 130 else 100
	crab:SetAttribute("MaxHealth", maxHp)
	crab:SetAttribute("Health", maxHp)
	crab:SetAttribute("Speed", 0)

	local body = part(crab, "Body", V(4.2, 2.8, 4.2), CFrame.new(atPos + V(0, 1.4, 0)), FROST)
	body.Transparency = 1
	body.CanCollide = false
	crab.PrimaryPart = body
	crab.Parent = a.biome

	local h: Henchman = {
		model = crab,
		body = body,
		pos = V(atPos.X, a.topY, atPos.Z),
		yaw = math.random() * math.pi * 2,
		health = maxHp,
		maxHealth = maxHp,
		state = "Emerge",
		busy = true,
		nextAttack = os.clock() + 1.1,
		token = a.token,
	}
	setHenchmanState(h, "Emerge")
	placeHenchman(h)
	table.insert(a.henchmen, h)
	fx(a, "CrabEmerge", h.pos)

	task.delay(0.65, function()
		if h.token == a.token and h.state == "Emerge" and h.model.Parent then
			h.busy = false
			setHenchmanState(h, "Chase")
		end
	end)
end

local function updateHenchmen(a: Arena, dt: number)
	local now = os.clock()
	for i = #a.henchmen, 1, -1 do
		local h = a.henchmen[i]
		if not h.model.Parent or h.state == "Beaten" then
			if not h.model.Parent then
				table.remove(a.henchmen, i)
			end
			continue
		end
		if h.busy then
			h.model:SetAttribute("Speed", 0)
			continue
		end
		local target = pickTarget(a)
		if not target then
			h.model:SetAttribute("Speed", 0)
			continue
		end
		local to = flat(target.Position - h.pos)
		local dist = to.Magnitude
		if dist > 0.2 then
			local wantYaw = math.atan2(-to.X, -to.Z)
			local diff = (wantYaw - h.yaw + math.pi) % (2 * math.pi) - math.pi
			h.yaw += diff * math.min(1, dt * 6)
		end
		if dist > 5.2 then
			local spd = if a.phase >= 3 then 16 else 13.5
			h.pos = clampInArena(a, h.pos + to.Unit * math.min(spd * dt, dist - 4.5))
			h.model:SetAttribute("Speed", spd)
		else
			h.model:SetAttribute("Speed", 0)
		end
		placeHenchman(h)

		if dist <= 6.8 and now >= h.nextAttack then
			h.busy = true
			local myTok = h.token
			task.spawn(function()
				setHenchmanState(h, "Tell")
				task.wait(0.55)
				if h.token ~= myTok or h.state == "Beaten" or a.state ~= "Fight" or not h.model.Parent then
					return
				end
				h.model:SetAttribute("AttackAt", workspace:GetServerTimeNow())
				local hitSet: { [Player]: boolean } = {}
				for _, p in crewOf(a.raft) do
					local r = aliveRoot(p)
					if r and (flat(r.Position) - flat(h.pos)).Magnitude <= 7.8 and math.abs(r.Position.Y - a.topY) < 8 then
						local away = flat(r.Position - h.pos)
						away = if away.Magnitude > 0.1 then away.Unit else V(0, 0, 1)
						hurtPlayer(a, p, math.max(6, math.round(C.Damage * 0.55)), away * 22 + V(0, 14, 0), hitSet)
					end
				end
				task.wait(0.35)
				if h.token == myTok and h.state ~= "Beaten" and h.model.Parent then
					h.nextAttack = os.clock() + 1.65
					h.busy = false
					setHenchmanState(h, "Chase")
				end
			end)
		end
	end
end

-- Boss Attacks -------------------------------------------------------------------------------------------------------

local function doCandySlamStrike(a: Arena, my: number, target: BasePart, tell: number): boolean
	local aim = flat(target.Position - a.pos)
	if aim.Magnitude < 0.5 then
		aim = V(0, 0, -1)
	end
	a.yaw = math.atan2(-aim.X, -aim.Z)
	place(a)

	local len, wid = 46, 10
	local dir = V(-math.sin(a.yaw), 0, -math.cos(a.yaw))
	local mid = a.pos + dir * (len * 0.5)
	makeTell(a, V(wid, 0.35, len), CFrame.lookAt(mid + V(0, 0.2, 0), mid + dir + V(0, 0.2, 0)), nil, tell)
	setMove(a, "SlamTell", tell)
	fx(a, "Warn", a.pos)
	if not hold(a, my, tell) then
		return false
	end

	clearTelegraphs(a)
	setMove(a, "Slam", 0.5)
	fx(a, "Slam", a.pos + dir * 18)
	local hitSet: { [Player]: boolean } = {}
	local laneCF = CFrame.lookAt(mid + V(0, 0.5, 0), mid + dir + V(0, 0.5, 0))
	for _, p in crewOf(a.raft) do
		local r = aliveRoot(p)
		if r then
			local rel = laneCF:PointToObjectSpace(r.Position)
			if math.abs(rel.X) <= wid * 0.55 and math.abs(rel.Z) <= len * 0.55 and math.abs(r.Position.Y - a.topY) < 10 then
				local side = if rel.X >= 0 then laneCF.RightVector else -laneCF.RightVector
				hurtPlayer(a, p, C.HeavyDamage, side * 34 + V(0, 22, 0), hitSet)
			end
		end
	end
	return true
end

local function attackCandySlam(a: Arena, my: number, target: BasePart)
	local speedMult = if a.phase >= 3 then 1.35 elseif a.phase == 2 then 1.15 else 1
	local tell = C.Telegraph / speedMult
	if not doCandySlamStrike(a, my, target, tell) then
		return
	end
	-- Phase 2+ combo: quick second slam toward current target!
	if a.phase >= 2 then
		if not hold(a, my, 0.35) then
			return
		end
		local nextTarget = pickTarget(a) or target
		if not doCandySlamStrike(a, my, nextTarget, math.max(0.65, tell * 0.72)) then
			return
		end
	end
	-- Hammer gets stuck briefly: back Reactor Sack exposed!
	setWeak(a, true)
	setMove(a, "Weak", 2.2)
	hold(a, my, 2.2)
	setWeak(a, false)
end

local function attackFrostGifts(a: Arena, my: number)
	local speedMult = if a.phase >= 3 then 1.35 elseif a.phase == 2 then 1.15 else 1
	local tell = C.Telegraph / speedMult
	local count = if a.phase >= 2 then 4 else 3
	local spots: { Vector3 } = {}
	local candidates = crewOf(a.raft)
	for i = 1, count do
		local chosen: BasePart? = nil
		if #candidates > 0 then
			local pick = candidates[(i - 1) % #candidates + 1]
			chosen = aliveRoot(pick)
		end
		local pt: Vector3
		if chosen then
			local jitter = V(math.random(-7, 7), 0, math.random(-7, 7))
			pt = clampInArena(a, chosen.Position + jitter)
		else
			local ang = math.random() * math.pi * 2
			local r = math.random(14, 48)
			pt = clampInArena(a, a.centre.Position + V(math.cos(ang) * r, 0, math.sin(ang) * r))
		end
		table.insert(spots, pt)
		makeTell(a, V(0.35, 18, 18), CFrame.new(pt + V(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder, tell)
	end
	setMove(a, "GiftTell", tell)
	fx(a, "GiftThrow", a.pos, spots)
	if not hold(a, my, tell) then
		return
	end

	clearTelegraphs(a)
	setMove(a, "GiftBoom", 0.5)
	local hitSet: { [Player]: boolean } = {}
	for _, s in spots do
		fx(a, "FrostPop", s)
		for _, p in crewOf(a.raft) do
			local r = aliveRoot(p)
			if r and (flat(r.Position) - flat(s)).Magnitude <= 9.5 and math.abs(r.Position.Y - a.topY) < 9 then
				local away = flat(r.Position - s)
				away = if away.Magnitude > 0.1 then away.Unit else V(0, 0, 1)
				hurtPlayer(a, p, C.Damage, away * 28 + V(0, 20, 0), hitSet)
			end
		end
	end
	hold(a, my, 0.45)
end

local function attackBlizzardSpin(a: Arena, my: number)
	local speedMult = if a.phase >= 3 then 1.3 elseif a.phase == 2 then 1.15 else 1
	local tell = C.Telegraph / speedMult
	local rad = 34
	makeTell(a, V(0.35, rad * 2, rad * 2), CFrame.new(a.pos + V(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder, tell)
	setMove(a, "SpinTell", tell)
	fx(a, "Roar", a.pos)
	if not hold(a, my, tell) then
		return
	end

	clearTelegraphs(a)
	setMove(a, "Spin", 0.9)
	fx(a, "Blizzard", a.pos)
	local hitSet: { [Player]: boolean } = {}
	for _, p in crewOf(a.raft) do
		local r, hum = aliveRoot(p)
		if r and hum and onGround(hum) and (flat(r.Position) - flat(a.pos)).Magnitude <= rad and math.abs(r.Position.Y - a.topY) < 9 then
			local away = flat(r.Position - a.pos)
			away = if away.Magnitude > 0.1 then away.Unit else V(0, 0, 1)
			hurtPlayer(a, p, C.Damage, away * 40 + V(0, 20, 0), hitSet)
		end
	end
	if not hold(a, my, 0.9) then
		return
	end

	-- Panting tired window: Reactor Sack stays wide open!
	setWeak(a, true)
	setMove(a, "Weak", C.WeakOpenSeconds)
	hold(a, my, C.WeakOpenSeconds)
	setWeak(a, false)
end

local function attackGlacierCharge(a: Arena, my: number, target: BasePart)
	local speedMult = if a.phase >= 3 then 1.3 elseif a.phase == 2 then 1.15 else 1
	local tell = (C.Telegraph * 0.9) / speedMult
	local aim = flat(target.Position - a.pos)
	if aim.Magnitude < 0.5 then
		aim = V(0, 0, -1)
	end
	a.yaw = math.atan2(-aim.X, -aim.Z)
	place(a)

	local dir = V(-math.sin(a.yaw), 0, -math.cos(a.yaw))
	local endPos = clampInArena(a, a.pos + dir * 52)
	local span = flat(endPos - a.pos)
	local dist = math.max(12, span.Magnitude)
	local chargeDir = if span.Magnitude > 0.5 then span.Unit else dir
	local mid = a.pos + chargeDir * (dist * 0.5)

	makeTell(a, V(12, 0.35, dist), CFrame.lookAt(mid + V(0, 0.2, 0), mid + chargeDir + V(0, 0.2, 0)), nil, tell)
	setMove(a, "ChargeTell", tell)
	fx(a, "Warn", a.pos)
	if not hold(a, my, tell) then
		return
	end

	clearTelegraphs(a)
	setMove(a, "Charge", dist / (C.ChargeSpeed or 38))
	fx(a, "Roar", a.pos)

	local startPos = a.pos
	local dur = math.max(0.45, dist / (C.ChargeSpeed or 38))
	local hitSet: { [Player]: boolean } = {}
	local t0 = os.clock()
	while os.clock() - t0 < dur do
		if a.token ~= my or a.state ~= "Fight" or not a.biome.Parent then
			return
		end
		local alpha = math.clamp((os.clock() - t0) / dur, 0, 1)
		a.pos = clampInArena(a, startPos:Lerp(endPos, alpha))
		place(a)
		for _, p in crewOf(a.raft) do
			local r = aliveRoot(p)
			if r and (flat(r.Position) - flat(a.pos)).Magnitude <= 10.5 and math.abs(r.Position.Y - a.topY) < 10 then
				local side = flat(r.Position - a.pos)
				side = if side.Magnitude > 0.1 then side.Unit else chargeDir
				hurtPlayer(a, p, C.HeavyDamage, side * 38 + V(0, 22, 0), hitSet)
			end
		end
		task.wait(STEP)
	end
	fx(a, "Slam", a.pos)

	-- Skid recovery exposes Weak briefly
	setWeak(a, true)
	setMove(a, "Weak", 1.8)
	hold(a, my, 1.8)
	setWeak(a, false)
end

local function attackCryoCrabSummon(a: Arena, my: number)
	local speedMult = if a.phase >= 3 then 1.25 elseif a.phase == 2 then 1.1 else 1
	local tell = (C.Telegraph * 0.85) / speedMult
	local want = if a.phase >= 2 then 3 else 2
	local slots = math.max(0, 4 - aliveHenchmenCount(a))
	local count = math.min(want, slots)
	if count <= 0 then
		attackFrostGifts(a, my)
		return
	end

	local spots: { Vector3 } = {}
	for i = 1, count do
		local ang = a.yaw + math.rad((i - (count + 1) * 0.5) * 65) + math.rad(math.random(-15, 15))
		local pt = clampInArena(a, a.pos + V(-math.sin(ang) * 20, 0, -math.cos(ang) * 20))
		table.insert(spots, pt)
		makeTell(a, V(0.35, 10, 10), CFrame.new(pt + V(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder, tell)
	end
	setMove(a, "SummonTell", tell)
	fx(a, "Roar", a.pos)
	if not hold(a, my, tell) then
		return
	end

	clearTelegraphs(a)
	a.boss:SetAttribute("PoweredUp", true)
	setMove(a, "Summon", 0.65)
	fx(a, "Blizzard", a.pos)
	for _, pt in spots do
		spawnSnowCrab(a, pt)
	end
	hold(a, my, 0.65)
end

local PATTERN = { "CandySlam", "FrostGifts", "GlacierCharge", "BlizzardSpin", "CryoCrabSummon" }
local function runAttack(a: Arena)
	local my = a.token
	local target = pickTarget(a)
	if target then
		a.step = a.step % #PATTERN + 1
		local kind = PATTERN[a.step]
		if kind == "CandySlam" then
			attackCandySlam(a, my, target)
		elseif kind == "FrostGifts" then
			attackFrostGifts(a, my)
		elseif kind == "GlacierCharge" then
			attackGlacierCharge(a, my, target)
		elseif kind == "CryoCrabSummon" then
			attackCryoCrabSummon(a, my)
		else
			attackBlizzardSpin(a, my)
		end
	end
	if a.token == my then
		clearTelegraphs(a)
		setWeak(a, false)
		setMove(a, "Idle")
		a.busy = false
		local gap = if a.phase >= 3 then 1.0 elseif a.phase == 2 then 1.4 else 1.8
		a.nextAttack = os.clock() + gap
	end
end

-- Win / Hit / Reset --------------------------------------------------------------------------------------------------

local function win(a: Arena)
	a.token += 1
	a.busy = false
	clearTelegraphs(a)
	clearHenchmen(a)
	setWeak(a, false)
	a.health = 0
	a.boss:SetAttribute("Health", 0)
	a.boss:SetAttribute("PoweredUp", nil)
	setState(a, "Won")
	setMove(a, "Won")
	fx(a, "Win", a.pos)

	a.raft:SetAttribute("Beat_Santa", true)
	for _, p in crewOf(a.raft) do
		GearService.GrantPostBossShield(p)
	end
	for p in a.fighters do
		if p.Parent == Players then
			pcall(SaveService.AddPearls, p, C.RewardPearls)
			pcall(InventoryService.Add, p, "Coins", C.RewardCoins)
			pcall(ProgressService.Add, p, "Monsters", 1)
			pcall(ProgressService.Add, p, "Santa", 1)
			pcall(ShipsLogService.AddEntry, p, C.RadioLog)
			if remote then
				remote:FireClient(p, "Won", { Pearls = C.RewardPearls, Coins = C.RewardCoins }, a.pos)
			end
		end
	end
	-- Open the Frostbite Safe next to Santa
	local safe = a.biome:FindFirstChild("SantaSafe")
	if safe and safe:IsA("BasePart") then
		safe:SetAttribute("Unlocked", true)
	end
end

local function resetArena(a: Arena)
	a.token += 1
	a.busy = false
	clearTelegraphs(a)
	clearHenchmen(a)
	setWeak(a, false)
	a.health = a.maxHealth
	a.phase = 1
	a.step = 0
	a.pos = a.home.Position
	a.yaw = 0
	place(a)
	a.boss:SetAttribute("Health", a.health)
	a.boss:SetAttribute("Angry", nil)
	a.boss:SetAttribute("PoweredUp", nil)
	table.clear(a.fighters)
	setState(a, "Idle")
	setMove(a, "Idle")
	a.retryAt = os.clock() + (C.RetrySeconds or 18)
end

local function damageHenchman(a: Arena, h: Henchman, player: Player)
	local raw = GearService.Damage(player, 2.5, "Boss")
	local dmg = math.max(1, math.round(raw))
	h.health = math.max(0, h.health - dmg)
	h.model:SetAttribute("Health", h.health)
	h.model:SetAttribute("HitAt", workspace:GetServerTimeNow())
	HitMarkerService.Show(player, h.body.Position, dmg, nil, true)
	if h.health <= 0 then
		h.token += 1
		h.busy = true
		setHenchmanState(h, "Beaten")
		fx(a, "CrabPop", h.pos)
		task.delay(1.1, function()
			if h.model.Parent then
				h.model:Destroy()
			end
		end)
	end
end

local function isFiniteVec3(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6
end

local function onHit(player: Player, target: Instance?, shotAt: Vector3?)
	local gun = ShotNow.Gun(player)
	if not gun then
		local now = os.clock()
		if now - (lastHit[player] or 0) < 0.3 then
			return
		end
		lastHit[player] = now
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or not CanAct.Check(player) then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local a = if raft then arenas[raft] else nil
	local r = aliveRoot(player)
	if not (a and r and a.state == "Fight") then
		return
	end
	-- Check if hitting a Snow Crab henchman first
	for _, h in a.henchmen do
		if h.state ~= "Beaten" and h.model.Parent then
			if target and (target == h.body or target:IsDescendantOf(h.model)) then
				damageHenchman(a, h, player)
				return
			elseif not target and (r.Position - h.body.Position).Magnitude <= 14 then
				damageHenchman(a, h, player)
				return
			end
		end
	end
	local range = if gun then math.huge else 18
	if (r.Position - a.weak.Position).Magnitude > range and (r.Position - a.body.Position).Magnitude > range then
		return
	end

	local hitPos = if isFiniteVec3(shotAt) then shotAt else (if a.weakOpen then a.weak.Position else a.body.Position)
	local directWeak = a.weakOpen and (target == a.weak or (hitPos - a.weak.Position).Magnitude <= C.WeakSize.Magnitude * 0.65)
	local mult = if a.weakOpen then (if directWeak then 1.25 else 1.0) else 0.35 -- weak spot takes full/bonus damage; body armor takes 35% chip so players are never stuck!
	local baseDmg = if a.weakOpen then 3 else 1.2
	local raw = GearService.Damage(player, baseDmg, "Boss")
	local dmg = math.max(1, math.round(raw * mult))
	a.health = math.max(0, a.health - dmg)
	a.boss:SetAttribute("Health", a.health)
	HitMarkerService.Show(player, hitPos, dmg, nil, a.weakOpen)
	if remote then
		remote:FireClient(player, "Hit", a.weakOpen, if directWeak then "weak" elseif a.weakOpen then "hit" else "chip")
	end

	if a.health <= 0 then
		win(a)
		return
	end
	local shareHp = a.health / math.max(1, a.maxHealth)
	local newPhase = if shareHp <= C.AngryShare then 3 elseif shareHp <= 0.68 then 2 else 1
	if newPhase > a.phase then
		a.phase = newPhase
		a.boss:SetAttribute("Phase", newPhase)
		if newPhase >= 3 then
			a.boss:SetAttribute("Angry", true)
			fx(a, "Roar", a.pos)
		end
	end
end

local function startFight(a: Arena)
	local crewList = crewOf(a.raft)
	local n = math.max(1, #crewList)
	a.maxHealth = C.Health + (n - 1) * C.PerPlayer
	a.health = a.maxHealth
	a.phase = 1
	a.step = 0
	a.busy = false
	a.lastNear = os.clock()
	a.nextAttack = os.clock() + 1.5
	a.boss:SetAttribute("MaxHealth", a.maxHealth)
	a.boss:SetAttribute("Health", a.health)
	a.boss:SetAttribute("Angry", nil)
	setWeak(a, false)
	setState(a, "Fight")
	setMove(a, "Idle")
	for _, p in crewList do
		a.fighters[p] = true
	end
end

local function wake(a: Arena, by: Player)
	if a.state ~= "Idle" or os.clock() < a.retryAt then
		return
	end
	setState(a, "Intro")
	setMove(a, "Roar")
	local firstTime = a.raft:GetAttribute("Seen_SantaOrigin") ~= true
	local cutId = if firstTime then "Santa" else "IntroSanta"
	if firstTime then
		a.raft:SetAttribute("Seen_SantaOrigin", true)
		a.boss:SetAttribute("Origin", true)
		-- Reveal the real Frostbite Santa as soon as the living-room origin film ends and the arena intro begins
		local originLen = Cutscenes.Length("OriginSanta")
		if originLen > 0 then
			task.delay(originLen, function()
				if a.biome.Parent then
					a.boss:SetAttribute("Origin", nil)
				end
			end)
		end
	end
	local len = Cutscenes.Length(cutId)
	CutsceneService.PlayForCrew(by, cutId, a.centre)
	task.delay(math.max(1, len), function()
		if a.biome.Parent then
			a.boss:SetAttribute("Origin", nil)
			if a.state == "Intro" then
				startFight(a)
			end
		end
	end)
end

-- World Builder: Frostbite Cove Snow Biome --------------------------------------------------------------------------

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.Ice
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

local function pineTree(parent: Instance, atCF: CFrame, s: number, withStar: boolean?)
	part(parent, "Trunk", V(1.6, 5.8, 1.6) * s, atCF * CFrame.new(0, 2.9 * s, 0), WOOD, Enum.Material.Wood)
	part(parent, "TreeSnowBase", V(0.5, 9.5 * s, 9.5 * s), atCF * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), SNOW, Enum.Material.Snow, Enum.PartType.Cylinder).CanCollide = false
	local bulbCols = { C3(255, 65, 65), C3(255, 225, 70), C3(85, 240, 255), FROST }
	for tier = 1, 5 do
		local w = (11.5 - tier * 1.85) * s
		local y = (3.4 + tier * 2.2) * s
		local rot = math.rad(tier * 24)
		local bough = part(parent, "Bough", V(w, 1.9 * s, w), atCF * CFrame.new(0, y, 0) * CFrame.Angles(0, rot, 0), PINE, Enum.Material.Grass)
		bough.CanCollide = tier <= 2
		local cap = part(parent, "SnowCap", V(w * 0.92, 0.55 * s, w * 0.92), atCF * CFrame.new(0, y + 1.0 * s, 0) * CFrame.Angles(0, rot, 0), SNOW, Enum.Material.Snow)
		cap.CanCollide = false
		for k = 1, 2 do
			local ang = rot + k * math.pi
			local ba = atCF * CFrame.new(math.cos(ang) * w * 0.48, y - 0.1 * s, math.sin(ang) * w * 0.48)
			local bulb = part(parent, "LightBulb", V(0.65, 0.65, 0.65) * s, ba, bulbCols[(tier + k) % #bulbCols + 1], Enum.Material.Neon, Enum.PartType.Ball)
			bulb.CanCollide = false
		end
	end
	if withStar then
		local star = part(parent, "TreeStar", V(1.8, 1.8, 1.8) * s, atCF * CFrame.new(0, 16.5 * s, 0) * CFrame.Angles(0, 0, math.rad(45)), C3(255, 215, 70), Enum.Material.Neon)
		star.CanCollide = false
		local sl = Instance.new("PointLight")
		sl.Color, sl.Range, sl.Brightness = C3(255, 220, 110), 28 * s, 1.5
		sl.Parent = star
	end
end

local function icebergSpire(parent: Instance, atCF: CFrame, w: number, h: number)
	-- Multi-faceted tapered glacier spire (no flat boxes) with snow-banked base & soft frost glow
	local base = part(parent, "IceBase", V(w * 1.4, h * 0.22, w * 1.4), atCF * CFrame.new(0, h * 0.1, 0), SNOW, Enum.Material.Snow, Enum.PartType.Ball)
	base.CanCollide = true
	for i = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(i * 90), 0)
		local seg = wedge(parent, "GlacierFace", V(w * 0.85, h, w * 0.72), atCF * rot * CFrame.new(0, h * 0.5, w * 0.28), GLACIER, Enum.Material.Ice)
		seg.Transparency = 0.08
	end
	local crystal = wedge(parent, "IceCrystal", V(w * 0.45, h * 0.55, w * 0.45), atCF * CFrame.new(w * 0.42, h * 0.28, -w * 0.2) * CFrame.Angles(math.rad(14), math.rad(28), math.rad(-12)), C3(145, 232, 255), Enum.Material.Glass)
	crystal.Transparency = 0.15
end

local function buildArena(raft: Model): Arena?
	local town = Places.TownOf(raft)
	if not town then
		return nil
	end
	local middle = flat(town)
	local entry: any = nil
	for _, e in (Config.OUTER_RING.Places :: { any }) do
		if e.Name == C.Place then
			entry = e
			break
		end
	end
	local bearing = if entry then entry.Bearing else 12
	local dist = if entry then entry.Distance else 1220
	local at = town + Places.Offset(bearing, dist)
	local base = CFrame.lookAt(V(at.X, SURFACE, at.Z), middle + V(0, SURFACE, 0))

	local biome = Instance.new("Model")
	biome.Name = raft.Name .. "_FrostbiteCove"
	biome:SetAttribute("RaftName", raft.Name)
	biome:SetAttribute("Place", C.Place)
	biome:SetAttribute("BossId", "Snow")
	biome:SetAttribute("Centre", base.Position)
	biome.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer

	local topY = SURFACE + 3.0
	local centre = CFrame.new(base.Position.X, topY, base.Position.Z) * base.Rotation

	-- 1. Main Frozen Glacier Shelf & Icebergs
	local mainPad = part(biome, "SnowShelf", V(8, 172, 172), centre * CFrame.new(0, -4, 0) * CFrame.Angles(0, 0, math.rad(90)), SNOW, Enum.Material.Snow, Enum.PartType.Cylinder)
	local iceRim = part(biome, "IceShelf", V(4.2, 194, 194), centre * CFrame.new(0, -4.6, 0) * CFrame.Angles(0, 0, math.rad(90)), ICE, Enum.Material.Ice, Enum.PartType.Cylinder)
	biome.PrimaryPart = mainPad

	-- Wooden frost dock on south side (-Z faces crew raft) with pilings, curb rails, snow-dusted planks & warm lanterns
	part(biome, "FrostDock", V(28, 1.4, 34), centre * CFrame.new(0, -1.0, -96), WOOD, Enum.Material.WoodPlanks)
	for _, sx in { -13.6, 13.6 } do
		part(biome, "DockCurb", V(0.9, 0.8, 34), centre * CFrame.new(sx, 0.1, -96), C3(92, 58, 34), Enum.Material.Wood)
	end
	for _, sx in { -12, 12 } do
		for _, sz in { -110, -92 } do
			local post = part(biome, "DockPost", V(2, 9, 2), centre * CFrame.new(sx, 3.5, sz), WOOD, Enum.Material.Wood)
			part(biome, "PostSnow", V(2.2, 0.45, 2.2), post.CFrame * CFrame.new(0, 4.6, 0), SNOW, Enum.Material.Snow).CanCollide = false
			if sz == -110 then
				local lamp = part(biome, "DockLamp", V(1.8, 1.8, 1.8), post.CFrame * CFrame.new(0, 5.4, 0), C3(255, 215, 110), Enum.Material.Neon, Enum.PartType.Ball)
				local l = Instance.new("PointLight")
				l.Color, l.Range, l.Brightness = C3(255, 215, 110), 48, 2.4
				l.Parent = lamp
			end
		end
	end

	-- Layered snowdrifts, frosted pine trees with string lights, and multi-faceted glacier spires
	for i = 1, 9 do
		local ang = math.rad(-155 + i * 34)
		local radDist = 72 + (i % 2) * 8
		local cf = centre * CFrame.new(math.cos(ang) * radDist, 0, math.sin(ang) * radDist)
		pineTree(biome, cf, if i % 2 == 0 then 1.25 else 0.98, i % 3 == 0)
		local drift = part(biome, "Snowdrift", V(22, 5.5, 16), cf * CFrame.new(4, 1.2, -3) * CFrame.Angles(0, ang, 0), SNOW, Enum.Material.Snow, Enum.PartType.Ball)
		drift.CanCollide = false
	end
	for idx, sp in {
		{ -34, 52, 12, 26 },
		{ 34, 52, 13, 28 },
		{ -56, 32, 10, 22 },
		{ 56, 32, 11, 24 },
		{ 0, 68, 15, 34 },
		{ -68, -14, 9, 18 },
		{ 68, -14, 9, 18 },
	} do
		icebergSpire(biome, centre * CFrame.new(sp[1], -0.4, sp[2]) * CFrame.Angles(0, math.rad(idx * 37), 0), sp[3], sp[4])
	end

	-- Festive dock-side Christmas trees & wrapped presents on FrostDock landing
	for _, dx in { -18, 18 } do
		pineTree(biome, centre * CFrame.new(dx, 0, -72), 1.15, true)
	end
	for _, dp in { { -10, -88, 3.2, true }, { 10, -86, 2.8, false }, { -7.5, -85, 2.2, false } } do
		local sz = dp[3] :: number
		local gcf = centre * CFrame.new(dp[1] :: number, -0.3 + sz * 0.45, dp[2] :: number) * CFrame.Angles(0, math.rad((dp[1] :: number) * 4), 0)
		local col = if dp[4] then C3(212, 42, 48) else C3(44, 165, 86)
		local rib = if dp[4] then C3(255, 215, 70) else C3(255, 72, 72)
		part(biome, "DockPresent", V(sz, sz * 0.9, sz), gcf, col, Enum.Material.SmoothPlastic)
		part(biome, "DockRibbonX", V(sz + 0.16, sz * 0.9 + 0.16, sz * 0.22), gcf, rib, Enum.Material.Neon).CanCollide = false
		part(biome, "DockRibbonZ", V(sz * 0.22, sz * 0.9 + 0.16, sz + 0.16), gcf, rib, Enum.Material.Neon).CanCollide = false
	end

	-- Arctic cryo salvage pipe + icy crystal deposit & festive winter presents (clean frost biome, zero radiation)
	local iceVent = part(biome, "CryoVentPipe", V(3.2, 3.2, 24), centre * CFrame.new(32, 1.2, 28) * CFrame.Angles(0, math.rad(35), 0), GLACIER, Enum.Material.Ice, Enum.PartType.Cylinder)
	local pipeLight = Instance.new("PointLight")
	pipeLight.Color, pipeLight.Range, pipeLight.Brightness = FROST, 32, 2.2
	pipeLight.Parent = iceVent
	part(biome, "FrostPatch", V(0.5, 22, 22), centre * CFrame.new(28, 0.25, 24) * CFrame.Angles(0, 0, math.rad(90)), ICE, Enum.Material.Glacier, Enum.PartType.Cylinder).Transparency = 0.28
	for j = 1, 4 do
		local gx, gz = -30 + j * 16, 40 + (j % 2) * 8
		local gift = part(biome, "FrostPresent", V(5.5, 5.5, 5.5), centre * CFrame.new(gx, 2.75, gz) * CFrame.Angles(0, j * 0.6, 0), if j % 2 == 0 then C3(210, 42, 42) else C3(38, 128, 198), Enum.Material.SmoothPlastic)
		part(biome, "GiftRibbonX", V(5.7, 1.0, 5.7), gift.CFrame, C3(245, 225, 130), Enum.Material.SmoothPlastic)
		part(biome, "GiftRibbonZ", V(1.1, 5.7, 5.7), gift.CFrame, C3(245, 225, 130), Enum.Material.SmoothPlastic).CanCollide = false
		part(biome, "GiftBow", V(2.0, 0.9, 2.0), gift.CFrame * CFrame.new(0, 3.1, 0), FROST, Enum.Material.Ice).CanCollide = false
	end

	-- 2. Boss Model ("RadiationSanta" internal key kept for compatibility)
	local boss = Instance.new("Model")
	boss.Name = "RadiationSanta"
	boss.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	boss:SetAttribute("BossId", C.BossId)
	boss:SetAttribute("BossName", C.BossName)
	boss:SetAttribute("RaftName", raft.Name)
	boss:SetAttribute("MaxHealth", C.Health)
	boss:SetAttribute("Health", C.Health)
	boss:SetAttribute("Difficulty", 2)
	boss:SetAttribute("Phase", 1)
	boss:SetAttribute("Home", centre)
	CollectionService:AddTag(boss, "BossBar")

	local homeCF = centre * CFrame.new(0, 0, 14)
	local body = part(boss, "Body", C.BodySize, homeCF * CFrame.new(0, C.BodySize.Y * 0.5, 0), RED)
	body.Transparency = 1
	body.CanCollide = false
	local colDiam = math.max(5.5, math.min(C.BodySize.X, C.BodySize.Z) * 0.78)
	local colBody = part(boss, "CollisionBody", V(C.BodySize.Y * 0.92, colDiam, colDiam), homeCF * CFrame.new(0, C.BodySize.Y * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), RED, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	colBody.Transparency = 1
	colBody.CanCollide = true
	colBody.CanQuery = false
	colBody.CanTouch = false
	colBody.CastShadow = false

	local weak = part(boss, "Weak", C.WeakSize, homeCF * CFrame.new(-3.2, C.BodySize.Y * 0.5 + 1.8, 3.6), FROST, Enum.Material.Ice, Enum.PartType.Ball)
	weak.Transparency = 1
	weak.CanCollide = false
	CollectionService:AddTag(weak, "BossWeakSpot")

	boss.PrimaryPart = body
	boss.Parent = biome
	-- Replace legacy flat disc/square-box pines with full Frostbite Cove Arctic peninsula terrain map & custom glaciers
	local seaY = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	BiomeWorld.BuildFrostbiteMap(biome, centre, seaY, topY)
	biome.Parent = rootFolder
	share(biome, raft)

	local arena: Arena = {
		raft = raft,
		biome = biome,
		boss = boss,
		body = body,
		colBody = colBody,
		weak = weak,
		centre = centre,
		topY = topY,
		pos = homeCF.Position,
		yaw = 0,
		home = homeCF,
		state = "Idle",
		health = C.Health,
		maxHealth = C.Health,
		phase = 1,
		step = 0,
		busy = false,
		weakOpen = false,
		nextAttack = 0,
		lastNear = os.clock(),
		retryAt = 0,
		token = 0,
		fighters = {},
		telegraphs = {},
		henchmen = {},
	}
	setState(arena, "Idle")
	setMove(arena, "Idle")
	setWeak(arena, false)
	place(arena)

	task.spawn(function()
		local last = os.clock()
		local nextCheck = 0
		while arena.biome.Parent do
			local now = os.clock()
			local dt = math.min(0.2, now - last)
			last = now

			if arena.state == "Idle" then
				if now >= nextCheck then
					nextCheck = now + 0.5
					local near = nearPlayers(arena, C.WakeRange)
					for _, p in near do
						if p:GetAttribute("InCutscene") == nil then
							wake(arena, p)
							break
						end
					end
				end
				task.wait(0.25)
				continue
			elseif arena.state == "Won" then
				task.wait(0.5)
				continue
			elseif arena.state == "Fight" then
				if now >= nextCheck then
					nextCheck = now + 0.5
					for _, p in nearPlayers(arena, C.ArenaRadius + 24) do
						arena.fighters[p] = true
					end
					if #nearPlayers(arena, C.ArenaRadius + 24) > 0 then
						arena.lastNear = now
					elseif now - arena.lastNear > C.LeaveGrace then
						resetArena(arena)
						continue
					end
				end
				if not arena.busy then
					local target = pickTarget(arena)
					if target then
						turnToward(arena, target.Position, dt, 3.0)
						local to = flat(target.Position - arena.pos)
						if to.Magnitude > 16 then
							local spd = if arena.phase >= 3 then C.WalkSpeed * 1.35 else C.WalkSpeed
							arena.pos = clampInArena(arena, arena.pos + to.Unit * math.min(spd * dt, to.Magnitude - 14))
						end
						place(arena)
					end
					if now >= arena.nextAttack then
						local anyReady = false
						for p in arena.fighters do
							if p.Parent == Players and p:GetAttribute("InCutscene") == nil then
								anyReady = true
								break
							end
						end
						if anyReady then
							arena.busy = true
							task.spawn(runAttack, arena)
						else
							arena.nextAttack = now + 0.25
						end
					end
				end
				updateHenchmen(arena, dt)
			end
			task.wait(STEP)
		end
	end)

	return arena
end

local function clear(raft: Model)
	local a = arenas[raft]
	if a then
		a.token += 1
		clearTelegraphs(a)
		clearHenchmen(a)
		if a.biome.Parent then
			a.biome:Destroy()
		end
		arenas[raft] = nil
	end
end

local function ensure(raft: Model)
	if arenas[raft] or not raft.Parent or not C or not C.Enabled then
		return
	end
	local a = buildArena(raft)
	if a then
		arenas[raft] = a
	end
end

function SantaBossService.Init()
	local f = Instance.new("Folder")
	f.Name = "SnowBiomes"
	f.Parent = workspace
	rootFolder = f

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local r = Instance.new("RemoteEvent")
	r.Name = "SantaBoss"
	r.Parent = remotes
	remote = r

	r.OnServerEvent:Connect(function(player: Player, kind: string)
		if kind == "Hit" then
			onHit(player)
		end
	end)

	ShotNow.Register("SantaBoss", function(inst: Instance): Instance?
		for _, a in arenas do
			if inst == a.weak or inst == a.body or inst:IsDescendantOf(a.boss) then
				return a.boss
			end
			for _, h in a.henchmen do
				if h.state ~= "Beaten" and (inst == h.body or inst:IsDescendantOf(h.model)) then
					return h.model
				end
			end
		end
		return nil
	end, function(player: Player, target: Instance, at: Vector3)
		onHit(player, target, at)
	end)

	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "SantaBossDebug"
		hook.OnInvoke = function(player: Player, what: string?)
			local raft = RaftService.GetPlayRaft(player)
			local a = if raft then arenas[raft] else nil
			if not a then
				return "no arena"
			end
			if what == "tp" then
				local ch = player.Character
				local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					hrp.CFrame = a.centre * CFrame.new(0, 6, -45)
				end
				return "teleported"
			elseif what == "fight" then
				if a.state ~= "Fight" then
					startFight(a)
				end
				return "fighting"
			elseif what == "win" then
				a.fighters[player] = true
				win(a)
				return "won"
			end
			return a.state
		end
		hook.Parent = ServerStorage
	end
end

function SantaBossService.Start()
	if not C or not C.Enabled then
		return
	end
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(1.8, ensure, raft)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			clear(raft)
			task.delay(0.8, ensure, raft)
		end)
		raft.AncestryChanged:Connect(function()
			if not raft.Parent then
				clear(raft)
			end
		end)
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
	task.spawn(function()
		while true do
			task.wait(5)
			for _, a in arenas do
				if a.biome.Parent then
					share(a.biome, a.raft)
				end
			end
		end
	end)
end

return SantaBossService
