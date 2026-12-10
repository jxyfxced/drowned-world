--!strict
-- Goals card (A-AI 2026-12-09; brother A's 99 Nights screenshots: after its opening, a black screen fades in
-- "Survive 99 Nights", then "Finding the missing children will help"). Ours shows Config.INTRO_GOALS the same way
-- right after the opening movie ends (Cutscene.client sets player attribute "IntroDone"). Tap to close.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local INK = Color3.fromRGB(205, 140, 130) -- soft rose on black, like an old film card

local gui = Instance.new("ScreenGui")
gui.Name = "IntroGoals"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 60
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local back = Instance.new("TextButton")
back.Name = "Back"
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.new(0, 0, 0)
back.Text = ""
back.AutoButtonColor = false
back.Parent = gui

local list = Instance.new("Frame")
list.Name = "Lines"
list.AnchorPoint = Vector2.new(0.5, 0.5)
list.Position = UDim2.fromScale(0.5, 0.48)
list.Size = UDim2.fromScale(0.8, 0.66)
list.BackgroundTransparency = 1
list.Parent = back
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0.06, 0)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local token = 0

local function close()
	token += 1
	local t = TweenService:Create(back, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
	for _, l in list:GetChildren() do
		if l:IsA("TextLabel") then
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end
	t:Play()
	t.Completed:Once(function()
		if not back:GetAttribute("Open") then
			gui.Enabled = false
		end
	end)
	back:SetAttribute("Open", nil)
end
back.Activated:Connect(close)

local function line(text: string, size: number, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Line" .. order
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, size)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.Merriweather
	l.TextColor3 = INK
	l.TextTransparency = 1
	l.Parent = list
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = if size > 0.2 then 46 else 34
	c.Parent = l
	return l
end

local function show()
	token += 1
	local my = token
	for _, l in list:GetChildren() do
		if l:IsA("TextLabel") then
			l:Destroy()
		end
	end
	local labels = {}
	for i, g in Config.INTRO_GOALS do
		table.insert(labels, line(`• {g.Text}`, 0.17, i * 2))
		if g.Sub then
			table.insert(labels, line(g.Sub, 0.11, i * 2 + 1))
		end
	end
	back.BackgroundTransparency = 0
	back:SetAttribute("Open", true)
	gui.Enabled = true
	task.spawn(function()
		for _, l in labels do
			task.wait(0.9)
			if token ~= my then
				return
			end
			TweenService:Create(l, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
		end
		task.wait(Config.INTRO_GOALS_SECONDS)
		if token == my then
			close()
		end
	end)
end

player:GetAttributeChangedSignal("IntroDone"):Connect(function()
	if player:GetAttribute("IntroDone") then
		show()
	end
end)
