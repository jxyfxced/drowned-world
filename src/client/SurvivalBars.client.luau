--!strict
-- Survival bars: health, hunger, thirst stacked on the left, right under the objective card (brother A 2026-12-10:
-- "move health and thirst, no game puts them at the bottom"; 100 Days at Sea keeps its bar under the objectives).
-- They move up when the card is gone; the crew portraits sit under them (HudLayout).
-- Display only: values come from the server (Humanoid.Health, Player attributes Hunger/Thirst).
-- No numbers (brother A 2026-12-10): the bar length says it all. Health dims when full. Food and drink hide while they
-- only tick down slowly, and come back when something affects them (eat, drink, a big drop) or when they run low.
-- Under them, the raft fire's level as five little flames (lit = fuel left), not another bar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer

local FULL_FADE = 0.45 -- how faded a full health bar is (still easy to see)
local FADE_TWEEN = TweenInfo.new(0.4)

-- Fading a whole bar: CanvasGroup.GroupTransparency does not draw on every device (it did nothing in Studio on this
-- PC), so each piece's own transparency is faded from what it started at. fade 0 = as built, 1 = gone.
local baseOf: { [Instance]: { [string]: number } } = {}
local function remember(root: Instance)
	for _, d in root:GetDescendants() do
		local props: { [string]: number } = {}
		if d:IsA("GuiObject") then
			props.BackgroundTransparency = d.BackgroundTransparency
		end
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			props.TextTransparency = d.TextTransparency
		end
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then
			props.ImageTransparency = d.ImageTransparency
		end
		if d:IsA("UIStroke") then
			props.Transparency = d.Transparency
		end
		baseOf[d] = props
	end
	if root:IsA("GuiObject") then
		baseOf[root] = { BackgroundTransparency = root.BackgroundTransparency }
	end
end
local fadeOf: { [Instance]: NumberValue } = {}
local function fadeTo(root: Instance, fade: number)
	local v = fadeOf[root]
	if not v then
		remember(root)
		local nv = Instance.new("NumberValue")
		nv.Value = 0
		nv.Changed:Connect(function(a)
			for inst, props in baseOf do
				if inst == root or inst:IsDescendantOf(root) then
					for prop, base in props do
						(inst :: any)[prop] = base + (1 - base) * a
					end
				end
			end
		end)
		fadeOf[root] = nv
		v = nv
	end
	if (v :: NumberValue):GetAttribute("Goal") ~= fade then
		(v :: NumberValue):SetAttribute("Goal", fade)
		TweenService:Create(v :: NumberValue, FADE_TWEEN, { Value = fade }):Play()
	end
end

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

type Meter = { group: CanvasGroup, fill: Frame, text: TextLabel, wasFull: boolean?, hides: boolean?, last: number?, shownUntil: number? }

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
	meter.text.Text = "" -- no numbers: the icon says which bar, the length how much
	if meter.hides then
		-- food/drink: show on a real change (eating, drinking, a hit), stay while low, else fade away
		local jump = math.abs(value - (meter.last or value))
		meter.last = value
		if jump >= 2 then
			meter.shownUntil = os.clock() + 4
		end
		fadeTo(meter.group, if fraction < 0.4 or os.clock() < (meter.shownUntil or 0) then 0 else 1)
		return
	end

	local isFull = fraction >= 0.999
	if isFull ~= meter.wasFull then
		meter.wasFull = isFull
		fadeTo(meter.group, if isFull then FULL_FADE else 0)
	end
end

-- Icons instead of words (brother A: "use logos like food, thirst"): a young kid reads them at a glance.
local health = makeMeter("Health", "❤️", Color3.fromRGB(240, 70, 80), 1)
local hunger = makeMeter("Hunger", "🍗", Color3.fromRGB(255, 165, 40), 2)
local thirst = makeMeter("Thirst", "💧", Color3.fromRGB(60, 170, 255), 3)
hunger.hides, thirst.hides = true, true

local function refreshHunger()
	local value = player:GetAttribute("Hunger")
	setMeter(hunger, "🍗", if typeof(value) == "number" then value else Config.MAX_HUNGER, Config.MAX_HUNGER)
end

-- Drink tip (brother A 2026-12-11: "add tip to drink water"): beside the water bar while it is low, a blue
-- "Drink! Hook water bottles" (or the Rain Catcher, once the raft has one), so a kid knows what to do about it.
local DRINK_TIP_AT = 0.35 -- share of MAX_THIRST
local drinkTip = Instance.new("TextLabel")
drinkTip.Name = "DrinkTip"
drinkTip.AnchorPoint = Vector2.new(0, 0.5)
drinkTip.Position = UDim2.new(1, 10, 0.5, 0)
drinkTip.Size = UDim2.fromOffset(260, 26)
drinkTip.BackgroundTransparency = 1
drinkTip.TextXAlignment = Enum.TextXAlignment.Left
drinkTip.Visible = false
drinkTip.ZIndex = 4
UiTheme.Text(drinkTip, 20, 2.5)
drinkTip.TextColor3 = Color3.fromRGB(150, 215, 255)
drinkTip.Parent = thirst.group:FindFirstAncestorWhichIsA("ScreenGui") -- not in the bar: the pill clips what sticks out
local function hasCatcher(): boolean
	local rafts = workspace:FindFirstChild("Rafts")
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = rafts and ((if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`))
	for _, p in (if raft then raft:GetChildren() else {}) do
		if p:GetAttribute("Machine") == "RainCatcher" then
			return true
		end
	end
	return false
end

local function refreshThirst()
	local value = player:GetAttribute("Thirst")
	local v = if typeof(value) == "number" then value else Config.MAX_THIRST
	setMeter(thirst, "💧", v, Config.MAX_THIRST)
	local low = v < Config.MAX_THIRST * DRINK_TIP_AT and player:GetAttribute("InLobby") ~= true
	if low and not drinkTip.Visible then
		drinkTip.Text = if hasCatcher() then "Drink! Go to your Rain Catcher" else "Drink! Hook water bottles"
	end
	drinkTip.Visible = low
	if low then -- just right of the water bar, wherever the bars sit now
		local g = thirst.group
		local root = drinkTip.Parent :: ScreenGui
		drinkTip.Position = UDim2.fromOffset(g.AbsolutePosition.X + g.AbsoluteSize.X + 10 - root.AbsolutePosition.X,
			g.AbsolutePosition.Y + g.AbsoluteSize.Y / 2 - root.AbsolutePosition.Y)
	end
end

player:GetAttributeChangedSignal("Hunger"):Connect(refreshHunger)
player:GetAttributeChangedSignal("Thirst"):Connect(refreshThirst)
refreshHunger()
refreshThirst()
task.spawn(function() -- fade food/drink back out once their "just changed" time is over
	while true do
		task.wait(1)
		refreshHunger()
		refreshThirst()
	end
end)

-- The fire: five little flames under the bars (brother A 2026-12-10: "show fire level like the health bars but not as
-- a health bar"). Each lit flame is a fifth of the fuel; a flame burning down shrinks, an out flame is a grey ember.
local FLAMES = 5
local fireRow = Instance.new("Frame")
fireRow.Name = "Fire"
fireRow.LayoutOrder = 4
fireRow.Size = UDim2.fromOffset(METER_W, 30)
fireRow.BackgroundTransparency = 1
fireRow.Parent = column
column.Size = UDim2.fromOffset(METER_W, 3 * METER_H + 3 * METER_GAP + 30)
local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
rowLayout.Padding = UDim.new(0, 2)
rowLayout.Parent = fireRow
local flames: { TextLabel } = {}
for i = 1, FLAMES do
	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(30, 30)
	slot.BackgroundTransparency = 1
	slot.LayoutOrder = i
	slot.Parent = fireRow
	local f = Instance.new("TextLabel")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.fromScale(0.5, 1)
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.Text = "🔥"
	f.TextScaled = true
	f.Font = Enum.Font.GothamBold
	f.Parent = slot
	flames[i] = f
end
local rafts = workspace:WaitForChild("Rafts", 30)
local function myRaft(): Instance?
	if not rafts then
		return nil
	end
	local leaderId = player:GetAttribute("CrewLeaderId")
	return (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
end
task.spawn(function()
	local t = 0
	while true do
		t += task.wait(0.1)
		local raft = myRaft()
		local fuel = if raft then raft:GetAttribute("FireFuel") else nil
		local show = typeof(fuel) == "number" and player:GetAttribute("InLobby") ~= true
		fireRow.Visible = show
		if show then
			local per = Config.FIRE_MAX_FUEL / FLAMES
			for i, f in flames do
				local k = math.clamp(((fuel :: number) - (i - 1) * per) / per, 0, 1)
				if k > 0 then
					-- lit: grows with its share of fuel, flickers a little
					local s = 0.55 + 0.45 * k + math.sin(t * 9 + i * 1.7) * 0.04
					f.Size = UDim2.fromScale(s, s)
					f.TextTransparency = 0
					f.TextColor3 = Color3.new(1, 1, 1)
					f.Text = "🔥"
				else
					f.Size = UDim2.fromScale(0.45, 0.45)
					f.TextTransparency = 0.55
					f.Text = "⚫" -- a burnt-out ember
				end
			end
			-- nearly out: the last flame pulses to say "add wood"
			if (fuel :: number) <= per then
				flames[1].TextTransparency = 0.25 + 0.25 * math.sin(t * 6)
			end
		end
	end
end)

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
