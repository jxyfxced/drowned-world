--!strict
-- How it looks under the sea (brother A 2026-12-10: "water seems too light blue outside and too dark inside, also
-- improve underwater look, try learning from popular underwater games"). What the underwater hits do: a teal
-- colour grade instead of flat blue, sun shafts slanting down from the surface, specks drifting in the water, a
-- slight soft focus, and nights that are dim but never black. Only while the camera is below the water surface.
-- Tunables: Config.UNDERWATER. Display only.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local U = Config.UNDERWATER
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "UnderwaterGrade"
grade.Enabled = false
grade.Parent = Lighting
local blur = Instance.new("BlurEffect")
blur.Name = "UnderwaterBlur"
blur.Size = U.Blur
blur.Enabled = false
blur.Parent = Lighting

-- Everything that follows the camera lives in one folder that is hidden above water.
local folder = Instance.new("Folder")
folder.Name = "UnderwaterFx"
local anchor = Instance.new("Part")
anchor.Name = "Specks"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.new(40, 24, 40)
anchor.Parent = folder
local specks = Instance.new("ParticleEmitter")
specks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
specks.Color = ColorSequence.new(Color3.fromRGB(220, 250, 255))
specks.Size = NumberSequence.new(0.12)
specks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
specks.Lifetime = NumberRange.new(4, 7)
specks.Rate = 30
specks.Speed = NumberRange.new(0.3, 0.9)
specks.SpreadAngle = Vector2.new(180, 180)
specks.Acceleration = Vector3.new(0, 0.15, 0)
specks.LightEmission = 0.4
specks.Shape = Enum.ParticleEmitterShape.Box
specks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
specks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
specks.Parent = anchor

-- Sun shafts: tall thin glowing slabs, slanted like light through waves, swaying slowly.
local shafts: { { part: Part, off: Vector3, phase: number } } = {}
local rng = Random.new(7)
for i = 1, U.Shafts do
	local s = Instance.new("Part")
	s.Name = "Shaft"
	s.Anchored = true
	s.CanCollide = false
	s.CanQuery = false
	s.CanTouch = false
	s.CastShadow = false
	s.Material = Enum.Material.Neon
	s.Color = Color3.fromRGB(210, 250, 255)
	s.Size = Vector3.new(rng:NextNumber(0.8, 2.2), 60, 0.1)
	s.Transparency = 0.96
	s.Parent = folder
	local a = (i / U.Shafts) * math.pi * 2
	table.insert(shafts, { part = s, off = Vector3.new(math.cos(a) * rng:NextNumber(10, 26), 0, math.sin(a) * rng:NextNumber(10, 26)), phase = rng:NextNumber(0, 6.28) })
end

local under = false
local function setUnder(on: boolean)
	if on == under then
		return
	end
	under = on
	grade.Enabled = on
	blur.Enabled = on
	-- 2026-12-13 (phone "glitching" at the water line): the folder stays in the world; only its looks switch, so a
	-- camera bobbing through the surface no longer adds and removes parts every frame
	specks.Enabled = on
	Lighting:SetAttribute("CamUnderwater", on) -- Look.client thins the air while this is set
	if not on then
		workspace.Terrain.WaterTransparency = Config.LOOK_WATER_TRANSPARENCY
		workspace.Terrain.WaterReflectance = Config.LOOK_WATER_REFLECTANCE or 0.4
		blur.Size = U.Blur
		for _, sh in shafts do
			sh.part.Transparency = 1
		end
	end
end
folder.Parent = workspace
specks.Enabled = false
for _, sh in shafts do
	sh.part.Transparency = 1
end

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local cam = camera.CFrame.Position
	-- a small band round the water line (on below, off above) so the look doesn't flicker as the camera bobs through
	setUnder(if under then cam.Y < SURFACE + 0.4 else cam.Y < SURFACE - 0.3)
	if not under then
		return
	end
	local t = os.clock()
	local clock = Lighting.ClockTime % 24
	local night = clock >= 18.7 or clock < 5.6
	local algae = math.clamp(math.noise(cam.X * 0.004, cam.Z * 0.004, 17) * 0.9 + 0.35, 0, 1)
	local lookUp = math.clamp(camera.CFrame.LookVector.Y, 0, 1)
	local baseTint = if night then U.NightTint else U.Tint
	grade.TintColor = baseTint:Lerp(Color3.fromRGB(196, 212, 138), if night then algae * 0.22 else algae * 0.42) -- golden sunlit kelp forest sheen (no neon green!)
	grade.Brightness = if night then U.NightBrightness else (U.DayBrightness + (1 - algae) * 0.04)
	grade.Saturation = U.Saturation
	local wob = math.sin(t * U.RippleHz * 6.283) * U.Ripple
	grade.Brightness += wob
	grade.Contrast = U.Contrast + wob
	blur.Size = U.Blur + algae * 0.7
	local baseTrans = if night then U.NightWaterTransparency else U.WaterTransparency
	workspace.Terrain.WaterTransparency = math.clamp(baseTrans - algae * 0.10 + lookUp * 0.14, 0.25, 0.88)
	workspace.Terrain.WaterReflectance = math.clamp(0.4 + lookUp * 0.55, 0, 1)
	anchor.Position = cam
	-- Sunbeam god-ray shafts angling vividly down through shallow coral reefs, kelp forests & Atlantis!
	for _, sh in shafts do
		local sway = math.sin(t * 0.35 + sh.phase) * 5
		local top = Vector3.new(cam.X + sh.off.X, SURFACE - 0.5, cam.Z + sh.off.Z)
		sh.part.CFrame = CFrame.new(top) * CFrame.Angles(0, sh.phase, math.rad(14 + sway)) * CFrame.new(0, -30, 0)
		sh.part.Transparency = if night then 1 else math.clamp(0.86 + algae * 0.05 + math.sin(t * 0.6 + sh.phase) * 0.03, 0.82, 0.96)
	end
end)
