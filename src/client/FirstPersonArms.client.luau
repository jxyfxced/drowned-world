--!strict
-- First-person life (brother A 2026-12-12: "i want first person to have its own realistic movements not stiff any
-- boring always showing things like boat handle fighting animations seeing hands"). Config.FP_VIEW.
--  * Your own arms in front of the camera: copies of your avatar's arm and hand parts (skin colour, shirt sleeves) in
--    a model inside the camera, so only this screen has them (nothing is sent to the server, nobody else sees them).
--    What you hold (weapon, axe, net, gun, medkit; the server's HeldWeapon / HeldTool / MedkitInHand) is copied into
--    the hand too. Your real arms and held things are hidden on this screen only while it shows (CameraView's
--    FirstPersonBody still shows legs and body when you look down). Third person is left alone.
--  * The arms reach for a hold spot (two-bone reach, elbows down and out) and every move is a spring or an eased
--    curve, so nothing snaps: holds per tool (Config.FP_VIEW.Poses), boat controls (tiller / handlebars / wheel that
--    turn with your steering, brace on boost and bumps), swim strokes, hand-over-hand climbing, carrying, binoculars.
--  * Actions (ActionAnims.OnAction and a few attributes): weapon swings and each combo move with wind-up, strike and
--    follow-through (a hit that lands freezes it for a blink, CombatFeel's hit-stop), dodge-roll tuck, gun kick on
--    every shot, net throw, rod cast and reel, hammering, eating and drinking to the mouth, crafting / medkit at the
--    chest, the grab reach. Getting hit jolts the arms.
--  * Camera life: walk / run bob, strafe roll, landing dip, idle breathing, roll with a boat's rock and hard turns,
--    a tumble dip on the roll, a gun kick. Calm view (Roblox's "Reduce motion" setting, or FP_VIEW.LessMotion): the
--    camera keeps only CalmScale of that; the hands still move.
-- Cheap: ~8-20 anchored parts moved with one BulkMoveTo per frame, nothing at all in third person.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local HelmLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HelmLook"))

local V = Config.FP_VIEW
local CF = Config.COMBAT_FEEL
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

if not V.Enabled then
	return
end

local rad = math.rad
local clamp = math.clamp
local rng = Random.new()

local function calm(): boolean
	if V.LessMotion then
		return true
	end
	local ok, on = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and on == true
end

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- The hand's rest turn in camera space: fingers forward, the back of the fist (its front, -Z) up.
local HAND_BASE = CFrame.fromMatrix(Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, -1, 0))
local function handRot(r: Vector3): CFrame -- r = (pitch, yaw, roll) degrees in camera space
	return CFrame.fromEulerAnglesYXZ(rad(r.X), rad(r.Y), rad(r.Z)) * HAND_BASE
end

-- Springs ---------------------------------------------------------------------------------------------------------
type Spring = { x: Vector3, v: Vector3 }
local function spring(x: Vector3?): Spring
	return { x = x or Vector3.zero, v = Vector3.zero }
end
local function stepSpring(s: Spring, target: Vector3, w: number, z: number, dt: number)
	local n = math.max(1, math.ceil(dt * 120)) -- small steps: the same feel at 30 or 144 fps
	local h = dt / n
	for _ = 1, n do
		s.v += ((target - s.x) * (w * w) - s.v * (2 * z * w)) * h
		s.x += s.v * h
	end
end

-- Hands: a hold spring (moves between holds), a jolt spring (kicks, hits, bumps) for place and turn.
type Hand = { pos: Spring, rot: Spring, jpos: Spring, jrot: Spring }
local function newHand(p: Vector3, r: Vector3): Hand
	return { pos = spring(p), rot = spring(r), jpos = spring(), jrot = spring() }
end
local P = V.Poses
local right = newHand(P.Empty.R - Vector3.new(0, 1, 0), P.Empty.Rr) -- starts low: it rises into view
local left = newHand(P.Empty.L - Vector3.new(0, 1, 0), P.Empty.Lr)
local sway = spring()
local camKick = spring() -- (pitch, yaw, roll) degrees
local camDip = spring() -- y studs
local boatRoll = spring()

local function jolt(h: Hand, dp: Vector3, dr: Vector3)
	h.jpos.v += dp
	h.jrot.v += dr
end

-- Actions: key poses over time (deltas from the hold, or absolute spots with A/AL) -------------------------------
type Key = { t: number, r: Vector3?, rr: Vector3?, l: Vector3?, lr: Vector3?, A: Vector3?, AL: Vector3?, e: string? }
type Act = { name: string, keys: { Key }?, fn: ((number, number) -> (Vector3, Vector3, Vector3, Vector3))?, len: number, time: number, scale: number }
local act: Act? = nil
local hitStopUntil = 0
local Z3 = Vector3.zero

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local SLASH = {
	{ t = 0.3, r = v(0.3, 0.32, 0.28), rr = v(35, -25, -40), l = v(-0.05, -0.06, 0.12) },
	{ t = 0.5, e = "out", r = v(-0.78, -0.32, -0.3), rr = v(-70, 35, 55), l = v(0.1, 0, -0.06) },
	{ t = 0.72, r = v(-0.62, -0.38, -0.12), rr = v(-60, 30, 50), l = v(0.06, 0, -0.02) },
}
local BACKHAND = {
	{ t = 0.3, r = v(-0.55, 0.26, 0.16), rr = v(30, 35, 45), l = v(-0.12, -0.08, 0.1) },
	{ t = 0.5, e = "out", r = v(0.38, -0.3, -0.3), rr = v(-70, -30, -50), l = v(0.04, 0, -0.04) },
	{ t = 0.72, r = v(0.3, -0.36, -0.12), rr = v(-60, -25, -45) },
}
local SWINGS: { [string]: { Key } } = {
	Slash = SLASH,
	Back = BACKHAND,
	Smash = {
		{ t = 0.35, r = v(-0.05, 0.6, 0.35), rr = v(60, 0, 0), l = v(0.1, 0.25, 0.1), lr = v(30, 0, 0) },
		{ t = 0.55, e = "out", r = v(-0.18, -0.48, -0.36), rr = v(-88, 0, 10), l = v(0.05, -0.2, -0.2) },
		{ t = 0.78, r = v(-0.15, -0.5, -0.25), rr = v(-80, 0, 10) },
	},
	Poke = {
		{ t = 0.3, r = v(0.05, 0.04, 0.3), rr = v(-80, 0, 0) },
		{ t = 0.5, e = "out", r = v(-0.22, 0.14, -0.62), rr = v(-88, 0, 0), l = v(0, 0, 0.1) },
		{ t = 0.7, r = v(-0.18, 0.1, -0.5), rr = v(-85, 0, 0) },
	},
	Sweep = {
		{ t = 0.3, r = v(0.5, 0.05, 0.2), rr = v(-60, -50, -70), l = v(-0.05, 0, 0.1) },
		{ t = 0.55, e = "out", r = v(-1.05, -0.12, -0.3), rr = v(-60, 60, 80) },
		{ t = 0.78, r = v(-0.9, -0.2, -0.15), rr = v(-55, 55, 75) },
	},
	Cross = {
		{ t = 0.16, r = v(0.3, 0.3, 0.2), rr = v(35, -25, -40) },
		{ t = 0.34, e = "out", r = v(-0.6, -0.3, -0.3), rr = v(-70, 35, 55) },
		{ t = 0.54, r = v(-0.3, 0.25, 0.15), rr = v(30, 35, 45) },
		{ t = 0.72, e = "out", r = v(0.35, -0.3, -0.3), rr = v(-70, -30, -50) },
	},
}
SWINGS.Lunge = SWINGS.Poke
SWINGS.Spin = SWINGS.Sweep
local SWING_LEN: { [string]: number } = { Slash = 0.46, Back = 0.46, Smash = 0.58, Poke = 0.38, Lunge = 0.5, Sweep = 0.6, Spin = 0.6, Cross = 0.5 }

local MOUTH = v(0.06, -0.42, -0.55)
local CHEST_R, CHEST_L = v(0.2, -0.7, -0.95), v(-0.2, -0.7, -0.95)
local ACTS: { [string]: { keys: { Key }, len: number } } = {
	Throw = { len = 0.8, keys = {
		{ t = 0.35, r = v(0.1, 0.55, 0.45), rr = v(70, 0, 0), l = v(0.2, 0.2, -0.25) },
		{ t = 0.55, e = "out", r = v(-0.15, 0.25, -0.55), rr = v(-60, 0, 0), l = v(0.05, 0, 0.05) },
		{ t = 0.8, r = v(-0.05, 0, -0.2), rr = v(-30, 0, 0) },
	} },
	Cast = { len = 0.9, keys = {
		{ t = 0.35, r = v(-0.15, 0.45, 0.35), rr = v(75, 0, 0), l = v(0.35, 0.3, 0.3), lr = v(60, 0, 0) },
		{ t = 0.55, e = "out", r = v(-0.1, 0.2, -0.45), rr = v(-50, 0, 0), l = v(0.3, 0.1, -0.35), lr = v(-40, 0, 0) },
		{ t = 0.8, r = v(-0.05, 0.05, -0.2), rr = v(-25, 0, 0), l = v(0.2, 0, -0.1) },
	} },
	Hammer = { len = 0.85, keys = {
		{ t = 0.18, r = v(0, 0.45, 0.25), rr = v(60, 0, 0) },
		{ t = 0.3, e = "out", r = v(0, -0.22, -0.15), rr = v(-45, 0, 0) },
		{ t = 0.5, r = v(0, 0.4, 0.2), rr = v(55, 0, 0) },
		{ t = 0.62, e = "out", r = v(0, -0.22, -0.15), rr = v(-45, 0, 0) },
		{ t = 0.82, r = v(0, -0.05, 0), rr = v(-10, 0, 0) },
	} },
	Eat = { len = 1.5, keys = {
		{ t = 0.22, A = MOUTH, rr = v(40, 45, 0) },
		{ t = 0.36, A = MOUTH + v(0, 0.04, 0.05), rr = v(45, 45, 0) },
		{ t = 0.5, A = MOUTH, rr = v(40, 45, 0) },
		{ t = 0.64, A = MOUTH + v(0, 0.04, 0.05), rr = v(45, 45, 0) },
		{ t = 0.78, A = MOUTH, rr = v(40, 45, 0) },
	} },
	Drink = { len = 1.5, keys = {
		{ t = 0.22, A = MOUTH + v(0.04, 0, 0), rr = v(15, 45, 0) },
		{ t = 0.42, A = MOUTH + v(0.04, 0.05, 0.04), rr = v(85, 45, 0) },
		{ t = 0.75, A = MOUTH + v(0.04, 0.05, 0.04), rr = v(85, 45, 0) },
	} },
	Craft = { len = 1.3, keys = {
		{ t = 0.2, A = CHEST_R, rr = v(-20, 35, -40), AL = CHEST_L, lr = v(-20, -35, 40) },
		{ t = 0.35, A = CHEST_R + v(0.05, 0.06, 0), rr = v(-35, 30, -50), AL = CHEST_L + v(-0.03, -0.03, 0), lr = v(-10, -35, 30) },
		{ t = 0.5, A = CHEST_R + v(-0.04, -0.03, 0), rr = v(-10, 40, -30), AL = CHEST_L + v(0.04, 0.05, 0), lr = v(-30, -30, 50) },
		{ t = 0.65, A = CHEST_R + v(0.05, 0.06, 0), rr = v(-35, 30, -50), AL = CHEST_L + v(-0.03, -0.03, 0), lr = v(-10, -35, 30) },
		{ t = 0.8, A = CHEST_R, rr = v(-20, 35, -40), AL = CHEST_L, lr = v(-20, -35, 40) },
	} },
	StimUp = { len = 1.1, keys = {
		{ t = 0.3, e = "out", A = v(0.45, -0.1, -1.15), rr = v(70, 0, 20) },
		{ t = 0.7, A = v(0.45, -0.05, -1.15), rr = v(70, 0, 20) },
	} },
	Grab = { len = 0.4, keys = {
		{ t = 0.45, e = "out", r = v(-0.12, 0.18, -0.45), rr = v(-20, 0, 0), l = v(0.12, 0.18, -0.45), lr = v(-20, 0, 0) },
	} },
	Brace = { len = 0.7, keys = {
		{ t = 0.2, e = "out", r = v(-0.04, -0.08, 0.18), l = v(0.04, -0.08, 0.18) },
		{ t = 0.6, r = v(-0.03, -0.05, 0.12), l = v(0.03, -0.05, 0.12) },
	} },
}
ACTS.Heal = ACTS.Craft

-- Reel: the right hand cranks small circles, the left pulls back on the rod.
local function reelFn(t: number, _len: number): (Vector3, Vector3, Vector3, Vector3)
	local fade = math.sin(math.pi * t)
	local a = t * 2 * math.pi * 3
	return v(0, 0.12 * math.sin(a), 0.12 * math.cos(a)) * fade, v(25 * math.sin(a), 0, 0) * fade,
		v(0.05, 0.08, 0.22) * fade, v(30, 0, 0) * fade
end

local rollDir = -1
local function rollFn(t: number, _len: number): (Vector3, Vector3, Vector3, Vector3)
	local k = math.sin(math.pi * clamp(t * 1.2, 0, 1))
	return v(-0.3, 0.2, 0.35) * k, v(60, 30, -30) * k, v(0.3, 0.2, 0.35) * k, v(60, -30, 30) * k
end

-- the current action's offsets at local time t (0..1)
local function evalKeys(keys: { Key }, t: number, baseR: Vector3, baseL: Vector3, s: number): (Vector3, Vector3, Vector3, Vector3)
	local function at(k: Key?): (Vector3, Vector3, Vector3, Vector3)
		if not k then
			return Z3, Z3, Z3, Z3
		end
		local r = if k.A then k.A - baseR else (k.r or Z3) * s
		local l = if k.AL then k.AL - baseL else (k.l or Z3) * s
		return r, (k.rr or Z3) * s, l, (k.lr or Z3) * s
	end
	local prevT, prev = 0, nil :: Key?
	for _, k in keys do
		if t <= k.t then
			local x = (t - prevT) / math.max(1e-3, k.t - prevT)
			local e = if k.e == "out" then 1 - (1 - x) ^ 3 else smooth(x)
			local r0, rr0, l0, lr0 = at(prev)
			local r1, rr1, l1, lr1 = at(k)
			return r0:Lerp(r1, e), rr0:Lerp(rr1, e), l0:Lerp(l1, e), lr0:Lerp(lr1, e)
		end
		prevT, prev = k.t, k
	end
	local x = smooth((t - prevT) / math.max(1e-3, 1 - prevT))
	local r0, rr0, l0, lr0 = at(prev)
	return r0:Lerp(Z3, x), rr0:Lerp(Z3, x), l0:Lerp(Z3, x), lr0:Lerp(Z3, x)
end

local lastR, lastRr, lastL, lastLr = Z3, Z3, Z3, Z3 -- the action's offsets last frame (handed to the springs)
local function start(name: string, keys: { Key }?, fn: ((number, number) -> (Vector3, Vector3, Vector3, Vector3))?, len: number, scale: number?)
	-- whatever the old action was doing becomes where the springs start, so the new one never snaps
	right.pos.x += lastR
	right.rot.x += lastRr
	left.pos.x += lastL
	left.rot.x += lastLr
	lastR, lastRr, lastL, lastLr = Z3, Z3, Z3, Z3
	act = { name = name, keys = keys, fn = fn, len = math.max(0.1, len), time = 0, scale = scale or 1 }
end

-- The view-model ---------------------------------------------------------------------------------------------------
type Arm = {
	upper: BasePart?, lower: BasePart?, hand: BasePart,
	sh: Vector3, elU: Vector3, elL: Vector3, wrL: Vector3, wrH: Vector3, lenU: number, lenL: number,
	palm: BasePart?, thumb: BasePart?,
	fingers: { BasePart }?, -- four curled fingers, shown round a grip (boat controls)
}
-- hang = it hangs straight down from the fist (the net bundle): it keeps hanging down here too, not out forward
-- corr = an extra turn round the fist so a blade / handle points along Config HeldAim (forward and out, not up the middle)
type Held = { src: Instance, anchor: string, rel: CFrame, parts: { BasePart }, offs: { CFrame }, hang: number?, corr: CFrame, joint: JointInstance?, c1: CFrame?, sc: number }

local vm: Model? = nil
local arms: { R: Arm?, L: Arm? } = { R = nil, L = nil }
local vmParts: { [string]: BasePart } = {}
local helds: { [Instance]: Held } = {}
local builtFor: Model? = nil
local dirty = true
local helmParts: { [string]: { HelmLook.Piece } } = {} -- per helm kind + boat: the boat's own controls (HelmLook)
local food: Part? = nil
local bottle: Part? = nil
local bino: { BasePart } = {}

local ARM_NAMES = { "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "Right Arm", "Left Arm" }
local IS_ARM: { [string]: boolean } = {}
for _, n in ARM_NAMES do
	IS_ARM[n] = true
end
local HELD_NAMES: { [string]: boolean } = { HeldWeapon = true, HeldTool = true, MedkitInHand = true }

local function quiet(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.LocalTransparencyModifier = 0
end

local function bit(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	quiet(p)
	return p
end

local function attPos(part: Instance?, name: string, fallback: Vector3): Vector3
	local a = part and part:FindFirstChild(name)
	if a and a:IsA("Attachment") then
		return a.Position * (if part and part.Name:find("Hand") then V.HandScale else V.ArmScale)
	end
	return fallback
end

-- an arm part of the character copy (build): anchored, no collisions, never hidden, smaller than life so it sits in
-- the lower corners instead of filling the screen: arms shorter and thinner, hands a little less (they're the point)
local function copyPart(p: BasePart): BasePart
	quiet(p)
	if p.Name:find("Hand") then
		p.Size *= V.HandScale
	else
		p.Size *= Vector3.new(V.ArmThick, V.ArmScale, V.ArmThick)
	end
	return p
end

-- A rounder fist over the avatar's hand: a palm and a thumb in its skin colour (brother A 2026-12-12: the raw hand
-- block read as a box). Ellipsoids, so they look soft at any size.
local function softBit(name: string, size: Vector3, color: Color3, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	quiet(p)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	p.Parent = parent
	return p
end

local function clearVm()
	if vm then
		vm:Destroy()
	end
	vm = nil
	arms.R, arms.L = nil, nil
	table.clear(vmParts)
	table.clear(helds)
	table.clear(helmParts)
	table.clear(bino)
	food, bottle = nil, nil
end

local function buildArm(char: Model, side: string, model: Model): Arm?
	local hand = char:FindFirstChild(side .. "Hand")
	local lower = char:FindFirstChild(side .. "LowerArm")
	local upper = char:FindFirstChild(side .. "UpperArm")
	if hand and lower and upper and hand:IsA("BasePart") and lower:IsA("BasePart") and upper:IsA("BasePart") then
		local a: Arm = {
			upper = copyPart(upper), lower = copyPart(lower), hand = copyPart(hand),
			sh = attPos(upper, side .. "ShoulderRigAttachment", Vector3.new(0, upper.Size.Y * 0.4, 0)),
			elU = attPos(upper, side .. "ElbowRigAttachment", Vector3.new(0, -upper.Size.Y * 0.4, 0)),
			elL = attPos(lower, side .. "ElbowRigAttachment", Vector3.new(0, lower.Size.Y * 0.4, 0)),
			wrL = attPos(lower, side .. "WristRigAttachment", Vector3.new(0, -lower.Size.Y * 0.45, 0)),
			wrH = attPos(hand, side .. "WristRigAttachment", Vector3.new(0, hand.Size.Y * 0.4, 0)),
			lenU = 1, lenL = 1,
		}
		a.lenU = (a.elU - a.sh).Magnitude
		a.lenL = (a.wrL - a.elL).Magnitude
		for _, p in { a.upper, a.lower, a.hand } :: { BasePart } do
			p.Parent = model
			vmParts[p.Name] = p
		end
		local hs = a.hand.Size
		a.palm = softBit(side .. "Palm", Vector3.new(hs.X * 1.2, hs.Y * 1.35, hs.Z * 1.15), a.hand.Color, model)
		a.thumb = softBit(side .. "Thumb", Vector3.new(hs.X * 0.38, hs.Y * 0.75, hs.Z * 0.38), a.hand.Color, model)
		local fingers = {}
		for i = 1, 4 do
			local f = softBit(side .. "Finger" .. i, Vector3.new(hs.X * 0.27, hs.X * 0.5, hs.X * 0.32), a.hand.Color, model)
			f.LocalTransparencyModifier = 1
			table.insert(fingers, f)
		end
		a.fingers = fingers
		return a
	end
	local whole = char:FindFirstChild(side .. " Arm") -- R6: one block from shoulder to fist
	if whole and whole:IsA("BasePart") then
		local h = copyPart(whole)
		h.Parent = model
		vmParts[h.Name] = h
		return {
			upper = nil, lower = nil, hand = h,
			sh = Vector3.zero, elU = Vector3.zero, elL = Vector3.zero, wrL = Vector3.zero,
			wrH = Vector3.new(0, -whole.Size.Y * 0.3, 0), lenU = 0, lenL = 0,
		}
	end
	return nil
end

-- the boat controls: the boat's own handlebar / wheel / tiller (HelmLook, the same look the boat has outside),
-- built once per kind and boat when first needed
local function helmOf(key: string, kind: string, boat: string?): { HelmLook.Piece }
	local list = helmParts[key]
	if list or not vm then
		return list or {}
	end
	list = HelmLook.Pieces(kind, boat)
	for _, pc in list do
		quiet(pc.part)
		pc.part.Parent = vm
	end
	helmParts[key] = list
	return list
end

local heldRebuildSeq: { [Instance]: number } = {}

local function removeHeld(item: Instance)
	heldRebuildSeq[item] = nil
	local h = helds[item]
	if not h then
		return
	end
	helds[item] = nil
	if h.parts[1] then
		local top: Instance = h.parts[1]
		while top.Parent and top.Parent ~= vm do
			top = top.Parent
		end
		top:Destroy()
	end
end

local function partOffsetFromWelds(root: BasePart, s: BasePart): CFrame
	if s == root then
		return CFrame.identity
	end
	local function check(w: Instance): CFrame?
		if not w:IsA("JointInstance") then
			return nil
		end
		if w.Part0 == root and w.Part1 == s then
			return w.C0 * w.C1:Inverse()
		elseif w.Part1 == root and w.Part0 == s then
			return w.C1 * w.C0:Inverse()
		end
		return nil
	end
	for _, c in s:GetChildren() do
		local cf = check(c)
		if cf then
			return cf
		end
	end
	for _, c in root:GetChildren() do
		local cf = check(c)
		if cf then
			return cf
		end
	end
	return root.CFrame:ToObjectSpace(s.CFrame)
end

local function addHeld(item: Instance, replace: boolean?)
	if not vm then
		return
	end
	if helds[item] then
		if not replace then
			return
		end
		removeHeld(item)
	end
	local root = if item:IsA("BasePart") then item elseif item:IsA("Model") then (item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)) else nil
	if not root then
		return
	end
	-- the joint that holds it to the arm: prefer HandGrip and read rest C1 (BaseC1) so recoil never bakes into rel
	local char = player.Character
	local anchor: BasePart? = nil
	local rel: CFrame? = nil
	local joint: JointInstance? = nil
	local baseC1: CFrame? = nil
	local function tryJoint(d: Instance): boolean
		if d:IsA("JointInstance") then
			local p0, p1 = d.Part0, d.Part1
			if p0 and p1 and char and p0:IsDescendantOf(char) and not p0:IsDescendantOf(item) and IS_ARM[p0.Name] then
				local restC1 = d:GetAttribute("BaseC1")
				local c1 = if typeof(restC1) == "CFrame" then restC1 else d.C1
				local tail = if p1 == root then CFrame.identity else partOffsetFromWelds(p1, root)
				anchor = p0
				joint = d
				baseC1 = c1
				rel = d.C0 * c1:Inverse() * tail
				return true
			elseif p0 and p1 and char and p1:IsDescendantOf(char) and not p1:IsDescendantOf(item) and IS_ARM[p1.Name] then
				local restC1 = d:GetAttribute("BaseC1")
				local c1 = if typeof(restC1) == "CFrame" then restC1 else d.C1
				local tail = if p0 == root then CFrame.identity else partOffsetFromWelds(p0, root)
				anchor = p1
				joint = d
				baseC1 = c1
				rel = c1 * d.C0:Inverse() * tail
				return true
			end
		elseif d:IsA("WeldConstraint") then
			local p0, p1 = d.Part0, d.Part1
			for _, p in { p0, p1 } do
				if p and char and p:IsDescendantOf(char) and not p:IsDescendantOf(item) and IS_ARM[p.Name] then
					anchor = p
					rel = p.CFrame:ToObjectSpace(root.CFrame)
					return true
				end
			end
		end
		return false
	end
	local handGrip = item:FindFirstChild("HandGrip", true)
	if not (handGrip and tryJoint(handGrip)) then
		for _, d in item:GetDescendants() do
			if tryJoint(d) then
				break
			end
		end
	end
	if not anchor or not rel or not vmParts[anchor.Name] then
		return
	end
	local isGun = item:GetAttribute("Tool") == "Gun" or item:GetAttribute("Gun") ~= nil
	local isBlaster = item:GetAttribute("Gun") == "AlienBlaster"
	-- a bundle that sits loose under the fist (the net) is held up in view, so it is shrunk more (Config HeldBundle)
	local bundle = not isGun and rel.LookVector:Dot(Vector3.new(0, 0, -1)) > 0.99 and rel.Position.Y < 0
	local sc = if bundle then V.HeldBundle elseif isBlaster then V.HeldScale * 0.78 else V.HeldScale
	local copy = item:Clone()
	local copyRootInst: Instance? = if copy:IsA("BasePart") then copy
		elseif copy:IsA("Model") then (copy.PrimaryPart or copy:FindFirstChild(root.Name, true) or copy:FindFirstChildWhichIsA("BasePart", true))
		else nil
	if not copyRootInst or not copyRootInst:IsA("BasePart") then
		copy:Destroy()
		return
	end
	local copyRoot: BasePart = copyRootInst
	copy:SetAttribute("FPScale", sc)
	local parts: { BasePart } = {}
	local offs: { CFrame } = {}
	local all = copy:GetDescendants()
	table.insert(all, copy)
	-- Pass 1: read each part's exact offset from copyRoot BEFORE destroying joints/welds or scaling
	for _, d in all do
		if d:IsA("BasePart") then
			local o = if d == copyRoot then CFrame.identity else partOffsetFromWelds(copyRoot, d)
			if isBlaster and (d.Name == "Eye1" or d.Name == "Eye2") then
				o = CFrame.new(o.Position) -- strip any live third-person eye look angle
			elseif isBlaster and (d.Name == "Goo" or d.Name == "Antenna" or d.Name == "AntennaTip" or d.Name == "GunMesh" or d.Name == "Shell" or d.Name:sub(1, 5) == "Head_") then
				d:SetAttribute("BaseLocalCF", o)
			end
			table.insert(parts, d)
			table.insert(offs, o.Rotation + o.Position * sc)
		end
	end
	-- Pass 2: quiet, scale sizes/meshes/attachments, and strip joints/welds/scripts
	for _, d in all do
		if d:IsA("BasePart") then
			quiet(d)
			d.Size *= sc
			-- Never inherit 3rd-person BlorpBaseSize onto the 1P viewmodel clone, else AlienBlasterFace resets it to full size and swallows Eye1/Eye2!
			if d:GetAttribute("BlorpBaseSize") ~= nil then
				d:SetAttribute("BlorpBaseSize", d.Size)
			end
		elseif d:IsA("SpecialMesh") then
			d.Scale *= sc
		elseif d:IsA("Attachment") then
			d.Position *= sc
		elseif d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then
			d:Destroy()
		end
	end
	copy.Parent = vm
	local hang = if bundle then root.Size.Y / 2 * sc else nil
	local relS = rel.Rotation + rel.Position * sc
	-- Point it along HeldAim (boss 2026-12-12: "the knife points straight up through the middle of the screen"): the
	-- farthest corner from the fist is its tip; turn round the fist so the tip lies along the aim at the Melee hold.
	local corr = CFrame.identity
	if not bundle and not isGun and (V.HeldTilt or 0) > 0 then
		local tip = Vector3.zero
		for idx, p in parts do
			local cf = relS * offs[idx]
			local h = p.Size / 2
			for _, s in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
				local c = cf * (h * s)
				if c.Magnitude > tip.Magnitude then
					tip = c
				end
			end
		end
		if tip.Magnitude > 0.2 then
			local leftHand = anchor.Name:find("Left") ~= nil
			local aim = V.HeldAim * (if leftHand then Vector3.new(-1, 1, 1) else Vector3.one)
			local rest = handRot(if leftHand then P.Melee.Lr else P.Melee.Rr)
			local want = rest:VectorToObjectSpace(aim.Unit)
			local from = tip.Unit
			local axis = from:Cross(want)
			local ang = math.acos(clamp(from:Dot(want), -1, 1)) * V.HeldTilt
			if axis.Magnitude > 1e-3 then
				corr = CFrame.fromAxisAngle(axis.Unit, ang)
			end
		end
	end
	helds[item] = { src = item, anchor = anchor.Name, rel = relS, parts = parts, offs = offs, hang = hang, corr = corr,
		joint = joint, c1 = baseC1, sc = sc }
end

local BUNDLE_TURN: Vector3 = V.HeldBundleTurn or Vector3.new(160, -20, -25) -- how the net bundle leans (pitch, yaw, roll)
local realHidden: { BasePart } = {} -- the real arms and held things, hidden on this screen in first person
local KEEP_SHOWN: { [string]: boolean } = {
	LowerTorso = true, LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
	RightUpperLeg = true, RightLowerLeg = true, RightFoot = true, ["Left Leg"] = true, ["Right Leg"] = true,
}
local function collectHidden(char: Model)
	table.clear(realHidden)
	-- Only the legs and hips stay (you see them looking down). The chest, the worn backpack and anything else on the
	-- upper body sat right at the eyes: big dark or coloured blocks over the bottom of the screen.
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and not KEEP_SHOWN[d.Name] and d.Name ~= "HumanoidRootPart" then
			table.insert(realHidden, d)
		end
	end
end

local function scheduleHeld(char: Model, item: Instance, delaySec: number?)
	local seq = (heldRebuildSeq[item] or 0) + 1
	heldRebuildSeq[item] = seq
	task.delay(delaySec or 0.04, function()
		if heldRebuildSeq[item] ~= seq or item.Parent ~= char or builtFor ~= char then
			return
		end
		collectHidden(char)
		addHeld(item, true)
	end)
end

local function build(char: Model)
	clearVm()
	builtFor = char
	dirty = false
	-- A copy of the whole character, cut down to the arms: the copy keeps Roblox's own painted skin + shirt sleeves
	-- (single arm parts copied on their own came out plain white: the skin and shirt are painted per character).
	local was = char.Archivable
	char.Archivable = true
	local ok, copy = pcall(function()
		return char:Clone()
	end)
	char.Archivable = was
	if not ok or not copy then
		return
	end
	local m = copy :: Model
	m.Name = "FirstPersonArms"
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint")
			or d:IsA("Accessory") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("LayerCollector") then
			d:Destroy()
		end
	end
	for _, c in m:GetChildren() do
		if (c:IsA("BasePart") and not IS_ARM[c.Name]) or c:IsA("Model") or c:IsA("Folder") or c:IsA("Animator") then
			c:Destroy()
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		hum.EvaluateStateMachine = false
		hum.AutomaticScalingEnabled = false -- else the Humanoid puts the smaller arms back to full size
		local an = hum:FindFirstChildOfClass("Animator")
		if an then
			an:Destroy()
		end
	end
	vm = m
	arms.R = buildArm(m, "Right", m)
	arms.L = buildArm(m, "Left", m)
	food = bit("Food", Vector3.new(0.42, 0.36, 0.42), Color3.fromRGB(176, 112, 62), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	bottle = bit("Bottle", Vector3.new(0.6, 0.26, 0.26), Color3.fromRGB(120, 200, 255), Enum.Material.Glass, Enum.PartType.Cylinder)
	;(bottle :: Part).Transparency = 0.25
	for _, p in { food, bottle } :: { Part } do
		p.Parent = m
	end
	-- the binoculars raise (Binoculars.client): a small pair between the hands
	for _, x in { -0.13, 0.13 } do
		local barrel = bit("Bino", Vector3.new(0.34, 0.19, 0.19), Color3.fromRGB(45, 48, 56), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		barrel:SetAttribute("X", x)
		barrel.Parent = m
		table.insert(bino, barrel)
	end
	for _, c in char:GetChildren() do
		if HELD_NAMES[c.Name] then
			collectHidden(char)
			addHeld(c, true)
			scheduleHeld(char, c, 0.08)
		end
	end
	collectHidden(char)
end

local function watchHeld(char: Model, c: Instance)
	c.DescendantAdded:Connect(function(d)
		if builtFor ~= char then
			return
		end
		if d:IsA("BasePart") and not KEEP_SHOWN[d.Name] and d.Name ~= "HumanoidRootPart" then
			table.insert(realHidden, d)
			scheduleHeld(char, c, 0.04)
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			scheduleHeld(char, c, 0.04)
		end
	end)
	scheduleHeld(char, c, 0.04)
end

local function watchCharacter(char: Model)
	dirty = true
	for _, c in char:GetChildren() do
		if HELD_NAMES[c.Name] then
			watchHeld(char, c)
		end
	end
	char.ChildAdded:Connect(function(c)
		if IS_ARM[c.Name] or c:IsA("Shirt") then
			dirty = true
		elseif HELD_NAMES[c.Name] then
			watchHeld(char, c)
		end
		if builtFor == char then
			task.defer(collectHidden, char)
		end
	end)
	char.ChildRemoved:Connect(function(c)
		removeHeld(c)
		if IS_ARM[c.Name] then
			dirty = true
		end
		if builtFor == char then
			task.defer(collectHidden, char)
		end
	end)
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	watchCharacter(player.Character)
end

-- Reach: put the two arm bones from the shoulder to the wrist ----------------------------------------------------
-- place a part so its local point a sits at A and b at B; `hint` turns its front (-Z) that way
local function boneCF(aL: Vector3, bL: Vector3, A: Vector3, B: Vector3, hint: Vector3): CFrame
	local vL = bL - aL
	local u = B - A
	if vL.Magnitude < 1e-4 or u.Magnitude < 1e-4 then
		return CFrame.new(A)
	end
	local l1 = vL.Unit
	local lh = Vector3.new(0, 0, -1)
	if math.abs(l1:Dot(lh)) > 0.95 then
		lh = Vector3.new(1, 0, 0)
	end
	local l2 = (lh - l1 * l1:Dot(lh)).Unit
	local w1 = u.Unit
	local wh = if math.abs(w1:Dot(hint.Unit)) > 0.95 then Vector3.new(0, 1, 0) else hint
	local w2 = (wh - w1 * w1:Dot(wh)).Unit
	local L = CFrame.fromMatrix(Vector3.zero, l1, l2, l1:Cross(l2))
	local W = CFrame.fromMatrix(Vector3.zero, w1, w2, w1:Cross(w2))
	return CFrame.new(A) * W * L:Inverse() * CFrame.new(-aL)
end

-- shoulders out to the sides and low, elbows out and down: the arms come in from the lower corners at an angle
local SHOULDER = { R = V.Shoulder, L = V.Shoulder * Vector3.new(-1, 1, 1) }
local POLE = { R = Vector3.new(1, -0.7, 0.2), L = Vector3.new(-1, -0.7, 0.2) }

-- the arm's parts in camera space for a hand at `handCF` (camera space, the wrist point)
local outParts: { BasePart } = {}
local outCFs: { CFrame } = {}
local function placeArm(a: Arm, side: string, handCF: CFrame, cam: CFrame)
	local handPart = handCF * CFrame.new(-a.wrH)
	table.insert(outParts, a.hand)
	table.insert(outCFs, cam * handPart)
	local hs = a.hand.Size
	if a.palm then
		table.insert(outParts, a.palm)
		table.insert(outCFs, cam * handPart * CFrame.new(0, -hs.Y * 0.1, 0))
	end
	if a.thumb then -- on the front (thumb) side, pointing along the fingers and a little out
		table.insert(outParts, a.thumb)
		table.insert(outCFs, cam * handPart * CFrame.new(0, -hs.Y * 0.2, -hs.Z * 0.55) * CFrame.Angles(rad(-30), 0, 0))
	end
	if not a.upper or not a.lower then
		return
	end
	local S = SHOULDER[side]
	local W = handCF.Position
	local reach = (a.lenU + a.lenL) * 0.995
	local minElbowDist = math.sqrt(a.lenU * a.lenU + a.lenL * a.lenL - 2 * a.lenU * a.lenL * math.cos(rad(35)))
	minElbowDist = math.max(minElbowDist, math.abs(a.lenU - a.lenL) + 0.08)
	if (W - S).Magnitude > reach then -- the shoulder leans in instead of the hand coming off the arm
		S = W - (W - S).Unit * reach
	end
	local d = W - S
	local dir = if d.Magnitude > 1e-4 then d.Unit else Vector3.new(0, 0, -1)
	local dist = clamp(d.Magnitude, minElbowDist, reach)
	if d.Magnitude < minElbowDist then
		W = S + dir * minElbowDist
	end
	local cosA = clamp((a.lenU * a.lenU + dist * dist - a.lenL * a.lenL) / (2 * a.lenU * dist), -1, 1)
	local pole = POLE[side]
	local bend = pole - dir * dir:Dot(pole)
	bend = if bend.Magnitude > 1e-4 then bend.Unit else Vector3.new(0, -1, 0)
	local E = S + dir * (cosA * a.lenU) + bend * (math.sqrt(1 - cosA * cosA) * a.lenU)
	-- a hand that's out of reach: the arm points at it (the hand stays where it should be; the gap is off screen)
	local front = handCF:VectorToWorldSpace(Vector3.new(0, 0, -1))
	table.insert(outParts, a.upper)
	table.insert(outCFs, cam * boneCF(a.sh, a.elU, S, E, front))
	table.insert(outParts, a.lower)
	table.insert(outCFs, cam * boneCF(a.elL, a.wrL, E, W, front))
end

-- What the hands are doing right now -----------------------------------------------------------------------------
local function myBoat(hum: Humanoid): (BasePart?, Model?, boolean)
	local seat = hum.SeatPart
	local m = seat and seat.Parent
	if seat and m and m:IsA("Model") and m:GetAttribute("Boat") ~= nil then
		return seat, m, seat:IsA("VehicleSeat") and seat.Name == "DriverSeat"
	end
	return seat, nil, false
end

local function holdOf(char: Model, hum: Humanoid): string
	if char:FindFirstChild("HeldBinoculars") then
		return "Bino"
	end
	if player:GetAttribute("Carrying") ~= nil then
		return "Carry"
	end
	if char:FindFirstChild("MedkitInHand") or HudBus.GetState("Building") == true then
		return "Kit"
	end
	local tool = char:FindFirstChild("HeldTool")
	if tool and tool:GetAttribute("Tool") == "Gun" then
		return "Gun"
	end
	if tool or char:FindFirstChild("HeldWeapon") then
		return "Melee"
	end
	if hum.SeatPart then
		return "Seat"
	end
	return "Empty"
end

-- Events ------------------------------------------------------------------------------------------------------------
local strikePose: string? = nil
local strikeAt = -1
local swingFlip = false
ActionAnims.OnAction(function(name: string, arg: any)
	if name == "Strike" then
		strikePose, strikeAt = arg, os.clock()
	elseif name == "Roll" and type(arg) == "table" then
		rollDir = arg[1]
		start("Roll", nil, rollFn, arg[2])
	elseif name == "Reel" then
		start("Reel", nil, reelFn, 1.4)
	elseif name == "Swing" then
		task.defer(function() -- a weapon swing sets LastSwing right after; only a plain one (Neon's spray) plays here
			if act and act.name == "Swing" and act.time < 0.1 then
				return
			end
			swingFlip = not swingFlip
			start("Swing", SWINGS.Slash, nil, SWING_LEN.Slash)
		end)
	elseif ACTS[name] then
		local a = ACTS[name]
		start(name, a.keys, nil, a.len)
	end
end)

player:GetAttributeChangedSignal("LastSwing"):Connect(function()
	local step = player:GetAttribute("Combo")
	local fin = player:GetAttribute("ComboFin") == true
	local kind: string
	if strikePose and os.clock() - strikeAt < 0.15 and SWINGS[strikePose] then
		kind = strikePose
	else
		local n = if typeof(step) == "number" and step > 0 then step else (if swingFlip then 2 else 1)
		swingFlip = not swingFlip
		kind = if n % 2 == 1 then "Slash" else "Back"
	end
	strikePose = nil
	local len = SWING_LEN[kind] * (if fin then 1.3 else 1)
	start("Swing", SWINGS[kind], nil, len, if fin then 1.25 else 1)
end)

local slideKick = 0 -- mechanical slide/bolt kickback on shot & reload rack (0..1)
local RELOAD_KEYS: { Key } = {
	-- 1. Tilt weapon inward & drop old mag with left hand
	{ t = 0.18, r = v(-0.14, 0.06, 0.06), rr = v(18, 22, 34), l = v(-0.06, -0.36, 0.18), lr = v(-25, 15, 20) },
	-- 2. Pull fresh mag from belt & seat firmly into magwell
	{ t = 0.48, e = "out", r = v(-0.12, 0.08, 0.04), rr = v(16, 20, 32), l = v(0.02, -0.02, 0.08), lr = v(8, 20, -10) },
	-- 3. Reach up to slide/bolt and rack it back cleanly
	{ t = 0.72, r = v(-0.06, 0.04, 0.12), rr = v(10, 12, 18), l = v(0.08, 0.14, 0.22), lr = v(18, 30, -35) },
	-- 4. Release slide forward & settle back on target
	{ t = 0.88, e = "out", r = v(0.0, 0.0, -0.04), rr = v(-4, 0, 0), l = v(0.0, 0.0, -0.04), lr = v(0, 0, 0) },
}

player:GetAttributeChangedSignal("LastShot"):Connect(function()
	slideKick = 1.0
	jolt(right, Vector3.new(rng:NextNumber(-0.18, 0.18), 1.35, 5.2), Vector3.new(360, rng:NextNumber(-36, 36), rng:NextNumber(-18, 18)))
	jolt(left, Vector3.new(0, 0.85, 3.6), Vector3.new(190, 0, 0))
	camKick.v += Vector3.new(V.GunKick * 26, rng:NextNumber(-10, 10), 0)
end)

-- Realistic magazine-out -> seat -> rack-slide reload sequence when reloading a firearm
local UserInputService = game:GetService("UserInputService")
UserInputService.InputBegan:Connect(function(input: InputObject, gpe: boolean)
	if gpe then
		return
	end
	if input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX then
		local char = player.Character
		local tool = char and char:FindFirstChild("HeldTool")
		if tool and (tool:GetAttribute("Tool") == "Gun" or tool:GetAttribute("Gun") ~= nil) and (not act or act.name ~= "Reload") then
			start("Reload", RELOAD_KEYS, nil, 1.15)
			task.delay(0.75, function()
				slideKick = 1.0 -- crisp mechanical slide rack at the end of reload
				jolt(right, Vector3.new(0, 0.45, 2.0), Vector3.new(90, 0, 0))
			end)
		end
	end
end)

player:GetAttributeChangedSignal("Carrying"):Connect(function()
	if player:GetAttribute("Carrying") ~= nil then
		local g = ACTS.Grab
		start("Grab", g.keys, nil, g.len)
	end
end)

local feel = remotes:WaitForChild("CombatFeel") :: RemoteEvent
feel.OnClientEvent:Connect(function(kind: any, _at: any, _step: any, fin: any)
	if kind ~= "Hit" then
		return
	end
	hitStopUntil = os.clock() + (if fin == true then CF.FinisherHitStop else CF.HitStop) * 1.4
	jolt(right, Vector3.new(0.4, 0.6, 2.5), Vector3.new(120, 0, 0)) -- the blade bites and bounces back a little
end)

local crash = remotes:FindFirstChild("BoatCrash")
if crash and crash:IsA("RemoteEvent") then
	crash.OnClientEvent:Connect(function()
		jolt(right, Vector3.new(-1, -3, 5), Vector3.new(200, 60, 0))
		jolt(left, Vector3.new(1, -3, 5), Vector3.new(200, -60, 0))
		camDip.v += Vector3.new(0, -2.5, 0)
	end)
end

local function hookHealth(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	local last = hum.Health
	hum.HealthChanged:Connect(function(h: number)
		local lost = last - h
		last = h
		if lost >= CF.HurtMin and h > 0 then
			local k = clamp(lost / 20, 0.5, 1.6)
			jolt(right, Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-1, 2), 4) * k, Vector3.new(rng:NextNumber(-150, 150), rng:NextNumber(-120, 120), rng:NextNumber(-150, 150)) * k)
			jolt(left, Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-1, 2), 4) * k, Vector3.new(rng:NextNumber(-150, 150), rng:NextNumber(-120, 120), rng:NextNumber(-150, 150)) * k)
		end
	end)
end
player.CharacterAdded:Connect(hookHealth)
if player.Character then
	task.spawn(hookHealth, player.Character)
end

-- The frame ---------------------------------------------------------------------------------------------------------
local lastOff = CFrame.identity -- the camera offset put on last frame, taken off before Roblox's camera runs
local active = false
local bobPhase, bobAmp = 0, 0
local swimPhase, climbPhase = 0, 0
local lastYaw, lastPitch = 0, 0
local wasAir, fallSpeed = false, 0
local lastSeatVy = 0
local wasBoost = false
local steerS = 0

-- The boat's own outside handlebar (HelmLook model "Helm" on the boat) hides on this screen while you drive in first
-- person: the same bar is drawn in your hands instead, so there is never a second one below it.
local boatHelm: Instance? = nil
local function hideBoatHelm(m: Instance?)
	if m == boatHelm then
		return
	end
	for _, x in { boatHelm, m } do
		if x then
			for _, d in x:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = if x == m then 1 else 0
				end
			end
		end
	end
	boatHelm = m
end

RunService:BindToRenderStep("FirstPersonLifeUndo", Enum.RenderPriority.Camera.Value - 1, function()
	local cam = workspace.CurrentCamera
	if lastOff ~= CFrame.identity and cam and cam.CameraType == Enum.CameraType.Custom then
		cam.CFrame = cam.CFrame * lastOff:Inverse()
	end
	lastOff = CFrame.identity
end)

local function setActive(on: boolean)
	if on == active then
		return
	end
	active = on
	if vm then
		vm.Parent = if on then workspace.CurrentCamera else nil
	end
	if not on then
		hideBoatHelm(nil)
		for _, p in realHidden do -- hand the real arms back (Roblox's own fade only writes when it changes)
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
	else
		-- Re-sync any tool/gun already held before entering first person so it never clips or disappears
		local char = player.Character
		if char and builtFor == char then
			collectHidden(char)
			for _, p in realHidden do
				if p.Parent then
					p.LocalTransparencyModifier = 1
				end
			end
			for _, c in char:GetChildren() do
				if HELD_NAMES[c.Name] then
					addHeld(c, true)
					scheduleHeld(char, c, 0.06)
				end
			end
		end
		-- come up from below the screen
		right.pos.x = right.pos.x - Vector3.new(0, 0.9, 0)
		left.pos.x = left.pos.x - Vector3.new(0, 0.9, 0)
	end
end

RunService:BindToRenderStep("FirstPersonArms", Enum.RenderPriority.Camera.Value + 4, function(dt: number)
	dt = math.min(dt, 0.1)
	local char = player.Character
	local cam = workspace.CurrentCamera
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local head = char and char:FindFirstChild("Head")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local isSwimCam = hum ~= nil and (hum:GetState() == Enum.HumanoidStateType.Swimming or HudBus.GetState("Swimming") == true)
	local maxCamDist = if isSwimCam then 5.5 else 3.2
	local on = char ~= nil and cam ~= nil and hum ~= nil and head ~= nil and head:IsA("BasePart") and root ~= nil
		and root:IsA("BasePart") and hum.Health > 0 and player.CameraMode == Enum.CameraMode.LockFirstPerson
		and cam.CameraType == Enum.CameraType.Custom and player:GetAttribute("InCutscene") == nil
		and player:GetAttribute("Downed") == nil and player:GetAttribute("LensUp") == nil -- (not under the binocular lens)
		-- (from the body's middle: swimming/boosting lays the body flat and puts the head further from the eyes)
		and (cam.CFrame.Position - (root :: BasePart).Position).Magnitude <= maxCamDist
	if not on then
		setActive(false)
		return
	end
	local c = char :: Model
	local h = hum :: Humanoid
	local r = root :: BasePart
	if dirty or builtFor ~= c then
		build(c)
		active = false
	end
	if not arms.R and not arms.L then
		return
	end
	setActive(true)
	local now = os.clock()
	local soft = if calm() then V.CalmScale else 1

	-- how you move
	local vel = r.AssemblyLinearVelocity
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local speed = flat.Magnitude
	local state = h:GetState()
	local grounded = h.FloorMaterial ~= Enum.Material.Air and h.SeatPart == nil
	local swimming = state == Enum.HumanoidStateType.Swimming
	local climbing = state == Enum.HumanoidStateType.Climbing
	local camCF = cam.CFrame

	-- landing dip
	if not grounded and not swimming and h.SeatPart == nil then
		wasAir = true
		fallSpeed = math.max(fallSpeed, -vel.Y)
	elseif wasAir then
		wasAir = false
		if fallSpeed > V.LandHard then
			local k = clamp((fallSpeed - V.LandHard) / 40 + 0.4, 0.4, 1.2)
			camDip.v += Vector3.new(0, -V.LandDip * 14 * k, 0)
			jolt(right, Vector3.new(0, -3 * k, 0), Vector3.new(-60 * k, 0, 0))
			jolt(left, Vector3.new(0, -3 * k, 0), Vector3.new(-60 * k, 0, 0))
		end
		fallSpeed = 0
	end

	-- bob: one step pair per StepLength studs walked
	local run = speed > 18
	local wantAmp = if grounded and speed > 1 then (if run then V.BobRun else V.BobWalk) * clamp(speed / 16, 0.3, 1.3) else 0
	bobAmp += (wantAmp - bobAmp) * math.min(1, dt * 8)
	if grounded and speed > 1 then
		bobPhase = (bobPhase + dt * speed / V.StepLength * 2 * math.pi) % (2 * math.pi)
	end
	local bobY = math.sin(bobPhase * 2) * bobAmp
	local bobX = math.cos(bobPhase) * bobAmp * 0.6
	local breathe = math.sin(now * V.BreathRate * 2 * math.pi) * V.Breath

	-- turn sway: the hands lag the look
	local look = camCF.LookVector
	local yaw = math.deg(math.atan2(-look.X, -look.Z))
	local pitch = math.deg(math.asin(clamp(look.Y, -1, 1)))
	local dYaw = (yaw - lastYaw + 540) % 360 - 180
	local dPitch = pitch - lastPitch
	lastYaw, lastPitch = yaw, pitch
	local rate = 1 / math.max(dt, 1e-3)
	local swayT = Vector3.new(clamp(dYaw * rate * V.Sway, -V.SwayMax, V.SwayMax), clamp(-dPitch * rate * V.Sway, -V.SwayMax, V.SwayMax), 0)
	stepSpring(sway, swayT, V.Stiff, 0.6, dt)
	local strafe = camCF:VectorToObjectSpace(flat).X

	-- the hold
	local hold = holdOf(c, h)
	local pose = (P :: any)[hold] or P.Empty
	local baseR: Vector3, baseRr: Vector3, baseL: Vector3, baseLr: Vector3 = pose.R, pose.Rr, pose.L, pose.Lr
	if hold == "Gun" then
		-- Two-handed braced 1st-person gun hold for EVERY gun (no floating left hand):
		-- compact guns cup under/beside the grip; long guns cradle under the forend/barrel.
		local toolInst = c:FindFirstChild("HeldTool")
		local gunName = if toolInst then toolInst:GetAttribute("Gun") else nil
		local isBlorp = gunName == "AlienBlaster"
		local isCompact = isBlorp or gunName == "Pistol" or gunName == "FlareGun" or gunName == "NailGun"
		local swayX = math.sin(now * 1.45) * 0.012
		local swayY = math.sin(now * 2.9) * 0.007
		if isBlorp then
			baseR = pose.R + Vector3.new(-0.08 + swayX, -0.18 + swayY, -0.44)
			baseRr = Vector3.new(-2 + math.sin(now * 1.45) * 0.8, 10, 4)
			baseL = baseR + Vector3.new(-0.08, -0.04, -0.22)
			baseLr = Vector3.new(12, 42, -52)
		elseif isCompact then
			baseR = pose.R + Vector3.new(-0.06 + swayX, -0.08 + swayY, -0.22)
			baseRr = Vector3.new(-3 + math.sin(now * 1.45) * 0.8, 6, 6)
			baseL = baseR + Vector3.new(-0.06, -0.05, -0.16)
			baseLr = Vector3.new(14, 44, -56)
		else
			baseR = pose.R + Vector3.new(-0.04 + swayX, -0.06 + swayY, -0.18)
			baseRr = Vector3.new(-4 + math.sin(now * 1.45) * 0.8, 6, 8)
			baseL = baseR + Vector3.new(-0.08, 0.04, -0.42)
			baseLr = Vector3.new(16, 36, -54)
		end
	end
	local helm: string? = nil
	local helmCF = CFrame.identity
	local helmBoat: string? = nil
	local gripR: HelmLook.Grip?, gripL: HelmLook.Grip? = nil, nil
	local fistR, fistL = CFrame.identity, CFrame.identity -- grip frame -> hand (wrist) frame
	local seat, boat, driving = myBoat(h)
	local roll = 0

	if boat and seat then
		-- the boat's rock and its lean into hard turns
		local bank = math.deg(math.asin(clamp(seat.CFrame.RightVector.Y, -1, 1)))
		local vs = seat :: any
		local steer = if seat:IsA("VehicleSeat") then vs.SteerFloat else 0
		steerS += (steer - steerS) * math.min(1, dt * 7)
		local info = (Config.BOATS :: any)[boat:GetAttribute("Boat")]
		local top = if info then info.Speed else 40
		local sv = seat.AssemblyLinearVelocity
		local spd = clamp(Vector3.new(sv.X, 0, sv.Z).Magnitude / top, 0, 1.5)
		stepSpring(boatRoll, Vector3.new(-steerS * spd * V.BoatLean + bank * V.BoatRock, 0, 0), 5, 0.8, dt)
		roll += boatRoll.x.X
		-- bumps and the boost: the hands brace
		local dvy = math.abs(sv.Y - lastSeatVy)
		lastSeatVy = sv.Y
		if dvy > V.BumpJolt then
			local k = clamp(dvy / V.BumpJolt, 1, 2.5)
			jolt(right, Vector3.new(0, -1.5 * k, 1.5 * k), Vector3.new(-50 * k, 0, 0))
			jolt(left, Vector3.new(0, -1.5 * k, 1.5 * k), Vector3.new(-50 * k, 0, 0))
			camDip.v += Vector3.new(0, -0.8 * k, 0)
		end
		local untilT = boat:GetAttribute("BoostUntil")
		local boosting = typeof(untilT) == "number" and workspace:GetServerTimeNow() < untilT
		if boosting and not wasBoost and driving then
			start("Brace", ACTS.Brace.keys, nil, ACTS.Brace.len)
			jolt(right, Vector3.new(0, 0, 3), Vector3.new(-40, 0, 0))
			jolt(left, Vector3.new(0, 0, 3), Vector3.new(-40, 0, 0))
		end
		wasBoost = boosting
		if driving and hold ~= "Bino" then -- both hands on the controls (what you held is put away meanwhile)
			helm = (V.Helm :: any)[boat:GetAttribute("Boat")] or "Wheel"
			local turn = (V.HelmTurn :: any)[helm :: string] or 0
			-- Both fists grip the controls: each hand's spot and turn come straight from the controls' own frame, so
			-- the hands turn exactly with the wheel / bars / tiller (boss 2026-12-12: "like the stick and hand when cooking").
			local at = ((V.HelmAt :: any) or {})[helm :: string] or Vector3.new(0, -0.6, -1.25)
			helmBoat = boat:GetAttribute("Boat") :: string?
			if helm == "Bars" then
				helmCF = CFrame.new(at) * CFrame.Angles(rad(-20), 0, 0) * CFrame.Angles(0, rad(-steerS * turn), 0)
			elseif helm == "Wheel" then
				helmCF = CFrame.new(at) * CFrame.Angles(rad(35), 0, 0) * CFrame.Angles(0, 0, rad(-steerS * turn))
			else -- Tiller: push it the other way to turn
				helmCF = CFrame.new(at + Vector3.new(-steerS * turn, 0, 0)) * CFrame.Angles(rad(12), rad(steerS * 25), 0)
			end
			-- Each fist closes round its grip (boss 2026-12-14: "hands ... wrapped round the grips"): the palm sits on the
			-- grip's axis, the back of the fist up and out, the fingers curl over the front (fingers drawn below).
			gripR, gripL = HelmLook.Grips(helm :: string)
			local hsY = if arms.R then arms.R.hand.Size.Y else 0.26
			local tilt = ((V.HelmFistTilt :: any) or {})[helm :: string] or -35
			local fist = CFrame.Angles(rad(tilt), 0, 0) * HAND_BASE * CFrame.new(0, hsY * 0.5 + 0.02, 0)
			fistR, fistL = fist, fist
			local gR: CFrame = helmCF * (if gripR then gripR.cf else CFrame.identity) * fist
			local gL: CFrame = if gripL then helmCF * gripL.cf * fist else CFrame.new(P.Seat.L) * handRot(P.Seat.Lr) -- tiller: the left hand rests
			local function euler(cf: CFrame, near: Vector3): Vector3
				local x, y, z = (cf.Rotation * HAND_BASE:Inverse()):ToEulerAnglesYXZ()
				local e = Vector3.new(math.deg(x), math.deg(y), math.deg(z))
				local d = e - near -- the nearest same turn, so the spring never spins the long way round
				return near + Vector3.new((d.X + 180) % 360 - 180, (d.Y + 180) % 360 - 180, (d.Z + 180) % 360 - 180)
			end
			baseR, baseRr = gR.Position, euler(gR, right.rot.x)
			baseL, baseLr = gL.Position, euler(gL, left.rot.x)
			if not gripL then
				baseLr = P.Seat.Lr
			end
		end
	else
		lastSeatVy = 0
		wasBoost = false
		steerS = 0
		stepSpring(boatRoll, Vector3.zero, 5, 0.8, dt)
		roll += boatRoll.x.X
	end

	-- swimming and climbing take over the hold
	if HudBus.GetState("ClimbOut") == true and P.ClimbOut then -- pulling up out of the water (ClimbOut.client)
		baseR, baseRr, baseL, baseLr = P.ClimbOut.R, P.ClimbOut.Rr, P.ClimbOut.L, P.ClimbOut.Lr
	elseif swimming and hold ~= "Bino" then
		swimPhase = (swimPhase + dt * V.SwimRate * clamp(speed / 14, 0.35, 1.4)) % 1
		local p = swimPhase
		local function stroke(sx: number): (Vector3, Vector3)
			-- (the eyes sit at the water line: the strokes stay high enough to break the surface)
			local chest, fwd, wide = Vector3.new(0.24 * sx, -0.42, -0.85), Vector3.new(0.14 * sx, -0.2, -1.65), Vector3.new(0.85 * sx, -0.3, -1.3)
			if p < 0.35 then
				local e = smooth(p / 0.35)
				return chest:Lerp(fwd, e), Vector3.new(-5, 0, 85 * sx):Lerp(Vector3.new(-10, 0, 80 * sx), e)
			elseif p < 0.7 then
				local e = smooth((p - 0.35) / 0.35)
				return fwd:Lerp(wide, e), Vector3.new(-10, 0, 80 * sx):Lerp(Vector3.new(10, -25 * sx, 100 * sx), e)
			end
			local e = smooth((p - 0.7) / 0.3)
			return wide:Lerp(chest, e), Vector3.new(10, -25 * sx, 100 * sx):Lerp(Vector3.new(-5, 0, 85 * sx), e)
		end
		baseR, baseRr = stroke(1)
		baseL, baseLr = stroke(-1)
	elseif climbing then
		climbPhase = (climbPhase + dt * vel.Y / V.ClimbStep * 2 * math.pi) % (2 * math.pi)
		local s = math.sin(climbPhase)
		baseR, baseRr = Vector3.new(0.5, -0.3 + 0.35 * s, -0.85), Vector3.new(75, 0, 0)
		baseL, baseLr = Vector3.new(-0.5, -0.3 - 0.35 * s, -0.85), Vector3.new(75, 0, 0)
	end

	-- running pumps the arms a little (empty hands more)
	if grounded and run and hold ~= "Bino" and hold ~= "Carry" then
		local k = if hold == "Empty" then 0.2 else 0.06
		local s = math.sin(bobPhase)
		baseR += Vector3.new(0, 0.05 * math.abs(s), -k * s)
		baseL += Vector3.new(0, 0.05 * math.abs(s), k * s)
	end

	-- springs to the hold
	local stiff = if helm then V.Stiff * 1.8 else V.Stiff -- hands stay on the controls
	stepSpring(right.pos, baseR, stiff, V.Damp, dt)
	stepSpring(right.rot, baseRr, stiff, V.Damp, dt)
	stepSpring(left.pos, baseL, stiff, V.Damp, dt)
	stepSpring(left.rot, baseLr, stiff, V.Damp, dt)
	for _, hd in { right, left } do
		stepSpring(hd.jpos, Vector3.zero, V.JoltStiff, V.JoltDamp, dt)
		stepSpring(hd.jrot, Vector3.zero, V.JoltStiff, V.JoltDamp, dt)
	end
	stepSpring(camKick, Vector3.zero, V.JoltStiff, 0.6, dt)
	stepSpring(camDip, Vector3.zero, 9, 0.55, dt)

	-- the action on top
	local aR, aRr, aL, aLr = Z3, Z3, Z3, Z3
	local tumble = 0
	local a = act
	if a then
		if now >= hitStopUntil then
			a.time += dt
		end
		local t = a.time / a.len
		if t >= 1 then
			act = nil
		else
			if a.fn then
				aR, aRr, aL, aLr = a.fn(t, a.len)
			elseif a.keys then
				aR, aRr, aL, aLr = evalKeys(a.keys, t, right.pos.x, left.pos.x, a.scale)
			end
			if a.name == "Roll" then
				tumble = rollDir * V.RollTumble * math.sin(math.pi * t) ^ 2
			end
		end
	end
	lastR, lastRr, lastL, lastLr = aR, aRr, aL, aLr

	-- camera life (taken off again before Roblox's camera runs next frame)
	local pitchDeg = camKick.x.X + tumble
	local rollDeg = math.sin(bobPhase) * V.BobRoll * (bobAmp / math.max(V.BobWalk, 1e-3)) * 0.5
		- clamp(strafe / 16, -1, 1) * V.StrafeRoll + roll
	local off = CFrame.new(bobX * soft, (bobY + breathe * 0.4) * soft + camDip.x.Y * soft, 0)
		* CFrame.Angles(rad(pitchDeg * soft), rad(camKick.x.Y * soft), rad(rollDeg * soft))
	if soft > 0 then
		cam.CFrame = camCF * off
		lastOff = off
	end
	camCF = cam.CFrame

	-- hands: hold + action + jolt + sway + bob + breath
	local armBob = Vector3.new(bobX * V.ArmBob, bobY * V.ArmBob + breathe, 0)
	local ride = if helm then Vector3.zero else sway.x + armBob
	local hR = right.pos.x + aR + right.jpos.x * 0.06 + ride
	local hL = left.pos.x + aL + left.jpos.x * 0.06 + ride
	local rR = right.rot.x + aRr + right.jrot.x * 0.06
	local rL = left.rot.x + aLr + left.jrot.x * 0.06
	local handR = CFrame.new(hR) * handRot(rR)
	local handL = CFrame.new(hL) * handRot(rL)

	table.clear(outParts)
	table.clear(outCFs)
	if arms.R then
		placeArm(arms.R, "R", handR, camCF)
	end
	if arms.L then
		placeArm(arms.L, "L", handL, camCF)
	end

	slideKick = math.max(0, slideKick - dt * 8.5)
	-- what you hold follows its hand
	for src, held in helds do
		if not src.Parent then
			removeHeld(src)
			continue
		end
		local anchor = vmParts[held.anchor]
		if anchor then
			local idx = table.find(outParts, anchor)
			local at = if not idx then nil
				-- a bundle (the net) is held up out of the fist, leaning out to the side, not hanging out of sight
				elseif held.hang then CFrame.new(outCFs[idx].Position) * camCF.Rotation * CFrame.Angles(rad(BUNDLE_TURN.X), rad(BUNDLE_TURN.Y), rad(BUNDLE_TURN.Z)) * CFrame.new(0, -held.hang + 0.05, 0)
				else outCFs[idx] * held.corr * held.rel
			if at and held.joint and held.joint.Parent and held.c1 and held.joint.C1 ~= held.c1 then -- the gun's kick: how far C1 moved off its rest
				local k = held.c1 * held.joint.C1:Inverse()
				at *= k.Rotation + k.Position * held.sc
			end
			if at then
				for i, p in held.parts do
					if not p.Parent then
						continue
					end
					p.LocalTransparencyModifier = if helm then 1 else 0
					local eyeCF = p:GetAttribute("FaceEyeCF")
					local animCF = p:GetAttribute("FaceAnimCF")
					local targetCF: CFrame
					if typeof(eyeCF) == "CFrame" then
						targetCF = at * (eyeCF.Rotation + eyeCF.Position * held.sc)
					elseif typeof(animCF) == "CFrame" then
						targetCF = at * held.offs[i] * (animCF.Rotation + animCF.Position * held.sc)
					else
						targetCF = at * held.offs[i]
					end
					-- Working mechanical slide/bolt/pump kickback on every shot & reload rack
					if slideKick > 0.01 then
						local pn = string.lower(p.Name)
						if pn:find("slide") or pn:find("bolt") or pn:find("pump") or pn:find("nozzle") then
							targetCF *= CFrame.new(0, 0, 0.34 * held.sc * slideKick)
						end
					end
					table.insert(outParts, p)
					table.insert(outCFs, targetCF)
				end
			end
		end
	end

	-- boat controls (with the hands' jolt, so a bump shakes them together)
	local shake = if helm then (right.jpos.x + left.jpos.x) * 0.03 + camDip.x * 0.2 else Vector3.zero
	local helmKey = if helm then (helm :: string) .. "/" .. tostring(helmBoat) else nil
	for key, list in helmParts do
		local show = key == helmKey
		for _, pc in list do
			pc.part.LocalTransparencyModifier = if show then 0 else 1
		end
	end
	hideBoatHelm(if helm and boat then boat:FindFirstChild("Helm") else nil)
	if helm and helmKey then
		local base = camCF * CFrame.new(shake) * helmCF
		for _, pc in helmOf(helmKey, helm, helmBoat) do
			table.insert(outParts, pc.part)
			table.insert(outCFs, base * pc.off)
		end
	end
	-- the fingers curl round each grip, following the fist (so a bump or a turn moves hand and fingers together)
	for side, a in { R = arms.R, L = arms.L } :: { [string]: Arm? } do
		local fingers = a and a.fingers
		if a and fingers then
			local grip = if helm then (if side == "R" then gripR else gripL) else nil
			for i, f in fingers do
				f.LocalTransparencyModifier = if grip then 0 else 1
				if grip then
					local hand = if side == "R" then handR else handL
					local w = a.hand.Size.X
					-- on the grip's front, a little over the top, side by side along it
					local onGrip = CFrame.new((i - 2.5) * w * 0.27, 0, 0) * CFrame.Angles(rad(25), 0, 0) * CFrame.new(0, 0, -(grip.radius + w * 0.1))
					table.insert(outParts, f)
					table.insert(outCFs, camCF * hand * (if side == "R" then fistR else fistL):Inverse() * onGrip)
				end
			end
		end
	end

	-- food and drink in the hand while eating / drinking; the binoculars between the hands
	local an = if act then act.name else ""
	local at = if act then act.time / act.len else 1
	if food then
		food.LocalTransparencyModifier = if an == "Eat" and at < 0.72 then 0 else 1
		table.insert(outParts, food)
		table.insert(outCFs, camCF * handR * CFrame.new(0, -0.35, -0.2))
	end
	if bottle then
		bottle.LocalTransparencyModifier = if an == "Drink" then 0 else 1
		table.insert(outParts, bottle)
		table.insert(outCFs, camCF * handR * CFrame.new(0, -0.3, -0.18) * CFrame.Angles(0, 0, rad(90)))
	end
	local showBino = hold == "Bino"
	local mid = camCF * CFrame.new((hR + hL) / 2 + Vector3.new(0, 0.14, -0.12)) * CFrame.Angles(0, rad(90), 0)
	for _, b in bino do
		b.LocalTransparencyModifier = if showBino then 0 else 1
		table.insert(outParts, b)
		table.insert(outCFs, mid * CFrame.new(0, 0, (b:GetAttribute("X") :: number?) or 0))
	end

	workspace:BulkMoveTo(outParts, outCFs, Enum.BulkMoveMode.FireCFrameChanged)

	-- the real arms and held things stay hidden on this screen (FirstPersonBody shows the body before this)
	for _, p in realHidden do
		if p.Parent then
			p.LocalTransparencyModifier = 1
		end
	end
end)
