--!strict
-- Starter HUD: a day counter at the top-centre (design.md §8).
-- Shows the server day for now; switch to the crew's day once CrewService exists.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local THEME = {
	panelBorder = Color3.fromRGB(30, 104, 112),
	panelBackground = Color3.fromRGB(7, 22, 32),
	iconBackground = Color3.fromRGB(17, 48, 57),
	primaryText = Color3.fromRGB(235, 245, 240),
	secondaryText = Color3.fromRGB(174, 202, 198),
	sun = Color3.fromRGB(255, 191, 91),
	moon = Color3.fromRGB(179, 218, 237),
}

local function addCorner(guiObject: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = guiObject
end

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "DayCounterPanel"
panel.AnchorPoint = Vector2.new(0.5, 0)
panel.Position = UDim2.new(0.5, 0, 0, 12)
panel.Size = UDim2.fromOffset(320, 48)
panel.BackgroundColor3 = THEME.panelBorder
panel.BorderSizePixel = 0
panel.Parent = gui
addCorner(panel, UDim.new(0, 12))

local face = Instance.new("Frame")
face.Name = "PanelFace"
face.Position = UDim2.fromOffset(1, 1)
face.Size = UDim2.new(1, -2, 1, -2)
face.BackgroundColor3 = THEME.panelBackground
face.BorderSizePixel = 0
face.Parent = panel
addCorner(face, UDim.new(0, 11))

local accent = Instance.new("Frame")
accent.Name = "PanelAccent"
accent.Position = UDim2.fromOffset(13, 0)
accent.Size = UDim2.fromOffset(42, 2)
accent.BackgroundColor3 = THEME.sun
accent.BorderSizePixel = 0
accent.Parent = face
addCorner(accent, UDim.new(1, 0))

local iconChip = Instance.new("Frame")
iconChip.Name = "IconChip"
iconChip.Position = UDim2.fromOffset(10, 7)
iconChip.Size = UDim2.fromOffset(32, 32)
iconChip.BackgroundColor3 = THEME.iconBackground
iconChip.BorderSizePixel = 0
iconChip.Parent = face
addCorner(iconChip, UDim.new(1, 0))

local sunIcon = Instance.new("Frame")
sunIcon.Name = "SunIcon"
sunIcon.Size = UDim2.fromScale(1, 1)
sunIcon.BackgroundTransparency = 1
sunIcon.Parent = iconChip

local rays = {
	{ x = 16, y = 4, rotation = 0 },
	{ x = 24, y = 8, rotation = 45 },
	{ x = 28, y = 16, rotation = 90 },
	{ x = 24, y = 24, rotation = 135 },
	{ x = 16, y = 28, rotation = 0 },
	{ x = 8, y = 24, rotation = 45 },
	{ x = 4, y = 16, rotation = 90 },
	{ x = 8, y = 8, rotation = 135 },
}

for index, rayInfo in ipairs(rays) do
	local ray = Instance.new("Frame")
	ray.Name = "SunRay" .. index
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Position = UDim2.fromOffset(rayInfo.x, rayInfo.y)
	ray.Size = UDim2.fromOffset(2, 5)
	ray.Rotation = rayInfo.rotation
	ray.BackgroundColor3 = THEME.sun
	ray.BorderSizePixel = 0
	ray.Parent = sunIcon
	addCorner(ray, UDim.new(1, 0))
end

local sunCore = Instance.new("Frame")
sunCore.Name = "SunCore"
sunCore.AnchorPoint = Vector2.new(0.5, 0.5)
sunCore.Position = UDim2.fromOffset(16, 16)
sunCore.Size = UDim2.fromOffset(10, 10)
sunCore.BackgroundColor3 = THEME.sun
sunCore.BorderSizePixel = 0
sunCore.Parent = sunIcon
addCorner(sunCore, UDim.new(1, 0))

local moonIcon = Instance.new("Frame")
moonIcon.Name = "MoonIcon"
moonIcon.Size = UDim2.fromScale(1, 1)
moonIcon.BackgroundTransparency = 1
moonIcon.Visible = false
moonIcon.Parent = iconChip

local moon = Instance.new("Frame")
moon.Name = "MoonShape"
moon.Position = UDim2.fromOffset(8, 8)
moon.Size = UDim2.fromOffset(16, 16)
moon.BackgroundColor3 = THEME.moon
moon.BorderSizePixel = 0
moon.Parent = moonIcon
addCorner(moon, UDim.new(1, 0))

local moonCutout = Instance.new("Frame")
moonCutout.Name = "MoonCutout"
moonCutout.Position = UDim2.fromOffset(14, 5)
moonCutout.Size = UDim2.fromOffset(16, 16)
moonCutout.BackgroundColor3 = THEME.iconBackground
moonCutout.BorderSizePixel = 0
moonCutout.Parent = moonIcon
addCorner(moonCutout, UDim.new(1, 0))

local dayLabel = Instance.new("TextLabel")
dayLabel.Name = "DayCounter"
dayLabel.Position = UDim2.fromOffset(52, 3)
dayLabel.Size = UDim2.fromOffset(180, 40)
dayLabel.BackgroundTransparency = 1
dayLabel.TextColor3 = THEME.primaryText
dayLabel.Font = Enum.Font.GothamBold
dayLabel.TextSize = 15
dayLabel.TextXAlignment = Enum.TextXAlignment.Left
dayLabel.Parent = face

local actBadge = Instance.new("TextLabel")
actBadge.Name = "ActCounter"
actBadge.Position = UDim2.fromOffset(239, 12)
actBadge.Size = UDim2.fromOffset(70, 22)
actBadge.BackgroundColor3 = THEME.iconBackground
actBadge.BorderSizePixel = 0
actBadge.TextColor3 = THEME.secondaryText
actBadge.Font = Enum.Font.GothamBold
actBadge.TextSize = 12
actBadge.Text = ""
actBadge.Parent = face
addCorner(actBadge, UDim.new(0, 7))

local function refresh()
	local day = workspace:GetAttribute("ServerDay") or 1
	local isNight = workspace:GetAttribute("IsNight") == true
	local act = math.floor((day - 1) / Config.ACT_LENGTH_DAYS) + 1
	sunIcon.Visible = not isNight
	moonIcon.Visible = isNight
	dayLabel.Text = string.format("DAY %d / %d", day, Config.TOTAL_DAYS)
	actBadge.Text = string.format("ACT %d", act)
end

workspace:GetAttributeChangedSignal("ServerDay"):Connect(refresh)
workspace:GetAttributeChangedSignal("IsNight"):Connect(refresh)
refresh()
