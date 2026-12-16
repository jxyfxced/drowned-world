--!strict
-- Bosses and the UFO with real moving parts (2026-12-12, brother A: "enemies as well as bosses and ufo"). Looks only,
-- on each client (Config.BOSS_RIGS). Jointed Studio AI pieces (Shared.Rigs.CreatureParts, posed by JointRig) are drawn
-- over the server's boss; the old one-piece look parts are hidden on this client only (LocalTransparencyModifier).
-- The server keeps every part, hit box, weak spot and decision.
--   Shellback (The Scoreboard, landmark tag BossBar with a "Shellback" model): follows the Shellback body (BossSwing
--     still rears and lunges it), sized over CrabBodyHD. Claws clap and snap, legs scuttle, eye stalks look at you,
--     mandibles chew. Its 3 Arms hide while they rest at home with the fuse box shut; a slam's wind-up shows the real arm
--     (the long claw on the raft with its pink fuse box). The floodlight Eye and the crew badge stay.
--   Iggy Rex (landmark with an "Iggy" model): follows Iggy (BossService moves him), sized over Body/Head/Claw/Tail.
--     Tail sways and whips, claw arm snaps, jaw opens on a roar, hard-hat adjust in a taunt. Throat flaps stay.
--   Saucers (workspace.Aliens "DeepLight"): follows its Body (BossLife bobs and tips it). Rim spins, ring lights chase,
--     hatch opens while Deeplings drop, on a zap / laser and while it dips; it leans into the way it flies and wobbles
--     when hit. The core (the thing you hit) stays.
-- States from the server: landmark Attack/AttackAt (the red warning for BOSS_TELEGRAPH_SECONDS, then the strike),
-- Mood/MoodAt (Taunt, Roar, Stagger: BossKit.Mood), Health drops (flinch + white flash), BossState "Won", Angry
-- (phase 3: a red glow); saucer State (Hover, Tell, Dip, Beaten, Leave) and Mood.
-- Falls back to the old look when the pieces don't load (JointRig.Ready false) or a look part is missing.
-- Phones: one RenderStepped loop and one workspace:BulkMoveTo; only rigs within Range (LiteMode: x LiteRange) pose,
-- the rest hold their pose and just follow.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local JointRig = require(script.Parent:WaitForChild("JointRig"))

local C = Config.BOSS_RIGS
local LIFE = Config.BOSS_LIFE
local A = Config.ALIENS
local TELL = Config.BOSS_TELEGRAPH_SECONDS

if not C or not C.Enabled then
	return
end

local player = Players.LocalPlayer

local holder = Instance.new("Folder") -- made on this client only
holder.Name = "BossRigs"
holder.Parent = workspace

type Def = { Key: string, Body: string, Fit: { string }, Hide: { string }, Keep: { string }, Align: string, Scale: number, Raise: number }

-- rest = its home pose, learned once it has stood still a moment with the fuse box shut (never mid-slam / taunt)
type Arm = { model: Model, rest: CFrame?, last: CFrame?, stillAt: number, parts: { BasePart }, fuse: BasePart?, hidden: boolean }

type Rec = {
	key: string,
	host: Model, -- the landmark, or the saucer
	rig: JointRig.Rig,
	body: Instance, -- what the rig follows (a Model by its pivot, or the saucer's Body part)
	turn: CFrame, -- body pivot -> facing (-Z = its front)
	offset: CFrame, -- facing -> the rig's middle
	def: Def?,
	hidden: { BasePart },
	arms: { Arm },
	flash: Highlight,
	angry: Highlight?, -- made the first time it turns red (fewer Highlights: the client has a limit)
	scale0: number, -- the body's model scale when attached (Iggy shrinks with ScaleTo when beaten)
	lastPos: Vector3?,
	vel: Vector3,
	speed: number,
	lastHp: number?,
	hitAt: number,
	attackAt: number,
	lastAttackAt: any, -- the server's AttackAt last seen
	state: string,
	stateAt: number,
	zapAt: number,
	posed: boolean,
	lastCF: CFrame?,
	checkAt: number,
	lamp: boolean?, -- Shellback: the floodlight Eye rides the left eye stalk (nil = not tried yet, false = can't)
	lampBone: Bone?,
	lampOffset: CFrame?,
	eye: BasePart?,
}

local recs: { [Model]: Rec } = {}
local nextTry: { [Model]: number } = {}
local failed: { [Model]: boolean } = {}

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function pivotOf(inst: Instance): CFrame
	return if inst:IsA("Model") then inst:GetPivot() elseif inst:IsA("BasePart") then inst.CFrame else CFrame.identity
end

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

-- Look parts named in `names` (and all their children) under root; never a weak spot or a Keep name.
local function collect(root: Instance, names: { string }, keep: { string }): { BasePart }
	local want: { [string]: boolean } = {}
	local skip: { [string]: boolean } = {}
	for _, n in names do
		want[n] = true
	end
	for _, n in keep do
		skip[n] = true
	end
	local out: { BasePart } = {}
	local seen: { [Instance]: boolean } = {}
	local function add(p: Instance)
		if p:IsA("BasePart") and not seen[p] and not skip[p.Name] and not CollectionService:HasTag(p, "BossWeakSpot") then
			seen[p] = true
			table.insert(out, p)
		end
	end
	for _, d in root:GetDescendants() do
		if want[d.Name] then
			add(d)
			for _, e in d:GetDescendants() do
				add(e)
			end
		end
	end
	return out
end

-- The box round these parts, in frame's space.
local function boxIn(frame: CFrame, parts: { BasePart }): (Vector3?, Vector3?)
	local lo: Vector3? = nil
	local hi: Vector3? = nil
	for _, p in parts do
		local cf = frame:ToObjectSpace(p.CFrame)
		local h = p.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local c = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
					local l, u = lo, hi
					lo = if l then Vector3.new(math.min(l.X, c.X), math.min(l.Y, c.Y), math.min(l.Z, c.Z)) else c
					hi = if u then Vector3.new(math.max(u.X, c.X), math.max(u.Y, c.Y), math.max(u.Z, c.Z)) else c
				end
			end
		end
	end
	return lo, hi
end

-- A quarter turn (or none) so the body's -Z points where the landmark faces (the raft).
local function faceTurn(bodyCF: CFrame, frontCF: CFrame): CFrame
	local lv = bodyCF:VectorToObjectSpace(frontCF.LookVector)
	local yaw = math.atan2(-lv.X, -lv.Z)
	local q = math.pi / 2
	return CFrame.Angles(0, math.floor(yaw / q + 0.5) * q, 0)
end

local function setHidden(parts: { BasePart }, on: boolean)
	local v = if on then 1 else 0
	for _, p in parts do
		if p.Parent and p.LocalTransparencyModifier ~= v then
			p.LocalTransparencyModifier = v
		end
	end
end

local function highlight(name: string, color: Color3, fill: number, adornee: Model): Highlight
	local h = Instance.new("Highlight")
	h.Name = name
	h.FillColor = color
	h.FillTransparency = fill
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Enabled = false
	h.Adornee = adornee
	h.Parent = adornee
	return h
end

local function newRec(key: string, host: Model, rig: JointRig.Rig, body: Instance, turn: CFrame, offset: CFrame, def: Def?, hidden: { BasePart }): Rec
	local raftName = host:GetAttribute("RaftName")
	if typeof(raftName) == "string" then
		rig.model:SetAttribute("RaftName", raftName)
		rig.model:SetAttribute("BossFightRaft", raftName)
	end
	rig.model.Parent = holder
	local hp = host:GetAttribute("Health")
	local rec: Rec = {
		key = key,
		host = host,
		rig = rig,
		body = body,
		turn = turn,
		offset = offset,
		def = def,
		hidden = hidden,
		arms = {},
		flash = highlight("HitFlash", Color3.new(1, 1, 1), 0.35, rig.model),
		angry = nil,
		scale0 = if body:IsA("Model") then (body :: Model):GetScale() else 1,
		vel = Vector3.zero,
		speed = 0,
		lastHp = if typeof(hp) == "number" then hp else nil,
		hitAt = -100,
		attackAt = -100,
		lastAttackAt = host:GetAttribute("AttackAt"),
		state = "Idle",
		stateAt = os.clock(),
		zapAt = -100,
		posed = false,
		checkAt = 0,
	}
	recs[host] = rec
	setHidden(hidden, true)
	return rec
end

local function drop(host: Model)
	local rec = recs[host]
	if not rec then
		return
	end
	recs[host] = nil
	setHidden(rec.hidden, false)
	for _, arm in rec.arms do
		setHidden(arm.parts, false)
	end
	rec.rig.model:Destroy()
end

-- Shellback's arms: each Model in Arms (Arm1..3) with its fuse box (the weak spot).
local function armsOf(host: Model): { Arm }
	local list: { Arm } = {}
	local folder = host:FindFirstChild("Arms", true)
	if not folder then
		return list
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") then
			local parts: { BasePart } = {}
			local fuse: BasePart? = nil
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, d)
					if fuse == nil and (CollectionService:HasTag(d, "BossWeakSpot") or d.Name == "FuseBox") then
						fuse = d
					end
				end
			end
			table.insert(list, {
				model = m,
				rest = nil,
				last = nil,
				stillAt = os.clock(),
				parts = parts,
				fuse = fuse,
				hidden = false,
			})
		end
	end
	return list
end

local function attachBoss(host: Model, def: Def): boolean
	local ready = JointRig.Ready(def.Key)
	if ready == nil then
		return false -- still loading: try again
	end
	if ready == false then
		failed[host] = true -- the pieces don't load: the old look stays
		return false
	end
	local found = host:FindFirstChild(def.Body, true)
	if not found or not found:IsA("Model") then
		return false
	end
	local body = found :: Model
	local fit = collect(body, def.Fit, def.Keep)
	local parts = CreatureParts[def.Key]
	if #fit == 0 or not parts then
		return false -- not built / streamed out yet
	end
	local pivot = body:GetPivot()
	local turn = faceTurn(pivot, host:GetPivot())
	local lo, hi = boxIn(pivot * turn, fit)
	if not lo or not hi then
		return false
	end
	local r = (hi - lo) / parts.Size
	local scale = (r.X * r.Y * r.Z) ^ (1 / 3) * def.Scale
	if scale ~= scale or scale <= 0.01 then
		failed[host] = true
		return false
	end
	local rig = JointRig.Build(def.Key, scale, nil, true)
	if not rig then
		failed[host] = true
		return false
	end
	local mid = (lo + hi) / 2
	local y = if def.Align == "Bottom" then lo.Y + parts.Size.Y * scale / 2 else mid.Y
	local rec = newRec(def.Key, host, rig, body, turn, CFrame.new(mid.X, y + def.Raise, mid.Z), def, collect(body, def.Hide, def.Keep))
	if def.Key == "Shellback" then
		rec.arms = armsOf(host)
	end
	return true
end

local function attachSaucer(m: Model): boolean
	if Config.SAUCER_LOOK.Enabled then -- the Blender toy UFO (SaucerLook.client) draws saucers instead
		failed[m] = true
		return false
	end
	local ready = JointRig.Ready("Saucer")
	if ready == nil then
		return false
	end
	if ready == false then
		failed[m] = true
		return false
	end
	local body = m:FindFirstChild("Body")
	local parts = CreatureParts.Saucer
	if not body or not body:IsA("BasePart") or not parts then
		return false
	end
	local scale = A.Size.X / parts.Size.X * C.Saucer.Scale
	local rig = JointRig.Build("Saucer", scale, nil, true)
	if not rig then
		failed[m] = true
		return false
	end
	-- the hatch (the rig's bottom) sits just over the core, the part you hit
	local rigH = parts.Size.Y * scale
	local y = -A.Size.Y / 2 + rigH / 2
	local core = m:FindFirstChild("Core")
	if core and core:IsA("BasePart") then
		y = body.CFrame:PointToObjectSpace(core.Position).Y + core.Size.Y * 0.2 + rigH / 2
	end
	newRec("Saucer", m, rig, body, CFrame.identity, CFrame.new(0, y, 0), nil, { body })
	return true
end

local DEFS: { Def } = { (C.Shellback :: any) :: Def, (C.Iggy :: any) :: Def }

local function scan()
	local now = os.clock()
	for _, host in CollectionService:GetTagged("BossBar") do
		if host:IsA("Model") and not recs[host] and not failed[host] and now >= (nextTry[host] or 0) and host:IsDescendantOf(workspace) then
			nextTry[host] = now + 2
			for _, def in DEFS do
				if host:FindFirstChild(def.Body, true) then
					attachBoss(host, def)
					break
				end
			end
		end
	end
	local aliens = workspace:FindFirstChild("Aliens")
	if aliens then
		for _, m in aliens:GetChildren() do
			if m:IsA("Model") and m.Name == "DeepLight" and not recs[m] and not failed[m] then
				attachSaucer(m)
			end
		end
	end
	for host in failed do
		if not host.Parent then
			failed[host] = nil
			nextTry[host] = nil
		end
	end
	for host in nextTry do
		if not host.Parent then
			nextTry[host] = nil
		end
	end
end

-- A zap or a laser fired near a saucer: its hatch opens for a moment.
task.spawn(function()
	local aliens = workspace:WaitForChild("Aliens", math.huge)
	if not aliens then
		return
	end
	aliens.ChildAdded:Connect(function(c)
		if not c:IsA("BasePart") or (c.Name ~= "Zap" and c.Name ~= "Laser") then
			return
		end
		task.defer(function()
			local at = c.Position
			for _, rec in recs do
				if rec.key == "Saucer" and rec.body.Parent then
					local d = pivotOf(rec.body).Position - at
					if Vector3.new(d.X, 0, d.Z).Magnitude <= C.Saucer.ZapNear then
						rec.zapAt = os.clock()
					end
				end
			end
		end)
	end)
end)

local MOOD_LEN: { [string]: number } = {
	Taunt = LIFE.TauntSeconds,
	Roar = LIFE.RoarSeconds,
	Stagger = LIFE.Combo.StaggerSeconds,
}

-- The newer of the mood and the attack (server times): state, seconds since it began, the attack name.
local function bossState(rec: Rec, snow: number): (string, number, string?)
	local host = rec.host
	if host:GetAttribute("BossState") == "Won" then
		return if rec.key == "Iggy" then "Beaten" else "Stagger", 0, nil -- Iggy shrinks back into Rex; the crab reels
	end
	local mood = host:GetAttribute("Mood")
	local moodAt = host:GetAttribute("MoodAt")
	local mt = if typeof(moodAt) == "number" then snow - moodAt else math.huge
	local attack = host:GetAttribute("Attack")
	local attackAt = host:GetAttribute("AttackAt")
	local at = if typeof(attackAt) == "number" then snow - attackAt else math.huge
	local move = if typeof(attack) == "string" and at < TELL + 2 then attack else nil
	if typeof(mood) == "string" and mt < (MOOD_LEN[mood] or 0) and mt <= at then
		return mood, mt, move
	end
	if typeof(attack) == "string" then
		if attack == "Puff" and at < Config.IGGY.PuffSeconds then
			return "Puff", at, nil
		elseif attack ~= "Puff" and at < TELL then
			return "Tell", at, move
		end
	end
	return "Idle", 0, move
end

local function saucerState(rec: Rec, snow: number, now: number): (string, number, number)
	local m = rec.host
	local st = m:GetAttribute("State")
	local state = if st == "Tell" then "Tell" elseif st == "Dip" then "Dip" elseif st == "Beaten" or st == "Leave" then "Leave" else "Idle"
	local since = 0
	if state ~= "Leave" then
		local mood = m:GetAttribute("Mood")
		local moodAt = m:GetAttribute("MoodAt")
		local mt = if typeof(moodAt) == "number" then snow - moodAt else math.huge
		if typeof(mood) == "string" and mt < (MOOD_LEN[mood] or 0) then
			state = mood
			since = mt
		end
	end
	local open = 0
	local beam = m:FindFirstChild("Beam")
	if st == "Dip" or now - rec.zapAt < C.Saucer.ZapOpenSeconds then
		open = 1
	elseif st == "Hover" and beam and beam:IsA("BasePart") and beam.Transparency < 1 then -- Deeplings dropping
		open = 1
	end
	return state, since, open
end

-- remake-shellback: the Blender crab's clip for this moment (Config.BOSS_RIGS.Shellback.Clips). A new move or mood
-- restarts its clip; the strike in the clip is timed to land when the red warning is full.
-- remake-iggy: the same for Iggy Rex (BOSS_RIGS.Iggy.Clips): a move's At = seconds after AttackAt that it strikes
-- (Tongue Grab tracks 2 s first; default the red warning), and his Puff (throat open) plays its own loop.
local function shellClip(rec: Rec, state: string, move: string?, now: number): (string, string, number)
	local SC = (C :: any)[rec.key].Clips
	local host = rec.host
	if host:GetAttribute("BossState") == "Won" then
		return "Death", "Death", 1
	end
	if state == "Puff" and SC.Puff then
		return SC.Puff, "Puff" .. tostring(host:GetAttribute("AttackAt")), 1
	end
	if SC.Moods[state] then
		return SC.Moods[state], state .. tostring(host:GetAttribute("MoodAt")), 1
	end
	local m = if move then SC.Moves[move] else nil
	if now - rec.hitAt < 0.45 and not (m and state == "Tell") then
		return "Hit", "Hit" .. tostring(rec.hitAt), 1
	end
	if m then
		return m.Clip, (move :: string) .. tostring(host:GetAttribute("AttackAt")), if m.Strike then m.Strike / (m.At or TELL) else 1
	end
	local r = rec :: any
	r.shellWalk = rec.speed > (if r.shellWalk then 0.25 else 0.6) -- a gap so the legs never flicker walk/idle
	if r.shellWalk then
		return "Walk", "Walk", 1
	end
	return "Idle", "Idle", 1
end

-- Degrees from the rig's nose to me (+ = its left), nil when I'm far or not spawned.
local function lookYaw(cf: CFrame): number?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local rel = cf:PointToObjectSpace(root.Position)
	if rel.Magnitude > 400 then
		return nil
	end
	return math.deg(math.atan2(-rel.X, -rel.Z))
end

-- Shellback's arms: hidden while they rest upright with the fuse box shut, shown from the slam's wind-up (it leans
-- back ~12 degrees during the red warning) until it is home again. Its rest pose is learned once it stood still
-- ArmStillSeconds with the fuse shut, so an arm first seen mid-slam or mid-return is never taken as "home".
local function updateArms(rec: Rec, now: number)
	local anchor = rec.host:GetPivot()
	local limit = math.cos(math.rad(C.ArmRestAngle))
	for _, arm in rec.arms do
		if not arm.model.Parent then
			continue
		end
		local rel = anchor:ToObjectSpace(arm.model:GetPivot())
		local open = arm.fuse ~= nil and arm.fuse:GetAttribute("Open") == true
		local last = arm.last
		if open or last == nil or not same(last, rel) then
			arm.stillAt = now
		elseif arm.rest == nil and now - arm.stillAt >= C.ArmStillSeconds then
			arm.rest = rel
		end
		arm.last = rel
		local rest = arm.rest
		local home = rest ~= nil and not open and rel.UpVector:Dot(rest.UpVector) >= limit
		if home ~= arm.hidden then
			arm.hidden = home
			setHidden(arm.parts, home)
		end
	end
end

local params: JointRig.Params = { speed = 0, hitAt = -100, attackAt = -100, stateAt = 0 }
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}
local sinceScan = 1

local function push(rig: JointRig.Rig)
	for i, p in rig.parts do
		table.insert(bulkParts, p)
		table.insert(bulkCFs, rig.cframes[i])
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	sinceScan += dt
	if sinceScan >= 1 then
		sinceScan = 0
		scan()
	end
	if next(recs) == nil then
		return
	end
	local now = os.clock()
	local snow = workspace:GetServerTimeNow()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local camPos = camera.CFrame.Position
	local liteK = if lite() then C.LiteRange else 1
	table.clear(bulkParts)
	table.clear(bulkCFs)
	for host, rec in recs do
		if not host.Parent or not rec.body.Parent then
			drop(host)
			continue
		end
		local saucerRig = rec.key == "Saucer"
		local frame = pivotOf(rec.body) * rec.turn
		local offset = rec.offset
		local follow = rec.body
		if follow:IsA("Model") then -- beaten Iggy shrinks (ScaleTo): keep the rig on the shrinking body
			local k = (follow :: Model):GetScale() / rec.scale0
			if math.abs(k - 1) > 1e-3 then
				offset = CFrame.new(offset.Position * k) * offset.Rotation
			end
		end
		local rigCF = frame * offset
		-- now and then: look parts that streamed in late, the phase-3 red glow
		if now >= rec.checkAt then
			rec.checkAt = now + 1
			local def = rec.def
			if def then
				local body = rec.body
				rec.hidden = collect(body, def.Hide, def.Keep)
				if def.Key == "Shellback" and #rec.arms == 0 then
					rec.arms = armsOf(host)
				end
			end
			setHidden(rec.hidden, true)
			local angry = host:GetAttribute("Angry") == true
			local hl = rec.angry
			if angry and not hl then
				hl = highlight("Angry", Color3.fromRGB(255, 60, 40), 0.65, rec.rig.model)
				rec.angry = hl
			end
			if hl and hl.Enabled ~= angry then
				hl.Enabled = angry
			end
		end
		-- how fast it moves, smoothed
		local pos = rigCF.Position
		if rec.lastPos then
			local v = (pos - rec.lastPos :: Vector3) / math.max(dt, 1 / 240)
			if v.Magnitude > 200 then -- a jump (teleport / placed): not a move
				v = Vector3.zero
			end
			rec.vel += (v - rec.vel) * math.min(1, dt * 4)
			rec.speed = Vector3.new(rec.vel.X, 0, rec.vel.Z).Magnitude
		end
		rec.lastPos = pos
		-- hit: Health dropped
		local hp = host:GetAttribute("Health")
		if typeof(hp) == "number" then
			if rec.lastHp and hp < rec.lastHp then
				rec.hitAt = now
			end
			rec.lastHp = hp
		end
		local flashOn = now - rec.hitAt < LIFE.FlashSeconds
		if rec.flash.Enabled ~= flashOn then
			rec.flash.Enabled = flashOn
		end
		-- state
		local state: string
		local since: number
		local move: string? = nil
		params.open = nil
		if saucerRig then
			local open: number
			state, since, open = saucerState(rec, snow, now)
			params.open = open
			-- it leans into the way it flies
			local flat = Vector3.new(rec.vel.X, 0, rec.vel.Z)
			if flat.Magnitude > 0.5 then
				local ang = math.rad(math.min(flat.Magnitude * C.Saucer.TiltPerSpeed, C.Saucer.TiltMax))
				local axis = Vector3.yAxis:Cross(flat.Unit)
				rigCF = CFrame.new(pos) * CFrame.fromAxisAngle(axis, ang) * CFrame.new(-pos) * rigCF
			end
		else
			state, since, move = bossState(rec, snow)
			local at = host:GetAttribute("AttackAt")
			if at ~= rec.lastAttackAt then
				rec.lastAttackAt = at
				if typeof(at) == "number" and host:GetAttribute("Attack") ~= "Puff" then
					rec.attackAt = now - (snow - at) + TELL -- the strike lands when the red warning is full
				end
			end
		end
		if state ~= rec.state then
			rec.state = state
			rec.stateAt = now - since
		end
		if #rec.arms > 0 then
			updateArms(rec, now)
		end
		local range = (if saucerRig then C.SaucerRange else C.Range) * liteK
		if (pos - camPos).Magnitude <= range or not rec.posed then
			rec.posed = true
			local speed = rec.speed
			if rec.key == "Shellback" and (state == "Tell" or state == "Taunt") then
				speed = math.max(speed, C.Shuffle) -- legs scuttle in place
			end
			params.speed = if saucerRig then 0 else speed
			params.hitAt = rec.hitAt
			params.attackAt = rec.attackAt
			params.stateAt = rec.stateAt
			params.move = move
			params.lookYaw = if saucerRig then nil else lookYaw(rigCF)
			params.clip, params.clipKey, params.clipSpeed = nil, nil, nil
			if (rec.key == "Shellback" or rec.key == "Iggy") and (C :: any)[rec.key].Clips then
				params.clip, params.clipKey, params.clipSpeed = shellClip(rec, state, move, now)
			end
			JointRig.Pose(rec.rig, rigCF, state, now, dt, params)
			push(rec.rig)
		elseif rec.lastCF == nil or not same(rec.lastCF :: CFrame, rigCF) then
			JointRig.Follow(rec.rig, rigCF) -- far: hold the pose, follow the body
			push(rec.rig)
		end
		rec.lastCF = rigCF
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- remake-shellback: after the Animator has posed the skin, the server's floodlight Eye (the stare beam's look) rides
-- the left eye stalk's lamp on this screen, sized to the lamp face (Config.BOSS_RIGS.Shellback.Lamp).
local function setupLamp(rec: Rec, skin: any): boolean
	local L = (C.Shellback :: any).Lamp
	local b = skin.model:FindFirstChild(L.Bone, true)
	local o = skin.model:FindFirstChild(L.Other, true)
	local eye = rec.body:FindFirstChild("Eye", true)
	if not (b and o and eye and b:IsA("Bone") and o:IsA("Bone") and eye:IsA("BasePart")) then
		return false
	end
	local k = (b.WorldPosition - o.WorldPosition).Magnitude / L.Gap
	if k ~= k or k <= 0 then
		return false
	end
	local rot = (pivotOf(rec.body) * rec.turn * rec.offset).Rotation
	local cf = CFrame.new(b.WorldPosition + rot:VectorToWorldSpace(L.Offset * k)) * rot
	rec.lampBone = b
	rec.lampOffset = b.WorldCFrame:ToObjectSpace(cf)
	rec.eye = eye
	eye.Size = Vector3.new(L.Face.X * k, L.Face.Y * k, eye.Size.Z)
	return true
end

RunService.Heartbeat:Connect(function()
	for _, rec in recs do
		if rec.key ~= "Shellback" or rec.lamp == false or not (C.Shellback :: any).Lamp then
			continue
		end
		local skin = (rec.rig :: any).skin
		if not skin then
			continue
		end
		if rec.lamp == nil then
			rec.lamp = setupLamp(rec, skin)
		end
		local b, off, eye = rec.lampBone, rec.lampOffset, rec.eye
		if rec.lamp and b and off and eye and eye.Parent then
			eye.CFrame = b.TransformedWorldCFrame * off
		end
	end
end)
