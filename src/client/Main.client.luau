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
label.Size = UDim2.fromOffset(160, 30)
label.BackgroundTransparency = 1 -- just the words, no box (brother A 2026-12-09: "day has no background")
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeColor3 = Color3.fromRGB(43, 43, 49)
label.TextStrokeTransparency = 0.55 -- soft, so it reads on bright sky
label.Font = Enum.Font.FredokaOne
label.TextSize = 22 -- no outline (brother A 2026-12-09: "no outline around day")
label.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = label

local function refresh()
	local day = player:GetAttribute("RunDay") or workspace:GetAttribute("ServerDay") or 1
	local isNight = workspace:GetAttribute("IsNight") == true
	-- Just the day: no totals or Act numbers to read (kids: one word and a number).
	label:SetAttribute("Act", math.floor((day - 1) / Config.ACT_LENGTH_DAYS) + 1)
	-- "Day 3/100": the run's one big promise always in view, like the hits' "99 nights" (research 2026-12-10).
	label.Text = string.format("%s Day %d/100", if isNight then "🌙" else "☀", day)
	label.TextColor3 = if isNight then Color3.fromRGB(220, 228, 255) else Color3.fromRGB(255, 236, 170)
end

workspace:GetAttributeChangedSignal("ServerDay"):Connect(refresh)
workspace:GetAttributeChangedSignal("IsNight"):Connect(refresh)
player:GetAttributeChangedSignal("RunDay"):Connect(refresh)
refresh()
