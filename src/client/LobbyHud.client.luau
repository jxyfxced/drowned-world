--!strict
-- The Dock's screen (A-AI 2026-12-09; LobbyService). While Player attribute InLobby is true:
--   * the game HUD (bars, tool bar, compass, objective...) is hidden: nothing to do with it yet;
--   * a big title "THE DOCK" and one clear goal at the bottom: "Walk into a dome to play!";
--   * inside a dome (🔒 Private or 🌊 Everyone): a card with the count, a big timer and a red Leave button;
--   * a beep each second of the last 5, a horn at 0.
-- Display only: LobbyService decides who is aboard and when the boat leaves.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Lobby") :: RemoteEvent
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local HIDE = { "Pet", "Compass", "HudLayout", "HUD", "ObjectiveCard", "PlaceMarkers", "SurvivalHUD", "Toolbar", "MobileHud", "Hook", "Fishing", "RaftBuild", "RunGoals" }

local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Enabled = false
gui.Parent = playerGui

local title = Instance.new("TextLabel")
title.Name = "Title"
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.new(0.5, 0, 0, 12)
title.Size = UDim2.fromOffset(360, 54)
title.BackgroundColor3 = UiTheme.RIBBON
title.Font = UiTheme.TITLE_FONT
title.TextSize = 34
title.TextColor3 = UiTheme.TEXT
title.TextStrokeTransparency = 0.5
title.Text = "🏝️ THE DOCK"
title.Parent = gui
local tcorner = Instance.new("UICorner")
tcorner.CornerRadius = UDim.new(0, 16)
tcorner.Parent = title
local tstroke = Instance.new("UIStroke")
tstroke.Color = UiTheme.EDGE
tstroke.Thickness = 3
tstroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
tstroke.Parent = title

local goal = Instance.new("TextLabel")
goal.Name = "Goal"
goal.AnchorPoint = Vector2.new(0.5, 1)
goal.Position = UDim2.new(0.5, 0, 1, -40)
goal.Size = UDim2.fromOffset(460, 56)
goal.BackgroundColor3 = UiTheme.BODY
goal.BackgroundTransparency = 0.1
goal.Font = UiTheme.TITLE_FONT
goal.TextSize = 30
goal.TextColor3 = UiTheme.TEXT
goal.Text = "Walk into a dome to play!"
goal.Parent = gui
local gcorner = Instance.new("UICorner")
gcorner.CornerRadius = UDim.new(0, 16)
gcorner.Parent = goal
local gstroke = tstroke:Clone()
gstroke.Parent = goal
local bounce = Instance.new("UIScale")
bounce.Parent = goal
TweenService:Create(bounce, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.06 }):Play()

-- Aboard: the countdown card.
local card = Instance.new("Frame")
card.Name = "Aboard"
card.AnchorPoint = Vector2.new(0.5, 1)
card.Position = UDim2.new(0.5, 0, 1, -30)
card.Size = UDim2.fromOffset(420, 150)
card.Visible = false
card.Parent = gui
UiTheme.Skin(gui, card, "Boat", "⛵", function()
	remote:FireServer("Leave")
end)
local cardClose = card:FindFirstChild("Close")
if cardClose then
	cardClose:Destroy() -- the big Leave button below does it
end
local ribbon = card:FindFirstChild("Ribbon") :: TextLabel?

local count = Instance.new("TextLabel")
count.Name = "Count"
count.Position = UDim2.fromOffset(16, 30)
count.Size = UDim2.new(0.5, -16, 0, 60)
count.BackgroundTransparency = 1
count.Font = UiTheme.TITLE_FONT
count.TextSize = 40
count.TextColor3 = UiTheme.TEXT
count.Text = "1/4 👤"
count.Parent = card

local timer = Instance.new("TextLabel")
timer.Name = "Timer"
timer.Position = UDim2.new(0.5, 0, 0, 22)
timer.Size = UDim2.new(0.5, -16, 0, 76)
timer.BackgroundTransparency = 1
timer.Font = UiTheme.TITLE_FONT
timer.TextSize = 64
timer.TextColor3 = Color3.fromRGB(255, 225, 120)
timer.TextStrokeTransparency = 0.4
timer.Text = "20"
timer.Parent = card
local timerScale = Instance.new("UIScale")
timerScale.Parent = timer

local leave = Instance.new("TextButton")
leave.Name = "Leave"
leave.AnchorPoint = Vector2.new(0.5, 1)
leave.Position = UDim2.new(0.5, 0, 1, -10)
leave.Size = UDim2.fromOffset(200, 40)
leave.TextSize = 22
leave.Text = "Leave"
leave.Parent = card
UiTheme.Button(leave, "off")
leave.BackgroundColor3 = Color3.fromRGB(220, 75, 70)
leave.Activated:Connect(function()
	remote:FireServer("Leave")
end)

local beep = Instance.new("Sound")
beep.SoundId = "rbxassetid://7743999789" -- "countdown-beep", complexlint (Creator Store, free)
beep.Volume = 0.6
beep.SoundGroup = (require(script.Parent:WaitForChild("Audio")) :: any).Group("Sfx")
beep.Parent = gui
local horn = Instance.new("Sound")
horn.SoundId = "rbxassetid://9119077419" -- "Ship Horn Uss Constellation 2", ProSoundEffects (Creator Store, free)
horn.Volume = 0.8
horn.SoundGroup = (require(script.Parent:WaitForChild("Audio")) :: any).Group("Sfx")
horn.Parent = gui

-- Crew job: a button top-left ("🎣 Fisher") opens 3 big cards. Picking is saved (LobbyService -> SaveService).
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local jobButton = Instance.new("TextButton")
jobButton.Name = "Job"
jobButton.AnchorPoint = Vector2.new(0, 0.5)
jobButton.Position = UDim2.new(0, 14, 0.5, 0)
jobButton.Size = UDim2.fromOffset(170, 52)
jobButton.TextSize = 24
jobButton.Parent = gui
UiTheme.Button(jobButton, "plain")
local jobPulse = Instance.new("UIScale")
jobPulse.Parent = jobButton
TweenService:Create(jobPulse, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.05 }):Play()

local picker = Instance.new("Frame")
picker.Name = "JobPicker"
picker.AnchorPoint = Vector2.new(0.5, 0.5)
picker.Position = UDim2.fromScale(0.5, 0.5)
picker.Size = UDim2.fromOffset(600, 300)
picker.Visible = false
picker.Parent = gui
UiTheme.Skin(gui, picker, "Pick your job", "🧭", function()
	picker.Visible = false
end)
local row = Instance.new("Frame")
row.Name = "Cards"
row.BackgroundTransparency = 1
row.Position = UDim2.fromOffset(16, 40)
row.Size = UDim2.new(1, -32, 1, -56)
row.Parent = picker
local rowList = Instance.new("UIListLayout")
rowList.FillDirection = Enum.FillDirection.Horizontal
rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowList.Padding = UDim.new(0, 14)
rowList.Parent = row

type Card = { id: string, frame: Frame, pick: TextButton }
local cards: { Card } = {}
for i, c in Config.CLASSES do
	local card = Instance.new("Frame")
	card.Name = c.Id
	card.LayoutOrder = i
	card.Size = UDim2.new(1 / #Config.CLASSES, -10, 1, 0)
	card.Parent = row
	UiTheme.Row(card)
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromScale(0, 0.04)
	icon.Size = UDim2.fromScale(1, 0.36)
	icon.TextScaled = true
	icon.Text = c.Icon
	icon.Parent = card
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromScale(0, 0.4)
	name.Size = UDim2.fromScale(1, 0.15)
	name.Font = UiTheme.TITLE_FONT
	name.TextScaled = true
	name.TextColor3 = UiTheme.TEXT
	name.Text = c.Title
	name.Parent = card
	local perk = Instance.new("TextLabel")
	perk.BackgroundTransparency = 1
	perk.Position = UDim2.new(0.05, 0, 0.56, 0)
	perk.Size = UDim2.fromScale(0.9, 0.16)
	perk.Font = UiTheme.TITLE_FONT
	perk.TextScaled = true
	perk.TextColor3 = UiTheme.SOFT
	perk.Text = c.Perk
	perk.Parent = card
	local pick = Instance.new("TextButton")
	pick.AnchorPoint = Vector2.new(0.5, 1)
	pick.Position = UDim2.new(0.5, 0, 1, -8)
	pick.Size = UDim2.new(0.85, 0, 0.2, 0)
	pick.TextScaled = true
	pick.Parent = card
	UiTheme.Button(pick, "go")
	pick.Activated:Connect(function()
		remote:FireServer("Class", c.Id)
		task.delay(0.15, function()
			picker.Visible = false
		end)
	end)
	table.insert(cards, { id = c.Id, frame = card, pick = pick })
end

local function refreshJob()
	local id = player:GetAttribute("Class")
	local current = Config.CLASSES[1]
	for _, c in Config.CLASSES do
		if c.Id == id then
			current = c
		end
	end
	jobButton.Text = `{current.Icon} {current.Title}`
	for _, card in cards do
		local mine = card.id == current.Id
		card.pick.Text = if mine then "✓ Yours" else "Pick"
		UiTheme.Button(card.pick, if mine then "off" else "go")
	end
end
player:GetAttributeChangedSignal("Class"):Connect(refreshJob)
refreshJob()
jobButton.Activated:Connect(function()
	picker.Visible = not picker.Visible
end)
-- The Crew Jobs booth on the plaza (LobbyWorld, tag LobbyJobs) opens the same cards.
local function hookJobs(part: Instance)
	local prompt = part:FindFirstChildWhichIsA("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function()
			picker.Visible = true
		end)
	end
end
for _, p in CollectionService:GetTagged("LobbyJobs") do
	hookJobs(p)
end
CollectionService:GetInstanceAddedSignal("LobbyJobs"):Connect(hookJobs)

local hidden: { [ScreenGui]: boolean } = {} -- gui -> its Enabled before the Dock

local function setGameHud(show: boolean)
	if show then
		for g, was in hidden do
			if g.Parent then
				g.Enabled = was
			end
		end
		table.clear(hidden)
		return
	end
	for _, g in playerGui:GetChildren() do -- every copy (a place can hold a script twice)
		if g:IsA("ScreenGui") and table.find(HIDE, g.Name) then
			if hidden[g] == nil then
				hidden[g] = g.Enabled
			end
			g.Enabled = false
		end
	end
end

local function myBoat(): Model?
	local index = player:GetAttribute("LobbyBoat")
	if typeof(index) ~= "number" then
		return nil
	end
	for _, m in CollectionService:GetTagged("LobbyBoat") do
		if m:IsA("Model") and m:GetAttribute("Index") == index then
			return m
		end
	end
	return nil
end

local lastLeft: number? = nil
local function refresh()
	local inLobby = player:GetAttribute("InLobby") == true
	gui.Enabled = inLobby
	if not inLobby then
		setGameHud(true)
		card.Visible = false
		return
	end
	setGameHud(false) -- again each time: some HUD scripts turn themselves back on
	local boat = myBoat()
	card.Visible = boat ~= nil
	goal.Visible = boat == nil
	goal.Text = if player:GetAttribute("LobbyBlocked") == true then "🔒 Friends only! Try 🌊 Everyone"
		else "Walk into a dome to play!"
	if boat then
		local n = tonumber(boat:GetAttribute("Count")) or 1
		local seats = tonumber(boat:GetAttribute("Seats")) or 4
		local left = tonumber(boat:GetAttribute("Left"))
		if ribbon then
			ribbon.Text = tostring(boat:GetAttribute("Title") or "Play")
		end
		count.Text = if seats > 4 then `{n} 👤` else `{n}/{seats} 👤`
		timer.Text = if left then tostring(left) else "…"
		if left and left ~= lastLeft then
			timerScale.Scale = 1.3
			TweenService:Create(timerScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			if left <= 5 and left > 0 then
				beep:Play()
			end
			if left <= 1 then
				horn:Play()
			end
		end
		lastLeft = left
	else
		lastLeft = nil
	end
end

player:GetAttributeChangedSignal("InLobby"):Connect(refresh)
player:GetAttributeChangedSignal("LobbyBoat"):Connect(refresh)
task.spawn(function()
	while true do
		task.wait(0.25)
		if gui.Enabled or player:GetAttribute("InLobby") == true then
			refresh()
		end
	end
end)
refresh()
