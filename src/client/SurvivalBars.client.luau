--!strict
-- Survival bars: health, hunger, thirst stacked on the left, right under the objective card (brother A 2026-12-10:
-- "move health and thirst, no game puts them at the bottom"; 100 Days at Sea keeps its bar under the objectives).
-- They move up when the card is gone; the crew portraits sit under them (HudLayout).
-- Display only: values come from the server (Humanoid.Health, Player attributes Hunger/Thirst).
-- A full bar fades out; it comes back as soon as it drops. Art: docs/art-needed.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer

local FULL_FADE = 0.7 -- GroupTransparency when the meter is full
local FADE_TWEEN = TweenInfo.new(0.4)

local gui = Instance.new("ScreenGui")
gui.Name = "SurvivalHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local column = Instance.new("Frame")
column.Name = "Meters"
local METER_W, METER_H, METER_GAP = 170, 26, 8
column.Position = UDim2.fromOffset(26, 70)
column.Size = UDim2.fromOffset(METER_W, 3 * METER_H + 2 * METER_GAP)
column.BackgroundTransparency = 1
column.Parent = gui

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, METER_GAP)
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = column

type Meter = { group: CanvasGroup, fill: Frame, text: TextLabel, wasFull: boolean? }

local function makeMeter(name: string, label: string, color: Color3, order: number): Meter
	local group = Instance.new("CanvasGroup")
	group.Name = name
	group.LayoutOrder = order
	group.Size = UDim2.fromOffset(METER_W, METER_H)
	group.BackgroundColor3 = UiTheme.INK
	group.BackgroundTransparency = 0.15
	group.Parent = column

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0) -- a pill, like the hits' bars
	corner.Parent = group

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = group
	UiTheme.Gloss(fill, color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = fill
	UiTheme.Shine(fill, 8)

	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.Size = UDim2.new(1, -40, 1, 0)
	text.Position = UDim2.fromOffset(34, 0)
	text.BackgroundTransparency = 1
	UiTheme.Text(text, 17)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = ""
	text.ZIndex = 2
	text.Parent = group

	-- A round white badge with the icon, so a red heart still shows on the red bar.
	local badge = Instance.new("TextLabel")
	badge.Name = "Icon"
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.new(0, 3, 0.5, 0)
	badge.Size = UDim2.fromOffset(22, 22)
	badge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	badge.Text = label
	badge.TextSize = 16
	badge.Font = Enum.Font.GothamBold
	badge.ZIndex = 3
	badge.Parent = group
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = badge
	if Icons.Image(label) then -- a rendered picture sits over the bar's left end, bigger than the bar (hits do this)
		badge.BackgroundTransparency = 1
		badge.Size = UDim2.fromOffset(32, 32)
		badge.Position = UDim2.new(0, -10, 0.5, 0)
		Icons.Put(badge, label, 0)
		text.Position += UDim2.fromOffset(6, 0)
	end

	return { group = group, fill = fill, text = text, wasFull = nil }
end

local function setMeter(meter: Meter, label: string, value: number, max: number)
	local fraction = if max > 0 then math.clamp(value / max, 0, 1) else 0
	meter.fill.Size = UDim2.fromScale(fraction, 1)
	meter.text.Text = tostring(math.ceil(value)) -- the icon badge shows which bar it is

	local isFull = fraction >= 0.999
	if isFull ~= meter.wasFull then
		meter.wasFull = isFull
		TweenService:Create(meter.group, FADE_TWEEN, {
			GroupTransparency = if isFull then FULL_FADE else 0,
		}):Play()
	end
end

-- Icons instead of words (brother A: "use logos like food, thirst"): a young kid reads them at a glance.
local health = makeMeter("Health", "❤️", Color3.fromRGB(240, 70, 80), 1)
local hunger = makeMeter("Hunger", "🍗", Color3.fromRGB(255, 165, 40), 2)
local thirst = makeMeter("Thirst", "💧", Color3.fromRGB(60, 170, 255), 3)

local function refreshHunger()
	local value = player:GetAttribute("Hunger")
	setMeter(hunger, "🍗", if typeof(value) == "number" then value else Config.MAX_HUNGER, Config.MAX_HUNGER)
end

local function refreshThirst()
	local value = player:GetAttribute("Thirst")
	setMeter(thirst, "💧", if typeof(value) == "number" then value else Config.MAX_THIRST, Config.MAX_THIRST)
end

player:GetAttributeChangedSignal("Hunger"):Connect(refreshHunger)
player:GetAttributeChangedSignal("Thirst"):Connect(refreshThirst)
refreshHunger()
refreshThirst()

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local function refreshHealth()
		setMeter(health, "❤️", humanoid.Health, humanoid.MaxHealth)
	end
	humanoid.HealthChanged:Connect(refreshHealth)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refreshHealth)
	refreshHealth()
end

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

-- Under the objective card while it shows (ObjectiveCard is 84 px tall at y 70), else at its place.
local function placeColumn()
	local step = player:GetAttribute("ObjectiveStep")
	local cardShown = typeof(step) == "number" and step > 0
	column.Position = UDim2.fromOffset(26, 70 + (if cardShown then 92 else 0))
end
player:GetAttributeChangedSignal("ObjectiveStep"):Connect(placeColumn)
placeColumn()
