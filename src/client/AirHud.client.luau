--!strict
-- Your air underwater (AirService): a bubble bar over the health bars, shown only while it is not full.
-- Blue, turning red under 25% with "Swim up! ⬆" (research: a clear warning, never a surprise drowning).
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "AirHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 1)
frame.Position = UDim2.new(0.5, 0, 1, -122)
frame.Size = UDim2.fromOffset(300, 30)
frame.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
frame.BackgroundTransparency = 0.2
frame.Visible = false
frame.Parent = gui
local c1 = Instance.new("UICorner")
c1.CornerRadius = UDim.new(1, 0)
c1.Parent = frame

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(120, 210, 255)
fill.Parent = frame
local c2 = Instance.new("UICorner")
c2.CornerRadius = UDim.new(1, 0)
c2.Parent = fill

local label = Instance.new("TextLabel")
label.BackgroundTransparency = 1
label.Size = UDim2.fromScale(1, 1)
label.Font = Enum.Font.FredokaOne
label.TextSize = 20
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeTransparency = 0.3
label.Text = "💨"
label.ZIndex = 2
label.Parent = frame

local function update()
	local air = player:GetAttribute("Air")
	local max = player:GetAttribute("AirMax")
	if typeof(air) ~= "number" or typeof(max) ~= "number" or max <= 0 then
		frame.Visible = false
		return
	end
	local share = math.clamp(air / max, 0, 1)
	frame.Visible = share < 0.999
	fill.Size = UDim2.fromScale(math.max(share, 0.02), 1)
	local low = share < 0.25
	fill.BackgroundColor3 = if low then Color3.fromRGB(240, 80, 70) else Color3.fromRGB(120, 210, 255)
	label.Text = if low then "Swim up! ⬆" else "💨"
end
player:GetAttributeChangedSignal("Air"):Connect(update)
player:GetAttributeChangedSignal("AirMax"):Connect(update)
update()
