--!strict
-- Placeholder survival bars, middle-left of the HUD (design.md §8): health, hunger, thirst.
-- Display only: values come from the server (Humanoid.Health, Player attributes Hunger/Thirst).
-- A full bar fades out; it comes back as soon as it drops. Art: docs/art-needed.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local FULL_FADE = 0.7 -- GroupTransparency when the meter is full
local FADE_TWEEN = TweenInfo.new(0.4)

local gui = Instance.new("ScreenGui")
gui.Name = "SurvivalHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local column = Instance.new("Frame")
column.Name = "Meters"
column.AnchorPoint = Vector2.new(0, 0.5)
column.Position = UDim2.new(0, 16, 0.5, 0)
column.Size = UDim2.fromOffset(220, 3 * 28 + 2 * 6)
column.BackgroundTransparency = 1
column.Parent = gui

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = column

type Meter = { group: CanvasGroup, fill: Frame, text: TextLabel, wasFull: boolean? }

local function makeMeter(name: string, label: string, color: Color3, order: number): Meter
	local group = Instance.new("CanvasGroup")
	group.Name = name
	group.LayoutOrder = order
	group.Size = UDim2.new(1, 0, 0, 28)
	group.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
	group.BackgroundTransparency = 0.4
	group.Parent = column

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = group

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = group

	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.Size = UDim2.new(1, -16, 1, 0)
	text.Position = UDim2.fromOffset(8, 0)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = 14
	text.TextColor3 = Color3.fromRGB(255, 255, 255)
	text.TextStrokeTransparency = 0.5
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = label
	text.ZIndex = 2
	text.Parent = group

	return { group = group, fill = fill, text = text, wasFull = nil }
end

local function setMeter(meter: Meter, label: string, value: number, max: number)
	local fraction = if max > 0 then math.clamp(value / max, 0, 1) else 0
	meter.fill.Size = UDim2.fromScale(fraction, 1)
	meter.text.Text = string.format("%s  %d", label, math.ceil(value))

	local isFull = fraction >= 0.999
	if isFull ~= meter.wasFull then
		meter.wasFull = isFull
		TweenService:Create(meter.group, FADE_TWEEN, {
			GroupTransparency = if isFull then FULL_FADE else 0,
		}):Play()
	end
end

local health = makeMeter("Health", "HEALTH", Color3.fromRGB(200, 60, 60), 1)
local hunger = makeMeter("Hunger", "HUNGER", Color3.fromRGB(210, 140, 50), 2)
local thirst = makeMeter("Thirst", "THIRST", Color3.fromRGB(60, 140, 220), 3)

local function refreshHunger()
	local value = player:GetAttribute("Hunger")
	setMeter(hunger, "HUNGER", if typeof(value) == "number" then value else Config.MAX_HUNGER, Config.MAX_HUNGER)
end

local function refreshThirst()
	local value = player:GetAttribute("Thirst")
	setMeter(thirst, "THIRST", if typeof(value) == "number" then value else Config.MAX_THIRST, Config.MAX_THIRST)
end

player:GetAttributeChangedSignal("Hunger"):Connect(refreshHunger)
player:GetAttributeChangedSignal("Thirst"):Connect(refreshThirst)
refreshHunger()
refreshThirst()

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local function refreshHealth()
		setMeter(health, "HEALTH", humanoid.Health, humanoid.MaxHealth)
	end
	humanoid.HealthChanged:Connect(refreshHealth)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refreshHealth)
	refreshHealth()
end

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end
