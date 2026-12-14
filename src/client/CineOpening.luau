--!strict
-- The opening film's flood scene, shot like a movie (A-AI 2026-12-12, cinema-1; the boss: "more like a movie not
-- explained, more cinematic with camera movements, first person views, walking, running, breathe, grunts, clothing,
-- water, all sfx perfectly cinematic and visually like a real movie with dialogue").
-- Adds the set "Flood" to CutsceneSets. The set builds the dry town (CutsceneSets town), the people, the wave, and
-- runs its OWN camera (CineCam / CineFov values in the set folder; Cutscene.client uses them for SetCam shots):
-- planned moves (crane, push in, pull back, track, orbit), first-person views through your eyes with head bob, your
-- own arms and hands, a handheld camera that shakes harder the closer the danger, focus pulls, slow motion at the
-- wave, light per shot (gold sunset, storm, under water) and every sound (CineSound): breath that changes, grunts,
-- footsteps, clothes and backpack, the crowd, the roar of the wave, muffled under water.
-- No narrator: the story is what people do and the few things they say (Config.STORY_OPENING, the Flood scene).
-- Shots are looked up by Id; their lengths come from Config, so a timing change needs no code here.
-- Client only, looks and sounds only. Nothing here is sent to the server.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local JointUtil = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JointUtil"))
local CutsceneSets = require(script.Parent:WaitForChild("CutsceneSets")) :: any
local CineSound = require(script.Parent:WaitForChild("CineSound"))

local K = CutsceneSets.Kit
local CFG = Config.CINE_OPENING
local V = Vector3.new
local player = Players.LocalPlayer
local rad = math.rad

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end
-- 0 before a, rises to 1 by b, holds, falls back to 0 between c and d
local function bump(u: number, a: number, b: number, c: number, d: number): number
	if u <= a or u >= d then
		return 0
	elseif u < b then
		return smooth((u - a) / (b - a))
	elseif u <= c then
		return 1
	end
	return 1 - smooth((u - c) / (d - c))
end

local function floodShots(): { any }
	for _, scene in Config.STORY_OPENING :: { any } do
		if scene.Set == "Flood" then
			return scene.Shots
		end
	end
	return {}
end

-- Your own forearms and hands in front of the camera (a copy of your avatar's arm parts), for first-person shots.
type Arm = { hand: BasePart, lower: BasePart?, side: number, pos: Vector3? }
local function makeArms(parent: Instance): { Arm }
	local char = player.Character
	if not char then
		return {}
	end
	local was = char.Archivable
	char.Archivable = true
	local ok, body = pcall(function()
		return char:Clone()
	end)
	char.Archivable = was
	if not ok or not body then
		return {}
	end
	local keep = { LeftHand = true, RightHand = true, LeftLowerArm = true, RightLowerArm = true, ["Left Arm"] = true, ["Right Arm"] = true }
	body.Name = "CineArms"
	for _, d in body:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Accessory") or d:IsA("Tool")
			or d:IsA("ForceField") or d:IsA("Sound") or d:IsA("BillboardGui") or (d:IsA("Decal") and d.Parent and not keep[d.Parent.Name]) then
			d:Destroy()
		end
	end
	local hum = body:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	for _, p in body:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.LocalTransparencyModifier = 0
			p.Transparency = if keep[p.Name] then 0 else 1
		end
	end
	body.Parent = parent
	local arms = {}
	for _, sideName in { "Left", "Right" } do
		local hand = body:FindFirstChild(sideName .. "Hand") or body:FindFirstChild(sideName .. " Arm")
		local lower = body:FindFirstChild(sideName .. "LowerArm")
		if hand and hand:IsA("BasePart") then
			table.insert(arms, { hand = hand, lower = if lower and lower:IsA("BasePart") then lower else nil, side = if sideName == "Left" then -1 else 1 })
		end
	end
	return arms
end

-- Hand target in camera space for a pose; t = time, s = -1 left / 1 right, ph = step phase (radians).
local function handTarget(mode: string, s: number, t: number, ph: number): Vector3
	if mode == "Walk" then
		local sw = math.sin(ph) * s
		return V(0.55 * s, -1.75 + 0.05 * math.abs(sw), -1.15 - 0.22 * sw)
	elseif mode == "Run" then
		local sw = math.sin(ph) * s -- the arm going forward rises into view
		return V((0.5 - 0.12 * math.max(sw, 0)) * s, -1.25 + 0.5 * math.max(sw, 0), -1.25 - 0.5 * sw)
	elseif mode == "Brace" then
		return V(0.62 * s + math.noise(t * 6, s) * 0.08, -0.7 + math.noise(t * 7, s + 3) * 0.1, -1.55)
	elseif mode == "Phone" then
		return if s > 0 then V(0.1, -0.62, -1.45) else V(-0.55, -2.3, -1)
	elseif mode == "Reach" then
		return if s > 0 then V(0.28, -0.25, -2.35) else V(-0.6, -1.7, -1.2)
	elseif mode == "Flail" then
		return V(0.75 * s + math.sin(t * 2.2 + s) * 0.35, -0.55 + math.sin(t * 1.7 + s * 2) * 0.45, -1.5 + math.cos(t * 2 + s) * 0.2)
	elseif mode == "Tread" then
		return V(0.7 * s + math.sin(t * 3 + s) * 0.2, -1.15 + math.sin(t * 3.2 + s) * 0.15, -1.45)
	end
	return V(0.55 * s, -2.6, -1.0) -- out of sight
end

local function placeArm(a: Arm, cam: CFrame, handCS: Vector3)
	local s = a.side
	local handPos = cam:PointToWorldSpace(handCS)
	local elbowPos = cam:PointToWorldSpace(V(0.95 * s, -1.9, -0.55 + math.min(handCS.Z + 1.2, 0) * 0.5))
	local d = elbowPos - handPos
	local up = if d.Magnitude > 0.01 then d.Unit else cam.UpVector
	local right = cam.RightVector
	local x = right - up * right:Dot(up)
	x = if x.Magnitude > 0.01 then x.Unit else cam.LookVector
	local frame = CFrame.fromMatrix(handPos, x, up)
	a.hand.CFrame = frame
	if a.lower then
		a.lower.CFrame = frame * CFrame.new(0, a.hand.Size.Y / 2 + a.lower.Size.Y / 2 - 0.15, 0)
	elseif a.hand.Size.Y > 1.5 then
		a.hand.CFrame = frame * CFrame.new(0, a.hand.Size.Y / 2 - 0.4, 0)
	end
end

-- The phone in your hand with the alert on screen (pictures, no reading needed: a red screen, a wave, a warning).
local function makePhone(parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = "CinePhone"
	p.Size = V(0.55, 1.05, 0.08)
	p.Color = Color3.fromRGB(25, 25, 30)
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.LightInfluence = 0
	g.Brightness = 2
	g.CanvasSize = Vector2.new(110, 210)
	g.Parent = p
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(215, 30, 40)
	bg.BorderSizePixel = 0
	bg.Parent = g
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(1, 0.45)
	icon.Position = UDim2.fromScale(0, 0.12)
	icon.Text = "⚠️"
	icon.TextScaled = true
	icon.Parent = bg
	local wave = Instance.new("TextLabel")
	wave.BackgroundTransparency = 1
	wave.Size = UDim2.fromScale(1, 0.3)
	wave.Position = UDim2.fromScale(0, 0.58)
	wave.Text = "🌊"
	wave.TextScaled = true
	wave.Parent = bg
	task.spawn(function() -- the screen pulses like a real alert
		while p.Parent do
			bg.BackgroundColor3 = Color3.fromRGB(240, 40, 50)
			task.wait(0.35)
			bg.BackgroundColor3 = Color3.fromRGB(150, 15, 25)
			task.wait(0.35)
		end
	end)
	p.Parent = parent
	return p
end

-- A soft particle cloud that follows the camera (rain, bubbles).
local function emitterPart(parent: Instance, name: string): (BasePart, ParticleEmitter)
	local p = Instance.new("Part")
	p.Name = name
	p.Transparency = 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size = V(40, 1, 40)
	p.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Parent = p
	return p, e
end

local function build(c: any)
	local S, SC = K.S, K.SC
	local function P(x: number, y: number, z: number): Vector3
		return S(c, x, y, z)
	end
	c.wide = true
	K.hideMe(c)
	CineSound.Begin()
	c.folder.Destroying:Once(function()
		CineSound.End(1.2)
	end)

	-- Shot times by id (seconds into the scene) --------------------------------------------------------------------
	local M: { [string]: { at: number, T: number } } = {}
	for i, sh in floodShots() do
		M[sh.Id] = { at = c.marks[i] or 0, T = sh.T }
	end
	local function at(id: string, u: number?): number
		local m = M[id]
		return if m then m.at + (u or 0) else math.huge
	end
	local function after(id: string, u: number, fn: () -> ())
		local t = at(id, u)
		if t < math.huge then
			K.after(c, t, fn)
		end
	end
	local order = floodShots()

	-- Light ---------------------------------------------------------------------------------------------------------
	-- The sun low and behind the people walking home (rim light): try the late afternoon and early morning hours and
	-- keep the one whose sun sits most inland (+z of the stage) and low over the roofs.
	local inland = c.stage:VectorToWorldSpace(V(0, 0, 1))
	local oldClock = Lighting.ClockTime
	local clock, best = CFG.Light.Golden.Clock, -math.huge
	for _, range in { { 15.6, 18.3 }, { 5.8, 8.4 } } do
		local t = range[1]
		while t <= range[2] do
			Lighting.ClockTime = t
			local d = Lighting:GetSunDirection()
			local elev = math.asin(math.clamp(d.Y, -1, 1))
			if elev > rad(5) and elev < rad(24) then
				local flat = V(d.X, 0, d.Z)
				local score = (if flat.Magnitude > 0.01 then flat.Unit:Dot(inland) else 0) - math.abs(elev - rad(13)) * 1.5
				if score > best then
					best, clock = score, t
				end
			end
			t += 0.1
		end
	end
	Lighting.ClockTime = oldClock
	local holdClock = clock
	local sunA = RunService.RenderStepped:Connect(function()
		Lighting.ClockTime = holdClock
	end)
	local sunB = RunService.Stepped:Connect(function()
		Lighting.ClockTime = holdClock
	end)
	local sunC = Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
		if Lighting.ClockTime ~= holdClock then
			Lighting.ClockTime = holdClock -- the server's clock replicating in
		end
	end)
	c.folder:SetAttribute("HoldClock", holdClock) -- Look.client colours the sky by this hour while the film plays
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "CineLight"
	grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "CineBloom"
	bloom.Threshold, bloom.Size = 1.6, 30
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Name = "CineRays"
	rays.Intensity, rays.Spread = 0.08, 0.6
	rays.Parent = Lighting
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmoDensity = if atmo then atmo.Density else 0
	local function light(name: string, seconds: number)
		local L = CFG.Light[name]
		if not L then
			return
		end
		local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
		if name == "Storm" or name == "Under" then
			holdClock = CFG.Light.Storm.Clock or holdClock -- the wave's shadow: the sun drops behind the storm
			c.folder:SetAttribute("HoldClock", holdClock)
		end
		TweenService:Create(grade, info, { TintColor = L.Tint, Brightness = L.Brightness, Contrast = L.Contrast, Saturation = L.Saturation }):Play()
		TweenService:Create(bloom, info, { Intensity = L.Bloom }):Play()
		TweenService:Create(rays, info, { Intensity = if name == "Golden" then 0.1 else 0 }):Play()
		if atmo then
			TweenService:Create(atmo, info, { Density = math.clamp(atmoDensity + L.Haze, 0, 1) }):Play()
		end
	end
	light("Golden", 0)
	-- Hand the sky back: the server's hour, the game's own colours. Called on black at the end of Drift (so the "One
	-- year later" card and the raft start in today's light, not the film's sunset) and again if the set goes early.
	local released = false
	local function releaseLight()
		if released then
			return
		end
		released = true
		sunA:Disconnect()
		sunB:Disconnect()
		sunC:Disconnect()
		grade:Destroy()
		bloom:Destroy()
		rays:Destroy()
		if atmo and atmo.Parent then
			atmo.Density = atmoDensity
		end
		if c.folder.Parent then
			c.folder:SetAttribute("HoldClock", nil)
		end
		Lighting.ClockTime = oldClock -- the clock when the film began; the server's next tick replaces it
	end
	c.folder.Destroying:Once(releaseLight)
	K.cinema(c)

	-- The town and its people (the same cast as before; each has a reason to be where they are) ---------------------
	local sea = K.town(c)
	local walkY, roadY, sandY = 0.5, 0.1, -1.2
	local seaTiles = {}
	for _, d in c.folder:GetChildren() do
		if d:IsA("BasePart") and d.Size.X >= 2000 and d.Material == Enum.Material.Glass then
			table.insert(seaTiles, { part = d, cf = d.CFrame })
		end
	end
	-- wet sand under the shallows: hidden under the sea until the sea draws back before the wave
	K.box(c, V(1400, 4, 200), 0, sea - 2.8, -190, Color3.fromRGB(150, 135, 100), Enum.Material.Sand)

	local me = K.actor(c, P(9.5, walkY, -13), P(9.5, walkY, 40), "Idle") :: Model?
	local meRoot = me and me:FindFirstChild("HumanoidRootPart") :: BasePart?
	local mom = K.townie(c, 13.8, walkY, 98.5, 0, 98.5, 5, "Cheer", false, "Mom") :: Model?
	local bro = K.townie(c, 13.8, walkY, 101.4, 0, 101.4, 3, "Idle", true, "Brother") :: Model?
	-- the balloon cart: Rosa behind it with her bunch; a mom and her girl buying one
	K.box(c, V(4, 2.4, 2.2), -6, 1.7, -27, Color3.fromRGB(240, 70, 80))
	K.box(c, V(4.2, 0.3, 2.4), -6, 3.05, -27, K.WHITE)
	local rosa = K.townie(c, -6, walkY, -29.2, -6, -20, 6, "Talk", false, "Rosa")
	local lilyMom = K.townie(c, -7.2, walkY, -24.6, -6.5, -30, 1, "Talk", false, "Lily's Mom")
	local lily = K.townie(c, -5.2, walkY, -24.6, -5.5, -30, 2, "Idle", true, "Lily")
	local bunch = {}
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2
		table.insert(bunch, K.balloon(c, K.BALLOONS[(i - 1) % #K.BALLOONS + 1], K.handOf(rosa), V(math.cos(a) * 1.2, 3.8 + (i % 3) * 0.6, math.sin(a) * 1.2)))
	end
	K.balloon(c, K.BALLOONS[3], K.handOf(lily), V(0.3, 3.6, 0))
	local joe = K.townie(c, 6, walkY, -32.6, -40, -380, 3, "Photo", false, "Grandpa Joe")
	K.phone(joe)
	local dale = K.townie(c, 60, -1.6, -80, -10, -80, 4, "Run", false, "Coach Dale")
	K.move(c, dale, -10, -1.6, -80, 12, "Run", 0.8)
	local june = K.townie(c, -19, sandY, -50, -19, -80, 2, "Sit", false, "Nurse June")
	if june then
		K.put(june, P(-19, sandY, -50), P(-19, sandY, -80), 1.4)
	end
	-- Mo's ice cream truck (Studio AI mesh, Config.CUTSCENE_CARS[4]) parked at the curb, serving window to the street;
	-- Mo leans out of it, two customers with cones at the window (CINE_OPENING.MoTruck)
	local mt = CFG.MoTruck
	local truck = K.car(c, Color3.fromRGB(245, 245, 245), 4)
	truck:PivotTo(K.SC(c, mt.X, walkY, mt.Z) * CFrame.Angles(0, mt.Yaw, 0))
	local f1 = K.townie(c, mt.X + mt.Window + 2.2, walkY, mt.Z + 1.2, mt.X, mt.Z + 1.2, 4, "Talk")
	local f2 = K.townie(c, mt.X + mt.Window + 2.6, walkY, mt.Z + 3.2, mt.X, mt.Z + 2, 1, "Laugh")
	K.hold(f1, V(0.4, 0.8, 0.4), Color3.fromRGB(230, 190, 120))
	local mo = K.townie(c, mt.X + mt.Window - 0.9, walkY + mt.Floor, mt.Z - 1, 9.5, mt.Z - 1, 1, "Talk", false, "Mo")
	local max = K.townie(c, -9.5, walkY, 30, -6, 30, 4, "Idle", true, "Max")
	local maxBalloon = K.balloon(c, K.BALLOONS[1], K.handOf(max), V(0.3, 3.6, 0))
	-- who speaks from where (Cutscene.client plays their lines from their heads, in 3D)
	for name, m in { Mo = mo, Mom = mom, ["Grandpa Joe"] = joe } :: { [string]: Model? } do
		local head = m and m:FindFirstChild("Head")
		if head then
			local v = Instance.new("ObjectValue")
			v.Name = "Who_" .. name
			v.Value = head
			v.Parent = c.folder
		end
	end
	-- everyday life until the quake stops it all (loops start at random points: nobody moves in step)
	local calm = true
	local function routine(m: Model?, steps: { { any } })
		if not m then
			return
		end
		task.spawn(function()
			task.wait(math.random() * 1.2)
			local i = 1
			while K.alive(c) and calm do
				K.play(m, steps[i][1], true)
				local stop = os.clock() + steps[i][2]
				while K.alive(c) and calm and os.clock() < stop do
					task.wait(0.1)
				end
				i = i % #steps + 1
			end
		end)
	end
	routine(rosa, { { "Talk", 2.8 }, { "Cheer", 1.6 }, { "Laugh", 1.6 } })
	routine(lilyMom, { { "Talk", 2.6 }, { "Point", 1.4 }, { "Laugh", 1.8 } })
	routine(lily, { { "Idle", 1.2 }, { "Dance", 2.2 } })
	routine(joe, { { "Photo", 4 }, { "Lean", 3.5 } })
	routine(f1, { { "Talk", 2.4 }, { "Laugh", 1.6 } })
	routine(f2, { { "Laugh", 1.8 }, { "Talk", 2.2 } })
	routine(max, { { "Idle", 1.5 }, { "Dance", 2 }, { "Point", 1.2 } })
	routine(bro, { { "Idle", 1.2 }, { "Dance", 2.4 } })
	-- traffic: a car along Shore Drive; Hank's pickup down Palm Street (it stops at the quake, then rolls)
	local passer = K.car(c, Color3.fromRGB(255, 200, 60), 1)
	local pickup = K.car(c, Color3.fromRGB(90, 200, 150), 3)
	local quakeT, runT = at("Quake"), at("Run")
	local zStop = 150 - quakeT * 7
	task.spawn(function()
		while K.alive(c) do
			local t = os.clock() - c.t0
			K.carAt(c, passer, -150 + math.min(t, quakeT) * 20, -14.5, -math.pi / 2)
			local z = 150 - math.min(t, quakeT) * 7
			if t > runT + 0.5 then -- the aftershock: the empty pickup rolls down the street, past you
				z = zStop - (zStop + 20) * smooth((t - runT - 0.5) / 3.2)
			end
			K.carAt(c, pickup, if t < quakeT then 3.5 else -4.2, z, if t < quakeT then 0 else 0.25)
			task.wait()
		end
	end)
	local rigBase = P(-60, sea, -380)
	local flame: BasePart? = nil
	task.spawn(function()
		flame = K.rig(c, rigBase)
	end)

	-- The café table and its lemonade (the Ripple shot) -------------------------------------------------------------
	local tableTop = P(-10, walkY + 2.6, -10)
	K.box(c, V(2.4, 0.15, 2.4), -10, walkY + 2.5, -10, Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic)
	K.box(c, V(0.25, 2.4, 0.25), -10, walkY + 1.2, -10, Color3.fromRGB(120, 125, 130), Enum.Material.Metal)
	local glass = K.part(c, V(0.75, 0.5, 0.5), CFrame.new(tableTop + V(0.25, 0.42, 0.2)) * CFrame.Angles(0, 0, rad(90)), K.GLASS, Enum.Material.Glass, Enum.PartType.Cylinder)
	glass.Transparency = 0.55
	local juice = K.part(c, V(0.03, 0.46, 0.46), CFrame.new(tableTop + V(0.25, 0.62, 0.2)) * CFrame.Angles(0, 0, rad(90)), Color3.fromRGB(255, 225, 90), Enum.Material.Glass, Enum.PartType.Cylinder)
	juice.Transparency = 0.15
	local juiceCf, glassCf = juice.CFrame, glass.CFrame
	local rings = {}
	for i = 1, 3 do
		local r = K.part(c, V(0.02, 0.1, 0.1), juiceCf + V(0, 0.02, 0), Color3.fromRGB(255, 250, 220), Enum.Material.Neon, Enum.PartType.Cylinder)
		r.Transparency = 1
		rings[i] = r
	end

	-- The wave ------------------------------------------------------------------------------------------------------
	-- One curved wall of water (the boss 2026-12-13: "it look like blocks. It should look like a curve and like an
	-- actual tsunami"): thin glass strips laid along a smooth side profile (sloped back, rounded crest, a lip that curls
	-- forward, a hollow face), shaded from the deep sea colour at the foot to light through the crest, foam pictures
	-- scrolling up the face, white water (Snow) at the lip and the toe, spray off the crest and foam along the front.
	-- The water behind it (the flood) is the same glass with the foam pouring inland. CINE_OPENING.Wave tunes it all.
	local W = CFG.Wave
	local lite = workspace:GetAttribute("LiteMode") == true
	local nStrips = if lite then W.LiteStrips else W.Strips
	local foamTex: { Texture } = {}
	local function waterPart(color: Color3, foamy: boolean?): Part
		local p = K.part(c, V(800, W.Thick, 1), CFrame.new(), color, if foamy then Enum.Material.Snow else Enum.Material.Glass)
		p.CanQuery = false
		p.CastShadow = false
		p.Reflectance = if foamy then 0 else W.Reflectance
		p.Transparency = 1
		if not lite and not foamy then
			for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
				local tx = Instance.new("Texture")
				tx.Texture = W.Foam
				tx.Face = face
				tx.StudsPerTileU, tx.StudsPerTileV = W.FoamStuds, W.FoamStuds
				tx.Transparency = 1
				tx.Parent = p
				table.insert(foamTex, tx)
			end
		end
		return p
	end
	-- back (foot of the back slope -> crest -> lip tip) and face (under the lip -> toe): 2 curves of strips
	local backStrips: { Part } = {}
	local faceStrips: { Part } = {}
	for i = 1, nStrips * 2 do
		local k = i / (nStrips * 2)
		local col = if k < 0.6 then W.Deep:Lerp(W.Sea, k / 0.6) else W.Sea:Lerp(W.Lit, (k - 0.6) / 0.4)
		table.insert(backStrips, waterPart(col, i == nStrips * 2))
	end
	for i = 1, nStrips do
		local k = i / nStrips
		local f = waterPart(if k < 0.4 then W.Sea:Lerp(W.Deep, k / 0.4) else W.Deep:Lerp(W.FaceDark, (k - 0.4) / 0.6))
		f.Material = W.FaceMaterial -- glass this big reads as sky; the face is a solid, glossy mass of water
		table.insert(faceStrips, f)
	end
	local lipFoam = K.part(c, V(800, 1, 1), CFrame.new(), W.FoamColor, Enum.Material.Snow, Enum.PartType.Cylinder)
	local skirt = K.part(c, V(800, 1.4, 1.4), CFrame.new(), W.FoamColor, Enum.Material.Snow, Enum.PartType.Cylinder) -- a rolling tube of white water
	local flood = waterPart(W.Sea)
	flood.Material = Enum.Material.Glass
	for _, p in { lipFoam, skirt } do
		p.CanQuery, p.CastShadow, p.Transparency = false, false, 1
	end
	local spray = Instance.new("ParticleEmitter")
	spray.Color = ColorSequence.new(Color3.fromRGB(240, 252, 255))
	spray.Texture = "rbxassetid://127195701919732"
	spray.Rate = 0
	spray.Lifetime = NumberRange.new(1.2, 2.2)
	spray.Speed = NumberRange.new(8 * W.Scale, 18 * W.Scale)
	spray.SpreadAngle = Vector2.new(25, 60)
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3 * W.Scale), NumberSequenceKeypoint.new(1, 9 * W.Scale) })
	spray.Transparency = NumberSequence.new(0.25, 1)
	spray.Acceleration = V(0, -12, 0)
	spray.Parent = lipFoam
	local foamBurst = Instance.new("ParticleEmitter") -- white water boiling along the front edge
	foamBurst.Color = ColorSequence.new(W.FoamColor)
	foamBurst.Texture = W.Foam
	foamBurst.Rate = 0
	foamBurst.Lifetime = NumberRange.new(0.8, 1.4)
	foamBurst.Speed = NumberRange.new(3, 9)
	foamBurst.SpreadAngle = Vector2.new(30, 70)
	foamBurst.EmissionDirection = Enum.NormalId.Top
	foamBurst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5 * math.sqrt(W.Scale)), NumberSequenceKeypoint.new(1, 6 * math.sqrt(W.Scale)) })
	foamBurst.Transparency = NumberSequence.new(0.2, 1)
	foamBurst.Acceleration = V(0, -14, 0)
	foamBurst.Parent = skirt
	-- a veil of mist over the face and along the crest: hides where one strip meets the next
	local mists: { ParticleEmitter } = {}
	for _, host in { faceStrips[math.ceil(#faceStrips / 2)], backStrips[#backStrips - 2] } do
		local m = Instance.new("ParticleEmitter")
		m.Color = ColorSequence.new(Color3.fromRGB(225, 242, 250))
		m.Texture = "rbxassetid://127195701919732"
		m.Rate = 0
		m.Lifetime = NumberRange.new(1.4, 2.4)
		m.Speed = NumberRange.new(1, 4)
		m.SpreadAngle = Vector2.new(180, 180)
		m.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5 * W.Scale), NumberSequenceKeypoint.new(1, 11 * W.Scale) })
		m.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
		m.Parent = host
		table.insert(mists, m)
	end
	-- the side profile at height h and curl k (0 = a swell, 1 = the lip thrown forward): points in (z, y), units of h,
	-- z = 0 at the front-most point
	local function catmull(pts: { Vector2 }, n: number): { Vector2 }
		local out = {}
		for i = 0, n do
			local f = i / n * (#pts - 1)
			local j = math.min(math.floor(f) + 1, #pts - 1)
			local t = f - (j - 1)
			local p0, p1, p2, p3 = pts[math.max(j - 1, 1)], pts[j], pts[j + 1], pts[math.min(j + 2, #pts)]
			local t2, t3 = t * t, t * t * t
			table.insert(out, 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
		end
		return out
	end
	local V2 = Vector2.new
	local function profile(k: number): ({ Vector2 }, { Vector2 })
		local back = {
			V2(-2.6, 0.02), V2(-1.5, 0.36), V2(-0.75, 0.76), V2(-0.32 + 0.12 * k, 0.97), V2(0.02 + 0.2 * k, 1.0),
			V2(0.05 + 0.42 * k, 0.9 - 0.04 * k), V2(0.06 + 0.56 * k, 0.74 - 0.14 * k),
		}
		local face = {
			V2(0.0 + 0.4 * k, 0.66 - 0.2 * k), V2(-0.14 + 0.06 * k, 0.5 - 0.06 * k), V2(-0.1, 0.24), V2(0.08, 0.07), V2(0.28, 0.0),
		}
		local maxZ = -math.huge
		for _, q in back do
			maxZ = math.max(maxZ, q.X)
		end
		for _, q in face do
			maxZ = math.max(maxZ, q.X)
		end
		for i, q in back do
			back[i] = V2(q.X - maxZ, q.Y)
		end
		for i, q in face do
			face[i] = V2(q.X - maxZ, q.Y)
		end
		return catmull(back, nStrips * 2), catmull(face, nStrips)
	end
	local function lay(strips: { Part }, pts: { Vector2 }, h: number, front: number, base: number, alpha: number)
		for i, p in strips do
			local a, b = pts[i], pts[i + 1]
			local A, B = V(0, base + a.Y * h, front + a.X * h), V(0, base + b.Y * h, front + b.X * h)
			local len = (B - A).Magnitude
			if len < 0.05 then
				p.Transparency = 1
				continue
			end
			local d = (B - A) / len
			p.Size = V(800, W.Thick, len + W.Thick * 0.6)
			-- x along the wave's length, z along the profile (never lookAt: a vertical stretch would spin it)
			p.CFrame = c.stage * CFrame.fromMatrix((A + B) / 2, V(1, 0, 0), V(0, -d.Z, d.Y))
			p.Transparency = if p.Material == Enum.Material.Snow then 0.1 else alpha
		end
	end
	local scroll = 0
	-- keyframes: { time, front z, height, water level behind it }
	local seaLow = sea - 3
	-- (5th: the lip's curl, 0 = a swell .. 1 = thrown forward, about to break)
	local keys = {
		{ at("Recede", 0.6), -460, 3, seaLow, 0 },
		{ at("Turn", M.Turn and M.Turn.T or 0), -230, 22 * W.Scale, seaLow, 0.15 },
		{ at("Run", M.Run and M.Run.T or 0), -40, 30 * W.Scale, seaLow + 1, 0.4 },
		{ at("Back", M.Back and M.Back.T or 0), 28, 30 * W.Scale, sea + 3, 0.65 },
		{ at("Gate", M.Gate and M.Gate.T or 0), 70, 29 * W.Scale, sea + 6, 0.85 },
		{ at("Reach", M.Reach and M.Reach.T or 0), 84, 28 * W.Scale, sea + 8, 1 },
		{ at("Hit", M.Hit and M.Hit.T or 0), 106, 12 * W.Scale, sea + 12, 1 },
		{ c.seconds + 1, 260, 3, sea + 12, 0 },
	}
	local level = sea + 12 -- the flood once the wave has passed
	local waveFront = -10000
	local function waveAt(t: number): (number?, number, number, number)
		if t < keys[1][1] then
			return nil, 0, sea, 0
		end
		for i = 1, #keys - 1 do
			local a, b = keys[i], keys[i + 1]
			if t <= b[1] then
				local k = smooth((t - a[1]) / math.max(b[1] - a[1], 0.01))
				if i >= 6 then -- the crest comes down in slow motion: linear, no ease
					k = math.clamp((t - a[1]) / math.max(b[1] - a[1], 0.01), 0, 1)
				end
				return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, a[4] + (b[4] - a[4]) * k, a[5] + (b[5] - a[5]) * k
			end
		end
		local z = keys[#keys]
		return z[2], z[3], z[4], z[5]
	end

	-- First-person kit ----------------------------------------------------------------------------------------------
	local arms = makeArms(c.folder)
	local phoneProp = makePhone(c.folder)
	phoneProp.Transparency = 1
	for _, d in phoneProp:GetDescendants() do
		if d:IsA("SurfaceGui") then
			d.Enabled = false
		end
	end
	local function showPhone(on: boolean)
		phoneProp.Transparency = if on then 0 else 1
		for _, d in phoneProp:GetDescendants() do
			if d:IsA("SurfaceGui") then
				d.Enabled = on
			end
		end
	end
	local function meVisible(on: boolean)
		if not me then
			return
		end
		for _, d in me:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = if on then 0 else 1
			end
		end
	end
	local rainPart, rain = emitterPart(c.folder, "CineRain")
	rain.Texture = "rbxassetid://127195701919732"
	rain.Color = ColorSequence.new(Color3.fromRGB(210, 225, 240))
	rain.Rate = 260
	rain.Lifetime = NumberRange.new(0.6, 0.9)
	rain.Speed = NumberRange.new(70, 90)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Size = NumberSequence.new(0.12)
	rain.Squash = NumberSequence.new(-3)
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Transparency = NumberSequence.new(0.35)
	rainPart.Size = V(60, 1, 60)
	local bubblePart, bubbles = emitterPart(c.folder, "CineBubbles")
	bubbles.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255))
	bubbles.Rate = 40
	bubbles.Lifetime = NumberRange.new(1.5, 2.5)
	bubbles.Speed = NumberRange.new(2, 5)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.SpreadAngle = Vector2.new(40, 40)
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 0.25) })
	bubbles.Transparency = NumberSequence.new(0.2, 0.9)
	bubbles.Acceleration = V(0, 4, 0)
	bubblePart.Size = V(8, 4, 8)

	-- Screen layers (under the letterbox and captions) ---------------------------------------------------------------
	local screen = Instance.new("ScreenGui")
	screen.Name = "CineScreen"
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.DisplayOrder = 49
	screen.ResetOnSpawn = false
	screen.Parent = player:WaitForChild("PlayerGui")
	c.folder.Destroying:Once(function()
		screen:Destroy()
	end)
	local function layer(color: Color3, tr: number): Frame
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = tr
		f.BorderSizePixel = 0
		f.Parent = screen
		return f
	end
	local black = layer(Color3.new(0, 0, 0), 0) -- the film opens on black: sound first, then the picture
	local tint = layer(Color3.fromRGB(20, 90, 100), 1) -- under water
	local white = layer(Color3.new(1, 1, 1), 1) -- the hit
	local drops = {} -- water running down your eyes as you surface
	for i = 1, 7 do
		local d = Instance.new("Frame")
		d.BackgroundColor3 = Color3.fromRGB(220, 240, 255)
		d.BackgroundTransparency = 1
		d.BorderSizePixel = 0
		d.Size = UDim2.fromScale(0.012 + (i % 3) * 0.006, 0.08 + (i % 2) * 0.05)
		d.Position = UDim2.fromScale(0.1 + i * 0.12, -0.2)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = d
		d.Parent = screen
		drops[i] = d
	end
	TweenService:Create(black, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()

	-- Camera ----------------------------------------------------------------------------------------------------------
	local camValue = Instance.new("CFrameValue")
	camValue.Name = "CineCam"
	camValue.Value = CFrame.lookAt(P(0, 50, -70), P(0, 10, 60))
	camValue.Parent = c.folder
	local fovValue = Instance.new("NumberValue")
	fovValue.Name = "CineFov"
	fovValue.Value = 50
	fovValue.Parent = c.folder
	local up = c.stage.UpVector
	local function dirS(x: number, y: number, z: number): Vector3 -- a stage-space direction in the world
		return c.stage:VectorToWorldSpace(V(x, y, z))
	end
	local function lookFrom(pos: Vector3, target: Vector3): CFrame
		return CFrame.lookAt(pos, target, up)
	end
	-- the camera operator: a slow sway when calm, a shaking run when in danger
	local function handheld(t: number, amp: number): CFrame
		if amp <= 0 then
			return CFrame.identity
		end
		local slow = CFrame.Angles(math.noise(t * 0.9, 1.3) * 0.022 * amp, math.noise(t * 1.1, 2.7) * 0.028 * amp, math.noise(t * 0.7, 4.1) * 0.012 * amp)
		local fast = CFrame.Angles(math.noise(t * 11, 5.5) * 0.012 * amp * amp, math.noise(t * 13, 6.6) * 0.012 * amp * amp, 0)
		return CFrame.new(math.noise(t * 1.3, 7.7) * 0.12 * amp, math.noise(t * 1.6, 8.8) * 0.1 * amp, 0) * slow * fast
	end
	local function eye(): Vector3
		return if meRoot then meRoot.Position + up * 1.55 + meRoot.CFrame.LookVector * 0.55 else P(9.5, 5, 0)
	end
	local function sayFocus(target: Vector3?)
		if target then
			c.folder:SetAttribute("FocusPull", (camValue.Value.Position - target).Magnitude)
		else
			c.folder:SetAttribute("FocusPull", nil)
		end
	end
	local walkBob, runBob = CFG.Bob.Walk, CFG.Bob.Run
	local stepCount, lastStepPos = 0, (meRoot and meRoot.Position) or Vector3.zero
	local armPose: { [number]: Vector3 } = {}
	local fpShots = { Walk = true, Quake = true, Phone = true, Run = true, Back = true, Reach = true, Under = true, Surface = true }
	local current = ""
	local slowed = false
	local function slowAll(scale: number)
		for _, m in c.folder:GetChildren() do
			local h = m:FindFirstChildOfClass("Humanoid")
			local an = h and h:FindFirstChildOfClass("Animator")
			if an then
				for _, tr in (an :: Animator):GetPlayingAnimationTracks() do
					tr:AdjustSpeed(scale)
				end
			end
		end
		spray.TimeScale = scale
		foamBurst.TimeScale = scale
		for _, m in mists do
			m.TimeScale = scale
		end
	end

	-- What the wave hits ------------------------------------------------------------------------------------------
	-- (the boss 2026-12-13: "if it comes across anything it needs to have a reaction ... knock down a tree, or the
	-- strong tree would stay up but bend, knock down houses, washed up cars"). Each thing reacts the moment the front
	-- reaches it (CutsceneSets tags what each part belongs to): palms bend hard and stay; garden trees snap flat and
	-- ride the water; lamps and poles topple; houses break apart and wash inland; concrete buildings and your home
	-- stand while the sea bursts through their windows; cars and Mo's truck lift, spin and ride the front; benches, bins,
	-- signs, umbrellas, rails and boats are swept along; anyone left in the street goes under. A splash at each hit,
	-- wood, glass and metal under the roar. Phones (LiteMode): only what is near the street, fewer riders and splashes.
	local WH = CFG.WaveHits
	local inland = c.stage:VectorToWorldSpace(V(0, 0, 1))
	local upS = c.stage.UpVector
	type Group = { kind: string, parts: { BasePart }, z: number, base: Vector3, model: Model? }
	local groups: { Group } = {}
	do
		local byId: { [number]: Group } = {}
		for _, d in c.folder:GetChildren() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local size = d.Size
				local lp = c.stage:PointToObjectSpace(d.Position)
				if math.max(size.X, size.Y, size.Z) > 40 or lp.Z < -200 or lp.Z > 140 then
					continue -- the ground, roads, the sea, the rig far out, the hills: never moved
				end
				if lite and math.abs(lp.X) > WH.LiteReach then
					continue
				end
				local kind = d:GetAttribute("WaveKind") :: string?
				if kind == "Fixed" then
					continue
				end
				local id = d:GetAttribute("WaveId") :: number?
				if kind and id then
					local g = byId[id]
					if not g then
						g = { kind = kind, parts = {}, z = math.huge, base = d.Position }
						byId[id] = g
						table.insert(groups, g)
					end
					table.insert(g.parts, d)
					g.z = math.min(g.z, lp.Z - size.Z / 2)
					if d.Position:Dot(upS) - size.Y / 2 < g.base:Dot(upS) then
						g.base = d.Position - upS * (size.Y / 2)
					end
				elseif lp.Y > -2 and lp.Y < 20 then
					table.insert(groups, { kind = "Loose", parts = { d }, z = lp.Z - size.Z / 2, base = d.Position })
				end
			elseif d:IsA("Model") and d:GetAttribute("WaveKind") == "Car" and d ~= passer and d ~= pickup then
				local lp = c.stage:PointToObjectSpace(d:GetPivot().Position)
				if not (lite and math.abs(lp.X) > WH.LiteReach) then
					table.insert(groups, { kind = "Car", parts = {}, z = lp.Z - 5, base = d:GetPivot().Position, model = d })
				end
			end
		end
		table.sort(groups, function(a, b)
			return a.z < b.z
		end)
	end
	local nextGroup = 1
	local riders: { { part: BasePart?, model: Model?, off: Vector3, spin: Vector3, rot: CFrame, t0: number, lift: number } } = {}
	local maxRiders = if lite then WH.LiteRiders else WH.Riders
	local lastSound: { [string]: number } = {}
	local splashes = 0
	local function sound(name: string, at: Vector3, vol: number, pitch: number?)
		local now = os.clock()
		if now - (lastSound[name] or 0) < WH.SoundGap then
			return
		end
		lastSound[name] = now
		CineSound.PlayAt(name, at, vol, pitch)
	end
	local function splash(at: Vector3, big: boolean?)
		if splashes >= (if lite then WH.LiteSplashes else WH.Splashes) then
			return
		end
		splashes += 1
		local holder = K.part(c, V(4, 1, 4), CFrame.new(at), W.FoamColor)
		holder.Transparency, holder.CanQuery = 1, false
		local fb = foamBurst:Clone()
		fb.Rate, fb.Speed, fb.SpreadAngle = 0, NumberRange.new(8, 20), Vector2.new(50, 50)
		fb.Parent = holder
		fb:Emit(if big then 30 else 12)
		task.delay(2.5, function()
			holder:Destroy()
			splashes -= 1
		end)
	end
	local function slowK(): number
		return if slowed then 1 / CFG.SlowMo else 1
	end
	-- turn every part of a group about a hinge at its base (top toward inland)
	local function bend(g: Group, angle: number, seconds: number, style: Enum.EasingStyle)
		local axis = inland:Cross(upS).Unit * -1 -- top goes inland
		local hinge = CFrame.new(g.base)
		local turn = hinge * CFrame.fromAxisAngle(axis, angle) * hinge:Inverse()
		for _, p in g.parts do
			TweenService:Create(p, TweenInfo.new(seconds * slowK(), style, Enum.EasingDirection.Out), { CFrame = turn * p.CFrame }):Play()
		end
	end
	local function ride(p: BasePart?, m: Model?, lift: number)
		if #riders >= maxRiders then
			return false
		end
		local at = if m then m:GetPivot() else (p :: BasePart).CFrame
		table.insert(riders, {
			part = p, model = m, off = Vector3.zero,
			spin = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.4, rot = at.Rotation, t0 = os.clock(), lift = lift,
		})
		return true
	end
	local function scatter(p: BasePart, push: number, rise: number, seconds: number)
		local goal = p.CFrame + inland * push * (0.6 + math.random() * 0.8) + upS * rise + c.stage:VectorToWorldSpace(V((math.random() - 0.5) * 6, 0, 0))
		goal = goal * CFrame.Angles((math.random() - 0.5) * 1.6, (math.random() - 0.5) * 1.6, (math.random() - 0.5) * 1.6)
		TweenService:Create(p, TweenInfo.new(seconds * (0.8 + math.random() * 0.4) * slowK(), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = goal }):Play()
	end
	local function hit(g: Group, lvl: number)
		local at = g.base
		if g.kind == "Palm" then
			bend(g, rad(WH.PalmBend), 0.5, Enum.EasingStyle.Back)
			sound("WoodCrack", at, 0.5, 0.7)
			splash(at)
		elseif g.kind == "Tree" then
			bend(g, rad(86), 0.6, Enum.EasingStyle.Quad)
			sound("WoodCrack", at, 0.8, 1)
			splash(at)
			task.delay(0.6 * slowK(), function()
				for _, p in g.parts do
					if not ride(p, nil, 0) then
						scatter(p, 20, 0, 2.5)
					end
				end
			end)
		elseif g.kind == "Pole" then
			bend(g, rad(80 + math.random() * 10), 0.9, Enum.EasingStyle.Quad)
			sound("Metal", at, 0.6, 0.8)
		elseif g.kind == "House" then
			sound("WoodCrack", at, 1, 0.75)
			splash(at, true)
			for _, p in g.parts do
				if p.Material == Enum.Material.Glass then
					p.Transparency = 1
				elseif p.Size.Magnitude < 6 and ride(p, nil, 0) then
					continue
				else
					scatter(p, WH.HousePush, if p.Material == Enum.Material.ClayRoofTiles or p.Material == Enum.Material.RoofShingles then 2 else -3, 2.2)
				end
			end
			sound("Glass", at, 0.5)
		elseif g.kind == "Strong" then
			local any = false
			for _, p in g.parts do
				if p.Material == Enum.Material.Glass then
					p.Transparency = 1 -- the sea bursts through the window
					if not any then
						any = true
						splash(p.Position, true)
					end
				elseif p.Material == Enum.Material.Fabric then
					scatter(p, 18, 2, 1.6) -- awnings torn off
				end
			end
			if any then
				sound("Glass", at, 0.8)
			end
		elseif g.kind == "Car" and g.model then
			sound("Metal", at, 0.9, 0.7)
			splash(at, true)
			ride(nil, g.model, 2.5)
		else -- Loose: benches, bins, signs, rails, umbrellas, boats, the balloon cart
			local p = g.parts[1]
			if not ride(p, nil, 0) then
				scatter(p, 22, 1, 2)
			end
			splash(at)
		end
	end
	local function react(front: number, lvl: number, dt: number)
		while nextGroup <= #groups and groups[nextGroup].z <= front do
			hit(groups[nextGroup], lvl)
			nextGroup += 1
		end
		-- riders: carried just behind the front, bobbing and tumbling at the water line
		for _, r in riders do
			local e = os.clock() - r.t0
			local from = if r.model then r.model:GetPivot().Position else (r.part :: BasePart).Position
			local lp = c.stage:PointToObjectSpace(from)
			local wantZ = math.max(lp.Z, front - 4 - (r.lift * 2))
			local ground = if lp.Z < -73 then seaLow elseif lp.Z < -34 then sandY else walkY
			local wantY = math.max(math.max(lvl, ground) + r.lift * math.min(e, 1) + 0.3, lp.Y - dt * 6)
			local pos = c.stage:PointToWorldSpace(V(lp.X, wantY, lp.Z + (wantZ - lp.Z) * math.min(dt * 6, 1)))
			r.rot = r.rot * CFrame.Angles(r.spin.X * dt, r.spin.Y * dt, r.spin.Z * dt)
			if r.model then
				r.model:PivotTo(CFrame.new(pos) * r.rot)
			elseif r.part then
				r.part.CFrame = CFrame.new(pos) * r.rot
			end
		end
	end
	-- anyone left in the street goes under (Mo, with his old moment)
	local function sweepActor(m: Model?)
		local r = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (m and r) then
			return
		end
		task.spawn(function()
			while K.alive(c) do
				local zMo = c.stage:PointToObjectSpace(r.Position).Z
				if waveFront >= zMo - 1 then
					break
				end
				task.wait()
			end
			if not K.alive(c) then
				return
			end
			K.move(c, m, c.stage:PointToObjectSpace(r.Position).X, walkY, c.stage:PointToObjectSpace(r.Position).Z, 0.05, "Stumble")
			K.play(m, "Stumble", false, 1.4)
			splash(r.Position, true)
			local cf0 = r.CFrame
			local t1 = os.clock()
			while K.alive(c) and os.clock() - t1 < 1.2 do
				local k = (os.clock() - t1) / 1.2
				r.CFrame = cf0 + inland * k * 10 - upS * k * k * 6
				r.CFrame = r.CFrame * CFrame.Angles(rad(-100) * math.min(k * 2.5, 1), 0, rad(30) * k)
				task.wait()
			end
			if K.alive(c) then
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") or d:IsA("Decal") then
						(d :: any).LocalTransparencyModifier = 1
					end
				end
			end
		end)
	end
	if not CFG.Mo.Enabled then
		sweepActor(mo)
	end

	RunService:BindToRenderStep("CineOpening", Enum.RenderPriority.Camera.Value, function(dt)
		if not K.alive(c) then
			RunService:UnbindFromRenderStep("CineOpening")
			return
		end
		local t = os.clock() - c.t0
		-- which shot
		local id, u, T = order[1].Id, t, order[1].T
		for i, sh in order do
			local m = M[sh.Id]
			if t >= m.at then
				id, u, T = sh.Id, t - m.at, sh.T
			end
		end
		if id ~= current then
			current = id
			local fp = fpShots[id] == true
			meVisible(not fp)
			for _, a in arms do
				a.hand.Transparency = if fp then 0 else 1
				if a.lower then
					a.lower.Transparency = if fp then 0 else 1
				end
			end
			if not fp then
				for _, a in arms do
					a.hand.CFrame = CFrame.new(0, -1e4, 0)
					if a.lower then
						a.lower.CFrame = CFrame.new(0, -1e4, 0)
					end
				end
			end
		end
		local fp = fpShots[id] == true
		if fp then
			meVisible(false) -- accessories and hair load late: hide them every frame
		end
		local cf: CFrame
		local fov = 50
		local amp = CFG.Handheld.Calm
		local arm = "Hidden"
		local bob: any = nil
		local focus: Vector3? = nil

		if id == "Open" then -- crane down from over the beach into the gold light, onto you at the corner
			local k = smooth(u / T)
			local pos = P(-2, 46, -72):Lerp(P(4.5, 7.2, -31), k)
			local target = P(2, 12, 60):Lerp(P(9.5, 4.2, -13), k)
			cf, fov = lookFrom(pos, target), 52 - 8 * k
		elseif id == "Walk" then -- your eyes: walking home; Mo waves from his door and you look over
			local moHead = (mo and mo:FindFirstChild("Head") :: BasePart?)
			local fwd = dirS(0, -0.04, 1)
			local w = 0.55 * bump(u, 0.3, 0.9, 3.6, 4.4) -- you look over at Mo through his whole line
			local toMo = if moHead then (moHead.Position - eye()).Unit else fwd
			cf, fov, bob, arm = lookFrom(eye(), eye() + fwd:Lerp(toMo, w)), CFG.FpFov, walkBob, "Walk"
		elseif id == "Mom" then -- long lens over your shoulder: Mom on the porch far up the street, backlit
			local momHead = mom and mom:FindFirstChild("Head") :: BasePart?
			local target = if momHead then momHead.Position else P(13.8, 5, 98.5)
			local back = 5.2 - 1.2 * smooth(u / T)
			-- from the middle of the road a little behind you: a clear line up the street past the porches and palms
			local le = c.stage:PointToObjectSpace(eye())
			local pos = P(-2.5, walkY + 12, le.Z - back) -- out in the road and high: over the parked cars, a clear line to the porch
			cf, fov, focus = lookFrom(pos, target), 17, target
		elseif id == "Ripple" then -- the lemonade shivers; focus pulls from the glass to the rig as it bursts
			local k = smooth(u / T)
			local pos = P(-9.35, walkY + 3.25, -8.5):Lerp(P(-9.5, walkY + 3.2, -8.95), k)
			cf, fov = lookFrom(pos, P(-55, sea + 2, -380)), 36
			local near = (pos - juice.Position).Magnitude
			c.folder:SetAttribute("FocusPull", if u < 1.15 then near else near + (360 - near) * smooth((u - 1.15) / 0.6))
			amp = 0.05
		elseif id == "Quake" then -- your eyes: the ground lurches, knees buckle, hands up
			local drop = 0.9 * bump(u, 0.2, 0.55, 0.9, 1.6)
			local roll = rad(9) * math.noise(u * 3, 9.1) * bump(u, 0.15, 0.4, 1.8, 2.6)
			cf = lookFrom(eye() - up * drop, eye() - up * drop + dirS(0, -0.03, -1)) * CFrame.Angles(0, 0, roll)
			fov, amp, arm = CFG.FpFov, CFG.Handheld.Danger * (1 - 0.5 * smooth((u - 1.5) / 1.2)), if u > 0.3 then "Brace" else "Hidden"
		elseif id == "Phone" then -- your eyes: down at the alert in your hand, then up at the sea
			local pitch = -rad(36) * (1 - smooth((u - 1.35) / 0.7))
			local base = lookFrom(eye(), eye() + dirS(0, 0, -1))
			cf, fov, amp, arm = base * CFrame.Angles(pitch, 0, 0), CFG.FpFov, CFG.Handheld.Tense, if u < 1.8 then "Phone" else "Hidden"
		elseif id == "Recede" then -- over Grandpa Joe's shoulder: the sea pulls back, a dark line on the horizon
			local k = smooth(u / T)
			local pos = P(7.4, 6.1, -29.8):Lerp(P(9.6, 7.3, -23.2), k)
			cf, fov, amp = lookFrom(pos, P(-2, sea, -170):Lerp(P(-2, sea + 4, -220), k)), 40 + 6 * k, CFG.Handheld.Tense
			c.folder:SetAttribute("FocusPull", 160)
		elseif id == "Turn" then -- medium close-up from behind your shoulder: you, small against the dark line coming in
			local head = me and me:FindFirstChild("Head") :: BasePart?
			local target = if head then head.Position else eye()
			local k = smooth(u / T)
			local far = P(-2, sea + 4, -220) -- the wave line out at sea (Recede looks at the same place)
			local hcf = if head then head.CFrame else CFrame.new(target)
			-- from the rig (where the wave comes from) to your head: the camera sits on that line behind you
			local fromSea = target - P(-55, sea + 2, -380)
			local flatBack = Vector3.new(fromSea.X, 0, fromSea.Z)
			local _ = hcf
			flatBack = if flatBack.Magnitude > 0.01 then flatBack.Unit else dirS(0, 0, 1)
			local right = flatBack:Cross(up).Unit * -1
			local pos = target + flatBack * (5 - 0.6 * k) - right * 1.8 + up * 0.5 -- behind your head, right shoulder, a little high
			cf, fov, amp = lookFrom(pos, target - flatBack * 60 - up * 3), 38 - 4 * k, CFG.Handheld.Tense -- over you, the way you face: the sea
			focus = if k < 0.45 then target else far -- the focus slips from your shoulder to the sea
		elseif id == "Run" then -- your eyes: sprinting up the street, Mom far ahead
			cf, fov, bob, arm, amp = lookFrom(eye(), eye() + dirS(0, -0.02, 1)), CFG.FpFov + 4, runBob, "Run", CFG.Handheld.Danger * 0.6
		elseif id == "Back" then -- your eyes: a look back over your shoulder at the wall of water, and at Mo
			local look = bump(u, 0.2, 0.85, 1.75, 2.3)
			local a = -rad(150) * look
			local d = V(math.sin(a), 0.03 + 0.5 * look, math.cos(a)) -- tilt up: the wave towers over the town
			local moHead = mo and mo:FindFirstChild("Head") :: BasePart?
			local dir = dirS(d.X, d.Y, d.Z).Unit
			if moHead and look > 0 and CFG.Mo.Enabled then -- your eyes find Mo, then tilt up the wall towering behind him
				local dist = (moHead.Position - eye()).Magnitude
				local toMo = (moHead.Position + up * dist * 0.42 - eye()).Unit
				dir = dir:Lerp(toMo, look).Unit
			end
			cf, fov, bob, arm, amp = lookFrom(eye(), eye() + dir), CFG.FpFov + 4 - 6 * look, runBob, "Run", CFG.Handheld.Danger
		elseif id == "Gate" then -- low from the porch behind Mom: you run for the gate, the wave behind you
			local k = smooth(u / T)
			local target = (if meRoot then meRoot.Position else P(10, 3, 90)) + up * 1
			cf, fov, amp = lookFrom(P(13.2, 7.4, 107.6):Lerp(P(13, 7, 106.4), k), target), 52, CFG.Handheld.Danger * 0.9
		elseif id == "Reach" then -- your eyes: your hand reaching for hers
			local momHand = mom and (mom:FindFirstChild("RightHand") or mom:FindFirstChild("Head")) :: BasePart?
			local target = if momHand then momHand.Position else P(13, 4, 98)
			cf, fov, amp, arm, focus = lookFrom(eye(), target), CFG.FpFov - 6, CFG.Handheld.Danger * 0.6, "Reach", target
		elseif id == "Hit" then -- slow motion, wide from across the street: the wave comes down between you
			local k = smooth(u / T)
			cf, fov, amp = lookFrom(P(-6, 14, 89):Lerp(P(-4.8, 13.2, 91.5), k), P(12, 4, 97.5)), 44, 0.25 + W.Kick * bump(u, 0.8, 0.95, 1.2, 1.9) -- the crash shakes the camera
		elseif id == "Under" then -- your eyes: under the water, tumbling, light from above
			local pos = P(11.5, level - 4.5, 99):Lerp(P(9.5, level - 3.4, 91), u / T)
			local base = lookFrom(pos, pos + dirS(0, 0.15, -1))
			cf = base * CFrame.Angles(math.sin(u * 1.3) * 0.5, u * 0.7, u * 1.4)
			fov, amp, arm = 80, 0.3, "Flail"
		elseif id == "Surface" then -- your eyes: you burst up for air in the storm; Mom's boat pulls away
			local rise = smooth(u / 0.4)
			local y = (level - 1.6) + (2.3 + math.sin(u * 3.1) * 0.25) * rise
			local pos = P(9.8, y, 92)
			cf = lookFrom(pos, P(5, level + 2.5, 122)) * CFrame.Angles(0, 0, math.sin(u * 2.3) * 0.06)
			fov, amp, arm = 72, CFG.Handheld.Tense, "Tread"
		else -- "Drift": crane up into the rain; her boat one way, you on a door the other
			local k = smooth(u / T)
			cf, fov, amp = lookFrom(P(22, 13, 86):Lerp(P(34, 44, 50), k), P(12, level, 92):Lerp(P(10, level, 78), k)), 50, CFG.Handheld.Calm
		end
		-- head bob and footsteps while you walk or run (your eyes)
		if bob and meRoot then
			local moved = (meRoot.Position - lastStepPos).Magnitude
			local stride = if bob == runBob then 3.6 else 2.4
			if moved >= stride then
				lastStepPos = meRoot.Position
				stepCount += 1
				local wet = waveFront > meRoot.Position.Z - 2
				CineSound.Step(if wet then "Water" else "Stone", if bob == runBob then 1.15 else 0.85)
				if stepCount % 3 == 0 then
					CineSound.Play("Cloth", if bob == runBob then 0.8 else 0.4, 0.9 + math.random() * 0.2)
				end
			end
			local ph = (stepCount + math.min(moved / stride, 1)) * math.pi
			local bobY = math.abs(math.sin(ph)) * bob.Up
			local side = math.sin(ph) * bob.Side
			cf = cf * CFrame.new(side, bobY - bob.Up * 0.5, 0) * CFrame.Angles(0, 0, rad(bob.Roll) * math.sin(ph))
			armPose.phase = ph :: any
		elseif meRoot then
			lastStepPos = meRoot.Position
		end
		cf *= handheld(t, amp)
		camValue.Value = cf
		fovValue.Value = fov
		if focus then
			sayFocus(focus)
		elseif id ~= "Ripple" and id ~= "Recede" then
			c.folder:SetAttribute("FocusPull", nil)
		end
		-- your arms (eased into each pose)
		if fp then
			local ph = (armPose.phase :: any) or 0
			for i, a in arms do
				local want = handTarget(arm, a.side, t, ph)
				local have = armPose[i] or want
				local k = math.min(1, dt * (if arm == "Run" then 22 else 9))
				have = have:Lerp(want, k)
				armPose[i] = have
				placeArm(a, cf, have)
			end
			local right = arms[2] or arms[1]
			if arm == "Phone" and right then
				phoneProp.CFrame = cf * CFrame.new(0.12, -0.42, -1.35) * CFrame.Angles(rad(28), rad(-6), 0)
			end
		end
		showPhone(fp and arm == "Phone")
		rainPart.CFrame = CFrame.new(cf.Position + up * 18)
		bubblePart.CFrame = CFrame.new(cf.Position + cf.LookVector * 4 - up * 1.5)
		-- slow motion while the wave comes down
		local wantSlow = id == "Hit"
		if wantSlow ~= slowed then
			slowed = wantSlow
			slowAll(if wantSlow then CFG.SlowMo else 1)
		end
		-- the wave
		local front, h, lvl, curl = waveAt(t)
		if front then
			waveFront = front
			local floor = if front < -73 then seaLow elseif front < -34 then sandY else walkY
			local base = seaLow
			local backPts, facePts = profile(curl)
			lay(backStrips, backPts, h, front, base, W.Transparency)
			lay(faceStrips, facePts, h, front, base, 0)
			-- white water: a rolling tube of foam at the lip, a band of foam at the toe
			local tip = backPts[#backPts]
			local r = math.max(0.06 * h * (0.4 + curl), 0.8)
			lipFoam.Size = V(800, r * 2, r * 2)
			lipFoam.CFrame = SC(c, 0, base + tip.Y * h, front + tip.X * h - r * 0.4)
			lipFoam.Transparency = if h > 6 then 0.3 else 0.6
			-- the foot: a tall band of boiling white water where the wall meets the street
			local footH = 1.4 + h * W.Foot
			skirt.Size = V(800, footH, footH)
			skirt.CFrame = SC(c, 0, math.max(lvl, floor) + footH * 0.3, front - footH * 0.2)
			skirt.Transparency = 0.15
			-- the sea behind it, pouring in
			local backZ, bottom = -600, seaLow - 6
			flood.Size = V(800, lvl - bottom, front - backZ)
			flood.CFrame = SC(c, 0, (lvl + bottom) / 2, (front + backZ) / 2)
			flood.Transparency = W.Transparency + 0.2 -- the flood a little clearer, like the sea
			scroll += dt * (if slowed then CFG.SlowMo else 1)
			for _, tx in foamTex do
				tx.Transparency = W.FoamAlpha
				if tx.Parent == flood then
					tx.OffsetStudsV = -scroll * W.ScrollIn
				else
					tx.OffsetStudsV = scroll * W.ScrollUp
				end
			end
			react(front, lvl, dt)
			spray.Rate = if h > 10 then (if lite then W.LiteSpray else W.Spray) else 30
			foamBurst.Rate = if h > 6 then (if lite then W.FoamRate * 0.4 else W.FoamRate) else 0
			for _, m in mists do
				m.Rate = if h > 12 then (if lite then W.LiteMist else W.Mist) else 0
			end
		end
	end)
	c.folder.Destroying:Once(function()
		RunService:UnbindFromRenderStep("CineOpening")
		if slowed then
			slowAll(1)
		end
	end)

	-- Action and sound, shot by shot ---------------------------------------------------------------------------------
	-- Open: sound before picture (the beach, gulls, kids), the piano already playing (Cutscene.client)
	CineSound.Space("Beach")
	CineSound.Loop("Beach", 1, 1.5)
	CineSound.Loop("Gulls", 0.8, 2)
	CineSound.Music(CFG.Music.Calm, 1.5)
	-- Walk: you head home; Mo leans out of his ice cream truck
	after("Walk", 0, function()
		CineSound.Space("Street")
		K.move(c, me, 9.5, walkY, 4.5, M.Walk.T, "Walk", 0.95)
		CineSound.Loop("BreathCalm", 1, 0.8)
		CineSound.Loop("Bag", 0.35, 0.6)
		CineSound.Play("Cloth", 0.7)
		if mo then
			K.play(mo, "Cheer", true)
		end
	end)
	after("Walk", 2.6, function()
		if mo then
			K.play(mo, "Laugh", true)
		end
	end)
	-- Mom: she waves from the porch, then calls you in
	after("Mom", 0, function()
		K.move(c, me, 9.5, walkY, 11, M.Mom.T + 0.4, "Walk", 0.8)
		if mom then
			K.play(mom, "Cheer", true)
		end
	end)
	after("Mom", 0.45, function()
		if mom then
			K.play(mom, "Talk", true)
		end
	end)
	-- Ripple: a low rumble you feel before you hear; the glass shivers; out at sea the rig bursts
	after("Ripple", 0, function()
		K.face(c, me, 9.5, -100)
		if me then
			K.play(me, "Idle", true)
		end
		-- the jingle warbles and dies into silence (CINE_OPENING.Music.Warble)
		CineSound.Warble(CFG.Music.Warble or 0.8, 1.1)
		CineSound.Music(0, 1.6)
		CineSound.Play("Rumble", 0.55, 0.8)
		local t0 = os.clock()
		task.spawn(function()
			while K.alive(c) and os.clock() - t0 < M.Ripple.T + 0.2 do
				local e = os.clock() - t0
				local k = math.clamp(e / 1.2, 0, 1)
				juice.CFrame = juiceCf + V(0, math.sin(e * 40) * 0.012 * k, 0)
				glass.CFrame = glassCf + V(math.noise(e * 25, 1) * 0.02 * k, 0, math.noise(e * 25, 2) * 0.02 * k)
				for i, r in rings do
					local ph = (e * 1.6 + i / 3) % 1
					r.Size = V(0.02, 0.05 + ph * 0.42, 0.05 + ph * 0.42)
					r.CFrame = juice.CFrame + V(0, 0.02, 0)
					r.Transparency = 0.3 + 0.7 * ph + (1 - k) * 0.7
				end
				task.wait()
			end
			for _, r in rings do
				r.Transparency = 1
			end
		end)
	end)
	after("Ripple", 1.45, function()
		if flame then
			K.burst(c, rigBase, flame)
		end
		CineSound.PlayAt("RigBoom", rigBase, 4)
	end)
	-- Quake: everyone stops; Rosa lets go of her balloons; a car alarm; you stumble
	after("Quake", 0, function()
		calm = false
		CineSound.Play("Rumble", 1)
		CineSound.Loop("Beach", 0, 1.2)
		CineSound.Loop("BreathCalm", 0, 0.4)
		CineSound.Loop("BreathPanic", 0.7, 0.6)
		-- everyone flinches (a real stagger and duck), then stays scared; nobody moves in step
		for _, m in { rosa, lilyMom, lily, f1, f2, bro, mo, max, mom, joe } do
			if m then
				task.delay(math.random() * 0.25, function()
					if K.alive(c) then
						K.play(m, "Flinch", false, 0.9 + math.random() * 0.25)
					end
				end)
				task.delay(1.9 + math.random() * 0.4, function()
					if K.alive(c) then
						K.play(m, "Scared", true)
					end
				end)
			end
		end
		if dale then
			K.move(c, dale, -12, -1.6, -80, 0.3, "Scared")
		end
		if june then
			K.put(june, P(-19, sandY, -50), P(-19, sandY, -80))
			K.play(june, "Scared", true)
		end
	end)
	after("Quake", 0.35, function()
		if not CineSound.Line("you_quake_grunt") then
			CineSound.Play("GruntBig", 0.8)
		end
		CineSound.Play("Cloth", 1)
	end)
	after("Quake", 0.6, function()
		for _, b in bunch do
			b.free = true
		end
	end)
	after("Quake", 0.8, function()
		CineSound.Loop("CarAlarm", 1, 0.3)
		CineSound.Play("Gasp", 0.5)
	end)
	-- Phone: every phone screams at once
	after("Phone", 0, function()
		CineSound.Play("Buzz", 1)
		for _, m in { lilyMom, f1, f2, rosa } do
			K.phone(m)
			if m then
				K.play(m, "Photo", true)
			end
		end
	end)
	after("Phone", 0.25, function()
		CineSound.Play("Alert", 1)
		CineSound.PlayAt("Alert", P(-8, 3, -25), 1.4, 0.97)
		CineSound.PlayAt("Alert", P(-10, 3, -2), 1.2, 1.03)
	end)
	after("Phone", 1.7, function()
		CineSound.Play("Cloth", 0.6)
	end)
	-- Recede: the music stops dead. The sea draws back off the sand; a boat tips over in the mud; a far roar builds.
	after("Recede", 0, function()
		CineSound.Space("Beach")
		CineSound.Music(0, 0.4)
		CineSound.Loop("Gulls", 0, 1)
		CineSound.Loop("CarAlarm", 0.5, 1)
		CineSound.Loop("Roar", 0.5, 2.5)
		if joe then
			K.play(joe, "Photo", true)
		end
		for _, s in seaTiles do
			TweenService:Create(s.part, TweenInfo.new(2.4, Enum.EasingStyle.Sine), { CFrame = s.cf - up * 3 }):Play()
		end
	end)
	after("Recede", 1.2, function()
		if joe then
			K.face(c, joe, 6, 40)
			K.play(joe, "Point", true)
		end
		-- the beach runs for home (inland); Lily's mom takes Lily's hand
		K.move(c, lilyMom, 4.4, roadY, 300, 300 / 11, "Flee")
		K.move(c, lily, 5.9, roadY, 300, 300 / 11, "Run", 1.3)
		K.move(c, rosa, 1.5, roadY, 300, 300 / 10.5, "Run")
		K.move(c, f1, -9.5, walkY, 300, 300 / 10, "Flee")
		K.move(c, f2, -8.5, walkY, 300, 300 / 10.5, "Run")
		if not CFG.Mo.Enabled then -- Mo's old moment: he runs from his truck with everyone, slower (the wave catches him)
			K.move(c, mo, -10.3, walkY, 300, 308 / CFG.Mo.FleeSpeed, "Flee")
		end
		K.move(c, june, 3, roadY, 300, 350 / 8, "Run", 0.8)
	end)
	after("Recede", 2.2, function()
		K.move(c, joe, 2.5, roadY, 300, 333 / 9, "Run", 0.8)
	end)
	-- Turn: a breath in; "Mom!"; you turn for home
	after("Turn", 0, function()
		K.face(c, me, 9.5, -100) -- still staring out to sea when the shot opens (the camera is behind you)
		CineSound.Space("Street")
		CineSound.Loop("Roar", 0.8, 1.5)
	end)
	after("Turn", 0.45, function()
		CineSound.Play("Gasp", 0.7)
	end)
	after("Turn", (M.Turn and M.Turn.T or 2) - 0.25, function() -- you turn for home on the cut, so the camera behind you never sees your face
		K.face(c, me, 9.5, 120)
		CineSound.Play("Cloth", 0.8)
	end)
	-- Run: the sprint. Breath, feet, clothes, backpack, people screaming past, the roar behind you.
	after("Run", 0, function()
		K.move(c, me, 9.5, walkY, 62, M.Run.T, "Run", 1.25)
		CineSound.Loop("BreathPanic", 0.35, 0.5)
		CineSound.Loop("BreathRun", 1, 0.4)
		CineSound.Loop("ClothLoop", 1, 0.4)
		CineSound.Loop("Bag", 1, 0.4)
		CineSound.Loop("Surf", 0.4, 3)
		CineSound.Loop("Roar", 1, 2)
		CineSound.Play("Screams", 1)
		if mom then
			K.play(mom, "Point", true)
		end
		-- Max froze in the road; Coach Dale runs in and shoves him clear of the rolling pickup
		if max then
			K.put(max, P(-3.6, roadY, 36), P(-3.6, roadY, 0))
			K.play(max, "Scared", true)
		end
		if dale then
			K.put(dale, P(-9.2, walkY, 41), P(-3, walkY, 36))
		end
		K.move(c, dale, -2.6, roadY, 36.2, 0.9, "Run", 1.4)
	end)
	after("Run", 1.0, function()
		if dale then
			K.play(dale, "Throw", false, 1.8)
		end
		maxBalloon.free = true
		maxBalloon.rise = 1.8
		K.move(c, max, -9.4, walkY, 35, 0.35, "Stumble")
		CineSound.PlayAt("Grunt", P(-3, 4, 36), 1.2, 0.85)
	end)
	after("Run", 1.6, function()
		K.move(c, dale, -9, walkY, 300, 260 / 11, "Run", 1.2)
		K.move(c, max, -9.8, walkY, 300, 265 / 9, "Run", 1.3)
	end)
	-- Mo (the boss 2026-12-13): he stays to pull his truck's shutter down, runs too late, looks back over his shoulder on
	-- "What the-" (the Back shot's line), and the wave takes him mid-word: foam over him, he falls and goes under.
	local MO = CFG.Mo
	local moSwept = false
	local moHitAt = at("Back", MO.HitAt)
	if MO.Enabled then -- (switched off: the boss 2026-12-13 "forget about that"; the wave takes him like everything else)
	after("Run", MO.Leave, function()
		if not mo then
			return
		end
		local leaveAt = at("Run", MO.Leave)
		local zHit = (waveAt(moHitAt))
		local z0 = CFG.MoTruck.Z
		local speed = math.max(((zHit or z0 + 12) - z0) / math.max(moHitAt - leaveAt, 0.5), 3)
		K.put(mo, P(-9.6, walkY, z0), P(-9.6, walkY, 300))
		K.move(c, mo, -9.6, walkY, 300, (300 - z0) / speed, "Flee", 0.85)
		CineSound.PlayAt("Grunt", P(-9.6, 4, z0), 0.9, 0.8)
	end)
	after("Back", MO.Look, function() -- a real look back: his head turns over his left shoulder
		local neck = mo and JointUtil.Find(mo, "Neck", true)
		local turn = CFrame.Angles(rad(8), rad(95), 0)
		if neck and JointUtil.IsMotor(neck) then
			TweenService:Create(neck, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { C0 = neck.C0 * turn }):Play()
		elseif neck then -- an upgraded rig (AnimationConstraint): the same turn on top of his run, through Transform
			local t0 = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.PreSimulation:Connect(function()
				if not (mo and mo.Parent and neck.Parent) or not K.alive(c) then
					conn:Disconnect()
					return
				end
				local a = math.clamp((os.clock() - t0) / 0.3, 0, 1)
				neck.Transform = CFrame.identity:Lerp(turn, 1 - (1 - a) * (1 - a)) * neck.Transform
			end)
		end
	end)
	-- the moment the front reaches him (checked each frame from his look-back on, so it lands on the word)
	after("Back", MO.Look, function()
		local r = mo and mo:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (mo and r) then
			return
		end
		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(function()
			if not K.alive(c) or moSwept then
				conn:Disconnect()
				return
			end
			local zMo = c.stage:PointToObjectSpace(r.Position).Z
			if waveFront < zMo - 0.5 and os.clock() - c.t0 < moHitAt then
				return
			end
			moSwept = true
			conn:Disconnect()
			K.move(c, mo, -9.6, walkY, zMo, 0.05, "Stumble") -- stops his run
			K.play(mo, "Stumble", false, 1.4)
			-- the splash: white water bursts over him (emitters on a small part at him, not on the 800-wide wave)
			local at = K.part(c, V(4, 1, 4), CFrame.new(r.Position), W.FoamColor)
			at.Transparency, at.CanQuery = 1, false
			local fb = foamBurst:Clone()
			fb.Rate, fb.Speed, fb.SpreadAngle = 0, NumberRange.new(10, 22), Vector2.new(50, 50)
			fb.Parent = at
			fb:Emit(if lite then 15 else 40)
			local sp = spray:Clone()
			sp.Rate = 0
			sp.Parent = at
			sp:Emit(if lite then 8 else 24)
			task.delay(3, function()
				at:Destroy()
			end)
			CineSound.PlayAt("Crash", r.Position, 0.9, 1.15)
			-- knocked flat and carried with the front, pulled under
			local cf0 = r.CFrame
			local t1 = os.clock()
			local sweep: RBXScriptConnection
			sweep = RunService.Heartbeat:Connect(function()
				local e = os.clock() - t1
				if not K.alive(c) or e > 1.2 then
					sweep:Disconnect()
					if K.alive(c) then
						for _, d in mo:GetDescendants() do
							if d:IsA("BasePart") or d:IsA("Decal") then
								(d :: any).LocalTransparencyModifier = 1
							end
						end
					end
					return
				end
				local k = math.clamp(e / 1.2, 0, 1)
				r.CFrame = cf0 * CFrame.new(0, -k * k * 6, -k * 9) * CFrame.Angles(rad(-100) * math.min(k * 2.5, 1), 0, rad(30) * k)
			end)
		end)
	end)
	end
	after("Back", 0, function()
		K.move(c, me, 9.5, walkY, 84, M.Back.T, "Run", 1.1)
		CineSound.Play("Rumble", 1) -- the wave is huge now: the ground shakes under its weight
		CineSound.Loop("Surf", 0.8, 1.5)
		CineSound.Loop("BreathPanic", 0.8, 0.5)
	end)
	-- Gate: you run for Mom's gate; she reaches over it, your little brother holding on to her
	after("Gate", 0, function()
		K.move(c, me, 11.0, walkY, 96.4, M.Gate.T, "Run", 1)
		CineSound.Loop("Surf", 1, 1)
		if mom then
			K.face(c, mom, 9, 88)
			K.play(mom, "Point", true)
		end
		if bro then
			K.play(bro, "Scared", true)
		end
	end)
	after("Gate", 0.15, function()
		local head = mom and mom:FindFirstChild("Head") :: BasePart?
		if head then
			CineSound.PlayAt("Gasp", head, 0.5, 0.9) -- her breath before she shouts
		end
	end)
	-- Reach: the light dies as the wave's shadow falls over you; your heart is all you hear
	after("Reach", 0, function()
		if mom then
			K.play(mom, "Grab", false)
		end
		K.face(c, me, 13.8, 98.5)
		light("Storm", 1.4)
		CineSound.Loop("Heart", 1, 0.5)
		CineSound.Loop("CarAlarm", 0, 0.8)
		CineSound.Play("Cloth", 0.8)
	end)
	-- Hit: slow motion; the crash is a deep boom; the white of the spray
	after("Hit", 0.85, function()
		CineSound.Play("Crash", 1)
		CineSound.Loop("BreathRun", 0, 0.6)
		CineSound.Loop("BreathPanic", 0, 0.6)
	end)
	after("Hit", 1.35, function()
		white.BackgroundTransparency = 0.55
		TweenService:Create(white, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
		CineSound.Play("Thunk", 1)
		CineSound.Under(true, 0.5)
		CineSound.Loop("ClothLoop", 0, 0.4)
		CineSound.Loop("Bag", 0, 0.4)
		-- the water takes you and pushes Mom back up her steps
		local r = meRoot
		if r then
			TweenService:Create(r, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { CFrame = r.CFrame * CFrame.new(0, 1.5, 2.5) * CFrame.Angles(rad(-60), 0, rad(20)) }):Play()
		end
		K.move(c, mom, 14.6, walkY, 101.5, 0.6, "Scared")
	end)
	-- Under: everything goes far away and dull; bubbles; junk from the street tumbles past
	after("Under", 0, function()
		light("Under", 0.3)
		CineSound.Space("Under")
		TweenService:Create(tint, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
		bubbles.Enabled = true
		CineSound.Loop("Under", 1, 0.3)
		CineSound.Loop("Roar", 0.4, 0.5)
		CineSound.Loop("Surf", 0.5, 0.5)
		CineSound.Play("Bubbles", 1)
		-- debris: a lawn chair, the red balloon, a beach ball, a cooler lid
		local junk = {
			{ V(1.4, 0.2, 1.6), Color3.fromRGB(70, 160, 220), V(10.5, level - 3.2, 95) },
			{ V(1.2, 1.2, 1.2), Color3.fromRGB(240, 70, 80), V(8.8, level - 2.5, 93.5) },
			{ V(1.6, 0.3, 1), Color3.fromRGB(245, 245, 240), V(12, level - 4.8, 94) },
		}
		for i, j in junk do
			local p = K.part(c, j[1], SC(c, j[3].X, j[3].Y, j[3].Z), j[2], Enum.Material.SmoothPlastic, if i == 2 then Enum.PartType.Ball else nil)
			p.CanQuery = false
			K.tween(p, M.Under.T, { CFrame = SC(c, j[3].X - 2, j[3].Y + 1.5, j[3].Z - 7) * CFrame.Angles(i, i * 2, i) }, Enum.EasingStyle.Linear)
		end
		-- light from the surface: soft shafts
		for i = 1, 4 do
			local beam = K.part(c, V(0.6, 14, 0.6), SC(c, 8 + i * 1.3, level - 3, 92 + i) * CFrame.Angles(rad(15), 0, rad(-12 + i * 5)), Color3.fromRGB(200, 245, 240), Enum.Material.Neon)
			beam.Transparency = 0.86
			beam.CanQuery = false
			beam.CastShadow = false
		end
	end)
	after("Under", 1.5, function()
		CineSound.Play("Bubbles", 0.8, 0.8)
	end)
	-- Surface: you break the surface: a huge breath, coughing, rain, thunder. Mom's boat is pulling away.
	after("Surface", 0.35, function()
		light("Storm", 0.2)
		CineSound.Space("Sea")
		tint.BackgroundTransparency = 1
		bubbles.Enabled = false
		rain.Enabled = true
		CineSound.Under(false, 0.1)
		CineSound.Loop("Under", 0, 0.2)
		CineSound.Loop("Heart", 0, 1.5)
		CineSound.Loop("Roar", 0, 1)
		CineSound.Loop("Rain", 1, 0.4)
		CineSound.Loop("Surf", 0.5, 0.5)
		CineSound.Loop("Drips", 0.7, 0.3)
		CineSound.Play("Emerge", 1)
		if not CineSound.Line("you_surface_gasp") then
			CineSound.Play("Gasp", 1)
			task.delay(0.5, CineSound.Play, "Cough", 1)
		end
		CineSound.Loop("BreathPanic", 0.6, 0.8)
		for i, d in drops do
			d.BackgroundTransparency = 0.55
			d.Position = UDim2.fromScale(0.08 + i * 0.12, -0.15 + (i % 3) * 0.05)
			TweenService:Create(d, TweenInfo.new(0.9 + (i % 3) * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.fromScale(0.08 + i * 0.12 + (i % 2) * 0.02, 1.1), BackgroundTransparency = 0.85 }):Play()
		end
	end)
	after("Surface", 1.3, function()
		CineSound.Play("Thunder", 1)
	end)
	-- the lifeguards' RESCUE boat with Mom and your brother aboard, Mom reaching back for you
	after("Surface", 0, function()
		local orange = Color3.fromRGB(255, 120, 40)
		local boat = Instance.new("Model")
		boat.Name = "MomBoat"
		local function add(size: Vector3, pos: Vector3, col: Color3, mat: Enum.Material?)
			K.part(c, size, CFrame.new(pos), col, mat).Parent = boat
		end
		add(V(5.5, 2.2, 11), V(0, 0, 0), K.WHITE)
		add(V(5.6, 0.5, 11.1), V(0, 0.6, 0), orange)
		add(V(5, 0.3, 10.5), V(0, 1.1, 0), Color3.fromRGB(150, 155, 160), Enum.Material.DiamondPlate)
		add(V(2.4, 1.8, 1.2), V(-0.8, 2.15, -1.5), K.WHITE)
		for _, sx in { 1, -1 } do
			local label = K.sign(c, V(4.5, 0.9, 0.2), CFrame.new(sx * 2.85, 0, 0) * CFrame.Angles(0, -sx * math.pi / 2, 0), orange, "RESCUE", K.WHITE)
			label.Parent = boat
		end
		boat.WorldPivot = CFrame.new()
		boat.Parent = c.folder
		local driver = K.townie(c, 8, walkY, 96, 8, 80, 4, "Idle", false, "Lifeguard")
		if mom then
			K.play(mom, "Point", true)
		end
		if bro then
			K.play(bro, "Scared", true)
		end
		local riders = { { m = mom, at = V(0.6, 1.25, 3.2), back = true }, { m = bro, at = V(-1.3, 1.25, 2.2), back = true }, { m = driver, at = V(-0.8, 1.25, 0), back = false } }
		local from, to = V(7, 0, 110), V(1, 0, 165)
		local t0 = os.clock()
		local dur = math.max(c.seconds - at("Surface"), 1)
		CineSound.PlayAt("Surf", boat.PrimaryPart or (boat:FindFirstChildWhichIsA("BasePart") :: BasePart), 0.3)
		while K.alive(c) do
			local k = math.clamp((os.clock() - t0) / dur, 0, 1)
			local p = from:Lerp(to, k)
			local pos, ahead = P(p.X, level + 0.4, p.Z), P(p.X - 3, level + 0.4, p.Z + 10)
			local bcf = CFrame.lookAt(pos, ahead) * CFrame.Angles(math.sin(os.clock() * 3) * 0.04, 0, math.sin(os.clock() * 2.2) * 0.06)
			boat:PivotTo(bcf)
			for _, r in riders do
				local m = r.m
				local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
				if m and root then
					local feet = bcf * r.at
					local look = if r.back then -bcf.LookVector else bcf.LookVector
					local atp = feet + V(0, K.upOf(m), 0)
					root.CFrame = CFrame.lookAt(atp, atp + V(look.X, 0, look.Z))
				end
			end
			task.wait()
		end
	end)
	-- Drift: you on a floating door, carried out toward the sea; the strings come in; fade to black
	after("Drift", 0, function()
		CineSound.Music(CFG.Music.SadVolume / Config.CUTSCENE_MUSIC_VOLUME * 0.9, 1.5, CFG.Music.Sad)
		CineSound.Loop("BreathPanic", 0, 1.5)
		CineSound.Loop("Drips", 0.3, 1)
		local door = K.part(c, V(3.2, 0.35, 6.6), SC(c, 12, level + 0.1, 92), Color3.fromRGB(240, 235, 220), Enum.Material.WoodPlanks)
		door.CanQuery = false
		if me and meRoot then
			local hum = me:FindFirstChildOfClass("Humanoid")
			local an = hum and hum:FindFirstChildOfClass("Animator")
			if an then
				for _, tr in (an :: Animator):GetPlayingAnimationTracks() do
					tr:Stop(0.2)
				end
			end
		end
		local t0 = os.clock()
		while K.alive(c) do
			local k = math.clamp((os.clock() - t0) / M.Drift.T, 0, 1)
			local z = 92 - 16 * k
			local bobY = math.sin(os.clock() * 1.8) * 0.15
			local dcf = SC(c, 12 - 2 * k, level + 0.15 + bobY, z) * CFrame.Angles(math.sin(os.clock()) * 0.05, k * 0.6, 0)
			door.CFrame = dcf
			if meRoot then
				meRoot.CFrame = dcf * CFrame.new(0, 0.7, 0) * CFrame.Angles(rad(-90), 0, 0)
			end
			task.wait()
		end
	end)
	after("Drift", (M.Drift and M.Drift.T or 3) - 0.8, function()
		TweenService:Create(black, TweenInfo.new(0.75), { BackgroundTransparency = 0 }):Play()
		CineSound.Loop("Rain", 0.5, 1.5)
	end)
	after("Drift", (M.Drift and M.Drift.T or 3) - 0.04, releaseLight) -- the screen is black by now
end

CutsceneSets.Add("Flood", function(c: any)
	local ok, err = pcall(build, c)
	if not ok then
		warn("[CineOpening]", err)
	end
end)

return {}
