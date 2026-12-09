--!strict
-- Starter HUD: a day pill at the top-centre ("☀ Day 1"; moon and blue at night).
-- Shows the crew's own day (Player attribute "RunDay", set by SaveService); the server day until it loads.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true -- screen pixels, so it lines up under the compass (both sit at the very top)
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Name = "DayCounter"
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP) -- under the compass (brother A 2026-12-09)
label.Size = UDim2.fromOffset(124, 30)
label.BackgroundTransparency = 0.1
label.BackgroundColor3 = Color3.fromRGB(255, 196, 64) -- sunny pill by day (brother A 2026-12-09: "simple day 1 ui")
label.TextColor3 = Color3.fromRGB(70, 40, 10)
label.Font = Enum.Font.FredokaOne
label.TextSize = 20 -- no outline (brother A 2026-12-09: "no outline around day")
label.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = label

local function refresh()
	local day = player:GetAttribute("RunDay") or workspace:GetAttribute("ServerDay") or 1
	local isNight = workspace:GetAttribute("IsNight") == true
	-- Just the day: no totals or Act numbers to read (kids: one word and a number).
	label:SetAttribute("Act", math.floor((day - 1) / Config.ACT_LENGTH_DAYS) + 1)
	label.Text = string.format("%s Day %d", if isNight then "🌙" else "☀", day)
	label.BackgroundColor3 = if isNight then Color3.fromRGB(46, 60, 120) else Color3.fromRGB(255, 196, 64)
	label.TextColor3 = if isNight then Color3.fromRGB(235, 240, 255) else Color3.fromRGB(70, 40, 10)
end

workspace:GetAttributeChangedSignal("ServerDay"):Connect(refresh)
workspace:GetAttributeChangedSignal("IsNight"):Connect(refresh)
player:GetAttributeChangedSignal("RunDay"):Connect(refresh)
refresh()
