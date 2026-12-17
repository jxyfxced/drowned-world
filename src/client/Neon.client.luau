--!strict
-- Neon, the giant jellyfish, on this screen (NeonService decides everything; this only draws and asks).
--   * Its look (remake-neon): the rigged Blender moon jelly (Config.NEON.Look = BLENDER_MODELS key; art/blender/scripts/
--     real/neon.py + ranim.py jelly clips) welded to an anchor moved over the server's Body, its clips picked from the
--     server's State / Mood / Attack (drift, the zap reach, the ring squeeze, the gaping pull, angry flutter, curled up
--     when stunned, a flinch on every hit, calm again when beaten), the bell squeezing on the sign's beat on top (the
--     Rim bones), its colour tinted by Mood (yellow while a zap is coming). Until that model has loaded (or if it never
--     does), the old look:
--   * The jointed jelly (CreatureParts.Neon: bell, 4 arms, frills), look-only Parts with SpecialMesh, posed every
--     frame on the server's invisible Body with one workspace:BulkMoveTo: it bobs, its bell squeezes on every blink of
--     the mall sign (the same beat, from the server clock), its arms sway, flare out and curl up when it is hurt.
--   * Mood colour: calm cyan, angry red, hurt purple, stunned pink (model attribute Mood).
--   * Tells: arms light up yellow before a zap (the server draws the yellow line), a yellow ring at your height before
--     the pulse ring spreads out, bubbles rushing in before the pull, a fast flutter before the babies drop.
--   * The pull: while it sucks, your own body drifts toward its mouth (swim or kick away). Only your character.
--   * The sign flickers on the same beat; pulling the switch blasts it white (and a white screen flash near it).
--   * The ⚡ switch cue (EdgeWarn guide) while the switch is ready; HIT arrows on the pink top: BossHitArrow.client.
--   * Baby jellies: small bell + arm looks on the server's invisible baby parts, a pop when they go.
--   * Hits: V, a click (weapon out) or the phone / controller Hit (HudBus "Swing") hit the open pink top, or else the
--     nearest baby jelly in reach. The server checks range, timing and cooldown.
-- One Heartbeat loop. Far away (LOOK_RANGE) nothing is drawn; LiteMode poses the jelly every other frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims")) :: any
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local C = Config.NEON
if not C or not C.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Neon") :: RemoteEvent
local folder = workspace:WaitForChild("NeonBoss")
local babyFolder = workspace:WaitForChild("NeonBabies")
local rafts = workspace:WaitForChild("Rafts")

local LOOK_RANGE = 320 -- studs from the camera: closer than this the jelly is drawn
type CPiece = { Name: string, Mesh: string, Tex: string, Size: Vector3, At: Vector3 }
local BODY = (CreatureParts :: any).Neon :: { Kind: string, Size: Vector3, Parts: { CPiece } }
local SEGMENTS = 20 -- ring pieces
local YELLOW = Color3.fromRGB(255, 230, 60)
local MOODS: { [string]: { glow: Color3, tint: Vector3 } } = {
	Calm = { glow = Color3.fromRGB(90, 235, 255), tint = Vector3.new(0.85, 1, 1) },
	Angry = { glow = Color3.fromRGB(255, 70, 60), tint = Vector3.new(1, 0.6, 0.55) },
	Hurt = { glow = Color3.fromRGB(180, 90, 255), tint = Vector3.new(0.8, 0.6, 1) },
	Stunned = { glow = Color3.fromRGB(255, 120, 200), tint = Vector3.new(1, 0.8, 0.95) },
}

local look = Instance.new("Folder")
look.Name = "NeonLooks"
look.Parent = workspace

-- The beat the sign blinks on and the jelly pulses on: the same for everyone (server clock).
-- env = 1 on the blink, fading out; off = the sign stutters dark for a moment on some beats.
local BEAT = 1.6
local function beat(t: number): (number, boolean)
	local b = math.floor(t / BEAT)
	local f = (t - b * BEAT) / BEAT
	local h = ((b * 9301 + 49297) % 233280) / 233280
	return math.exp(-f * 5), h < 0.25 and f > 0.15 and f < 0.32
end

local function lookPart(parent: Instance, name: string, size: Vector3, color: Color3?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = color or Color3.new(1, 1, 1)
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function meshPart(parent: Instance, piece: CPiece, scale: number, transparency: number): (Part, SpecialMesh)
	local p = lookPart(parent, piece.Name, piece.Size * scale)
	p.Transparency = transparency
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = piece.Mesh
	mesh.TextureId = piece.Tex
	mesh.Scale = Vector3.one * scale -- wanted size / piece Size (the mesh's own size is the piece Size)
	mesh.Parent = p
	return p, mesh
end

-- Looks ------------------------------------------------------------------------------------------------------------

type Piece = {
	part: Part,
	mesh: SpecialMesh,
	piece: CPiece,
	kind: string, -- "bell" | "frills" | "arm"
	top: Vector3, -- (arms) where it hangs from, generation studs from the middle
	hang: number, -- (arms) generation studs from that point down to its middle
	axis: Vector3, -- (arms) turning about this flares it out
	front: boolean, -- (arms) a front arm (lights up for the zap)
	phase: number,
}

type Sign = { tubes: { BasePart }, labels: { TextLabel }, guis: { SurfaceGui }, light: PointLight?, box: BasePart? }

type Look = {
	model: Model,
	holder: Model,
	pieces: { Piece },
	glow: Part,
	light: PointLight,
	suckZone: Part,
	suckFx: ParticleEmitter,
	ring: { Part },
	cf: CFrame?,
	glowColor: Color3,
	tint: Vector3,
	curl: number,
	yellow: number,
	fade: number,
	flutter: number,
	sign: Sign,
	lastFlash: number,
	flashUntil: number,
	lastStage: number,
	lastAttack: string?,
	anchor: BasePart, -- the Blender skin rides on this (moved over the Body each frame)
	skin: BlenderSkin.Skin?,
	skinTry: number,
	skinOffset: Vector3, -- the skin's Root bone (rim-plane centre) from its box middle, studs at game size
	rims: { { bone: Bone, radial: Vector3, base: CFrame?, applied: CFrame? } }, -- the bell margin bones (beat squeeze)
	surfaces: { SurfaceAppearance },
	clipWant: string?,
	clipEnded: boolean,
	lastHealth: number,
	hitAt: number,
	lastState: string?,
	roarUntil: number,
	lastPos: Vector3?,
	speed: number,
}

local looks: { [Model]: Look } = {}

local function signOf(model: Model): Sign
	local s: Sign = { tubes = {}, labels = {}, guis = {}, light = nil, box = nil }
	local lair = model:FindFirstChild("Lair")
	if not lair then
		return s
	end
	for _, d in lair:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Tube" then
			table.insert(s.tubes, d)
		elseif d:IsA("SurfaceGui") then
			table.insert(s.guis, d)
			local label = d:FindFirstChildOfClass("TextLabel")
			if label then
				table.insert(s.labels, label)
			end
		elseif d:IsA("PointLight") and d.Name == "SignLight" then
			s.light = d
		end
	end
	local box = lair:FindFirstChild("SwitchBox")
	s.box = if box and box:IsA("BasePart") then box else nil
	return s
end

local function buildLook(model: Model): Look
	local scale = (model:GetAttribute("Scale") :: number?) or C.Scale
	local holder = Instance.new("Model")
	holder.Name = model.Name
	local pieces: { Piece } = {}
	for i, piece in BODY.Parts do
		local isArm = string.find(piece.Name, "tentacle", 1, true) ~= nil
		local kind = if isArm then "arm" elseif piece.Name == "frills" then "frills" else "bell"
		local part, mesh = meshPart(holder, piece, scale, if kind == "bell" then 0.18 else 0.1)
		local top = piece.At + Vector3.new(0, piece.Size.Y * 0.45, 0)
		local side = Vector3.new(piece.At.X, 0, piece.At.Z)
		side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
		table.insert(pieces, {
			part = part,
			mesh = mesh,
			piece = piece,
			kind = kind,
			top = top,
			hang = piece.Size.Y * 0.45,
			axis = side:Cross(Vector3.yAxis),
			front = piece.At.Z < 0,
			phase = i * 1.3,
		})
	end
	local bell = BODY.Parts[1]
	local glow = lookPart(holder, "Glow", bell.Size * scale * 0.7, MOODS.Calm.glow, Enum.Material.Neon)
	glow.Shape = Enum.PartType.Ball
	glow.Transparency = 0.45
	local light = Instance.new("PointLight")
	light.Color = MOODS.Calm.glow
	light.Range = 48
	light.Brightness = 2.6
	light.Shadows = false
	light.Parent = glow
	-- bubbles rushing in from all round while it sucks the water in
	local suckZone = lookPart(holder, "SuckZone", Vector3.one * 34)
	suckZone.Shape = Enum.PartType.Ball
	suckZone.Transparency = 1
	local fx = Instance.new("ParticleEmitter")
	fx.Texture = "rbxasset://textures/particles/smoke_main.dds"
	fx.Color = ColorSequence.new(Color3.fromRGB(220, 250, 255))
	fx.Size = NumberSequence.new(0.7, 0.2)
	fx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0.8) })
	fx.Lifetime = NumberRange.new(1.1, 1.4)
	fx.Speed = NumberRange.new(13, 16)
	fx.Shape = Enum.ParticleEmitterShape.Sphere
	fx.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	fx.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	fx.LightEmission = 0.4
	fx.Rate = 0
	fx.Parent = suckZone
	local ring = {}
	for _ = 1, SEGMENTS do
		local seg = lookPart(holder, "Ring", Vector3.new(1, 1, 1), YELLOW, Enum.Material.Neon)
		seg.Transparency = 1
		table.insert(ring, seg)
	end
	local anchor = lookPart(holder, "SkinAnchor", Vector3.one)
	anchor.Transparency = 1
	holder.Parent = look
	return {
		model = model,
		holder = holder,
		pieces = pieces,
		glow = glow,
		light = light,
		suckZone = suckZone,
		suckFx = fx,
		ring = ring,
		cf = nil,
		glowColor = MOODS.Calm.glow,
		tint = MOODS.Calm.tint,
		curl = 0,
		yellow = 0,
		fade = if model:GetAttribute("State") == "Won" then 1 else 0,
		flutter = 0,
		sign = signOf(model),
		lastFlash = (model:GetAttribute("Flash") :: number?) or 0,
		flashUntil = 0,
		lastStage = (model:GetAttribute("Stage") :: number?) or 1,
		lastAttack = nil,
		anchor = anchor,
		skin = nil,
		skinTry = 0,
		skinOffset = Vector3.zero,
		rims = {},
		surfaces = {},
		clipWant = nil,
		clipEnded = false,
		lastHealth = (model:GetAttribute("Health") :: number?) or 0,
		hitAt = -10,
		lastState = model:GetAttribute("State") :: string?,
		roarUntil = 0,
		lastPos = nil,
		speed = 0,
	}
end

-- The Blender jelly (Config.NEON.Look in BLENDER_MODELS): tried once a second until BlenderModels has loaded it. It is
-- built at its game size for Scale = Config.NEON.Scale; its Root bone (the rim-plane centre) goes on the Body middle.
local function trySkin(l: Look, now: number)
	if l.skin or now < l.skinTry or not C.Look then
		return
	end
	l.skinTry = now + 1
	local folder2 = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = folder2 and folder2:FindFirstChild(C.Look)
	if not (t and t:IsA("Model")) then
		return
	end
	local mid, size = t:GetBoundingBox()
	local rootBone = t:FindFirstChild("Root", true)
	if size.Y <= 0 or not (rootBone and rootBone:IsA("Bone")) then
		return
	end
	local k = ((l.model:GetAttribute("Scale") :: number?) or C.Scale) / C.Scale
	local cf = l.anchor.CFrame
	local skin = BlenderSkin.Attach(C.Look, l.anchor, cf, cf, size * k, nil)
	if not skin then
		return
	end
	l.skinOffset = (rootBone.WorldPosition - mid.Position) * k -- the template faces -Z, world-aligned like the anchor
	if skin.clips then
		for _, n in { "Weak", "Suck" } do
			local tr = skin.clips[n]
			if tr then
				tr.Looped = true
			end
		end
	end
	-- the bell margin bones, with their outward direction in the template's space (for the beat squeeze)
	for i = 0, 7 do
		local bt = t:FindFirstChild("Rim_" .. i, true)
		local b = skin.model:FindFirstChild("Rim_" .. i, true)
		if bt and bt:IsA("Bone") and b and b:IsA("Bone") then
			local d = bt.WorldPosition - rootBone.WorldPosition
			local flat = Vector3.new(d.X, 0, d.Z)
			if flat.Magnitude > 0.1 then
				table.insert(l.rims, { bone = b, radial = flat.Unit, base = nil, applied = nil })
			end
		end
	end
	for _, p in skin.parts do
		local sa = p:FindFirstChildWhichIsA("SurfaceAppearance")
		if sa then
			table.insert(l.surfaces, sa)
		end
	end
	l.skin = skin
	for _, piece in l.pieces do
		piece.part.Transparency = 1
	end
	l.glow.Transparency = 1
	l.clipWant = nil
end

-- Server state -> the skin's clip (ranim.py jelly clips); the clip timings line up with the server's tells.
local function skinClip(l: Look, state: string?, mood: string, attack: string?, serverT: number, now: number)
	local skin = l.skin
	local clips = skin and skin.clips
	if not (skin and clips) then
		return
	end
	local want, speed = "Idle", 1
	if state == "Won" then
		want = "Death"
	elseif now - l.hitAt < 0.45 then
		want = "Hit"
	elseif mood == "Stunned" or mood == "Hurt" then
		want = "Weak"
	elseif state == "Sleep" then
		want, speed = "Idle", 0.5
	elseif now < l.roarUntil then
		want = "Roar"
	elseif attack == "Zap" then
		want, speed = "Attack", 0.7 / math.max(C.ZapTell, 0.5) -- the lash lands as the zap fires
	elseif attack == "Ring" then
		want, speed = "Sweep", 0.54 / math.max(C.RingTell, 0.5) -- the big squeeze as the ring starts
	elseif attack == "Suck" then
		want = if serverT < ((l.model:GetAttribute("SuckAt") :: number?) or 0) then "Roar" else "Suck"
	elseif attack == "Babies" then
		want = "Phase"
	elseif l.speed > 3 then
		want = "Walk"
	end
	if want ~= l.clipWant then
		l.clipWant = want
		l.clipEnded = false
		BlenderSkin.Play(skin, want, true)
		local tr = clips[want]
		if tr then
			tr:AdjustSpeed(speed)
		end
	elseif not l.clipEnded and want ~= "Death" then
		-- a one-shot that ended while the server is still in that move: drift on (never the frozen bind pose)
		local tr = clips[want]
		if tr and not tr.Looped and tr.Length > 0 and not tr.IsPlaying then
			l.clipEnded = true
			BlenderSkin.Play(skin, "Idle", true)
		end
	end
end

-- The sign's beat on the bell (after the Animator has posed this frame): each margin bone turns in round the axis
-- (outward x down), so the rim squeezes in on every blink. If no clip wrote the bone this frame, the last clip pose
-- is kept as the base (the squeeze never piles up).
local function skinBeat(l: Look, squeeze: number)
	local cf = l.anchor.CFrame
	for _, r in l.rims do
		local b = r.bone
		local cur = b.Transform
		local base = if r.applied and cur == r.applied then (r.base or cur) else cur
		r.base = base
		local axisW = cf:VectorToWorldSpace(r.radial:Cross(Vector3.new(0, -1, 0)))
		local axis = b.WorldCFrame.Rotation:VectorToObjectSpace(axisW)
		local applied = base * CFrame.fromAxisAngle(axis, squeeze)
		r.applied = applied
		b.Transform = applied
	end
end

local function dropLook(model: Model)
	local l = looks[model]
	if l then
		l.holder:Destroy()
		looks[model] = nil
	end
end

-- Baby jellies ----------------------------------------------------------------------------------------------------

type BabyLook = { bell: Part, bellMesh: SpecialMesh, arm: Part, pos: Vector3, phase: number }
local babies: { [BasePart]: BabyLook } = {}
local BABY_SCALE = 0.42

local function buildBaby(p: BasePart): BabyLook
	local bell, bellMesh = meshPart(look, BODY.Parts[1], BABY_SCALE, 0.15)
	bellMesh.VertexColor = Vector3.new(1, 0.75, 0.95)
	local arm = meshPart(look, BODY.Parts[3], BABY_SCALE, 0.1)
	local glow = Instance.new("PointLight")
	glow.Color = C.Pink
	glow.Range = 8
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Parent = bell
	return { bell = bell, bellMesh = bellMesh, arm = arm, pos = p.Position, phase = math.random() * 6 }
end

local function pop(at: Vector3)
	local puff = lookPart(look, "Pop", Vector3.one * 2, C.Pink, Enum.Material.Neon)
	puff.Shape = Enum.PartType.Ball
	puff.Transparency = 0.3
	puff.CFrame = CFrame.new(at)
	TweenService:Create(puff, TweenInfo.new(0.35), { Size = Vector3.one * 6, Transparency = 1 }):Play()
	task.delay(0.4, function()
		puff:Destroy()
	end)
	Audio.Play("Plop", at, 1.4)
end

-- Screen bits -------------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "NeonBoss"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local white = Instance.new("Frame")
white.Name = "Flash"
white.Size = UDim2.fromScale(1, 1)
white.BackgroundColor3 = Color3.fromRGB(255, 240, 250)
white.BackgroundTransparency = 1
white.BorderSizePixel = 0
white.Parent = gui

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP + 110)
toast.Size = UDim2.fromOffset(520, 44)
toast.BackgroundTransparency = 1
toast.TextColor3 = Color3.fromRGB(255, 200, 240)
toast.TextStrokeTransparency = 0.2
toast.Font = Enum.Font.LuckiestGuy
toast.TextSize = 30
toast.Visible = false
toast.Parent = gui

local function show(text: string, seconds: number)
	toast.Text = text
	toast.Visible = true
	task.delay(seconds, function()
		if toast.Text == text then
			toast.Visible = false
		end
	end)
end

local function crewRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return raft and raft.Name
end

local function myNeon(): Model?
	local name = crewRaftName()
	local m = name and folder:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

local function myRoot(): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Cues for my own Neon's attacks (edge of the screen, an icon and a sound; no words).
local CUES: { [string]: { icon: string, sound: string } } = {
	Zap = { icon = "⚡", sound = "Bolt" },
	Ring = { icon = "⭕", sound = "Swoosh" },
	Suck = { icon = "🌀", sound = "Whoosh" },
	Babies = { icon = "🎐", sound = "Squeak" }, -- (🪼 is too new for many phones' emoji fonts)
}

local function attackCue(model: Model, kind: string)
	local cue = CUES[kind]
	if not cue then
		return
	end
	local body = model.PrimaryPart
	EdgeWarn.Show("NeonAttack", {
		icon = cue.icon,
		color = if kind == "Babies" then C.Pink else YELLOW,
		at = function(): Vector3?
			return if body and body.Parent then body.Position else nil
		end,
		sound = cue.sound,
		seconds = 1.6,
	})
end

local switchShown = false
local function switchCue(model: Model?, on: boolean)
	if on == switchShown then
		return
	end
	switchShown = on
	if not on or not model then
		EdgeWarn.Hide("NeonSwitch")
		return
	end
	local lair = model:FindFirstChild("Lair")
	local box = lair and lair:FindFirstChild("SwitchBox")
	EdgeWarn.Show("NeonSwitch", {
		icon = "⚡",
		color = YELLOW,
		guide = true,
		near = 6,
		at = function(): Vector3?
			return if box and box:IsA("BasePart") and box.Parent then box.Position else nil
		end,
	})
end

-- Posing ------------------------------------------------------------------------------------------------------------

local function lerpV(a: Vector3, b: Vector3, k: number): Vector3
	return a + (b - a) * k
end

local function poseSign(l: Look, env: number, off: boolean, now: number)
	local s = l.sign
	local flash = now < l.flashUntil
	local k = if flash then 1 elseif off then 0 else 0.35 + env * 0.65
	local tube = if flash then Color3.new(1, 1, 1) else Color3.fromRGB(40, 70, 90):Lerp(Color3.fromRGB(110, 235, 255), k)
	for _, t in s.tubes do
		t.Color = tube
	end
	for _, g in s.guis do
		g.Brightness = if flash then 8 else 0.6 + k * 2.4
	end
	for _, label in s.labels do
		label.TextTransparency = if off and not flash then 0.75 else 0
	end
	if s.light then
		s.light.Brightness = if flash then 10 else k * 2.5
		s.light.Range = if flash then 70 else 34
		s.light.Color = if flash then Color3.new(1, 1, 1) else Color3.fromRGB(255, 120, 200)
	end
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}
local poseRing: (l: Look, model: Model, attack: string?, serverT: number, now: number) -> ()

local function poseJelly(l: Look, dt: number, env: number, off: boolean, serverT: number, now: number)
	local model = l.model
	local bp = model.PrimaryPart or model:FindFirstChild("Body")
	local body = if bp and bp:IsA("BasePart") then bp else nil
	if not body then
		return
	end
	local scale = (model:GetAttribute("Scale") :: number?) or C.Scale
	local state = model:GetAttribute("State")
	local mood = (model:GetAttribute("Mood") :: string?) or "Calm"
	local attack = model:GetAttribute("Attack") :: string?
	-- smooth follow of the server's body
	local target = body.CFrame
	local cf = l.cf
	l.cf = if cf then cf:Lerp(target, math.min(1, dt * 6)) else target
	local root = (l.cf :: CFrame) * CFrame.new(0, math.sin(now * 1.1) * 0.6, 0)
	trySkin(l, now)
	local p0 = target.Position
	if l.lastPos and dt > 0 then
		l.speed += ((p0 - l.lastPos).Magnitude / dt - l.speed) * math.min(1, dt * 4)
	end
	l.lastPos = p0
	local health = (model:GetAttribute("Health") :: number?) or 0
	if health < l.lastHealth - 0.01 then
		l.hitAt = now
		l.clipWant = nil -- a new hit restarts the flinch
	end
	l.lastHealth = health
	if state ~= l.lastState then
		if state == "Fight" and l.lastState == "Sleep" then
			l.roarUntil = now + 1.6 -- wakes: tips back, mouth wide
		end
		l.lastState = state :: string?
	end
	-- colours
	local m = MOODS[mood] or MOODS.Calm
	local k = math.min(1, dt * 5)
	l.glowColor = l.glowColor:Lerp(m.glow, k)
	l.tint = lerpV(l.tint, m.tint, k)
	l.curl += ((if mood == "Hurt" then 1 elseif mood == "Stunned" then 0.8 else 0) - l.curl) * math.min(1, dt * 7)
	l.yellow += ((if attack == "Zap" then 1 else 0) - l.yellow) * math.min(1, dt * 8)
	l.flutter += ((if attack == "Babies" then 1 elseif attack == "Suck" and serverT < ((model:GetAttribute("SuckAt") :: number?) or 0) then 0.7 else 0) - l.flutter) * math.min(1, dt * 6)
	l.fade += ((if state == "Won" then 1 else 0) - l.fade) * math.min(1, dt * 0.35)
	local sleeping = state == "Sleep"
	local pulse = if off then 0 else env
	if l.flutter > 0.05 then
		pulse = math.max(pulse, (math.sin(now * 22) * 0.5 + 0.5) * l.flutter)
	end
	local sucking = attack == "Suck"
	local spread = if sucking then 0.55 else 0
	if l.skin then
		skinClip(l, state :: string?, mood, attack, serverT, now)
		local tint = l.tint
		if l.yellow > 0.02 then
			tint = lerpV(tint, Vector3.new(1, 1, 0.35), l.yellow * (0.75 + 0.25 * math.sin(now * 30)))
		end
		local col = Color3.new(math.min(tint.X, 1), math.min(tint.Y, 1), math.min(tint.Z, 1))
		for _, sa in l.surfaces do
			if sa.Color ~= col then
				sa.Color = col
			end
		end
		local tr = l.fade
		for _, p in l.skin.parts do
			if p.Transparency ~= tr then
				p.Transparency = tr
			end
		end
		table.insert(parts, l.anchor)
		table.insert(cframes, root * CFrame.new(-l.skinOffset))
		l.light.Color = if l.yellow > 0.5 then l.glowColor:Lerp(YELLOW, 0.6) else l.glowColor
		l.light.Brightness = (if sleeping then 0.4 else 0.8) + pulse * 1 + l.yellow * 1.5
		l.light.Enabled = l.fade < 0.9
		table.insert(parts, l.glow)
		table.insert(cframes, root * CFrame.new(0, 2 * scale, 0)) -- the light in the hollow under the bell
		l.suckFx.Rate = if sucking then 60 else 0
		table.insert(parts, l.suckZone)
		table.insert(cframes, root)
	end
	for _, p in (if l.skin then {} else l.pieces) do
		local tr = (if p.kind == "bell" then 0.18 else 0.1) + (1 - (if p.kind == "bell" then 0.18 else 0.1)) * l.fade
		if p.part.Transparency ~= tr then
			p.part.Transparency = tr
		end
		local tint = l.tint
		if p.kind == "arm" and p.front and l.yellow > 0.02 then
			local flick = 0.75 + 0.25 * math.sin(now * 30)
			tint = lerpV(tint, Vector3.new(1, 1, 0.25), l.yellow * flick)
		end
		p.mesh.VertexColor = tint
		local at = p.piece.At * scale
		local c: CFrame
		if p.kind == "bell" then
			local sq = 1 + pulse * 0.12
			local sy = 1 - pulse * 0.1 - l.curl * 0.08
			p.mesh.Scale = Vector3.new(scale * sq, scale * sy, scale * sq)
			c = root * CFrame.new(at.X, at.Y * sy, at.Z)
		elseif p.kind == "frills" then
			p.mesh.Scale = Vector3.new(scale * (1 + pulse * 0.15), scale, scale * (1 + pulse * 0.15))
			c = root * CFrame.new(at) * CFrame.Angles(0, now * (if sleeping then 0.2 else 0.6), 0)
		else
			local sway = math.sin(now * (if sleeping then 1 else 1.7) + p.phase) * 0.2
			local ang = sway + pulse * 0.18 + spread + l.curl * 1.7
			local swing = CFrame.Angles(math.sin(now * 1.3 + p.phase) * 0.12, 0, 0)
			if p.front and l.yellow > 0.02 then
				ang -= l.yellow * 0.5 -- the zap arms point ahead (down the line)
			end
			c = root * CFrame.new(p.top * scale) * CFrame.fromAxisAngle(p.axis, ang) * swing * CFrame.new(0, -p.hang * scale, 0)
		end
		table.insert(parts, p.part)
		table.insert(cframes, c)
	end
	-- the glow inside the bell
	local bell = BODY.Parts[1]
	if l.skin then
		return poseRing(l, model, attack, serverT, now)
	end
	local glowCol = if l.yellow > 0.5 then l.glowColor:Lerp(YELLOW, 0.6) else l.glowColor
	l.glow.Color = glowCol
	l.glow.Transparency = 0.45 + 0.55 * l.fade + (if off then 0.2 else 0)
	l.light.Color = glowCol
	l.light.Brightness = (if sleeping then 0.8 else 1.5) + pulse * 2 + l.yellow * 2
	l.light.Enabled = l.fade < 0.9
	table.insert(parts, l.glow)
	table.insert(cframes, root * CFrame.new(bell.At * scale))
	-- the pull: bubbles rush in
	l.suckFx.Rate = if sucking then 60 else 0
	table.insert(parts, l.suckZone)
	table.insert(cframes, root)
	poseRing(l, model, attack, serverT, now)
end

poseRing = function(l: Look, model: Model, attack: string?, serverT: number, now: number)
	-- the pulse ring
	local ringAt = model:GetAttribute("RingAt") :: number?
	local ringY = model:GetAttribute("RingY") :: number?
	local ringC = model:GetAttribute("RingCentre") :: Vector3?
	local radius: number? = nil
	local telling = false
	if attack == "Ring" and ringAt and ringY and ringC then
		if serverT < ringAt then
			radius = 8 + math.sin(now * 14) * 0.6
			telling = true
		else
			local r = (serverT - ringAt) * C.RingSpeed
			if r <= C.RingMax then
				radius = math.max(r, 1)
			end
		end
	end
	for i, seg in l.ring do
		if radius and ringC and ringY then
			local a = (i / SEGMENTS) * math.pi * 2
			local len = (2 * math.pi * radius / SEGMENTS) * 1.08
			local size = Vector3.new(len, if telling then 0.5 else 1.2, if telling then 0.5 else C.RingBand)
			if seg.Size ~= size then
				seg.Size = size
			end
			seg.Color = if telling then YELLOW else Color3.fromRGB(255, 150, 230):Lerp(Color3.fromRGB(110, 235, 255), (i % 2) * 0.5)
			seg.Transparency = if telling then 0.35 + math.sin(now * 20) * 0.2 else 0.15
			local p = Vector3.new(ringC.X + math.cos(a) * radius, ringY, ringC.Z + math.sin(a) * radius)
			table.insert(parts, seg)
			table.insert(cframes, CFrame.new(p) * CFrame.Angles(0, -a + math.pi / 2, 0))
		elseif seg.Transparency ~= 1 then
			seg.Transparency = 1
		end
	end
end

-- The loop ---------------------------------------------------------------------------------------------------------

local frame = 0

RunService.Heartbeat:Connect(function(dt: number)
	frame += 1
	table.clear(parts)
	table.clear(cframes)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local now = os.clock()
	local serverT = workspace:GetServerTimeNow()
	local env, off = beat(serverT)
	local lite = workspace:GetAttribute("LiteMode") == true
	local mine = myNeon()
	local root = myRoot()
	-- looks for the Neons near the camera
	for _, child in folder:GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		local bp = child.PrimaryPart or child:FindFirstChild("Body") -- (PrimaryPart can lag behind a streamed-in model)
		local body = if bp and bp:IsA("BasePart") then bp else nil
		local l = looks[child]
		-- a little slack before dropping a look, so it is not rebuilt every frame at the edge
		local near = body ~= nil and (body.Position - camPos).Magnitude <= LOOK_RANGE + (if l then 30 else 0)
		if near and not l then
			l = buildLook(child)
			looks[child] = l
		elseif not near and l then
			dropLook(child)
			l = nil
		end
		if not l then
			continue
		end
		-- new events: the switch blast, a new stage, a new attack (cues only for my crew's Neon)
		local flash = (child:GetAttribute("Flash") :: number?) or 0
		if flash ~= l.lastFlash then
			l.lastFlash = flash
			l.flashUntil = now + 0.7
			if body then
				Audio.Play("Bolt", body.Position, 1.3)
				Audio.Play("HitBig", body.Position)
				if root and (root.Position - body.Position).Magnitude < 80 then
					white.BackgroundTransparency = 0.25
					TweenService:Create(white, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
				end
			end
		end
		local stage = (child:GetAttribute("Stage") :: number?) or 1
		if stage ~= l.lastStage then
			if stage > l.lastStage and child == mine then
				EdgeWarn.Pulse(Color3.fromRGB(255, 60, 60), 2)
				Audio.Play("GruntBig", if body then body.Position else nil, 0.7)
			end
			l.lastStage = stage
		end
		local attack = child:GetAttribute("Attack") :: string?
		if attack ~= l.lastAttack then
			l.lastAttack = attack
			if attack and child == mine then
				attackCue(child, attack)
			end
		end
		poseSign(l, env, off, now)
		if not lite or frame % 2 == 0 then
			poseJelly(l, if lite then dt * 2 else dt, env, off, serverT, now)
		end
		if l.skin then -- every frame: the Animator re-poses the bones every frame
			local squeeze = math.max(if off then 0 else env, (math.sin(now * 22) * 0.5 + 0.5) * l.flutter)
			skinBeat(l, squeeze * (if child:GetAttribute("State") == "Sleep" then 0.12 else 0.22) * (1 - l.fade))
		end
	end
	for model in looks do
		if not model.Parent then
			dropLook(model)
		end
	end
	-- baby jellies
	for p, b in babies do
		if not p.Parent then
			pop(b.pos)
			b.bell:Destroy()
			b.arm:Destroy()
			babies[p] = nil
		end
	end
	for _, p in babyFolder:GetChildren() do
		if p:IsA("BasePart") and (p.Position - camPos).Magnitude > LOOK_RANGE + 30 then
			local far = babies[p]
			if far then -- out of sight: drop its look (no frozen jelly left behind, no pop)
				far.bell:Destroy()
				far.arm:Destroy()
				babies[p] = nil
			end
		elseif p:IsA("BasePart") and (p.Position - camPos).Magnitude <= LOOK_RANGE then
			local b = babies[p]
			if not b then
				b = buildBaby(p)
				babies[p] = b
			end
			local bl = b :: BabyLook
			bl.pos = bl.pos:Lerp(p.Position, math.min(1, dt * 8))
			local sq = math.sin(now * 5 + bl.phase)
			bl.bellMesh.Scale = Vector3.new(BABY_SCALE * (1 + sq * 0.12), BABY_SCALE * (1 - sq * 0.1), BABY_SCALE * (1 + sq * 0.12))
			local bc = CFrame.new(bl.pos) * CFrame.Angles(0, now * 0.8 + bl.phase, 0)
			table.insert(parts, bl.bell)
			table.insert(cframes, bc * CFrame.new(0, 1, 0))
			table.insert(parts, bl.arm)
			table.insert(cframes, bc * CFrame.new(0, -0.6, 0) * CFrame.Angles(sq * 0.25, 0, 0))
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- my own crew's Neon: the switch cue and the pull
	local fighting = mine ~= nil and mine:GetAttribute("State") == "Fight"
	local mbp = if mine then (mine.PrimaryPart or mine:FindFirstChild("Body")) else nil
	local mineBody = if mbp and mbp:IsA("BasePart") then mbp else nil
	local close = fighting and root ~= nil and mineBody ~= nil and (root.Position - mineBody.Position).Magnitude < C.LeashRange
	switchCue(mine, close and mine ~= nil and mine:GetAttribute("SwitchReady") == true)
	if close and mine and mineBody and root and mine:GetAttribute("Attack") == "Suck" then
		local at = (mine:GetAttribute("SuckAt") :: number?) or math.huge
		if serverT >= at and serverT < at + C.SuckSeconds and player:GetAttribute("Underwater") == true then
			local off3 = mineBody.Position - root.Position
			local d = off3.Magnitude
			if d > 3 and d <= C.SuckRange and player:GetAttribute("Dodging") ~= true then
				root.CFrame += off3.Unit * math.min(C.SuckPull * dt, d - 3)
			end
		end
	end
end)

-- Hits -------------------------------------------------------------------------------------------------------------

local lastAsk = 0
local function tryHit()
	if player:GetAttribute("InCutscene") ~= nil or os.clock() - lastAsk < 0.3 then
		return
	end
	local mine = myNeon()
	local root = myRoot()
	if not mine or not root or mine:GetAttribute("State") ~= "Fight" then
		return
	end
	local top = mine:FindFirstChild("Top")
	if top and top:IsA("BasePart") and top:GetAttribute("Open") == true and (top.Position - root.Position).Magnitude <= C.HitRange then
		lastAsk = os.clock()
		remote:FireServer("Hit")
		return
	end
	local best: BasePart? = nil
	local bestD = C.BabyHitRange
	for _, p in babyFolder:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("RaftName") == mine.Name then
			local d = (p.Position - root.Position).Magnitude
			if d <= bestD then
				best, bestD = p, d
			end
		end
	end
	if best then
		lastAsk = os.clock()
		remote:FireServer("Baby", best)
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		local mine = myNeon()
		if mine and mine:GetAttribute("State") == "Fight" then
			ActionAnims.Swing()
		end
		tryHit()
	end
end)
-- A weapon click on PC (Weapon.client stamps LastSwing on every swing) hits too.
player:GetAttributeChangedSignal("LastSwing"):Connect(tryHit)
-- The phone's Hit button, a weapon click and the controller's Hit all set "Swing" (MobileHud's Hit action).
HudBus.StateChanged:Connect(function(key: string)
	if key == "Swing" then
		tryHit()
	end
end)

remote.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Hit" then
		if a ~= true and b == "too far" then
			show("Swim closer!", 1.5)
		end
	elseif action == "Won" and typeof(a) == "string" then
		EdgeWarn.Hide("NeonSwitch")
		switchShown = false
		Audio.Play("Win")
		show(a, 6)
	end
end)
