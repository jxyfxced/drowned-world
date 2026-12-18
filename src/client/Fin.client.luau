--!strict
-- Fin, the pool shark, on this screen (FinService; Config.FIN; story.md §4b "Fin"). Looks and asking only: the server
-- moves his invisible hit box, times every attack and decides every hit.
--   * His look: the rigged Blender bull shark (remake-fin, Config.FIN.Look = BLENDER_MODELS key; art/blender/scripts/
--     real/fin.py + ranim.py clips) welded to an anchor moved over the hit box, its clips picked from the server's Move
--     (swim, the tell "Ta-daa!", the charge bite, the tail slap, thrashing in the net, belly up, dizzy). Until that
--     model has loaded (or if it never does): the old jointed look (CreatureParts "Fin": body, smile, jaw, tail, dorsal
--     fin, side fins), smoothed, with a swishing tail, an opening jaw, paddling fins and the pose of the Move attribute:
--     Spin / Wave (show-off), Tell (turns to you, jaw open, shakes), Charge, SlapTell / Slap, Nudge / Shove (the
--     flamingo float), Dive / Rise (only bubbles show), Breach, Tangled (thrashes in the net), Belly (belly up, gill
--     glowing), Shake, Sulk (head down to the deep end), Dizzy (beaten: belly up, stars).
--   * Ripple rings behind him at the surface, a white water bulge along a charge lane during the tell, splashes,
--     the tail-slap wave, bubbles, the music sting when the fight starts, the reward pop when he is beaten.
--   * The hint (bottom middle, icons): [1] ⚓➜🦈 while his gill is shut, [V] 🩷 when it glows (a big ⬇ over the gill).
--   * Hitting: V, a click / tap on the glowing gill, or the mobile Hit button (HudBus action "FinHit").
-- One RenderStepped for everything; far pools are not drawn; LiteMode skips ripples and halves far updates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local C = Config.FIN
if not C or not C.Enabled then
	return
end
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
local ItemPop = require(script.Parent:WaitForChild("ItemPop")) :: any
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Fin") :: RemoteEvent
local poolsFolder = workspace:WaitForChild("FinPools")
local rafts = workspace:WaitForChild("Rafts")

local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local SIZE: Vector3 = C.Size
local WANT = Vector3.new(SIZE.X * 1.1, SIZE.Y * 1.15, SIZE.Z * 1.05) -- the look, a bit over the hit box
local DRAW_RANGE = 360 -- studs: farther pools are not drawn
local NEAR_RANGE = 160 -- studs: closer pools update every frame (else every other)
local PINK = Color3.fromRGB(255, 110, 190)

local looksFolder = Instance.new("Folder")
looksFolder.Name = "FinLooks"
looksFolder.Parent = workspace

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- Effects shared by every pool ----------------------------------------------------------------------------------

-- Ripple rings: a small pool of flat white rings that grow and fade.
type Ripple = { part: BasePart, born: number, life: number, from: number, to: number }
local ripples: { Ripple } = {}
for i = 1, 14 do
	local p = newPart("Ripple", Vector3.new(0.12, 2, 2), Color3.fromRGB(240, 255, 255))
	p.Shape = Enum.PartType.Cylinder
	p.Transparency = 1
	p.Parent = looksFolder
	table.insert(ripples, { part = p, born = -100, life = 1, from = 2, to = 8 })
end
local rippleNext = 1
local function ripple(at: Vector3, from: number, to: number, life: number)
	local r = ripples[rippleNext]
	rippleNext = rippleNext % #ripples + 1
	r.born, r.life, r.from, r.to = os.clock(), life, from, to
	r.part.CFrame = CFrame.new(at.X, SURFACE + 0.08, at.Z) * CFrame.Angles(0, 0, math.rad(90))
end

-- Splash droplets (one emitter moved to where it is needed).
local splashPart = newPart("FinSplash", Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
splashPart.Transparency = 1
splashPart.Parent = looksFolder
local splash = Instance.new("ParticleEmitter")
splash.Rate = 0
splash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
splash.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255), Color3.fromRGB(150, 225, 255))
splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.2) })
splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
splash.Lifetime = NumberRange.new(0.6, 1.1)
splash.Speed = NumberRange.new(14, 26)
splash.SpreadAngle = Vector2.new(35, 35)
splash.EmissionDirection = Enum.NormalId.Top
splash.Acceleration = Vector3.new(0, -60, 0)
splash.Parent = splashPart

local function burst(at: Vector3, n: number)
	splashPart.CFrame = CFrame.new(at.X, SURFACE + 0.3, at.Z)
	splash:Emit(n)
end

-- One look per pool ------------------------------------------------------------------------------------------------

type Piece = { part: BasePart, rest: Vector3, pivot: Vector3, kind: string }
type Look = {
	lair: Model,
	fin: Model,
	box: BasePart,
	gill: BasePart,
	model: Model,
	pieces: { Piece },
	cf: CFrame?,
	lastPos: Vector3?,
	speed: number,
	phase: number,
	net: BasePart,
	netTex: { Texture },
	netOn: boolean,
	glow: BasePart,
	light: PointLight,
	arrow: BillboardGui,
	stars: { BasePart },
	bubbleAt: BasePart,
	bubbles: ParticleEmitter,
	bulge: BasePart,
	nextRipple: number,
	hidden: boolean,
	frame: number,
	lastMove: string?,
	anchor: BasePart, -- the Blender skin rides on this (moved over the hit box each frame)
	skin: BlenderSkin.Skin?,
	skinOffset: Vector3, -- the skin's body axis (Root bone) from its box middle, in studs at its game size
	skinTry: number,
	gillBone: Bone?, -- the skin's Chest bone: the gill glow rides on it (at gillAt)
	gillAt: Vector3, -- the gill (left flank behind the head) in the Chest bone's space, studs at game size
}

local looks: { [Model]: Look } = {}
local pending: { [Instance]: boolean } = {}

local function kindOf(name: string): string
	if name == "tail" then
		return "Tail"
	elseif name == "jaw" then
		return "Jaw"
	elseif name == "dorsal fin" then
		return "Dorsal"
	elseif name == "left fin" then
		return "FinL"
	elseif name == "right fin" then
		return "FinR"
	end
	return "Body"
end

-- The server's Fin model, hit box and gill. With streaming on they can arrive late (the pool is far from town) or be
-- streamed out and back in as new instances: the old look waited 10 s once and then never drew him ("Fin's model
-- sometimes wasn't drawn"). Now it waits as long as the pool exists, and pose() finds them again when they change.
local function findFin(lair: Model): (Model?, BasePart?, BasePart?)
	local fin = lair:FindFirstChild("Fin")
	local box = fin and fin:FindFirstChild("Hitbox")
	local gill = fin and fin:FindFirstChild("Gill")
	if fin and fin:IsA("Model") and box and box:IsA("BasePart") and gill and gill:IsA("BasePart") then
		return fin, box, gill
	end
	return nil, nil, nil
end

local function buildLook(lair: Model): Look?
	local fin, box, gill = findFin(lair)
	while not (fin and box and gill) do
		if not lair.Parent then
			return nil
		end
		task.wait(0.5)
		fin, box, gill = findFin(lair)
	end
	assert(fin and box and gill, "fin")
	local body = CreatureParts.Fin
	local S = Vector3.new(WANT.X / body.Size.X, WANT.Y / body.Size.Y, WANT.Z / body.Size.Z)
	local model = Instance.new("Model")
	model.Name = lair.Name
	local pieces: { Piece } = {}
	for _, piece in body.Parts do
		local p = newPart(piece.Name, piece.Size * S, Color3.new(1, 1, 1))
		p.CastShadow = piece.Name == "body"
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = piece.Mesh
		mesh.TextureId = piece.Tex
		mesh.Scale = S
		mesh.Parent = p
		p.Parent = model
		local rest = piece.At * S
		local half = piece.Size * S / 2
		local kind = kindOf(piece.Name)
		local pivot = rest
		if kind == "Tail" then
			pivot = rest - Vector3.new(0, 0, half.Z) -- where the tail meets the body
		elseif kind == "Jaw" then
			pivot = rest + Vector3.new(0, half.Y, half.Z) -- the hinge at the back top
		elseif kind == "Dorsal" then
			pivot = rest - Vector3.new(0, half.Y * 0.6, 0)
		elseif kind == "FinL" then
			pivot = rest + Vector3.new(half.X, 0, 0)
		elseif kind == "FinR" then
			pivot = rest - Vector3.new(half.X, 0, 0)
		end
		table.insert(pieces, { part = p, rest = rest, pivot = pivot, kind = kind })
	end
	-- The net he gets tangled in: a see-through box with the net pattern on every side.
	local net = newPart("Net", WANT * 1.08, Color3.new(1, 1, 1))
	net.Transparency = 1
	local netTex: { Texture } = {}
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back } do
		local t = Instance.new("Texture")
		t.Texture = "rbxassetid://13537433913"
		t.Face = face
		t.StudsPerTileU, t.StudsPerTileV = 2.2, 2.2
		t.Color3 = Color3.fromRGB(120, 90, 50)
		t.Transparency = 1
		t.Parent = net
		table.insert(netTex, t)
	end
	net.Parent = model
	-- The pink gill glow and its arrow.
	local glow = newPart("GillGlow", Vector3.new(2.2, 2.2, 2.2), PINK, Enum.Material.Neon)
	glow.Shape = Enum.PartType.Ball
	glow.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = PINK
	light.Range = 14
	light.Brightness = 3
	light.Enabled = false
	light.Parent = glow
	local arrow = Instance.new("BillboardGui")
	arrow.Size = UDim2.fromOffset(70, 70)
	arrow.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	arrow.AlwaysOnTop = true
	arrow.Enabled = false
	arrow.Parent = glow
	local arrowText = Instance.new("TextLabel")
	arrowText.BackgroundTransparency = 1
	arrowText.Size = UDim2.fromScale(1, 1)
	arrowText.Font = Enum.Font.FredokaOne
	arrowText.TextScaled = true
	arrowText.Text = "⬇"
	arrowText.TextColor3 = PINK
	arrowText.TextStrokeTransparency = 0
	arrowText.TextStrokeColor3 = Color3.new(1, 1, 1)
	arrowText.Parent = arrow
	glow.Parent = model
	-- Dizzy stars.
	local stars: { BasePart } = {}
	for i = 1, 3 do
		local s = newPart("Star", Vector3.new(0.7, 0.7, 0.7), Color3.fromRGB(255, 225, 60), Enum.Material.Neon)
		s.Shape = Enum.PartType.Ball
		s.Transparency = 1
		s.Parent = model
		table.insert(stars, s)
	end
	-- Bubbles (a dive, or air round him while his gill glows).
	local bubbleAt = newPart("Bubbles", Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
	bubbleAt.Transparency = 1
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Rate = 0
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(235, 255, 255))
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.7) })
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(0.8, 1.4)
	bubbles.Speed = NumberRange.new(3, 6)
	bubbles.SpreadAngle = Vector2.new(30, 30)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = bubbleAt
	bubbleAt.Parent = model
	-- The water bulge along a charge lane.
	local bulge = newPart("Bulge", Vector3.new(2.4, 0.5, 1), Color3.fromRGB(235, 255, 255))
	bulge.Transparency = 1
	bulge.Parent = model
	local anchor = newPart("SkinAnchor", Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
	anchor.Transparency = 1
	anchor.Parent = model
	local raftName = fin:GetAttribute("RaftName")
	if typeof(raftName) == "string" then
		model:SetAttribute("RaftName", raftName)
		model:SetAttribute("BossFightRaft", raftName)
	end
	model.Parent = looksFolder
	return {
		lair = lair, fin = fin, box = box, gill = gill, model = model, pieces = pieces, cf = nil, lastPos = nil,
		speed = 0, phase = 0, net = net, netTex = netTex, netOn = false, glow = glow, light = light, arrow = arrow, stars = stars, bubbleAt = bubbleAt,
		bubbles = bubbles, bulge = bulge, nextRipple = 0, hidden = false, frame = 0, lastMove = nil,
		anchor = anchor, skin = nil, skinOffset = Vector3.zero, skinTry = 0, gillBone = nil, gillAt = Vector3.zero,
	}
end

local function addLair(lair: Instance)
	if not lair:IsA("Model") or looks[lair] or pending[lair] then
		return
	end
	pending[lair] = true
	task.spawn(function()
		local look = buildLook(lair)
		pending[lair] = nil
		if look and lair.Parent then
			looks[lair] = look
		elseif look then
			look.model:Destroy()
		end
	end)
end
for _, l in poolsFolder:GetChildren() do
	addLair(l)
end
poolsFolder.ChildAdded:Connect(addLair)
poolsFolder.ChildRemoved:Connect(function(l)
	local look = looks[l :: Model]
	if look then
		look.model:Destroy()
		looks[l :: Model] = nil
	end
end)

-- Posing -------------------------------------------------------------------------------------------------------------

local function ease(a: number): number
	return 1 - (1 - math.clamp(a, 0, 1)) ^ 2
end

local function setShown(look: Look, shown: boolean)
	if look.hidden == not shown then
		return
	end
	look.hidden = not shown
	for _, piece in look.pieces do
		piece.part.LocalTransparencyModifier = if shown and not look.skin then 0 else 1
	end
	if look.skin then
		for _, p in look.skin.parts do
			p.LocalTransparencyModifier = if shown then 0 else 1
		end
	end
end

-- The Blender shark (Config.FIN.Look in BLENDER_MODELS): tried once a second until BlenderModels has loaded it. The
-- skin is sized to Config.FIN.LookLength (nose to tail tip) and its body axis put on the hit box middle.
local function trySkin(look: Look, now: number)
	if look.skin or now < look.skinTry or not C.Look then
		return
	end
	look.skinTry = now + 1
	local folder = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = folder and folder:FindFirstChild(C.Look)
	if not (t and t:IsA("Model")) then
		return
	end
	local mid, size = t:GetBoundingBox()
	local rootBone = t:FindFirstChild("Root", true)
	if size.Z <= 0 or not (rootBone and rootBone:IsA("Bone")) then
		return
	end
	local k = C.LookLength / size.Z
	local cf = look.anchor.CFrame
	local skin = BlenderSkin.Attach(C.Look, look.anchor, cf, cf, size * k, nil)
	if not skin then
		return
	end
	look.skinOffset = (rootBone.WorldPosition - mid.Position) * k -- the template faces -Z, world-aligned like the anchor
	if skin.clips then
		for _, n in { "Weak", "Thrash" } do
			local tr = skin.clips[n]
			if tr then
				tr.Looped = true
			end
		end
	end
	-- the gill: fin.py's Gill_L spot (left flank, 3.15 ahead of and level with the body axis; the importer drops
	-- unweighted bones), kept in the Chest bone's space so the glow follows every swim, roll and thrash
	local chestT = t:FindFirstChild("Chest", true)
	local chest = skin.model:FindFirstChild("Chest", true)
	if chestT and chestT:IsA("Bone") and chest and chest:IsA("Bone") then
		local gillT = rootBone.WorldPosition + Vector3.new(-1.28, 0.02, -3.15) * (size.Z / 13.05)
		look.gillAt = chestT.WorldCFrame:PointToObjectSpace(gillT) * k
		look.gillBone = chest
	end
	look.skin = skin
	for _, piece in look.pieces do
		piece.part.LocalTransparencyModifier = 1
	end
	for _, p in skin.parts do
		p.LocalTransparencyModifier = if look.hidden then 1 else 0
	end
	look.lastMove = nil -- start the clip of the move he is in now
end

-- Server move -> the skin's clip (ranim.py fish clips). fresh = the move just started.
local function skinMove(look: Look, move: string, fresh: boolean)
	local skin = look.skin
	local clips = skin and skin.clips
	if not (skin and clips) then
		return
	end
	local function play(name: string, speed: number?, at: number?)
		BlenderSkin.Play(skin, name, true)
		local tr = clips[name]
		if tr then
			if speed then
				tr:AdjustSpeed(speed)
			end
			if at then
				tr.TimePosition = at
			end
		end
	end
	if fresh then
		if move == "Spin" or move == "Tell" then
			play("Roar") -- head up, jaw wide: "Ta-daa!" / turns to you
		elseif move == "Wave" then
			play("Phase") -- the show-off: arches, tail waves
		elseif move == "SlapTell" then
			play("Sweep", 0.55) -- coils, tail up: the whip lands as the slap starts
		elseif move == "Slap" then
			local tr = clips.Sweep
			if tr and tr.IsPlaying then
				tr:AdjustSpeed(1)
			else
				play("Sweep", 1, 0.5)
			end
		elseif move == "Charge" or move == "Breach" or move == "Shove" then
			play("Attack", 1.35, 0.5) -- aggressive fast lunge and snap
		elseif move == "Nudge" then
			play("Attack", 0.7)
		elseif move == "Tangled" then
			play("Thrash")
		elseif move == "Belly" then
			play("Weak") -- slack and paddling (the server rolls the hit box belly up)
		elseif move == "Shake" then
			play("Hit")
		elseif move == "Dizzy" then
			play("Death") -- goes limp and stays (held on its last frame; the server rolls him over)
		end
	end
	if move == "Circle" or move == "Swim" or move == "Sulk" or move == "Dive" then
		local fast = look.speed > 6 or move == "Dive"
		BlenderSkin.Play(skin, if fast then "Walk" else "Idle", false)
		local tr = clips.Walk
		if tr and tr.IsPlaying and skin.clipNow == "Walk" then
			tr:AdjustSpeed(math.clamp(look.speed / 14, 0.7, 2.2))
		end
	end
end

local parts: { BasePart } = {}
local cfs: { CFrame } = {}

local function pose(look: Look, dt: number, now: number, near: boolean)
	if not (look.box.Parent and look.gill.Parent and look.fin.Parent) then
		-- streamed out (and maybe back in as new instances): find them again, keep the last pose meanwhile
		local fin, box, gill = findFin(look.lair)
		if not (fin and box and gill) then
			return
		end
		look.fin, look.box, look.gill = fin, box, gill
		look.cf = nil
	end
	trySkin(look, now)
	local target = look.box.CFrame
	local smoothed = if look.cf then look.cf:Lerp(target, 1 - math.exp(-dt * 10)) else target
	look.cf = smoothed
	local pos = smoothed.Position
	if look.lastPos and dt > 0 then
		local v = (pos - look.lastPos).Magnitude / dt
		look.speed += (v - look.speed) * math.min(1, dt * 5)
	end
	look.lastPos = pos
	local move = tostring(look.fin:GetAttribute("Move") or "Circle")
	local moveAt = tonumber(look.fin:GetAttribute("MoveAt")) or 0
	local t = workspace:GetServerTimeNow() - moveAt
	local fresh = move ~= look.lastMove
	skinMove(look, move, fresh)
	if fresh then
		look.lastMove = move
		if move == "Charge" then
			Audio.Play("Swoosh", pos, 0.7)
		elseif move == "Dive" then
			Audio.Play("Bubbles", pos)
		elseif move == "Tangled" then
			Audio.Play("Flop", pos, 0.6)
		end
	end

	-- Tail / jaw / fins by move (aggressive snarl & snappy attacks).
	local tailFreq = 6.5 + math.clamp(look.speed, 0, 40) * 0.3
	local tailAmp = 0.28 + math.clamp(look.speed / 30, 0, 0.38)
	local jaw = 0.22 + math.sin(now * 3.5) * 0.08
	local finFlap = 0.3
	local extra = CFrame.identity
	if move == "Spin" then
		local a = ease(t / 0.9)
		extra = CFrame.new(0, math.sin(a * math.pi) * 2.5, 0) * CFrame.Angles(0, 0, a * math.pi * 2)
		jaw = 0.45
	elseif move == "Wave" then
		extra = CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.sin(t * 5) * 0.4)
		tailAmp, tailFreq, jaw = 0.9, 6, 0.35
	elseif move == "Tell" or move == "SlapTell" or move == "Rise" then
		extra = CFrame.new(math.sin(t * 40) * 0.14, 0, 0) * CFrame.Angles(if move == "SlapTell" then -0.35 else 0.18, 0, 0)
		jaw = if move == "SlapTell" then 0.25 else 0.72
		tailFreq, tailAmp = 16, 0.4
	elseif move == "Charge" or move == "Breach" then
		jaw, tailFreq, tailAmp = 0.78, 19, 0.5
	elseif move == "Slap" then
		local a = math.clamp(t / 0.4, 0, 1)
		extra = CFrame.Angles(-0.6 * (1 - a), 0, 0)
		tailAmp, tailFreq = 0.8, 12
	elseif move == "Tangled" then
		extra = CFrame.Angles(0, math.sin(now * 25) * 0.25, math.sin(now * 18) * 0.3)
		tailFreq, tailAmp, jaw, finFlap = 20, 0.6, 0.45, 0.8
	elseif move == "Belly" then
		tailFreq, tailAmp, jaw, finFlap = 2, 0.2, 0.3, 0.5
	elseif move == "Shake" then
		local a = math.clamp(t / 0.7, 0, 1)
		extra = CFrame.Angles(0, 0, math.sin(t * 30) * 0.4 * (1 - a))
	elseif move == "Sulk" then
		extra = CFrame.Angles(-0.25, 0, 0)
		tailFreq, tailAmp, jaw = 2.5, 0.25, 0
	elseif move == "Dizzy" then
		extra = CFrame.new(0, math.sin(now * 2) * 0.2, 0) * CFrame.Angles(0, math.sin(now * 1.3) * 0.15, 0)
		tailFreq, tailAmp, jaw = 1.5, 0.2, 0.35
	end
	look.phase += dt * tailFreq
	local root = smoothed * extra
	local swish = math.sin(look.phase) * tailAmp

	-- Hidden while deep in a dive: only bubbles show.
	local deep = (move == "Dive" and t > 0.5) or move == "Rise"
	setShown(look, not deep)

	table.clear(parts)
	table.clear(cfs)
	if look.skin and not look.hidden then
		table.insert(parts, look.anchor)
		table.insert(cfs, root * CFrame.new(-look.skinOffset))
	elseif not look.hidden then
		local bodyWag = CFrame.Angles(0, -swish * 0.15, 0)
		for _, piece in look.pieces do
			local rot = CFrame.identity
			if piece.kind == "Tail" then
				rot = CFrame.Angles(0, swish, 0)
			elseif piece.kind == "Jaw" then
				rot = CFrame.Angles(-jaw, 0, 0)
			elseif piece.kind == "Dorsal" then
				rot = CFrame.Angles(0, 0, swish * 0.15)
			elseif piece.kind == "FinL" then
				rot = CFrame.Angles(0, 0, math.sin(look.phase * 0.6) * finFlap)
			elseif piece.kind == "FinR" then
				rot = CFrame.Angles(0, 0, -math.sin(look.phase * 0.6) * finFlap)
			end
			table.insert(parts, piece.part)
			table.insert(cfs, root * bodyWag * CFrame.new(piece.pivot) * rot * CFrame.new(piece.rest - piece.pivot))
		end
	end

	-- Net while tangled / belly up.
	local netOn = move == "Tangled" or move == "Belly"
	if netOn ~= look.netOn then
		look.netOn = netOn
		for _, tex in look.netTex do
			tex.Transparency = if netOn then 0.15 else 1
		end
	end
	if netOn then
		table.insert(parts, look.net)
		table.insert(cfs, root)
	end

	-- Gill glow, from the smoothed body (the same spot as the server's gill).
	local open = look.gill:GetAttribute("Open") == true
	local gb = look.gillBone
	local gillCF = if gb then CFrame.new(gb.TransformedWorldCFrame:PointToWorldSpace(look.gillAt)) else smoothed * CFrame.new(-SIZE.X / 2 + 0.2, 0.1, -SIZE.Z * 0.22)
	look.glow.Transparency = if open then 0.1 else 1
	look.arrow.Enabled = open
	look.arrow.StudsOffsetWorldSpace = Vector3.new(0, 3.5 + math.abs(math.sin(now * 5)) * 1.2, 0)
	if look.light.Enabled ~= open then
		look.light.Enabled = open
	end
	if open then
		local s = 2.2 + math.sin(now * 8) * 0.35
		look.glow.Size = Vector3.new(s, s, s)
	end
	table.insert(parts, look.glow)
	table.insert(cfs, gillCF)

	-- Stars when beaten.
	local dizzy = move == "Dizzy"
	for i, s in look.stars do
		s.Transparency = if dizzy then 0 else 1
		if dizzy then
			local a = now * 2.5 + i * (math.pi * 2 / 3)
			table.insert(parts, s)
			table.insert(cfs, CFrame.new(pos + Vector3.new(math.cos(a) * 2.4, 3.6, math.sin(a) * 2.4)))
		end
	end

	-- Bubbles: over him in a dive, round him while the gill glows (air for divers).
	look.bubbles.Rate = if deep then 30 elseif open then 12 else 0
	table.insert(parts, look.bubbleAt)
	table.insert(cfs, CFrame.new(if deep then Vector3.new(pos.X, SURFACE - 0.5, pos.Z) else pos))

	-- Water bulge along the charge lane during the tell.
	local from, to = look.fin:GetAttribute("LaneFrom"), look.fin:GetAttribute("LaneTo")
	if move == "Tell" and typeof(from) == "Vector3" and typeof(to) == "Vector3" then
		local a = Vector3.new(from.X, SURFACE, from.Z)
		local b = Vector3.new(to.X, SURFACE, to.Z)
		local len = math.max(1, (b - a).Magnitude * math.clamp(t / 0.5, 0.1, 1))
		local dir = if (b - a).Magnitude > 0.1 then (b - a).Unit else Vector3.zAxis
		local mid = a + dir * len / 2
		local swell = 0.4 + math.abs(math.sin(now * 9)) * 0.5
		look.bulge.Size = Vector3.new(2.4, swell, len)
		look.bulge.Transparency = 0.35
		table.insert(parts, look.bulge)
		table.insert(cfs, CFrame.lookAt(mid + Vector3.new(0, swell / 2, 0), mid + dir + Vector3.new(0, swell / 2, 0)))
	elseif look.bulge.Transparency < 1 then
		look.bulge.Transparency = 1
	end

	-- Ripples behind him at the surface.
	if near and not deep and not workspace:GetAttribute("LiteMode") and pos.Y > SURFACE - 3 and now >= look.nextRipple then
		look.nextRipple = now + (if look.speed > 8 then 0.16 else 0.35)
		ripple(pos - smoothed.LookVector * SIZE.Z * 0.45, 2, if look.speed > 8 then 7 else 5, 1.1)
	end

	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- My crew's pool -------------------------------------------------------------------------------------------------

local function crewRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return raft and raft.Name
end

local function myLook(): Look?
	local name = crewRaftName()
	for lair, look in looks do
		if lair.Name == name then
			return look
		end
	end
	return nil
end

-- The hint (bottom middle): key chip + icons.
local gui = Instance.new("ScreenGui")
gui.Name = "FinHint"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")
local hint = Instance.new("Frame")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -176)
hint.Size = UDim2.fromOffset(150, 52)
hint.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
hint.BackgroundTransparency = 0.25
hint.Visible = false
hint.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = hint
local stroke = Instance.new("UIStroke")
stroke.Color = PINK
stroke.Thickness = 2
stroke.Parent = hint
local chip = KeyHint.Chip(hint, Enum.KeyCode.One, nil, 36, 16)
chip.Frame.AnchorPoint = Vector2.new(0, 0.5)
chip.Frame.Position = UDim2.new(0, 10, 0.5, 0)
local icons = Instance.new("TextLabel")
icons.BackgroundTransparency = 1
icons.AnchorPoint = Vector2.new(1, 0.5)
icons.Position = UDim2.new(1, -12, 0.5, 0)
icons.Size = UDim2.fromOffset(92, 40)
icons.Font = Enum.Font.FredokaOne
icons.TextScaled = true
icons.TextColor3 = Color3.new(1, 1, 1)
icons.Text = "⚓➜🦈"
icons.Parent = hint
local hintOpen: boolean? = nil

local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP + 110)
toast.Size = UDim2.fromOffset(520, 40)
toast.BackgroundTransparency = 1
toast.TextColor3 = Color3.new(1, 1, 1)
toast.TextStrokeTransparency = 0.2
toast.Font = Enum.Font.FredokaOne
toast.TextSize = 26
toast.TextWrapped = true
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

local function updateHint()
	local look = myLook()
	local active = look ~= nil and look.fin:GetAttribute("BossActive") == true and player:GetAttribute("InCutscene") == nil
	hint.Visible = active
	if not active or not look then
		return
	end
	local open = look.gill:GetAttribute("Open") == true
	if open ~= hintOpen then
		hintOpen = open
		if open then
			chip.Set(Enum.KeyCode.V, nil)
			icons.Text = if HudBus.IsTouch() then "👆🩷" else "🩷 Hit!"
			stroke.Color = PINK
		else
			chip.Set(Enum.KeyCode.One, nil)
			icons.Text = "⚓➜🦈"
			stroke.Color = Color3.fromRGB(120, 220, 255)
		end
	end
	stroke.Thickness = if open then 2 + math.abs(math.sin(os.clock() * 6)) * 2 else 2
end

-- One frame loop for every pool.
RunService.RenderStepped:Connect(function(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	local lite = workspace:GetAttribute("LiteMode") == true
	for lair, look in looks do
		if not lair.Parent then
			continue
		end
		local d = (look.box.Position - cam.CFrame.Position).Magnitude
		local drawn = d <= (if lite then DRAW_RANGE * 0.6 else DRAW_RANGE)
		if look.model.Parent ~= (if drawn then looksFolder else nil) then
			look.model.Parent = if drawn then looksFolder else nil
			look.cf = nil
		end
		if drawn then
			look.frame += 1
			local near = d <= NEAR_RANGE
			if near or look.frame % 2 == 0 then
				pose(look, if near then dt else dt * 2, now, near)
			end
		end
	end
	-- ripple rings grow and fade
	for _, r in ripples do
		local a = (now - r.born) / r.life
		if a <= 1 then
			local s = r.from + (r.to - r.from) * ease(a)
			r.part.Size = Vector3.new(0.12, s, s)
			r.part.Transparency = 0.35 + 0.65 * a
		elseif r.part.Transparency < 1 then
			r.part.Transparency = 1
		end
	end
	updateHint()
end)

-- Hitting ---------------------------------------------------------------------------------------------------------

local function tryHit(): boolean
	local look = myLook()
	if look and look.gill:GetAttribute("Open") == true and look.fin:GetAttribute("BossActive") == true then
		(require(script.Parent:WaitForChild("ActionAnims")) :: any).Swing()
		remote:FireServer("Hit")
		return true
	end
	return false
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		tryHit()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local look = myLook()
		local cam = workspace.CurrentCamera
		if look and cam and look.gill:GetAttribute("Open") == true then
			local p, on = cam:WorldToViewportPoint(look.glow.Position)
			if on and (Vector2.new(p.X, p.Y) - Vector2.new(input.Position.X, input.Position.Y)).Magnitude < 80 then
				tryHit()
			end
		end
	end
end)

HudBus.RegisterAction("FinHit", function(down: boolean)
	if down then
		tryHit()
	end
end)

-- Server messages ---------------------------------------------------------------------------------------------------

remote.OnClientEvent:Connect(function(action: string, a: any, b: any, c: any)
	if action == "Push" and typeof(a) == "Vector3" then
		local root = Config.PLAYER_KNOCKBACK and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = a
		end
	elseif action == "Fx" and typeof(b) == "Vector3" then
		if a == "Splash" then
			burst(b, 30)
			ripple(b, 3, 12, 1.2)
			Audio.Play("Splash", b)
		elseif a == "Wave" then
			burst(b, 45)
			ripple(b, 4, C.SlapRadius * 2.4, 1)
			ripple(b, 2, C.SlapRadius * 1.6, 0.8)
			Audio.Play("Splash", b, 0.8)
		elseif a == "Breach" then
			burst(b, 60)
			ripple(b, 4, C.BreachRadius * 2.4, 1.2)
			Audio.Play("FishOut", b)
		end
	elseif action == "Sting" then
		Audio.Play("FinSting")
	elseif action == "Won" then
		if typeof(a) == "string" then
			show(a, 5)
		end
		Audio.Play("Win")
		if typeof(b) == "table" and typeof(c) == "Vector3" then
			local i = 0
			for item, n in b :: { [string]: number } do
				local at = c + Vector3.new((i % 3 - 1) * 2, 0, 0)
				task.delay(i * 0.25, function()
					ItemPop.Show(item, at, n)
				end)
				i += 1
			end
		end
	elseif action == "Hit" and a == false then
		if b == "far" then
			show("Get closer! 🩷", 1.5)
		elseif b == "closed" then
			show("⚓ Net him first!", 1.5)
		end
	end
end)

-- Cute-but-aggressive Baby Sharks orbiting Fin's pool (client visual pack).
task.spawn(function()
	local pups: { { root: BasePart, jaw: BasePart, phase: number, radius: number, speed: number } } = {}
	local pupFolder = Instance.new("Folder")
	pupFolder.Name = "BabySharks"
	pupFolder.Parent = workspace
	local function makePup(i: number)
		local m = Instance.new("Model")
		m.Name = `BabyShark_{i}`
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch = true, false, false, false
		body.Size = Vector3.new(2.2, 1.8, 5.2)
		body.Color = Color3.fromRGB(72, 128, 178)
		body.Material = Enum.Material.SmoothPlastic
		body.Parent = m
		local finTop = Instance.new("Part")
		finTop.Anchored, finTop.CanCollide, finTop.CanQuery, finTop.CanTouch = true, false, false, false
		finTop.Size = Vector3.new(0.35, 1.4, 1.3)
		finTop.Color = Color3.fromRGB(58, 108, 154)
		finTop.Material = Enum.Material.SmoothPlastic
		finTop.Parent = m
		local jaw = Instance.new("Part")
		jaw.Anchored, jaw.CanCollide, jaw.CanQuery, jaw.CanTouch = true, false, false, false
		jaw.Size = Vector3.new(1.7, 0.55, 1.8)
		jaw.Color = Color3.fromRGB(235, 240, 245)
		jaw.Material = Enum.Material.SmoothPlastic
		jaw.Parent = m
		for _, sx in { -0.75, 0.75 } do
			local eye = Instance.new("Part")
			eye.Name = if sx < 0 then "EyeL" else "EyeR"
			eye.Anchored, eye.CanCollide, eye.CanQuery, eye.CanTouch = true, false, false, false
			eye.Shape = Enum.PartType.Ball
			eye.Size = Vector3.new(0.45, 0.45, 0.45)
			eye.Color = Color3.fromRGB(255, 70, 50)
			eye.Material = Enum.Material.Neon
			eye.Parent = m
		end
		m.PrimaryPart = body
		m.Parent = pupFolder
		return { root = body, jaw = jaw, phase = i * 3.14, radius = 16 + i * 5, speed = 1.6 + i * 0.25 }
	end
	for i = 1, 2 do
		table.insert(pups, makePup(i))
	end
	RunService.RenderStepped:Connect(function()
		local center: Vector3? = nil
		for _, look in looks do
			if look.boss.Parent and look.boss:GetAttribute("Move") ~= "Dizzy" then
				center = look.pos
				break
			end
		end
		for _, p in pups do
			local m = p.root.Parent :: Model
			if not center then
				for _, pt in m:GetChildren() do
					if pt:IsA("BasePart") then pt.Transparency = 1 end
				end
				continue
			end
			for _, pt in m:GetChildren() do
				if pt:IsA("BasePart") then pt.Transparency = 0 end
			end
			local t = os.clock() * p.speed + p.phase
			local pos = (center :: Vector3) + Vector3.new(math.cos(t) * p.radius, -0.3 + math.sin(t * 2.5) * 0.35, math.sin(t) * p.radius)
			local ahead = (center :: Vector3) + Vector3.new(math.cos(t + 0.1) * p.radius, pos.Y, math.sin(t + 0.1) * p.radius)
			local cf = CFrame.lookAt(pos, Vector3.new(ahead.X, pos.Y, ahead.Z))
			p.root.CFrame = cf
			local snap = math.abs(math.sin(os.clock() * 6 + p.phase)) * 0.45
			p.jaw.CFrame = cf * CFrame.new(0, -0.45, -1.6) * CFrame.Angles(snap, 0, 0)
			for _, pt in m:GetChildren() do
				if pt:IsA("BasePart") and pt ~= p.root and pt ~= p.jaw then
					if pt.Name == "EyeL" then
						pt.CFrame = cf * CFrame.new(-0.85, 0.35, -1.8)
					elseif pt.Name == "EyeR" then
						pt.CFrame = cf * CFrame.new(0.85, 0.35, -1.8)
					else
						pt.CFrame = cf * CFrame.new(0, 1.3, 0.3) * CFrame.Angles(-0.35, 0, 0)
					end
				end
			end
		end
	end)
end)
