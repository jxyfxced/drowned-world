--!strict
-- A chest opening you can see (brother A 2026-12-12: "I want an animation when opening chests."). When a chest in
-- workspace.Chests turns Open (ChestService decides), the lid swings up on its back hinge with a little bounce, a
-- burst of gold sparkles and a flash of light pop out, with a creak then a chime. The one who opened it leans back
-- and lifts (the Craft clip, hands busy at the chest). Only the look: the server already gave the coins, and its own
-- lid follows once the swing is done (Config.CHEST_LID_SECONDS).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))

local player = Players.LocalPlayer
local SEE_DISTANCE = 160 -- farther away the swing isn't worth drawing (the server lid still ends up open)

local function sparkle(at: CFrame, color: Color3, big: boolean)
	local p = Instance.new("Part")
	p.Name = "ChestSparkle"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = at
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 235, 140), color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0, 0.6)
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(8, 14)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -14, 0)
	e.Rate = 0
	e.Parent = p
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = if big then 16 else 12
	light.Brightness = 4
	light.Parent = p
	p.Parent = workspace
	e:Emit(if big then 28 else 18)
	TweenService:Create(light, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	task.delay(1.4, function()
		p:Destroy()
	end)
end

local function swing(chest: Model)
	local lid = chest:FindFirstChild("Lid") :: BasePart?
	local base = chest:FindFirstChild("Base") :: BasePart?
	if not lid or not base then
		return
	end
	if chest:GetAttribute("OpenedBy") == player.UserId then
		ActionAnims.Play("Craft", 1.4)
		task.delay(0.15, ActionAnims.LeanBack, 12)
	end
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - base.Position).Magnitude > SEE_DISTANCE then
		return
	end
	local closed = base.CFrame * CFrame.new(0, base.Size.Y / 2 + lid.Size.Y / 2, 0)
	local hinge = base.CFrame * CFrame.new(0, base.Size.Y / 2, base.Size.Z / 2)
	local offset = hinge:ToObjectSpace(closed)
	lid.CFrame = closed
	Audio.Play("Creak", base.Position, 1.1)
	-- The hinge angle as a value we tween, so the lid turns round its back edge (a plain CFrame tween would slide).
	local angle = Instance.new("NumberValue")
	angle.Value = 0
	angle.Changed:Connect(function(a: number)
		if chest:GetAttribute("Open") == true and lid.Parent then
			lid.CFrame = hinge * CFrame.Angles(math.rad(-a), 0, 0) * offset
		end
	end)
	local t = TweenService:Create(angle, TweenInfo.new(Config.CHEST_LID_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 100 })
	t:Play()
	local tier = (Config.CHEST_TIERS :: any)[chest:GetAttribute("Tier")]
	local color: Color3 = if tier and typeof(tier.Glow) == "Color3" then tier.Glow else Color3.fromRGB(255, 210, 80)
	task.delay(Config.CHEST_LID_SECONDS * 0.45, function()
		if base.Parent then
			sparkle(base.CFrame * CFrame.new(0, base.Size.Y / 2 + 0.5, 0), color, chest:GetAttribute("Tier") == "Safe")
			Audio.Play("Sparkle", base.Position)
		end
	end)
	t.Completed:Connect(function()
		angle:Destroy()
	end)
end

local function watch(chest: Instance)
	if not chest:IsA("Model") then
		return
	end
	chest:GetAttributeChangedSignal("Open"):Connect(function()
		if chest:GetAttribute("Open") == true then
			swing(chest)
		end
	end)
end

task.spawn(function()
	local folder = workspace:WaitForChild("Chests", 60)
	if not folder then
		return
	end
	folder.ChildAdded:Connect(watch)
	for _, c in folder:GetChildren() do
		watch(c)
	end
end)
