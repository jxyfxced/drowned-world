--!strict
-- Run recap card (brother A's kept idea 6, RecapService): when your run ends, a paper card with big pictures:
-- 📅 days lived, 🐟 fish caught, 👑 bosses beaten, and your best moment. Tap / click it, press A or B on a
-- controller, or wait, to close it. Looks like a real card (a polaroid-style keepsake pinned with tape).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Recap") :: RemoteEvent

local INK = Color3.fromRGB(40, 50, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "RunRecap"
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local holder = Instance.new("Frame")
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromScale(0.5, 0.48)
holder.Size = UDim2.fromOffset(360, 330)
holder.BackgroundTransparency = 1
holder.Visible = false
holder.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = holder

local shadow = Instance.new("Frame")
shadow.Size = UDim2.fromScale(1, 1)
shadow.Position = UDim2.fromOffset(8, 9)
shadow.BackgroundColor3 = Color3.new(0, 0, 0)
shadow.BackgroundTransparency = 0.7
shadow.BorderSizePixel = 0
shadow.Parent = holder

local card = Instance.new("TextButton")
card.AutoButtonColor = false
card.Text = ""
card.Size = UDim2.fromScale(1, 1)
card.BackgroundColor3 = Color3.fromRGB(252, 247, 228)
card.BorderSizePixel = 0
card.Parent = holder
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 4)
local edge = Instance.new("UIStroke")
edge.Color = Color3.fromRGB(200, 184, 150)
edge.Parent = card

local tape = Instance.new("Frame")
tape.AnchorPoint = Vector2.new(0.5, 0.5)
tape.Position = UDim2.new(0.5, 0, 0, 2)
tape.Size = UDim2.fromOffset(120, 28)
tape.Rotation = -4
tape.BackgroundColor3 = Color3.fromRGB(246, 230, 160)
tape.BackgroundTransparency = 0.2
tape.BorderSizePixel = 0
tape.ZIndex = 3
tape.Parent = holder

local function label(text: string, y: number, h: number, font: Enum.Font, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(20, y)
	l.Size = UDim2.new(1, -40, 0, h)
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = color or INK
	l.Text = text
	l.ZIndex = 2
	l.Parent = card
	return l
end

label("Your voyage", 22, 40, Enum.Font.PermanentMarker)
-- three big picture + number boxes in a row
local stats: { TextLabel } = {}
for i, icon in { "📅", "🐟", "👑" } do
	local box = Instance.new("Frame")
	box.Position = UDim2.new((i - 1) / 3, 14 - (i - 1) * 4, 0, 78)
	box.Size = UDim2.new(1 / 3, -16, 0, 120)
	box.BackgroundColor3 = Color3.fromRGB(240, 232, 205)
	box.BorderSizePixel = 0
	box.ZIndex = 2
	box.Parent = card
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
	local pic = Instance.new("TextLabel")
	pic.BackgroundTransparency = 1
	pic.Size = UDim2.new(1, 0, 0.55, 0)
	pic.TextScaled = true
	pic.Text = icon
	pic.ZIndex = 3
	pic.Parent = box
	local num = Instance.new("TextLabel")
	num.BackgroundTransparency = 1
	num.Position = UDim2.fromScale(0, 0.55)
	num.Size = UDim2.fromScale(1, 0.42)
	num.Font = Enum.Font.FredokaOne
	num.TextScaled = true
	num.TextColor3 = INK
	num.ZIndex = 3
	num.Parent = box
	stats[i] = num
end
local best = label("", 214, 56, Enum.Font.PatrickHand)
best.TextWrapped = true
local hint = label("Tap to close", 290, 20, Enum.Font.Gotham, Color3.fromRGB(130, 110, 85))
hint.TextScaled = false
hint.TextSize = 14

local token = 0
local function close()
	holder.Visible = false
end
card.Activated:Connect(close)
UserInputService.InputBegan:Connect(function(input: InputObject)
	if holder.Visible and (input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonB) then
		close()
	end
end)

remote.OnClientEvent:Connect(function(kind: any, data: any)
	if kind ~= "Show" or typeof(data) ~= "table" then
		return
	end
	stats[1].Text = `Day {tonumber(data.Day) or 1}`
	stats[2].Text = tostring(tonumber(data.Fish) or 0)
	stats[3].Text = tostring(tonumber(data.Bosses) or 0)
	best.Text = if typeof(data.Best) == "string" then `⭐ {data.Best}` else ""
	local cam = workspace.CurrentCamera
	scale.Scale = if cam then math.clamp(cam.ViewportSize.Y / 600, 0.6, 1.3) else 1
	holder.Visible = true
	holder.Rotation = -8
	holder.Size = UDim2.fromOffset(320, 290)
	TweenService:Create(holder, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Rotation = -2, Size = UDim2.fromOffset(360, 330) }):Play()
	token += 1
	local mine = token
	task.delay(Config.RUN_RECAP.ShowSeconds, function()
		if token == mine then
			close()
		end
	end)
end)
