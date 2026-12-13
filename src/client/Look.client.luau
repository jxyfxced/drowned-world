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

local function apply()
	stepFog()
	-- a film can hold its own hour (CineOpening: the set's "HoldClock"), whatever the server's clock says
	local set = workspace:FindFirstChild("CutsceneSet")
	local held = set and set:GetAttribute("HoldClock")
	local clock = (if typeof(held) == "number" then held else Lighting.ClockTime) % 24
	local a, b, f = around(clock)
	local n = nightK(clock)
	local d1, d2 = duskK(clock)
	local cloud = SKY.CloudDay:Lerp(SKY.CloudNight, n):Lerp(SKY.CloudDusk, math.max(d1, d2) * 0.8)
	;(clouds :: Clouds).Color = cloud
	if Config.LOOK_TERRAIN_WATER then
		workspace.Terrain.WaterColor = Config.LOOK_WATER_COLOR:Lerp(SKY.NightWater, n)
	end
	Lighting.Ambient = a.Ambient:Lerp(b.Ambient, f)
	Lighting.OutdoorAmbient = a.Outdoor:Lerp(b.Outdoor, f)
	Lighting.Brightness = lerp(a.Bright, b.Bright, f)
	Lighting.ColorShift_Top = a.Shift:Lerp(b.Shift, f)
	Lighting.ExposureCompensation = lerp(a.Exposure, b.Exposure, f)
	atmosphere.Color = a.Air:Lerp(b.Air, f)
	atmosphere.Decay = a.Decay:Lerp(b.Decay, f)
	atmosphere.Glare = lerp(a.Glare, b.Glare, f)
	if not eventActive() then
		atmosphere.Density = lerp(lerp(a.Density, b.Density, f), FOG.Density, fogK)
		atmosphere.Haze = lerp(lerp(a.Haze, b.Haze, f), FOG.Haze, fogK)
		atmosphere.Color = atmosphere.Color:Lerp(FOG.Color, fogK)
	end
	lookGrade.TintColor = a.Tint:Lerp(b.Tint, f)
	lookGrade.Saturation = lerp(a.Sat, b.Sat, f)
	lookGrade.Contrast = lerp(a.Contrast, b.Contrast, f)
end

-- Quality tiers ---------------------------------------------------------------------------------------------
local userSettings = UserSettings():GetService("UserGameSettings")
local tier = 2 -- 1 low, 2 mid, 3 high
local function readTier()
	local level = userSettings.SavedQualityLevel.Value -- 0 = Automatic, 1..10
	tier = if level == 0 then 2 elseif level <= Config.LOOK_QUALITY_LOW then 1 elseif level >= Config.LOOK_QUALITY_HIGH then 3 else 2
	local q = Config.LOOK_QUALITY[tier]
	Lighting.GlobalShadows = q.Shadows
	Lighting.ShadowSoftness = q.ShadowSoftness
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
