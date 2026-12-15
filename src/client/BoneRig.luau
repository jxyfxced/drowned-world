--!strict
-- BoneRig: brings Blender-rigged creatures to life by posing their real bones (brother A 2026-12-11: "animals/enemies
-- seem stiff ... give bones / bring to life with personalities"). Client only, looks only: the server still moves the
-- creature, picks its state and decides every hit.
--
-- How it works: Roblox imports an FBX armature as Bone instances under the skinned MeshPart. Bone.CFrame is the rest
-- pose; Bone.Transform is the runtime offset on top of it (what Animator writes when an animation plays). This module
-- writes Bone.Transform each frame from small procedural curves, per state:
--   Idle   breathing, head look-around, tail wag, ear twitches, and every few seconds a habit (Sniff, Shake, Scratch,
--          Yawn, LookBack, Huff, Wash) picked from the creature's personality (Config.BONE_RIG.Profiles)
--   Walk / Run   diagonal gait (front-left with back-right), body bob and sway, tail sway
--   Tell   wind-up crouch: body low, head aimed, tail stiff, a tremble (the "it is about to bite" warning)
--   Attack lunge forward, jaw wide open, snap shut, spring back
--   Hit    recoil nose-up and back, with a shake
--   Beaten flop over onto its side
-- Angles are written in the creature's own frame (right / up / forward, found from its Hips->Head bones), so it works
-- whatever roll the bones were exported with and even if the mesh imports turned round.
-- Alternative: author clips (Blender actions or the Animation Editor) and play them with an Animator, or drive joints
-- with AnimationConstraint (Avatar Joint Upgrade). Bone.Transform is used here because the motion is procedural and
-- per-creature, needs no uploaded animation assets, and blends between states for free.
--
-- One shared RenderStepped loop poses every tracked rig (PreRender is the newer name for the same step). Rigs past
-- Config.BONE_RIG.MaxDistance from the camera are skipped; LiteMode shortens that range and poses every other frame.
-- No tables or closures are made per frame: everything is set up in BoneRig.new.
--
-- How to wire (wired 2026-12-12 through JointRig + BlenderSkin for the JointRig creatures; Config.BLENDER_MODELS):
--   local BoneRig = require(script.Parent.BoneRig)      -- from a client script in src/client
--   local rig = BoneRig.new(meshPartOrModel, "Gator")   -- profile name from Config.BONE_RIG.Profiles (or a table)
--   if rig then BoneRig.Track(rig) end
--   -- when the creature's State attribute changes ("Idle", "Walk", "Run", "Tell", "Attack", "Hit", "Beaten"):
--   BoneRig.SetState(rig, state)
--   -- optional: BoneRig.SetLook(rig, playerRootPart.Position) to make it watch someone; nil to look around again
--   -- when it is removed: BoneRig.Untrack(rig) (also happens by itself once the part leaves the game)
-- Bone names expected (art/blender/<Name>.json): Root, Hips (or Body), Spine, Chest, Neck, Head, Jaw, Ear_L, Ear_R,
-- Tail1..TailN, Leg_FL/FR/BL/BR_Upper/_Lower/_Foot. Any that are missing are simply not posed.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local BoneRig = {}

export type Params = {
	Energy: number,
	BreathHz: number,
	TailWag: number,
	TailHz: number,
	WalkHz: number,
	RunHz: number,
	Stride: number,
	JawOpen: number,
	TellTime: number,
	AttackTime: number,
	LookEvery: { number },
	HabitEvery: { number },
	Habits: { string },
	Bones: { [string]: any }?, -- role -> real bone name (Tail: a list), when it differs from the default
	Legs: { { string } }?, -- FL, FR, BL, BR: { upper, lower?, foot? } bone names
	Sway: { string }?, -- bone-name prefixes that drift on their own (tentacles, ropes, fins, lures, eye stalks)
	SwayAmp: number?,
	SwayHz: number?,
	Chatter: number?, -- jaw / lid flaps now and then while idle (radians)
	-- realism pass (a/realism-1): feet that match the ground speed. One gait cycle covers StrideWalk / StrideRun x
	-- the hips height (studs); the cycle rate then follows the creature's real speed (no foot sliding).
	StrideWalk: number?,
	StrideRun: number?,
	BlinkEvery: { number }?, -- seconds between blinks (Lid_L / Lid_R bones)
	Lift: number?, -- how far the lower leg folds as a foot swings forward (radians; default 0.7)
	Crouch: number?, -- size of the Tell crouch (1 = default; real-proportion legs want less)
}

export type Rig = {
	root: BasePart,
	bones: { Bone },
	limits: { Vector3 }, -- per-bone pitch, yaw, and roll safety limits in radians
	rest: { CFrame },
	rot: { CFrame }, -- rest rotation of each bone in the creature's frame
	rotInv: { CFrame },
	frameLocal: CFrame, -- creature frame (right / up / forward) relative to the root part, rotation only
	tp: { number }, -- target pitch / yaw / roll per bone (creature frame, radians)
	ty: { number },
	tr: { number },
	cp: { number }, -- current (smoothed) pitch / yaw / roll
	cy: { number },
	cr: { number },
	ox: number, -- Root offset target (studs, creature frame)
	oy: number,
	oz: number,
	cox: number,
	coy: number,
	coz: number,
	-- bone indices by role (0 = missing)
	iRoot: number,
	iHips: number,
	iSpine: number,
	iChest: number,
	iNeck: number,
	iHead: number,
	iJaw: number,
	iEarL: number,
	iEarR: number,
	tails: { number },
	legU: { number }, -- FL, FR, BL, BR
	legL: { number },
	legF: { number },
	legPhase: { number },
	sway: { number }, -- Params.Sway bones
	scale: number, -- Hips height above Root, studs
	params: Params,
	rng: Random,
	state: string,
	stateT: number,
	clock: number,
	habit: string,
	habitT: number,
	habitLen: number,
	habitSide: number,
	nextHabit: number,
	lookYaw: number,
	lookPitch: number,
	nextLook: number,
	lookTarget: Vector3?,
	earTwitch: number,
	nextEar: number,
	frame: number,
	acc: number,
	tracked: boolean,
	-- realism pass
	iLidL: number,
	iLidR: number,
	blinkT: number, -- 0..1 while a blink runs
	nextBlink: number,
	gaitPhase: number,
	moveSpeed: number, -- studs/s, from the owner (BoneRig.SetSpeed)
	lag: { number }, -- per bone: < 1 = follows later (tail, ears: follow-through and overlap)
}

local C = Config.BONE_RIG
local HABIT_LEN: { [string]: number } = {
	Sniff = 1.6,
	Shake = 1.0,
	Scratch = 1.8,
	Yawn = 2.2,
	LookBack = 1.7,
	Huff = 1.2,
	Wash = 2.0,
	Pant = 3.0,
}
local TAU = math.pi * 2
local IDENTITY = CFrame.identity

local tracked: { Rig } = {}
local conn: RBXScriptConnection? = nil

local function smooth01(x: number): number
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	return x * x * (3 - 2 * x)
end

local function makeParams(profile: (string | { [string]: any })?): Params
	local out: { [string]: any } = table.clone(C.Default :: any)
	local p: { [string]: any }? = nil
	if type(profile) == "string" then
		p = (C.Profiles :: any)[profile]
	elseif type(profile) == "table" then
		p = profile
	end
	if p then
		for k, v in p do
			out[k] = v
		end
	end
	return (out :: any) :: Params
end

local function limitsFor(name: string): Vector3
	local lower = string.lower(name)
	local limits = C.JointLimits
	local key = if lower == "root" then "Root"
		elseif string.find(lower, "jaw") then "Jaw"
		elseif string.find(lower, "foot") then "Foot"
		elseif string.find(lower, "lower") then "LowerLimb"
		elseif string.find(lower, "upper") or string.find(lower, "arm") or string.find(lower, "leg") then "UpperLimb"
		elseif string.find(lower, "tail") then "Tail"
		elseif string.find(lower, "head") or string.find(lower, "neck") then "Head"
		else "Default"
	local degrees = limits[key] or limits.Default
	return Vector3.new(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
end

-- Finds the bones under a MeshPart or a Model, caches rest poses and the creature frame. Nil if it has no bones.
function BoneRig.new(container: Instance, profile: (string | { [string]: any })?): Rig?
	local root: BasePart? = nil
	if container:IsA("BasePart") then
		root = container
	elseif container:IsA("Model") then
		root = container.PrimaryPart
	end
	local bones: { Bone } = {}
	for _, d in container:GetDescendants() do
		if d:IsA("Bone") then
			table.insert(bones, d)
			if not root and d.Parent and d.Parent:IsA("BasePart") then
				root = d.Parent :: BasePart
			end
		end
	end
	if #bones == 0 or not root then
		return nil
	end
	local byName: { [string]: number } = {}
	for i, b in bones do
		b.Transform = IDENTITY
		byName[string.lower(b.Name)] = i
	end
	local params = makeParams(profile)
	local alias: { [string]: any } = params.Bones or {}
	local function find(...: string): number
		local a = alias[(select(1, ...))]
		if type(a) == "string" then
			local i = byName[string.lower(a)]
			if i then
				return i
			end
		end
		for _, n in { ... } do
			local i = byName[string.lower(n)]
			if i then
				return i
			end
		end
		return 0
	end

	local iHips = find("Hips", "Body", "Pelvis")
	local iHead = find("Head")
	local iRoot = find("Root")
	local rootCF = root.CFrame
	-- creature frame: forward = Hips -> Head, flattened; up = the part's up
	local fwd = Vector3.new(0, 0, -1)
	if iHips > 0 and iHead > 0 then
		local d = rootCF:PointToObjectSpace(bones[iHead].WorldPosition) - rootCF:PointToObjectSpace(bones[iHips].WorldPosition)
		d = Vector3.new(d.X, 0, d.Z)
		if d.Magnitude > 1e-3 then
			fwd = d.Unit
		end
	end
	local frameLocal = CFrame.lookAt(Vector3.zero, fwd, Vector3.yAxis)
	local frameWorld = rootCF * frameLocal

	local n = #bones
	local rest: { CFrame }, rot: { CFrame }, rotInv: { CFrame } = table.create(n), table.create(n), table.create(n)
	for i, b in bones do
		rest[i] = b.CFrame
		local r = frameWorld:ToObjectSpace(b.WorldCFrame).Rotation
		rot[i] = r
		rotInv[i] = r:Inverse()
	end

	local tails: { number } = {}
	if type(alias.Tail) == "table" then
		for _, nm in alias.Tail do
			local i = byName[string.lower(nm)]
			if i then
				table.insert(tails, i)
			end
		end
	end
	for k = 1, if #tails > 0 then 0 else 12 do
		local i = find("Tail" .. k, "Tail_" .. k)
		if i == 0 then
			break
		end
		table.insert(tails, i)
	end
	local legU: { number }, legL: { number }, legF: { number } = {}, {}, {}
	for k, side in { "FL", "FR", "BL", "BR" } do
		local names = params.Legs and params.Legs[k]
		if names then
			table.insert(legU, byName[string.lower(names[1] or "")] or 0)
			table.insert(legL, byName[string.lower(names[2] or "")] or 0)
			table.insert(legF, byName[string.lower(names[3] or "")] or 0)
		else
			table.insert(legU, find("Leg_" .. side .. "_Upper"))
			table.insert(legL, find("Leg_" .. side .. "_Lower"))
			table.insert(legF, find("Leg_" .. side .. "_Foot"))
		end
	end
	local sway: { number } = {}
	for _, prefix in params.Sway or {} do
		local pl = string.lower(prefix)
		for i, b in bones do
			if string.sub(string.lower(b.Name), 1, #pl) == pl then
				table.insert(sway, i)
			end
		end
	end

	local scale = 1
	if iHips > 0 then
		local base = if iRoot > 0 then bones[iRoot].WorldPosition.Y else rootCF.Position.Y - root.Size.Y / 2
		scale = math.max(0.3, bones[iHips].WorldPosition.Y - base)
	end

	local rng = Random.new()
	local rig: Rig = {
		root = root,
		bones = bones,
		limits = table.create(n),
		rest = rest,
		rot = rot,
		rotInv = rotInv,
		frameLocal = frameLocal,
		tp = table.create(n, 0),
		ty = table.create(n, 0),
		tr = table.create(n, 0),
		cp = table.create(n, 0),
		cy = table.create(n, 0),
		cr = table.create(n, 0),
		ox = 0,
		oy = 0,
		oz = 0,
		cox = 0,
		coy = 0,
		coz = 0,
		iRoot = iRoot,
		iHips = iHips,
		iSpine = find("Spine"),
		iChest = find("Chest", "Spine2"),
		iNeck = find("Neck"),
		iHead = iHead,
		iJaw = find("Jaw"),
		iEarL = find("Ear_L"),
		iEarR = find("Ear_R"),
		tails = tails,
		legU = legU,
		legL = legL,
		legF = legF,
		legPhase = { 0, math.pi, math.pi, 0 }, -- diagonal pairs: FL+BR, FR+BL
		sway = sway,
		scale = scale,
		params = params,
		rng = rng,
		state = "Idle",
		stateT = 0,
		clock = rng:NextNumber(0, 100), -- so a herd never breathes in step
		habit = "",
		habitT = 0,
		habitLen = 0,
		habitSide = 1,
		nextHabit = rng:NextNumber(params.HabitEvery[1], params.HabitEvery[2]),
		lookYaw = 0,
		lookPitch = 0,
		nextLook = rng:NextNumber(0.5, 2),
		lookTarget = nil,
		earTwitch = 0,
		nextEar = rng:NextNumber(1, 4),
		frame = 0,
		acc = 0,
		tracked = false,
		iLidL = find("Lid_L"),
		iLidR = find("Lid_R"),
		blinkT = 0,
		nextBlink = rng:NextNumber(1, 4),
		gaitPhase = rng:NextNumber(0, TAU),
		moveSpeed = 0,
		lag = table.create(n, 1),
	}
	for i, bone in bones do
		rig.limits[i] = limitsFor(bone.Name)
	end
	-- follow-through: each tail bone a bit later than the one before it, ears and jaw a little late too
	for k, i in tails do
		rig.lag[i] = 0.85 ^ k
	end
	for _, i in { rig.iEarL, rig.iEarR } do
		if i > 0 then
			rig.lag[i] = 0.6
		end
	end
	if rig.iJaw > 0 then
		rig.lag[rig.iJaw] = 0.8
	end
	return rig
end

local function add(rig: Rig, i: number, p: number, y: number, r: number)
	if i > 0 then
		rig.tp[i] += p
		rig.ty[i] += y
		rig.tr[i] += r
	end
end

-- ---------------------------------------------------------------- per-state target curves
local function idle(rig: Rig, dt: number)
	local P = rig.params
	local e = P.Energy
	local c = rig.clock
	local breath = math.sin(c * P.BreathHz * TAU)
	add(rig, rig.iSpine, 0.02 * breath, 0, 0)
	add(rig, rig.iChest, -0.03 * breath, 0, 0)
	rig.oy += 0.012 * rig.scale * breath

	-- look around, or at someone
	rig.nextLook -= dt * e
	if rig.lookTarget then
		-- aim in the creature's own frame (bone axes are not forward = -Z after an FBX import)
		local from = if rig.iHead > 0 then rig.bones[rig.iHead].WorldPosition else rig.root.Position
		local lv = (rig.root.CFrame * rig.frameLocal).Rotation:VectorToObjectSpace((rig.lookTarget :: Vector3) - from)
		local flat = math.sqrt(lv.X * lv.X + lv.Z * lv.Z)
		rig.lookYaw = math.clamp(math.atan2(-lv.X, -lv.Z), -0.9, 0.9)
		rig.lookPitch = math.clamp(math.atan2(lv.Y, math.max(flat, 1e-3)), -0.2, 0.3)
	elseif rig.nextLook <= 0 then
		rig.nextLook = rig.rng:NextNumber(P.LookEvery[1], P.LookEvery[2])
		rig.lookYaw = if rig.rng:NextNumber() < 0.3 then 0 else rig.rng:NextNumber(-0.7, 0.7)
		rig.lookPitch = rig.rng:NextNumber(-0.15, 0.2)
	end
	add(rig, rig.iNeck, rig.lookPitch * 0.4, rig.lookYaw * 0.4, 0)
	add(rig, rig.iHead, rig.lookPitch * 0.6, rig.lookYaw * 0.6, -rig.lookYaw * 0.15)

	-- tail wag (a wave down the tail)
	local nT = #rig.tails
	for k, i in rig.tails do
		local f = k / nT
		add(rig, i, 0.05 * math.sin(c * 0.7 + k), 0.32 * P.TailWag * (0.5 + 0.5 * f) * math.sin(c * P.TailHz * TAU - k * 0.7), 0)
	end

	-- ear twitch
	rig.nextEar -= dt * e
	if rig.nextEar <= 0 then
		rig.nextEar = rig.rng:NextNumber(1.5, 5)
		rig.earTwitch = 1
	end
	rig.earTwitch = math.max(0, rig.earTwitch - dt * 4)
	local tw = math.sin(rig.earTwitch * math.pi) * 0.5
	add(rig, rig.iEarL, tw, 0, 0)
	add(rig, rig.iEarR, tw * 0.4, 0, 0)

	-- habits
	if rig.habit == "" then
		rig.nextHabit -= dt * e
		if rig.nextHabit <= 0 and #P.Habits > 0 then
			rig.habit = P.Habits[rig.rng:NextInteger(1, #P.Habits)]
			rig.habitLen = HABIT_LEN[rig.habit] or 1.5
			rig.habitT = 0
			rig.habitSide = if rig.rng:NextNumber() < 0.5 then -1 else 1
		end
		return
	end
	rig.habitT += dt
	local u = rig.habitT / rig.habitLen
	if u >= 1 then
		rig.habit = ""
		rig.nextHabit = rig.rng:NextNumber(P.HabitEvery[1], P.HabitEvery[2])
		return
	end
	local env = math.sin(u * math.pi)
	env = math.min(1, env * 1.6)
	local h = rig.habit
	local side = rig.habitSide
	if h == "Sniff" then
		add(rig, rig.iNeck, -0.35 * env, 0.15 * side * env, 0)
		add(rig, rig.iHead, -0.4 * env + 0.07 * env * math.sin(c * 26), 0, 0)
	elseif h == "Shake" then
		local w = math.sin(c * 30) * env
		add(rig, rig.iHips, 0, 0, 0.25 * w)
		add(rig, rig.iSpine, 0, 0, 0.3 * w)
		add(rig, rig.iChest, 0, 0, 0.3 * w)
		add(rig, rig.iHead, 0, 0, 0.45 * math.sin(c * 30 + 0.6) * env)
		add(rig, rig.iEarL, 0.6 * w, 0, 0)
		add(rig, rig.iEarR, -0.6 * w, 0, 0)
	elseif h == "Scratch" then
		local leg = if side > 0 then 3 else 4 -- a back leg
		add(rig, rig.legU[leg], 0.9 * env, 0, 0)
		add(rig, rig.legL[leg], (-1.1 + 0.35 * math.sin(c * 32)) * env, 0, 0)
		add(rig, rig.iHips, 0, 0, 0.12 * side * env)
		add(rig, rig.iNeck, 0, 0.35 * side * env, 0)
		add(rig, rig.iHead, 0, 0.25 * side * env, 0.35 * side * env)
	elseif h == "Yawn" then
		add(rig, rig.iJaw, -P.JawOpen * 1.2 * env, 0, 0)
		add(rig, rig.iHead, 0.3 * env, 0, 0)
		add(rig, rig.iNeck, 0.1 * env, 0, 0)
	elseif h == "LookBack" then
		add(rig, rig.iSpine, 0, 0.2 * side * env, 0)
		add(rig, rig.iChest, 0, 0.2 * side * env, 0)
		add(rig, rig.iNeck, 0, 0.6 * side * env, 0)
		add(rig, rig.iHead, 0.1 * env, 0.5 * side * env, 0)
	elseif h == "Huff" then
		add(rig, rig.iChest, 0.12 * env, 0, 0)
		add(rig, rig.iHead, 0.25 * env, 0, 0)
		add(rig, rig.iJaw, -0.15 * env * math.max(0, math.sin(c * 9)), 0, 0)
		rig.oy += 0.04 * rig.scale * env
	elseif h == "Pant" then -- a hot dog: mouth open, tongue out, quick shallow breaths, ears relaxed back
		local q = math.sin(c * 14)
		add(rig, rig.iJaw, -(0.32 + 0.06 * q) * env, 0, 0)
		add(rig, rig.iChest, -0.03 * q * env, 0, 0)
		add(rig, rig.iHead, 0.08 * env, 0, 0)
		add(rig, rig.iEarL, -0.25 * env, 0, 0)
		add(rig, rig.iEarR, -0.25 * env, 0, 0)
	elseif h == "Wash" then
		local w = math.sin(c * 14)
		add(rig, rig.legU[1], (0.55 + 0.2 * w) * env, 0, 0)
		add(rig, rig.legU[2], (0.55 - 0.2 * w) * env, 0, 0)
		add(rig, rig.legL[1], -0.5 * env, 0, 0)
		add(rig, rig.legL[2], -0.5 * env, 0, 0)
		add(rig, rig.iHead, -0.3 * env, 0, 0)
		add(rig, rig.iNeck, -0.2 * env, 0, 0)
	end
end

local function gait(rig: Rig, run: boolean, dt: number)
	local P = rig.params
	local hz = if run then P.RunHz else P.WalkHz
	local stride = if run then P.StrideRun else P.StrideWalk
	if stride and rig.moveSpeed > 0.2 then
		-- one cycle = stride x hips height: the feet keep pace with the ground (kept within a sane range)
		hz = math.clamp(rig.moveSpeed / (stride * rig.scale), hz * 0.45, hz * 1.8)
	end
	rig.gaitPhase = (rig.gaitPhase + dt * hz * TAU) % (TAU * 64)
	local A = P.Stride * (if run then 1.35 else 1)
	local B = (P.Lift or 0.7) * (if run then 1.25 else 1)
	local ph = rig.gaitPhase
	for k = 1, 4 do
		local a = ph + rig.legPhase[k]
		local s = math.sin(a)
		local lift = math.max(0, math.cos(a))
		add(rig, rig.legU[k], s * A, 0, 0)
		add(rig, rig.legL[k], -lift * B, 0, 0)
		add(rig, rig.legF[k], lift * B * 0.5 - s * A * 0.3, 0, 0)
	end
	local bob = if run then 0.06 else 0.025
	rig.oy += -bob * rig.scale * math.cos(2 * ph)
	add(rig, rig.iSpine, (if run then 0.07 * math.sin(2 * ph) else 0), 0, 0.04 * math.sin(ph))
	add(rig, rig.iHips, 0, 0.05 * math.sin(ph), 0)
	add(rig, rig.iChest, 0, -0.05 * math.sin(ph), 0)
	add(rig, rig.iNeck, (if run then -0.12 else 0), 0, 0)
	add(rig, rig.iHead, 0.05 * math.cos(2 * ph), 0, 0)
	if run then
		add(rig, rig.iEarL, 0.5, 0, 0)
		add(rig, rig.iEarR, 0.5, 0, 0)
	end
	for k, i in rig.tails do
		add(rig, i, (if run then -0.15 else 0), 0.22 * P.TailWag * math.sin(ph - k * 0.6), 0)
	end
end

local function tell(rig: Rig, t: number)
	local P = rig.params
	local k = smooth01(t / P.TellTime)
	local tremble = 0.035 * math.sin(t * 46) * k
	local cr = P.Crouch or 1
	rig.oy += -0.14 * cr * rig.scale * k
	for leg = 1, 4 do
		add(rig, rig.legU[leg], 0.35 * cr * k, 0, 0)
		add(rig, rig.legL[leg], -0.7 * cr * k, 0, 0)
		add(rig, rig.legF[leg], 0.35 * cr * k, 0, 0)
	end
	add(rig, rig.iChest, 0, 0, tremble)
	add(rig, rig.iNeck, -0.15 * k, 0, 0)
	add(rig, rig.iHead, -0.2 * k, tremble, 0)
	add(rig, rig.iJaw, -0.15 * k, 0, 0) -- a growl
	add(rig, rig.iEarL, 0.6 * k, 0, 0)
	add(rig, rig.iEarR, 0.6 * k, 0, 0)
	for n, i in rig.tails do
		add(rig, i, (if n == 1 then -0.4 else -0.05) * k, tremble, 0) -- tail up and stiff
	end
end

local function attack(rig: Rig, t: number)
	local P = rig.params
	local u = t / P.AttackTime
	-- anticipation (realism pass): a short gather back on the haunches before the lunge, so every strike is read
	local gather = if u < 0.16 then smooth01(u / 0.16) elseif u < 0.26 then 1 - smooth01((u - 0.16) / 0.1) else 0
	rig.oz += 0.12 * rig.scale * gather
	rig.oy += -0.06 * rig.scale * gather
	add(rig, rig.iHead, 0.15 * gather, 0, 0)
	add(rig, rig.legU[3], 0.3 * gather, 0, 0)
	add(rig, rig.legU[4], 0.3 * gather, 0, 0)
	u = math.max(0, (u - 0.16) / 0.84)
	local lunge = if u < 0.3 then smooth01(u / 0.3) elseif u < 0.5 then 1 else 1 - smooth01((u - 0.5) / 0.5)
	local jaw = if u < 0.25 then smooth01(u / 0.25) elseif u < 0.38 then 1 - smooth01((u - 0.25) / 0.13) else 0
	local snap = math.max(0, 1 - math.abs(u - 0.4) / 0.1)
	rig.oz += -0.35 * rig.scale * lunge -- forward is -Z in the creature frame
	rig.oy += -0.04 * rig.scale * lunge
	add(rig, rig.iSpine, -0.06 * lunge, 0, 0)
	add(rig, rig.iNeck, 0.1 * jaw - 0.15 * snap, 0, 0)
	add(rig, rig.iHead, 0.2 * jaw - 0.3 * snap, 0, 0)
	add(rig, rig.iJaw, -P.JawOpen * jaw, 0, 0)
	add(rig, rig.legU[1], 0.55 * lunge, 0, 0)
	add(rig, rig.legU[2], 0.45 * lunge, 0, 0)
	add(rig, rig.legU[3], -0.4 * lunge, 0, 0)
	add(rig, rig.legU[4], -0.4 * lunge, 0, 0)
	add(rig, rig.iEarL, 0.5 * lunge, 0, 0)
	add(rig, rig.iEarR, 0.5 * lunge, 0, 0)
	for _, i in rig.tails do
		add(rig, i, -0.15 * lunge, 0, 0)
	end
end

local function hit(rig: Rig, t: number)
	local k = math.exp(-t * 6)
	local shake = 0.14 * math.sin(t * 42) * k
	rig.oz += 0.15 * rig.scale * k
	add(rig, rig.iChest, 0.15 * k, 0, shake)
	add(rig, rig.iNeck, 0.2 * k, 0, 0)
	add(rig, rig.iHead, 0.45 * k, shake, 0)
	add(rig, rig.iJaw, -0.2 * k, 0, 0)
	add(rig, rig.iEarL, 0.6 * k, 0, 0)
	add(rig, rig.iEarR, 0.6 * k, 0, 0)
	for _, i in rig.tails do
		add(rig, i, 0.3 * k, 0, 0) -- tail tucks down
	end
end

local function beaten(rig: Rig, t: number)
	local k = smooth01(t / 0.5)
	local bounce = if t > 0.5 then 0.08 * math.sin((t - 0.5) * 18) * math.exp(-(t - 0.5) * 5) else 0
	add(rig, rig.iRoot, 0, 0, 1.45 * k + bounce) -- onto its side
	rig.oy += 0.42 * rig.scale * k
	for leg = 1, 4 do
		add(rig, rig.legU[leg], (0.15 + 0.12 * leg) * k * (if leg % 2 == 0 then -1 else 1), 0, 0)
		add(rig, rig.legL[leg], -0.3 * k, 0, 0)
	end
	add(rig, rig.iNeck, -0.25 * k, 0, 0.2 * k)
	add(rig, rig.iHead, -0.3 * k, 0, 0.2 * k)
	add(rig, rig.iJaw, -0.25 * k, 0, 0)
	add(rig, rig.iEarL, 0.6 * k, 0, 0)
	add(rig, rig.iEarR, 0.6 * k, 0, 0)
	for _, i in rig.tails do
		add(rig, i, 0.2 * k, 0, 0)
	end
end

-- Writes Bone.Transform for this frame. t = seconds since the state began, dt = frame time.
function BoneRig.Pose(rig: Rig, state: string, t: number, dt: number, params: Params?)
	if params then
		rig.params = params
	end
	local speed = C.AnimationSpeed or 1
	rig.clock += dt * speed
	local n = #rig.bones
	local tp, ty, tr = rig.tp, rig.ty, rig.tr
	for i = 1, n do
		tp[i] = 0
		ty[i] = 0
		tr[i] = 0
	end
	rig.ox, rig.oy, rig.oz = 0, 0, 0

	if state == "Walk" then
		gait(rig, false, dt)
	elseif state == "Run" then
		gait(rig, true, dt)
	elseif state == "Tell" then
		tell(rig, t * speed)
	elseif state == "Attack" then
		attack(rig, t * speed)
	elseif state == "Hit" then
		hit(rig, t * speed)
	elseif state == "Beaten" then
		beaten(rig, t * speed)
	else
		idle(rig, dt * speed)
	end
	-- free bones (tentacles, ropes, fins, lures, eye stalks) drift, wilder on the tell and the strike
	local P = rig.params
	if #rig.sway > 0 and state ~= "Beaten" then
		local amp = (P.SwayAmp or 0.12) * (if state == "Attack" then 3 elseif state == "Tell" then 2 else 1)
		local w = rig.clock * (P.SwayHz or 0.6) * TAU
		for k, i in rig.sway do
			add(rig, i, amp * math.sin(w + k * 0.9), amp * 0.6 * math.cos(w * 0.7 + k * 1.3), 0)
		end
	end
	-- a lid / jaw that chatters now and then while calm (Big Lid, the tug's bow, Shellback's mouth)
	if P.Chatter and state == "Idle" then
		local c = math.sin(rig.clock * 0.5 * TAU)
		if c > 0.6 then
			add(rig, rig.iJaw, -P.Chatter * math.abs(math.sin(rig.clock * 14)), 0, 0)
		end
	end
	if state ~= "Idle" and state ~= "Beaten" then
		-- keep breathing under every other state, so nothing ever freezes
		local b = math.sin(rig.clock * rig.params.BreathHz * TAU)
		add(rig, rig.iChest, -0.02 * b, 0, 0)
	end

	-- blinks (Lid_L / Lid_R): quick down-up every few seconds; shut while beaten, half shut on a hit
	if rig.iLidL > 0 or rig.iLidR > 0 then
		local shut = 0
		if state == "Beaten" then
			shut = 1
		elseif state == "Hit" then
			shut = 0.7
		else
			rig.nextBlink -= dt
			if rig.nextBlink <= 0 then
				local be = P.BlinkEvery or { 2, 6 }
				rig.nextBlink = rig.rng:NextNumber(be[1], be[2])
				rig.blinkT = 1
			end
			if rig.blinkT > 0 then
				rig.blinkT = math.max(0, rig.blinkT - dt * speed / 0.16)
				shut = math.sin(rig.blinkT * math.pi)
			end
		end
		add(rig, rig.iLidL, -1.35 * shut, 0, 0)
		add(rig, rig.iLidR, -1.35 * shut, 0, 0)
	end

	local sharp = (C.Sharp :: any)[state] or 12
	local cp, cy, cr = rig.cp, rig.cy, rig.cr
	local bones, rot, rotInv, lag = rig.bones, rig.rot, rig.rotInv, rig.lag
	local a = 1 - math.exp(-sharp * speed * dt)
	rig.cox += (rig.ox - rig.cox) * a
	rig.coy += (rig.oy - rig.coy) * a
	rig.coz += (rig.oz - rig.coz) * a
	for i = 1, n do
		local ai = if i == rig.iLidL or i == rig.iLidR then 1 - math.exp(-60 * speed * dt)
			elseif lag[i] ~= 1 then 1 - math.exp(-sharp * speed * lag[i] * dt) else a
		cp[i] += (tp[i] - cp[i]) * ai
		cy[i] += (ty[i] - cy[i]) * ai
		cr[i] += (tr[i] - cr[i]) * ai
		local limit = rig.limits[i]
		cp[i] = math.clamp(cp[i], -limit.X, limit.X)
		cy[i] = math.clamp(cy[i], -limit.Y, limit.Y)
		cr[i] = math.clamp(cr[i], -limit.Z, limit.Z)
		local e = CFrame.fromEulerAnglesYXZ(cp[i], cy[i], cr[i])
		if i == rig.iRoot then
			e = CFrame.new(rig.cox, rig.coy, rig.coz) * e
		end
		bones[i].Transform = rotInv[i] * e * rot[i]
	end
	if rig.iRoot == 0 and rig.iHips > 0 then
		-- no Root bone: carry the body offset on the hips instead
		local i = rig.iHips
		bones[i].Transform = rotInv[i] * CFrame.new(rig.cox, rig.coy, rig.coz) * CFrame.fromEulerAnglesYXZ(cp[i], cy[i], cr[i]) * rot[i]
	end
end

function BoneRig.SetState(rig: Rig, state: string)
	if rig.state ~= state then
		rig.state = state
		rig.stateT = 0
		if state ~= "Idle" then
			rig.habit = ""
		end
	end
end

-- The creature's ground speed (studs/s) so the gait matches it (Params.StrideWalk / StrideRun).
function BoneRig.SetSpeed(rig: Rig, speed: number)
	rig.moveSpeed = speed
end

-- Watch a point in the world while idle (nil = look around on its own again).
function BoneRig.SetLook(rig: Rig, target: Vector3?)
	rig.lookTarget = target
end

-- Back to the rest pose.
function BoneRig.Reset(rig: Rig)
	for i, b in rig.bones do
		b.Transform = IDENTITY
		rig.cp[i], rig.cy[i], rig.cr[i] = 0, 0, 0
	end
	rig.cox, rig.coy, rig.coz = 0, 0, 0
end

local function step(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local lite = Workspace:GetAttribute("LiteMode") == true
	local range = C.MaxDistance * (if lite then C.LiteRange else 1)
	for k = #tracked, 1, -1 do
		local rig = tracked[k]
		if not rig.root.Parent then
			rig.tracked = false
			table.remove(tracked, k)
			continue
		end
		rig.stateT += dt
		rig.acc += dt
		rig.frame += 1
		if (rig.root.Position - camPos).Magnitude > range then
			rig.acc = 0
			continue
		end
		if lite and rig.frame % 2 == 1 then
			continue
		end
		BoneRig.Pose(rig, rig.state, rig.stateT, math.min(rig.acc, 0.1))
		rig.acc = 0
	end
	if #tracked == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

-- Pose this rig every frame from its State (SetState) in the shared loop.
function BoneRig.Track(rig: Rig)
	if rig.tracked then
		return
	end
	rig.tracked = true
	table.insert(tracked, rig)
	if not conn then
		conn = RunService.RenderStepped:Connect(step)
	end
end

function BoneRig.Untrack(rig: Rig)
	local i = table.find(tracked, rig)
	if i then
		table.remove(tracked, i)
	end
	rig.tracked = false
	if rig.root.Parent then
		BoneRig.Reset(rig)
	end
end

return BoneRig
