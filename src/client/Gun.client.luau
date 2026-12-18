--!strict
-- Shooters (A-AI 2026-12-12, brother A: "Send all five"; Config.GUNS, GunService decides every shot).
-- With the Gun slot picked (Toolbar, HudBus "Tool" = "Gun", "Gun" = which one):
--   PC: click (hold = keep shooting) where the mouse points.
--   Phone: the big 💥 Shoot button (MobileHud "Shoot"); controller: R2 (MobileHud "Main" -> "Shoot").
--   Phone / controller aim: a ring soft-locks onto the nearest enemy in front within the gun's Range (or an open boss
--   weak spot); the shot goes there and you turn to face it. No ring: straight ahead (the middle of the screen).
-- Each shot here is only the look (arm-out pose, recoil, muzzle flash, sound, a pooled tracer); the server's own ray
-- says what was hit and the hit marker pops at that real point (HitMarkerService). No Scrap: a dry click and the Scrap
-- picture pops up (server "Empty").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx"))

local G = Config.GUNS
local GUNS: { [string]: any } = {}
for _, g in G.List do
	GUNS[g.Name] = g
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Gun") :: RemoteEvent

local function gunNow(): any
	if HudBus.GetState("Tool") ~= "Gun" then
		return nil
	end
	local name = HudBus.GetState("Gun")
	return if typeof(name) == "string" then GUNS[name] else nil
end

-- In your hand (the server shows it to everyone).
-- The 3rd-person braced gun stance (bent elbows, support hand, breathing sway, recoil) is driven in PreSimulation by
-- HeldPose.client so it never gets stuck in Roblox's stiff straight-out tool-hold track across tool switches or swimming.

local sentHold: string? = nil
local function stopLegacyHoldAnim(char: Model?)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	for _, t in animator:GetPlayingAnimationTracks() do
		if t.Animation and t.Animation.AnimationId == G.HoldAnim then
			t:Stop(0)
		end
	end
end

local function syncHold()
	local gun = gunNow()
	local name: string? = if gun and CanAct.Check(player) and player:GetAttribute("InLobby") ~= true then gun.Name else nil
	local char = player.Character
	local curTool = char and char:FindFirstChild("HeldTool")
	local hasMatching = curTool ~= nil and curTool:GetAttribute("Tool") == "Gun" and curTool:GetAttribute("Gun") == name
	if name ~= sentHold or (name ~= nil and not hasMatching) then
		sentHold = name
		remote:FireServer("Hold", name)
	end
	stopLegacyHoldAnim(char)
end

-- Pooled looks (phones: nothing made per shot) ------------------------------------------------------------------------

local fxFolder = Instance.new("Folder")
fxFolder.Name = "GunFx"
fxFolder.Parent = workspace

local function fxPart(shape: Enum.PartType): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Transparency = 1
	p.Size = Vector3.new(0.3, 0.3, 0.3)
	p.Parent = fxFolder
	return p
end

type Flight = { part: Part, shell: Part?, light: PointLight?, from: Vector3, to: Vector3, t0: number, len: number, gun: any, mine: boolean, what: string?, size: Vector3, shellSize: Vector3?, wet: boolean?, arcHeight: number? }
local pool: { Part } = {}
local trails: { [Part]: Trail } = {}
local gooShells: { [Part]: Part } = {}
local gooLights: { [Part]: PointLight } = {}
for i = 1, G.ProjectilePool do
	local p = fxPart(Enum.PartType.Block)
	pool[i] = p
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = p, p
	local tr = Instance.new("Trail") -- each gun's own streak (G.ShotFx); off for the older guns
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.LightEmission = 1
	tr.FaceCamera = true
	tr.Transparency = NumberSequence.new(0.1, 1)
	tr.Enabled = false
	tr.Parent = p
	trails[p] = tr
	local sh = fxPart(Enum.PartType.Ball) -- translucent outer slime shell for 3D Blorp plasma blobs
	sh.Name = "GooShell"
	sh.Material = Enum.Material.ForceField
	sh.Transparency = 1
	gooShells[p] = sh
	local pl = Instance.new("PointLight")
	pl.Range = 7
	pl.Brightness = 0
	pl.Shadows = false
	pl.Enabled = false
	pl.Parent = p
	gooLights[p] = pl
end

local splatEmitterPart = fxPart(Enum.PartType.Ball)
splatEmitterPart.Name = "GooImpactSplash"
local impactSplash = Instance.new("ParticleEmitter")
impactSplash.Name = "Droplets"
impactSplash.Enabled = false
impactSplash.LightEmission = 0.85
impactSplash.LightInfluence = 0.15
impactSplash.Lifetime = NumberRange.new(0.22, 0.45)
impactSplash.Speed = NumberRange.new(8, 22)
impactSplash.SpreadAngle = Vector2.new(180, 180)
impactSplash.Acceleration = Vector3.new(0, -36, 0)
impactSplash.Drag = 2.5
impactSplash.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.34),
	NumberSequenceKeypoint.new(0.5, 0.24),
	NumberSequenceKeypoint.new(1, 0),
})
impactSplash.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.05),
	NumberSequenceKeypoint.new(1, 1),
})
impactSplash.Parent = splatEmitterPart
local FX = G.ShotFx or {}
local function fxPool(n: number, shape: Enum.PartType, material: Enum.Material): { Part }
	local t = {}
	for i = 1, n do
		local p = fxPart(shape)
		p.Material = material
		t[i] = p
	end
	return t
end
local casings, nextCasing = fxPool(6, Enum.PartType.Cylinder, Enum.Material.Metal), 1
local splats, nextSplat = fxPool(4, Enum.PartType.Cylinder, Enum.Material.Neon), 1
local nextPool = 1
local flights: { Flight } = {}

local puffs: { Part } = {}
for i = 1, 8 do
	puffs[i] = fxPart(Enum.PartType.Ball)
end
local nextPuff = 1

local flash = fxPart(Enum.PartType.Ball)
local flashLight = Instance.new("PointLight")
flashLight.Range = 8
flashLight.Brightness = 0
flashLight.Shadows = false
flashLight.Parent = flash

local gooBurst = Instance.new("ParticleEmitter")
gooBurst.Name = "MuzzleGooBurst"
gooBurst.Enabled = false
gooBurst.LightEmission = 1
gooBurst.LightInfluence = 0
gooBurst.Lifetime = NumberRange.new(0.14, 0.28)
gooBurst.Speed = NumberRange.new(6, 15)
gooBurst.SpreadAngle = Vector2.new(32, 32)
gooBurst.Drag = 4
gooBurst.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.22),
	NumberSequenceKeypoint.new(0.4, 0.16),
	NumberSequenceKeypoint.new(1, 0),
})
gooBurst.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.1),
	NumberSequenceKeypoint.new(1, 1),
})
gooBurst.Parent = flash

local function puff(at: Vector3, color: Color3, size: number)
	local p = puffs[nextPuff]
	nextPuff = nextPuff % #puffs + 1
	p.Color = color
	p.Size = Vector3.new(size * 0.3, size * 0.3, size * 0.3)
	p.Position = at
	p.Transparency = 0.2
	TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(size, size, size),
		Transparency = 1,
	}):Play()
end

local function muzzleFlash(at: Vector3, color: Color3)
	flash.Color = color
	flash.Position = at
	flash.Size = Vector3.new(0.5, 0.5, 0.5)
	flash.Transparency = 0.1
	flashLight.Color = color
	flashLight.Brightness = 3
	TweenService:Create(flash, TweenInfo.new(0.09), { Size = Vector3.new(1.3, 1.3, 1.3), Transparency = 1 }):Play()
	TweenService:Create(flashLight, TweenInfo.new(0.12), { Brightness = 0 }):Play()
end

-- A spent casing / shell kicked out to the right, spinning, falling and fading (G.ShotFx[gun].Casing).
local function eject(at: Vector3, right: Vector3, fx: any)
	local c = casings[nextCasing]
	nextCasing = nextCasing % #casings + 1
	c.Color = fx.Casing
	c.Size = fx.CasingSize
	c.Transparency = 0
	c.CFrame = CFrame.new(at)
	local mid = at + right * 0.9 + Vector3.new(0, 0.7, 0)
	local land = at + right * 1.7 + Vector3.new(0, -2.5, 0)
	TweenService:Create(c, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(mid) * CFrame.Angles(3, 1, 2) }):Play()
	task.delay(0.18, function()
		TweenService:Create(c, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(land) * CFrame.Angles(6, 2, 5), Transparency = 1 }):Play()
	end)
end

-- Once per shot (mine or a crewmate's): the gun's casing and muzzle smoke.
local function shotFx(gun: any, muzzle: Vector3, to: Vector3)
	local fx = FX[gun.Name]
	if not fx then
		return
	end
	local dir = to - muzzle
	local right = if dir.Magnitude > 0.01 then dir.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis
	if fx.Casing then
		eject(muzzle - (if dir.Magnitude > 0.01 then dir.Unit else Vector3.zero) * 0.6, right, fx)
	end
	if fx.Smoke then
		puff(muzzle, Color3.fromRGB(215, 215, 215), 2.6)
	end
end

-- The gun reacts in the shooter's hand (G.React): a light kick back + muzzle tip on the HandGrip weld that settles,
-- and for ray guns a bright bolt beam, a bigger glow flash and a light pulse through the gun. Looks only.
local REACT = G.React or {}
local kickBase: { [Weld]: CFrame } = {}
local kickTween: { [Weld]: Tween } = {}
local rayHolder = fxPart(Enum.PartType.Block) -- at the world origin: its attachments' Position = world position
rayHolder.CFrame = CFrame.identity
local rays: { { beam: Beam, a0: Attachment, a1: Attachment } } = {}
for i = 1, 3 do
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = rayHolder, rayHolder
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera = true
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Segments = 1
	b.Enabled = false
	b.Parent = rayHolder
	rays[i] = { beam = b, a0 = a0, a1 = a1 }
end
local nextRay = 1

local function gunReact(char: Model?, gun: any, muzzle: Vector3, to: Vector3)
	local held = char and char:FindFirstChild("HeldTool")
	local kick = REACT.Kick and REACT.Kick[gun.Name]
	local grip = held and held:FindFirstChild("HandGrip", true)
	if kick and grip and grip:IsA("Weld") then
		local base = kickBase[grip]
		if not base then
			base = grip.C1
			kickBase[grip] = base
			grip:SetAttribute("BaseC1", base)
			grip.Destroying:Once(function()
				kickBase[grip] = nil
				kickTween[grip] = nil
			end)
		end
		local old = kickTween[grip]
		if old then
			old:Cancel()
		end
		-- the item moves +Z (back, the gun points -Z) and tips its muzzle up about the grip
		local back = (CFrame.new(0, 0, kick[1]) * CFrame.Angles(math.rad(kick[2]), 0, 0)):Inverse() * base
		local out = TweenService:Create(grip, TweenInfo.new(REACT.KickOut or 0.04, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { C1 = back })
		out:Play()
		kickTween[grip] = out
		out.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and grip.Parent then
				local settle = TweenService:Create(grip, TweenInfo.new(REACT.Settle or 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { C1 = base })
				kickTween[grip] = settle
				settle:Play()
			end
		end)
	end
	local ray = REACT.Ray and REACT.Ray[gun.Name]
	if not ray then
		return
	end
	do
		local r = rays[nextRay]
		nextRay = nextRay % #rays + 1
		r.a0.Position, r.a1.Position = muzzle, to
		r.beam.Color = ColorSequence.new(ray.Core, ray.Color or gun.Color)
		r.beam.Transparency = NumberSequence.new(0, 0.25)
		r.beam.Width0, r.beam.Width1 = ray.Width, ray.Width * 0.55
		r.beam.Enabled = true
		local fade = TweenService:Create(r.beam, TweenInfo.new(ray.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 })
		fade:Play()
		fade.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then
				r.beam.Enabled = false
			end
		end)
	end
	local flashCol = ray.Color or gun.Color
	local f = (ray.Flash or 1) * 0.85
	flash.Color = flashCol
	flash.CFrame = if (to - muzzle).Magnitude > 0.01 then CFrame.lookAt(muzzle, to) else CFrame.new(muzzle)
	flash.Size = Vector3.new(0.45, 0.45, 0.45)
	flash.Transparency = 0.05
	flashLight.Color = flashCol
	flashLight.Brightness = math.min(ray.Pulse or 3.2, 4)
	TweenService:Create(flash, TweenInfo.new(0.12), { Size = Vector3.new(f, f, f), Transparency = 1 }):Play()
	TweenService:Create(flashLight, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	gooBurst.Color = ColorSequence.new(ray.Core, flashCol)
	gooBurst:Emit(14)
	puff(muzzle, flashCol, f * 0.7) -- tight glow puff at the muzzle opening only
end

-- a/guns-3: where a shot's line first meets the open sea (the rays ignore water, so they run on to the sea floor):
-- nil if it stays above the water or this is not open water (a deck, land).
local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local function seaCross(from: Vector3, to: Vector3): Vector3?
	if to.Y > SEA_Y + 1 or from.Y < SEA_Y - 0.5 or from.Y - to.Y < 0.01 then
		return nil
	end
	local at = from:Lerp(to, math.clamp((from.Y - SEA_Y) / (from.Y - to.Y), 0, 1))
	local top = WaterFx.Top(at)
	if not top then
		return nil
	end
	return Vector3.new(at.X, top, at.Z)
end

local lastHitSound: { [string]: number } = {}
local function hitSound(name: string, at: Vector3)
	local now = os.clock()
	if now - (lastHitSound[name] or -math.huge) < (G.HitGap or 0.08) then
		return -- six pellets = one rattle
	end
	lastHitSound[name] = now
	Audio.Play(name, at)
end

-- Where a shot lands: sparks, or a goo splat that sits a moment and fades (G.ShotFx[gun].Impact). On the sea: a water
-- splash and the splash sound instead of sparks (the goo still splats, floating on the top).
local function impact(gun: any, at: Vector3, wet: boolean?)
	local fx = FX[gun.Name]
	if fx and wet then
		WaterFx.Splash(at, fx.WaterSplash or 0.15)
		hitSound(G.HitWaterSound or "HitWater", at)
		if fx.Impact ~= "Splat" then
			return
		end
	elseif fx and fx.HitSound then
		hitSound(fx.HitSound, at)
	end
	if fx and fx.Impact == "Splat" then
		local s = splats[nextSplat]
		nextSplat = nextSplat % #splats + 1
		s.Color = gun.Color
		s.Size = Vector3.new(0.06, 0.4, 0.4)
		s.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
		s.Transparency = 0.08
		TweenService:Create(s, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(0.06, 2.3, 2.3) }):Play()
		TweenService:Create(s, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		splatEmitterPart.Position = at
		impactSplash.Color = ColorSequence.new(Color3.fromRGB(220, 255, 235), gun.Color)
		impactSplash:Emit(12)
		puff(at, gun.Color, 1.8)
	elseif fx and fx.Impact == "Sparks" then
		puff(at, Color3.fromRGB(255, 225, 130), if gun.Name == "ScopedRifle" then 1.6 else 0.9)
	end
end

-- The tracer's shape by gun: a harpoon rod, a nail, a flare ball, a water blob, a pipe slug.
local function launch(gun: any, from: Vector3, to: Vector3, mine: boolean, what: string?, arcHeight: number?)
	local p = pool[nextPool]
	nextPool = nextPool % #pool + 1
	local name = gun.Name
	local isBlorp = name == "AlienBlaster"
	local globMul = if arcHeight then 1.55 else 1
	p.Color = if isBlorp then Color3.fromRGB(225, 255, 238) else gun.Color
	p.Material = if name == "WaterCannon" then Enum.Material.Glass else Enum.Material.Neon
	p.Size = if name == "HarpoonGun" then Vector3.new(0.18, 0.18, 2.4)
		elseif name == "NailGun" then Vector3.new(0.1, 0.1, 0.7)
		elseif name == "FlareGun" then Vector3.new(0.7, 0.7, 0.7)
		elseif name == "WaterCannon" then Vector3.new(0.9, 0.9, 1.8)
		elseif name == "Pistol" then Vector3.new(0.12, 0.12, 1.2)
		elseif name == "PumpShotgun" then Vector3.new(0.18, 0.18, 0.6)
		elseif name == "ScopedRifle" then Vector3.new(0.1, 0.1, 3.2)
		elseif isBlorp then Vector3.new(0.46, 0.46, 0.66) * globMul
		else Vector3.new(0.8, 0.8, 0.8)
	p.Shape = if isBlorp then Enum.PartType.Ball else Enum.PartType.Block
	local shell: Part? = nil
	local shellSize: Vector3? = nil
	local light: PointLight? = nil
	if isBlorp then
		local sh = gooShells[p]
		sh.Color = gun.Color
		sh.Material = Enum.Material.Neon
		sh.Size = Vector3.new(0.84, 0.78, 1.18) * globMul
		sh.Transparency = 0.42
		sh.CFrame = CFrame.lookAt(from, to)
		shell = sh
		shellSize = sh.Size
		local pl = gooLights[p]
		pl.Color = gun.Color
		pl.Brightness = 2.2
		pl.Enabled = true
		light = pl
	else
		gooShells[p].Transparency = 1
		gooLights[p].Enabled = false
	end
	local fx = FX[name]
	local tr = trails[p]
	tr.Enabled = false
	tr:Clear()
	if fx and fx.Trail then
		local w = if isBlorp then 0.56 * globMul else (fx.TrailWidth or 0.1)
		tr.Attachment0.Position, tr.Attachment1.Position = Vector3.new(0, w / 2, 0), Vector3.new(0, -w / 2, 0)
		tr.Color = if isBlorp then ColorSequence.new(Color3.fromRGB(220, 255, 235), fx.Trail) else ColorSequence.new(fx.Trail)
		tr.Lifetime = if isBlorp then 0.24 else (fx.TrailLife or 0.1)
		tr.Enabled = true
	end
	p.Transparency = if name == "WaterCannon" then 0.3 else 0
	p.CFrame = CFrame.lookAt(from, to)
	local wet: boolean? = nil
	if fx then -- the new guns' shots stop at the top of the sea and splash there
		local cross = seaCross(from, to)
		if cross then
			to, wet = cross, true
		end
	end
	local visSpeed = if isBlorp then math.min(gun.Speed, 125) else gun.Speed
	local len = if arcHeight then G.Glob.FlightSeconds else math.max(0.04, (to - from).Magnitude / visSpeed)
	table.insert(flights, { part = p, shell = shell, light = light, from = from, to = to, t0 = os.clock(), len = len, gun = gun, mine = mine, what = what, size = p.Size, shellSize = shellSize, wet = wet, arcHeight = arcHeight })
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for i = #flights, 1, -1 do
		local f = flights[i]
		local k = (now - f.t0) / f.len
		if k >= 1 then
			f.part.Transparency = 1
			trails[f.part].Enabled = false
			if f.shell then
				f.shell.Transparency = 1
			end
			if f.light then
				f.light.Enabled = false
			end
			table.remove(flights, i)
			impact(f.gun, f.to, f.wet)
			local name = f.gun.Name
			local color = if name == "WaterCannon" or (f.wet and name ~= "AlienBlaster") then Color3.fromRGB(200, 240, 255) else f.gun.Color
			puff(f.to, color, if name == "PipeBlaster" then 4 elseif name == "WaterCannon" then 3.5 elseif name == "PumpShotgun" then 0.9 else 1.6)
		else
			local at = f.from:Lerp(f.to, k)
			if f.arcHeight then
				at += Vector3.yAxis * (f.arcHeight * 4 * k * (1 - k))
			elseif f.gun.Name == "FlareGun" then
				at += Vector3.new(0, math.sin(k * math.pi) * 2, 0) -- a little arc
			end
			local cf = CFrame.lookAt(at, f.to)
			f.part.CFrame = cf
			local fx = FX[f.gun.Name]
			if fx and fx.Goo then -- 3D glowing plasma core + pulsing outer slime shell
				local age = now - f.t0
				local w = math.sin(age * 42) * 0.22
				f.part.Size = f.size * Vector3.new(1 + w * 0.6, 1 - w * 0.6, 1 + w * 0.4)
				if f.shell and f.shellSize then
					local ws = math.sin(age * 34 + 1.1) * 0.24
					f.shell.Size = f.shellSize * Vector3.new(1 + ws, 1 - ws * 0.85, 1 + ws * 0.5)
					f.shell.CFrame = cf * CFrame.Angles(0, 0, age * 8)
				end
			end
		end
	end
end)

-- Aim: mouse on PC; a soft-lock ring on phones / controllers ---------------------------------------------------------

local FOLDERS = { "Mimics", "Mutants", "Iguanas", "Dogs", "NightHunters", "HoodBosses" }

local ring = Instance.new("BillboardGui")
ring.Name = "GunAimRing"
ring.Size = UDim2.fromScale(3.2, 3.2)
ring.AlwaysOnTop = true
ring.LightInfluence = 0
ring.Enabled = false
ring.Parent = player:WaitForChild("PlayerGui")
local ringFrame = Instance.new("Frame")
ringFrame.Size = UDim2.fromScale(1, 1)
ringFrame.BackgroundTransparency = 1
ringFrame.Parent = ring
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = ringFrame
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.Color = Color3.fromRGB(255, 80, 60)
	s.Parent = ringFrame
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(0.18, 0.18)
	dot.BackgroundColor3 = Color3.fromRGB(255, 80, 60)
	dot.Parent = ringFrame
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0.5, 0)
	dc.Parent = dot
end

local function headPos(): Vector3?
	local char = player.Character
	local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
	return if head and head:IsA("BasePart") then head.Position else nil
end

local function aimPartOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		local m = inst :: Model
		return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function alive(inst: Instance): boolean
	local state = inst:GetAttribute("State")
	if state == "Under" or state == "Beaten" or state == "Flop" or state == "Flee" then
		return false
	end
	local hp = inst:GetAttribute("Health")
	return not (typeof(hp) == "number" and hp <= 0)
end

local lockPart: BasePart? = nil
local function findLock(gun: any): BasePart?
	local from = headPos()
	local cam = workspace.CurrentCamera
	if not from or not cam then
		return nil
	end
	local look = cam.CFrame.LookVector
	local best: BasePart? = nil
	local bestScore = math.huge
	local cosMax = math.cos(math.rad(G.AimLockAngle))
	local function try(p: BasePart?)
		if not p then
			return
		end
		local d = p.Position - from
		local dist = d.Magnitude
		if dist < 0.5 or dist > gun.Range then
			return
		end
		local dot = d.Unit:Dot(look)
		if dot < cosMax then
			return
		end
		local score = dist * (2 - dot)
		if score < bestScore then
			best, bestScore = p, score
		end
	end
	for _, name in FOLDERS do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, e in folder:GetChildren() do
				if alive(e) and e:GetAttribute("Owner") == nil then
					try(aimPartOf(e))
				end
			end
		end
	end
	for _, p in CollectionService:GetTagged("BossWeakSpot") do
		if p:IsA("BasePart") and p:GetAttribute("Open") == true and p:GetAttribute("Broken") ~= true then
			try(p)
		end
	end
	return best
end

local lockClock = 0
RunService.RenderStepped:Connect(function(dt)
	local gun = gunNow()
	if not gun or not HudBus.AutoAim() then
		lockPart = nil
		ring.Enabled = false
		return
	end
	lockClock += dt
	if lockClock >= 0.1 then
		lockClock = 0
		lockPart = findLock(gun)
	end
	local p = lockPart
	if p and p.Parent then
		ring.Adornee = p
		ring.Enabled = true
	else
		ring.Enabled = false
	end
end)

local mouseParams = RaycastParams.new()
mouseParams.FilterType = Enum.RaycastFilterType.Exclude
mouseParams.IgnoreWater = false

-- Where this shot goes (a world point; the server only uses its direction).
local function aimPoint(gun: any): Vector3?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	if HudBus.AutoAim() then
		local p = lockPart
		if p and p.Parent then
			return p.Position
		end
	end
	local at = if HudBus.AutoAim() then cam.ViewportSize / 2 else UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(at.X, at.Y)
	mouseParams.FilterDescendantsInstances = { player.Character :: Instance, fxFolder }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600, mouseParams)
	return if hit then hit.Position else ray.Origin + ray.Direction * 600
end

-- The same kind of ray as the server's, only for where the tracer ends (the server's answer wins for hits).
local tracerParams = RaycastParams.new()
tracerParams.FilterType = Enum.RaycastFilterType.Exclude
tracerParams.IgnoreWater = true
local function tracerEnd(from: Vector3, aim: Vector3, range: number): Vector3
	local dir = aim - from
	if dir.Magnitude < 0.1 then
		return from
	end
	local to = from + dir.Unit * range
	local skip: { Instance } = { fxFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	tracerParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(from, to - from, tracerParams)
	return if hit then hit.Position else to
end

-- No Scrap: the Scrap picture pops up in the middle of the screen with a red ✖ -----------------------------------------

local popGui = Instance.new("ScreenGui")
popGui.Name = "GunEmpty"
popGui.ResetOnSpawn = false
popGui.DisplayOrder = 6
popGui.Parent = player:WaitForChild("PlayerGui")
local pop = Instance.new("TextLabel")
pop.AnchorPoint = Vector2.new(0.5, 0.5)
pop.Position = UDim2.fromScale(0.5, 0.42)
pop.Size = UDim2.fromOffset(84, 84)
pop.BackgroundTransparency = 1
pop.TextScaled = true
pop.Font = Enum.Font.GothamBold
pop.Visible = false
pop.Parent = popGui
Icons.Put(pop, ItemInfo.Get("Scrap").Icon, 0)
local cross = Instance.new("TextLabel")
cross.AnchorPoint = Vector2.new(1, 1)
cross.Position = UDim2.fromScale(1.05, 1.05)
cross.Size = UDim2.fromScale(0.5, 0.5)
cross.BackgroundTransparency = 1
cross.TextScaled = true
cross.Font = Enum.Font.GothamBlack
cross.Text = "✖"
cross.TextColor3 = Color3.fromRGB(255, 60, 60)
cross.TextStrokeTransparency = 0
cross.ZIndex = 3
cross.Parent = pop
local popUntil = 0
local function showEmpty()
	Audio.Play(G.EmptySound)
	pop.Visible = true
	pop.Size = UDim2.fromOffset(60, 60)
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(84, 84) }):Play()
	popUntil = os.clock() + 1.2
	task.delay(1.25, function()
		if os.clock() >= popUntil then
			pop.Visible = false
		end
	end)
end

local outOfScrap = false -- the server said "Empty": click locally until Scrap comes in
local function scrapCount(): number
	local v = player:GetAttribute("Item_Scrap")
	return if typeof(v) == "number" then v else 0
end
player:GetAttributeChangedSignal("Item_Scrap"):Connect(function()
	if scrapCount() > 0 then
		outOfScrap = false
	end
end)

-- Shooting -------------------------------------------------------------------------------------------------------------

local triggerDown = false
local nextShot = 0

local function toolMuzzlePos(held: Instance?): Vector3?
	if not held then
		return nil
	end
	local nozzle = held:FindFirstChild("Nozzle")
	if nozzle and nozzle:IsA("BasePart") then
		return nozzle.Position
	end
	local m = held:FindFirstChild("Muzzle")
	if m and m:IsA("Attachment") then
		return m.WorldPosition
	end
	return nil
end

local function fpHeldTool(): Instance?
	local cam = workspace.CurrentCamera
	local fp = cam and cam:FindFirstChild("FirstPersonArms")
	if not fp then
		return nil
	end
	for _, c in fp:GetChildren() do
		if c.Name == "HeldTool" then
			return c
		end
	end
	return nil
end

local function muzzlePos(): Vector3?
	local fpPos = toolMuzzlePos(fpHeldTool())
	if fpPos then
		return fpPos
	end
	local char = player.Character
	local held = char and char:FindFirstChild("HeldTool")
	local tpPos = toolMuzzlePos(held)
	if tpPos then
		return tpPos
	end
	return headPos()
end

local function shoot()
	local gun = gunNow()
	if not gun or not CanAct.Check(player) or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	local now = os.clock()
	if now < nextShot then
		return
	end
	nextShot = now + gun.Cooldown
	if player:GetAttribute("Underwater") == true and not gun.Underwater then
		Audio.Play("Bubbles") -- only the harpoon works under water
		return
	end
	if gun.NoAmmo then
		if player:GetAttribute("BlasterHot") == true then
			Audio.Play(G.EmptySound) -- too hot: it only fizzles (the panicked face and the steam say why)
			return
		end
	elseif outOfScrap and scrapCount() < 1 then
		showEmpty()
		return
	end
	local aim = aimPoint(gun)
	local from = if gun.Name == "AlienBlaster" then muzzlePos() or headPos() else headPos()
	if not aim or not from then
		return
	end
	-- Smooth 3P combat-facing window (ThirdPersonAim disables AutoRotate and slerps yaw toward the shot)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
		if flat.Magnitude > 0.25 then
			player:SetAttribute("CombatFaceDir", flat.Unit)
			player:SetAttribute("CombatFaceUntil", now + 0.65)
		end
	end
	remote:FireServer("Shoot", gun.Name, aim)
	local muzzle = muzzlePos() or from
	muzzleFlash(muzzle, gun.Color)
	shotFx(gun, muzzle, aim)
	gunReact(char, gun, muzzle, tracerEnd(from, aim, gun.Range))
	Audio.Play(gun.Sound, muzzle)
	ActionAnims.LeanBack((G.Recoil :: any)[gun.Name] or 4)
	ActionAnims.Kick(if gun.Kick then gun.Kick elseif gun.Name == "PipeBlaster" then 0.9 elseif gun.Name == "NailGun" then 0.15 else 0.35)
	if gun.Name ~= "HarpoonGun" then -- the harpoon's bolt and rope fly when the server answers (fireLine)
		launch(gun, muzzle, tracerEnd(from, aim, gun.Range), true, nil)
	end
	if gun.Pellets and gun.Pellets > 1 then -- the shotgun's other pellets (the server casts its own; looks only)
		local look = CFrame.lookAt(from, aim)
		local spread = math.rad(gun.SpreadDegrees or 6)
		for i = 1, gun.Pellets - 1 do
			local a = (i / (gun.Pellets - 1)) * math.pi * 2
			local d = (look * CFrame.Angles(math.sin(a) * spread, math.cos(a) * spread, 0)).LookVector
			launch(gun, muzzle, tracerEnd(from, from + d * gun.Range, gun.Range), true, nil)
		end
	end
	player:SetAttribute("LastShot", now) -- for tests
end

RunService.Heartbeat:Connect(function()
	if triggerDown then
		if not gunNow() then
			triggerDown = false
		else
			shoot()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if gunNow() and not HudBus.IsTouch() then
		triggerDown = true
		shoot()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		triggerDown = false
	end
end)

-- The phone's 💥 button and the controller's R2 (MobileHud "Main" -> "Shoot"): press = shoot, hold = keep shooting.
HudBus.RegisterAction("Shoot", function(down: boolean)
	triggerDown = down
	if down then
		shoot()
	end
end)

local nextGlob = 0
local chargeToken = 0
local function chargePod()
	local char = player.Character
	local tool = char and char:FindFirstChild("HeldTool")
	local goo = tool and tool:FindFirstChild("Goo")
	if not goo or not goo:IsA("BasePart") then
		return
	end
	chargeToken += 1
	local token = chargeToken
	local originalColor = goo.Color
	local originalMaterial = goo.Material
	goo.Material = Enum.Material.Neon
	goo.Color = G.Glob.ChargeColor
	TweenService:Create(goo, TweenInfo.new(G.Glob.ChargeSeconds), { Color = originalColor }):Play()
	task.delay(G.Glob.ChargeSeconds, function()
		if token == chargeToken and goo.Parent then
			goo.Material = originalMaterial
		end
	end)
	local light = goo:FindFirstChild("GlobCharge") :: PointLight?
	if not light then
		light = Instance.new("PointLight")
		light.Name = "GlobCharge"
		light.Color = G.Glob.ChargeColor
		light.Range = 7
		light.Parent = goo
	end
	light.Brightness = 5
	TweenService:Create(light, TweenInfo.new(0.45), { Brightness = 0 }):Play()
end

local function globFire()
	local gun = gunNow()
	if not gun or gun.Name ~= "AlienBlaster" or not CanAct.Check(player) or player:GetAttribute("Underwater") == true then
		return
	end
	local now = os.clock()
	if now < nextGlob then
		return
	end
	local aim = aimPoint(gun)
	if not aim then
		return
	end
	nextGlob = now + G.Glob.Cooldown
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
		if flat.Magnitude > 0.25 then
			player:SetAttribute("CombatFaceDir", flat.Unit)
			player:SetAttribute("CombatFaceUntil", now + 0.65)
		end
	end
	chargePod()
	remote:FireServer("Glob", aim)
end

local globButton = Instance.new("TextButton")
globButton.Name = "GlobButton"
globButton.AnchorPoint = Vector2.new(1, 1)
globButton.Position = UDim2.new(1, -18, 1, -220)
globButton.Size = UDim2.fromOffset(56, 56)
globButton.BackgroundColor3 = Color3.fromRGB(35, 96, 65)
globButton.BackgroundTransparency = 0.15
globButton.Text = "🟢\nGlob"
globButton.Font = Enum.Font.GothamBold
globButton.TextColor3 = Color3.new(1, 1, 1)
globButton.TextScaled = true
globButton.Visible = false
globButton.Parent = popGui
Instance.new("UICorner", globButton).CornerRadius = UDim.new(0.5, 0)
local globStroke = Instance.new("UIStroke")
globStroke.Color = Color3.fromRGB(16, 22, 24)
globStroke.Thickness = 2
globStroke.Parent = globButton
globButton.Activated:Connect(globFire)

local function globCheck()
	local gun = gunNow()
	globButton.Visible = gun ~= nil and gun.Name == "AlienBlaster" and CanAct.Check(player) and HudBus.IsTouch()
end

HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" or key == "Gun" then
		globCheck()
	end
end)
player:GetAttributeChangedSignal("Downed"):Connect(globCheck)
task.defer(globCheck)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Q or input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		globFire()
	end
end)

local quipToken = 0
local quipBoard: BillboardGui? = nil
local quipTool: Instance? = nil
local function blorpQuip(text: string)
	local char = player.Character
	local tool = char and char:FindFirstChild("HeldTool")
	if not tool or tool:GetAttribute("Gun") ~= "AlienBlaster" then
		return
	end
	local board = quipBoard
	if not board or not board.Parent or quipTool ~= tool then
		if board then
			board:Destroy()
		end
		board = Instance.new("BillboardGui")
		board.Name = "BlorpQuip"
		board.Size = UDim2.fromOffset(180, 42)
		board.StudsOffsetWorldSpace = Vector3.new(0, 1.4, 0)
		board.AlwaysOnTop = true
		board.MaxDistance = 70
		local adornee = tool:FindFirstChildWhichIsA("BasePart", true)
		if not adornee then
			board:Destroy()
			return
		end
		board.Adornee = adornee
		board.Parent = player:WaitForChild("PlayerGui")
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(12, 35, 30)
		label.BackgroundTransparency = 0.1
		label.TextColor3 = Color3.fromRGB(180, 255, 190)
		label.TextStrokeTransparency = 0.55
		label.TextWrapped = true
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.Parent = board
		Instance.new("UICorner", label).CornerRadius = UDim.new(0.3, 0)
		quipBoard = board
		quipTool = tool
	end
	local label = board:FindFirstChild("Text") :: TextLabel?
	if not label then
		return
	end
	quipToken += 1
	local token = quipToken
	label.Text = text
	board.Enabled = true
	task.delay(G.BlorpQuipSeconds, function()
		if token == quipToken and board.Parent then
			board.Enabled = false
		end
	end)
end

local watchedBosses: { [Instance]: boolean } = {}
local function watchBoss(inst: Instance)
	if watchedBosses[inst] or not inst:IsA("Model") then
		return
	end
	watchedBosses[inst] = true
	blorpQuip("Uh-oh! Big one!")
	local low, beaten = false, false
	local function update()
		if not inst.Parent then
			return
		end
		local hp = inst:GetAttribute("Health")
		local maxHp = inst:GetAttribute("MaxHealth")
		local state = inst:GetAttribute("BossState")
		if not beaten and ((typeof(hp) == "number" and hp <= 0) or (typeof(state) == "string" and string.find(state, "Beat"))) then
			beaten = true
			blorpQuip("We got it! Nice!")
		elseif not low and typeof(hp) == "number" and typeof(maxHp) == "number" and maxHp > 0 and hp > 0 and hp / maxHp <= 0.25 then
			low = true
			blorpQuip("Almost there!")
		end
	end
	inst:GetAttributeChangedSignal("Health"):Connect(update)
	inst:GetAttributeChangedSignal("MaxHealth"):Connect(update)
	inst:GetAttributeChangedSignal("BossState"):Connect(update)
	inst.Destroying:Connect(function()
		watchedBosses[inst] = nil
	end)
end

for _, boss in CollectionService:GetTagged("BossBar") do
	watchBoss(boss)
end
CollectionService:GetInstanceAddedSignal("BossBar"):Connect(watchBoss)

-- The harpoon's line (a/real-tools; Config.GUNS.Harpoon). Every client draws it from the server's "Shot": the barbed
-- bolt flies out on a rope (a Beam from the gun's Muzzle to the bolt's tail), sticks, then reels back with clicks.
--   "Loot": the bolt rides the debris the server pulls in. "Fish": a fish hangs on the bolt. "Enemy": held a moment.
--   "Zip": the bolt holds on a wall / boat; the SHOOTER's own client pulls its body over (LinearVelocity, capped force,
--   stops ZipStop short or after ZipSeconds; jump lets go). The bolt on the held gun hides while it is out.
local H = G.Harpoon
type Line = { shooter: Player, root: Part, beam: Beam, tail: Attachment, anchor: Part?, from: Vector3, to: Vector3,
	t0: number, len: number, phase: string, reel: string?, phaseAt: number, ride: BasePart?, prize: Part?, nextClick: number,
	lv: LinearVelocity? }
local lines: { Line } = {}

local function boltPart(parent: Part?, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	if parent then
		p.Anchored = false
		p.Massless = true
		p.CFrame = parent.CFrame * at
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = parent, p, at
		w.Parent = p
		p.Parent = parent
	else
		p.Anchored = true
	end
	return p
end

-- A barbed steel bolt pointing along -Z: shaft, a diamond tip, two swept-back barbs, a rope eye at the tail.
local STEEL, BARB = Color3.fromRGB(205, 212, 222), Color3.fromRGB(150, 158, 170)
local function makeBolt(): (Part, Attachment)
	local root = boltPart(nil, Vector3.new(0.12, 0.12, 2.2), CFrame.identity, STEEL, Enum.Material.Metal)
	boltPart(root, Vector3.new(0.26, 0.26, 0.26), CFrame.new(0, 0, -1.18) * CFrame.Angles(0, 0, math.rad(45)) * CFrame.Angles(math.rad(45), 0, 0), BARB, Enum.Material.Metal)
	boltPart(root, Vector3.new(0.06, 0.36, 0.08), CFrame.new(0, 0.13, -0.85) * CFrame.Angles(math.rad(-35), 0, 0), BARB, Enum.Material.Metal)
	boltPart(root, Vector3.new(0.06, 0.36, 0.08), CFrame.new(0, -0.13, -0.85) * CFrame.Angles(math.rad(35), 0, 0), BARB, Enum.Material.Metal)
	boltPart(root, Vector3.new(0.08, 0.22, 0.22), CFrame.new(0, 0, 1.12) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 200, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
	local tail = Instance.new("Attachment")
	tail.Position = Vector3.new(0, 0, 1.12)
	tail.Parent = root
	root.Parent = fxFolder
	return root, tail
end

local function heldBolt(shooter: Player, show: boolean)
	local char = shooter.Character
	local held = char and char:FindFirstChild("HeldTool")
	if held and held:GetAttribute("Gun") == "HarpoonGun" then
		for _, d in held:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Bolt" then
				d.LocalTransparencyModifier = if show then 0 else 1
			end
		end
	end
end

local function shooterMuzzle(shooter: Player): Attachment?
	local char = shooter.Character
	local held = char and char:FindFirstChild("HeldTool")
	local m = held and held:FindFirstChild("Muzzle")
	return if m and m:IsA("Attachment") then m else nil
end

local function shooterRoot(shooter: Player): BasePart?
	local char = shooter.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function nearDebris(at: Vector3): BasePart?
	local folder = workspace:FindFirstChild("FloatingDebris")
	if not folder then
		return nil
	end
	local best: BasePart?, bestD = nil, 5
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			local d = (p.Position - at).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

local function stopZip(l: Line)
	local lv = l.lv
	if lv then
		local a = lv.Attachment0
		if a then
			a:Destroy()
		end
		lv:Destroy()
		l.lv = nil
	end
end

local function fireLine(shooter: Player, from: Vector3, to: Vector3, reel: string?)
	local root, tail = makeBolt()
	local beam = Instance.new("Beam")
	beam.Color = ColorSequence.new(H.RopeColor)
	beam.Width0, beam.Width1 = H.RopeWidth, H.RopeWidth
	beam.FaceCamera = true
	beam.Segments = 12
	beam.LightInfluence = 0.6
	beam.Texture = ""
	local muzzle = shooterMuzzle(shooter)
	local anchor: Part? = nil
	if not muzzle then
		anchor = fxPart(Enum.PartType.Ball)
		local a = Instance.new("Attachment")
		a.Parent = anchor
		muzzle = a
	end
	beam.Attachment0 = muzzle
	beam.Attachment1 = tail
	beam.Parent = root
	root.CFrame = CFrame.lookAt(from, to)
	heldBolt(shooter, false)
	local now = os.clock()
	table.insert(lines, { shooter = shooter, root = root, beam = beam, tail = tail, anchor = anchor, from = from, to = to,
		t0 = now, len = math.max(0.05, (to - from).Magnitude / GUNS.HarpoonGun.Speed), phase = "out", reel = reel, phaseAt = now,
		ride = nil, prize = nil, nextClick = 0, lv = nil })
	Audio.Play("HarpoonZip", from)
end

local function endLine(i: number)
	local l = lines[i]
	stopZip(l)
	l.root:Destroy()
	if l.prize then
		l.prize:Destroy()
	end
	if l.anchor then
		l.anchor:Destroy()
	end
	table.remove(lines, i)
	heldBolt(l.shooter, true)
end

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	for i = #lines, 1, -1 do
		local l = lines[i]
		local mz = shooterMuzzle(l.shooter)
		local home = if mz then mz.WorldPosition elseif l.anchor then l.anchor.Position else l.from
		if l.anchor then
			l.anchor.Position = l.from
		end
		if l.phase == "out" then
			local k = (now - l.t0) / l.len
			if k >= 1 then
				l.root.CFrame = CFrame.lookAt(l.to - (l.to - l.from).Unit * 0.9, l.to)
				l.phase, l.phaseAt = "stick", now
				puff(l.to, Color3.fromRGB(255, 255, 255), 1.2)
				if l.reel == "Loot" then
					l.ride = nearDebris(l.to)
				elseif l.reel == "Fish" then
					local fish = Instance.new("Part")
					fish.Shape = Enum.PartType.Ball
					fish.Size = Vector3.new(0.5, 0.6, 1.3)
					fish.Color = Color3.fromRGB(120, 180, 230)
					fish.Material = Enum.Material.SmoothPlastic
					fish.Anchored, fish.CanCollide, fish.CanTouch, fish.CanQuery = true, false, false, false
					fish.Parent = fxFolder
					l.prize = fish
				elseif l.reel == "Zip" and l.shooter == player then
					local r = shooterRoot(player)
					if r then
						local a = Instance.new("Attachment")
						a.Parent = r
						local lv = Instance.new("LinearVelocity")
						lv.Attachment0 = a
						lv.RelativeTo = Enum.ActuatorRelativeTo.World
						lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
						lv.ForceLimitsEnabled = true
						lv.MaxForce = r.AssemblyMass * 400 -- gentle: enough to carry you, never a fling
						lv.VectorVelocity = Vector3.zero
						lv.Parent = r
						l.lv = lv
					end
				end
			else
				local at = l.from:Lerp(l.to, k)
				l.root.CFrame = CFrame.lookAt(at, l.to)
			end
		elseif l.phase == "stick" then
			local hold = if l.reel == "Enemy" then H.HoldSeconds elseif l.reel == "Zip" then H.ZipSeconds else H.StickSeconds
			local done = now - l.phaseAt >= hold
			if l.reel == "Zip" then
				local r = shooterRoot(l.shooter)
				local gap = if r then (l.to - r.Position).Magnitude else 0
				if gap <= H.ZipStop + 1 then
					done = true
				end
				local lv = l.lv
				if lv and r then
					local hum = r.Parent and r.Parent:FindFirstChildOfClass("Humanoid")
					if hum and hum.Jump then
						done = true -- jump lets go
					end
					lv.VectorVelocity = (l.to - r.Position).Unit * H.ZipSpeed
				end
			elseif l.ride then
				local ride = l.ride
				if ride.Parent and (ride.Position - home).Magnitude > 4 and now - l.phaseAt < 6 then
					done = false
					l.root.CFrame = CFrame.lookAt(ride.Position, ride.Position + (ride.Position - home))
				else
					done = true
				end
			end
			if done then
				stopZip(l)
				l.phase = "reel"
			end
		else -- reel: the bolt (and its fish) comes back to the gun
			local at = l.root.Position
			local d = home - at
			if d.Magnitude <= 1.5 then
				endLine(i)
				continue
			end
			local step = math.min(d.Magnitude, H.ReelSpeed * dt)
			local nextAt = at + d.Unit * step
			l.root.CFrame = CFrame.lookAt(nextAt, nextAt - d.Unit)
			if now >= l.nextClick then
				l.nextClick = now + 0.16
				Audio.Play("Reel", home)
			end
		end
		local prize = l.prize
		if prize then
			prize.CFrame = l.root.CFrame * CFrame.new(0, -0.35, -0.9)
		end
	end
end)

-- The pump shotgun's pump slides back and forward after a shot (every client, on the shooter's held gun).
local function pumpBack(shooter: Player)
	local held = shooter.Character and shooter.Character:FindFirstChild("HeldTool")
	local pump = held and held:FindFirstChild("Pump")
	local w = pump and pump:FindFirstChildOfClass("Weld")
	if not w or w:GetAttribute("Pumping") then
		return
	end
	w:SetAttribute("Pumping", true)
	local home = w.C0
	task.delay(0.25, function()
		local t = TweenService:Create(w, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { C0 = home * CFrame.new(0, 0, 0.45) })
		t:Play()
		t.Completed:Wait()
		local back = TweenService:Create(w, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { C0 = home })
		back:Play()
		back.Completed:Wait()
		w:SetAttribute("Pumping", nil)
	end)
end

remote.OnClientEvent:Connect(function(kind: string, shooter: any, name: any, from: any, to: any, what: any, reel: any, pellets: any)
	if kind == "Empty" then
		outOfScrap = true
		showEmpty()
	elseif kind == "Hot" then
		Audio.Play(G.EmptySound)
	elseif kind == "GlobShot" and typeof(from) == "Vector3" and typeof(to) == "Vector3" then
		launch(GUNS.AlienBlaster, from, to, shooter == player, what, G.Glob.ArcHeight)
		Audio.Play(GUNS.AlienBlaster.Sound, from)
	elseif kind == "Shot" and name == "PumpShotgun" and typeof(shooter) == "Instance" and shooter:IsA("Player") then
		pumpBack(shooter)
		if shooter ~= player and typeof(from) == "Vector3" and typeof(to) == "Vector3" then
			local cam = workspace.CurrentCamera
			if cam and (cam.CFrame.Position - from).Magnitude < 250 then
				launch(GUNS.PumpShotgun, from, to, false, what)
				for _, p in if typeof(pellets) == "table" then pellets else {} do
					if typeof(p) == "Vector3" then
						launch(GUNS.PumpShotgun, from, p, false, nil)
					end
				end
				Audio.Play(GUNS.PumpShotgun.Sound, from)
			end
		end
	elseif kind == "Shot" and typeof(name) == "string" and typeof(from) == "Vector3" and typeof(to) == "Vector3" then
		local gun = GUNS[name]
		if not gun then
			return
		end
		if name == "HarpoonGun" and typeof(shooter) == "Instance" and shooter:IsA("Player") then
			local cam = workspace.CurrentCamera
			if shooter == player or (cam and (cam.CFrame.Position - from).Magnitude < 250) then
				local mz = shooterMuzzle(shooter)
				fireLine(shooter, if mz then mz.WorldPosition else from, to, if typeof(reel) == "string" then reel else nil)
				if shooter ~= player then
					Audio.Play(gun.Sound, from)
				end
			end
		elseif shooter ~= player then
			-- a crewmate's shot: their tracer and sound
			local cam = workspace.CurrentCamera
			if cam and (cam.CFrame.Position - from).Magnitude < 250 then
				launch(gun, from, to, false, what)
				shotFx(gun, from, to)
				local sc = if typeof(shooter) == "Instance" and shooter:IsA("Player") then shooter.Character else nil
				local sh = sc and sc:FindFirstChild("HeldTool")
				local mzPos = toolMuzzlePos(sh) or from
				gunReact(sc, gun, mzPos, to)
				Audio.Play(gun.Sound, mzPos)
			end
		elseif what == "hit" then
			puff(to, Color3.fromRGB(255, 255, 255), 1.2) -- a white spark where the server says it landed
		end
	end
end)

-- The Scoped Rifle's scope (a/guns-2; Config.GUNS.Scope, like the binoculars): hold right mouse / L2, or tap the 🎯
-- button (phones), to look down it: the view narrows to Scope.Fov, a black scope ring with a crosshair, the mouse turns
-- slower. Put the rifle away (or pick another) and it lets go.
local SC = G.Scope
local scoped = false
local normalFov: number? = nil
local normalSens: number? = nil
local scopeGui = Instance.new("ScreenGui")
scopeGui.Name = "RifleScope"
scopeGui.IgnoreGuiInset = true
scopeGui.ResetOnSpawn = false
scopeGui.DisplayOrder = -1 -- under every other HUD (the phone Shoot button stays on top)
scopeGui.Enabled = false
scopeGui.Parent = player:WaitForChild("PlayerGui")
do
	local hole = Instance.new("Frame") -- a round window; the black round it is a thick stroke
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromScale(0.5, 0.5)
	hole.Size = UDim2.fromScale(0.7, 0.7)
	hole.BackgroundTransparency = 1
	hole.Parent = scopeGui
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.Parent = hole
	Instance.new("UICorner", hole).CornerRadius = UDim.new(0.5, 0)
	local edge = Instance.new("UIStroke")
	edge.Thickness = 900
	edge.Color = Color3.new(0, 0, 0)
	edge.Parent = hole
	for _, horizontal in { true, false } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = if horizontal then UDim2.new(1, 0, 0, 2) else UDim2.new(0, 2, 1, 0)
		line.BackgroundColor3 = Color3.new(0, 0, 0)
		line.BorderSizePixel = 0
		line.Parent = hole
	end
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
	dot.Parent = hole
	Instance.new("UICorner", dot).CornerRadius = UDim.new(0.5, 0)
end
local function setScope(on: boolean)
	local gun = gunNow()
	if on and not (gun and gun.Scoped) then
		on = false
	end
	if on == scoped then
		return
	end
	scoped = on
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if on then
		normalFov = cam.FieldOfView
		normalSens = UserInputService.MouseDeltaSensitivity
		TweenService:Create(cam, TweenInfo.new(SC.BlendSeconds), { FieldOfView = SC.Fov }):Play()
		if SC.MouseSlow then
			UserInputService.MouseDeltaSensitivity = (normalSens or 1) * SC.Fov / (normalFov or 70)
		end
		scopeGui.Enabled = true
	else
		TweenService:Create(cam, TweenInfo.new(SC.BlendSeconds), { FieldOfView = normalFov or 70 }):Play()
		if normalSens then
			UserInputService.MouseDeltaSensitivity = normalSens
		end
		scopeGui.Enabled = false
	end
end
local scopeButton = Instance.new("TextButton") -- phones: tap to look / stop looking
scopeButton.Name = "ScopeButton"
scopeButton.AnchorPoint = Vector2.new(1, 1)
scopeButton.Position = UDim2.new(1, -18, 1, -220)
scopeButton.Size = UDim2.fromOffset(56, 56)
scopeButton.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
scopeButton.BackgroundTransparency = 0.2
scopeButton.Text = "🎯\nScope"
scopeButton.Font = Enum.Font.GothamBold
scopeButton.TextColor3 = Color3.new(1, 1, 1)
scopeButton.TextScaled = true
scopeButton.Visible = false
scopeButton.Parent = popGui
Instance.new("UICorner", scopeButton).CornerRadius = UDim.new(0.5, 0)
scopeButton.Activated:Connect(function()
	setScope(not scoped)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		local gun = gunNow()
		if gun and gun.Scoped then
			setScope(true)
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		setScope(false)
	end
end)
local function scopeCheck()
	local gun = gunNow()
	local rifle = gun ~= nil and gun.Scoped == true and CanAct.Check(player)
	scopeButton.Visible = rifle and HudBus.IsTouch()
	if not rifle then
		setScope(false)
	end
end

local function resetHandGrip()
	local char = player.Character
	local held = char and char:FindFirstChild("HeldTool")
	local grip = held and held:FindFirstChild("HandGrip", true)
	if grip and grip:IsA("Weld") then
		local old = kickTween[grip]
		if old then
			old:Cancel()
			kickTween[grip] = nil
		end
		local base = kickBase[grip]
		if base then
			grip.C1 = base
		end
	end
end

HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" or key == "Gun" then
		if not gunNow() then
			triggerDown = false
			resetHandGrip()
		end
		syncHold()
		if gunNow() then
			-- Verify after any simultaneous unequip remote settles on first press
			task.delay(0.12, syncHold)
		end
		scopeCheck()
	elseif key == "Swimming" or key == "SwimDeep" or key == "SwimKick" or key == "ClimbOut" then
		if HudBus.GetState(key) == true then
			local gun = gunNow()
			if not gun or not gun.Underwater then
				triggerDown = false
			end
			setScope(false)
			stopLegacyHoldAnim(player.Character)
		end
	end
end)
player:GetAttributeChangedSignal("InLobby"):Connect(syncHold)
player:GetAttributeChangedSignal("InCutscene"):Connect(syncHold)
player:GetAttributeChangedSignal("Downed"):Connect(scopeCheck)
player:GetAttributeChangedSignal("Downed"):Connect(syncHold)
player:GetAttributeChangedSignal("Underwater"):Connect(function()
	if player:GetAttribute("Underwater") == true then
		local gun = gunNow()
		if not gun or not gun.Underwater then
			triggerDown = false
		end
		setScope(false)
	end
end)
player.CharacterAdded:Connect(function()
	setScope(false)
	sentHold = nil
	triggerDown = false
	task.defer(syncHold)
end)
