--!strict
-- Boss attack swings (row 14 "characters move": attack). Looks only, on each client: BossService stamps a landmark's
-- "Attack" + "AttackAt" attributes when an attack starts; the boss body (Config.BOSS_SWING.Body, a look-only Model in
-- the landmark) then rears back during the red warning, lunges at the raft and settles, following Config keys.
-- Moves are applied as a delta on top of wherever the server has the body, so a server move is never undone.
-- The server still decides every hit.
-- Alive fights (2026-12-11, Config.BOSS_LIFE): Iggy Rex's body too (BOSS_SWING.Bodies); moods from the landmark's
-- Mood/MoodAt (BossKit.Mood: Taunt, Roar, Stagger) play their keys; Roll + Shake in keys; a white flash on a hit; and
-- in a taunt the limbs move: Shellback claps its two claw legs (Arms.Arm1 / Arm3, only while they rest at home),
-- Iggy tips his head (the hard hat) and waves his claw, then flicks his tongue (a look-only part).
-- A server move is spotted (the pivot is not where this script left it) and then taken as the new rest pose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.BOSS_SWING
local LIFE = Config.BOSS_LIFE
type Key = { t: number, Up: number?, Pitch: number?, Forward: number?, Roll: number?, Shake: number? }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function mix(a: number?, b: number?, x: number): number
	local p, q = a or 0, b or 0
	return p + (q - p) * x
end

-- Pose at time t (seconds since start) between the keys, eased: up, pitch, forward, roll, shake.
local function pose(keys: { Key }, t: number): (number, number, number, number, number)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b.t then
			local span = math.max(b.t - a.t, 1e-3)
			local x = TweenService:GetValue(math.clamp((t - a.t) / span, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			return mix(a.Up, b.Up, x), mix(a.Pitch, b.Pitch, x), mix(a.Forward, b.Forward, x), mix(a.Roll, b.Roll, x), mix(a.Shake, b.Shake, x)
		end
	end
	local z = keys[#keys]
	return z.Up or 0, z.Pitch or 0, z.Forward or 0, z.Roll or 0, z.Shake or 0
end

-- Same pivot as last frame (nothing but this script moved it)?
local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 0.01 and a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

-- A rotation `r` (world axes) about the point p, as a world-space offset.
local function about(p: Vector3, r: CFrame): CFrame
	return CFrame.new(p) * r * CFrame.new(-p)
end

-- One posed limb (a Model by its pivot, or a part): undone before the body moves, put back after.
type Limb = { inst: Instance, r: CFrame, expect: CFrame? }
local function pivotOf(inst: Instance): CFrame
	return if inst:IsA("Model") then inst:GetPivot() else (inst :: BasePart).CFrame
end
local function setPivot(inst: Instance, cf: CFrame)
	if inst:IsA("Model") then
		inst:PivotTo(cf)
	else
		(inst :: BasePart).CFrame = cf
	end
end
local function undoLimb(l: Limb)
	if not l.inst.Parent then
		return
	end
	local cur = pivotOf(l.inst)
	if l.expect and same(cur, l.expect) and l.r ~= CFrame.identity then
		setPivot(l.inst, about(cur.Position, l.r:Inverse()) * cur)
	end
	l.r = CFrame.identity
	l.expect = nil
end
local function applyLimb(l: Limb, r: CFrame)
	if not l.inst.Parent then
		return
	end
	local cur = pivotOf(l.inst)
	local posed = about(cur.Position, r) * cur
	setPivot(l.inst, posed)
	l.r = r
	l.expect = posed
end

-- Which way is "at the raft": toward my character, else the landmark's front (−Z, the way the arms reach).
local function forwardOf(landmark: Model, from: Vector3): Vector3
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local d = flat(root.Position - from)
		if d.Magnitude > 1 then
			return d.Unit
		end
	end
	local look = flat(landmark:GetPivot().LookVector)
	return if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
end

-- One record per boss body. Every frame (one Heartbeat loop) its pose = the attack keys (if one is playing) + slow
-- breathing + a flinch when the landmark's Health drops (creature life pass 2026-12-11: never frozen, reacts to hits).
type Boss = {
	landmark: Model,
	body: Model,
	last: CFrame, -- the offset applied last frame (undone before the next one, so server moves are kept)
	baseLocal: Vector3, -- bottom middle of the body, in its resting pivot's space
	keys: { Key }?,
	started: number,
	hurtAt: number,
	lastHp: number?,
	phase: number,
	expect: CFrame?, -- the pivot this script left (else the server moved it)
	mood: string?, -- the playing mood (Taunt: the limbs move too)
	limbs: { Limb },
	flash: Highlight?,
	tongue: BasePart?, -- Iggy's taunt tongue (look only)
}
local bosses: { [Model]: Boss } = {}

local function findBody(landmark: Model): Model?
	for _, name in (C.Bodies or { C.Body }) :: { string } do
		local body = landmark:FindFirstChild(name, true)
		if body and body:IsA("Model") then
			return body
		end
	end
	return nil
end

local function bossOf(landmark: Model): Boss?
	local b = bosses[landmark]
	if b and b.body.Parent then
		return b
	end
	local body = findBody(landmark)
	if not body then
		return nil
	end
	-- Limbs that move in a taunt: Shellback's two claw legs, Iggy's head (hard hat) and claw.
	local limbs: { Limb } = {}
	for _, name in { "Arm1", "Arm3", "Head", "Claw" } do
		local inst = (if name == "Head" or name == "Claw" then body else landmark):FindFirstChild(name, true)
		-- Anchored only: moving a welded (unanchored) piece would drag its whole assembly (all of Iggy) with it.
		local main = if inst and inst:IsA("Model") then inst.PrimaryPart elseif inst and inst:IsA("BasePart") then inst else nil
		if inst and main and main.Anchored then
			table.insert(limbs, { inst = inst, r = CFrame.identity })
		end
	end
	local flash = Instance.new("Highlight")
	flash.Name = "HitFlash"
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 0.35
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Enabled = false
	flash.Adornee = body
	flash.Parent = body
	local cf, size = body:GetBoundingBox()
	local bottom = cf.Position - Vector3.new(0, size.Y / 2, 0)
	local hp = landmark:GetAttribute("Health")
	local made: Boss = {
		landmark = landmark,
		body = body,
		last = CFrame.identity,
		baseLocal = body:GetPivot():PointToObjectSpace(bottom),
		started = 0,
		hurtAt = -100,
		lastHp = if typeof(hp) == "number" then hp else nil,
		phase = math.random() * 6,
		limbs = limbs,
		flash = flash,
	}
	bosses[landmark] = made
	return made
end

local Audio = require(script.Parent:WaitForChild("Audio"))

-- kind = an attack name (landmark "Attack") or a mood (landmark "Mood"); body-specific keys first (IggyTaunt).
local function play(landmark: Model, kind: any, isMood: boolean)
	local b = bossOf(landmark)
	if typeof(kind) ~= "string" or not b then
		return
	end
	local all = C.Keys :: { [string]: { Key } }
	local keys = all[b.body.Name .. kind] or all[kind]
	if not keys or #keys < 2 then
		return
	end
	b.keys = keys -- a newer attack takes over from the current pose
	b.started = os.clock()
	b.mood = if isMood then kind else nil
	if isMood then
		local cam = workspace.CurrentCamera
		local near = cam ~= nil and (cam.CFrame.Position - b.body:GetPivot().Position).Magnitude <= LIFE.SoundRange * 1.5
		if near and kind == "Roar" then
			Audio.Play("BossRoar", b.body:GetPivot().Position)
		elseif near and kind == "Stagger" then
			Audio.Play("BossStagger", b.body:GetPivot().Position)
		end
	end
end

-- The tongue flick (Iggy's taunt): a pink look-only bar out of his Mouth, in and out twice.
local function tongueFor(b: Boss, t: number)
	local mouth = b.body:FindFirstChild("Mouth", true)
	local out = if t < 1.2 then math.abs(math.sin(t / 1.2 * math.pi * 2)) else 0
	if not (mouth and mouth:IsA("BasePart")) or out < 0.02 then
		if b.tongue then
			b.tongue:Destroy()
			b.tongue = nil
		end
		return
	end
	local tg = b.tongue
	if not tg then
		local p = Instance.new("Part")
		p.Name = "TauntTongue"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Color = Color3.fromRGB(255, 120, 160)
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = b.body
		b.tongue = p
		tg = p
	end
	local len = 1 + out * 7
	local fwd = b.body:GetPivot().LookVector
	local from = (mouth :: BasePart).Position
	local wig = math.sin(t * 30) * 0.6
	local to = from + fwd * len + Vector3.new(0, wig, 0)
	local tp = tg :: BasePart
	tp.Size = Vector3.new(1.1, 0.5, len)
	tp.CFrame = CFrame.lookAt((from + to) / 2, to)
end

RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local camPos = camera.CFrame.Position
	local lite = workspace:GetAttribute("LiteMode") == true
	for landmark, b in bosses do
		local body = b.body
		if not body.Parent or not landmark.Parent then
			bosses[landmark] = nil
			continue
		end
		local hp = landmark:GetAttribute("Health")
		if typeof(hp) == "number" then
			local was = b.lastHp
			if was and hp < was then
				b.hurtAt = now
			end
			b.lastHp = hp
		end
		-- the white hit flash (Config.BOSS_SWING.Flash)
		local fl = b.flash
		if fl then
			local on = now - b.hurtAt < (C.Flash or 0.12)
			if fl.Enabled ~= on then
				fl.Enabled = on
			end
		end
		-- 1. take the limbs back to rest (they ride on the body), 2. the body, 3. the limbs again
		for _, l in b.limbs do
			undoLimb(l)
		end
		local cur = body:GetPivot()
		local exp = b.expect
		local rest = if exp and same(cur, exp) then b.last:Inverse() * cur else cur -- else the server moved it
		local base = rest * b.baseLocal
		local d = (camPos - base).Magnitude
		local swinging = b.keys ~= nil
		-- far away: only the attack plays (big moves seen from afar); breathing and flinches need you nearer
		if d > C.Range or (not swinging and d > C.Range * (if lite then 0.15 else 0.35)) then
			if b.last ~= CFrame.identity then
				body:PivotTo(rest)
				b.last = CFrame.identity
			end
			b.expect = rest
			if b.tongue then
				b.tongue:Destroy()
				b.tongue = nil
			end
			continue
		end
		local up, pitch, forward, roll, shake = 0, 0, 0, 0, 0
		local keys = b.keys
		local moodT = -1
		if keys then
			local t = now - b.started
			if t >= keys[#keys].t then
				b.keys = nil
				b.mood = nil
			else
				up, pitch, forward, roll, shake = pose(keys, t)
				if b.mood == "Taunt" then
					moodT = t
				end
			end
		end
		if shake > 0 then
			roll += math.sin(now * 47) * shake
			pitch += math.sin(now * 39 + 1) * shake * 0.6
		end
		local B = C.Breathe
		local breath = math.sin((now / B.Seconds) * math.pi * 2 + b.phase)
		up += breath * B.Up
		pitch += breath * B.Pitch
		local R = C.Recoil
		local h = (now - b.hurtAt) / R.Seconds
		if h >= 0 and h < 1 then
			local k = math.sin((if h < 0.25 then h / 0.25 else 1 - (h - 0.25) / 0.75) * math.pi / 2)
			up += R.Up * k
			pitch += R.Pitch * k
			forward += R.Forward * k
		end
		local fwd = forwardOf(landmark, base)
		local right = fwd:Cross(Vector3.yAxis)
		local offset = CFrame.new(base + Vector3.yAxis * up + fwd * forward)
			* CFrame.fromAxisAngle(right, math.rad(pitch))
			* CFrame.fromAxisAngle(fwd, math.rad(roll))
			* CFrame.new(-base)
		local posed = offset * rest
		body:PivotTo(posed)
		b.last = offset
		b.expect = posed
		-- The taunt's limbs (only near: phones far away skip it).
		if moodT >= 0 then
			local k = math.sin(math.clamp(moodT / LIFE.TauntSeconds, 0, 1) * math.pi) -- in, then back out
			for _, l in b.limbs do
				local name = l.inst.Name
				if name == "Arm1" or name == "Arm3" then
					-- the claw legs swing toward each other and back: clap, clap, clap
					local side = if name == "Arm1" then 1 else -1
					local clap = math.abs(math.sin(moodT * math.pi * 3)) * k
					applyLimb(l, CFrame.fromAxisAngle(Vector3.yAxis, math.rad(-9 * clap * side)))
				elseif name == "Head" then
					-- tips the hard hat: head tilts to the side and nods
					applyLimb(l, CFrame.fromAxisAngle(fwd, math.rad(14 * k * math.sin(moodT * 5)))
						* CFrame.fromAxisAngle(right, math.rad(10 * k)))
				elseif name == "Claw" then
					applyLimb(l, CFrame.fromAxisAngle(right, math.rad(-22 * k * math.abs(math.sin(moodT * 4)))))
				end
			end
			if body.Name == "Iggy" then
				tongueFor(b, math.max(moodT - 0.4, 0))
			end
		elseif b.tongue then
			b.tongue:Destroy()
			b.tongue = nil
		end
	end
end)

local function watch(landmark: Instance)
	if not landmark:IsA("Model") then
		return
	end
	local lm = landmark :: Model
	lm:GetAttributeChangedSignal("AttackAt"):Connect(function()
		play(lm, lm:GetAttribute("Attack"), false)
	end)
	lm:GetAttributeChangedSignal("MoodAt"):Connect(function() -- BossKit.Mood: Taunt / Roar / Stagger
		play(lm, lm:GetAttribute("Mood"), true)
	end)
	task.spawn(function() -- breathe from the start (the body may be built a moment later)
		for _ = 1, 20 do
			if bossOf(lm) or not lm.Parent then
				return
			end
			task.wait(1)
		end
	end)
end

task.spawn(function()
	local setPieces = workspace:WaitForChild("SetPieces", math.huge)
	if not setPieces then
		return
	end
	for _, c in setPieces:GetChildren() do
		watch(c)
	end
	setPieces.ChildAdded:Connect(watch)
end)
