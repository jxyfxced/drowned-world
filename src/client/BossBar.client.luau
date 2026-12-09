--!strict
-- Boss bar (A-AI, 2026-12-09; brother A: boss name + health with the damage going down, difficulty small in the
-- top-right corner only when you are by the boss, no backgrounds except the health bar).
-- Any boss model the server tags "BossBar" (BossService landmark, HoodBossService's Big Sal) with attributes
-- BossName, Health, MaxHealth, Difficulty (1-3), RaftName, BossActive (true while the fight runs).
-- Only your crew raft's boss shows. Read-only: the server owns every number here.
-- The numbers "204 / 240" sit in the bar (health now / starting health). Phase = 2 (a boss that came back after its
-- health hit 0) turns the bar orange; it fills back up as the boss regenerates.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local gui = Instance.new("ScreenGui")
gui.Name = "BossBar"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local WIDTH = 380
local holder = Instance.new("Frame")
holder.Name = "Holder"
holder.AnchorPoint = Vector2.new(0.5, 0)
holder.Position = UDim2.new(0.5, 0, 0, Config.BOSS_BAR_TOP)
holder.Size = UDim2.fromOffset(WIDTH, 52)
holder.BackgroundTransparency = 1
holder.Visible = false
holder.Parent = gui

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, 0, 0, 26)
title.BackgroundTransparency = 1
title.Font = Enum.Font.FredokaOne
title.TextSize = 24
title.TextColor3 = Color3.fromRGB(255, 240, 210)
title.TextStrokeColor3 = Color3.fromRGB(40, 20, 10)
title.TextStrokeTransparency = 0.3
title.Parent = holder

local track = Instance.new("Frame") -- the bar itself keeps a background (brother A: "except health bars")
track.Name = "Track"
track.Position = UDim2.fromOffset(0, 30)
track.Size = UDim2.new(1, 0, 0, 20)
track.BackgroundColor3 = Color3.fromRGB(30, 20, 24)
track.BackgroundTransparency = 0.2
track.ClipsDescendants = true
track.Parent = holder
local tc = Instance.new("UICorner")
tc.CornerRadius = UDim.new(1, 0)
tc.Parent = track
local ts = Instance.new("UIStroke")
ts.Color = Color3.fromRGB(255, 255, 255)
ts.Transparency = 0.5
ts.Thickness = 1.5
ts.Parent = track

local chip = Instance.new("Frame") -- the damage you just did: white, slides down after the red
chip.Name = "Chip"
chip.Size = UDim2.fromScale(1, 1)
chip.BackgroundColor3 = Color3.fromRGB(255, 250, 230)
chip.BorderSizePixel = 0
chip.Parent = track
local cc = tc:Clone()
cc.Parent = chip
local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.new(1, 1, 1) -- white: the gradient below gives the colour (red, or orange in phase 2)
fill.BorderSizePixel = 0
fill.Parent = track
local fc = tc:Clone()
fc.Parent = fill
local grad = Instance.new("UIGradient")
grad.Color = ColorSequence.new(Color3.fromRGB(255, 120, 90), Color3.fromRGB(220, 40, 60)) -- RED below
grad.Rotation = 90
grad.Parent = fill

local numbers = Instance.new("TextLabel") -- health now / starting health, on top of the bar
numbers.Name = "Numbers"
numbers.Size = UDim2.fromScale(1, 1)
numbers.BackgroundTransparency = 1
numbers.Font = Enum.Font.GothamBold
numbers.TextSize = 14
numbers.TextColor3 = Color3.fromRGB(255, 255, 255)
numbers.TextStrokeColor3 = Color3.fromRGB(30, 10, 10)
numbers.TextStrokeTransparency = 0.25
numbers.ZIndex = 3
numbers.Parent = track

local RED = ColorSequence.new(Color3.fromRGB(255, 120, 90), Color3.fromRGB(220, 40, 60))
local ORANGE = ColorSequence.new(Color3.fromRGB(255, 200, 90), Color3.fromRGB(245, 120, 20))

-- Difficulty: small, top-right, only near the boss.
local stars = Instance.new("TextLabel")
stars.Name = "Difficulty"
stars.AnchorPoint = Vector2.new(1, 0)
stars.Position = UDim2.new(1, -16, 0, 12)
stars.Size = UDim2.fromOffset(160, 22)
stars.BackgroundTransparency = 1
stars.Font = Enum.Font.FredokaOne
stars.TextSize = 18
stars.TextXAlignment = Enum.TextXAlignment.Right
stars.TextColor3 = Color3.fromRGB(255, 220, 110)
stars.TextStrokeColor3 = Color3.fromRGB(40, 20, 10)
stars.TextStrokeTransparency = 0.4
stars.Visible = false
stars.Parent = gui

local function crewRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return raft and raft.Name
end

local function myBoss(): (Model?, number)
	local name = crewRaftName()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best: Model?, bestD = nil, math.huge
	for _, m in CollectionService:GetTagged("BossBar") do
		if m:IsA("Model") and m:GetAttribute("RaftName") == name and m:IsDescendantOf(workspace) then
			local d = if root then (m:GetPivot().Position - root.Position).Magnitude else math.huge
			if m:GetAttribute("BossActive") == true then
				d = -1 -- a running fight always wins
			end
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best, bestD
end

local shown = 1 -- fill fraction on screen
local chipAt = 1
local chipHoldUntil = 0
RunService.RenderStepped:Connect(function(dt: number)
	local boss, d = myBoss()
	local inCut = player:GetAttribute("InCutscene") ~= nil
	local active = boss ~= nil and boss:GetAttribute("BossActive") == true
	holder.Visible = active and not inCut
	local near = boss ~= nil and (active or d < Config.BOSS_DIFFICULTY_NEAR)
	stars.Visible = near and not inCut
	if not boss then
		return
	end
	local level = math.clamp(tonumber(boss:GetAttribute("Difficulty")) or 1, 1, 3)
	stars.Text = "Boss  " .. string.rep("★", level) .. string.rep("☆", 3 - level)
	title.Text = tostring(boss:GetAttribute("BossName") or "Boss")
	local hp = tonumber(boss:GetAttribute("Health")) or 0
	local max = math.max(1, tonumber(boss:GetAttribute("MaxHealth")) or 1)
	local goal = math.clamp(hp / max, 0, 1)
	numbers.Text = `{math.ceil(math.max(hp, 0))} / {math.floor(max)}`
	grad.Color = if boss:GetAttribute("Phase") == 2 then ORANGE else RED
	if goal < shown - 1e-4 then
		chipHoldUntil = os.clock() + 0.45 -- the white piece waits, then slides down
	elseif goal > shown then
		chipAt = goal -- healed / reset: no chip
	end
	shown += (goal - shown) * math.min(1, dt * 14)
	if os.clock() > chipHoldUntil then
		chipAt += (shown - chipAt) * math.min(1, dt * 5)
	end
	fill.Size = UDim2.fromScale(shown, 1)
	chip.Size = UDim2.fromScale(math.max(chipAt, shown), 1)
end)
