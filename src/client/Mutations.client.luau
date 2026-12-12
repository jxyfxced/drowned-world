--!strict
-- Mutated creatures and mimic chests that feel alive (Config.MUTATIONS, Config.MIMIC_LIFE; MutationService decides who
-- is mutated; brother A 2026-12-12: "the chest with the tongue ... the top of the chest clanks a little bit, not fully
-- closes, cause the tongue and eyes are out"). Looks only, on each client; the server keeps every hit box and decision.
--   * Every revealed mimic is drawn as a small chest made of Big Lid's pieces (Rigs.CreatureParts BigLid) over its
--     server body (whose own look is hidden here only, LocalTransparencyModifier). The lid rests a little open (tongue
--     and eyes in the way), clanks down and bounces while it moves and now and then while it sits, snaps wide on a bite
--     (attribute Strike) and pops on a hit. Its eyes peek out of the gap and follow you; the tongue lolls.
--   * A creature with attribute Mutation gets that mutation's Look pieces (crab legs, a traffic cone, a trash can, a
--     jelly lamp, fins, a barnacle shell, a big claw, a mini chest, googly eyes), placed on its box (the model's
--     bounding box, measured once; birds: the server part; mimics: the chest), each with its own little life
--     (Anim: Skitter, Wobble, Rattle, Breathe, Pulse, Flap, Snap, Sway) and sounds; a green sparkle; its name pops
--     over it the first time you come close. Pieces fade when it is beaten (the gunk washes off).
--   * Remotes.Mutation "Seen" id: a toast (its notebook card just unlocked; ShipsLog Guide tab).
-- Works on top of whatever model the creature has (old parts, JointRig, Blender skins): it only follows the root.
-- One Heartbeat loop and one workspace:BulkMoveTo; only looks within Range of the camera are posed (half on LiteMode).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Toast = require(script.Parent:WaitForChild("Toast"))

local C = Config.MUTATIONS
local L = Config.MIMIC_LIFE
local LID_REST: number = Config.BIG_LID.LidRest
local GRAVITY = 900 -- degrees/s² pulling the lid down
local player = Players.LocalPlayer
local rng = Random.new()

local lookFolder = Instance.new("Folder")
lookFolder.Name = "MutationLooks"
lookFolder.Parent = workspace

-- Meshes ---------------------------------------------------------------------------------------------------------

type MeshSpec = { Id: string, Tex: string, Size: Vector3 }

local function meshSpec(name: string): MeshSpec?
	if string.sub(name, 1, 5) == "Part/" then
		local rest = string.sub(name, 6)
		local slash = string.find(rest, "/", 1, true)
		if not slash then
			return nil
		end
		local body = CreatureParts[string.sub(rest, 1, slash - 1)]
		local pieceName = string.sub(rest, slash + 1)
		if body then
			for _, p in body.Parts do
				if p.Name == pieceName then
					return { Id = p.Mesh, Tex = p.Tex, Size = p.Size }
				end
			end
		end
		return nil
	end
	local m = C.Meshes[name]
	if m and m.Id ~= "" then
		return { Id = "rbxassetid://" .. m.Id, Tex = "rbxassetid://" .. m.Tex, Size = m.Size }
	end
	return nil
end

local function plain(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Massless = true
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function meshPart(parent: Instance, name: string, spec: MeshSpec, scale: number): (Part, SpecialMesh)
	local p = plain(parent, name, spec.Size * scale, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	p.CastShadow = true
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.FileMesh
	m.MeshId = spec.Id
	m.TextureId = spec.Tex
	m.Scale = Vector3.one * scale
	m.Parent = p
	return p, m
end

-- Googly eyes ----------------------------------------------------------------------------------------------------

type Eye = { white: Part, pupil: Part, r: number, nextBlink: number }

local function makeEye(parent: Instance, diameter: number, color: Color3?): Eye
	-- plain white (Neon bloomed into a white blob in the bright day), a big dark pupil so you see where it looks
	local white = plain(parent, "Eye", Vector3.one * diameter, color or Color3.fromRGB(255, 252, 235), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	local pupil = plain(parent, "Pupil", Vector3.one * diameter * 0.58, Color3.fromRGB(25, 20, 35), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	return { white = white, pupil = pupil, r = diameter / 2, nextBlink = os.clock() + rng:NextNumber(2, 6) }
end

local function lookTarget(): Vector3?
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	return nil
end

-- Pose one eye at `at` (world CFrame of its middle); the pupil slides toward `target`. Blinks now and then.
local function poseEye(e: Eye, at: CFrame, target: Vector3?, t: number, parts: { BasePart }, cfs: { CFrame })
	local dir = if target then (target - at.Position) else at.LookVector
	if dir.Magnitude < 1e-3 then
		dir = at.LookVector
	end
	dir = dir.Unit
	-- keep the gaze mostly to the front half of the eye
	local fwd = at.LookVector
	if dir:Dot(fwd) < 0.2 then
		dir = (dir + fwd * (0.2 - dir:Dot(fwd) + 0.2)).Unit
	end
	local blink = t >= e.nextBlink and t < e.nextBlink + 0.13
	if t >= e.nextBlink + 0.13 then
		e.nextBlink = t + rng:NextNumber(2.5, 6)
	end
	table.insert(parts, e.white)
	table.insert(cfs, at)
	table.insert(parts, e.pupil)
	table.insert(cfs, if blink then at * CFrame.new(0, 0, 9e3) else CFrame.new(at.Position + dir * e.r * 0.6))
end

-- The mini chest (Big Lid's pieces) ------------------------------------------------------------------------------

local BL = CreatureParts.BigLid
local function blPiece(word: string): any
	for _, p in BL.Parts do
		if string.find(p.Name, word, 1, true) then
			return p
		end
	end
	return BL.Parts[1]
end
local CH_BODY, CH_LID, CH_TONGUE = blPiece("body"), blPiece("lid"), blPiece("tongue")

type Chest = {
	parts: { BasePart },
	body: BasePart,
	lid: BasePart,
	tongue: BasePart,
	lidRest: number, -- degrees the lid mesh was made open (Big Lid's pieces: LID_REST; the Blender chest: 0, made shut)
	tongueRot: CFrame,
	eyes: { Eye },
	bodyCentre: Vector3,
	bodySize: Vector3,
	hinge: Vector3,
	mouth: Vector3,
	restBody: CFrame,
	restLid: CFrame,
	tongueOff: Vector3,
	angle: number,
	vel: number,
	nextClank: number,
}

-- The realistic chest (realism pass a/realism-1; Config.MIMIC_LIFE.Blender): weathered planks, rusted iron straps,
-- a wet tongue; three rigid MeshParts (ChestBody, ChestLid made shut, ChestTongue) with one PBR SurfaceAppearance,
-- loaded by BlenderModels. Same life as before: this only swaps the pieces.
local function blenderChest(parent: Instance, width: number): Chest?
	local spec = (L :: any).Blender
	local f = spec and ReplicatedStorage:FindFirstChild("BlenderModels")
	local tm = f and f:FindFirstChild(spec.Model)
	local tb = tm and tm:FindFirstChild("ChestBody", true)
	local tl = tm and tm:FindFirstChild("ChestLid", true)
	local tt = tm and tm:FindFirstChild("ChestTongue", true)
	if not (tb and tl and tt and tb:IsA("BasePart") and tl:IsA("BasePart") and tt:IsA("BasePart")) then
		return nil
	end
	local s = width / tb.Size.X
	local function take(src: BasePart): BasePart
		local p = src:Clone()
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = true
		p.Massless = true
		p.Size = src.Size * s
		p.Parent = parent
		return p
	end
	local body, lid, tongue = take(tb), take(tl), take(tt)
	local bodyCentre = tb.Position * s
	local bodySize = tb.Size * s
	local mouth = spec.Mouth * s
	local eyes = { makeEye(parent, bodySize.X * 0.15, spec.EyeWhite), makeEye(parent, bodySize.X * 0.15, spec.EyeWhite) }
	for _, e in eyes do
		e.white.Reflectance = 0.12 -- wet
		e.pupil.Color = spec.Pupil
	end
	return {
		parts = { body, lid, tongue, eyes[1].white, eyes[1].pupil, eyes[2].white, eyes[2].pupil },
		body = body,
		lid = lid,
		tongue = tongue,
		lidRest = 0,
		tongueRot = tt.CFrame.Rotation,
		eyes = eyes,
		bodyCentre = bodyCentre,
		bodySize = bodySize,
		hinge = spec.Hinge * s,
		mouth = mouth,
		restBody = CFrame.new(bodyCentre) * tb.CFrame.Rotation,
		restLid = CFrame.new(tl.Position * s) * tl.CFrame.Rotation,
		tongueOff = tt.Position * s - mouth,
		angle = L.MinOpen,
		vel = 0,
		nextClank = os.clock() + rng:NextNumber(0.3, 1.5),
	}
end

local function makeChest(parent: Instance, width: number): Chest
	local real = blenderChest(parent, width)
	if real then
		return real
	end
	local s = width / CH_BODY.Size.X
	local function fromBottom(v: Vector3): Vector3
		return (v + Vector3.new(0, BL.Size.Y / 2, 0)) * s
	end
	local body = meshPart(parent, "ChestBody", { Id = CH_BODY.Mesh, Tex = CH_BODY.Tex, Size = CH_BODY.Size }, s)
	local lid = meshPart(parent, "ChestLid", { Id = CH_LID.Mesh, Tex = CH_LID.Tex, Size = CH_LID.Size }, s)
	local tongue = meshPart(parent, "ChestTongue", { Id = CH_TONGUE.Mesh, Tex = CH_TONGUE.Tex, Size = CH_TONGUE.Size }, s)
	for _, part in { body, lid } do -- the gold texture blooms to a yellow blob in bright sun: a touch darker
		local m = part:FindFirstChildOfClass("SpecialMesh")
		if m then
			m.VertexColor = Vector3.new(0.82, 0.78, 0.76)
		end
	end
	local bodyCentre = fromBottom(CH_BODY.At)
	local bodySize = CH_BODY.Size * s
	local mouth = bodyCentre + Vector3.new(0, bodySize.Y / 2, -bodySize.Z / 2 + bodySize.Z * 0.12)
	local eyes = { makeEye(parent, bodySize.X * 0.15), makeEye(parent, bodySize.X * 0.15) }
	return {
		parts = { body, lid, tongue, eyes[1].white, eyes[1].pupil, eyes[2].white, eyes[2].pupil },
		body = body,
		lid = lid,
		tongue = tongue,
		lidRest = LID_REST,
		tongueRot = CFrame.identity,
		eyes = eyes,
		bodyCentre = bodyCentre,
		bodySize = bodySize,
		hinge = bodyCentre + Vector3.new(0, bodySize.Y / 2, bodySize.Z / 2),
		mouth = mouth,
		restBody = CFrame.new(bodyCentre),
		restLid = CFrame.new(fromBottom(CH_LID.At)),
		tongueOff = fromBottom(CH_TONGUE.At) - mouth,
		angle = L.MinOpen,
		vel = 0,
		nextClank = os.clock() + rng:NextNumber(0.3, 1.5),
	}
end

-- Pop the lid up to about `degrees` open (it falls back by itself).
local function kick(ch: Chest, degrees: number)
	ch.vel = math.max(ch.vel, math.sqrt(2 * GRAVITY * math.max(degrees - ch.angle, 2)))
end

local lastClankSound = 0
-- Poses the chest at `home` (its bottom middle, -Z = front). Returns the CFrame of the top of the lid.
local function poseChest(ch: Chest, home: CFrame, t: number, dt: number, moving: boolean, target: Vector3?, parts: { BasePart }, cfs: { CFrame }): CFrame
	-- the lid: gravity down, a floor it never closes past (the tongue and the eyes), bounces, little kicks
	local floor = L.MinOpen + 2.5 * math.sin(t * 2.2)
	if t >= ch.nextClank then
		kick(ch, floor + L.Kick * (if moving then 0.7 else 1) * rng:NextNumber(0.7, 1.1))
		ch.nextClank = t + (if moving then L.StepEvery * rng:NextNumber(0.85, 1.2) else rng:NextNumber(L.Idle[1], L.Idle[2]))
	end
	ch.vel -= GRAVITY * dt
	ch.angle += ch.vel * dt
	if ch.angle <= floor then
		if ch.vel < -110 then
			local at = (home * CFrame.new(ch.mouth)).Position
			if t - lastClankSound > 0.12 and (at - workspace.CurrentCamera.CFrame.Position).Magnitude < 70 then
				lastClankSound = t
				Audio.Play("Clang", at, rng:NextNumber(1.5, 1.9))
			end
			ch.vel = -ch.vel * L.Bounce
		else
			ch.vel = 0
		end
		ch.angle = floor
	end
	local open = ch.angle
	local hingeCF = home * CFrame.new(ch.hinge)
	table.insert(parts, ch.body)
	table.insert(cfs, home * ch.restBody)
	table.insert(parts, ch.lid)
	table.insert(cfs, hingeCF * CFrame.Angles(math.rad(open - ch.lidRest), 0, 0) * CFrame.new(-ch.hinge) * ch.restLid)
	-- the tongue lolls out over the front, flaps a little more when the lid pops
	local flap = math.sin(t * 3.1) * 0.12 + math.rad(open - L.MinOpen) * 0.35
	table.insert(parts, ch.tongue)
	table.insert(cfs, home * CFrame.new(ch.mouth) * CFrame.Angles(flap, math.sin(t * 1.7) * 0.15, 0) * CFrame.new(ch.tongueOff) * ch.tongueRot)
	-- the eyes peek out of the gap under the lid (they ride up a little with it)
	local lift = math.rad(open) * 0.45
	for i, e in ch.eyes do
		local side = if i == 1 then -1 else 1
		local at = hingeCF * CFrame.Angles(lift, 0, 0) * CFrame.new(-ch.hinge)
			* CFrame.new(ch.mouth + Vector3.new(side * ch.bodySize.X * 0.2, e.r * 0.35, e.r * 0.4))
		poseEye(e, at, target, t, parts, cfs)
	end
	return hingeCF * CFrame.Angles(math.rad(open), 0, 0) * CFrame.new(0, ch.bodySize.Y * 0.3, -ch.bodySize.Z / 2)
end

-- Looks ----------------------------------------------------------------------------------------------------------

type Piece = { part: Part, mesh: SpecialMesh?, light: PointLight?, spec: any, scale: Vector3, height: number, phase: number, chest: Chest?, eyes: { Eye }? }

type Look = {
	target: Instance,
	anchor: BasePart,
	folder: Folder,
	isMimic: boolean,
	def: any?,
	chest: Chest?, -- a mimic's own chest
	pieces: { Piece },
	boxOff: CFrame,
	size: Vector3,
	lastPos: Vector3,
	speed: number,
	lastHp: number,
	hitAt: number,
	lastStrike: number,
	rattleAt: number,
	nextRattle: number,
	snapAt: number,
	nextSnap: number,
	tagShown: boolean,
	fade: number,
	fadeAt: number?,
	hidden: { BasePart },
	shown: boolean,
}

local looks: { [Instance]: Look } = {}

local function num(i: Instance, name: string, default: number): number
	local v = i:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function anchorOf(target: Instance): BasePart?
	if target:IsA("BasePart") then
		return target
	elseif target:IsA("Model") then
		return target.PrimaryPart
	end
	return nil
end

local MIMIC_HIDE = { CrateMesh = true, Lid = true, Mouth = true, Tooth = true, Eye = true, Body = true }

local function nameTag(look: Look, adornee: BasePart)
	local def = look.def
	if not def then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "MutantName"
	gui.Size = UDim2.fromOffset(220, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, look.size.Y * 0.5 + 2.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80
	gui.Adornee = adornee
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = C.Glow
	label.TextStrokeTransparency = 0.2
	label.Text = `{def.Icon} {def.Name}`
	label.Parent = gui
	gui.Parent = look.folder
end

local function sparkle(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "MutantSparkle"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(C.Glow)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.2)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Rate = 5
	e.Speed = NumberRange.new(0.6, 1.4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = part
end

local function buildPieces(look: Look)
	local def = look.def
	if not def then
		return
	end
	local base = if look.chest then look.chest.bodySize else look.size
	for i, spec in def.Look :: { any } do
		local phase = rng:NextNumber(0, 6.28)
		if spec.Chest then
			local ch = makeChest(look.folder, base.X * spec.Fit)
			table.insert(look.pieces, { part = ch.body, spec = spec, scale = Vector3.one, height = 0, phase = phase, chest = ch })
		elseif spec.Eyes then
			local d = base.X * spec.Fit
			local eyes = { makeEye(look.folder, d), makeEye(look.folder, d) }
			table.insert(look.pieces, { part = eyes[1].white, spec = spec, scale = Vector3.one, height = d, phase = phase, eyes = eyes })
		else
			local ms = meshSpec(spec.Mesh)
			if ms then
				local s = if spec.FitY then base.Y * spec.Fit / ms.Size.Y else base.X * spec.Fit / ms.Size.X
				local part, mesh = meshPart(look.folder, `Piece{i}`, ms, s)
				local stretch: Vector3 = spec.Stretch or Vector3.one
				mesh.Scale = Vector3.one * s * stretch
				part.Size = ms.Size * s * stretch
				local light: PointLight? = nil
				if spec.Light then
					local pl = Instance.new("PointLight")
					pl.Color = spec.Light
					pl.Range = 12
					pl.Brightness = 1.5
					pl.Parent = part
					light = pl
				end
				table.insert(look.pieces, { part = part, mesh = mesh, light = light, spec = spec, scale = Vector3.one * s * stretch, height = ms.Size.Y * s * stretch.Y, phase = phase })
			end
		end
	end
	local first = look.pieces[1]
	if first then
		sparkle(first.part)
		nameTag(look, first.part)
	end
end

local function makeLook(target: Instance, isMimic: boolean)
	local anchor = anchorOf(target)
	if not anchor or looks[target] then
		return
	end
	local id = target:GetAttribute("Mutation")
	local def = if typeof(id) == "string" then C.List[id] else nil
	local folder = Instance.new("Folder")
	folder.Name = target.Name
	local boxOff, size = CFrame.identity, anchor.Size
	if target:IsA("Model") and not isMimic then
		local cf, sz = target:GetBoundingBox()
		boxOff, size = anchor.CFrame:ToObjectSpace(cf), sz
	end
	local now = os.clock()
	local look: Look = {
		target = target,
		anchor = anchor,
		folder = folder,
		isMimic = isMimic,
		def = def,
		chest = nil,
		pieces = {},
		boxOff = boxOff,
		size = size,
		lastPos = anchor.Position,
		speed = 0,
		lastHp = num(target, "Health", 0),
		hitAt = -10,
		lastStrike = num(target, "Strike", 0),
		rattleAt = -10,
		nextRattle = now + rng:NextNumber(1, 4),
		snapAt = -10,
		nextSnap = now + rng:NextNumber(1, 3),
		tagShown = false,
		fade = 0,
		fadeAt = nil,
		hidden = {},
		shown = true,
	}
	if isMimic and L.Enabled then
		look.chest = makeChest(folder, L.Width)
		look.size = look.chest.bodySize
		for _, d in target:GetDescendants() do
			if d:IsA("BasePart") and MIMIC_HIDE[d.Name] then
				d.LocalTransparencyModifier = 1
				table.insert(look.hidden, d)
			end
		end
	end
	buildPieces(look)
	folder.Parent = lookFolder
	looks[target] = look
	target.Destroying:Once(function()
		looks[target] = nil
		folder:Destroy()
	end)
end

local function dropLook(target: Instance)
	local look = looks[target]
	if look then
		looks[target] = nil
		look.folder:Destroy()
	end
end

-- Anims: an offset from the piece's spot, and a scale.
local function animOf(look: Look, p: Piece, t: number): (CFrame, Vector3)
	local spec = p.spec
	local side = spec.Side or 1
	local hit = math.max(0, 1 - (t - look.hitAt) / 0.7)
	local a = spec.Anim
	if a == "Skitter" then
		if look.speed > 1 then
			return CFrame.new(0, math.abs(math.sin(t * 22 + p.phase)) * 0.12, 0) * CFrame.Angles(0, 0, side * math.sin(t * 22) * 0.22), Vector3.one
		end
		local tw = (t + p.phase) % 2.4
		return CFrame.Angles(0, 0, if tw < 0.3 then side * math.sin(tw * 40) * 0.15 else 0), Vector3.one
	elseif a == "Wobble" then
		local k = 1 + hit * 3
		return CFrame.Angles(math.sin(t * 2.6) * 0.07 * k, 0, math.sin(t * 2.1 + 1) * 0.09 * k), Vector3.one
	elseif a == "Rattle" then
		local r = t - look.rattleAt
		if r < 0.45 then
			local k = 1 - r / 0.45
			return CFrame.new(math.sin(t * 55) * 0.06 * k, math.abs(math.sin(t * 40)) * 0.08 * k, 0) * CFrame.Angles(0, 0, math.sin(t * 47) * 0.07 * k), Vector3.one
		end
		return CFrame.identity, Vector3.new(1, 1 + math.sin(t * 2) * 0.015, 1)
	elseif a == "Breathe" then
		local s = math.sin(t * 2.4 + p.phase)
		return CFrame.identity, Vector3.new(1 + s * 0.05, 1 + s * 0.07, 1 + s * 0.05)
	elseif a == "Pulse" then
		local s = math.sin(t * 3.2 + p.phase)
		if p.light then
			p.light.Brightness = 1.5 + s * 0.8
		end
		return CFrame.new(0, s * 0.08, 0), Vector3.new(1 + s * 0.08, 1 - s * 0.06, 1 + s * 0.08)
	elseif a == "Flap" then
		return CFrame.Angles(0, 0, side * math.sin(t * 7 + p.phase) * 0.35), Vector3.one
	elseif a == "Snap" then
		local s = t - look.snapAt
		local k = if s < 0.12 then s / 0.12 elseif s < 0.4 then 1 - (s - 0.12) / 0.28 else 0
		return CFrame.Angles(-k * 0.45, 0, math.sin(t * 1.5) * 0.05), Vector3.one
	elseif a == "Sway" then
		return CFrame.Angles(math.sin(t * 1.8 + p.phase) * 0.15, 0, math.sin(t * 1.3 + p.phase) * 0.12), Vector3.one
	end
	return CFrame.identity, Vector3.one
end

local function setFade(look: Look, f: number)
	if math.abs(f - look.fade) < 0.02 and f < 1 then
		return
	end
	look.fade = f
	for _, d in look.folder:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = f
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = f < 0.5
		elseif d:IsA("BillboardGui") and f > 0.5 then
			d.Enabled = false
		end
	end
end

local parts: { BasePart } = {}
local cfs: { CFrame } = {}

local function poseLook(look: Look, t: number, dt: number, target: Vector3?, camPos: Vector3)
	local tg = look.target
	local anchor = look.anchor
	local acf = anchor.CFrame
	-- how fast it moves (smoothed), hits, bites
	local moved = (Vector3.new(acf.Position.X, 0, acf.Position.Z) - Vector3.new(look.lastPos.X, 0, look.lastPos.Z)).Magnitude
	look.lastPos = acf.Position
	look.speed += ((moved / math.max(dt, 1e-3)) - look.speed) * math.min(1, dt * 6)
	local moving = look.speed > 1
	local hp = num(tg, "Health", look.lastHp)
	if hp < look.lastHp then
		look.hitAt = t
		if look.chest then
			kick(look.chest, L.HitOpen)
		end
	end
	look.lastHp = hp
	local strike = num(tg, "Strike", look.lastStrike)
	if strike ~= look.lastStrike then
		look.lastStrike = strike
		if look.chest then
			kick(look.chest, L.BiteOpen)
		end
	end
	-- beaten: the gunk washes off (mimics sink with their chest)
	local state = tg:GetAttribute("State")
	if (state == "Beaten" or (look.isMimic and hp <= 0)) and not look.fadeAt then
		look.fadeAt = t
	end
	if look.fadeAt then
		setFade(look, math.clamp((t - look.fadeAt) / (if look.isMimic then 1.1 else 0.6), 0, 1))
	end
	-- sounds now and then (only close by)
	local close = (acf.Position - camPos).Magnitude < 60
	if t >= look.nextRattle then
		look.rattleAt = t
		look.nextRattle = t + (if moving then rng:NextNumber(0.8, 1.6) else rng:NextNumber(2.5, 5))
		if close and look.def and look.fade < 0.5 then
			for _, p in look.pieces do
				if p.spec.Anim == "Rattle" then
					Audio.Play("Clang", p.part.Position, 2.1)
					break
				end
			end
		end
	end
	if t >= look.nextSnap then
		look.snapAt = t
		look.nextSnap = t + rng:NextNumber(1.8, 3.6)
		if close and look.def and look.fade < 0.5 then
			for _, p in look.pieces do
				if p.spec.Anim == "Snap" then
					Audio.Play("ClawSnap", p.part.Position)
					break
				end
			end
		end
	end
	-- the box everything sits on
	local boxCF: CFrame
	local lidTop: CFrame? = nil
	if look.chest then
		local home = acf * CFrame.new(0, -anchor.Size.Y / 2, 0)
		lidTop = poseChest(look.chest, home, t, dt, moving, target, parts, cfs)
		boxCF = home * CFrame.new(look.chest.bodyCentre)
	else
		boxCF = acf * look.boxOff
	end
	local half = look.size / 2
	for _, p in look.pieces do
		local spec = p.spec
		local off, sc = animOf(look, p, t)
		local spot: CFrame
		if spec.On == "lid" and lidTop then
			spot = lidTop * CFrame.new(0, p.height / 2 - 0.1, 0)
		else
			spot = boxCF * CFrame.new((spec.At or Vector3.zero) * half)
		end
		if spec.Rot then
			spot *= CFrame.Angles(math.rad(spec.Rot.X), math.rad(spec.Rot.Y), math.rad(spec.Rot.Z))
		end
		spot *= off
		if p.chest then
			local ch = p.chest
			poseChest(ch, spot * CFrame.new(0, -ch.bodySize.Y * 0.35, 0), t, dt, moving, target, parts, cfs)
		elseif p.eyes then
			for i, e in p.eyes do
				local sideX = (if i == 1 then -1 else 1) * p.height * 0.62
				poseEye(e, spot * CFrame.new(sideX, 0, 0), target, t, parts, cfs)
			end
		else
			if p.mesh then
				p.mesh.Scale = p.scale * sc
			end
			table.insert(parts, p.part)
			table.insert(cfs, spot)
		end
	end
	-- its name pops up the first time you come close
	if look.def and not look.tagShown and target and (target - acf.Position).Magnitude < 40 then
		look.tagShown = true
		local gui = look.folder:FindFirstChild("MutantName")
		if gui and gui:IsA("BillboardGui") then
			gui.Enabled = true
			task.delay(3.5, function()
				gui.Enabled = false
			end)
		end
	end
end

-- Who gets a look ------------------------------------------------------------------------------------------------

local FOLDERS = { "Mimics", "Mutants", "Iguanas", "Birds" }

local function wants(child: Instance, folderName: string): boolean
	if folderName == "Mimics" then
		return child:IsA("Model") and child:GetAttribute("Revealed") == true
	end
	return typeof(child:GetAttribute("Mutation")) == "string"
end

local function scan()
	for _, name in FOLDERS do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, child in f:GetChildren() do
				if not looks[child] and wants(child, name) then
					makeLook(child, name == "Mimics")
				end
			end
		end
	end
	for target in looks do
		if not target.Parent then
			dropLook(target)
		end
	end
end

local scanAt = 0
RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	if t >= scanAt then
		scanAt = t + 0.3
		scan()
	end
	local camPos = workspace.CurrentCamera.CFrame.Position
	local range = C.Range * (if workspace:GetAttribute("LiteMode") == true then 0.5 else 1)
	local target = lookTarget()
	table.clear(parts)
	table.clear(cfs)
	for _, look in looks do
		local near = (look.anchor.Position - camPos).Magnitude <= range
		if near ~= look.shown then
			look.shown = near
			look.folder.Parent = if near then lookFolder else nil
			for _, part in look.hidden do -- far away the server's own look shows again
				part.LocalTransparencyModifier = if near then 1 else 0
			end
		end
		if near then
			poseLook(look, t, dt, target, camPos)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- A new card in the notebook ------------------------------------------------------------------------------------

task.spawn(function()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Mutation", 60)
	if remote and remote:IsA("RemoteEvent") then
		remote.OnClientEvent:Connect(function(kind: any, id: any)
			local def = if kind == "Seen" and typeof(id) == "string" then C.List[id] else nil
			if def then
				Audio.Play("Sparkle")
				Toast.Queue(`📖 New mutant! {def.Icon} {def.Name}`, 2.5, C.Glow)
			end
		end)
	end
end)
