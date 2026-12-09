--!strict
-- Look pass (docs/art-style.md), client display only: nothing here is sent to the server or decides anything.
-- 1. Blends Config.LOOK_KEYS by Lighting.ClockTime (the server's DayCycleService sets it) into Lighting, an
--    Atmosphere, Bloom, SunRays and a ColorCorrection "LookGrade": hazy sunny days, big orange/pink dusk,
--    dark-blue (never black) nights.
-- 2. Fills a band of real Terrain water (deep blue, waves) around the raft lane, local to this player.
-- RandomEvent.client tweens the Atmosphere during Fog/Storm; while an event runs (Player attribute "ActiveEvent")
-- and for LOOK_EVENT_HOLD seconds after, this script leaves Atmosphere density/haze alone.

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

local function apply()
	local a, b, f = around(Lighting.ClockTime % 24)
	Lighting.Ambient = a.Ambient:Lerp(b.Ambient, f)
	Lighting.OutdoorAmbient = a.Outdoor:Lerp(b.Outdoor, f)
	Lighting.Brightness = lerp(a.Bright, b.Bright, f)
	Lighting.ColorShift_Top = a.Shift:Lerp(b.Shift, f)
	Lighting.ExposureCompensation = lerp(a.Exposure, b.Exposure, f)
	atmosphere.Color = a.Air:Lerp(b.Air, f)
	atmosphere.Decay = a.Decay:Lerp(b.Decay, f)
	atmosphere.Glare = lerp(a.Glare, b.Glare, f)
	if not eventActive() then
		atmosphere.Density = lerp(a.Density, b.Density, f)
		atmosphere.Haze = lerp(a.Haze, b.Haze, f)
	end
	lookGrade.TintColor = a.Tint:Lerp(b.Tint, f)
	lookGrade.Saturation = lerp(a.Sat, b.Sat, f)
	lookGrade.Contrast = lerp(a.Contrast, b.Contrast, f)
end

apply()
local acc = 0
RunService.Heartbeat:Connect(function(dt: number)
	acc += dt
	if acc < 0.1 then -- 10 updates a second is plenty for a slow sky
		return
	end
	acc = 0
	apply()
end)

-- Terrain water band (local). Terrain.Water* are display properties; FillBlock here only changes this client.
if Config.LOOK_TERRAIN_WATER then
	local terrain = workspace.Terrain
	terrain.WaterColor = Config.LOOK_WATER_COLOR
	terrain.WaterWaveSize = Config.LOOK_WATER_WAVE_SIZE
	terrain.WaterWaveSpeed = Config.LOOK_WATER_WAVE_SPEED
	terrain.WaterTransparency = Config.LOOK_WATER_TRANSPARENCY
	terrain.WaterReflectance = Config.LOOK_WATER_REFLECTANCE
	local surface = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local depth = Config.LOOK_WATER_DEPTH
	local x0, x1 = Config.LOOK_WATER_X[1], Config.LOOK_WATER_X[2]
	local halfZ = Config.LOOK_WATER_HALF_Z
	-- Fill in strips so one call never gets too big.
	local STRIP = 512
	task.spawn(function()
		local x = x0
		while x < x1 do
			local w = math.min(STRIP, x1 - x)
			terrain:FillBlock(
				CFrame.new(x + w / 2, surface - depth / 2, 0),
				Vector3.new(w, depth, halfZ * 2),
				Enum.Material.Water
			)
			x += w
			task.wait()
		end
		workspace:SetAttribute("LookWaterReady", true)
	end)
end
