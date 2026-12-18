--!strict
-- Jointed creature bodies with real moving joints (brother A 2026-12-12: animals and enemies "stiff ... give bones /
-- bring to life with personalities"; "I don't want static fighting"). Looks only, on each client.
-- Data: Shared.Rigs.CreatureParts (Studio AI meshes in pieces: body, head, legs, tail, claws, jaw, arms; all face -Z).
--   JointRig.Build(key, scale, stretch?): Rig? -- anchored look-only Parts (SpecialMesh FileMesh each) in one Model;
--       stretch (Vector3, default 1,1,1) squashes/lengthens the whole body (the gator: long and low like a log)
--   JointRig.Pose(rig, rootCF, state, t, dt, params): string?
--       writes rig.cframes (one per rig.parts) from joints where each piece meets the body; the caller moves them all
--       with one workspace:BulkMoveTo. rootCF = the creature's middle (its whole Size box), facing -Z.
--       state = "Idle" | "Chase" | "Tell" | "Evolve" | "Beaten" | "Latch"; dogs also "Sniff" | "Flee"; the gator
--       "Idle" (floating like a log) | "Swim" | "Lunge" | "Bonked". Returns a habit's name the frame it starts
--       (the caller may play a sound).
--   JointRig.Follow(rig, rootCF)              -- far away: hold the last pose, only follow the body
--   JointRig.SetEyes(rig, color?, size?)      -- glowing eyes on the head in this colour (nil = hidden); size in studs
--   JointRig.SetEvil(rig, on)                 -- red glowing eyes + a purple-red tint (Deeplings when they attack)
--   JointRig.Kind(key): string?               -- "Quad" | "Crab" | "Biped" | "Fish" | "Saucer"
--   JointRig.Ready(key): boolean?             -- its meshes loaded: true, failed: false, still loading: nil (starts it)
--   JointRig.PieceCF(rig, name): (CFrame?, Vector3?) -- a piece's last placed CFrame and its size now (studs)
-- Bosses (2026-12-12, brother A "enemies as well as bosses and ufo"; BossRigs.client, NightHunter.client): Build's 4th
-- argument `boss` = no sideways crab turn. Extra states: "Taunt" | "Roar" | "Stagger" | "Puff" (Iggy's chin on the
-- raft) | "Circle" (Glowjaw) | "Dip" | "Leave" (the saucer); params.move = the attack being warned / struck.
--   Shellback: claws (one piece) clap (squeezed together) and snap, legs scuttle, eye stalks look at you, mouth chews.
--   Iggy: jaw opens on roars, claw arm snaps, tail swings and whips, hard-hat adjust in a taunt.
--   Glowjaw (Fish): jaw opens on the tell and snaps on the bite, lure bobs / dangles / wiggles, fins paddle.
--   Saucer: rim spins (faster when angry), ring lights chase round it, hatch opens (params.open), wobbles when hit.
-- Every move is procedural and goes through springs (no snapping): breathing, look-around, tail wag, gait (diagonal
-- legs together for four legs, arms swing against legs for two), the tell wind-up, the strike, the hit recoil, the
-- beaten flop, and little habits while calm (scratch, sniff, shake, yawn, sit, claw wave, chest beat, stretch, wave).
-- Tunables: Config.CREATURE_RIGS, Config.BOSS_RIGS (bosses).

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local C = Config.CREATURE_RIGS
local CB = Config.BOSS_RIGS

type Joint = {
	part: BasePart,
	mesh: SpecialMesh?,
	role: string, -- body | head | jaw | leg | arm | claw | crablegs | tail | stalk | lure | fin | rim | hatch | dome
	side: number, -- -1 left, 1 right, 0 middle
	front: boolean, -- a front leg (Quad)
	phase: number, -- gait phase offset
	at: Vector3, -- piece middle from the creature's middle (generation studs)
	size: Vector3, -- piece size (generation studs)
	pivot: Vector3, -- its joint
	index: number,
}

export type Rig = {
	model: Model,
	key: string,
	kind: string,
	scale: number,
	stretch: Vector3, -- extra per-axis size on top of scale (1,1,1 = as generated)
	size: Vector3, -- whole creature, generation studs
	joints: { Joint },
	parts: { BasePart },
	cframes: { CFrame },
	locals: { CFrame },
	ch: { [string]: number }, -- spring channels
	g: { [string]: number }, -- this frame's goals
	f: { [string]: number }, -- this frame's fast layer (added on top, not smoothed)
	rt: { [string]: number }, -- this frame's spring rates (when not the default)
	phase: number,
	habit: string?,
	habitAt: number,
	habitLen: number,
	habitSide: number,
	lastHabit: string?,
	nextHabit: number,
	seed: number,
	walkSide: number, -- which way a crab scuttles
	meshScale: Vector3,
	head: Joint?,
	jaw: Joint?,
	neck: Vector3?,
	eyes: { BasePart }?,
	eyeAt: { Vector3 }?,
	evil: boolean,
	legLen: number,
	heavy: number, -- 1 small .. 3 huge: slower springs, slower gait
	habits: { string },
	happyHabits: { string }?, -- extra habits while happy (a tame dog)
	beatenAt: number?,
	stillAt: number, -- when it last moved (a tame dog sits when you stop)
	eyeIdx: { number }?, -- where the eyes sit in rig.parts
	boss: boolean, -- a boss: never turns sideways to scuttle
	spin: number, -- the saucer rim's angle (radians)
	spinRate: number,
	lights: { BasePart }?, -- the saucer's ring lights (rig.parts from lightIdx)
	lightIdx: number,
	rimJoint: Joint?,
	pair: Joint?, -- Shellback's claws (both in one piece): squeezed together to clap
	pinched: boolean,
	skin: BlenderSkin.Skin?, -- the Blender skinned look on top (BlenderSkin); the pieces are hidden while it is on
	skinTry: number, -- when to look for it next
}

export type Params = {
	speed: number, -- studs/s the body moves
	hitAt: number?, -- when its Health last dropped
	attackAt: number?, -- when it last struck
	stateAt: number?, -- when the state last changed
	happy: boolean?, -- tame: a faster wag, sits when you stop, playful hops
	lookYaw: number?, -- degrees from its nose to you (+ = its left); the head turns to you when calm
	lookPitch: number?, -- degrees vertically toward you (+ = up, - = down)
	move: string?, -- bosses: the attack being warned about / struck (Sweep, Slam, TailSweep, ClawSnap ...)
	open: number?, -- the saucer: hatch 0 (shut) .. 1 (open)
	clip: string?, -- remake-shellback: the Blender clip to play (BlenderSkin.Drive), clipKey restarts it, clipSpeed
	clipKey: string?,
	clipSpeed: number?,
}

local JointRig = {}

local CHANNELS = {
	"by", "bz", "bp", "br", "byaw", "hp", "hy", "hr", "ja", "ty", "tp", "wag", "amp",
	"armL", "armR", "armLo", "armRo", "clawL", "clawR", "clawLo", "clawRo", "legBack", "legSit", "scratch", "flip",
	"clap", "stalkP", "stalkY", "lure", "lureY", "fin", "hatch", "dome",
}

local HABIT_LEN: { [string]: number } = {
	Scratch = 1.6, Sniff = 1.6, Shake = 1.2, Yawn = 1.8, Look = 2.4, Sit = 4,
	Wave = 1.8, ClawWave = 1.8, Bubbles = 1.4, Shuffle = 1.6, Stretch = 2.2, ChestBeat = 2.0,
	Tilt = 1.6, Hop = 1.3, Gape = 2.6,
}

local rad = math.rad
local sin = math.sin
local cos = math.cos
local abs = math.abs
local clamp = math.clamp
local PI = math.pi

local function smooth(p: number): number
	p = clamp(p, 0, 1)
	return p * p * (3 - 2 * p)
end

-- Up, hold, down (a pose held a while).
local function hold(p: number): number
	return smooth(p / 0.2) * smooth((1 - p) / 0.2)
end

-- A fast move out and a slower ease back: 0 -> 1 -> 0 over a = 0..1, peak at `peak`.
local function strike(a: number, peak: number): number
	if a < 0 or a >= 1 then
		return 0
	end
	if a < peak then
		return sin(a / peak * PI / 2)
	end
	return 1 - smooth((a - peak) / (1 - peak))
end

local function roleOf(name: string, kind: string): string
	local n = string.lower(name)
	-- boss roles only for their own kinds (other creatures' pieces keep the old roles)
	if kind == "Crab" and string.find(n, "stalk") then -- Shellback's eye stalks
		return "stalk"
	elseif kind == "Fish" and (n == "lure" or string.find(n, "fin")) then -- Glowjaw
		return if n == "lure" then "lure" else "fin"
	elseif kind == "Saucer" and (n == "rim" or n == "hatch" or n == "dome") then -- the saucer
		return n
	elseif kind == "Crab" and n == "mouth" then -- Shellback's mandibles move like a jaw
		return "jaw"
	elseif kind == "Fish" and n == "head" then -- Glowjaw is all head: the head is its body
		return "body"
	elseif string.find(n, "body") then
		return "body"
	elseif n == "head" then
		return "head"
	elseif n == "jaw" then
		return "jaw"
	elseif string.find(n, "claw") then
		return "claw"
	elseif string.find(n, "arm") then
		return "arm"
	elseif string.find(n, "tail") then
		return "tail"
	elseif string.find(n, "leg") then
		return if kind == "Crab" then "crablegs" else "leg"
	end
	return "body"
end

-- Where a piece meets the body (generation studs, creature space).
local function pivotOf(role: string, kind: string, at: Vector3, s: Vector3, side: number): Vector3
	if role == "leg" then -- hip / shoulder: the top of the leg
		return Vector3.new(at.X, at.Y + s.Y * 0.45, at.Z)
	elseif role == "arm" then -- shoulder: the top of the arm
		return Vector3.new(at.X, at.Y + s.Y * 0.4, at.Z)
	elseif role == "head" then -- neck: the back of the head (low for two legs: the head sits on top)
		if kind == "Biped" then
			return Vector3.new(at.X, at.Y - s.Y * 0.35, at.Z + s.Z * 0.15)
		end
		return Vector3.new(at.X, at.Y - s.Y * 0.2, at.Z + s.Z * 0.4)
	elseif role == "jaw" then -- hinge: the back of the jaw, near its top
		return Vector3.new(at.X, at.Y + s.Y * 0.3, at.Z + s.Z * 0.4)
	elseif role == "tail" then -- root: the front of the tail
		return Vector3.new(at.X, at.Y, at.Z - s.Z * 0.45)
	elseif role == "claw" and side == 0 then -- both claws in one piece (Shellback): the back, low
		return Vector3.new(at.X, at.Y - s.Y * 0.3, at.Z + s.Z * 0.45)
	elseif role == "stalk" then -- the foot of the stalk
		return Vector3.new(at.X, at.Y - s.Y * 0.45, at.Z)
	elseif role == "lure" then -- where the lure grows out of the head: its foot, at the back
		return Vector3.new(at.X, at.Y - s.Y * 0.45, at.Z + s.Z * 0.3)
	elseif role == "fin" then -- the inner edge, high
		return Vector3.new(at.X - side * s.X * 0.45, at.Y + s.Y * 0.3, at.Z)
	elseif role == "rim" then -- spins round the saucer's middle
		return Vector3.new(0, at.Y, 0)
	elseif role == "hatch" then -- hinged on its -X edge, at the top
		return Vector3.new(at.X - s.X * 0.48, at.Y + s.Y * 0.5, at.Z)
	elseif role == "claw" or role == "crablegs" then -- the inner edge
		return Vector3.new(at.X - side * s.X * 0.45, at.Y + (if role == "crablegs" then s.Y * 0.3 else 0), at.Z)
	end
	return at
end

local function habitsFor(key: string, kind: string): { string }
	if key == "Dog" then
		return { "Scratch", "Sniff", "Shake", "Yawn", "Look", "Sit", "Tilt" }
	elseif key == "Gator" then -- basking gators gape (mouth wide open) and look around
		return { "Gape", "Look" }
	elseif kind == "Quad" then
		return { "Scratch", "Sniff", "Shake", "Yawn", "Look" }
	elseif kind == "Crab" then
		return { "ClawWave", "Bubbles", "Shuffle" }
	elseif key == "BruteCoon" then
		return { "Stretch", "Look", "ChestBeat" }
	elseif key == "Iggy" then
		return { "Look", "Stretch" }
	elseif kind == "Fish" then
		return { "Gape" }
	elseif kind == "Saucer" then
		return {}
	end
	return { "Stretch", "Wave", "Look" } -- Deeplings
end

function JointRig.Kind(key: string): string?
	local body = CreatureParts[key]
	return if body then body.Kind else nil
end

function JointRig.Build(key: string, scale: number, stretch: Vector3?, boss: boolean?): Rig?
	local body = CreatureParts[key]
	if not body then
		return nil
	end
	local st = stretch or Vector3.one
	local model = Instance.new("Model")
	model.Name = key .. "Rig"
	local rig: Rig = {
		model = model,
		key = key,
		kind = body.Kind,
		scale = scale,
		stretch = st,
		size = body.Size,
		joints = {},
		parts = {},
		cframes = {},
		locals = {},
		ch = {},
		g = {},
		f = {},
		rt = {},
		phase = 0,
		habit = nil,
		habitAt = 0,
		habitLen = 1,
		habitSide = 1,
		lastHabit = nil,
		nextHabit = os.clock() + math.random() * 3 + 1,
		seed = math.random() * 100,
		walkSide = if math.random() < 0.5 then 1 else -1,
		meshScale = st * scale,
		evil = false,
		legLen = 1,
		heavy = clamp(body.Size.Y * scale / 3, 1, 3),
		habits = habitsFor(key, body.Kind),
		happyHabits = if key == "Dog" then { "Hop", "Tilt", "Sit" } else nil,
		stillAt = 0,
		boss = boss == true,
		spin = 0,
		spinRate = 0,
		lightIdx = 0,
		pinched = false,
		skinTry = 0,
	}
	for _, n in CHANNELS do
		rig.ch[n] = 0
	end
	local skinName0 = BlenderSkin.For(key)
	local skinOnly0 = skinName0 ~= nil and (Config.BLENDER_MODELS :: any)[skinName0].SkinOnly == true
	local legLen = 0
	for _, piece in body.Parts do
		local role = roleOf(piece.Name, body.Kind)
		local side = if piece.At.X < -0.05 then -1 elseif piece.At.X > 0.05 then 1 else 0
		local lname = string.lower(piece.Name)
		if string.find(lname, "left") then
			side = -1
		elseif string.find(lname, "right") then
			side = 1
		end
		local front = string.find(lname, "front") ~= nil
		local p = Instance.new("Part")
		p.Name = piece.Name
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = (not skinOnly0) and role == "body"
		p.Massless = true
		p.Size = piece.Size * st * scale
		p.Transparency = if skinOnly0 then 1 else 0
		local mesh: SpecialMesh? = nil
		if not skinOnly0 then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.FileMesh
			m.MeshId = piece.Mesh
			m.TextureId = piece.Tex
			m.Scale = st * scale -- wanted size / piece Size (the mesh's own size is the piece Size)
			m.Parent = p
			mesh = m
		end
		p.Parent = model
		local phase = 0
		if role == "leg" then
			if body.Kind == "Quad" then -- diagonal pairs move together
				phase = if (front and side < 0) or (not front and side > 0) then 0 else PI
			else
				phase = if side < 0 then 0 else PI
			end
			legLen = math.max(legLen, piece.Size.Y)
		elseif role == "crablegs" then
			phase = if side < 0 then 0 else PI
			legLen = math.max(legLen, piece.Size.Y)
		end
		table.insert(rig.parts, p)
		table.insert(rig.cframes, CFrame.identity)
		table.insert(rig.locals, CFrame.identity)
		local j: Joint = {
			part = p,
			mesh = mesh,
			role = role,
			side = side,
			front = front,
			phase = phase,
			at = piece.At,
			size = piece.Size,
			pivot = pivotOf(role, body.Kind, piece.At, piece.Size, side),
			index = #rig.parts,
		}
		table.insert(rig.joints, j)
		if role == "head" then
			rig.head = j
			rig.neck = j.pivot
		elseif role == "jaw" then
			rig.jaw = j
		elseif role == "rim" then
			rig.rimJoint = j
		elseif role == "claw" and side == 0 then
			rig.pair = j
		end
		if role == "body" then
			model.PrimaryPart = p
		end
	end
	rig.legLen = if legLen > 0 then legLen else body.Size.Y * 0.3
	-- the saucer: a ring of lights round the rim (they ride on it as it spins and blink in a chase)
	if body.Kind == "Saucer" and rig.rimJoint then
		local n = CB.Saucer.Lights
		local d = CB.Saucer.LightSize * scale
		local lights: { BasePart } = {}
		rig.lightIdx = #rig.parts + 1
		for i = 1, n do
			local l = Instance.new("Part")
			l.Name = "Light" .. i
			l.Shape = Enum.PartType.Ball
			l.Material = Enum.Material.Neon
			l.Color = CB.Saucer.Calm
			l.Size = Vector3.new(d, d, d)
			l.Anchored = true
			l.CanCollide, l.CanQuery, l.CanTouch = false, false, false
			l.CastShadow = false
			l.Parent = model
			table.insert(lights, l)
			table.insert(rig.parts, l)
			table.insert(rig.cframes, CFrame.identity)
			table.insert(rig.locals, CFrame.identity)
		end
		rig.lights = lights
	end
	return rig
end

-- Loads a creature's meshes and textures once (a failed load = the caller keeps its old look).
local readyState: { [string]: boolean | string } = {} -- key -> true | false | "loading"
function JointRig.Ready(key: string): boolean?
	local st = readyState[key]
	if st == true then
		return true
	elseif st == false then
		return false
	elseif st ~= nil then
		return nil -- loading
	end
	local body = CreatureParts[key]
	if not body then
		readyState[key] = false
		return false
	end
	-- A Blender skin that covers the whole look (def.SkinOnly, e.g. Shellback) needs zero legacy piece meshes:
	-- skip PreloadAsync completely so legacy Model/AssetPackage IDs never trigger ContentId type-mismatch errors.
	local skinName = BlenderSkin.For(key)
	if skinName ~= nil and (Config.BLENDER_MODELS :: any)[skinName].SkinOnly == true then
		readyState[key] = true
		return true
	end
	readyState[key] = "loading"
	task.spawn(function()
		local ids: { string } = {}
		for _, piece in body.Parts do
			table.insert(ids, piece.Mesh)
			table.insert(ids, piece.Tex)
		end
		local ok = true
		local done = pcall(function()
			ContentProvider:PreloadAsync(ids, function(_id: string, status: Enum.AssetFetchStatus)
				if status ~= Enum.AssetFetchStatus.Success then
					ok = false
				end
			end)
		end)
		readyState[key] = done and ok
	end)
	return nil
end

function JointRig.PieceCF(rig: Rig, name: string): (CFrame?, Vector3?)
	for _, j in rig.joints do
		if j.part.Name == name then
			return rig.cframes[j.index], j.size * rig.meshScale
		end
	end
	return nil, nil
end

-- Two glowing eyes on the head (made the first time). Where on the head: Config.CREATURE_RIGS.EyeSpots (fractions of
-- the head piece's size; the gator's sit on top, a log with eyes).
local function makeEyes(rig: Rig): { BasePart }?
	if rig.eyes then
		return rig.eyes
	end
	local head = rig.head
	if not head then
		return nil
	end
	local hs = head.size
	local spots = C.EyeSpots :: { [string]: Vector3 }
	local spot = spots[rig.key] or spots.Default
	local eyes: { BasePart } = {}
	local eyeAt: { Vector3 } = {}
	for _, sx in { -1, 1 } do
		local e = Instance.new("Part")
		e.Name = "Eye"
		e.Shape = Enum.PartType.Ball
		e.Material = Enum.Material.Neon
		e.Color = C.EyeColor
		e.Transparency = 1
		e.Anchored = true
		e.CanCollide, e.CanQuery, e.CanTouch = false, false, false
		e.CastShadow = false
		local d = math.max(0.12, hs.X * 0.11) * rig.scale
		e.Size = Vector3.new(d, d, d)
		e.LocalTransparencyModifier = if rig.skin then 1 else 0 -- the skinned look has its own eyes
		e.Parent = rig.model
		table.insert(eyes, e)
		table.insert(eyeAt, head.at + Vector3.new(sx * hs.X * spot.X, hs.Y * spot.Y, hs.Z * spot.Z))
		table.insert(rig.parts, e)
		rig.eyeIdx = rig.eyeIdx or {}
		table.insert(rig.eyeIdx :: { number }, #rig.parts)
		table.insert(rig.cframes, rig.cframes[head.index])
		table.insert(rig.locals, rig.locals[head.index])
	end
	rig.eyes = eyes
	rig.eyeAt = eyeAt
	return eyes
end

-- Eyes glowing in this colour (nil = hidden). size = the eye's width in studs (nil = sized to the head).
function JointRig.SetEyes(rig: Rig, color: Color3?, size: number?)
	if not color then
		if rig.eyes then
			for _, e in rig.eyes do
				e.Transparency = 1
			end
		end
		return
	end
	local eyes = makeEyes(rig)
	if not eyes then
		return
	end
	for _, e in eyes do
		e.Transparency = 0
		e.Color = color
		if size and abs(e.Size.X - size) > 1e-3 then
			e.Size = Vector3.new(size, size, size)
		end
	end
end

-- Red glowing eyes on the head and a purple-red tint (Deeplings when they attack).
function JointRig.SetEvil(rig: Rig, on: boolean)
	if rig.evil == on then
		return
	end
	rig.evil = on
	if rig.skin then
		BlenderSkin.SetAngry(rig.skin, on)
	end
	JointRig.SetEyes(rig, if on then C.EyeColor else nil)
	local tint = if on then C.EvilTint else Vector3.one
	for _, j in rig.joints do
		if j.mesh then
			j.mesh.VertexColor = tint
		end
	end
end

local function pickHabit(rig: Rig, t: number, happy: boolean): string
	local list = rig.habits
	local hl = rig.happyHabits
	if happy and hl and math.random() < 0.6 then
		list = hl
	end
	local h = list[math.random(1, #list)]
	if h == rig.lastHabit and #list > 1 then
		h = list[(table.find(list, h) :: number) % #list + 1]
	end
	rig.lastHabit = h
	rig.habit = h
	rig.habitAt = t
	rig.habitLen = (HABIT_LEN[h] or 1.5) / (C.PoseResponse or 1)
	rig.habitSide = if math.random() < 0.5 then -1 else 1
	return h
end

-- The goals (smoothed) and the fast layer for this frame, by Kind.
local function quad(rig: Rig, state: string, t: number, p: Params, ak: number, hk: number, tk: number, habit: string?, hp: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local ts = t * (C.PoseResponse or 1) + rig.seed
	local isDog = rig.key == "Dog"
	local gator = rig.jaw ~= nil
	local alert = state == "Chase" or state == "Latch" or state == "Flee"
	local happy = p.happy == true
	local moveFrac = clamp(p.speed / (8 * math.sqrt(rig.heavy)), 0, 1)
	-- breathing and the slow look-around
	f.by += sin(ts * 2.2) * 0.012
	f.br += sin(ts * 0.9) * 1.5
	g.amp = moveFrac * 32
	f.by += abs(sin(rig.phase)) * 0.035 * moveFrac
	f.hp += sin(rig.phase * 2) * 5 * moveFrac
	g.bp = -3 * moveFrac
	if state == "Idle" then
		local look = p.lookYaw
		if look and abs(look) < 120 then -- you are close: it watches you (and tilts its head now and then)
			g.hy = clamp(look, -55, 55)
			g.hr = -clamp(look * 0.12, -8, 8)
			g.hp = (if p.lookPitch then clamp(p.lookPitch, -20, 26) else 6) + sin(ts * 0.4) * 3
		else
			g.hy = sin(ts * 0.55) * 22 + sin(ts * 1.3) * 8
			g.hp = sin(ts * 0.4) * 5
		end
	elseif state == "Sniff" then -- it smells your fish: nose up at you, sniffing, the whole back end wagging
		local look = p.lookYaw
		g.hy = if look then clamp(look, -55, 55) else 0
		g.hp = if p.lookPitch then clamp(p.lookPitch + 8, -10, 28) else 14
		f.hp += sin(t * 18) * 3
		f.hr += sin(ts * 1.1) * 6 -- (the server already sways the whole body side to side while it sniffs)
	elseif alert then
		if p.lookYaw then
			g.hy = clamp(p.lookYaw, -45, 45)
			g.hr = -clamp(p.lookYaw * 0.15, -10, 10)
		end
		g.hp = if p.lookPitch then clamp(p.lookPitch - 4, -22, 22) else -6 -- head down, eyes on you
		g.tp = 20
	end
	-- the tail: a happy wag, a slow gator sweep, stiff when it is about to strike
	g.wag = if isDog then 38 elseif gator then 18 else 16
	if alert then
		g.wag *= 1.4
	end
	local wagHz = if isDog then 16 elseif gator then 2.4 else 7
	if isDog and (happy or state == "Sniff") then -- a tame dog (or one smelling a treat) wags fast and big
		g.wag = 50
		g.tp = 25
		wagHz = 22
	end
	if state == "Flee" then -- tail tucked, head low, running for the water
		g.wag = 4
		g.tp = -40
		g.hp = -14
	end
	-- a tame dog sits when you stop (and stands up as soon as you go)
	if p.speed > 0.8 or state ~= "Idle" then
		rig.stillAt = t
	elseif happy and t - rig.stillAt > C.SitAfter and habit ~= "Hop" then
		local e = smooth((t - rig.stillAt - C.SitAfter) / 0.4)
		g.bp = 20 * e
		g.by = -0.12 * e
		g.legBack = 55 * e
		g.hp = 12 * e
	end
	if state == "Tell" then
		g.wag = 3
		g.tp = 30
		-- the wind-up: crouch back, head low, tail stiff, trembling (a dog crouches really low: the growl)
		g.by = if isDog then -0.2 else -0.12
		g.bz = 0.14
		g.bp = if isDog then -9 else -4
		g.hp = if gator then 14 elseif isDog then -32 else -26
		g.ja = if gator then 42 else 0
		g.legBack = 12
		f.br += sin(t * 42) * (1.5 + 3 * tk)
		f.hr += sin(t * 37) * 3 * tk
	end
	f.ty += sin(ts * wagHz) * rig.ch.wag
	-- the strike: a lunge with a head snap (a gator's jaw snaps shut)
	if ak > 0 then
		f.bz -= 0.35 * ak
		f.bp -= 8 * ak
		f.hp -= 20 * ak
		f.legBack -= 25 * ak
		rt.ja = 30
		rt.hp = 22
	end
	-- hit: jerk back and squash with multi-axis secondary wobble
	if hk > 0 then
		f.bz += 0.25 * hk
		f.by -= 0.06 * hk
		f.bp += 12 * hk
		f.br += sin(t * 28) * 6 * hk
		f.hp += 18 * hk
		f.hr += sin(t * 32) * 10 * hk
		f.legSit += 18 * hk
	end
	if state == "Evolve" then
		f.br += sin(t * 35) * 6
		g.hp = 22
	end
	if state == "Beaten" then -- flops over, legs paddling, then shrinks away
		g.flip = 95
		g.hp = -10
		g.hr = 25
		g.wag = 0
		f.legSit += sin(t * 9) * 25
	end
	if habit then
		local e = hold(hp)
		if habit == "Scratch" then -- a back leg scratches, head tilted into it
			g.scratch = 40 * e
			f.scratch += sin(t * 30) * 18 * e
			g.br = -8 * e
			g.hr = 16 * e
			g.hy = 25 * e
		elseif habit == "Sniff" then -- nose to the ground, little steps of the head
			g.hp = -32 * e
			f.hp += sin(t * 16) * 4 * e
			g.hy = sin(hp * PI * 3) * 14 * e
		elseif habit == "Shake" then -- shakes off the water
			local fade = e * (1 - hp)
			f.br += sin(t * 28) * 22 * fade
			f.hr += sin(t * 28 + 1) * 30 * fade
			f.ty += sin(t * 28 + 2) * 30 * fade
		elseif habit == "Yawn" then
			g.hp = 30 * e
			g.ja = 38 * e
			g.hr = 10 * e
		elseif habit == "Look" then
			g.hy = sin(hp * PI * 2) * 45
		elseif habit == "Sit" then
			g.bp = 20 * e
			g.by = -0.12 * e
			g.legBack = 55 * e
			g.hp = 12 * e
			g.wag = 45
		elseif habit == "Tilt" then -- the head tilt: "huh?"
			g.hr = 24 * e * rig.habitSide
			g.hp = 8 * e
			g.wag = 30
		elseif habit == "Hop" then -- a play bow (front down, tail up and wagging), then a happy hop
			if hp < 0.5 then
				local b = smooth(hp / 0.15)
				g.bp = -14 * b
				g.by = -0.1 * b
				g.legBack = -30 * b
				g.hp = 10 * b
			else
				local u = (hp - 0.5) / 0.35
				if u < 1 then
					f.by += 0.32 * sin(u * PI)
					f.bp += 10 * sin(u * PI)
					g.legSit = -18
				end
			end
			g.tp = 30
			g.wag = 55
		end
	end
end

-- The alligator (Config.GATOR_LOOK states; the server already moves the whole body: bob, wiggle, rear-up, roll and
-- dip). Here: legs tucked along the body in the water, a slow tail sway while it floats like a log, big tail sweeps when
-- it swims, the jaw wide open then snapping shut in the lunge, legs flailing and the jaw hanging open when bonked.
local function gatorPose(rig: Rig, state: string, t: number, p: Params, hk: number, habit: string?, hp: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local speed = C.PoseResponse or 1
	local ts = t * speed + rig.seed
	local a = (t - (p.stateAt or t)) * speed -- accelerated pose time since the state began
	g.legSit = -55 -- legs tucked back: it swims with the tail
	g.amp = 0
	if state == "Swim" then
		local w = ts * PI * 2 / Config.GATOR_LOOK.SwimWiggleSeconds
		f.ty += sin(w) * 38
		f.hy -= sin(w) * 6 -- the head stays on target while the tail pushes
		if p.lookYaw then
			g.hy = clamp(p.lookYaw, -40, 40)
		end
		f.legSit += sin(w) * 8
		g.hp = 4
	elseif state == "Lunge" then
		local L = Config.GATOR_LOOK.LungeSeconds
		local x = a / L
		if x < C.GatorSnapAt then -- jaw wide, head up, front legs reaching out of the water
			g.ja = 62 * smooth(x / 0.3)
			rt.ja = 24
			g.hp = 16
			g.legSit = 30
		else -- SNAP
			g.ja = 0
			rt.ja = 55
			g.hp = 4
			g.legSit = 10
		end
		g.tp = -15 -- the tail pushes down to rear up
		f.ty += sin(ts * 14) * 20 * (1 - smooth(x))
	elseif state == "Bonked" then -- dazed: rolls, legs paddle, jaw hangs open, tail limp
		g.ja = 22
		g.legSit = 0
		f.legSit += sin(t * 11) * 35
		f.hr += sin(t * 6) * 14
		f.hp += 22 * strike(a / 0.45, 0.15)
		f.ty += sin(t * 3) * 10
	else -- floating like a log: only eyes and back showing, a slow lazy tail sway
		f.ty += sin(ts * PI * 2 / C.GatorFloatSeconds) * 12
		if p.lookYaw and not habit then
			g.hy = clamp(p.lookYaw, -40, 40)
		else
			f.hy += sin(ts * 0.3) * 6
		end
		f.ja += (sin(ts * 0.7) * 0.5 + 0.5) * 3 -- the mouth never quite shut
		if habit then
			local e = hold(hp)
			if habit == "Gape" then -- basking with the mouth wide open
				g.ja = 48 * e
				g.hp = 8 * e
			elseif habit == "Look" then
				g.hy = sin(hp * PI * 2) * 28
			end
		end
	end
	if hk > 0 then -- hit: head jerks back, jaw snaps open
		f.hp += 16 * hk
		f.ja += 25 * hk
		f.bz += 0.1 * hk
	end
end

local function crab(rig: Rig, state: string, t: number, p: Params, ak: number, hk: number, tk: number, habit: string?, hp: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local ts = t * (C.PoseResponse or 1) + rig.seed
	local alert = state == "Chase" or state == "Latch"
	local moveFrac = clamp(p.speed / (6 * math.sqrt(rig.heavy)), 0, 1)
	f.by += sin(ts * 2.6) * 0.01
	-- sideways scuttle: turns its side to the way it walks, legs ticking fast
	g.amp = moveFrac * 24
	if moveFrac > 0.15 and state ~= "Tell" and ak <= 0 and not rig.boss then
		g.byaw = 70 * rig.walkSide * smooth((moveFrac - 0.15) / 0.3)
	elseif (state == "Idle" or alert) and p.lookYaw and abs(p.lookYaw) < 120 and not rig.boss then
		g.byaw = clamp(p.lookYaw * 0.45, -28, 28)
	end
	f.br += sin(rig.phase * 2) * 3 * moveFrac
	f.by += abs(sin(rig.phase * 2)) * 0.025 * moveFrac
	g.clawL, g.clawR = 6, 6
	f.clawL += sin(ts * 0.8) * 3
	f.clawR += sin(ts * 0.8 + 1) * 3
	if alert then -- claws up and clacking
		g.clawL, g.clawR = 26, 26
		g.clawLo, g.clawRo = 10, 10
		f.clawL += sin(t * 14) * 7
		f.clawR += sin(t * 14 + PI) * 7
	end
	if state == "Tell" then -- both claws up wide and shaking
		g.clawL, g.clawR = 58, 58
		g.clawLo, g.clawRo = 34, 34
		g.by = 0.05
		g.bp = 8
		f.clawL += sin(t * 38) * 6 * tk
		f.clawR += sin(t * 38 + 1) * 6 * tk
		f.br += sin(t * 30) * 2 * tk
	end
	if ak > 0 then -- the slam: claws come down hard in front
		f.clawL -= 75 * ak
		f.clawR -= 75 * ak
		f.clawLo -= 25 * ak
		f.clawRo -= 25 * ak
		f.bz -= 0.25 * ak
		f.bp -= 10 * ak
		rt.clawL, rt.clawR, rt.byaw = 25, 25, 20
	end
	if hk > 0 then -- the shell flinches, claws pulled in and legs rattle
		f.by -= 0.1 * hk
		f.bz += 0.15 * hk
		f.clawL += 14 * hk
		f.clawR += 14 * hk
		f.clawLo -= 20 * hk
		f.clawRo -= 20 * hk
		f.legSit += 16 * hk
		f.br += sin(t * 40) * 5 * hk
	end
	if state == "Evolve" then
		f.br += sin(t * 35) * 6
		g.clawL, g.clawR = 40, 40
	end
	if state == "Beaten" then -- flips on its back, legs wiggling
		g.flip = 180
		g.byaw = 0
		f.legSit += sin(t * 18) * 25
		f.clawL += sin(t * 6) * 20
		f.clawR += sin(t * 6 + 2) * 20
	end
	if habit then
		local e = hold(hp)
		if habit == "ClawWave" then -- one claw up, waving
			if rig.habitSide < 0 then
				g.clawL = 50 * e
				g.clawLo = 20 * e
				f.clawLo += sin(t * 12) * 15 * e
			else
				g.clawR = 50 * e
				g.clawRo = 20 * e
				f.clawRo += sin(t * 12) * 15 * e
			end
		elseif habit == "Bubbles" then -- quick little bobs, blowing bubbles
			f.by += sin(t * 10) * 0.03 * e
			f.bp += sin(t * 10) * 4 * e
		elseif habit == "Shuffle" then -- eye shuffle: a little side tilt
			g.br = sin(hp * PI * 2) * 10 * e
			g.byaw = sin(hp * PI * 2) * 8 * e
		end
	end
end

local function biped(rig: Rig, state: string, t: number, p: Params, ak: number, hk: number, tk: number, habit: string?, hp: number, a: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local ts = t * (C.PoseResponse or 1) + rig.seed
	local brute = rig.key == "BruteCoon" or rig.key == "DeepBrute"
	local custom = rig.key == "Iggy" -- his tell and strike come from his own layer (iggy below)
	local alert = state == "Chase" or state == "Latch"
	local moveFrac = clamp(p.speed / (8 * math.sqrt(rig.heavy)), 0, 1)
	-- idle sway and breathing
	f.by += sin(ts * 2.2) * 0.01
	f.br += sin(ts * 0.9) * 3
	f.armL += sin(ts * 0.9) * 4
	f.armR -= sin(ts * 0.9) * 4
	g.armLo, g.armRo = 8, 8
	if state == "Idle" then
		local look = p.lookYaw
		if look and abs(look) < 120 then
			g.hy = clamp(look, -50, 50)
			g.hr = -clamp(look * 0.14, -10, 10)
			if p.lookPitch then
				g.hp = clamp(p.lookPitch, -20, 25)
			end
		else
			g.hy = sin(ts * 0.45) * 15
		end
	elseif (alert or state == "Tell") and p.lookYaw then
		g.hy = clamp(p.lookYaw, -45, 45)
		if p.lookPitch then
			g.hp = clamp(p.lookPitch, -20, 22)
		end
	end
	-- walk: legs, arms against legs, a waddle
	g.amp = moveFrac * (if brute then 24 else 30)
	f.armL -= sin(rig.phase) * rig.ch.amp * 0.8
	f.armR -= sin(rig.phase + PI) * rig.ch.amp * 0.8
	f.by += abs(sin(rig.phase)) * (if brute then 0.04 else 0.03) * moveFrac
	f.br += sin(rig.phase) * (if brute then 5 else 3) * moveFrac
	f.byaw += sin(rig.phase) * 4 * moveFrac
	if alert then
		g.bp = -6
		g.armL, g.armR = 20, 20
		g.armLo, g.armRo = 18, 18
	end
	if state == "Latch" then -- hangs on and chomps
		g.armL, g.armR = 80, 80
		g.armLo, g.armRo = -15, -15
	end
	if state == "Tell" and not custom then
		if brute then -- both arms up over its head, leaning back within shoulder joint limit
			g.armL, g.armR = 122, 122
			g.armLo, g.armRo = 12, 12
			g.bp = 14
			g.bz = 0.08
		else -- crouch for the hop, arms back
			g.armL, g.armR = -55, -55
			g.armLo, g.armRo = 30, 30
			g.by = -0.08
			g.bp = 10
			g.legSit = 25
		end
		f.br += sin(t * 36) * (1 + 3 * tk)
	end
	if a >= 0 and a < 1 and not custom then -- the strike window
		if brute then -- double overhead smash
			g.armL, g.armR = 55, 55
			g.armLo, g.armRo = 0, 0
			g.bp = -16
			f.by -= 0.05 * ak
			f.bz -= 0.15 * ak
			rt.armL, rt.armR, rt.bp, rt.armLo, rt.armRo = 26, 26, 20, 20, 20
		else -- hop and swipe
			f.by += 0.25 * sin(clamp(a, 0, 1) * PI)
			f.bz -= 0.3 * ak
			g.armR = 100
			g.armRo = -30
			g.armL = 30
			g.legSit = 0
			rt.armR, rt.armRo, rt.legSit = 28, 28, 20
		end
	end
	if hk > 0 then -- stagger with loose multi-axis arm & head recoil
		f.bz += 0.2 * hk
		f.bp += 12 * hk
		f.br += sin(t * 25) * 8 * hk
		f.armL -= 18 * hk
		f.armR -= 18 * hk
		f.armLo += 30 * hk
		f.armRo += 30 * hk
		f.hp += 12 * hk
		f.hr += sin(t * 26) * 12 * hk
	end
	if state == "Evolve" then
		f.br += sin(t * 35) * 5
		g.armL, g.armR = 120, 120
		g.hp = 20
	end
	if state == "Beaten" then -- sits down, dizzy
		g.by = -0.55 * rig.legLen / rig.size.Y
		g.legSit = 80
		g.bp = -5
		g.armL, g.armR = 10, 10
		g.armLo, g.armRo = 40, 40
		g.amp = 0
		f.hr += sin(t * 5) * 15
		f.hp += cos(t * 5) * 10
	end
	if habit then
		local e = hold(hp)
		if habit == "Stretch" then -- arms way up, leaning back within anatomical shoulder range
			g.armL, g.armR = 122 * e, 122 * e
			g.armLo, g.armRo = 15 * e, 15 * e
			g.bp = 10 * e
			g.hp = 15 * e
		elseif habit == "Look" then
			g.hy = sin(hp * PI * 2) * 50
		elseif habit == "ChestBeat" then -- fists on the chest, one then the other
			g.armL, g.armR = 70 * e, 70 * e
			g.armLo, g.armRo = -28 * e, -28 * e
			f.armL += sin(t * 16) * 25 * e
			f.armR += sin(t * 16 + PI) * 25 * e
			g.bp = 6 * e
			g.hp = 12 * e
		elseif habit == "Wave" then -- one arm raised comfortably at the shoulder, waving hello
			g.armR = 112 * e
			g.armRo = 32 * e
			f.armR += sin(t * 14) * 16 * e
			g.hr = 12 * e
			g.hy = -20 * e
		end
	end
end

-- Boss layers (2026-12-12, BossRigs.client / NightHunter.client). The Shellback and Iggy layers run after the crab /
-- biped poses and override their goals. s = seconds since the state began; a = strike timer (0..1 = the strike).

-- Shellback, The Scoreboard crab: eye stalks on you, mandibles chewing, claws clapping and snapping.
local function shellback(rig: Rig, state: string, t: number, p: Params, a: number, tk: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local ts = t * (C.PoseResponse or 1) + rig.seed
	local s = (t - (p.stateAt or t)) * (C.PoseResponse or 1)
	local look = p.lookYaw
	g.stalkY = if look then clamp(look, -50, 50) else sin(ts * 0.5) * 25
	if p.lookPitch then
		g.stalkP = clamp(p.lookPitch, -24, 24)
	end
	f.stalkP += sin(ts * 1.7) * 5
	f.stalkY += sin(ts * 2.3) * 4
	f.ja += (sin(ts * 3.1) * 0.5 + 0.5) * 10
	local mv = p.move
	if state == "Tell" then
		if mv == "Sweep" then -- the eye beam: stalks stare hard at you, claws tucked low
			g.stalkP = -25
			g.clawR = -5
			f.stalkY += sin(t * 40) * 2 * tk
		elseif mv == "Halftime" then -- calls its mimics: claws clack over its head, mouth wide
			g.clawR = 70
			f.clap += abs(sin(t * 9))
			g.ja = 35
		elseif mv == "Wave" then -- rears up high before it slams the sea
			g.clawR = 85
			g.bp = 12
			g.by = 0.06
			f.clap += abs(sin(t * 6)) * tk
		else -- Slam: claws up, snapping
			f.clap += abs(sin(t * 7)) * tk
		end
	end
	if a >= 0 and a < 1 then
		if mv == "Sweep" then -- the stare: stalks thrust forward
			g.stalkP = -40
			rt.stalkP = 25
		else -- the claws snap shut as they come down
			f.clap += strike(a, 0.15)
		end
	end
	if state == "Taunt" then -- clap, clap, clap and a little side-to-side dance
		g.clawR = 40
		f.clap += abs(sin(s * PI * 3))
		f.byaw += sin(s * 6) * 6
		g.ja = 20
	elseif state == "Roar" then
		g.clawR = 75
		g.ja = 45
		g.bp = 10
		g.stalkP = 25
		f.br += sin(t * 30) * 3
		f.clap += abs(sin(t * 12)) * 0.6
	elseif state == "Stagger" then -- dizzy: claws drop, eye stalks loop round, legs twitch
		g.clawR = -25
		g.br = 12
		g.ja = 25
		f.stalkY += sin(t * 6) * 40
		f.stalkP += cos(t * 6) * 20
		f.legSit += sin(t * 14) * 15
	end
end

-- Iggy Rex: tail sways and whips, the crab claw (left arm) snaps, jaw opens wide on a roar, hard-hat adjust.
local function iggy(rig: Rig, state: string, t: number, p: Params, a: number, ak: number, tk: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local ts = t * (C.PoseResponse or 1) + rig.seed
	local s = (t - (p.stateAt or t)) * (C.PoseResponse or 1)
	local look = p.lookYaw
	f.ty += sin(ts * 1.4) * 14
	g.tp = 5
	if look and state ~= "Taunt" then
		g.hy = clamp(look * 0.6, -35, 35)
		if p.lookPitch then
			g.hp = clamp(p.lookPitch, -18, 22)
		end
	end
	f.ja += (sin(ts * 0.8) * 0.5 + 0.5) * 4
	local mv = p.move
	if state == "Tell" then
		if mv == "TailSweep" then -- crouches and twists, tail cocked to the side
			g.ty = 55
			g.by = -0.05
			g.bp = 8
			g.byaw = -12
			g.armL, g.armR = -20, -20
		elseif mv == "ClawSnap" then -- the claw drawn back, trembling
			g.armL = -50
			g.armLo = 35
			f.armL += sin(t * 30) * 4 * tk
			g.byaw = 10
		elseif mv == "TongueGrab" then -- head back, mouth opening
			g.hp = 22
			g.ja = 18
			f.ja += sin(t * 18) * 5
		elseif mv == "TowerShake" then -- arms up, knees bent: the stomp
			g.armL, g.armR = 130, 130
			g.by = -0.05
			g.legSit = 25
		end
		f.br += sin(t * 36) * 2 * tk
	end
	if a >= 0 and a < 1 then
		if mv == "TailSweep" then -- the whip
			g.ty = -60
			rt.ty = 18
			f.byaw += 15 * ak
		elseif mv == "ClawSnap" then -- SNAP
			g.armL = 95
			g.armLo = 5
			rt.armL, rt.armLo = 30, 30
			f.bz -= 0.12 * ak
		elseif mv == "TongueGrab" then
			g.ja = 50
			rt.ja = 30
			f.hp -= 15 * ak
		elseif mv == "TowerShake" then
			f.by -= 0.08 * ak
			g.armL, g.armR = 40, 40
			rt.armL, rt.armR = 25, 25
		end
	end
	if state == "Puff" then -- chin on the raft, throat out: tired, mouth open
		g.hp = -15
		g.ja = 25
		g.armL, g.armR = 30, 30
		g.armLo, g.armRo = 25, 25
		f.ty *= 0.3
	elseif state == "Roar" then
		g.ja = 55
		g.hp = 28
		g.armL, g.armR = 70, 70
		g.armLo, g.armRo = 50, 50
		f.br += sin(t * 30) * 3
		f.ty += sin(t * 20) * 20
	elseif state == "Taunt" then -- fixes his hard hat with his hand, nods, tail wagging
		g.armR = 160
		g.armRo = -25
		f.armR += sin(s * 10) * 8
		g.hr = 12
		g.hp = 8
		f.hp += sin(s * 5) * 6
		f.ty += sin(t * 8) * 25
		g.ja = 12
	elseif state == "Stagger" then
		g.ja = 30
		f.hr += sin(t * 5) * 15
		f.hp += cos(t * 5) * 10
		g.armL, g.armR = -10, -10
		g.armLo, g.armRo = 40, 40
		f.ty += sin(t * 3) * 10
	end
end

-- Glowjaw (all head): fins paddle, the lure bobs; the tell opens the jaw and dangles the lure; the bite snaps shut.
local function fish(rig: Rig, state: string, t: number, p: Params, a: number, ak: number, hk: number, tk: number, habit: string?, hp: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local ts = t * (C.PoseResponse or 1) + rig.seed
	local moveFrac = clamp(p.speed / 12, 0, 1)
	g.fin = 6
	f.fin += sin(ts * (4 + 6 * moveFrac)) * (14 + 16 * moveFrac)
	f.lure += sin(ts * 3) * 8
	f.lureY += sin(ts * 1.7) * 6
	g.ja = 8
	f.ja += (sin(ts * 1.3) * 0.5 + 0.5) * 4
	if state == "Tell" then
		g.ja = 42
		f.ja += sin(t * 20) * 5 * tk
		g.lure = -30 -- dangles forward, at you
		f.lure += sin(t * 24) * 6
		f.lureY += sin(t * 17) * 8
		g.fin = 30
		f.fin += sin(t * 30) * 8
	elseif state == "Circle" then -- teasing: the lure swings side to side
		f.lureY += sin(t * 9) * 28
		g.ja = 14
	elseif state == "Roar" then
		g.ja = 60
		g.fin = 45
		f.fin += sin(t * 26) * 14
		f.lure += sin(t * 22) * 20
	elseif state == "Stagger" then
		g.ja = 30
		g.fin = -20
		g.lure = 25
		f.fin += sin(t * 9) * 20
		f.lureY += sin(t * 5) * 35
	end
	if a >= 0 and a < 1 then -- the bite: SNAP
		g.ja = 0
		rt.ja = 45
		f.lure -= 20 * ak
	end
	if hk > 0 then
		f.ja += 20 * hk
		f.fin -= 25 * hk
	end
	if habit == "Gape" then
		g.ja = 35 * hold(hp)
	end
end

-- The saucer: rim spins (faster when it warns or roars), ring lights chase, hatch opens, wobble on a hit.
local function saucer(rig: Rig, state: string, t: number, dt: number, p: Params, hk: number, tk: number)
	local g, f, rt = rig.g, rig.f, rig.rt
	local S = CB.Saucer
	local ts = t + rig.seed
	local red = state == "Tell" or state == "Dip" or state == "Roar"
	local rate = S.Spin.Idle
	if state == "Roar" then
		rate = S.Spin.Roar
	elseif red then
		rate = S.Spin.Tell
	elseif state == "Stagger" or state == "Leave" then
		rate = S.Spin.Slow
	end
	rig.spinRate += (rate - rig.spinRate) * (1 - math.exp(-3 * dt))
	rig.spin = (rig.spin + rig.spinRate * dt) % (PI * 2)
	g.hatch = (p.open or 0) * S.HatchOpen
	rt.hatch = 6
	f.dome += sin(ts * 2.1) * 0.01
	if hk > 0 then -- wobbles like a struck plate
		f.bp += sin(t * 30) * 8 * hk
		f.br += cos(t * 26) * 10 * hk
		f.by -= 0.04 * hk
	end
	if state == "Tell" then
		f.br += sin(t * 38) * 3 * tk
		f.bp += sin(t * 33) * 2 * tk
	elseif state == "Stagger" then
		g.br = 14
		f.bp += sin(t * 7) * 6
	end
	local lights = rig.lights
	if lights then
		local n = #lights
		local hz = if state == "Roar" then S.ChaseHz * 2.5 elseif red then S.ChaseHz * 1.6 else S.ChaseHz
		local lead = (t * hz) % n
		local on: Color3 = if red then S.Angry else S.Calm
		for i, l in lights do
			local k: number
			if state == "Stagger" then -- flickering, broken
				k = if sin(t * 23 + i * 1.7) > 0.5 then 1 else 0
			elseif state == "Roar" then -- all strobing together
				k = if sin(t * 18) > 0 then 1 else 0.15
			else -- one bright light runs round, a fading tail behind it
				k = math.max(0, 1 - ((lead - (i - 1)) % n) / S.Tail)
			end
			local c = (S.Dim :: Color3):Lerp(on, k)
			if l.Color ~= c then
				l.Color = c
			end
		end
	end
end

local function place(rig: Rig, rootCF: CFrame)
	for i, l in rig.locals do
		rig.cframes[i] = rootCF * l
	end
end

function JointRig.Follow(rig: Rig, rootCF: CFrame)
	place(rig, rootCF)
end

function JointRig.Pose(rig: Rig, rootCF: CFrame, state: string, t: number, dt: number, params: Params): string?
	local realDt = math.min(dt, 0.1)
	local poseResponse = C.PoseResponse or 1
	dt = math.min(realDt * poseResponse, 0.1)
	local g, f, rt, ch = rig.g, rig.f, rig.rt, rig.ch
	for _, n in CHANNELS do
		g[n] = 0
		f[n] = 0
	end
	table.clear(rt)
	-- the habit (only while calm and standing still)
	local started: string? = nil
	if state ~= "Idle" or params.speed > 1.5 then
		rig.habit = nil
		rig.nextHabit = math.max(rig.nextHabit, t + 1.5)
	elseif rig.habit and t - rig.habitAt > rig.habitLen then
		rig.habit = nil
		rig.nextHabit = t + C.HabitEvery[1] + math.random() * (C.HabitEvery[2] - C.HabitEvery[1])
	elseif not rig.habit and #rig.habits > 0 and t >= rig.nextHabit and params.speed < 1 then
		started = pickHabit(rig, t, params.happy == true)
	end
	local habit = rig.habit
	local hp = if habit then (t - rig.habitAt) / rig.habitLen else 0
	-- timers
	local heavyT = (0.45 + 0.1 * (rig.heavy - 1)) / poseResponse
	local a = (t - (params.attackAt or -100)) / heavyT
	local ak = strike(a, 0.22)
	local h = (t - (params.hitAt or -100)) / (0.4 / poseResponse)
	local hk = strike(h, 0.15)
	local tk = if state == "Tell" then smooth((t - (params.stateAt or t)) / (0.5 / poseResponse)) else 0
	-- gait: the step rate follows the ground speed and the leg length
	local stride = rig.legLen * rig.scale * (if rig.kind == "Crab" then 0.5 else 1.4)
	rig.phase = (rig.phase + realDt * params.speed / math.max(stride, 0.25) * PI) % (PI * 2)
	if rig.key == "Gator" then
		gatorPose(rig, state, t, params, hk, habit, hp)
	elseif rig.kind == "Quad" then
		quad(rig, state, t, params, ak, hk, tk, habit, hp)
	elseif rig.kind == "Crab" then
		crab(rig, state, t, params, ak, hk, tk, habit, hp)
		if rig.key == "Shellback" then
			shellback(rig, state, t, params, a, tk)
		end
	elseif rig.kind == "Fish" then
		fish(rig, state, t, params, a, ak, hk, tk, habit, hp)
	elseif rig.kind == "Saucer" then
		saucer(rig, state, t, realDt, params, hk, tk)
	else
		biped(rig, state, t, params, ak, hk, tk, habit, hp, a)
		if rig.key == "Iggy" then
			iggy(rig, state, t, params, a, ak, tk)
		end
	end
	-- springs: bigger creatures move a bit slower
	local base = 11 / math.sqrt(rig.heavy)
	local v: { [string]: number } = f -- reuse: f becomes the final value
	for _, n in CHANNELS do
		local r = (rt[n] or base) * poseResponse
		local c = ch[n]
		c += (g[n] - c) * (1 - math.exp(-r * dt))
		ch[n] = c
		local value = c + f[n]
		local limit = C.AngleLimits[n]
		v[n] = if limit then clamp(value, -limit, limit) else value
	end
	-- squash on a hit, shrink when beaten (the server takes it away 1.4 s later)
	local squash = 1 - 0.18 * hk
	if state == "Evolve" then
		squash *= 1 + 0.06 * sin(t * 12)
	end
	local shrink = 1
	if state == "Beaten" and rig.kind ~= "Saucer" then
		rig.beatenAt = rig.beatenAt or t
		shrink = 1 - 0.6 * smooth((t - (rig.beatenAt :: number)) / 1.4)
	else
		rig.beatenAt = nil
	end
	local wide = shrink * (1 + (1 - squash) * 0.5)
	local sc = Vector3.new(wide, squash * shrink, wide) * rig.stretch * rig.scale
	if (sc - rig.meshScale).Magnitude > 0.004 * rig.scale then
		rig.meshScale = sc
		for _, j in rig.joints do
			if j.mesh then
				j.mesh.Scale = sc
			end
		end
		rig.pinched = false
	end
	-- Shellback's claws (one piece) clap: squeezed together across
	local pair = rig.pair
	if pair and pair.mesh and (abs(v.clap) > 0.002 or rig.pinched) then
		local k = clamp(v.clap, 0, 1)
		pair.mesh.Scale = rig.meshScale * Vector3.new(1 - CB.ClapSqueeze * k, 1, 1)
		rig.pinched = k > 0.002
	end
	local H = rig.size.Y * sc.Y
	local W = rig.size.X * sc.X
	local L = rig.size.Z * sc.Z
	-- the body
	local fl = rad(v.flip)
	local flipCF = if abs(fl) > 1e-3
		then CFrame.new(0, H / 2 * (abs(cos(fl)) - 1) + W / 2 * abs(sin(fl)), 0) * CFrame.Angles(0, 0, fl * rig.walkSide)
		else CFrame.identity
	local bodyCF = CFrame.new(0, v.by * H, v.bz * L) * flipCF * CFrame.Angles(rad(v.bp), rad(v.byaw), rad(v.br))
	local neckCF = bodyCF
	local neck = rig.neck
	if neck then
		local np = neck * sc
		local hPitch = clamp(v.hp, -55, 55)
		local hYaw = clamp(v.hy, -58, 58)
		local hRoll = clamp(v.hr, -38, 38)
		neckCF = bodyCF * CFrame.new(np) * CFrame.Angles(rad(hPitch), rad(hYaw), rad(hRoll)) * CFrame.new(-np)
	end
	local legSit, amp, phase = v.legSit, v.amp, rig.phase
	local jawAngle = clamp(v.ja, 0, C.AngleLimits.ja or 65)
	local armMax = C.AngleLimits.armL or 125
	local armOutMax = C.AngleLimits.armLo or 75
	local legMax = C.AngleLimits.legSit or 85
	local crabLegMax = C.AngleLimits.crabLeg or 72
	local clawMax = C.AngleLimits.clawL or 80
	local clawOutMax = C.AngleLimits.clawLo or 65
	for _, j in rig.joints do
		local role = j.role
		local at = j.at * sc
		local cf: CFrame
		if role == "body" then
			cf = bodyCF * CFrame.new(at)
		elseif role == "head" then
			cf = neckCF * CFrame.new(at)
		elseif role == "jaw" then
			local jp = j.pivot * sc
			cf = neckCF * CFrame.new(jp) * CFrame.Angles(-rad(jawAngle), 0, 0) * CFrame.new(at - jp)
		elseif role == "dome" then
			cf = bodyCF * CFrame.new(0, v.dome * H, 0) * CFrame.new(at)
		else
			local pv = j.pivot * sc
			local rot: CFrame
			if role == "leg" then
				local ang = sin(phase + j.phase) * amp + legSit
				if rig.kind == "Quad" and not j.front then
					ang += v.legBack
					if j.side < 0 then
						ang += v.scratch
					end
				elseif rig.kind == "Quad" and j.front then
					ang -= v.legBack * 0.3
				end
				-- Strict summed hip/knee limit so overlapping walk + sit + recoil never over-bends a leg
				ang = clamp(ang, -legMax, legMax)
				local ry = clamp(j.side * v.br * 0.25, -24, 24)
				local rz = clamp(j.side * (abs(v.br) * 0.2 + hk * 12), -26, 26)
				rot = CFrame.Angles(rad(ang), rad(ry), rad(rz))
			elseif role == "crablegs" then
				local tick = clamp(sin(phase * 2 + j.phase) * amp + legSit, -crabLegMax, crabLegMax)
				local ry = clamp(sin(phase + j.phase) * amp * 0.4, -28, 28)
				rot = CFrame.Angles(0, rad(ry), rad(j.side * tick))
			elseif role == "arm" then
				local rawPitch = if j.side < 0 then v.armL else v.armR
				local rawOut = if j.side < 0 then v.armLo else v.armRo
				local pitch = clamp(rawPitch, -armMax, armMax)
				local out = clamp(rawOut, -armOutMax, armOutMax)
				local yawTwist = clamp(-j.side * clamp(pitch * 0.12, -14, 14) + sin(phase + j.phase) * amp * 0.15, -24, 24)
				rot = CFrame.Angles(rad(pitch), rad(yawTwist), rad(j.side * out))
			elseif role == "claw" then
				local pitch = clamp(if j.side < 0 then v.clawL else v.clawR, -clawMax, clawMax)
				local spread = clamp(if j.side < 0 then v.clawLo else v.clawRo, -clawOutMax, clawOutMax)
				rot = CFrame.Angles(rad(pitch), rad(-j.side * spread), rad(j.side * spread * 0.22))
			elseif role == "tail" then
				local tp = clamp(v.tp, -(C.AngleLimits.tp or 55), C.AngleLimits.tp or 55)
				local ty = clamp(v.ty, -(C.AngleLimits.ty or 75), C.AngleLimits.ty or 75)
				rot = CFrame.Angles(-rad(tp), rad(ty), rad(clamp(ty * 0.25, -22, 22)))
			elseif role == "stalk" then -- both look the same way, a little splayed
				local sp = clamp(v.stalkP, -(C.AngleLimits.stalkP or 55), C.AngleLimits.stalkP or 55)
				local sy = clamp(v.stalkY, -(C.AngleLimits.stalkY or 60), C.AngleLimits.stalkY or 60)
				rot = CFrame.Angles(rad(sp), rad(sy), rad(-j.side * 6))
			elseif role == "lure" then
				rot = CFrame.Angles(rad(clamp(v.lure, -65, 65)), rad(clamp(v.lureY, -60, 60)), 0)
			elseif role == "fin" then -- + = up and out on both sides
				rot = CFrame.Angles(0, 0, rad(j.side * clamp(v.fin, -55, 55)))
			elseif role == "rim" then
				rot = CFrame.Angles(0, rig.spin, 0)
			elseif role == "hatch" then -- swings down on its hinge
				rot = CFrame.Angles(0, 0, -rad(clamp(v.hatch, 0, 100)))
			else
				rot = CFrame.identity
			end
			cf = bodyCF * CFrame.new(pv) * rot * CFrame.new(at - pv)
		end
		rig.locals[j.index] = cf
	end
	local rim, lights = rig.rimJoint, rig.lights
	if rim and lights then -- the ring lights ride round on the spinning rim, on its outer edge
		local rimCF = rig.locals[rim.index]
		local n = #lights
		local r = rim.size.X * sc.X * 0.49
		for i = 1, n do
			rig.locals[rig.lightIdx + i - 1] = rimCF * CFrame.Angles(0, (i - 1) * PI * 2 / n, 0) * CFrame.new(0, 0, -r)
		end
	end
	local eyes, eyeAt, eyeIdx = rig.eyes, rig.eyeAt, rig.eyeIdx
	if eyes and eyeAt and eyeIdx then
		for i, _ in eyes do
			rig.locals[eyeIdx[i]] = neckCF * CFrame.new(eyeAt[i] * sc)
		end
	end
	place(rig, rootCF)
	-- the Blender skinned look (Config.BLENDER_MODELS): put on once it has loaded, then posed from this state
	local skin = rig.skin
	if skin then
		BlenderSkin.Drive(skin, state, t, params, rootCF)
	elseif t >= rig.skinTry then
		rig.skinTry = t + 2
		local name = BlenderSkin.For(rig.key)
		local body = rig.model.PrimaryPart
		local bi = if name and body then table.find(rig.parts, body) else nil
		if name and body and bi then
			local made = BlenderSkin.Attach(name, body, rig.cframes[bi], rootCF, rig.size * rig.stretch * rig.scale, rig.key)
			if made then
				rig.skin = made
				local keep = (Config.BLENDER_MODELS :: any)[name].KeepOld and rig.lights
				for _, p in rig.parts do
					if not (keep and table.find(keep, p)) then
						p.LocalTransparencyModifier = 1
					end
				end
				if rig.evil then
					BlenderSkin.SetAngry(made, true)
				end
			end
		end
	end
	return started
end

return JointRig
