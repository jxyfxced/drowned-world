--!strict
-- HUD compass strip (design.md §8: "Compass strip below → Last City and nearest harbor").
-- Display only: a strip under the day counter that scrolls with the camera heading. The way ahead (up-current,
-- against Config.DEBRIS_CURRENT_DIRECTION; the radio says "Sail east") is East. One gold marker there shows the
-- days to the next harbor and to the Last City, from the crew's day (Player attribute "RunDay", set by SaveService).
-- When the way ahead is off the strip, the marker sticks to the nearest edge with an arrow.
-- Tunables: Config "-- HUD compass strip" (COMPASS_*).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

if not Config.COMPASS_ENABLED then
	return
end

local player = Players.LocalPlayer

local DARK = Color3.fromRGB(10, 25, 40)
local LIGHT = Color3.fromRGB(235, 245, 255)
local DIM = Color3.fromRGB(150, 170, 190)
local GOLD = Color3.fromRGB(255, 205, 90)

local WIDTH: number = Config.COMPASS_WIDTH
local HEIGHT: number = Config.COMPASS_HEIGHT
local VIEW: number = Config.COMPASS_VIEW_DEGREES
local LETTER_H = math.floor(HEIGHT * 0.55)

-- World directions. East = the way ahead (against the current); North is 90° to its left seen from above.
local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else fallback
end
local EAST = -flatUnit(Config.DEBRIS_CURRENT_DIRECTION, Vector3.new(1, 0, 0))
local NORTH = Vector3.new(EAST.Z, 0, -EAST.X)

-- Bearing of a flat direction in degrees, 0 = North, 90 = East (clockwise seen from above).
local function bearingOf(v: Vector3): number
	return math.deg(math.atan2(v:Dot(EAST), v:Dot(NORTH))) % 360
end

local function wrap180(d: number): number
	return (d + 180) % 360 - 180
end

-- GUI ------------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Compass"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local strip = Instance.new("Frame")
strip.Name = "Strip"
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.Position = UDim2.new(0.5, 0, 0, Config.COMPASS_TOP)
strip.Size = UDim2.fromOffset(WIDTH, HEIGHT)
strip.BackgroundColor3 = DARK
strip.BackgroundTransparency = 0.45
strip.ClipsDescendants = true
strip.Parent = gui
local c = Instance.new("UICorner")
c.CornerRadius = UDim.new(0, 6)
c.Parent = strip

local centre = Instance.new("Frame") -- where you are looking
centre.Name = "Centre"
centre.AnchorPoint = Vector2.new(0.5, 0)
centre.Position = UDim2.new(0.5, 0, 0, 0)
centre.Size = UDim2.fromOffset(2, LETTER_H)
centre.BackgroundColor3 = LIGHT
centre.BorderSizePixel = 0
centre.ZIndex = 3
centre.Parent = strip

type Mark = { Bearing: number, Gui: GuiObject }
local marks: { Mark } = {}

local NAMES = { [0] = "N", [45] = "NE", [90] = "E", [135] = "SE", [180] = "S", [225] = "SW", [270] = "W", [315] = "NW" }
for b = 0, 345, 15 do
	local name = NAMES[b]
	local g: GuiObject
	if name then
		local t = Instance.new("TextLabel")
		t.Text = name
		t.Font = Enum.Font.GothamBold
		t.TextSize = if #name == 1 then 15 else 12
		t.TextColor3 = if #name == 1 then LIGHT else DIM
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromOffset(28, LETTER_H)
		g = t
	else
		local f = Instance.new("Frame")
		f.BackgroundColor3 = DIM
		f.BorderSizePixel = 0
		f.Size = UDim2.fromOffset(1, math.floor(LETTER_H * 0.45))
		g = f
	end
	g.Name = "Tick" .. b
	g.AnchorPoint = Vector2.new(0.5, 0)
	g.ZIndex = 2
	g.Parent = strip
	table.insert(marks, { Bearing = b, Gui = g })
end

local marker = Instance.new("TextLabel") -- the way ahead: next harbor + Last City
marker.Name = "Ahead"
marker.AnchorPoint = Vector2.new(0.5, 0)
marker.Size = UDim2.fromOffset(190, HEIGHT - LETTER_H)
marker.Position = UDim2.new(0.5, 0, 0, LETTER_H)
marker.BackgroundTransparency = 1
marker.Font = Enum.Font.GothamBold
marker.TextSize = 11
marker.TextColor3 = GOLD
marker.ZIndex = 4
marker.Parent = strip

local pip = Instance.new("Frame") -- gold pip on the letter row, exactly at the way ahead
pip.Name = "AheadPip"
pip.AnchorPoint = Vector2.new(0.5, 0)
pip.Size = UDim2.fromOffset(6, 4)
pip.BackgroundColor3 = GOLD
pip.BorderSizePixel = 0
pip.ZIndex = 4
pip.Parent = strip

-- Days ----------------------------------------------------------------------------------------------------
local aheadText = ""

local function refreshDays()
	local day: number = player:GetAttribute("RunDay") or workspace:GetAttribute("ServerDay") or 1
	local total: number = Config.TOTAL_DAYS
	local actLen: number = Config.ACT_LENGTH_DAYS
	local cityLeft = math.max(total - day, 0)
	if cityLeft == 0 then
		aheadText = "LAST CITY"
		return
	end
	local nextHarbor = math.ceil(day / actLen) * actLen
	local harborLeft = nextHarbor - day
	if nextHarbor >= total then
		aheadText = string.format("LAST CITY %dd", cityLeft)
	elseif harborLeft == 0 then
		aheadText = string.format("HARBOR TODAY · CITY %dd", cityLeft)
	else
		aheadText = string.format("HARBOR %dd · CITY %dd", harborLeft, cityLeft)
	end
end

player:GetAttributeChangedSignal("RunDay"):Connect(refreshDays)
workspace:GetAttributeChangedSignal("ServerDay"):Connect(refreshDays)
refreshDays()

-- Per frame -----------------------------------------------------------------------------------------------
local half = VIEW / 2

local function xFor(offset: number): number
	return 0.5 + offset / VIEW
end

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local heading = bearingOf(flatUnit(cam.CFrame.LookVector, NORTH))
	strip:SetAttribute("Heading", math.floor(heading + 0.5) % 360) -- for tests

	for _, m in marks do
		local off = wrap180(m.Bearing - heading)
		if math.abs(off) <= half then
			m.Gui.Visible = true
			m.Gui.Position = UDim2.new(xFor(off), 0, 0, if m.Gui:IsA("TextLabel") then 0 else LETTER_H - m.Gui.Size.Y.Offset)
		else
			m.Gui.Visible = false
		end
	end

	local off = wrap180(90 - heading)
	if math.abs(off) <= half then
		pip.Visible = true
		pip.Position = UDim2.new(xFor(off), 0, 0, 0)
		marker.Text = "▼ " .. aheadText
		-- keep the label inside the strip
		local labelHalf = marker.Size.X.Offset / 2 / WIDTH
		marker.Position = UDim2.new(math.clamp(xFor(off), labelHalf, 1 - labelHalf), 0, 0, LETTER_H)
	else
		pip.Visible = false
		local labelHalf = marker.Size.X.Offset / 2 / WIDTH
		if off < 0 then
			marker.Text = "◀ " .. aheadText
			marker.Position = UDim2.new(labelHalf, 0, 0, LETTER_H)
		else
			marker.Text = aheadText .. " ▶"
			marker.Position = UDim2.new(1 - labelHalf, 0, 0, LETTER_H)
		end
	end
end)
