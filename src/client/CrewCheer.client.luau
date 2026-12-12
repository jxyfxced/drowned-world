--!strict
-- "Crew up!" (brother A 2026-12-12: "an animation when people do become on the same crew team after both accepting in
-- lobby and in game"). CrewService fires CrewRequest "Crewed" (inviter, joiner) to everyone the moment both said yes,
-- on the Dock or at sea. On each of the two: a confetti + sparkle burst (one Emit, light on phones) and a chime;
-- your own character does the cheer pose (Roblox's default Cheer emote, which replicates); the two of you also see a
-- big "🤝 CREW!" for a moment. Looks only: the server already made the crew. Config.CREW_INVITES.CheerSeconds.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local player = Players.LocalPlayer
local crewRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CrewRequest") :: RemoteEvent
local SECONDS = Config.CREW_INVITES.CheerSeconds
local CHEER_ANIM = "rbxassetid://507770677" -- Roblox's default Cheer (Config.EMOTES "Cheer")
local COLORS = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 210, 60), Color3.fromRGB(90, 220, 120),
	Color3.fromRGB(80, 170, 255), Color3.fromRGB(220, 120, 255),
}

local function burst(character: Model?)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(0, 2.5, 0)
	at.Parent = root
	local confetti = Instance.new("ParticleEmitter")
	confetti.Enabled = false
	confetti.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	local keys = {}
	for i, c in COLORS do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#COLORS - 1), c))
	end
	confetti.Color = ColorSequence.new(keys)
	confetti.Size = NumberSequence.new(0.35, 0.15)
	confetti.Lifetime = NumberRange.new(1, 1.6)
	confetti.Speed = NumberRange.new(14, 22)
	confetti.SpreadAngle = Vector2.new(60, 60)
	confetti.Acceleration = Vector3.new(0, -30, 0)
	confetti.Rotation = NumberRange.new(0, 360)
	confetti.RotSpeed = NumberRange.new(-300, 300)
	confetti.LightEmission = 0.4
	confetti.Parent = at
	confetti:Emit(36)
	local stars = Instance.new("Sparkles")
	stars.SparkleColor = Color3.fromRGB(255, 230, 120)
	stars.Parent = root
	Debris:AddItem(stars, SECONDS)
	Debris:AddItem(at, 2.5)
	Audio.Play("LevelUp", root.Position)
end

local function cheer()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = CHEER_ANIM
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(anim)
	end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.1)
		task.delay(SECONDS, function()
			track:Stop(0.3)
		end)
	end
end

local function banner(otherName: string)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CrewCheer"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = player:WaitForChild("PlayerGui")
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.3)
	label.Size = UDim2.fromOffset(420, 90)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 230, 90)
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromRGB(24, 22, 28)
	label.Text = `🤝 CREW! {otherName}`
	label.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = label
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(SECONDS - 0.4, function()
		TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(gui, SECONDS + 0.2)
end

crewRequest.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action ~= "Crewed" or typeof(a) ~= "number" or typeof(b) ~= "number" then
		return
	end
	local one, two = Players:GetPlayerByUserId(a), Players:GetPlayerByUserId(b)
	for _, p in { one, two } do
		if p then
			burst(p.Character)
		end
	end
	if player.UserId == a or player.UserId == b then
		cheer()
		local other = if player.UserId == a then two else one
		banner(if other then other.DisplayName else "")
	end
end)
