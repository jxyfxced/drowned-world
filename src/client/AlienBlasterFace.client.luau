--!strict
-- The Blorp Blaster ("AlienBlaster") is alive (a/guns-2, boss 2026-12-14; Config.GUNS AlienBlaster, GunService, GunLook "Face").
-- Every client draws the face on every held Alien Blaster it can see, from the holder's attributes (GunService):
--   Mad    (shot in the last MadSeconds): brows down, eyes scrunched, mouth wide open yelling (teeth + tongue)
--   Panic  (BlasterHot): eyes wide, tiny pupils, wobbly "O" mouth, sweat drops running down, steam puffs
--   Idle   blinks, looks around, now and then a big yawn
-- Also the first-person copy of it (FirstPersonArms clones the held gun into the camera): its face looks back at you.
-- The head warms from aqua to orange as BlasterHeat climbs. Kid-friendly: goofy-mad, never scary.
-- If the entry has FaceImages (Blender face maps uploaded: Idle, Mad, Panic, Blink, Yawn), those pictures are swapped
-- instead of the drawn face. Looks only: the server decides every shot and the heat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DEF: any = nil
for _, g in Config.GUNS.List do
	if g.Name == "AlienBlaster" then
		DEF = g
	end
end
if not DEF then
	return
end
local IMAGES: { [string]: string }? = DEF.FaceImages
local APP_SCALE: number = if typeof(DEF.AppearanceScale) == "number" then DEF.AppearanceScale else 1
local FC = Config.GUNS.BlasterFace or {}
local CRUNCH_SEC: number = FC.CrunchSeconds or 0.075
local SETTLE_SEC: number = FC.SettleSeconds or 0.24
local BREATH_RATE: number = 1.35 -- slower, calmer idle breathing
local BREATH_AMP: number = 0.017
local WALK_BOB_AMP: number = 0.02
local WALK_TILT_DEG: number = 3.2
local SHOT_TILT_DEG: number = FC.ShotTiltDeg or -8
local SHOT_PULSE_DECAY: number = FC.ShotPulseDecay or 0.16
local PANIC_RATE: number = FC.PanicWobbleRate or 24
local PANIC_AMP: number = 0.042
local YAWN_TILT_DEG: number = FC.YawnTiltDeg or 6
local EYE_TRACK_SPEED: number = 11
local NOZZLE_OPEN_SCALE: number = 1.85
local NOZZLE_OPEN_SPEED: number = 22
local NOZZLE_CLOSE_SPEED: number = 7.5
local NOZZLE_SHOOT_HOLD: number = 0.26
local MAD_SECONDS = 0.6
local LIME = Color3.fromRGB(16, 232, 224) -- vibrant electric cyan-teal Blorp skin
local LID = Color3.fromRGB(10, 158, 156) -- darker eyelids for blinks and scrunches
local HOT = Color3.fromRGB(255, 110, 45)
local DARK = Color3.fromRGB(30, 40, 30)

type Spring3 = { x: Vector3, v: Vector3 }
local function stepSpring3(s: Spring3, target: Vector3, w: number, z: number, dt: number)
	local h = math.min(dt, 0.05)
	local a = (target - s.x) * (w * w) - s.v * (2 * z * w)
	s.v += a * h
	s.x += s.v * h
end

type HeadEntry = { part: BasePart, baseSize: Vector3, weld: Weld?, baseC0: CFrame? }
type EyeEntry = { part: BasePart, weld: Weld? }
type PartEntry = { part: BasePart, weld: Weld?, baseSize: Vector3, baseC0: CFrame }
type GooTank = { part: BasePart, weld: Weld?, baseSize: Vector3, baseC0: CFrame, isCylinder: boolean, upSign: number }
type Face = {
	gui: SurfaceGui, root: Frame, image: ImageLabel?, eyes: { { white: Frame, pupil: Frame, lid: Frame, brow: Frame } },
	mouth: Frame, teeth: Frame, tongue: Frame, sweat: { Frame }, body: BasePart?, steam: ParticleEmitter?,
	vents: { { part: BasePart, color: Color3, baseSize: Vector3, isNozzle: boolean } },
	gooTank: GooTank?, gooFill: number,
	antennae: { PartEntry }, sacParts: { PartEntry }, sacSqueeze: number, sacVel: number,
	headSpring: Spring3, antSpring: Spring3,
	nextTwitch: number, twitchUntil: number, twitchKind: number, twitchDir: Vector2,
	lastShot: number, lastLocalShot: number, pulseAt: number,
	nextBlink: number, blinkUntil: number, nextLook: number, look: Vector2, currentLook: Vector2, nextYawn: number, yawnUntil: number,
	heads: { [string]: HeadEntry }?, eyeList: { EyeEntry }?, fpScale: number, isFP: boolean,
	shownKey: string, targetKey: string, transPhase: string, transT: number,
	shotPulse: number, walkPhase: number, walkAmp: number, nozzleOpen: number,
	lastCamYaw: number, lastCamPitch: number, lastVelY: number,
}
local MOODS = { "Idle", "Mad", "Panic", "Blink", "Yawn" }
local faces: { [BasePart]: Face } = {}

local function frame(parent: Instance, color: Color3, pos: UDim2, size: UDim2, round: boolean?, z: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	if round then
		Instance.new("UICorner", f).CornerRadius = UDim.new(0.5, 0)
	end
	f.Parent = parent
	return f
end

local function origSize(p: BasePart): Vector3
	local saved = p:GetAttribute("BlorpBaseSize")
	if typeof(saved) == "Vector3" then
		return saved
	end
	p:SetAttribute("BlorpBaseSize", p.Size)
	return p.Size
end

local function origColor(p: BasePart): Color3
	local saved = p:GetAttribute("BlorpBaseColor")
	if typeof(saved) == "Color3" then
		return saved
	end
	p:SetAttribute("BlorpBaseColor", p.Color)
	return p.Color
end

local function readLocalCF(gun: Instance?, p: BasePart): (Weld?, CFrame)
	local w = p:FindFirstChildOfClass("Weld")
	local attr = p:GetAttribute("BaseLocalCF")
	local cf: CFrame = if typeof(attr) == "CFrame" then attr
		elseif w then w.C0
		elseif gun and gun:IsA("BasePart") then gun.CFrame:ToObjectSpace(p.CFrame)
		else CFrame.identity
	if typeof(attr) ~= "CFrame" then
		p:SetAttribute("BaseLocalCF", cf)
	end
	return w, cf
end

local function withParts(f: Face, part: BasePart)
	local gun = part.Parent
	for _, v in if gun then gun:GetDescendants() else {} do
		if v:IsA("BasePart") then
			if v.Name == "Vent" or v.Name == "Nozzle" then
				table.insert(f.vents, { part = v, color = origColor(v), baseSize = origSize(v), isNozzle = v.Name == "Nozzle" })
			elseif v.Name == "Antenna" or v.Name == "AntennaTip" then
				local w, cf = readLocalCF(gun, v)
				table.insert(f.antennae, { part = v, weld = w, baseSize = origSize(v), baseC0 = cf })
			elseif v.Name == "GunMesh" or v.Name == "Shell" then
				local w, cf = readLocalCF(gun, v)
				table.insert(f.sacParts, { part = v, weld = w, baseSize = origSize(v), baseC0 = cf })
			end
		end
	end
	local body = gun and gun:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		f.body = body
		f.steam = body:FindFirstChild("Steam") :: ParticleEmitter?
	end
	local goo = gun and gun:FindFirstChild("Goo", true)
	if goo and goo:IsA("BasePart") then
		local gw, baseC0 = readLocalCF(gun, goo)
		local isCyl = goo:IsA("Part") and goo.Shape == Enum.PartType.Cylinder
		local axisUp = if isCyl then baseC0.XVector.Y else baseC0.YVector.Y
		local upSign = if axisUp >= 0 then 1 else -1
		f.gooTank = {
			part = goo,
			weld = gw,
			baseSize = origSize(goo),
			baseC0 = baseC0,
			isCylinder = isCyl,
			upSign = upSign,
		}
	end
end

local function makeFace(part: BasePart): Face
	local old = part:FindFirstChild("FaceGui") -- a cloned copy (first person) brings the original's
	if old then
		old:Destroy()
	end
	local heads: { [string]: HeadEntry } = {}
	local gun = part.Parent
	local fpScaleAttr = if gun then gun:GetAttribute("FPScale") else nil
	local fpScale = if typeof(fpScaleAttr) == "number" then fpScaleAttr else 1
	local cam = workspace.CurrentCamera
	local isFP = cam ~= nil and part:IsDescendantOf(cam)
	for _, mood in MOODS do
		local h = gun and gun:FindFirstChild("Head_" .. mood)
		if h and h:IsA("BasePart") then
			local w, baseC0 = readLocalCF(gun, h)
			heads[mood] = {
				part = h,
				baseSize = origSize(h),
				weld = w,
				baseC0 = if w then baseC0 else nil,
			}
		end
	end
	if heads.Idle and gun then -- sculpted heads: smooth crunch-in squash/stretch + live eyes in both FP and TP
		local eyeList: { EyeEntry } = {}
		for i = 1, 2 do
			local eye = gun:FindFirstChild("Eye" .. i)
			if eye and eye:IsA("BasePart") then
				local w = eye:FindFirstChild("EyeWeld")
				table.insert(eyeList, { part = eye, weld = if w and w:IsA("Weld") then w else nil })
			end
		end
		local t = os.clock()
		local mf: Face = { gui = nil :: any, root = nil :: any, image = nil, eyes = {}, mouth = nil :: any, teeth = nil :: any,
			tongue = nil :: any, sweat = {}, body = nil, steam = nil, vents = {}, gooTank = nil, gooFill = 1,
			antennae = {}, sacParts = {}, sacSqueeze = 0, sacVel = 0,
			headSpring = { x = Vector3.zero, v = Vector3.zero }, antSpring = { x = Vector3.zero, v = Vector3.zero },
			nextTwitch = t + 1.5, twitchUntil = 0, twitchKind = 1, twitchDir = Vector2.zero,
			lastShot = 0, lastLocalShot = 0, pulseAt = -1,
			nextBlink = t + 2.4, blinkUntil = 0, nextLook = t + 1.5, look = Vector2.zero, currentLook = Vector2.zero,
			nextYawn = t + 14, yawnUntil = 0, heads = heads, eyeList = eyeList, fpScale = fpScale, isFP = isFP,
			shownKey = "Idle", targetKey = "Idle", transPhase = "none", transT = 1,
			shotPulse = 0, walkPhase = 0, walkAmp = 0, nozzleOpen = 0,
			lastCamYaw = 0, lastCamPitch = 0, lastVelY = 0 }
		withParts(mf, part)
		return mf
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FaceGui"
	gui.Face = Enum.NormalId.Back -- toward the holder
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 0.3
	gui.MaxDistance = 120
	gui.Parent = part
	-- everything sits on one root frame that squashes and stretches with the mood (cartoon face)
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui
	local now = os.clock()
	local f: Face = { gui = gui, root = root, image = nil, eyes = {}, mouth = nil :: any, teeth = nil :: any, tongue = nil :: any, sweat = {}, body = nil, steam = nil,
		vents = {}, gooTank = nil, gooFill = 1,
		antennae = {}, sacParts = {}, sacSqueeze = 0, sacVel = 0,
		headSpring = { x = Vector3.zero, v = Vector3.zero }, antSpring = { x = Vector3.zero, v = Vector3.zero },
		nextTwitch = now + 1.5, twitchUntil = 0, twitchKind = 1, twitchDir = Vector2.zero,
		lastShot = 0, lastLocalShot = 0, pulseAt = -1,
		nextBlink = now + 2.4, blinkUntil = 0, nextLook = now + 1.5, look = Vector2.zero, currentLook = Vector2.zero,
		nextYawn = now + 14, yawnUntil = 0, fpScale = fpScale, isFP = isFP,
		shownKey = "Idle", targetKey = "Idle", transPhase = "none", transT = 1,
		shotPulse = 0, walkPhase = 0, walkAmp = 0, nozzleOpen = 0,
		lastCamYaw = 0, lastCamPitch = 0, lastVelY = 0 }
	if IMAGES then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = IMAGES.Idle or ""
		img.Parent = root
		f.image = img
	else
		for _, x in { 0.28, 0.72 } do
			local white = frame(root, Color3.new(1, 1, 1), UDim2.fromScale(x, 0.4), UDim2.fromScale(0.36, 0.56), true, 1)
			local ring = Instance.new("UIStroke") -- googly eye rim
			ring.Thickness = 4
			ring.Color = DARK
			ring.Parent = white
			local pupil = frame(white, DARK, UDim2.fromScale(0.5, 0.55), UDim2.fromScale(0.45, 0.45), true, 2)
			local shine = frame(pupil, Color3.new(1, 1, 1), UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.3, 0.3), true, 3)
			shine.ZIndex = 3
			frame(pupil, Color3.new(1, 1, 1), UDim2.fromScale(0.68, 0.7), UDim2.fromScale(0.14, 0.14), true, 3) -- wet eyes: a second glint
			local lid = Instance.new("Frame") -- eyelid: grows down from the top
			lid.BackgroundColor3 = LID
			lid.BorderSizePixel = 0
			lid.Size = UDim2.fromScale(1, 0)
			lid.ZIndex = 4
			lid.Parent = white
			white.ClipsDescendants = true
			local brow = frame(root, DARK, UDim2.fromScale(x, 0.12), UDim2.fromScale(0.3, 0.07), true, 5)
			table.insert(f.eyes, { white = white, pupil = pupil, lid = lid, brow = brow })
		end
		f.mouth = frame(root, DARK, UDim2.fromScale(0.5, 0.83), UDim2.fromScale(0.3, 0.08), true, 1)
		f.mouth.ClipsDescendants = true
		f.teeth = frame(f.mouth, Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.12), UDim2.fromScale(0.8, 0.24), false, 2) -- top teeth
		for i = 1, 3 do -- gaps between the teeth
			frame(f.teeth, DARK, UDim2.fromScale(i / 4, 0.5), UDim2.new(0, 2, 1, 0), false, 3)
		end
		f.tongue = frame(f.mouth, Color3.fromRGB(240, 90, 120), UDim2.fromScale(0.5, 0.95), UDim2.fromScale(0.6, 0.5), true, 2)
		for _, x in { 0.08, 0.92 } do
			local drop = frame(root, Color3.fromRGB(120, 210, 255), UDim2.fromScale(x, 0.2), UDim2.fromScale(0.09, 0.14), true, 6)
			drop.Visible = false
			table.insert(f.sweat, drop)
		end
	end
	withParts(f, part)
	return f
end

local function holderOf(part: BasePart): Player?
	local cam = workspace.CurrentCamera
	if cam and part:IsDescendantOf(cam) then
		return Players.LocalPlayer -- the first-person copy
	end
	local char = part:FindFirstAncestorWhichIsA("Model")
	while char and not char:FindFirstChildOfClass("Humanoid") do
		char = char.Parent and char.Parent:FindFirstAncestorWhichIsA("Model")
	end
	return if char then Players:GetPlayerFromCharacter(char) else nil
end

local function crunchProfile(key: string): (Vector3, number)
	if key == "Mad" then
		return Vector3.new(1.12, 0.85, 1.09), -5.5
	elseif key == "Panic" then
		return Vector3.new(0.89, 1.11, 0.92), 4.5
	elseif key == "Blink" then
		return Vector3.new(1.04, 0.94, 1.03), -1.8
	elseif key == "Yawn" then
		return Vector3.new(1.03, 0.95, 1.02), -2.2
	end
	return Vector3.new(1.04, 0.95, 1.03), -1.2
end

local function draw(f: Face, mood: string, now: number, dt: number, heat: number, holder: Player?)
	local blink = now < f.blinkUntil
	local yawn = mood == "Idle" and now < f.yawnUntil
	if f.body then
		f.body.Color = LIME:Lerp(HOT, math.clamp(heat, 0, 1))
	end
	if f.steam then
		f.steam.Enabled = mood == "Panic"
	end
	if f.heads then
		local desiredKey = if mood ~= "Idle" then mood elseif yawn then "Yawn" elseif blink then "Blink" else "Idle"
		if not f.heads[desiredKey] then
			desiredKey = "Idle"
		end

		-- Smooth crunch-in transition: calm and subtle on idle, crisp pop on reactions
		if desiredKey ~= f.targetKey then
			f.targetKey = desiredKey
			if f.shownKey == desiredKey then
				f.transPhase = "settle"
				f.transT = 0.45
			else
				f.transPhase = "crunch"
				f.transT = 0
			end
		end
		if f.transPhase == "crunch" then
			local dur = if desiredKey == "Blink" then CRUNCH_SEC * 0.55 elseif desiredKey == "Idle" then CRUNCH_SEC * 1.15 else CRUNCH_SEC
			f.transT = math.min(1, f.transT + dt / math.max(0.02, dur))
			if f.shownKey ~= f.targetKey and f.transT >= 0.5 then
				f.shownKey = f.targetKey
			end
			if f.transT >= 1 then
				f.shownKey = f.targetKey
				f.transPhase = "settle"
				f.transT = 0
			end
		elseif f.transPhase == "settle" then
			local dur = if f.shownKey == "Blink" then SETTLE_SEC * 0.5 elseif f.shownKey == "Idle" then SETTLE_SEC * 1.2 else SETTLE_SEC
			f.transT = math.min(1, f.transT + dt / math.max(0.04, dur))
			if f.transT >= 1 then
				f.transPhase = "none"
				f.transT = 1
			end
		end

		-- Movement & jump velocity + camera turn deltas for loose spring physics
		local speed = 0
		local velY = 0
		if holder and holder.Character then
			local hrp = holder.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				local vel = hrp.AssemblyLinearVelocity
				speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
				velY = vel.Y
			end
		end
		local accelY = math.clamp((velY - f.lastVelY) / math.max(dt, 0.016), -80, 80)
		f.lastVelY = velY

		local wantWalk = math.clamp(speed / 16, 0, 1.25)
		f.walkAmp += (wantWalk - f.walkAmp) * math.min(1, dt * 6)
		if speed > 0.6 then
			f.walkPhase = (f.walkPhase + dt * (4.8 + speed * 0.28)) % (math.pi * 2)
		end

		local dYaw, dPitch = 0, 0
		local cam = workspace.CurrentCamera
		if holder == Players.LocalPlayer and cam then
			local lv = cam.CFrame.LookVector
			local yaw = math.atan2(-lv.X, -lv.Z)
			local pitch = math.asin(math.clamp(lv.Y, -1, 1))
			dYaw = (yaw - f.lastCamYaw + math.pi * 3) % (math.pi * 2) - math.pi
			dPitch = pitch - f.lastCamPitch
			f.lastCamYaw = yaw
			f.lastCamPitch = pitch
		end

		-- Subtle organic micro-twitches ("nerves") on antennae, eyes, head, or body sac
		if now >= f.nextTwitch then
			f.twitchUntil = now + 0.16
			f.nextTwitch = now + 1.2 + math.random() * 1.9
			f.twitchKind = math.random(1, 4) -- 1 = antenna flick, 2 = eye dart, 3 = head shiver, 4 = sac quiver
			f.twitchDir = Vector2.new((math.random() - 0.5) * 2, (math.random() - 0.5) * 2)
			if f.twitchKind == 1 then
				f.antSpring.v += Vector3.new(f.twitchDir.X * 34, f.twitchDir.Y * 26, f.twitchDir.X * 38)
			elseif f.twitchKind == 3 then
				f.headSpring.v += Vector3.new(f.twitchDir.X * 16, f.twitchDir.Y * 12, f.twitchDir.X * 18)
			elseif f.twitchKind == 4 then
				f.sacVel += 3.5
			end
		end
		local twitchEnv = if now < f.twitchUntil then math.sin(((f.twitchUntil - now) / 0.16) * math.pi) else 0

		-- Spring-damped secondary motion (camera turn lag, walk/jump inertia, recoil)
		local headTarget = Vector3.new(
			math.clamp(-dYaw * 48, -16, 16),
			math.clamp(-dPitch * 42 - accelY * 0.24, -15, 15),
			math.clamp(dYaw * 32, -14, 14)
		)
		stepSpring3(f.headSpring, headTarget, 11.5, 0.34, dt)
		local antTarget = Vector3.new(
			math.clamp(-dYaw * 85 - f.headSpring.x.X * 1.2, -32, 32),
			math.clamp(-dPitch * 75 - accelY * 0.38 - f.headSpring.x.Y * 1.1, -30, 30),
			math.clamp(dYaw * 58 - math.sin(f.walkPhase) * 14 * f.walkAmp, -30, 30)
		)
		stepSpring3(f.antSpring, antTarget, 8.2, 0.22, dt)

		-- Decay per-shot crunch pulse & spring-driven pink sac squeeze (compresses inward, puffs back out smoothly)
		f.shotPulse = math.max(0, f.shotPulse - dt / math.max(0.05, SHOT_PULSE_DECAY))
		local hStep = math.min(dt, 0.05)
		local sacAcc = (0 - f.sacSqueeze) * (14 * 14) - f.sacVel * (2 * 0.42 * 14)
		f.sacVel += sacAcc * hStep
		f.sacSqueeze = math.clamp(f.sacSqueeze + f.sacVel * hStep, -0.45, 1.35)

		-- Slower, calmer idle breathing + loose spring/walk/reaction deformation
		local breath = math.sin(now * BREATH_RATE) * BREATH_AMP
		local walkBob = math.sin(f.walkPhase * 2) * WALK_BOB_AMP * f.walkAmp
		local walkTilt = math.sin(f.walkPhase) * WALK_TILT_DEG * f.walkAmp

		local sx, sy, sz = 1 + breath, 1 - breath * 0.85, 1 + breath * 0.55
		local pitchDeg = f.headSpring.x.Y
		local yawDeg = f.headSpring.x.X
		local rollDeg = walkTilt + f.headSpring.x.Z
		local posOff = Vector3.new(
			math.clamp(f.headSpring.x.X * 0.0025, -0.025, 0.025),
			walkBob + breath * 0.22 + math.clamp(f.headSpring.x.Y * 0.0025, -0.03, 0.03),
			0
		)

		if f.shownKey == "Mad" then
			local grit = math.sin(now * 24) * 0.018
			sx *= 1.05 + grit + f.shotPulse * 0.11
			sy *= 0.94 - grit - f.shotPulse * 0.11
			sz *= 1.04 + f.shotPulse * 0.08
			pitchDeg += SHOT_TILT_DEG * (0.3 + f.shotPulse * 0.85)
			posOff += Vector3.new(0, -0.02 * f.shotPulse, 0.025 * f.shotPulse)
		elseif f.shownKey == "Panic" then
			local wob = math.sin(now * PANIC_RATE) * PANIC_AMP
			local wob2 = math.cos(now * (PANIC_RATE * 0.85)) * PANIC_AMP
			sx *= 0.96 + wob
			sy *= 1.06 - wob
			sz *= 0.97 + wob2
			rollDeg += math.sin(now * 20) * 4.5
			yawDeg += math.cos(now * 17) * 3.0
			posOff += Vector3.new(math.sin(now * 28) * 0.012, math.abs(wob) * 0.28, 0)
		elseif f.shownKey == "Yawn" then
			local yw = 0.5 + 0.5 * math.sin(now * 2.4)
			sx *= 0.95
			sy *= 1.08 + yw * 0.03
			sz *= 0.97
			pitchDeg += YAWN_TILT_DEG
			posOff += Vector3.new(0, 0.018, 0)
		elseif f.shownKey == "Blink" then
			sx *= 1.03
			sy *= 0.95
			sz *= 1.02
			pitchDeg -= 1.5
		end

		-- Apply crunch-in / smooth damped-settle envelope (gentle on idle, crisp pop on reactions)
		local crunchVec, crunchPitch = crunchProfile(f.targetKey)
		if f.transPhase == "crunch" then
			local e = f.transT * f.transT
			local cScale = Vector3.one:Lerp(crunchVec, e)
			sx *= cScale.X
			sy *= cScale.Y
			sz *= cScale.Z
			pitchDeg += crunchPitch * e
			posOff += Vector3.new(0, -0.022 * e, 0)
		elseif f.transPhase == "settle" then
			local t = f.transT
			local inv = 1 - t
			local bounce = if f.shownKey == "Idle" then 0.5 else 1.25
			local env = inv * inv * math.cos(t * math.pi * bounce)
			local cScale = Vector3.one:Lerp(crunchVec, env)
			sx *= cScale.X
			sy *= cScale.Y
			sz *= cScale.Z
			pitchDeg += crunchPitch * env
			posOff += Vector3.new(0, -0.018 * env, 0)
		end

		local animCF = CFrame.new(posOff) * CFrame.fromEulerAnglesYXZ(math.rad(pitchDeg), math.rad(yawDeg), math.rad(rollDeg))
		local activeKey = f.shownKey
		for k, entry in f.heads do
			if not entry.part.Parent then
				continue
			end
			local show = k == activeKey
			entry.part.Transparency = if show then 0 else 1
			if show then
				entry.part.Size = Vector3.new(entry.baseSize.X * sx, entry.baseSize.Y * sy, entry.baseSize.Z * sz)
				if entry.weld and entry.weld.Parent and entry.baseC0 then
					entry.weld.C0 = entry.baseC0 * animCF
				else
					entry.part:SetAttribute("FaceAnimCF", animCF)
				end
			else
				if entry.part.Size ~= entry.baseSize then
					entry.part.Size = entry.baseSize
				end
				if not entry.weld then
					entry.part:SetAttribute("FaceAnimCF", nil)
				end
			end
		end

		-- Head pivot in unscaled gun-root space so eyes & antennae stay locked to the squishing/tilting head
		local headDef = DEF.Heads and (DEF.Heads[activeKey] or DEF.Heads.Idle)
		local headPivot = if headDef and typeof(headDef.At) == "Vector3" then headDef.At * APP_SCALE else Vector3.new(0, 1.079, 0.138) * APP_SCALE

		-- Active eye-tracking + nerve micro-darts, anchored to head squash/stretch & rotation
		local spec = headDef and headDef.Eyes
		local targetLook: Vector2
		if mood == "Mad" then
			targetLook = Vector2.new(math.sin(now * 21) * 0.055, -0.05 + math.cos(now * 18) * 0.035)
		elseif mood == "Panic" then
			targetLook = Vector2.new(math.sin(now * 28) * 0.13, math.cos(now * 25) * 0.1)
		else
			local turnBias = math.clamp(dYaw * 3.5, -0.2, 0.2)
			local nerveEye = if f.twitchKind == 2 then f.twitchDir * (0.12 * twitchEnv) else Vector2.zero
			targetLook = Vector2.new(
				math.clamp(f.look.X + turnBias + nerveEye.X, -0.35, 0.35),
				math.clamp(f.look.Y + math.sin(f.walkPhase) * 0.03 * f.walkAmp + nerveEye.Y, -0.25, 0.25)
			)
		end
		local alpha = 1 - math.exp(-EYE_TRACK_SPEED * dt)
		f.currentLook = f.currentLook:Lerp(targetLook, alpha)

		local eyeScale = APP_SCALE * (if f.isFP then f.fpScale else 1)
		for i, eyeEntry in f.eyeList or {} do
			local eye = eyeEntry.part
			if not eye.Parent then
				continue
			end
			local e = spec and spec[i]
			eye.Transparency = if e then 0 else 1
			if e then
				local size = Vector3.one * (e[2] * 2 * eyeScale)
				if (eye.Size - size).Magnitude > 1e-4 then
					eye.Size = size
				end
				local rel = (e[1] * APP_SCALE) - headPivot
				local relScaled = Vector3.new(rel.X * sx, rel.Y * sy, rel.Z * sz)
				local eyePos = headPivot + (animCF * relScaled)
				local eyeCF = CFrame.new(eyePos) * animCF.Rotation * CFrame.Angles(f.currentLook.Y * 1.4, f.currentLook.X * 1.4, 0)
				if eyeEntry.weld and eyeEntry.weld.Parent then
					eyeEntry.weld.C0 = eyeCF
				else
					eye:SetAttribute("FaceEyeCF", eyeCF)
				end
			elseif not eyeEntry.weld then
				eye:SetAttribute("FaceEyeCF", nil)
			end
		end

		-- Antennae anchored to head squash/stretch + loose floppy spring & micro-twitch nerves
		for idx, ant in f.antennae do
			if ant.part.Parent then
				local side = if ant.baseC0.Position.X < 0 then -1 else 1
				local rel = ant.baseC0.Position - headPivot
				local relScaled = Vector3.new(rel.X * sx, rel.Y * sy, rel.Z * sz)
				local antPos = headPivot + (animCF * relScaled)
				local idleSway = math.sin(now * 2.2 + idx * 1.3) * 4.5
				local twitchKick = if f.twitchKind == 1 then twitchEnv * 18 * side else 0
				local flop = CFrame.fromEulerAnglesYXZ(
					math.rad(f.antSpring.x.Y + f.shotPulse * -22),
					math.rad(f.antSpring.x.X * 0.85),
					math.rad(f.antSpring.x.Z + idleSway + twitchKick)
				)
				local antCF = CFrame.new(antPos) * animCF.Rotation * ant.baseC0.Rotation * flop
				if ant.weld then
					ant.weld.C0 = antCF
				else
					ant.part:SetAttribute("FaceEyeCF", antCF)
				end
			end
		end

		-- Pink back sac / body squeeze on shot (compresses inward & puffs back out smoothly) + loose spring sway
		for _, sac in f.sacParts do
			if sac.part.Parent then
				local sq = f.sacSqueeze
				local bBreath = breath * 0.65
				local bx = 1 - sq * 0.18 + bBreath
				local by = 1 - sq * 0.15 - bBreath * 0.55
				local bz = 1 + sq * 0.11
				sac.part.Size = Vector3.new(sac.baseSize.X * bx, sac.baseSize.Y * by, sac.baseSize.Z * bz)
				local sacCF = CFrame.new(0, -sq * 0.02, sq * 0.05) * CFrame.fromEulerAnglesYXZ(
					math.rad(f.headSpring.x.Y * 0.35),
					math.rad(f.headSpring.x.X * 0.3),
					math.rad(f.headSpring.x.Z * 0.35)
				)
				if sac.weld then
					sac.weld.C0 = sac.baseC0 * sacCF
				else
					sac.part:SetAttribute("FaceAnimCF", sacCF)
				end
			end
		end
		return
	end
	local img = f.image
	if img and IMAGES then
		local key = if mood ~= "Idle" then mood elseif yawn then "Yawn" elseif blink then "Blink" else "Idle"
		img.Image = IMAGES[key] or IMAGES.Idle or ""
		return
	end
	local wobble = math.sin(now * 30) * 0.03
	-- squash and stretch: a mad scrunch (wide and short) on each shot, a panicky wobble, a slow breath at rest
	local sx: number, sy: number = 1, 1
	if mood == "Mad" then
		sx, sy = 1.12, 0.86
	elseif mood == "Panic" then
		sx, sy = 0.94 + wobble * 2, 1.08 - wobble * 2
	elseif yawn then
		sx, sy = 0.95, 1.1
	else
		local b = math.sin(now * 2.2) * 0.025
		sx, sy = 1 + b, 1 - b
	end
	f.root.Size = UDim2.fromScale(sx, sy)
	for i, e in f.eyes do
		local side = if i == 1 then -1 else 1
		local lid: number, pupilSize: number, browY: number, browTilt: number, look: Vector2 = 0.1, 0.45, 0.2, 0, Vector2.zero
		if mood == "Mad" then
			lid, pupilSize, browY, browTilt, look = 0.35, 0.5, 0.26, 25 * side, Vector2.new(math.sin(now * 23 + i) * 0.05, math.cos(now * 19) * 0.04)
		elseif mood == "Panic" then
			lid, pupilSize, browY, browTilt, look = 0, 0.22, 0.14, -20 * side, Vector2.new(wobble, wobble)
		else
			lid = if blink then 1 elseif yawn then 0.65 else 0.1
			pupilSize, browY, browTilt, look = 0.45, 0.2, 0, f.look
		end
		e.lid.Size = UDim2.fromScale(1, lid)
		e.pupil.Size = UDim2.fromScale(pupilSize, pupilSize)
		e.pupil.Position = UDim2.fromScale(0.5 + look.X, 0.55 + look.Y)
		e.white.Size = if mood == "Panic" then UDim2.fromScale(0.4, 0.62) else UDim2.fromScale(0.36, 0.56)
		e.brow.Position = UDim2.fromScale(if i == 1 then 0.28 else 0.72, browY)
		e.brow.Rotation = browTilt
	end
	local m = f.mouth
	if mood == "Mad" then -- yelling: wide open, top teeth and tongue
		m.Size = UDim2.fromScale(0.5 + wobble, 0.3)
		f.teeth.Visible = true
		f.tongue.Visible = true
	elseif mood == "Panic" then -- a wobbly "O"
		m.Size = UDim2.fromScale(0.16 + wobble, 0.2 - wobble)
		f.teeth.Visible = false
		f.tongue.Visible = false
	elseif yawn then -- a big yawn
		m.Size = UDim2.fromScale(0.3, 0.32)
		f.teeth.Visible = false
		f.tongue.Visible = true
	else -- a small content line
		m.Size = UDim2.fromScale(0.26, 0.06)
		f.teeth.Visible = false
		f.tongue.Visible = false
	end
	for i, d in f.sweat do
		d.Visible = mood == "Panic"
		if d.Visible then
			local t = (now * 1.2 + i * 0.5) % 1
			d.Position = UDim2.fromScale(if i == 1 then 0.08 else 0.92, 0.15 + t * 0.7)
			d.BackgroundTransparency = t * 0.8
		end
	end
end

local scanClock = 0
RunService:BindToRenderStep("AlienBlasterFace", Enum.RenderPriority.Camera.Value + 3, function(dt)
	scanClock += dt
	if scanClock >= 0.1 then -- find held blasters (and forget gone ones)
		scanClock = 0
		for part in faces do
			if not part:IsDescendantOf(workspace) then
				faces[part] = nil
			end
		end
		for _, p in Players:GetPlayers() do
			local held = p.Character and p.Character:FindFirstChild("HeldTool")
			if held and held:GetAttribute("Gun") == "AlienBlaster" then
				local facePart = held:FindFirstChild("Face")
				if facePart and facePart:IsA("BasePart") and not faces[facePart] then
					faces[facePart] = makeFace(facePart)
				end
			end
		end
		local cam = workspace.CurrentCamera -- the first-person copy in the camera
		for _, d in if cam then cam:GetDescendants() else {} do
			if d.Name == "Face" and d:IsA("BasePart") and not faces[d] and d.Parent and d.Parent:GetAttribute("Gun") == "AlienBlaster" then
				faces[d] = makeFace(d)
			end
		end
	end
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local cam = workspace.CurrentCamera
	for part, f in faces do
		if not part.Parent or not part:IsDescendantOf(workspace) then
			faces[part] = nil
			continue
		end
		if cam and (cam.CFrame.Position - part.Position).Magnitude > 120 then
			continue
		end
		local holder = holderOf(part)
		local hot = holder and holder:GetAttribute("BlasterHot") == true
		local shotAt = holder and holder:GetAttribute("BlasterShotAt")
		local heat = holder and holder:GetAttribute("BlasterHeat")
		local localShot = if holder == Players.LocalPlayer then holder:GetAttribute("LastShot") else nil
		local triggered = false
		if typeof(shotAt) == "number" and shotAt ~= f.lastShot then
			f.lastShot = shotAt
			triggered = true
		end
		if typeof(localShot) == "number" and localShot ~= f.lastLocalShot then
			f.lastLocalShot = localShot
			triggered = true
		end
		if triggered then
			f.pulseAt = now
			f.shotPulse = 1
			f.sacSqueeze = math.max(f.sacSqueeze, 0.85)
			f.sacVel = 9.5
			f.headSpring.v += Vector3.new((math.random() - 0.5) * 30, -48, (math.random() - 0.5) * 24)
			f.antSpring.v += Vector3.new((math.random() - 0.5) * 58, -88, (math.random() - 0.5) * 52)
		end
		local localMad = holder == Players.LocalPlayer and f.pulseAt > 0 and (now - f.pulseAt) < MAD_SECONDS
		local mood = if hot then "Panic" elseif (typeof(shotAt) == "number" and serverNow - shotAt < MAD_SECONDS) or localMad then "Mad" else "Idle"
		if mood == "Idle" then
			if now >= f.nextBlink then
				f.blinkUntil = now + 0.13
				f.nextBlink = now + 2 + math.random() * 2.5
			end
			if now >= f.nextLook then
				f.look = Vector2.new((math.random() - 0.5) * 0.4, (math.random() - 0.5) * 0.25)
				f.nextLook = now + 1.2 + math.random() * 2
			end
			if now >= f.nextYawn then
				f.yawnUntil = now + 1.6
				f.nextYawn = now + 12 + math.random() * 10
			end
		else
			f.nextYawn = math.max(f.nextYawn, now + 8) -- no yawning mid-fight
		end
		local pulse = math.max(0, 1 - (now - f.pulseAt) / 0.25)
		local shooting = (now - f.pulseAt) < NOZZLE_SHOOT_HOLD
		local nozzleTarget = if shooting then 1 else 0
		local nozzleSpeed = if nozzleTarget > f.nozzleOpen then NOZZLE_OPEN_SPEED else NOZZLE_CLOSE_SPEED
		f.nozzleOpen += (nozzleTarget - f.nozzleOpen) * (1 - math.exp(-nozzleSpeed * dt))
		if f.nozzleOpen < 1e-3 and nozzleTarget == 0 then
			f.nozzleOpen = 0
		end
		for _, v in f.vents do
			if v.isNozzle and v.part.Parent then
				v.part.Color = v.color:Lerp(Color3.new(1, 1, 1), pulse * 0.85)
				local k = 1 + f.nozzleOpen * (NOZZLE_OPEN_SCALE - 1)
				local kx = 1 + f.nozzleOpen * 0.28
				v.part.Size = Vector3.new(v.baseSize.X * kx, v.baseSize.Y * k, v.baseSize.Z * k)
			end
		end
		local heatVal = if typeof(heat) == "number" then math.clamp(heat, 0, 1) else 0
		draw(f, mood, now, dt, heatVal, holder)
		-- Liquid-reactive side tank (Goo inside GooCan): full when cool, drains from top anchored to bottom, sloshes on walk/fire, refills on cooldown
		local tank = f.gooTank
		if tank and tank.part.Parent then
			local targetFill = if hot then 0.04 else math.clamp(1 - heatVal, 0.04, 1)
			local fillSpeed = if targetFill < f.gooFill then 14 else 7.5
			f.gooFill += (targetFill - f.gooFill) * (1 - math.exp(-fillSpeed * dt))
			local slosh = (math.sin(f.walkPhase) * 0.055 * f.walkAmp + math.sin(now * 36) * 0.075 * f.shotPulse + math.sin(now * 3.1) * 0.014) * math.min(1, f.gooFill * 1.8)
			local effFill = math.clamp(f.gooFill + slosh, 0.03, 1.0)
			local invScale = if f.isFP and f.fpScale > 1e-4 then 1 / f.fpScale else 1
			local tiltDeg = math.sin(f.walkPhase) * 2.5 * f.walkAmp + math.sin(now * 34) * 3.2 * f.shotPulse
			local gooAnimCF: CFrame
			if tank.isCylinder then
				local baseH = tank.baseSize.X
				local newH = math.max(0.01, baseH * effFill)
				tank.part.Size = Vector3.new(newH, tank.baseSize.Y, tank.baseSize.Z)
				local shift = -tank.upSign * (baseH - newH) * 0.5 * invScale
				gooAnimCF = CFrame.new(shift, 0, 0) * CFrame.Angles(0, 0, math.rad(tiltDeg))
			else
				local baseH = tank.baseSize.Y
				local newH = math.max(0.01, baseH * effFill)
				tank.part.Size = Vector3.new(tank.baseSize.X, newH, tank.baseSize.Z)
				local shift = -tank.upSign * (baseH - newH) * 0.5 * invScale
				gooAnimCF = CFrame.new(0, shift, 0) * CFrame.Angles(0, 0, math.rad(tiltDeg))
			end
			if tank.weld then
				tank.weld.C0 = tank.baseC0 * gooAnimCF
			else
				tank.part:SetAttribute("FaceAnimCF", gooAnimCF)
			end
		end
	end
end)
