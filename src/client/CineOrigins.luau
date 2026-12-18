--!strict
-- The bosses' origin scenes (a/boss-origins, the boss 2026-12-14: "cut some bosses cutscene in half and replacing with
-- a scene of how they were made/mutated", "a literal cinematic scene"). Each is a short silent film, the first half of
-- that boss's intro (Cutscenes.luau origin()): built on a stage high above the anchor, shown not explained, no
-- captions, real sounds on the film's bus (CineSound), the game's own Blender models and actors, cheap effects.
-- The glowing blue-green Hollow water is the thread through all of them (story.md "What happened").
-- Looks only, client only; each builder times its action to the shot marks (c.marks).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Sets = require(script.Parent:WaitForChild("CutsceneSets")) :: any
local CineSound = require(script.Parent:WaitForChild("CineSound")) :: any
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin")) :: any

local K = Sets.Kit
local V = Vector3.new
local C3 = Color3.fromRGB
local HOLLOW = C3(70, 255, 205)
local NIGHT = C3(165, 195, 255)

-- Stage helpers --------------------------------------------------------------------------------------------------------

local function W(c: any, x: number, y: number, z: number): Vector3
	return c.stage * V(x, y, z)
end
local function at(c: any, x: number, y: number, z: number, ry: number?): CFrame
	return c.stage * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(ry or 0), 0)
end
-- a part in stage space; rot = degrees (x, y, z)
local function P(c: any, size: Vector3, x: number, y: number, z: number, color: Color3, mat: Enum.Material?, rot: Vector3?, shape: Enum.PartType?): Part
	local cf = c.stage * CFrame.new(x, y, z)
	if rot then
		cf *= CFrame.fromOrientation(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
	end
	return K.part(c, size, cf, color, mat, shape)
end
local function glow(p: Instance, color: Color3, range: number, bright: number): PointLight
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, bright, false
	l.Parent = p
	return l
end
-- glowing Hollow water: a part of it, or a flat pool (disc) on a surface
local function hollow(c: any, size: Vector3, x: number, y: number, z: number, rot: Vector3?, shape: Enum.PartType?): Part
	local p = P(c, size, x, y, z, HOLLOW, Enum.Material.Neon, rot, shape)
	p.Transparency = 0.35
	p.CastShadow = false
	return p
end
local function disc(c: any, dia: number, x: number, y: number, z: number): Part
	return hollow(c, V(0.3, dia, dia), x, y, z, V(0, 0, 90), Enum.PartType.Cylinder)
end
-- a wide water plane: the horizon of an outdoor scene
local function sea(c: any, y: number, color: Color3): Part
	local p = P(c, V(1200, 1, 1200), 0, y - 0.5, 0, color, Enum.Material.Glass)
	p.Transparency = 0.05
	p.CastShadow = false
	p.CanQuery = false
	return p
end
-- a closed room (floor, ceiling, 4 walls) round (cx, cz): inside it only our lights count
local function room(c: any, w: number, h: number, d: number, cx: number, cz: number, color: Color3, mat: Enum.Material?)
	P(c, V(w, 1, d), cx, -0.5, cz, color, mat)
	P(c, V(w, 1, d), cx, h + 0.5, cz, color, mat)
	P(c, V(1, h, d), cx - w / 2 - 0.5, h / 2, cz, color, mat)
	P(c, V(1, h, d), cx + w / 2 + 0.5, h / 2, cz, color, mat)
	P(c, V(w, h, 1), cx, h / 2, cz - d / 2 - 0.5, color, mat)
	P(c, V(w, h, 1), cx, h / 2, cz + d / 2 + 0.5, color, mat)
end
local function weld(a: BasePart, b: BasePart)
	b.Anchored = false
	b.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end
local function specks(p: Instance, color: Color3, rate: number, speed: number?, up: boolean?): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.3, 0)
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Lifetime = NumberRange.new(1.2, 2.6)
	e.Rate = rate
	e.Speed = NumberRange.new((speed or 1) * 0.5, speed or 1)
	e.SpreadAngle = if up then Vector2.new(20, 20) else Vector2.new(180, 180)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = p
	return e
end
local function bubbles(p: Instance, rate: number): ParticleEmitter
	local e = specks(p, C3(225, 250, 255), rate, 5, true)
	e.LightEmission = 0.3
	return e
end

-- Light and colour of the shot (a ColorCorrection that lives with the set)
local function mood(c: any, tint: Color3, bright: number?, sat: number?, contrast: number?): ColorCorrectionEffect
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "OriginMood"
	cc.TintColor, cc.Brightness, cc.Saturation, cc.Contrast = tint, bright or 0, sat or 0, contrast or 0.08
	cc.Parent = Lighting
	c.folder.Destroying:Once(function()
		cc:Destroy()
	end)
	return cc
end
local function shift(c: any, t: number, cc: ColorCorrectionEffect, secs: number, tint: Color3, bright: number?, sat: number?)
	K.after(c, t, function()
		K.tween(cc, secs, { TintColor = tint, Brightness = bright or 0, Saturation = sat or 0 })
	end)
end
-- a bright Hollow pulse, back to the shot's light
local function flash(c: any, t: number, cc: ColorCorrectionEffect, color: Color3?)
	K.after(c, t, function()
		local tint, b = cc.TintColor, cc.Brightness
		cc.TintColor, cc.Brightness = color or HOLLOW, b + 0.45
		K.tween(cc, 0.45, { TintColor = tint, Brightness = b })
	end)
end

-- Sound
local function snd(c: any, t: number, name: string, vol: number?, pitch: number?)
	K.after(c, t, function()
		CineSound.Play(name, vol, pitch)
	end)
end
local function loop(c: any, t: number, name: string, level: number, fade: number?)
	K.after(c, t, function()
		CineSound.Loop(name, level, fade)
	end)
end
local function under(c: any, t: number, on: boolean)
	K.after(c, t, function()
		CineSound.Under(on, 0.3)
		CineSound.Loop("Under", if on then 1 else 0, 0.3)
	end)
end
local function begin(c: any)
	K.cinema(c)
	CineSound.Begin()
	CineSound.Music(0.5, 0.8)
	c.folder.Destroying:Once(function()
		CineSound.End(0.5)
		CineSound.Music(1, 1)
	end)
end

-- Blender models (ReplicatedStorage.BlenderModels): an invisible anchored body carries the skinned model; move the
-- body, play its clips, grow it.
type H = { body: Part, skin: any, len: number }
local function clip(h: H?, name: string, speed: number?)
	if not h then
		return
	end
	pcall(BlenderSkin.Play, h.skin, name, true)
	local tr = h.skin.clips and h.skin.clips[name]
	if tr and speed then
		tr:AdjustSpeed(speed)
	end
end
local function blend(c: any, name: string, cf: CFrame, length: number, clipName: string?): H?
	local f = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = f and f:FindFirstChild(name)
	if not (t and t:IsA("Model")) then
		return nil
	end
	local _, size = t:GetBoundingBox()
	local big = math.max(size.X, size.Y, size.Z)
	if big <= 0 then
		return nil
	end
	local body = Instance.new("Part")
	body.Name = name .. "Body"
	body.Size = V(1, 1, 1)
	body.Transparency = 1
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch = true, false, false, false
	body.CFrame = cf
	body.Parent = c.folder
	local ok, skin = pcall(BlenderSkin.Attach, name, body, cf, cf, size * (length / big), nil)
	if not ok or not skin then
		body:Destroy()
		return nil
	end
	local h: H = { body = body, skin = skin, len = length }
	if clipName then
		clip(h, clipName)
	end
	return h
end
local function glide(c: any, t: number, h: H?, cf: CFrame, secs: number, style: Enum.EasingStyle?)
	K.after(c, t, function()
		if h and h.body.Parent then
			K.tween(h.body, secs, { CFrame = cf }, style)
		end
	end)
end
local function grow(c: any, t: number, h: H?, toLen: number, secs: number)
	K.after(c, t, function()
		if not h then
			return
		end
		local m = h.skin.model :: Model
		local s0 = m:GetScale()
		local s1 = s0 * toLen / h.len
		h.len = toLen
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not K.alive(c) or not m.Parent then
				conn:Disconnect()
				return
			end
			local k = math.min((os.clock() - t0) / secs, 1)
			-- grows in throbs, not smoothly: a body changing
			local e = k - math.sin(k * math.pi * 6) / (math.pi * 6) * 0.8
			pcall(m.ScaleTo, m, s0 + (s1 - s0) * math.clamp(e, 0, 1))
			if k >= 1 then
				conn:Disconnect()
			end
		end)
	end)
end
local function drop(h: H?)
	if h then
		h.skin.model:Destroy()
		h.body:Destroy()
	end
end
local function shown(m: Instance?, on: boolean)
	if not m then
		return
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = if on then 0 else 1
		end
	end
end
-- a light that pulses (sin) between lo and hi brightness, faster and faster
local function throb(c: any, l: PointLight, lo: number, hi: number, speed: number)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not K.alive(c) or not l.Parent then
			conn:Disconnect()
			return
		end
		local t = os.clock() - t0
		l.Brightness = lo + (hi - lo) * (0.5 + 0.5 * math.sin(t * speed * (1 + t * 0.6)))
	end)
end

-- Big Sal (story.md "Seashell Apartments") --------------------------------------------------------------------------
-- 1 dusk on the roof: Sal leans on the parapet over the glowing canal (the jugs on the roof are empty)
-- 2 low: he hauls up a bucket of the glowing water, its light on the wall
-- 3 his eyes: the glowing water in the bucket comes up to drink; a pulse, the heartbeat starts
-- 4 night falls on him: he doubles over, barnacles push out of his arms, the glow throbs in him
-- 5 a flash: Big Sal stands where he stood, the tank glowing on his back, the keys rattling
Sets.Add("OriginSal", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(255, 214, 180), -0.02, 0.05)
	-- the roof, the parapet, the wall down to the canal, the canal
	P(c, V(40, 1, 30), 0, -0.5, -2, C3(150, 144, 132), Enum.Material.Concrete)
	P(c, V(40, 3, 1), 0, 1.5, -15.5, C3(176, 160, 140), Enum.Material.Brick)
	P(c, V(1, 3, 30), -20, 1.5, -2, C3(176, 160, 140), Enum.Material.Brick)
	P(c, V(1, 3, 30), 20, 1.5, -2, C3(176, 160, 140), Enum.Material.Brick)
	P(c, V(40, 14, 1), 0, -7.5, -15.5, C3(196, 120, 90), Enum.Material.Brick)
	sea(c, -14, C3(40, 86, 78))
	for i, s in { V(-6, -13.6, -24), V(5, -13.6, -30), V(-2, -13.6, -38), V(12, -13.6, -22), V(-14, -13.6, -32) } do
		local d = disc(c, 6 + i * 2, s.X, s.Y, s.Z)
		glow(d, HOLLOW, 14, 1.4)
		specks(d, HOLLOW, 3)
	end
	P(c, V(8, 8, 8), 12, 4, 8, C3(170, 175, 180), Enum.Material.Metal, V(0, 0, 90), Enum.PartType.Cylinder) -- the old tank
	for i = 0, 3 do
		P(c, V(3, 3, 3), -10 + (i % 2) * 3.2, 1.5 + math.floor(i / 2) * 3, 6, C3(150, 110, 70), Enum.Material.WoodPlanks, V(0, i * 7, 0))
	end
	for i = 1, 3 do -- empty water jugs
		local j = P(c, V(1.8, 1.1, 1.1), -6 + i * 1.4, 0.55, -10.5 + i * 0.5, C3(150, 200, 255), Enum.Material.Glass, V(0, i * 37, 0), Enum.PartType.Cylinder)
		j.Transparency = 0.45
	end
	local sal = K.realActor(c, "Sal", W(c, 0, 0, -13.8), W(c, 0, 0, -40), "Lean")
	-- the bucket of canal water and its rope
	local bucket = P(c, V(1.6, 1.4, 1.4), 0, -12, -16.6, C3(120, 125, 130), Enum.Material.Metal, V(0, 0, 90), Enum.PartType.Cylinder)
	local water = disc(c, 1.2, 0, -11.35, -16.6)
	weld(bucket, water)
	local wl = glow(water, HOLLOW, 9, 1.5)
	local rope = P(c, V(0.12, 0.12, 1), 0, 0, -16, C3(200, 180, 140), Enum.Material.Fabric)
	local hauling = true
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not K.alive(c) then
			conn:Disconnect()
			return
		end
		if hauling then
			local a, b = bucket.Position + c.stage.UpVector * 0.8, W(c, 0, 4.8, -14.6)
			rope.Size = V(0.12, 0.12, math.max((b - a).Magnitude, 0.1))
			rope.CFrame = CFrame.lookAt((a + b) / 2, b)
		end
	end)
	loop(c, 0, "Lap", 0.8)
	loop(c, 0, "Drips", 0.6)
	-- 2: he hauls it up and over the parapet
	K.after(c, m[2], function()
		if sal then
			K.play(sal, "Grab", true, 0.9)
		end
		snd(c, m[2] + 0.1, "Creak", 0.8)
	end)
	K.after(c, m[2] - 0.6, function()
		bucket.CFrame = at(c, 0, -6, -16.6) * CFrame.Angles(0, 0, math.rad(90))
		K.tween(bucket, 1.6, { CFrame = at(c, 0, 4, -16.4) * CFrame.Angles(0, 0, math.rad(90)) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end)
	-- 3: in his hands, up to his face: first person (his body out of the way)
	K.after(c, m[3], function()
		hauling = false
		rope:Destroy()
		shown(sal, false)
		bucket.CFrame = at(c, 0, 4.1, -13.7) * CFrame.Angles(0, 0, math.rad(90))
		K.tween(wl, 1.2, { Brightness = 4, Range = 12 })
		K.tween(bucket, 1.1, { CFrame = at(c, 0, 4.5, -13.4) * CFrame.Angles(math.rad(-28), 0, math.rad(90)) })
	end)
	snd(c, m[3] + 0.5, "Bubbles", 0.8)
	flash(c, m[3] + 1.15, cc)
	snd(c, m[3] + 1.15, "Gasp", 0.8, 0.85)
	loop(c, m[3] + 1.15, "Heart", 0.8)
	-- 4: night falls; barnacles push out of him; the glow throbs inside
	K.after(c, m[4], function()
		bucket.CFrame = at(c, 1.6, 0.6, -12.2) * CFrame.Angles(math.rad(80), 0, math.rad(90))
		if not sal then
			return
		end
		shown(sal, true)
		K.play(sal, "Flinch", true, 0.7)
		local torso = sal:FindFirstChild("UpperTorso")
		if torso then
			throb(c, glow(torso, HOLLOW, 9, 1), 0.3, 3, 9)
		end
		local limbs = {}
		for _, n in { "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm", "UpperTorso", "RightHand", "LeftHand" } do
			local p = sal:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				table.insert(limbs, p)
			end
		end
		if #limbs == 0 then
			return
		end
		local rng = Random.new(7)
		for i = 1, 22 do
			K.after(c, m[4] + 0.08 + i * 0.055, function()
				local limb = limbs[rng:NextInteger(1, #limbs)]
				local s = limb.Size
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local cf = limb.CFrame * CFrame.new(side * s.X * 0.5, rng:NextNumber(-0.45, 0.45) * s.Y, rng:NextNumber(-0.45, 0.45) * s.Z)
				local r = rng:NextNumber(0.3, 0.55)
				local b = K.part(c, V(r, r, r), cf, if i % 3 == 0 then C3(230, 225, 205) else C3(150, 160, 150), Enum.Material.Slate, Enum.PartType.Ball)
				b.CastShadow = false
				weld(limb, b)
				snd(c, 0, "Claws", 0.25, 0.6 + rng:NextNumber() * 0.3)
			end)
		end
	end)
	loop(c, m[4], "BreathPanic", 0.8)
	shift(c, m[4], cc, 1.3, NIGHT, -0.08, -0.05)
	flash(c, m[5] - 0.05, cc)
	-- 5: Big Sal stands where Sal stood
	K.after(c, m[5], function()
		CineSound.Loop("BreathPanic", 0, 0.2)
		CineSound.Loop("Heart", 0, 0.4)
		if sal then
			sal:Destroy()
		end
		local big = blend(c, "BigSal", at(c, 0, 6, -13.5, 180), 12, "Roar")
		if big then
			glow(big.body, HOLLOW, 18, 2.5)
		end
	end)
	snd(c, m[5] + 0.05, "Glow", 0.9)
	for i = 0, 3 do
		snd(c, m[5] + 0.15 + i * 0.22, "Claws", 0.5, 2 + i * 0.1) -- the keys
	end
	snd(c, m[5] + 0.4, "Growl", 0.5, 0.9)
end)

-- Iggy Rex (story.md "Day 100 boss") ---------------------------------------------------------------------------------
-- 1 March 14: Rex walks down the dark drain pipe with his flashlight, iguanas on the ledge, crabs on the floor
-- 2 close: he grabs the valve wheel and turns it; the pipe rumbles
-- 3 behind him a wall of glowing water comes down the pipe; he turns; the animals run
-- 4 under the glowing water: Rex, an iguana and a crab float together, closer, the glow throbbing faster
-- 5 a moonlit night: the lizard-man climbs the water tower
Sets.Add("OriginIggy", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(200, 215, 230), -0.12, -0.1)
	local grey = C3(118, 118, 112)
	for i = 0, 11 do -- the pipe: 12 concrete staves round (0, 7) along z
		local a = math.rad(i * 30)
		P(c, V(3.9, 0.8, 54), 7 * math.sin(a), 7 - 7 * math.cos(a), -15, grey, Enum.Material.Concrete, V(0, 0, i * 30))
	end
	P(c, V(16, 16, 1), 0, 7, -42.5, C3(90, 92, 95), Enum.Material.Metal) -- the bulkhead
	local wheel = P(c, V(0.5, 4, 4), 0, 4.2, -41.6, C3(200, 40, 35), Enum.Material.Metal, V(0, 90, 0), Enum.PartType.Cylinder)
	for k = 0, 1 do
		local sp = P(c, V(0.3, 3.8, 0.3), 0, 4.2, -41.3, C3(170, 170, 170), Enum.Material.Metal, V(0, 0, k * 90))
		weld(wheel, sp)
	end
	local trickle = hollow(c, V(1.4, 0.1, 50), 0, 0.45, -15)
	glow(trickle, HOLLOW, 8, 0.6)
	P(c, V(1.2, 1.2, 30), -5.2, 1.4, -28, C3(90, 90, 85), Enum.Material.Metal, V(0, 90, 0), Enum.PartType.Cylinder) -- a side pipe
	local ig1 = blend(c, "Iguana", at(c, -5.2, 2.4, -30, 180), 2.6, "Idle")
	local ig2 = blend(c, "Iguana", at(c, -5.2, 2.4, -35, 160), 2.2, "Idle")
	local cr1 = blend(c, "Snapper", at(c, 3.4, 0.9, -33, 200), 1.4, "Idle")
	local cr2 = blend(c, "Snapper", at(c, 2.6, 0.9, -27, 150), 1.2, "Idle")
	local rex = K.realActor(c, "Rex", W(c, 0, 0.4, -20), W(c, 0, 0.4, -60), "Walk")
	local head = rex and rex:FindFirstChild("Head")
	if head then
		local torch = Instance.new("SpotLight")
		torch.Face, torch.Range, torch.Angle, torch.Brightness = Enum.NormalId.Front, 32, 45, 3
		torch.Color = C3(255, 236, 200)
		torch.Shadows = true
		torch.Parent = head
	end
	K.move(c, rex, 0, 0.4, -39, 1.9, "Walk")
	loop(c, 0, "Drips", 0.8)
	loop(c, 0, "BreathCalm", 0.7)
	for i = 0, 3 do
		K.after(c, i * 0.45, function()
			CineSound.Step("Water", 0.8)
		end)
	end
	-- 2: the valve
	K.after(c, m[2], function()
		if rex then
			K.play(rex, "Grab", true, 1)
		end
		K.tween(wheel, 1.3, { CFrame = wheel.CFrame * CFrame.Angles(math.rad(170), 0, 0) })
	end)
	snd(c, m[2] + 0.2, "Metal", 0.7)
	snd(c, m[2] + 0.7, "Creak", 0.8, 0.6)
	snd(c, m[2] + 1.0, "Rumble", 0.7)
	K.after(c, m[2] + 1.0, function()
		local dust = P(c, V(10, 0.2, 20), 0, 13.6, -32, grey, Enum.Material.Concrete)
		dust.Transparency = 1
		local e = specks(dust, C3(200, 195, 180), 30, 2, false)
		e.LightEmission = 0
		e.Acceleration = c.stage.UpVector * -12
	end)
	-- 3: the glowing water comes down the pipe
	K.after(c, m[3], function()
		if rex then
			K.face(c, rex, 0, 10)
			K.play(rex, "Flinch", true, 1)
		end
		local wall = hollow(c, V(13, 13, 5), 0, 7, 14)
		wall.Transparency = 0.15
		glow(wall, HOLLOW, 30, 3)
		bubbles(wall, 25)
		K.tween(wall, 1.55, { CFrame = at(c, 0, 7, -37) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(1.6, function()
			wall:Destroy()
		end)
		glide(c, m[3], ig1, at(c, -5.2, 2.4, -40, 180), 1.2)
		glide(c, m[3], ig2, at(c, -4, 0.8, -40, 170), 1.0)
		glide(c, m[3], cr1, at(c, 4, 0.9, -40.5, 180), 1.1)
		clip(ig1, "Walk", 1.8)
		clip(ig2, "Walk", 1.8)
		clip(cr1, "Walk", 1.8)
	end)
	loop(c, m[3], "Surf", 1, 0.4)
	loop(c, m[3], "BreathPanic", 0.8)
	loop(c, m[3], "BreathCalm", 0, 0.2)
	snd(c, m[3] + 1.45, "Crash", 1)
	-- 4: under the glowing water, the three float together
	K.after(c, m[4], function()
		CineSound.Loop("Surf", 0, 0.2)
		CineSound.Loop("BreathPanic", 0, 0.2)
		cc.TintColor, cc.Brightness, cc.Saturation = C3(120, 255, 215), 0, 0.1
		local core = P(c, V(0.5, 0.5, 0.5), 0, 4.6, -35, HOLLOW, Enum.Material.Neon, nil, Enum.PartType.Ball)
		core.Transparency = 1
		throb(c, glow(core, HOLLOW, 18, 1), 0.5, 6, 7)
		specks(core, HOLLOW, 25, 1.5, false)
		bubbles(core, 8)
		if rex then
			K.play(rex, "Idle", true, 0.4)
			local root = rex:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local t0 = os.clock()
				local base = at(c, 0, 4.2, -35)
				local conn
				conn = RunService.RenderStepped:Connect(function()
					if not K.alive(c) or not root.Parent then
						conn:Disconnect()
						return
					end
					local t = os.clock() - t0
					rex:PivotTo(base * CFrame.Angles(0.35 + t * 0.15, t * 0.5, 0.2))
				end)
			end
		end
		if ig1 then
			ig1.body.CFrame = at(c, -2.6, 5.4, -34.4, 120)
			glide(c, m[4], ig1, at(c, -1.2, 5, -34.8, 200), 1.4)
		end
		if cr1 then
			cr1.body.CFrame = at(c, 2.6, 3.4, -35.6, 30)
			glide(c, m[4], cr1, at(c, 1.1, 3.9, -35.2, 300), 1.4)
		end
	end)
	under(c, m[4], true)
	loop(c, m[4], "Heart", 0.9)
	flash(c, m[5] - 0.08, cc, C3(230, 255, 245))
	-- 5: night; the lizard-man climbs the water tower
	K.after(c, m[5], function()
		CineSound.Loop("Heart", 0, 0.3)
		cc.TintColor, cc.Brightness, cc.Saturation = NIGHT, -0.05, -0.05
		for _, d in { V(-6, 0, -6), V(6, 0, -6), V(-6, 0, 6), V(6, 0, 6) } do
			P(c, V(1.5, 34, 1.5), 200 + d.X, 17, d.Z, C3(150, 160, 170), Enum.Material.Metal)
		end
		P(c, V(16, 20, 20), 200, 40, 0, C3(220, 225, 230), Enum.Material.Metal, V(0, 0, 90), Enum.PartType.Cylinder)
		local moon = P(c, V(18, 18, 18), 270, 95, -160, C3(235, 240, 255), Enum.Material.Neon, nil, Enum.PartType.Ball)
		moon.CastShadow = false
		local iggy = blend(c, "IggyRex", at(c, 200, 8, 9.5), 16, "Walk")
		glide(c, m[5], iggy, at(c, 200, 22, 9.5), 1.3)
		K.after(c, m[5] + 1.0, function()
			clip(iggy, "Roar")
		end)
	end)
	under(c, m[5], false)
	loop(c, m[5], "Lap", 0.7)
	snd(c, m[5] + 1.0, "Growl", 0.7)
end)

-- Big Yellow (story.md "Big Yellow") ---------------------------------------------------------------------------------
-- 1 crab level: the surge brings hundreds of little crabs ashore; one stops at a glowing puddle and drinks
-- 2 it has outgrown its soda can: the can tumbles off
-- 3 bigger: a bucket for a shell, kicked off
-- 4 bigger still: a car door slides off its back
-- 5 night in the bus yard: Bus 7 lurches up on crab legs, its headlights come on, it honks
Sets.Add("OriginBigYellow", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(255, 215, 175), 0, 0.05)
	P(c, V(200, 1, 80), 10, -0.5, -10, C3(222, 200, 150), Enum.Material.Sand)
	sea(c, -0.6, C3(60, 150, 160))
	local foam = P(c, V(40, 0.25, 10), 0, 0.05, -20, C3(200, 235, 240), Enum.Material.Glass)
	foam.Transparency = 0.35
	K.tween(foam, 1.4, { CFrame = at(c, 0, 0.05, -9) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local rng = Random.new(3)
	for i = 1, 16 do -- the little crabs of the surge
		local x, z = rng:NextNumber(-7, 7), rng:NextNumber(-16, -9)
		local b = P(c, V(0.5, 0.25, 0.4), x, 0.13, z, C3(230, 90, 50), Enum.Material.SmoothPlastic)
		for s = -1, 1, 2 do
			local claw = P(c, V(0.18, 0.18, 0.18), x + s * 0.3, 0.15, z - 0.2, C3(240, 110, 60), Enum.Material.SmoothPlastic, nil, Enum.PartType.Ball)
			weld(b, claw)
		end
		K.tween(b, rng:NextNumber(1.3, 2), { CFrame = at(c, x + rng:NextNumber(-3, 3), 0.13, z + rng:NextNumber(9, 14), rng:NextNumber(-40, 40)) })
	end
	local puddle = disc(c, 1.6, 0, 0.04, -1.4)
	local pl = glow(puddle, HOLLOW, 6, 1)
	local hero = blend(c, "Snapper", at(c, 0, 0.3, -4, 180), 0.9, "Walk")
	glide(c, 0, hero, at(c, 0, 0.3, -2.3, 180), 0.9)
	K.after(c, 0.95, function()
		clip(hero, "Attack", 0.6)
		K.tween(pl, 0.4, { Brightness = 4 })
	end)
	loop(c, 0, "Surf", 0.6)
	for i = 0, 5 do
		snd(c, i * 0.25, "Claws", 0.35, 0.9 + i * 0.05)
	end
	flash(c, 1.3, cc)
	-- 2: the soda can
	local can = P(c, V(1.3, 0.8, 0.8), -20, 0.4, -3, C3(200, 30, 40), Enum.Material.Metal, V(0, 90, 0), Enum.PartType.Cylinder)
	local c2 = blend(c, "Snapper", at(c, -20, 0.45, -2.9, 180), 1.5, "Idle")
	K.after(c, m[2] + 0.55, function()
		K.tween(can, 0.6, { CFrame = at(c, -21.8, 0.4, -4) * CFrame.Angles(math.rad(120), math.rad(60), 0) })
		clip(c2, "Roar")
	end)
	snd(c, m[2] + 0.55, "Metal", 0.5, 2.2)
	-- 3: the bucket
	local bucket = P(c, V(2.8, 2.4, 2.4), -40, 1.2, -3.2, C3(250, 205, 40), Enum.Material.Plastic, V(0, 90, 0), Enum.PartType.Cylinder)
	local c3 = blend(c, "Snapper", at(c, -40, 1, -2.8, 180), 3.2, "Idle")
	K.after(c, m[3] + 0.5, function()
		K.tween(bucket, 0.7, { CFrame = at(c, -43, 1.2, -5) * CFrame.Angles(math.rad(70), math.rad(40), math.rad(90)) })
		clip(c3, "Attack")
	end)
	snd(c, m[3] + 0.5, "Thunk", 0.6, 1.4)
	-- 4: the car door
	local door = P(c, V(5, 3.6, 0.35), 20, 3.4, -3.4, C3(60, 110, 200), Enum.Material.Metal, V(-62, 0, 0))
	local c4 = blend(c, "Snapper", at(c, 20, 1.7, -3, 180), 6, "Idle")
	K.after(c, m[4] + 0.45, function()
		K.tween(door, 0.6, { CFrame = at(c, 23.5, 0.3, -3) * CFrame.Angles(math.rad(-90), 0, math.rad(20)) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		clip(c4, "Roar")
	end)
	snd(c, m[4] + 0.95, "Metal", 0.8, 1.1)
	flash(c, m[4] + 1.0, cc)
	-- 5: the bus yard at night
	K.after(c, m[5], function()
		CineSound.Loop("Surf", 0, 0.3)
		cc.TintColor, cc.Brightness, cc.Saturation = NIGHT, -0.06, -0.05
		P(c, V(80, 1.2, 60), 60, -0.4, -15, C3(70, 70, 76), Enum.Material.Asphalt)
		P(c, V(8, 9, 24), 76, 4.6, -16, C3(200, 160, 40), Enum.Material.Metal) -- the next bus in the row, asleep
		local bus = blend(c, "BigYellow", at(c, 60, 2.2, -15) * CFrame.Angles(math.rad(-6), 0, math.rad(4)), 26, "Idle")
		glide(c, m[5] + 0.15, bus, at(c, 60, 3.6, -15), 0.5, Enum.EasingStyle.Back)
		K.after(c, m[5] + 0.65, function()
			if not bus then
				return
			end
			for s = -1, 1, 2 do
				local hp = Instance.new("Attachment")
				hp.CFrame = CFrame.new(s * 2.6, -1, -13.2)
				hp.Parent = bus.body
				local sl = Instance.new("SpotLight")
				sl.Face, sl.Range, sl.Angle, sl.Brightness, sl.Color = Enum.NormalId.Front, 40, 40, 4, C3(255, 245, 200)
				sl.Parent = hp
				glow(hp, C3(255, 245, 200), 6, 2)
			end
			clip(bus, "Walk", 0.6)
		end)
	end)
	snd(c, m[5] + 0.2, "Metal", 0.6, 0.6)
	snd(c, m[5] + 0.85, "BusHorn", 0.9)
end)

-- Old Toot (story.md "Old Toot") -------------------------------------------------------------------------------------
-- 1 a sunny morning: Tootsie, the red tug, pushes Deepwell's barge 7 out of the harbor, TOOT
-- 2 the flood: the sky goes dark, a wall of water, the tug rolls over and goes down
-- 3 on the glowing bottom: the tug lies still in the dark... its bow lights up and moves: a face
Sets.Add("OriginToot", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(255, 245, 225), 0.02, 0.1)
	sea(c, 0, C3(60, 150, 165))
	P(c, V(8, 1.5, 60), -34, 0.6, -10, C3(140, 100, 65), Enum.Material.WoodPlanks)
	local tug = blend(c, "OldToot", at(c, 0, 2.5, -8), 14, "Idle")
	local barge = P(c, V(10, 3, 18), 0, 1.2, -24, C3(110, 115, 120), Enum.Material.Metal)
	glide(c, 0, tug, at(c, 0, 2.5, -14), 1.6)
	K.tween(barge, 1.6, { CFrame = at(c, 0, 1.2, -30) })
	loop(c, 0, "Engine", 0.7)
	loop(c, 0, "Gulls", 0.5)
	snd(c, 0.3, "TugHorn", 1)
	-- 2: the flood
	K.after(c, m[2], function()
		CineSound.Loop("Gulls", 0, 0.2)
		CineSound.Loop("Engine", 0, 0.4)
		cc.TintColor, cc.Brightness, cc.Saturation = C3(150, 165, 195), -0.12, -0.2
		barge:Destroy()
		local wave = P(c, V(90, 14, 10), 0, 3, -60, C3(70, 130, 140), Enum.Material.Glass)
		wave.Transparency = 0.15
		K.tween(wave, 0.9, { CFrame = at(c, 0, 5, -12) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.95, function()
			K.tween(wave, 0.6, { CFrame = at(c, 0, -10, 6) })
		end)
		if tug then
			bubbles(tug.body, 20)
		end
		glide(c, m[2] + 0.5, tug, at(c, 0, -11, -16) * CFrame.Angles(math.rad(-10), 0, math.rad(40)), 1.1, Enum.EasingStyle.Quad)
	end)
	loop(c, m[2], "Rain", 0.8)
	loop(c, m[2], "Surf", 0.9)
	snd(c, m[2] + 0.6, "Crash", 1)
	snd(c, m[2] + 0.8, "Metal", 0.8, 0.6)
	-- 3: the glowing bottom; the tug wakes with a face
	K.after(c, m[3], function()
		CineSound.Loop("Rain", 0, 0.2)
		CineSound.Loop("Surf", 0, 0.2)
		cc.TintColor, cc.Brightness, cc.Saturation = C3(110, 215, 200), -0.18, -0.1
		P(c, V(120, 1, 120), 0, -24.5, -14, C3(60, 72, 62), Enum.Material.Sand)
		for i, s in { V(-6, -23.9, -18), V(7, -23.9, -10), V(-2, -23.9, -24), V(10, -23.9, -22) } do
			local d = disc(c, 4 + i, s.X, s.Y, s.Z)
			glow(d, HOLLOW, 12, 1.2)
			specks(d, HOLLOW, 4)
		end
		if tug then
			tug.body.CFrame = at(c, 0, -20.5, -14) * CFrame.Angles(0, 0, math.rad(14))
		end
		local bow = P(c, V(0.5, 0.5, 0.5), 0, -20, -22, HOLLOW, Enum.Material.Neon, nil, Enum.PartType.Ball)
		bow.Transparency = 1
		local l = glow(bow, HOLLOW, 14, 0)
		K.after(c, m[3] + 0.6, function()
			throb(c, l, 1, 5, 6)
			clip(tug, "WakeRing")
		end)
	end)
	under(c, m[3], true)
	flash(c, m[3] + 0.6, cc)
	snd(c, m[3] + 0.6, "Glow", 0.8)
	snd(c, m[3] + 0.75, "TugHorn", 0.8, 0.55)
	snd(c, m[3] + 0.8, "Bubbles", 0.8)
end)

-- a sign with words on its front (-Z face): part of the set, not a caption
local function words(p: BasePart, text: string, color: Color3): TextLabel
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.LightInfluence = 0
	g.Brightness = 2
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 30
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = g
	return t
end
-- a creature swims round an ellipse (rx, rz) round (x, y, z) in stage space, facing the way it goes
local function circle(c: any, h: H?, x: number, y: number, z: number, rx: number, rz: number, speed: number)
	if not h then
		return
	end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not K.alive(c) or not h.body.Parent then
			conn:Disconnect()
			return
		end
		local a = (os.clock() - t0) * speed
		local p = W(c, x + math.cos(a) * rx, y, z + math.sin(a) * rz)
		local q = W(c, x + math.cos(a + 0.1) * rx, y, z + math.sin(a + 0.1) * rz)
		h.body.CFrame = CFrame.lookAt(p, q)
	end)
end

-- Fin (story.md "Fin") -----------------------------------------------------------------------------------------------
-- 1 flood day: the surge rushes up Palm Street, a young shark rides it toward the backyard fence
-- 2 he goes over the fence and lands in the pool with a splash
-- 3 the water has gone down: a hot day, the shark alone, circling the pool
-- 4 night: the pool water glows; he grows big and bright, and shows off
Sets.Add("OriginFin", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(200, 210, 225), -0.08, -0.1)
	local grass, white = C3(90, 160, 70), C3(245, 245, 240)
	P(c, V(34, 1, 60), -23, -0.5, 10, grass, Enum.Material.Grass)
	P(c, V(34, 1, 60), 23, -0.5, 10, grass, Enum.Material.Grass)
	P(c, V(12, 1, 2), 0, -0.5, -5, grass, Enum.Material.Grass)
	P(c, V(12, 1, 24), 0, -0.5, 28, grass, Enum.Material.Grass)
	P(c, V(80, 1, 40), 0, -0.7, -26, C3(80, 80, 85), Enum.Material.Asphalt)
	P(c, V(12, 0.5, 20), 0, -4.25, 6, C3(150, 210, 230), Enum.Material.SmoothPlastic)
	for s = -1, 1, 2 do
		P(c, V(0.5, 4, 20), s * 6.25, -2, 6, C3(150, 210, 230), Enum.Material.SmoothPlastic)
		P(c, V(12.5, 4, 0.5), 0, -2, 6 + s * 10.25, C3(150, 210, 230), Enum.Material.SmoothPlastic)
		P(c, V(1, 0.3, 22), s * 6.5, 0.05, 6, white, Enum.Material.Concrete)
	end
	local pool = P(c, V(12, 3.4, 20), 0, -2.2, 6, C3(70, 170, 220), Enum.Material.Glass)
	pool.Transparency = 0.35
	pool.CastShadow = false
	for x = -20, 20, 1.25 do
		P(c, V(0.6, 4, 0.3), x, 2, -6, white, Enum.Material.Wood)
	end
	P(c, V(41, 0.4, 0.4), 0, 3, -6.2, white, Enum.Material.Wood)
	P(c, V(1.6, 7, 1.6), 9, 3.5, 2, white, Enum.Material.Wood) -- the lifeguard chair
	local street = P(c, V(80, 4, 40), 0, -2.4, -26, C3(90, 130, 120), Enum.Material.Glass)
	street.Transparency = 0.15
	street.CastShadow = false
	K.tween(street, 1.4, { CFrame = at(c, 0, 1.4, -26) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	bubbles(street, 30)
	local fin = blend(c, "Fin", at(c, -14, 2.4, -40, 180), 4.5, "Walk")
	glide(c, 0, fin, at(c, -3, 2.6, -11, 170), 1.6)
	loop(c, 0, "Surf", 0.9)
	loop(c, 0, "Rain", 0.5)
	-- 2: over the fence, into the pool
	K.after(c, m[2] + 0.15, function()
		if fin then
			K.arc(c, fin.body, W(c, -3, 2.6, -11), W(c, 0, -1.2, 6), 5, 1.0, 0.6)
		end
	end)
	snd(c, m[2] + 1.15, "Splash", 1)
	K.after(c, m[2] + 1.15, function()
		K.splashAt(c, W(c, 0, -0.4, 6), 3)
		clip(fin, "Walk", 0.7)
		circle(c, fin, 0, -1.4, 6, 3.4, 7, 1.1)
	end)
	-- 3: days later, a hot day, the street dry
	K.after(c, m[3], function()
		CineSound.Loop("Surf", 0, 0.3)
		CineSound.Loop("Rain", 0, 0.3)
		street:Destroy()
		cc.TintColor, cc.Brightness, cc.Saturation = C3(255, 238, 205), 0.04, 0.1
	end)
	loop(c, m[3], "Gulls", 0.5)
	loop(c, m[3], "Lap", 0.4)
	-- 4: night, the pool glows, he grows
	K.after(c, m[4], function()
		CineSound.Loop("Gulls", 0, 0.3)
		cc.TintColor, cc.Brightness, cc.Saturation = NIGHT, -0.06, 0
		pool.Color, pool.Material, pool.Transparency = HOLLOW, Enum.Material.Neon, 0.5
		throb(c, glow(pool, HOLLOW, 24, 1), 0.8, 4, 6)
		specks(pool, HOLLOW, 10)
	end)
	grow(c, m[4] + 0.15, fin, 8, 1.3)
	flash(c, m[4] + 0.15, cc)
	loop(c, m[4], "Heart", 0.7)
	snd(c, m[4] + 0.2, "Glow", 0.8)
	K.after(c, m[4] + 1.3, function()
		clip(fin, "Roar")
	end)
end)

-- Big Lid (story.md "Big Lid, the fight") ----------------------------------------------------------------------------
-- 1 the Lucky Gull's hold: the pay chest, a swinging lantern; something knocks on the hull, three times
-- 2 the hull cracks: glowing water sprays in and rises
-- 3 under the water: a dark mimic oozes across the floor into the chest; the chest shudders, purple light in its seam
-- 4 the half-sunk wreck at dusk, gold on the deck: the chest grows huge
Sets.Add("OriginBigLid", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(255, 205, 160), -0.1, -0.05)
	room(c, 16, 8, 20, 0, -2, C3(110, 80, 55), Enum.Material.WoodPlanks)
	local lamp = P(c, V(0.8, 1.2, 0.8), 2, 6.2, -4, C3(255, 200, 120), Enum.Material.Neon)
	glow(lamp, C3(255, 190, 110), 20, 1.6)
	local swingL, swingR = at(c, 2, 6.2, -4) * CFrame.Angles(0, 0, 0.3), at(c, 2, 6.2, -4) * CFrame.Angles(0, 0, -0.3)
	for i = 0, 5 do
		K.after(c, i * 0.6, function()
			K.tween(lamp, 0.6, { CFrame = if i % 2 == 0 then swingL else swingR })
		end)
	end
	local chest = blend(c, "MimicChest", at(c, 0, 1.1, -6), 3, nil)
	for i, s in { V(-3, 0.6, -7), V(3.2, 0.6, -6.5), V(2.4, 0.5, -8) } do
		P(c, V(1.4, 1.2, 1.4), s.X, s.Y, s.Z, C3(150, 125, 85), Enum.Material.Fabric, V(0, i * 30, 0), Enum.PartType.Ball)
	end
	for i = 0, 2 do
		snd(c, 0.25 + i * 0.45, "Knock", 1)
		snd(c, 0.3 + i * 0.45, "Creak", 0.5, 0.7)
	end
	K.after(c, 0.3, function()
		local roof = P(c, V(12, 0.2, 12), 0, 7.8, -4, C3(110, 80, 55), Enum.Material.WoodPlanks)
		roof.Transparency = 1
		local e = specks(roof, C3(190, 170, 140), 16, 2, false)
		e.LightEmission = 0
		e.Acceleration = c.stage.UpVector * -10
	end)
	-- 2: the hull cracks
	local floodW: Part? = nil
	K.after(c, m[2] + 0.3, function()
		local crack = hollow(c, V(0.3, 0.5, 2.2), -7.9, 2, -8)
		glow(crack, HOLLOW, 12, 2)
		local spray = specks(crack, HOLLOW, 40, 9, true)
		spray.EmissionDirection = Enum.NormalId.Right
		spray.Acceleration = c.stage.UpVector * -20
		local f = hollow(c, V(16, 0.2, 20), 0, 0.1, -2)
		f.Transparency = 0.55
		K.tween(f, 1.4, { Size = V(16, 2.6, 20), CFrame = at(c, 0, 1.3, -2) })
		floodW = f
	end)
	snd(c, m[2] + 0.3, "Crash", 0.8)
	loop(c, m[2] + 0.3, "Surf", 0.7)
	-- 3: under water, the mimic finds the chest
	K.after(c, m[3], function()
		CineSound.Loop("Surf", 0, 0.2)
		if floodW then
			floodW:Destroy()
		end
		cc.TintColor, cc.Brightness, cc.Saturation = C3(120, 220, 205), -0.12, -0.05
		local goo = P(c, V(1.4, 1, 1.4), -6, 0.6, -3, C3(55, 20, 75), Enum.Material.SmoothPlastic, nil, Enum.PartType.Ball)
		for i, o in { V(0.7, 0.1, 0.4), V(-0.6, 0, 0.5), V(0.1, -0.1, 0.9) } do
			local b = K.part(c, V(0.9, 0.8, 0.9), goo.CFrame * CFrame.new(o), C3(70, 25, 95), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			weld(goo, b)
			if i < 3 then
				local eye = K.part(c, V(0.25, 0.25, 0.25), goo.CFrame * CFrame.new(o.X * 0.6, 0.45, -0.6), C3(210, 120, 255), Enum.Material.Neon, Enum.PartType.Ball)
				weld(goo, eye)
			end
		end
		glow(goo, C3(190, 90, 255), 6, 1)
		K.tween(goo, 1.2, { CFrame = at(c, -0.3, 0.7, -5.4) })
		task.delay(1.2, function()
			if goo.Parent then
				goo:Destroy()
			end
			if chest and chest.body.Parent then
				throb(c, glow(chest.body, C3(190, 90, 255), 10, 0), 0.5, 4, 10)
				local base = chest.body.CFrame
				for i = 0, 3 do
					task.delay(i * 0.1, function()
						if chest.body.Parent then
							chest.body.CFrame = base * CFrame.Angles(0, 0, if i % 2 == 0 then 0.06 else -0.06)
						end
					end)
				end
			end
		end)
	end)
	under(c, m[3], true)
	snd(c, m[3] + 0.2, "Bubbles", 0.8)
	snd(c, m[3] + 1.25, "Creak", 0.9, 1.3)
	loop(c, m[3] + 1.2, "Heart", 0.8)
	-- 4: the wreck at dusk; the chest grows
	K.after(c, m[4], function()
		CineSound.Loop("Heart", 0, 0.3)
		cc.TintColor, cc.Brightness, cc.Saturation = C3(255, 190, 170), -0.02, 0.05
		P(c, V(400, 1, 400), 200, -0.5, 20, C3(50, 120, 130), Enum.Material.Glass)
		P(c, V(14, 7, 40), 200, 1, 22, C3(120, 85, 55), Enum.Material.WoodPlanks, V(-12, 0, 5))
		for i = 0, 6 do
			local g = P(c, V(1.6, 0.7, 1.6), 196 + (i % 4) * 2.4, 5.4 + i * 0.12, 24 - i * 1.5, C3(255, 200, 60), Enum.Material.Metal, V(0, i * 20, 0), Enum.PartType.Ball)
			if i % 3 == 0 then
				glow(g, C3(255, 210, 120), 8, 0.8)
			end
		end
		drop(chest)
		local big = blend(c, "BigLid", at(c, 200, 7, 17), 3, "Idle")
		if big then
			glow(big.body, C3(190, 90, 255), 16, 2)
		end
		grow(c, m[4] + 0.1, big, 8, 1.2)
		K.after(c, m[4] + 1.1, function()
			clip(big, "Roar")
		end)
	end)
	under(c, m[4], false)
	loop(c, m[4], "Lap", 0.7)
	snd(c, m[4] + 0.2, "Glow", 0.8)
	snd(c, m[4] + 1.1, "Growl", 0.6, 1.2)
	for i = 0, 3 do
		snd(c, m[4] + 0.4 + i * 0.2, "Claws", 0.4, 2.6)
	end
end)

-- Neon (story.md "Neon, the jelly on the mall sign") -----------------------------------------------------------------
-- 1 flood day under the water: crates tumble down past the mall sign, which keeps blinking
-- 2 a little moon jelly drifts in out of the dark toward the light
-- 3 it touches the sign: every blink it flashes and grows
-- 4 the giant jelly wrapped round the sign, pulsing with it
Sets.Add("OriginNeon", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(120, 190, 230), -0.05, 0)
	room(c, 240, 60, 240, 0, 0, C3(18, 55, 75), Enum.Material.SmoothPlastic)
	P(c, V(238, 0.2, 238), 0, 0.1, 0, C3(55, 58, 62), Enum.Material.Asphalt)
	for x = -24, 24, 8 do
		P(c, V(0.4, 0.05, 10), x, 0.25, -22, C3(220, 220, 210), Enum.Material.SmoothPlastic)
	end
	for s = -1, 1, 2 do
		P(c, V(2, 26, 2), s * 9, 13, 0, C3(200, 200, 205), Enum.Material.Metal)
	end
	local board = P(c, V(22, 7, 1.5), 0, 22, 0, C3(30, 30, 40), Enum.Material.SmoothPlastic)
	local label = words(board, "SUNNY BAY MALL", C3(255, 90, 200))
	local sl = glow(board, C3(255, 100, 210), 30, 2)
	local carA = K.car(c, C3(200, 60, 50), 1)
	K.carAt(c, carA, -14, -14, 0.4)
	local carB = K.car(c, C3(60, 110, 200), 2)
	K.carAt(c, carB, 16, -8, -0.6)
	local blinkOn = true
	local function blink()
		if not K.alive(c) then
			return
		end
		blinkOn = not blinkOn
		label.TextTransparency = if blinkOn then 0 else 0.85
		sl.Brightness = if blinkOn then 2 else 0.2
		task.delay(0.45, blink)
	end
	task.delay(0.45, blink)
	under(c, 0, true)
	local curtain = P(c, V(60, 0.5, 30), 0, 50, -10, C3(255, 255, 255), Enum.Material.SmoothPlastic)
	curtain.Transparency = 1
	local cb = bubbles(curtain, 60)
	cb.Acceleration = c.stage.UpVector * -18
	local rng = Random.new(11)
	for _ = 1, 6 do
		local x = rng:NextNumber(-16, 16)
		local crate = P(c, V(2.4, 2.4, 2.4), x, 48, rng:NextNumber(-20, -6), C3(150, 110, 70), Enum.Material.WoodPlanks)
		K.tween(crate, rng:NextNumber(1.2, 1.7), { CFrame = at(c, x + rng:NextNumber(-3, 3), 1.3, rng:NextNumber(-22, -4)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	snd(c, 0.1, "Thunk", 0.8)
	snd(c, 0.3, "Bubbles", 0.9)
	K.after(c, m[2], function()
		curtain:Destroy()
	end)
	-- 2: the little jelly
	local jelly = blend(c, "Neon", at(c, -8, 11, -24), 2.5, "Walk")
	glide(c, m[2], jelly, at(c, 0, 16, -7), 1.6)
	-- 3: it touches the sign and grows, blink by blink
	K.after(c, m[3], function()
		if jelly then
			jelly.body.CFrame = at(c, 0, 19.5, -3)
			glow(jelly.body, C3(255, 120, 220), 16, 1.5)
		end
	end)
	grow(c, m[3] + 0.1, jelly, 9, 1.5)
	for i = 0, 3 do
		snd(c, m[3] + i * 0.45, "Buzz", 0.5, 0.6)
		flash(c, m[3] + i * 0.45, cc, C3(255, 170, 235))
	end
	-- 4: wrapped round the sign
	K.after(c, m[4], function()
		if jelly then
			jelly.body.CFrame = at(c, 0, 24, 0)
			clip(jelly, "Idle")
		end
	end)
	grow(c, m[4], jelly, 16, 1.4)
	loop(c, m[4], "Heart", 0.7)
	snd(c, m[4] + 0.3, "Glow", 0.8)
end)

-- Glowjaw (story.md §4d) --------------------------------------------------------------------------------------------
-- 1 deep under the bay, the Deepwell pipe glows: a long dark eel-fish slides out of it
-- 2 close on its lure: the cold light turns warm and takes the shape of a lantern
-- 3 night on the sea: a lone swimmer, far off a lantern light bobs on the water; the swimmer heads for it
-- 4 from below: under the "lantern", the dark shape waits; the light goes out (nobody hurt on screen)
local function lure(c: any, h: H?, color: Color3): (Part?, PointLight?)
	if not h then
		return nil, nil
	end
	local p = K.part(c, V(0.9, 0.9, 0.9), h.body.CFrame * CFrame.new(0, 0.17 * h.len, -0.55 * h.len), color, Enum.Material.Neon, Enum.PartType.Ball)
	p.CastShadow = false
	weld(h.body, p)
	return p, glow(p, color, 18, 2.5)
end
Sets.Add("OriginGlowjaw", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(120, 170, 230), -0.15, -0.1)
	room(c, 80, 30, 120, 0, -20, C3(10, 25, 40), Enum.Material.SmoothPlastic)
	P(c, V(78, 0.4, 118), 0, 0.2, -20, C3(45, 52, 50), Enum.Material.Sand)
	P(c, V(50, 12, 12), 0, 6, -35, C3(95, 72, 60), Enum.Material.Metal, V(0, 90, 0), Enum.PartType.Cylinder)
	local mouth = hollow(c, V(0.3, 10.5, 10.5), 0, 6, -9.9, V(0, 90, 0), Enum.PartType.Cylinder)
	throb(c, glow(mouth, HOLLOW, 26, 1), 0.6, 2.5, 3)
	specks(mouth, HOLLOW, 10)
	under(c, 0, true)
	local eel = blend(c, "Glowjaw", at(c, 0, 6, -24, 180), 16, "Walk")
	local lp, ll = lure(c, eel, HOLLOW)
	glide(c, 0.1, eel, at(c, 0, 4.5, 4, 180), 1.6)
	snd(c, 0.3, "Bubbles", 0.7)
	-- 2: the lure becomes a lantern
	K.after(c, m[2] + 0.5, function()
		if lp and ll then
			K.tween(lp, 0.5, { Color = C3(255, 200, 110) })
			K.tween(ll, 0.5, { Color = C3(255, 190, 100), Brightness = 3.5 })
			local cage = K.part(c, V(1.4, 1.8, 1.4), lp.CFrame, C3(60, 50, 40), Enum.Material.Glass)
			cage.Transparency = 0.55
			cage.CastShadow = false
			weld(lp, cage)
			local cap = K.part(c, V(1.6, 0.3, 1.6), lp.CFrame * CFrame.new(0, 1, 0), C3(50, 45, 40), Enum.Material.Metal)
			weld(lp, cap)
		end
		clip(eel, "Bait")
	end)
	snd(c, m[2] + 0.5, "Glow", 0.8)
	loop(c, m[2] + 0.5, "Heart", 0.5)
	-- 3: a lone swimmer at night, a light far off
	local swimmer: Model? = nil
	K.after(c, m[3], function()
		cc.TintColor, cc.Brightness, cc.Saturation = NIGHT, -0.15, -0.15
		local top = P(c, V(400, 1, 400), 300, 39.5, -40, C3(20, 40, 60), Enum.Material.Glass)
		top.CastShadow = false
		local lamp = P(c, V(0.9, 0.9, 0.9), 300, 40.6, -80, C3(255, 200, 110), Enum.Material.Neon, nil, Enum.PartType.Ball)
		local l = glow(lamp, C3(255, 190, 100), 30, 3)
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not K.alive(c) or not lamp.Parent then
				conn:Disconnect()
				return
			end
			lamp.CFrame = at(c, 300, 40.6 + math.sin((os.clock() - t0) * 2.2) * 0.25, -80)
		end)
		swimmer = K.realActor(c, "Townie2", W(c, 300, 36.4, -6), W(c, 300, 36.4, -80), "Walk")
		K.move(c, swimmer, 300, 36.4, -10, 1.6, "Walk", 0.5)
		-- 4 (below): the dark shape under the lantern; then the light goes out
		local deep = blend(c, "Glowjaw", at(c, 300, 32, -86, 180) * CFrame.Angles(math.rad(30), 0, 0), 18, "Idle")
		K.after(c, m[4] + 1.15, function()
			lamp:Destroy()
			l:Destroy()
			CineSound.Loop("Heart", 0, 0.05)
			clip(deep, "Attack")
		end)
	end)
	under(c, m[3], false)
	loop(c, m[3], "Lap", 0.8)
	loop(c, m[3], "BreathCalm", 0.6)
	K.after(c, m[4], function()
		CineSound.Loop("BreathCalm", 0, 0.2)
		cc.TintColor, cc.Brightness = C3(80, 120, 190), -0.2
		if swimmer then
			swimmer:Destroy()
		end
	end)
	under(c, m[4], true)
	snd(c, m[4] + 1.15, "Bubbles", 1)
end)
-- Glowjaw's intro at your raft (anchor = the raft at the sea line): a "lantern" light bobs closer on the dark water.
Sets.Add("GlowjawNear", function(c: any)
	local surf = K.SURFACE
	local spot = c.anchor * V(0, 0, -30)
	local home = V(c.anchor.Position.X, surf - 2.2, c.anchor.Position.Z)
	local eel = blend(c, "Glowjaw", CFrame.lookAt(V(spot.X, surf - 2.2, spot.Z), home), 16, "Bait")
	local lp, ll = lure(c, eel, C3(255, 200, 110))
	if eel then
		local goal = c.anchor * V(0, 0, -18)
		K.tween(eel.body, c.seconds, { CFrame = CFrame.lookAt(V(goal.X, surf - 2.2, goal.Z), home) })
	end
	K.after(c, (c.marks[2] or 2.6) + 0.4, function()
		if lp and ll then
			K.tween(lp, 0.3, { Color = C3(255, 60, 50) })
			K.tween(ll, 0.3, { Color = C3(255, 60, 50) })
		end
	end)
end)

-- Shellback (story.md "Act I — Shellback") ---------------------------------------------------------------------------
-- 1 the flooded stadium at night, the scoreboard still lit: MARCH 14
-- 2 water level: a little hermit crab finds the glowing water and grows in throbs
-- 3 the scoreboard's legs give way; it crashes into the water; something big wades toward it
-- 4 the scoreboard rises out of the water on the back of the giant crab
Sets.Add("OriginShellback", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, NIGHT, -0.06, -0.05)
	local field = P(c, V(160, 1, 120), 0, -0.5, -20, C3(30, 70, 70), Enum.Material.Glass)
	field.CastShadow = false
	for i, s in { V(-8, 0.05, -10), V(10, 0.05, -18), V(0, 0.05, -2), V(-16, 0.05, -26) } do
		glow(disc(c, 5 + i * 2, s.X, s.Y, s.Z), HOLLOW, 14, 1)
	end
	for k = 0, 4 do
		P(c, V(8, 2 + k * 2, 50), -40 - k * 8, 1 + k, -20, C3(160, 160, 165), Enum.Material.Concrete)
	end
	for s = -1, 1, 2 do
		P(c, V(1.4, 36, 1.4), s * 44, 18, -30, C3(150, 150, 155), Enum.Material.Metal)
		local lampP = P(c, V(8, 3, 1), s * 44, 37, -30, C3(255, 250, 220), Enum.Material.Neon)
		local sp = Instance.new("SpotLight")
		sp.Face, sp.Range, sp.Angle, sp.Brightness = Enum.NormalId.Bottom, 60, 70, 2
		sp.Parent = lampP
	end
	local posts = {}
	for s = -1, 1, 2 do
		table.insert(posts, P(c, V(1.5, 16, 1.5), s * 10, 8, -40, C3(90, 90, 95), Enum.Material.Metal))
	end
	local board = P(c, V(28, 12, 1.5), 0, 20, -40, C3(20, 20, 25), Enum.Material.SmoothPlastic)
	words(board, "HOME 0  AWAY 0\nMARCH 14", C3(255, 210, 60))
	glow(board, C3(255, 210, 90), 24, 1.2)
	loop(c, 0, "Rain", 0.5)
	loop(c, 0, "Lap", 0.6)
	-- 2: the little crab grows
	P(c, V(3, 0.3, 1.4), 0, 0.05, -3, C3(140, 100, 60), Enum.Material.WoodPlanks)
	local crab = blend(c, "Snapper", at(c, 0, 0.6, -3, 180), 1.2, "Idle")
	glow(disc(c, 3, 0, 0.08, -3.4), HOLLOW, 8, 2)
	grow(c, m[2] + 0.3, crab, 3.2, 1.3)
	flash(c, m[2] + 0.4, cc)
	flash(c, m[2] + 1.1, cc)
	snd(c, m[2] + 0.3, "Glow", 0.7)
	loop(c, m[2] + 0.3, "Heart", 0.7)
	-- 3: the board falls; something big wades in
	local big: H? = nil
	K.after(c, m[3], function()
		drop(crab)
		CineSound.Loop("Heart", 0, 0.3)
		for _, p in posts do
			K.tween(p, 0.9, { CFrame = p.CFrame * CFrame.Angles(math.rad(-25), 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		K.tween(board, 1.0, { CFrame = at(c, 0, 1, -30) * CFrame.Angles(math.rad(-80), 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		big = blend(c, "Snapper", at(c, 14, 2.5, -18, 230), 10, "Walk")
		glide(c, m[3], big, at(c, 6, 2.5, -26, 210), 1.9)
	end)
	snd(c, m[3] + 0.2, "Metal", 0.8, 0.5)
	snd(c, m[3] + 1.0, "Crash", 1)
	snd(c, m[3] + 1.0, "Rumble", 0.6)
	K.after(c, m[3] + 1.0, function()
		K.splashAt(c, W(c, 0, 0.2, -30), 8)
	end)
	-- 4: the scoreboard rises on the giant crab's back
	K.after(c, m[4], function()
		drop(big)
		board:Destroy()
		local sb = blend(c, "Shellback", at(c, 0, -8, -34), 22, "Idle")
		glide(c, m[4], sb, at(c, 0, 5, -34), 1.2, Enum.EasingStyle.Back)
		if sb then
			throb(c, glow(sb.body, C3(255, 210, 90), 26, 1), 0.5, 3, 8)
		end
		K.after(c, m[4] + 1.0, function()
			clip(sb, "Roar")
		end)
	end)
	snd(c, m[4] + 0.1, "Splash", 1, 0.7)
	snd(c, m[4] + 1.0, "Growl", 0.8)
end)

-- Big Mardi (story.md "Big Mardi") -----------------------------------------------------------------------------------
-- 1 storm night in the float barn: a big escaped lizard crawls in through the glowing floodwater
-- 2 it climbs the dragon float and slips into the paper dragon's mouth
-- 3 close on the dragon's painted eye: a real lizard eye opens behind it
-- 4 the propane hisses: FIRE from the dragon's mouth, the head jerks up
Sets.Add("OriginMardi", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(170, 185, 220), -0.1, -0.05)
	room(c, 30, 16, 50, 0, -14, C3(140, 145, 150), Enum.Material.CorrodedMetal)
	local door = P(c, V(0.5, 0.5, 0.5), 0, 8, 9, C3(255, 255, 255), Enum.Material.SmoothPlastic)
	door.Transparency = 1
	local bolt = glow(door, C3(220, 230, 255), 50, 0)
	local water = hollow(c, V(30, 0.2, 50), 0, 0.1, -14)
	water.Transparency = 0.6
	glow(water, HOLLOW, 16, 0.6)
	P(c, V(10, 2, 24), 0, 2, -14, C3(110, 50, 140), Enum.Material.SmoothPlastic) -- the float
	for _, w in { V(-5, 1, -6), V(5, 1, -6), V(-5, 1, -22), V(5, 1, -22) } do
		P(c, V(0.8, 2, 2), w.X, w.Y, w.Z, C3(30, 30, 30), Enum.Material.Rubber, nil, Enum.PartType.Cylinder)
	end
	local headP = P(c, V(6, 5, 7), 0, 6, -27.5, C3(60, 160, 70), Enum.Material.SmoothPlastic)
	local mouthP = P(c, V(4.5, 1.2, 1.5), 0, 4.4, -31.2, C3(180, 30, 40), Enum.Material.SmoothPlastic)
	weld(headP, mouthP)
	for s = -1, 1, 2 do
		weld(headP, P(c, V(0.6, 2.5, 0.6), s * 1.8, 9.5, -27, C3(240, 190, 50), Enum.Material.Metal, V(0, 0, s * 20)))
		weld(headP, P(c, V(0.15, 1.4, 1.4), s * 1.6, 7.2, -31.05, C3(255, 255, 255), Enum.Material.SmoothPlastic, V(0, 90, 0), Enum.PartType.Cylinder))
	end
	P(c, V(3, 2.2, 2.2), 0, 4.2, -21, C3(235, 235, 235), Enum.Material.Metal, nil, Enum.PartType.Cylinder) -- the leaky propane tank
	local liz = blend(c, "Iguana", at(c, 1, 0.5, 0), 5, "Walk")
	glide(c, 0, liz, at(c, 0, 0.5, -7), 1.7)
	loop(c, 0, "Rain", 0.8)
	snd(c, 0.3, "Thunder", 0.8)
	K.after(c, 0.3, function()
		bolt.Brightness = 6
		K.tween(bolt, 0.4, { Brightness = 0 })
	end)
	snd(c, 1.1, "Hiss", 0.6)
	-- 2: up the float and into the mouth
	glide(c, m[2], liz, at(c, 3.5, 3.4, -18), 0.9)
	glide(c, m[2] + 0.9, liz, at(c, 0, 4.6, -30.5), 0.8)
	K.after(c, m[2], function()
		K.tween(water, 1.6, { Size = V(30, 1.4, 50), CFrame = at(c, 0, 0.7, -14) })
	end)
	K.after(c, m[3], function()
		drop(liz)
	end)
	-- 3: the real eye opens
	local eye = P(c, V(0.9, 0.9, 0.9), 1.6, 7.2, -31.15, C3(255, 210, 40), Enum.Material.Neon, nil, Enum.PartType.Ball)
	eye.Transparency = 1
	local slit = P(c, V(0.12, 0.8, 0.1), 1.6, 7.2, -31.62, C3(10, 10, 10), Enum.Material.SmoothPlastic)
	slit.Transparency = 1
	weld(headP, eye)
	weld(headP, slit)
	K.after(c, m[3] + 0.5, function()
		K.tween(eye, 0.25, { Transparency = 0 })
		K.tween(slit, 0.25, { Transparency = 0 })
		glow(eye, HOLLOW, 6, 1.5)
	end)
	snd(c, m[3] + 0.5, "Hiss", 0.8, 0.8)
	loop(c, m[3], "Heart", 0.7)
	-- 4: fire
	K.after(c, m[4] + 0.35, function()
		CineSound.Loop("Heart", 0, 0.2)
		local f = Instance.new("Fire")
		f.Size, f.Heat = 12, 18
		f.Parent = mouthP
		local fl = glow(mouthP, C3(255, 150, 60), 34, 0)
		K.tween(fl, 0.3, { Brightness = 4 })
		K.tween(headP, 0.5, { CFrame = headP.CFrame * CFrame.new(0, 1.2, 0) * CFrame.Angles(math.rad(14), 0, 0) }, Enum.EasingStyle.Back)
		cc.TintColor = C3(255, 210, 170)
	end)
	snd(c, m[4] + 0.1, "Hiss", 1)
	snd(c, m[4] + 0.35, "FireWhoosh", 1)
	snd(c, m[4] + 0.6, "Growl", 0.6, 0.8)
end)

-- Scorchbill (story.md "Scorchbill") ---------------------------------------------------------------------------------
-- 1 dusk on the airstrip fuel tank: the heron swoops down and snatches an iguana sunning on top
-- 2 a storm: jet fuel leaks from the tank into the glowing floodwater
-- 3 lightning hits the tank: it bursts into fire with the heron on it
-- 4 out of the fire rises the wyvern, growing
Sets.Add("OriginScorch", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(255, 200, 165), -0.02, 0.05)
	P(c, V(140, 1, 140), 0, -0.5, -20, C3(150, 150, 145), Enum.Material.Concrete)
	P(c, V(14, 18, 18), 0, 7, -20, C3(235, 235, 230), Enum.Material.Metal, V(0, 0, 90), Enum.PartType.Cylinder) -- JET A
	P(c, V(3, 26, 3), 34, 13, -56, C3(200, 200, 200), Enum.Material.Concrete) -- the tower
	local liz = blend(c, "Iguana", at(c, 2, 14.6, -18, 140), 1.8, "Idle")
	local heron = blend(c, "Gull", at(c, -12, 24, -34, 220), 4.5, nil)
	glide(c, 0.2, heron, at(c, 1.4, 15.6, -18.4, 220), 0.9, Enum.EasingStyle.Quad)
	glide(c, 1.1, heron, at(c, -6, 20, -30, 40), 0.6)
	glide(c, 1.1, liz, at(c, -6, 19.2, -30, 40), 0.6)
	snd(c, 1.1, "Hiss", 0.6, 1.3)
	-- 2: storm, the fuel leaks into the glowing water
	K.after(c, m[2], function()
		cc.TintColor, cc.Brightness, cc.Saturation = C3(150, 160, 190), -0.14, -0.2
		local fuel = P(c, V(0.2, 2, 2), 0, 0.05, -12, C3(40, 30, 55), Enum.Material.Glass, V(0, 0, 90), Enum.PartType.Cylinder)
		K.tween(fuel, 1.6, { Size = V(0.2, 14, 14) })
		local d = disc(c, 4, 3, 0.03, -8)
		K.tween(d, 1.6, { Size = V(0.3, 18, 18) })
		glow(d, HOLLOW, 16, 1.2)
		drop(liz)
		if heron then
			heron.body.CFrame = at(c, 0, 15.2, -20, 200)
		end
	end)
	loop(c, m[2], "Rain", 0.9)
	loop(c, m[2], "Drips", 0.6)
	-- 3: lightning
	K.after(c, m[3] + 0.3, function()
		local b = P(c, V(0.6, 60, 0.6), 0, 44, -20, C3(235, 240, 255), Enum.Material.Neon)
		b.CastShadow = false
		task.delay(0.18, function()
			b:Destroy()
		end)
		for _, s in { V(0, 14.5, -20), V(0, 0.4, -12) } do
			local fp = P(c, V(1, 1, 1), s.X, s.Y, s.Z, C3(255, 120, 40), Enum.Material.SmoothPlastic)
			fp.Transparency = 1
			local f = Instance.new("Fire")
			f.Size, f.Heat = 14, 20
			f.Parent = fp
			glow(fp, C3(255, 140, 50), 40, 3)
		end
	end)
	flash(c, m[3] + 0.3, cc, C3(255, 255, 255))
	snd(c, m[3] + 0.3, "Zap", 1)
	snd(c, m[3] + 0.35, "Thunder", 1)
	snd(c, m[3] + 0.5, "FireWhoosh", 1)
	-- 4: the wyvern rises out of the fire
	K.after(c, m[4], function()
		drop(heron)
		cc.TintColor, cc.Brightness = C3(255, 200, 160), -0.05
		local w = blend(c, "Scorchbill", at(c, 0, 17, -20, 180), 7, nil)
		glide(c, m[4], w, at(c, 0, 21, -20, 180), 1.6)
		grow(c, m[4], w, 15, 1.5)
		if w then
			throb(c, glow(w.body, C3(255, 140, 60), 26, 1), 1, 4, 8)
		end
	end)
	snd(c, m[4] + 0.4, "Growl", 0.8, 1.2)
end)

-- Specimen X (story.md "Specimen X") ---------------------------------------------------------------------------------
-- 1 night on Rig 7: a saucer's beam lifts the glowing core sample tube
-- 2 the Hatchery on the sandbar: aliens weld at the growth tank; inside, a tiny glowing blob
-- 3 close on the tank: the blob grows into a curled baby dragon, the gauge needle goes red, a warning light
-- 4 closer: its eye opens; cracks run across the glass
Sets.Add("OriginSpecX", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, NIGHT, -0.08, -0.1)
	P(c, V(40, 1, 40), 0, -0.5, -6, C3(70, 74, 80), Enum.Material.DiamondPlate)
	for _, s in { V(-8, 0, -16), V(8, 0, -16), V(-8, 0, 2), V(8, 0, 2) } do
		P(c, V(1, 30, 1), s.X, 15, s.Z, C3(220, 120, 40), Enum.Material.Metal)
	end
	local tube = P(c, V(3, 1.2, 1.2), 0, 2, -6, C3(200, 230, 255), Enum.Material.Glass, V(0, 0, 90), Enum.PartType.Cylinder)
	tube.Transparency = 0.4
	local core = hollow(c, V(2.4, 0.6, 0.6), 0, 2, -6, V(0, 0, 90), Enum.PartType.Cylinder)
	weld(tube, core)
	glow(core, HOLLOW, 10, 2)
	local saucer = blend(c, "Saucer", at(c, 0, 22, -6), 14, nil)
	local beam = P(c, V(20, 6, 6), 0, 11, -6, C3(200, 255, 240), Enum.Material.Neon, V(0, 0, 90), Enum.PartType.Cylinder)
	beam.Transparency = 0.75
	beam.CastShadow = false
	K.after(c, 0.3, function()
		K.tween(tube, 1.4, { CFrame = tube.CFrame + c.stage.UpVector * 16 })
	end)
	snd(c, 0.1, "Rumble", 0.6)
	snd(c, 0.3, "Zap", 0.5, 0.5)
	-- 2: the Hatchery
	local hx = -80
	K.after(c, m[2], function()
		beam:Destroy()
		drop(saucer)
	end)
	P(c, V(60, 1, 60), hx, -0.5, -10, C3(222, 205, 160), Enum.Material.Sand)
	local tank = P(c, V(14, 8, 8), hx, 8, -10, C3(160, 230, 220), Enum.Material.Glass, V(0, 0, 90), Enum.PartType.Cylinder)
	tank.Transparency = 0.6
	tank.CastShadow = false
	local fluid = hollow(c, V(13, 7.4, 7.4), hx, 8, -10, V(0, 0, 90), Enum.PartType.Cylinder)
	fluid.Transparency = 0.75
	for _, s in { V(-3, 0, -13), V(3, 0, -13), V(-3, 0, -7), V(3, 0, -7) } do
		P(c, V(0.8, 1.4, 0.8), hx + s.X, 0.7, s.Z, C3(150, 150, 155), Enum.Material.Metal)
	end
	local blob = P(c, V(0.8, 0.8, 0.8), hx, 6, -10, HOLLOW, Enum.Material.Neon, nil, Enum.PartType.Ball)
	throb(c, glow(blob, HOLLOW, 10, 1), 0.5, 3, 5)
	local a1 = blend(c, "Alien", at(c, hx - 6, 2.2, -6, 60), 4.5, "Attack")
	local a2 = blend(c, "Alien", at(c, hx + 6, 2.2, -6, -60), 4.5, "Attack")
	for _, a in { a1, a2 } do
		if a then
			local spark = specks(a.body, C3(255, 200, 120), 25, 6, false)
			spark.Lifetime = NumberRange.new(0.2, 0.5)
		end
	end
	local dial = P(c, V(1.4, 1.4, 0.2), hx + 4.5, 3.5, -5.6, C3(240, 240, 235), Enum.Material.SmoothPlastic)
	local needle = P(c, V(0.1, 0.6, 0.05), hx + 4.5, 3.75, -5.48, C3(220, 30, 30), Enum.Material.SmoothPlastic)
	local pivot = dial.CFrame * CFrame.new(0, 0, -0.12)
	needle.CFrame = pivot * CFrame.Angles(0, 0, math.rad(60)) * CFrame.new(0, 0.28, 0)
	K.after(c, m[2], function()
		K.tween(needle, 3.2, { CFrame = pivot * CFrame.Angles(0, 0, math.rad(-70)) * CFrame.new(0, 0.28, 0) })
	end)
	loop(c, m[2], "Drips", 0.4)
	for i = 0, 3 do
		snd(c, m[2] + i * 0.4, "Zap", 0.25, 1.8)
	end
	-- 3: it grows
	K.after(c, m[3], function()
		blob:Destroy()
		local spec = blend(c, "SpecimenX", at(c, hx, 6.5, -10, 160) * CFrame.Angles(math.rad(20), 0, math.rad(15)), 2.5, nil)
		grow(c, m[3], spec, 6.5, 1.5)
		if spec then
			throb(c, glow(spec.body, HOLLOW, 14, 1), 0.5, 4, 7)
		end
		local warn = P(c, V(0.8, 0.8, 0.8), hx, 15.5, -10, C3(255, 40, 30), Enum.Material.Neon, nil, Enum.PartType.Ball)
		throb(c, glow(warn, C3(255, 40, 30), 22, 0), 0, 4, 10)
	end)
	loop(c, m[3], "Heart", 0.8)
	snd(c, m[3] + 0.3, "Alert", 0.6)
	-- 4: its eye opens; the glass cracks
	flash(c, m[4] + 0.4, cc)
	snd(c, m[4] + 0.4, "Glow", 0.8)
	K.after(c, m[4] + 1.0, function()
		local rng = Random.new(5)
		for i = 1, 5 do
			local crack = P(c, V(0.08, rng:NextNumber(2, 4), 0.08), hx + rng:NextNumber(-2.5, 2.5), rng:NextNumber(5, 10), -5.95, C3(240, 255, 255), Enum.Material.Neon, V(0, 0, rng:NextNumber(-60, 60)))
			crack.CastShadow = false
			crack.Transparency = if i > 3 then 0.3 else 0
		end
		CineSound.Loop("Heart", 0, 0.1)
	end)
	snd(c, m[4] + 1.0, "Glass", 1)
end)

-- Frostbite Santa (Frostbite Cove Snow Biome, story.md + SantaBossService) -----------------------------------------------
-- 1 Santa tiptoes into a warm Christmas Eve living room with a sack of presents toward the lit tree & fireplace
-- 2 Cryo steam line bursts beneath the floor, filling the room & presents with freezing glacier mist; camera shakes
-- 3 Santa swells into towering Frostbite Santa with ice gauntlet, goggles & glowing sapphire frost pack; window shatters
-- 4 Reveal atop the icy Frostbite Cove ridge in swirling snow
Sets.Add("OriginSanta", function(c: any)
	begin(c)
	local m = c.marks
	local cc = mood(c, C3(255, 224, 192), 0.04, 0.12, 0.08)
	local FROST = C3(115, 225, 255)
	local ICE = C3(185, 238, 255)
	local Assets = ReplicatedStorage:FindFirstChild("Assets")

	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	local SB = Config.SANTA_BOSS
	local santaId = (SB and SB.ModelAssetId) or 137507447932633
	local cozyId = (SB and SB.CozyModelAssetId) or 128186969275294

	local function groundOffset(mod: Model): number
		local bbCF, bbSz = mod:GetBoundingBox()
		return mod:GetPivot().Position.Y - (bbCF.Position.Y - bbSz.Y * 0.5)
	end

	local function spawnAsset(assetName: string, assetId: number, cf: CFrame, targetH: number, colFn: ((Model) -> ())?, groundY: number?): Model?
		local src: Instance? = Assets and Assets:FindFirstChild(assetName)
		local tempLoaded: Instance? = nil
		if not src then
			local InsertService = game:GetService("InsertService")
			local ok, loaded = pcall(function()
				return InsertService:LoadAsset(assetId)
			end)
			if ok and loaded then
				tempLoaded = loaded
				src = loaded:FindFirstChildWhichIsA("Model", true) or loaded
			end
		end
		if not (src and src:IsA("Model")) then
			if tempLoaded then
				tempLoaded:Destroy()
			end
			return nil
		end
		local clone = src:Clone()
		if tempLoaded then
			tempLoaded:Destroy()
		end
		if clone.PrimaryPart then
			clone.PrimaryPart.PivotOffset = CFrame.identity
		end
		clone.WorldPivot = CFrame.identity
		for _, p in clone:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				if p.Color.G > p.Color.R * 1.22 and p.Color.G > p.Color.B * 1.12 then
					p.Color = FROST
				end
			elseif p:IsA("PointLight") or p:IsA("SpotLight") or p:IsA("SurfaceLight") then
				if p.Color.G > p.Color.R * 1.22 and p.Color.G > p.Color.B * 1.12 then
					p.Color = FROST
				end
			elseif p:IsA("ParticleEmitter") then
				p.Color = ColorSequence.new(ICE, FROST)
			end
		end
		local _, sz = clone:GetBoundingBox()
		if sz.Y > 0.1 then
			clone:ScaleTo(clone:GetScale() * (targetH / sz.Y))
		end
		if groundY then
			local offY = groundOffset(clone)
			local curPos = (c.stage:ToObjectSpace(cf)).Position
			clone:PivotTo(at(c, curPos.X, groundY + offY, curPos.Z) * (c.stage.Rotation:ToObjectSpace(cf.Rotation)))
		else
			clone:PivotTo(cf)
		end
		clone.Parent = c.folder
		if colFn then
			colFn(clone)
		end
		return clone
	end

	-- 1..3 Living room interior stage at (0, 0, 0)
	room(c, 28, 14, 24, 0, 0, C3(228, 212, 186), Enum.Material.WoodPlanks)
	P(c, V(28, 0.4, 24), 0, -0.2, 0, C3(124, 78, 44), Enum.Material.WoodPlanks) -- warm hardwood floor
	P(c, V(11, 0.08, 8), 1, 0.04, -5, C3(164, 34, 42), Enum.Material.Fabric) -- festive crimson rug
	-- Stone hearth fireplace on back wall (z = -11)
	P(c, V(7.5, 6.2, 2.2), -2, 3.1, -11, C3(126, 118, 112), Enum.Material.Cobblestone)
	P(c, V(8.4, 0.6, 2.6), -2, 6.3, -10.8, C3(110, 68, 38), Enum.Material.Wood) -- wooden mantle
	local hearth = P(c, V(3.6, 3.2, 1.0), -2, 1.6, -10.2, C3(28, 22, 20), Enum.Material.Slate)
	local fireGlow = P(c, V(2.2, 1.4, 0.6), -2, 0.9, -10.0, C3(255, 140, 40), Enum.Material.Neon)
	local fireLight = glow(fireGlow, C3(255, 155, 65), 26, 2.6)
	K.after(c, 0.1, function()
		local fireFx = Instance.new("Fire")
		fireFx.Size = 4.5
		fireFx.Heat = 6
		fireFx.Parent = hearth
	end)
	-- Three hung stockings along the mantle
	for idx, sx in { -4.4, -2.0, 0.4 } do
		local scol = if idx == 2 then C3(44, 155, 68) else C3(205, 38, 42)
		P(c, V(0.8, 1.6, 0.35), sx, 5.1, -9.6, scol, Enum.Material.Fabric)
		P(c, V(0.9, 0.35, 0.45), sx, 5.9, -9.6, C3(245, 245, 250), Enum.Material.Fabric)
	end
	-- Decorated Christmas tree at (6.5, 0, -7)
	P(c, V(1.1, 2.2, 1.1), 6.5, 1.1, -7.0, C3(102, 66, 40), Enum.Material.Wood)
	local bulbCols = { C3(255, 60, 60), C3(255, 215, 60), C3(80, 235, 255), C3(90, 245, 110) }
	for tier = 1, 4 do
		local w = 5.4 - tier * 1.05
		local y = 2.1 + (tier - 1) * 1.65
		P(c, V(w, 1.6, w), 6.5, y, -7.0, C3(28, 118, 52), Enum.Material.Grass)
		for cornerIdx = 1, 4 do
			local ang = math.rad(cornerIdx * 90 + tier * 25)
			P(c, V(0.36, 0.36, 0.36), 6.5 + math.cos(ang) * w * 0.48, y, -7.0 + math.sin(ang) * w * 0.48, bulbCols[(cornerIdx + tier) % #bulbCols + 1], Enum.Material.Neon, nil, Enum.PartType.Ball)
		end
	end
	local star = P(c, V(0.95, 0.95, 0.3), 6.5, 8.6, -7.0, C3(255, 224, 64), Enum.Material.Neon, V(0, 0, 45))
	glow(star, C3(255, 220, 90), 16, 1.5)
	-- Presents under the tree (mutate in Shot 2/3!)
	local gifts: { Part } = {}
	local giftSpecs = {
		{ V(1.4, 1.1, 1.4), 5.0, 0.55, -5.2, C3(215, 45, 45) },
		{ V(1.1, 1.5, 1.1), 7.8, 0.75, -4.8, C3(55, 155, 235) },
		{ V(1.6, 0.9, 1.2), 6.2, 0.45, -4.2, C3(245, 190, 50) },
	}
	for _, g in giftSpecs do
		local gp = P(c, g[1], g[2], g[3], g[4], g[5], Enum.Material.SmoothPlastic)
		table.insert(gifts, gp)
	end
	-- Cozy milk & cookies table at (-4.2, 0, -2.5)
	P(c, V(3.0, 1.5, 2.2), -4.2, 0.75, -2.5, C3(118, 74, 42), Enum.Material.Wood)
	P(c, V(1.1, 0.12, 1.1), -3.8, 1.56, -2.5, C3(245, 245, 248), Enum.Material.SmoothPlastic, nil, Enum.PartType.Cylinder)
	P(c, V(0.5, 0.9, 0.5), -4.7, 1.95, -2.5, C3(250, 250, 255), Enum.Material.Glass, V(0, 0, 90), Enum.PartType.Cylinder)
	-- Frosty window showing snow outside on left wall (x = -13.5)
	local winPane = P(c, V(0.3, 5.5, 7.5), -13.4, 5.2, -3.5, C3(145, 200, 245), Enum.Material.Glass)
	winPane.Transparency = 0.45
	glow(P(c, V(0.2, 5.5, 7.5), -15.2, 5.2, -3.5, C3(120, 180, 255), Enum.Material.Neon), NIGHT, 20, 1.2)
	-- Deepwell floor coolant pipe running behind the rug
	local pipe = P(c, V(1.2, 1.2, 12), 1.5, 0.6, -4.5, C3(76, 86, 94), Enum.Material.DiamondPlate, V(0, 90, 0), Enum.PartType.Cylinder)

	-- CozySanta sneaking gently from hearth (-0.5, 0, -7.8) toward the Christmas tree (3.6, 0, -5.0), grounded at y = 0.04
	local cozy = spawnAsset("CozySanta", cozyId, at(c, -0.5, 0.04, -7.8, 145), 5.2, nil, 0.04)
	K.after(c, 0.15, function()
		if cozy then
			local cozyOffY = groundOffset(cozy)
			local startAt = at(c, -0.5, 0.04 + cozyOffY, -7.8, 145)
			local targetCF = at(c, 3.6, 0.04 + cozyOffY, -5.0, 120)
			local t0 = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				if c.folder.Parent == nil or not cozy.Parent then
					conn:Disconnect()
					return
				end
				local p = math.clamp((os.clock() - t0) / 2.4, 0, 1)
				local bob = math.abs(math.sin(p * math.pi * 6)) * 0.22
				local lerpCF = startAt:Lerp(targetCF, p) * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, math.sin(p * math.pi * 6) * 0.06)
				cozy:PivotTo(lerpCF)
				if p >= 1 then
					conn:Disconnect()
				end
			end)
		end
	end)
	snd(c, 0.2, "Creak", 0.45, 1.1)

	-- Shot 2 (m[2]): Cryo line ruptures, freezing sapphire mist sweeps across the rug, gifts & Santa!
	K.after(c, m[2], function()
		fireLight.Color = FROST
		pipe.Color = FROST
		pipe.Material = Enum.Material.Ice
		local spill = disc(c, 2.0, 2.2, 0.18, -4.6)
		spill.Color = ICE
		glow(spill, FROST, 26, 3.8)
		K.tween(spill, m[3] - m[2] + 0.5, { Size = V(0.35, 16, 16) })
		local fume = specks(spill, ICE, 55, 5, true)
		fume.Size = NumberSequence.new(0.7, 0)
		for _, gp in gifts do
			gp.Color = ICE
			gp.Material = Enum.Material.Ice
		end
		if cozy then
			local cozyOffY = groundOffset(cozy)
			local shake0 = os.clock()
			local conn2: RBXScriptConnection
			conn2 = RunService.RenderStepped:Connect(function()
				if c.folder.Parent == nil or not cozy.Parent then
					conn2:Disconnect()
					return
				end
				local dt = os.clock() - shake0
				cozy:PivotTo(at(c, 3.6, 0.04 + cozyOffY, -5.0, 120) * CFrame.new(math.sin(dt * 38) * 0.22, 0, math.cos(dt * 42) * 0.18))
			end)
		end
	end)
	shift(c, m[2] + 0.2, cc, 1.4, C3(185, 235, 255), 0.08, 0.28)
	snd(c, m[2] + 0.05, "Rumble", 0.9)
	snd(c, m[2] + 0.35, "Splash", 0.85, 0.8)
	snd(c, m[2] + 0.7, "Zap", 0.7, 0.9)

	-- Shot 3 (m[3]): Cryo burst transforms CozySanta into towering Frostbite Santa & shatters the frosty window!
	K.after(c, m[3], function()
		if cozy and cozy.Parent then
			cozy:Destroy()
		end
		winPane:Destroy()
		local mut = spawnAsset("RadiationSanta", santaId, at(c, 3.5, 0.04, -4.8, 130), 6.2, function(_mod)
			local g = P(c, V(1.5, 1.5, 1.5), 3.5, 4.8, -4.8, FROST, Enum.Material.Ice, nil, Enum.PartType.Ball)
			g.Transparency = 1
			glow(g, FROST, 32, 5.0)
			specks(g, ICE, 70, 7, true)
		end, 0.04)
		if mut then
			local scale0 = mut:GetScale()
			local off0 = groundOffset(mut)
			local riseT0 = os.clock()
			local conn3: RBXScriptConnection
			conn3 = RunService.RenderStepped:Connect(function()
				if c.folder.Parent == nil or not mut.Parent then
					conn3:Disconnect()
					return
				end
				local alpha = math.clamp((os.clock() - riseT0) / 1.8, 0, 1)
				local mult = 1 + alpha * 0.48
				mut:ScaleTo(scale0 * mult)
				mut:PivotTo(at(c, 3.5, 0.04 + off0 * mult, -4.8, 130 + math.sin(alpha * math.pi) * 18))
			end)
		end
	end)
	flash(c, m[3] + 0.05, cc, FROST)
	snd(c, m[3] + 0.1, "Glass", 0.95)
	snd(c, m[3] + 0.3, "BossRoar", 1.0, 0.85)
	snd(c, m[3] + 0.6, "Zap", 0.75, 0.65)

	-- Shot 4 (m[4]): Snowy cliffside reveal at (-90, 0, 0) in Frostbite Cove snowstorm (cliff top sits at y = 4.0)
	K.after(c, m[4], function()
		cc.TintColor = ICE
		cc.Brightness = 0.04
		cc.Saturation = -0.05
		P(c, V(120, 2, 120), -90, -1, 0, C3(232, 245, 255), Enum.Material.Snow)
		P(c, V(26, 4, 24), -90, 2, 0, C3(185, 224, 245), Enum.Material.Ice)
		for _, off in { V(-16, 0, -14), V(15, 0, -10), V(-18, 0, 14), V(14, 0, 16) } do
			P(c, V(1.6, 5, 1.6), -90 + off.X, 2.5, off.Z, C3(92, 62, 42), Enum.Material.Wood)
			P(c, V(8, 7, 8), -90 + off.X, 7, off.Z, C3(220, 242, 248), Enum.Material.Snow)
		end
		local boss = spawnAsset("RadiationSanta", santaId, at(c, -90, 4.0, 0, 20), 12.5, nil, 4.0)
		if boss then
			local snow = Instance.new("ParticleEmitter")
			snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
			snow.Size = NumberSequence.new(0.45, 0.15)
			snow.Rate = 65
			snow.Speed = NumberRange.new(4, 9)
			snow.Lifetime = NumberRange.new(2, 3.5)
			snow.SpreadAngle = Vector2.new(40, 40)
			snow.EmissionDirection = Enum.NormalId.Bottom
			local sky = P(c, V(60, 1, 60), -90, 24, 0, Color3.new(1, 1, 1))
			sky.Transparency = 1
			snow.Parent = sky
			local aura = P(c, V(1, 1, 1), -90, 8, 2, FROST, Enum.Material.Ice)
			aura.Transparency = 1
			glow(aura, FROST, 26, 3.5)
		end
	end)
	snd(c, m[4] + 0.35, "BossRoar", 0.9, 0.8)
end)

return {}
