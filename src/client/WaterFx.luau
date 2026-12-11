--!strict
-- Water splashes for this screen (brother A 2026-12-11: "i want bits of water to splash, hard splashes gets a little
-- water on screen that wipes off automatically not by player").
--   WaterFx.Splash(at, power) : water droplets fly up and fall back at `at` (power 0..1: a fish jump ~0.15, jumping
--     off the raft ~0.3, a boat crash or a dive from a roof ~1). A hard splash (Config.WATER_FX.HardAt) close to the
--     camera also wets the screen.
--   WaterFx.Wet(power) : drops on the screen that run down and fade by themselves (nothing to tap).
-- Cheap on phones: one attachment on the terrain with two emitters (world-space particles, so it is reused), and at
-- most MaxDrops small picture labels; no full-screen layer (that was the nightfall lag on phones).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.WATER_FX

local DROPLET = "rbxassetid://96442731133241" -- a chunky light-blue teardrop (A-AI, drawn for this)
local LENS_DROP = "rbxassetid://106346832479202" -- a round water bead on glass
local LENS_DRIP = "rbxassetid://86011286871790" -- a bead with the wet trail it leaves running down

local WaterFx = {}

-- Droplets -----------------------------------------------------------------------------------------------------------

local holder: Attachment? = nil
local bits: ParticleEmitter? = nil
local mist: ParticleEmitter? = nil

local function emitters(): (Attachment, ParticleEmitter, ParticleEmitter)
	if holder and holder.Parent and bits and mist then
		return holder, bits, mist
	end
	local a = Instance.new("Attachment")
	a.Name = "WaterFx"
	a.Parent = workspace.Terrain
	local b = Instance.new("ParticleEmitter")
	b.Name = "Bits"
	b.Texture = DROPLET
	b.Orientation = Enum.ParticleOrientation.VelocityParallel -- the drops point the way they fly
	b.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 240, 255))
	b.LightEmission = 0.15
	b.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 0.15) })
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) })
	b.Lifetime = NumberRange.new(0.55, 0.95)
	b.SpreadAngle = Vector2.new(32, 32)
	b.Acceleration = Vector3.new(0, -70, 0)
	b.EmissionDirection = Enum.NormalId.Top
	b.Rate = 0
	b.Parent = a
	local m = Instance.new("ParticleEmitter")
	m.Name = "Mist"
	m.Texture = "rbxasset://textures/particles/smoke_main.dds"
	m.Color = ColorSequence.new(Color3.fromRGB(240, 250, 255))
	m.LightEmission = 0.2
	m.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	m.Lifetime = NumberRange.new(0.4, 0.7)
	m.SpreadAngle = Vector2.new(60, 60)
	m.Acceleration = Vector3.new(0, -12, 0)
	m.Rotation = NumberRange.new(0, 360)
	m.EmissionDirection = Enum.NormalId.Top
	m.Rate = 0
	m.Parent = a
	holder, bits, mist = a, b, m
	return a, b, m
end

-- Screen drops -------------------------------------------------------------------------------------------------------

local gui: ScreenGui? = nil
local live = 0
local lastWet = -math.huge

local function screen(): ScreenGui?
	if gui and gui.Parent then
		return gui
	end
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local g = Instance.new("ScreenGui")
	g.Name = "WaterDrops"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = -5 -- under the HUD: buttons stay clear and tappable
	g.Parent = pg
	gui = g
	return g
end

local function drop(g: ScreenGui, power: number)
	live += 1
	local view = g.AbsoluteSize
	local short = math.min(view.X, view.Y)
	local big = math.random() < 0.35 + 0.3 * power
	local runs = math.random() < 0.55 -- some run down leaving a trail, some just sit and dry
	local w = short * (if big then 0.055 + math.random() * 0.04 else 0.025 + math.random() * 0.025)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Image = if runs then LENS_DRIP else LENS_DROP
	img.AnchorPoint = Vector2.new(0.5, 1)
	-- mostly around the edges and the bottom, like spray hitting a lens, never a full cover
	local x = if math.random() < 0.5 then math.random() * 0.3 else 0.7 + math.random() * 0.3
	if math.random() < 0.3 then
		x = 0.3 + math.random() * 0.4
	end
	local y = 0.15 + math.random() * 0.8
	local size = if runs then UDim2.fromOffset(w, w * 3) else UDim2.fromOffset(w, w)
	img.Position = UDim2.fromScale(x, y)
	img.Size = UDim2.fromOffset(size.X.Offset * 0.5, size.Y.Offset * 0.5)
	img.ImageTransparency = 0.05
	img.Parent = g
	local life = C.DropLife.Min + math.random() * (C.DropLife.Max - C.DropLife.Min)
	-- splat in, then run down (or sit) and dry up
	TweenService:Create(img, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = size }):Play()
	local slide = if runs then 0.06 + math.random() * 0.14 else 0.01
	local tw = TweenService:Create(img, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.fromScale(x, y + slide),
		ImageTransparency = 1,
		Size = if runs then UDim2.fromOffset(w * 0.8, w * 3.6) else UDim2.fromOffset(w * 0.85, w * 0.85),
	})
	task.delay(0.09, function()
		tw:Play()
	end)
	task.delay(life + 0.15, function()
		img:Destroy()
		live -= 1
	end)
end

function WaterFx.Wet(power: number)
	local now = os.clock()
	if now - lastWet < C.Cooldown then
		return
	end
	lastWet = now
	local g = screen()
	if not g then
		return
	end
	local n = math.floor(3 + 6 * math.clamp(power, 0, 1))
	for _ = 1, math.min(n, C.MaxDrops - live) do
		drop(g, power)
	end
end

function WaterFx.Splash(at: Vector3, power: number)
	power = math.clamp(power, 0, 1)
	local camera = workspace.CurrentCamera
	local a, b, m = emitters()
	a.WorldPosition = at
	local share = if workspace:GetAttribute("LiteMode") then 0.5 else 1
	b.Speed = NumberRange.new(10 + 14 * power, 18 + 26 * power)
	b:Emit(math.floor((C.Droplets.Min + C.Droplets.PerPower * power) * share))
	if power > 0.3 then
		local s = 1.5 + 3 * power
		m.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.5), NumberSequenceKeypoint.new(1, s) })
		m.Speed = NumberRange.new(4, 6 + 8 * power)
		m:Emit(math.floor((4 + 10 * power) * share))
	end
	if power >= C.HardAt and camera and (camera.CFrame.Position - at).Magnitude <= C.Reach + C.ReachPerPower * power then
		WaterFx.Wet(power)
	end
end

return WaterFx
