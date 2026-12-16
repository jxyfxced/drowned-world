--!strict
-- Look pass (docs/art-style.md), client display only: nothing here is sent to the server or decides anything.
-- 1. Blends Config.LOOK_KEYS by Lighting.ClockTime (the server's DayCycleService sets it) into Lighting, an
--    Atmosphere, Bloom, SunRays and a ColorCorrection "LookGrade": hazy sunny days, big orange/pink dusk,
--    dark-blue (never black) nights.
-- 2. Fills a band of real Terrain water (deep blue, waves) around the raft lane, local to this player.
-- 3. Graphics by the player's quality setting (Esc > Settings > Graphics): low = no shadows, blur, bloom or rays and
--    calm flat water; mid = sun shadows; high = soft sun shadows, more glints. Shadows follow the sun as
--    DayCycleService moves Lighting.ClockTime (GlobalShadows).
-- 4. Cutscenes (player attribute "InCutscene") get thicker far haze and blur so the edge of the world never shows.
-- RandomEvent.client tweens the Atmosphere during Fog/Storm; while an event runs (Player attribute "ActiveEvent")
-- and for LOOK_EVENT_HOLD seconds after, this script leaves Atmosphere density/haze alone.
-- Fog days (workspace attribute FogDay, DayCycleService) blend the air to Config.FOG_DAY.

local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

type Key = {
	Time: number,
	Ambient: Color3,
	Outdoor: Color3,
	Bright: number,
	Shift: Color3,
	Exposure: number,
	Air: Color3,
	Decay: Color3,
	Density: number,
	Haze: number,
	Glare: number,
	Tint: Color3,
	Sat: number,
	Contrast: number,
}

local KEYS: { Key } = Config.LOOK_KEYS

local function ensure<T>(className: string, name: string): T
	local found = Lighting:FindFirstChildOfClass(className)
	if found == nil then
		found = Instance.new(className)
		found.Name = name
		found.Parent = Lighting
	end
	return (found :: any) :: T
end

local atmosphere = ensure("Atmosphere", "LookAtmosphere") :: Atmosphere
local bloom = ensure("BloomEffect", "LookBloom") :: BloomEffect
bloom.Intensity = Config.LOOK_BLOOM.Intensity
bloom.Size = Config.LOOK_BLOOM.Size
bloom.Threshold = Config.LOOK_BLOOM.Threshold
-- Far blur: a soft blur far away hides where the loaded world ends (brother A). Near things stay sharp.
local farBlur = Lighting:FindFirstChild("LookFarBlur") :: DepthOfFieldEffect?
if farBlur == nil then
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "LookFarBlur"
	dof.NearIntensity = 0
	dof.FarIntensity = Config.LOOK_FAR_BLUR.FarIntensity
	dof.FocusDistance = Config.LOOK_FAR_BLUR.FocusDistance
	dof.InFocusRadius = Config.LOOK_FAR_BLUR.InFocusRadius
	dof.Parent = Lighting
end
local rays = ensure("SunRaysEffect", "LookSunRays") :: SunRaysEffect
rays.Intensity = Config.LOOK_SUNRAYS.Intensity
rays.Spread = Config.LOOK_SUNRAYS.Spread
-- Our own grade by name (RandomEvent adds its own "EventStormTint" on top).
local grade = Lighting:FindFirstChild("LookGrade") :: ColorCorrectionEffect?
if grade == nil then
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "LookGrade"
	cc.Parent = Lighting
	grade = cc
end
local lookGrade = grade :: ColorCorrectionEffect
atmosphere.Offset = 0.1
-- Sunny Bay coastal latitude (~26 deg N): angled sun arc for crisp, grounded shadows across day & golden hour.
Lighting.GeographicLatitude = 26
-- PBR SurfaceAppearance response floors (wet algae, rusted metal, dry weathered wood).
local PBR_DIFFUSE_DAY, PBR_DIFFUSE_NIGHT = 0.85, 0.65
local PBR_SPEC_DAY, PBR_SPEC_NIGHT, PBR_SPEC_DUSK_BOOST = 0.92, 0.78, 0.08
local BOUNCE_DAY = Color3.fromRGB(36, 54, 68)
local BOUNCE_DUSK = Color3.fromRGB(48, 36, 52)
local BOUNCE_NIGHT = Color3.fromRGB(8, 12, 24)
local baseShadowSoftness = 0.25

-- Keys a and b around time t (wrapping at 24), and how far t is from a to b.
local function around(t: number): (Key, Key, number)
	local n = #KEYS
	for i = 1, n do
		local a = KEYS[i]
		local b = KEYS[i % n + 1]
		local bt = if i == n then b.Time + 24 else b.Time
		local tt = if t < a.Time then t + 24 else t
		if tt >= a.Time and tt <= bt then
			local span = bt - a.Time
			return a, b, if span > 0 then (tt - a.Time) / span else 0
		end
	end
	return KEYS[1], KEYS[1], 0
end

local function lerp(a: number, b: number, f: number): number
	return a + (b - a) * f
end

local holdUntil = 0
local function eventActive(): boolean
	local kind = player:GetAttribute("ActiveEvent")
	if kind == "Fog" or kind == "Storm" then
		holdUntil = os.clock() + Config.LOOK_EVENT_HOLD
		return true
	end
	return os.clock() < holdUntil
end

-- Sky (Config.LOOK_SKY): more stars, a bigger moon, drifting Terrain clouds coloured by the hour.
local SKY = Config.LOOK_SKY
local sky = Lighting:FindFirstChildOfClass("Sky")
if sky == nil then
	sky = Instance.new("Sky")
	sky.Name = "LookSky"
	sky.Parent = Lighting
end
;(sky :: Sky).StarCount = SKY.Stars
;(sky :: Sky).MoonAngularSize = SKY.MoonSize
;(sky :: Sky).SunAngularSize = SKY.SunSize
;(sky :: Sky).CelestialBodiesShown = true
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
if clouds == nil then
	clouds = Instance.new("Clouds")
	clouds.Name = "LookClouds"
	clouds.Parent = workspace.Terrain
end
;(clouds :: Clouds).Cover = SKY.CloudCover
;(clouds :: Clouds).Density = SKY.CloudDensity

-- 0 by day, 1 at night, ramps at dawn (5.4 -> 7) and dusk (17.8 -> 19.6).
local function nightK(t: number): number
	if t >= 7 and t <= 17.8 then
		return 0
	elseif t > 17.8 and t < 19.6 then
		return (t - 17.8) / 1.8
	elseif t > 5.4 and t < 7 then
		return 1 - (t - 5.4) / 1.6
	end
	return 1
end
-- 1 at sunrise (6.3) and sunset (18.2), 0 away from them.
local function duskK(t: number): (number, number)
	return math.max(0, 1 - math.abs(t - 6.3) / 1), math.max(0, 1 - math.abs(t - 18.2) / 1.2)
end

-- Fog days (Config.FOG_DAY, workspace attribute FogDay): the air blends to thick, still grey fog and back.
local FOG = Config.FOG_DAY
local fogK = 0
local lastFogAt = os.clock()
local function stepFog()
	local now = os.clock()
	local dt = now - lastFogAt
	lastFogAt = now
	local want = if workspace:GetAttribute("FogDay") == true then 1 else 0
	fogK += math.clamp(want - fogK, -dt / FOG.BlendSeconds, dt / FOG.BlendSeconds)
end

local lastNight = 0 -- nightK of the hour apply() last drew (the cutscene night boost reads it)
local function apply()
	stepFog()
	-- a film can hold its own hour (CineOpening: the set's "HoldClock"), whatever the server's clock says
	local set = workspace:FindFirstChild("CutsceneSet")
	local held = set and set:GetAttribute("HoldClock")
	local clock = (if typeof(held) == "number" then held else Lighting.ClockTime) % 24
	local a, b, f = around(clock)
	local n = nightK(clock)
	lastNight = n
	local d1, d2 = duskK(clock)
	local dusk = math.max(d1, d2)
	local cloud = SKY.CloudDay:Lerp(SKY.CloudNight, n):Lerp(SKY.CloudDusk, dusk * 0.8)
	;(clouds :: Clouds).Color = cloud
	if Config.LOOK_TERRAIN_WATER then
		workspace.Terrain.WaterColor = Config.LOOK_WATER_COLOR:Lerp(SKY.NightWater, n)
	end
	-- Keep night dark & moody for survival tension even with PBR IBL enabled (cutscene() still lifts night cutscenes).
	local nightDim = lerp(1, 0.82, n)
	local amb = a.Ambient:Lerp(b.Ambient, f)
	local outAmb = a.Outdoor:Lerp(b.Outdoor, f)
	Lighting.Ambient = Color3.new(amb.R * nightDim, amb.G * nightDim, amb.B * nightDim)
	Lighting.OutdoorAmbient = Color3.new(outAmb.R * nightDim, outAmb.G * nightDim, outAmb.B * nightDim)
	Lighting.Brightness = lerp(a.Bright, b.Bright, f)
	Lighting.ColorShift_Top = a.Shift:Lerp(b.Shift, f)
	Lighting.ColorShift_Bottom = BOUNCE_DAY:Lerp(BOUNCE_NIGHT, n):Lerp(BOUNCE_DUSK, dusk * 0.75)
	Lighting.ExposureCompensation = lerp(a.Exposure, b.Exposure, f) - 0.12 * n
	Lighting.EnvironmentDiffuseScale = lerp(PBR_DIFFUSE_DAY, PBR_DIFFUSE_NIGHT, n)
	Lighting.EnvironmentSpecularScale = math.clamp(lerp(PBR_SPEC_DAY, PBR_SPEC_NIGHT, n) + dusk * PBR_SPEC_DUSK_BOOST, 0.75, 1.0)
	Lighting.ShadowSoftness = math.clamp(baseShadowSoftness + dusk * 0.08 + n * 0.12, 0.10, 0.45)
	atmosphere.Color = a.Air:Lerp(b.Air, f)
	atmosphere.Decay = a.Decay:Lerp(b.Decay, f)
	atmosphere.Glare = lerp(a.Glare, b.Glare, f)
	if not eventActive() then
		atmosphere.Density = lerp(lerp(a.Density, b.Density, f), FOG.Density, fogK)
		atmosphere.Haze = lerp(lerp(a.Haze, b.Haze, f), FOG.Haze, fogK)
		atmosphere.Color = atmosphere.Color:Lerp(FOG.Color, fogK)
		if Lighting:GetAttribute("CamUnderwater") == true then -- Underwater.client: see shapes above the surface
			atmosphere.Density *= Config.UNDERWATER.AirDensityK
		end
	end
	lookGrade.TintColor = a.Tint:Lerp(b.Tint, f)
	lookGrade.Saturation = lerp(a.Sat, b.Sat, f)
	lookGrade.Contrast = lerp(a.Contrast, b.Contrast, f)
end

-- Quality tiers ---------------------------------------------------------------------------------------------
local userSettings = UserSettings():GetService("UserGameSettings")
local tier = 2 -- 1 low, 2 mid, 3 high
local function setLeafShadows(tree: Instance)
	if not tree:IsA("Model") then
		return
	end
	local enabled = Config.LOOK_QUALITY[tier].LeafShadows == true
	for _, d in tree:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Leaves" then
			d.CastShadow = enabled
		end
	end
end

CollectionService:GetInstanceAddedSignal("LeafyTree"):Connect(setLeafShadows)

local function readTier()
	local level = userSettings.SavedQualityLevel.Value -- 0 = Automatic, 1..10
	tier = if level == 0 then 2 elseif level <= Config.LOOK_QUALITY_LOW then 1 elseif level >= Config.LOOK_QUALITY_HIGH then 3 else 2
	local q = Config.LOOK_QUALITY[tier]
	Lighting.GlobalShadows = q.Shadows
	baseShadowSoftness = q.ShadowSoftness
	Lighting.ShadowSoftness = q.ShadowSoftness
	for _, tree in CollectionService:GetTagged("LeafyTree") do
		setLeafShadows(tree)
	end
	bloom.Enabled = q.Bloom
	rays.Enabled = q.Bloom
	local blur = Lighting:FindFirstChild("LookFarBlur")
	if blur and blur:IsA("DepthOfFieldEffect") then
		blur.Enabled = q.FarBlur
	end
	if Config.LOOK_TERRAIN_WATER then
		workspace.Terrain.WaterWaveSize = q.WaveSize
		workspace.Terrain.WaterReflectance = q.Reflectance
	end
	workspace:SetAttribute("LookTier", tier) -- for tests
end
userSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(readTier)

-- Cutscene haze: blends in while a cutscene plays.
local cutHaze = 0
local moonPart: Part? = nil -- one soft moon light near the shot, only during night cutscenes
local function cutscene(dt: number)
	local want = if player:GetAttribute("InCutscene") ~= nil then 1 else 0
	cutHaze += math.clamp(want - cutHaze, -dt, dt)
	local blur = Lighting:FindFirstChild("LookFarBlur")
	if blur and blur:IsA("DepthOfFieldEffect") then
		local c = Config.LOOK_CUTSCENE_BLUR
		blur.FarIntensity = lerp(Config.LOOK_FAR_BLUR.FarIntensity, c.FarIntensity, cutHaze)
		blur.FocusDistance = lerp(Config.LOOK_FAR_BLUR.FocusDistance, c.FocusDistance, cutHaze)
		blur.InFocusRadius = lerp(Config.LOOK_FAR_BLUR.InFocusRadius, c.InFocusRadius, cutHaze)
		blur.NearIntensity = 0
		local focus = player:GetAttribute("CutsceneFocus") -- Cutscene.client: distance to what the shot looks at
		if typeof(focus) == "number" and cutHaze > 0 then
			blur.FocusDistance = focus
			blur.InFocusRadius = math.max(6, focus * Config.CUTSCENE_FOCUS_RADIUS)
			blur.FarIntensity = 0.55 * cutHaze
			blur.NearIntensity = 0.45 * cutHaze
		end
		if cutHaze > 0 then
			blur.Enabled = true
		end
	end
	if not eventActive() then
		atmosphere.Density += Config.LOOK_CUTSCENE_DENSITY * cutHaze
	end
	-- Night cutscene boost: apply() re-sets Lighting every tick, so this lift vanishes on its own when it ends/skips.
	local k = cutHaze * lastNight
	local B = Config.CUTSCENE_NIGHT_BOOST
	if k > 0.01 then
		Lighting.Ambient = Color3.new(math.min(1, Lighting.Ambient.R + B.Ambient.R * k), math.min(1, Lighting.Ambient.G + B.Ambient.G * k), math.min(1, Lighting.Ambient.B + B.Ambient.B * k))
		Lighting.OutdoorAmbient = Color3.new(math.min(1, Lighting.OutdoorAmbient.R + B.Outdoor.R * k), math.min(1, Lighting.OutdoorAmbient.G + B.Outdoor.G * k), math.min(1, Lighting.OutdoorAmbient.B + B.Outdoor.B * k))
		Lighting.ExposureCompensation += B.Exposure * k
		Lighting.Brightness += B.Brightness * k
		local cam = workspace.CurrentCamera
		if not moonPart then
			local part = Instance.new("Part")
			part.Name = "CutsceneMoonLight"
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Transparency, part.Size = 1, Vector3.new(0.2, 0.2, 0.2)
			local light = Instance.new("PointLight")
			light.Shadows = false
			light.Color = B.LightColor
			light.Range = B.LightRange
			light.Parent = part
			part.Parent = cam
			moonPart = part
		end
		local mp = moonPart :: Part
		local focus = player:GetAttribute("CutsceneFocus")
		local dist = if typeof(focus) == "number" then math.clamp(focus, 4, 60) else 20
		mp.CFrame = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * dist * 0.6 + Vector3.new(0, B.LightUp, 0))
		local light = mp:FindFirstChildOfClass("PointLight")
		if light then
			light.Brightness = B.LightBrightness * k
		end
	elseif moonPart then
		moonPart:Destroy()
		moonPart = nil
	end
end

apply()
local acc = 0
RunService.Heartbeat:Connect(function(dt: number)
	acc += dt
	if acc < 0.1 then -- 10 updates a second is plenty for a slow sky
		return
	end
	apply()
	cutscene(acc)
	acc = 0
end)

-- Terrain water band (local). Terrain.Water* are display properties; FillBlock here only changes this client.
if Config.LOOK_TERRAIN_WATER then
	local terrain = workspace.Terrain
	terrain.WaterColor = Config.LOOK_WATER_COLOR
	terrain.WaterWaveSpeed = Config.LOOK_WATER_WAVE_SPEED
	terrain.WaterTransparency = Config.LOOK_WATER_TRANSPARENCY
	-- The water itself is real terrain from the server now (SeaService: swimmable everywhere); only its look is set here.
end
readTier()

-- Night fear cues (Config.NIGHT_MOOD, 2026-12-14 "scary night feel"): night only, local only, cheap.
-- A quiet far-off sound in a random direction every 25-60 s; a distant lightning flicker every 60-120 s (not in LiteMode).
do
	local M = Config.NIGHT_MOOD
	local rng = Random.new()
	local nextSound = os.clock() + rng:NextNumber(M.SoundEvery[1], M.SoundEvery[2])
	local nextFlash = os.clock() + rng:NextNumber(M.FlashEvery[1], M.FlashEvery[2])
	local function flash()
		local base = Lighting.ExposureCompensation
		for i = 1, if rng:NextNumber() < M.FlashTwice then 2 else 1 do
			Lighting.ExposureCompensation = base + M.FlashExposure
			Lighting.Brightness += M.FlashBrightness
			task.wait(M.FlashSeconds)
			apply() -- back to the normal look
			task.wait(0.08)
		end
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			if lastNight < 0.9 or player:GetAttribute("InCutscene") ~= nil then
				nextSound = math.max(nextSound, now + M.SoundEvery[1])
				nextFlash = math.max(nextFlash, now + M.FlashEvery[1])
				continue
			end
			local cam = workspace.CurrentCamera
			if now >= nextSound and cam then
				nextSound = now + rng:NextNumber(M.SoundEvery[1], M.SoundEvery[2])
				local a = rng:NextNumber(0, math.pi * 2)
				local p = Instance.new("Part")
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
				p.Size = Vector3.new(0.2, 0.2, 0.2)
				p.Position = cam.CFrame.Position + Vector3.new(math.cos(a) * M.Far, 0, math.sin(a) * M.Far)
				local s = Instance.new("Sound")
				s.SoundId = M.Sounds[rng:NextInteger(1, #M.Sounds)]
				s.Volume = M.Volume
				s.RollOffMinDistance, s.RollOffMaxDistance = M.RollOff[1], M.RollOff[2]
				s.PlaybackSpeed = rng:NextNumber(0.7, 0.9) -- lower and stranger
				s.Parent = p
				p.Parent = workspace
				s:Play()
				task.delay(12, function() p:Destroy() end)
			end
			if now >= nextFlash then
				nextFlash = now + rng:NextNumber(M.FlashEvery[1], M.FlashEvery[2])
				if workspace:GetAttribute("LiteMode") ~= true then
					task.spawn(flash)
				end
			end
		end
	end)
end
