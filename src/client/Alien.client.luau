--!strict
-- The Deep Lights (AlienService). A glowing saucer cue at the screen edge on its side when one comes for your raft
-- (EdgeWarn; turns red with a red pulse when it starts down: brother A 2026-12-11, no text banners mid-screen); while
-- its core is red and low ("Dip")
-- and in reach, V / a weapon click / the phone Hit button hits it (HudBus "AlienNear" -> MobileHud's Hit picks
-- "AlienHit"). The server checks range, state and cooldown and does the damage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Alien") :: RemoteEvent
local folder = workspace:WaitForChild("Aliens")
local A = Config.ALIENS

-- The reward line when it is driven off (a reward, not a warning: stays a short line near the top).
local gui = Instance.new("ScreenGui")
gui.Name = "AlienBanner"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")
local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 120)
banner.Size = UDim2.fromOffset(460, 44)
banner.BackgroundTransparency = 1
banner.Font = Enum.Font.LuckiestGuy
banner.TextScaled = true
banner.TextColor3 = Color3.fromRGB(110, 240, 255)
banner.TextStrokeTransparency = 0
banner.Visible = false
banner.Parent = gui

local function flash(text: string, seconds: number)
	banner.Text = text
	banner.Visible = true
	banner.TextTransparency = 0
	task.delay(seconds, function()
		if banner.Text == text then
			TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
			task.wait(0.6)
			if banner.Text == text then
				banner.Visible = false
			end
		end
	end)
end

local function rootOf(): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function target(): Model?
	local root = rootOf()
	if not root then
		return nil
	end
	for _, m in folder:GetChildren() do
		local core = m:FindFirstChild("Core")
		if m:IsA("Model") and m:GetAttribute("State") == "Dip" and core and core:IsA("BasePart")
			and (core.Position - root.Position).Magnitude <= A.HitRange then
			return m
		end
	end
	return nil
end

local function hit()
	local t = target()
	if t then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		remote:FireServer("Hit", t)
	end
end

local CYAN = Color3.fromRGB(110, 240, 255)
local RED = Color3.fromRGB(255, 60, 60)
local function saucerCue(m: Model, color: Color3, seconds: number, fresh: boolean)
	EdgeWarn.Show("Alien", {
		icon = "🛸",
		color = color,
		at = function(): Vector3?
			if not m.Parent then
				return nil
			end
			local core = m:FindFirstChild("Core")
			return if core and core:IsA("BasePart") then core.Position else m:GetPivot().Position
		end,
		pulse = color,
		sound = if fresh then "Alarm" else nil,
		seconds = seconds,
	})
end

local wasNear = false
local lastTell: Model? = nil
RunService.Heartbeat:Connect(function()
	local near = target() ~= nil
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("AlienNear", near)
	end
	-- the red tell: a warning line the first frame it turns red
	for _, m in folder:GetChildren() do
		if m:GetAttribute("State") == "Tell" and lastTell ~= m then
			lastTell = m
			if m:IsA("Model") then
				saucerCue(m, RED, 3, false)
			end
		elseif m:GetAttribute("State") ~= "Tell" and lastTell == m then
			lastTell = nil
		end
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		hit()
	end
end)
HudBus.RegisterAction("AlienHit", function(down: boolean)
	if down then
		hit()
	end
end)

remote.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Arrive" then
		if typeof(a) == "Instance" and a:IsA("Model") then
			saucerCue(a, CYAN, 5, true)
		end
	elseif action == "Hit" and a == true and b == "beaten" then
		EdgeWarn.Hide("Alien")
		flash(`👽 Driven off! +{A.Coins} 💰`, 3)
	end
end)
