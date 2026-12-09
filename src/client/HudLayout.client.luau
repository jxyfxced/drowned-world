--!strict
-- HUD layout (design.md §8). Display only; everything it shows comes from replicated state.
--   Right edge: Inventory (G), Craft (C), Build (B), Logbook (H), Ship's log (J), Bottle (N), Map (M), Crew (P) buttons → HudBus.
--   Bottom-centre: 6-slot hotbar + relic slot (placeholders). Top-left: objective card (ObjectiveCard.client.luau).
--   Top-left under the Roblox bar: crew portraits with health. Night: darker screen edges (no mimic HUD).
-- The day counter is Main.client.luau; survival bars are SurvivalBars.client.luau.
-- The compass strip (Last City / next harbor) is Compass.client.luau.
-- Touch devices: action arc + one menu button instead of the right-edge column (MobileHud.client.luau).
-- TODO(brother): Blood Tide timer (Stage 2), final art (docs/art-needed.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local DARK = Color3.fromRGB(10, 25, 40)
local LIGHT = Color3.fromRGB(235, 245, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "HudLayout"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

-- Right-edge buttons -------------------------------------------------------------------------------

local BUTTONS = {
	{ Name = "Inventory", Text = "Bag", Key = "G" },
	{ Name = "Craft", Text = "Craft", Key = "C" },
	{ Name = "Build", Text = "Build", Key = "B" },
	{ Name = "Logbook", Text = "Fish", Key = "H" },
	{ Name = "ShipsLog", Text = "Log", Key = "J" },
	{ Name = "Bottle", Text = "Bottle", Key = "N" },
	{ Name = "Map", Text = "Map", Key = "M" }, -- no map yet: greyed out
	{ Name = "Crew", Text = "Crew", Key = "P" },
}
local BUTTON_SIZE = 56

local column = Instance.new("Frame")
column.Name = "Buttons"
column.AnchorPoint = Vector2.new(1, 0.5)
column.Position = UDim2.new(1, -12, 0.5, 0)
column.Size = UDim2.fromOffset(BUTTON_SIZE, #BUTTONS * (BUTTON_SIZE + 6))
column.BackgroundTransparency = 1
column.Parent = gui

local columnLayout = Instance.new("UIListLayout")
columnLayout.Padding = UDim.new(0, 6)
columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
columnLayout.Parent = column

for i, info in BUTTONS do
	local button = Instance.new("TextButton")
	button.Name = info.Name
	button.LayoutOrder = i
	button.Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE)
	button.BackgroundColor3 = DARK
	button.BackgroundTransparency = 0.3
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.TextColor3 = LIGHT
	button.Text = `{info.Text}\n{info.Key}`
	button.Parent = column
	corner(button, 8)
	if info.Name == "Map" then
		button.AutoButtonColor = false
		button.TextTransparency = 0.6
		button.Text = `{info.Text}\nsoon` -- TODO(brother): the map needs a world map / route (Stage 2)
	else
		button.Activated:Connect(function()
			HudBus.Toggle(info.Name)
		end)
	end
end

-- Touch: these menus fold into one expandable button (MobileHud.client.luau), so the column hides.
local UserInputService = game:GetService("UserInputService")
local function updateColumn()
	column.Visible = not HudBus.IsTouch()
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateColumn)
player:GetAttributeChangedSignal("ForceMobileHud"):Connect(updateColumn)
updateColumn()

-- Hotbar (bottom-centre) ----------------------------------------------------------------------------
-- TODO(brother): what goes in the 6 slots (tools? food?) and how the relic slot fills (Relics are Stage 2).

local SLOT = 52
local SLOT_GAP = 6

local hotbar = Instance.new("Frame")
hotbar.Name = "Hotbar"
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Position = UDim2.new(0.5, 0, 1, -12)
hotbar.Size = UDim2.fromOffset(7 * SLOT + 6 * SLOT_GAP + 10, SLOT)
hotbar.BackgroundTransparency = 1
hotbar.Parent = gui

for i = 1, 7 do
	local isRelic = i == 7
	local slot = Instance.new("TextLabel")
	slot.Name = if isRelic then "Relic" else `Slot{i}`
	slot.Size = UDim2.fromOffset(SLOT, SLOT)
	slot.Position = UDim2.fromOffset((i - 1) * (SLOT + SLOT_GAP) + (if isRelic then 10 else 0), 0)
	slot.BackgroundColor3 = DARK
	slot.BackgroundTransparency = 0.45
	slot.Font = Enum.Font.GothamBold
	slot.TextSize = if isRelic then 10 else 12
	slot.TextColor3 = LIGHT
	slot.TextTransparency = 0.4
	slot.TextXAlignment = if isRelic then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	slot.TextYAlignment = if isRelic then Enum.TextYAlignment.Center else Enum.TextYAlignment.Top
	slot.Text = if isRelic then "RELIC" else ` {i}`
	slot.Parent = hotbar
	corner(slot, 6)
	if isRelic then
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(220, 180, 80)
		stroke.Thickness = 2
		stroke.Parent = slot
	end
end

-- Objective: a card top-left (ObjectiveCard.client.luau, ideas.md #3). Crew portraits move down under it while it shows.

local OBJECTIVE_CARD_SPACE = 92 -- px the objective card takes above the crew portraits

-- Crew portraits (top-left, under the Roblox bar) -------------------------------------------------
-- Shown when your crew has 2+ people. TODO(brother): avatar pictures + alliance badge (Stage 2).

local crewFrame = Instance.new("Frame")
crewFrame.Name = "Crew"
crewFrame.Position = UDim2.fromOffset(16, 70)
crewFrame.Size = UDim2.fromOffset(180, Config.HUD_CREW_MAX_SHOWN * 40)
crewFrame.BackgroundTransparency = 1
crewFrame.Parent = gui

type Portrait = { frame: Frame, name: TextLabel, fill: Frame }
local portraits: { Portrait } = {}
for i = 1, Config.HUD_CREW_MAX_SHOWN do
	local frame = Instance.new("Frame")
	frame.Name = `Member{i}`
	frame.Position = UDim2.fromOffset(0, (i - 1) * 40)
	frame.Size = UDim2.fromOffset(180, 34)
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = 0.4
	frame.Visible = false
	frame.Parent = crewFrame
	corner(frame, 6)

	local name = Instance.new("TextLabel")
	name.Position = UDim2.fromOffset(8, 2)
	name.Size = UDim2.new(1, -16, 0, 18)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.GothamBold
	name.TextSize = 13
	name.TextColor3 = LIGHT
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Parent = frame

	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(8, 22)
	back.Size = UDim2.new(1, -16, 0, 6)
	back.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
	back.BorderSizePixel = 0
	back.Parent = frame

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
	fill.BorderSizePixel = 0
	fill.Parent = back

	portraits[i] = { frame = frame, name = name, fill = fill }
end

local function refreshCrew()
	local crewId = player:GetAttribute("CrewId")
	local members: { Player } = {}
	if crewId ~= nil then
		for _, other in Players:GetPlayers() do
			if other:GetAttribute("CrewId") == crewId then
				table.insert(members, other)
			end
		end
	end
	table.sort(members, function(a, b)
		if a == player or b == player then
			return a == player -- you first
		end
		return a.UserId < b.UserId
	end)
	local show = #members >= 2
	for i, portrait in portraits do
		local member = if show then members[i] else nil
		portrait.frame.Visible = member ~= nil
		if member then
			local leader = member:GetAttribute("CrewLeaderId") == member.UserId
			portrait.name.Text = (if leader then "★ " else "") .. member.DisplayName
			local character = member.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local fraction = if humanoid and humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
			portrait.fill.Size = UDim2.fromScale(fraction, 1)
		end
	end
end

task.spawn(function()
	while true do
		refreshCrew()
		task.wait(0.3)
	end
end)

local function refreshCrewSpot()
	local step = player:GetAttribute("ObjectiveStep")
	local cardShown = typeof(step) == "number" and step > 0
	crewFrame.Position = UDim2.fromOffset(16, 70 + (if cardShown then OBJECTIVE_CARD_SPACE else 0))
end
player:GetAttributeChangedSignal("ObjectiveStep"):Connect(refreshCrewSpot)
refreshCrewSpot()

-- Night: darker screen edges (design.md §8 "Night mimics: no HUD element") --------------------------

local nightGui = Instance.new("ScreenGui")
nightGui.Name = "NightEdges"
nightGui.ResetOnSpawn = false
nightGui.IgnoreGuiInset = true -- the whole screen, Roblox bar included
nightGui.DisplayOrder = -1 -- under every other HUD piece
nightGui.Parent = player:WaitForChild("PlayerGui")

local edges = Instance.new("CanvasGroup")
edges.Name = "Edges"
edges.Size = UDim2.fromScale(1, 1)
edges.BackgroundTransparency = 1
edges.GroupTransparency = 1
edges.Parent = nightGui

local function edge(rotation: number)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BorderSizePixel = 0
	frame.Parent = edges
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.22, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
end
for _, rotation in { 0, 90, 180, 270 } do
	edge(rotation)
end

-- A CanvasGroup at GroupTransparency 1 can still draw on some devices (the dark edges showed in the day:
-- brother A's phone test, 2026-12-09), so the gui is switched off outside the night as well.
nightGui.Enabled = false
local nightTween: Tween? = nil
local function refreshNight()
	local night = workspace:GetAttribute("IsNight") == true
	if nightTween then
		nightTween:Cancel()
	end
	if night then
		nightGui.Enabled = true
	end
	local tween = TweenService:Create(edges, TweenInfo.new(3), {
		GroupTransparency = if night then 1 - Config.HUD_NIGHT_EDGE_DARKNESS else 1,
	})
	nightTween = tween
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and workspace:GetAttribute("IsNight") ~= true then
			nightGui.Enabled = false
		end
	end)
	tween:Play()
end
workspace:GetAttributeChangedSignal("IsNight"):Connect(refreshNight)
refreshNight()
