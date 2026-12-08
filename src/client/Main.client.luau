--!strict
-- Starter HUD: a day counter at the top-centre (design.md §8).
-- Shows the crew's own day (Player attribute "RunDay", set by SaveService); the server day until it loads.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Name = "DayCounter"
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, 12)
label.Size = UDim2.fromOffset(320, 40)
label.BackgroundTransparency = 0.4
label.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
label.TextColor3 = Color3.fromRGB(235, 245, 255)
label.Font = Enum.Font.GothamBold
label.TextScaled = true
label.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = label

local ROMAN = { "I", "II", "III", "IV", "V" } -- design.md §8: "DAY 137 / 500 · ACT II"

local function refresh()
	local day = player:GetAttribute("RunDay") or workspace:GetAttribute("ServerDay") or 1
	local isNight = workspace:GetAttribute("IsNight") == true
	local act = math.floor((day - 1) / Config.ACT_LENGTH_DAYS) + 1
	local roman = ROMAN[act] or tostring(act)
	label.Text = string.format("%s  DAY %d / %d  ·  ACT %s", if isNight then "🌙" else "☀", day, Config.TOTAL_DAYS, roman)
end

workspace:GetAttributeChangedSignal("ServerDay"):Connect(refresh)
workspace:GetAttributeChangedSignal("IsNight"):Connect(refresh)
player:GetAttributeChangedSignal("RunDay"):Connect(refresh)
refresh()
