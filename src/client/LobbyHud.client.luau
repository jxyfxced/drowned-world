--!strict
-- The Dock's screen (A-AI 2026-12-09; LobbyService). While Player attribute InLobby is true:
--   * the game HUD (bars, tool bar, compass, objective...) is hidden: nothing to do with it yet;
--   * a big title "THE DOCK" and one big green PLAY button at the bottom ("Press PLAY to start"; walking into a
--     dome works too);
--   * inside a dome (🔒 Private or 🌊 Everyone): a card with the count, a big timer and a red Leave button;
--   * a beep each second of the last 5, a horn at 0;
--   * one run per server (LobbyService, workspace "RunOpen"/"RunClosesAt"): "Hurry!" while late crews may still sail,
--     then PLAY says NEW GAME (a fresh server);
--   * "🎧 Best with headphones" over the screen from the last seconds of the countdown until just after you sail
--     (brother A 2026-12-11).
-- Display only: LobbyService decides who is aboard and when the boat leaves.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Lobby") :: RemoteEvent
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))

local HIDE = { "Pet", "Compass", "HudLayout", "HUD", "ObjectiveCard", "PlaceMarkers", "SurvivalHUD", "Toolbar", "MobileHud", "Hook", "Fishing", "RaftBuild", "RunGoals" }

local playerGui = player:WaitForChild("PlayerGui")

-- The run HUD stays hidden on the Dock the whole time (brother A 2026-12-10 and 2026-12-11: "in game hud buttons still
-- flicker in lobby they shouldn't be visible at all"). It used to be hidden again every 0.25 s, so a HUD script that
-- turned itself on showed for a moment, and on a real server the run HUD showed until the InLobby attribute arrived.
-- Now: until the server says otherwise you count as on the Dock (everyone joins there), and a run screen that turns
-- on while you're there is turned off again at once (remembered, so it shows when you sail).
local LOBBY_ON = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).LOBBY.Enabled == true
local function dockNow(): boolean
	local v = player:GetAttribute("InLobby")
	if v == nil then
		return LOBBY_ON
	end
	return v == true
end
local hidden: { [ScreenGui]: boolean } = {} -- gui -> its Enabled before the Dock (or turned on while there)
local function guard(g: Instance)
	if not g:IsA("ScreenGui") or not table.find(HIDE, g.Name) or g:GetAttribute("DockGuard") then
		return
	end
	g:SetAttribute("DockGuard", true)
	g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if g.Enabled and dockNow() then
			hidden[g] = true
			g.Enabled = false
		end
	end)
	if dockNow() then
		if hidden[g] == nil then
			hidden[g] = g.Enabled
		end
		g.Enabled = false
	end
end
playerGui.ChildAdded:Connect(guard)
for _, g in playerGui:GetChildren() do
	guard(g)
end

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
goal.Position = UDim2.new(0.5, 0, 1, -150)
goal.Size = UDim2.fromOffset(460, 56)
goal.BackgroundColor3 = UiTheme.BODY
goal.BackgroundTransparency = 0.1
goal.Font = UiTheme.TITLE_FONT
goal.TextSize = 30
goal.TextColor3 = UiTheme.TEXT
goal.Text = "Press PLAY to start"
goal.Parent = gui
local gcorner = Instance.new("UICorner")
gcorner.CornerRadius = UDim.new(0, 16)
gcorner.Parent = goal
local gstroke = tstroke:Clone()
gstroke.Parent = goal
local bounce = Instance.new("UIScale")
bounce.Parent = goal
TweenService:Create(bounce, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.06 }):Play()
-- A phone held sideways is ~340 high: the title ran into the day pill and the goal line into the PLAY button
-- (2026-12-10 phone test). There the big PLAY button says it all, so both words hide.
-- (fitShort, further down, also lifts the PLAY button, the boat card and the Classes button on phones)

-- One big green PLAY button (like the hits' lobbies): puts you in the 🌊 Everyone dome. Walking into a dome still works.
local play = Instance.new("TextButton")
play.Name = "Play"
play.AnchorPoint = Vector2.new(0.5, 1)
play.Position = UDim2.new(0.5, 0, 1, -24)
play.Size = UDim2.fromOffset(320, 92)
play.Text = ""
play.Parent = gui
UiTheme.Button(play, "go")
UiTheme.Outline(play, UiTheme.INK, 4)
local playText = Instance.new("TextLabel") -- a child label: the button's gloss gradient would tint its own text green
playText.BackgroundTransparency = 1
playText.Size = UDim2.fromScale(1, 1)
playText.Font = UiTheme.TITLE_FONT
playText.TextSize = 62
playText.TextColor3 = UiTheme.TEXT
playText.Text = "PLAY"
playText.ZIndex = play.ZIndex + 2
playText.Parent = play
UiTheme.Text(playText, 62)
local glowStroke = Instance.new("UIStroke")
glowStroke.Color = Color3.fromRGB(255, 240, 90)
glowStroke.Thickness = 6
glowStroke.Transparency = 0.2
glowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
glowStroke.Parent = play
TweenService:Create(glowStroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.8 }):Play()
play.Activated:Connect(function()
	remote:FireServer("Play")
end)
-- The arrow bounces inside a holder that sits on top of the PLAY button (fitShort moves the holder on phones).
local arrowHolder = Instance.new("Frame")
arrowHolder.Name = "ArrowHolder"
arrowHolder.AnchorPoint = Vector2.new(0.5, 1)
arrowHolder.BackgroundTransparency = 1
arrowHolder.Position = UDim2.new(0.5, 0, 1, -118)
arrowHolder.Size = UDim2.fromOffset(60, 40)
arrowHolder.Parent = gui
local arrow = Instance.new("TextLabel")
arrow.Name = "Arrow"
arrow.BackgroundTransparency = 1
arrow.Position = UDim2.new()
arrow.Size = UDim2.fromScale(1, 1)
arrow.Font = UiTheme.TITLE_FONT
arrow.TextSize = 40
arrow.TextColor3 = UiTheme.TEXT
arrow.Text = "⬇"
arrow.Parent = arrowHolder
TweenService:Create(arrow, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromOffset(0, 12) }):Play()

-- Aboard: a slim dark bar at the bottom middle, where PLAY was (brother A 2026-12-10: the old wooden card filled the
-- middle of a phone screen and covered the people on the boat). "1/4 👤   18   [Leave]".
local card = Instance.new("Frame")
card.Name = "Aboard"
card.AnchorPoint = Vector2.new(0.5, 1)
card.Position = UDim2.new(0.5, 0, 1, -22)
card.Size = UDim2.fromOffset(330, 62)
card.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
card.BackgroundTransparency = 0.2
card.Visible = false
card.Parent = gui
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = card
	UiTheme.Outline(card, UiTheme.INK, 3)
end
local ribbon: TextLabel? = nil

local count = Instance.new("TextLabel")
count.Name = "Count"
count.Position = UDim2.fromScale(0.04, 0.1)
count.Size = UDim2.fromScale(0.3, 0.8)
count.BackgroundTransparency = 1
count.Font = UiTheme.TITLE_FONT
count.TextScaled = true
count.TextColor3 = UiTheme.TEXT
count.Text = "1/5 👤"
count.Parent = card
UiTheme.Word(count)

local timer = Instance.new("TextLabel")
timer.Name = "Timer"
timer.Position = UDim2.fromScale(0.34, 0.02)
timer.Size = UDim2.fromScale(0.24, 0.96)
timer.BackgroundTransparency = 1
timer.Font = UiTheme.TITLE_FONT
timer.TextScaled = true
timer.TextColor3 = Color3.fromRGB(255, 225, 120)
timer.Text = "20"
timer.Parent = card
UiTheme.Word(timer)
timer.TextColor3 = Color3.fromRGB(255, 225, 120)
local timerScale = Instance.new("UIScale")
timerScale.Parent = timer

local leave = Instance.new("TextButton")
leave.Name = "Leave"
leave.AnchorPoint = Vector2.new(1, 0.5)
leave.Position = UDim2.new(1, -8, 0.5, 0)
leave.Size = UDim2.new(0.38, 0, 1, -14)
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

-- Stack PLAY cleanly above the unified bottom lobby dock bar on desktop & mobile
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local function fitShort()
	local cam = workspace.CurrentCamera
	local short = cam ~= nil and cam.ViewportSize.Y < 500
	local panelOpen = player:GetAttribute("PanelOpen") == true
	title.Visible = not short and not panelOpen
	goal.Visible = not short and not panelOpen and player:GetAttribute("LobbyBoat") == nil
	play.Size = if short then UDim2.fromOffset(192, 52) else UDim2.fromOffset(250, 68)
	play.Position = UDim2.new(0.5, 0, 1, if short then -68 else -88)
	playText.TextSize = if short then 36 else 46
	arrowHolder.Position = UDim2.new(0.5, 0, 1, -160)
	arrowHolder.Visible = not short and not panelOpen
	card.Position = UDim2.new(0.5, 0, 1, if short then -68 else -88)
	card.Size = if short then UDim2.fromOffset(280, 52) else UDim2.fromOffset(330, 60)
	goal.Position = UDim2.new(0.5, 0, 1, -202)
end
fitShort()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitShort)
end
-- Ready-to-level-up red dot (parented onto the unified bottom-dock Classes button below)
local jobDot = Instance.new("Frame")
jobDot.Name = "Dot"
jobDot.AnchorPoint = Vector2.new(0.5, 0.5)
jobDot.Position = UDim2.new(1, -6, 0, 6)
jobDot.Size = UDim2.fromOffset(18, 18)
jobDot.BackgroundColor3 = Color3.fromRGB(235, 40, 40)
jobDot.Visible = false
Instance.new("UICorner", jobDot).CornerRadius = UDim.new(0.5, 0)
local dotRing = Instance.new("UIStroke")
dotRing.Thickness = 2.5
dotRing.Color = Color3.new(1, 1, 1)
dotRing.Parent = jobDot

-- Nautical Parchment & Weathered-Wood Class Showcase Overlay (transparent center reveals Live 3D Boathouse Booth)
local WOOD_DARK = Color3.fromRGB(68, 44, 28)
local WOOD_MID = Color3.fromRGB(108, 72, 44)
local PARCHMENT = Color3.fromRGB(242, 232, 206)
local PARCHMENT_DARK = Color3.fromRGB(218, 202, 168)
local INK_DARK = Color3.fromRGB(42, 30, 20)
local GOLD_ACCENT = Color3.fromRGB(240, 192, 68)
local SEA_GREEN = Color3.fromRGB(48, 178, 112)

local picker = Instance.new("Frame")
picker.Name = "JobPicker"
picker.Size = UDim2.fromScale(1, 1)
picker.Position = UDim2.new(0, 0, 0, 0)
picker.BackgroundTransparency = 1
picker.Visible = false
picker.ZIndex = 10
picker.Parent = gui

local function woodPanel(parent: Instance, name: string, pos: UDim2, size: UDim2, anchor: Vector2?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchor or Vector2.zero
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = PARCHMENT
	f.BackgroundTransparency = 0.04
	f.Parent = parent
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 14)
	local st = Instance.new("UIStroke")
	st.Color = WOOD_DARK
	st.Thickness = 4
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = f
	return f
end

local function textLabel(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3?, font: Enum.Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.TextScaled = true
	t.Font = font or UiTheme.TITLE_FONT
	t.TextColor3 = color or INK_DARK
	t.Parent = parent
	return t
end

local JobLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JobLook"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo")) :: any
local jobsRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Jobs") :: RemoteEvent
local selected: string = Config.CLASS_DEFAULT

local function levelOf(id: string): number
	return tonumber(player:GetAttribute("Job_" .. id)) or 0
end

-- LEFT PANEL: SUNNY BAY ROSTER (scrollable parchment list with portrait, name, 1-5 star rarity, EQUIPPED/OWNED/Diamond badge)
local rosterPanel = woodPanel(picker, "Roster", UDim2.new(0, 16, 0.5, 0), UDim2.new(0.24, 0, 0.82, 0), Vector2.new(0, 0.5))
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(190, 260)
	c.MaxSize = Vector2.new(290, 620)
	c.Parent = rosterPanel
end
local rosterHead = Instance.new("Frame")
rosterHead.Size = UDim2.new(1, 0, 0, 56)
rosterHead.BackgroundColor3 = WOOD_DARK
rosterHead.Parent = rosterPanel
Instance.new("UICorner", rosterHead).CornerRadius = UDim.new(0, 12)
local rosterTitle = textLabel(rosterHead, "Title", UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 26), GOLD_ACCENT, Enum.Font.GothamBlack)
rosterTitle.Text = "⚓ SUNNY BAY ROSTER"
local rosterTimer = textLabel(rosterHead, "RotateTimer", UDim2.fromOffset(10, 30), UDim2.new(1, -20, 0, 20), PARCHMENT, Enum.Font.GothamBold)
rosterTimer.Text = "⏱️ Shop rotates in 02:00:00"

local list = Instance.new("ScrollingFrame")
list.Name = "Jobs"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Position = UDim2.new(0, 8, 0, 62)
list.Size = UDim2.new(1, -16, 1, -70)
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = WOOD_MID
list.Parent = rosterPanel
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 7)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list

-- TOP CENTER: LVL 2 / 3 / 4 MASTERY BAR + HERO TITLE
local masteryPanel = woodPanel(picker, "Mastery", UDim2.new(0.5, 0, 0, 14), UDim2.new(0.42, 0, 0, 108), Vector2.new(0.5, 0))
masteryPanel.BackgroundColor3 = WOOD_DARK
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(260, 92)
	c.MaxSize = Vector2.new(470, 114)
	c.Parent = masteryPanel
end
local jobName = textLabel(masteryPanel, "HeroName", UDim2.new(0, 14, 0, 6), UDim2.new(0.66, -14, 0, 30), GOLD_ACCENT, Enum.Font.GothamBlack)
jobName.TextXAlignment = Enum.TextXAlignment.Left
local jobStars = textLabel(masteryPanel, "Stars", UDim2.new(0.66, 0, 0, 8), UDim2.new(0.34, -14, 0, 26), Color3.fromRGB(255, 224, 105), Enum.Font.GothamBold)
jobStars.TextXAlignment = Enum.TextXAlignment.Right
local bubble = textLabel(masteryPanel, "Line", UDim2.new(0, 14, 0, 34), UDim2.new(1, -28, 0, 20), PARCHMENT, Enum.Font.FredokaOne)
bubble.TextXAlignment = Enum.TextXAlignment.Left

local barTrack = Instance.new("Frame")
barTrack.Name = "MasteryTrack"
barTrack.Position = UDim2.new(0, 14, 0, 60)
barTrack.Size = UDim2.new(0.68, -18, 0, 24)
barTrack.BackgroundColor3 = Color3.fromRGB(36, 24, 16)
barTrack.Parent = masteryPanel
Instance.new("UICorner", barTrack).CornerRadius = UDim.new(0, 8)
local barFill = Instance.new("Frame")
barFill.Name = "Fill"
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = GOLD_ACCENT
barFill.BorderSizePixel = 0
barFill.Parent = barTrack
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 8)
local masteryLabel = textLabel(barTrack, "Text", UDim2.fromOffset(6, 2), UDim2.new(1, -12, 1, -4), Color3.new(1, 1, 1), Enum.Font.GothamBold)
UiTheme.Word(masteryLabel)

local upgrade = Instance.new("TextButton")
upgrade.Name = "Upgrade"
upgrade.Position = UDim2.new(0.68, 2, 0, 56)
upgrade.Size = UDim2.new(0.32, -16, 0, 34)
upgrade.BackgroundColor3 = SEA_GREEN
upgrade.TextColor3 = Color3.new(1, 1, 1)
upgrade.Font = Enum.Font.GothamBlack
upgrade.TextScaled = true
upgrade.Text = "LVL UP"
upgrade.Parent = masteryPanel
Instance.new("UICorner", upgrade).CornerRadius = UDim.new(0, 9)

-- DRAG-TO-SPIN HIT AREA IN CENTER (transparent over the Live 3D Boathouse Booth)
local spinZone = Instance.new("Frame")
spinZone.Name = "SpinZone"
spinZone.AnchorPoint = Vector2.new(0.5, 0.5)
spinZone.Position = UDim2.fromScale(0.5, 0.52)
spinZone.Size = UDim2.fromScale(0.38, 0.56)
spinZone.BackgroundTransparency = 1
spinZone.Parent = picker
local spinHint = textLabel(spinZone, "Hint", UDim2.new(0, 0, 1, -24), UDim2.new(1, 0, 0, 20), PARCHMENT, Enum.Font.GothamMedium)
spinHint.Text = "↔ Drag or Right-Stick to Rotate"
UiTheme.Word(spinHint)

-- RIGHT PANEL: CLASS PERKS (Pinned Starter Item Card + Base Passives + Stacked Lvl 2 / Lvl 3 / Lvl 4 Perk Cards)
local perksPanel = woodPanel(picker, "Perks", UDim2.new(1, -16, 0.5, 0), UDim2.new(0.25, 0, 0.82, 0), Vector2.new(1, 0.5))
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(200, 260)
	c.MaxSize = Vector2.new(300, 620)
	c.Parent = perksPanel
end
local perksHead = Instance.new("Frame")
perksHead.Size = UDim2.new(1, 0, 0, 42)
perksHead.BackgroundColor3 = WOOD_DARK
perksHead.Parent = perksPanel
Instance.new("UICorner", perksHead).CornerRadius = UDim.new(0, 12)
local perksTitle = textLabel(perksHead, "Title", UDim2.fromOffset(10, 4), UDim2.new(1, -20, 1, -8), GOLD_ACCENT, Enum.Font.GothamBlack)
perksTitle.Text = "📜 CLASS PERKS"

local perksScroll = Instance.new("ScrollingFrame")
perksScroll.Name = "Scroll"
perksScroll.BackgroundTransparency = 1
perksScroll.BorderSizePixel = 0
perksScroll.Position = UDim2.new(0, 8, 0, 48)
perksScroll.Size = UDim2.new(1, -16, 1, -56)
perksScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
perksScroll.CanvasSize = UDim2.new()
perksScroll.ScrollBarThickness = 6
perksScroll.ScrollBarImageColor3 = WOOD_MID
perksScroll.Parent = perksPanel
local perksLayout = Instance.new("UIListLayout")
perksLayout.Padding = UDim.new(0, 7)
perksLayout.SortOrder = Enum.SortOrder.LayoutOrder
perksLayout.Parent = perksScroll

local function perkCard(order: number, heading: string, body: string, bg: Color3, border: Color3, locked: boolean): Frame
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -4, 0, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundColor3 = bg
	f.Parent = perksScroll
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 10)
	local st = Instance.new("UIStroke")
	st.Color = border
	st.Thickness = 2
	st.Parent = f
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = f
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 3)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = f
	local h = Instance.new("TextLabel")
	h.LayoutOrder = 1
	h.BackgroundTransparency = 1
	h.Size = UDim2.new(1, 0, 0, 18)
	h.Font = Enum.Font.GothamBlack
	h.TextSize = 14
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = if locked then Color3.fromRGB(115, 96, 76) else WOOD_DARK
	h.Text = heading
	h.Parent = f
	local b = Instance.new("TextLabel")
	b.LayoutOrder = 2
	b.BackgroundTransparency = 1
	b.Size = UDim2.new(1, 0, 0, 0)
	b.AutomaticSize = Enum.AutomaticSize.Y
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 13
	b.TextWrapped = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextColor3 = if locked then Color3.fromRGB(110, 96, 80) else INK_DARK
	b.Text = body
	b.Parent = f
	return f
end

-- BOTTOM CENTER: BOLD EQUIP / UNEQUIP / BUY + EXIT BUTTONS
local bottomBar = Instance.new("Frame")
bottomBar.Name = "BottomActions"
bottomBar.AnchorPoint = Vector2.new(0.5, 1)
bottomBar.Position = UDim2.new(0.5, 0, 1, -18)
bottomBar.Size = UDim2.fromOffset(380, 56)
bottomBar.BackgroundTransparency = 1
bottomBar.Parent = picker

local action = Instance.new("TextButton")
action.Name = "Action"
action.Position = UDim2.new(0, 0, 0, 0)
action.Size = UDim2.new(0.62, -6, 1, 0)
action.Font = Enum.Font.GothamBlack
action.TextScaled = true
action.TextColor3 = Color3.new(1, 1, 1)
action.Text = "EQUIP"
action.Parent = bottomBar
Instance.new("UICorner", action).CornerRadius = UDim.new(0, 12)
UiTheme.Outline(action, WOOD_DARK, 3)

local exitBtn = Instance.new("TextButton")
exitBtn.Name = "Exit"
exitBtn.Position = UDim2.new(0.62, 6, 0, 0)
exitBtn.Size = UDim2.new(0.38, -6, 1, 0)
exitBtn.BackgroundColor3 = Color3.fromRGB(185, 62, 54)
exitBtn.Font = Enum.Font.GothamBlack
exitBtn.TextScaled = true
exitBtn.TextColor3 = Color3.new(1, 1, 1)
exitBtn.Text = "EXIT"
exitBtn.Parent = bottomBar
Instance.new("UICorner", exitBtn).CornerRadius = UDim.new(0, 12)
UiTheme.Outline(exitBtn, WOOD_DARK, 3)

type Row = { id: string, button: TextButton, state: TextLabel, face: ViewportFrame, stroke: UIStroke }
local rows: { Row } = {}
local boothHero: Model? = nil
local boothStageCF = CFrame.new()
local boothYaw = 0
local boothCamTween: Tween? = nil
local refreshPicker: () -> ()
local closePicker: () -> ()

-- Build centered portrait thumbnail for each roster row so every head & tall hat fits cleanly without clipping
local function paintFace(r: Row)
	r.face:ClearAllChildren()
	local job = JobLook.Find(r.id)
	if not job then
		return
	end
	local m = JobLook.Build(job, CFrame.new())
	m.Parent = r.face
	local cam = Instance.new("Camera")
	cam.FieldOfView = 36
	cam.CFrame = CFrame.lookAt(Vector3.new(0.25, 5.15, -6.15), Vector3.new(0, 4.95, 0))
	cam.Parent = r.face
	r.face.CurrentCamera = cam
end

for i, c in Config.CLASSES do
	local b = Instance.new("TextButton")
	b.Name = c.Id
	b.LayoutOrder = i
	b.Size = UDim2.new(1, -4, 0, 68)
	b.BackgroundColor3 = PARCHMENT_DARK
	b.Text = ""
	b.AutoButtonColor = true
	b.Parent = list
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Picked"
	stroke.Thickness = 3
	stroke.Color = c.Accent or GOLD_ACCENT
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	stroke.Parent = b

	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 5, 1, -8)
	accentBar.Position = UDim2.fromOffset(4, 4)
	accentBar.BackgroundColor3 = c.Accent or GOLD_ACCENT
	accentBar.BorderSizePixel = 0
	accentBar.Parent = b
	Instance.new("UICorner", accentBar).CornerRadius = UDim.new(0, 3)

	local face = Instance.new("ViewportFrame")
	face.Name = "Face"
	face.BackgroundColor3 = Color3.fromRGB(28, 38, 54)
	face.BackgroundTransparency = 0.08
	face.Position = UDim2.fromOffset(13, 6)
	face.Size = UDim2.fromOffset(54, 56)
	face.Ambient = Color3.fromRGB(165, 172, 185)
	face.LightColor = Color3.fromRGB(255, 244, 224)
	face.LightDirection = Vector3.new(0.6, -0.5, 0.8)
	face.Parent = b
	Instance.new("UICorner", face).CornerRadius = UDim.new(0, 8)

	local titleTag = textLabel(b, "Title", UDim2.new(0, 74, 0, 6), UDim2.new(1, -80, 0, 22), INK_DARK, Enum.Font.GothamBlack)
	titleTag.TextXAlignment = Enum.TextXAlignment.Left
	titleTag.Text = `{c.Icon} {c.Title}`

	local rarityTag = textLabel(b, "Stars", UDim2.new(0, 74, 0, 28), UDim2.new(1, -80, 0, 16), Color3.fromRGB(190, 130, 22), Enum.Font.GothamBold)
	rarityTag.TextXAlignment = Enum.TextXAlignment.Left
	rarityTag.Text = string.rep("★", c.Stars) .. string.rep("☆", math.max(0, 5 - c.Stars))

	local state = textLabel(b, "State", UDim2.new(0, 74, 0, 45), UDim2.new(1, -80, 0, 18), WOOD_DARK, Enum.Font.GothamBold)
	state.TextXAlignment = Enum.TextXAlignment.Left

	b.Activated:Connect(function()
		selected = c.Id
		boothYaw = 0
		refreshPicker()
	end)
	table.insert(rows, { id = c.Id, button = b, state = state, face = face, stroke = stroke })
end

local function findShowcaseBooth(): (BasePart?, BasePart?)
	for _, m in CollectionService:GetTagged("ClassShowcaseBooth") do
		if m:IsA("Model") then
			local st = m:FindFirstChild("StageCenter")
			local ca = m:FindFirstChild("CameraAnchor")
			if st and st:IsA("BasePart") and ca and ca:IsA("BasePart") then
				return st, ca
			end
		end
	end
	return nil, nil
end

local function spawnBoothHero(job: { [string]: any })
	if boothHero then
		boothHero:Destroy()
		boothHero = nil
	end
	local st, _ = findShowcaseBooth()
	if not st then
		return
	end
	local feet = st:GetAttribute("StageFeetCF")
	boothStageCF = if typeof(feet) == "CFrame" then feet else st.CFrame * CFrame.new(0, 0.3, 0)
	local m = JobLook.Build(job, boothStageCF)
	m.Name = "ShowcaseHero_" .. job.Id
	m.Parent = workspace
	boothHero = m
end

local function perkSummary(lv: { [string]: any }): string
	local out = {}
	for _, ln in JobLook.PerkLines(lv) do
		if not string.find(ln, "Start with") then
			table.insert(out, ln)
		end
	end
	return if #out > 0 then table.concat(out, "\n") else "Enhanced survival mastery"
end

local function currentClassStock(): { [string]: boolean }
	local cfg = Config.CLASS_SHOP
	local slot = math.floor(os.time() / math.max(cfg.RotateSeconds, 60))
	local rng = Random.new(slot * 31337 + 9001)
	local paid = {}
	for i, c in Config.CLASSES do
		if i > Config.FREE_JOBS then
			table.insert(paid, c.Id)
		end
	end
	local out: { [string]: boolean } = {}
	for _ = 1, math.min(cfg.StockCount, #paid) do
		local idx = rng:NextInteger(1, #paid)
		local picked = table.remove(paid, idx)
		if picked then
			out[picked] = true
		end
	end
	return out
end

refreshPicker = function()
	local job = JobLook.Find(selected) or Config.CLASSES[1]
	local level = levelOf(job.Id)
	local mine = player:GetAttribute("Class") == job.Id
	local stock = currentClassStock()
	local rotSec = math.max(Config.CLASS_SHOP.RotateSeconds, 60)
	local rotLeft = rotSec - (os.time() % rotSec)
	rosterTimer.Text = string.format("⏱️ Shop rotates in %02d:%02d:%02d", math.floor(rotLeft / 3600), math.floor((rotLeft % 3600) / 60), rotLeft % 60)

	for _, r in rows do
		local lv = levelOf(r.id)
		local c = JobLook.Find(r.id)
		local isEq = player:GetAttribute("Class") == r.id
		if isEq then
			r.state.Text = `✓ EQUIPPED · Lv {lv}`
			r.state.TextColor3 = Color3.fromRGB(28, 128, 72)
		elseif lv > 0 then
			r.state.Text = `OWNED · Lv {lv}`
			r.state.TextColor3 = Color3.fromRGB(48, 86, 138)
		elseif c and c.Price[1] > 0 then
			if stock[r.id] then
				r.state.Text = `💎 {c.Price[1]} · IN STOCK`
				r.state.TextColor3 = Color3.fromRGB(162, 86, 22)
			else
				r.state.Text = `⏳ ROTATING · 💎 {c.Price[1]}`
				r.state.TextColor3 = Color3.fromRGB(122, 108, 92)
			end
		else
			r.state.Text = "FREE"
			r.state.TextColor3 = Color3.fromRGB(28, 128, 72)
		end
		r.button.BackgroundColor3 = if r.id == job.Id then PARCHMENT else PARCHMENT_DARK
		r.stroke.Enabled = r.id == job.Id
	end

	if picker.Visible and (not boothHero or boothHero.Name ~= "ShowcaseHero_" .. job.Id) then
		spawnBoothHero(job)
	end

	local hero = JobLook.Hero(job)
	jobName.Text = if hero then `{job.Icon} {job.Title} — {hero.Hero}` else `{job.Icon} {job.Title}`
	jobStars.Text = string.rep("★", job.Stars) .. `  Lv {math.max(level, 1)}/{#job.Levels}`
	bubble.Text = if hero then `“{hero.Line}”` else ""

	-- Top-center mastery bar & level-up / optional Diamond skip
	if level == 0 then
		barFill.Size = UDim2.fromScale(0, 1)
		masteryLabel.Text = `Unlock for 💎 {job.Price[1]} to start Mastery`
		upgrade.Visible = false
	elseif level >= #job.Levels then
		barFill.Size = UDim2.fromScale(1, 1)
		barFill.BackgroundColor3 = SEA_GREEN
		masteryLabel.Text = `★ MAX MASTERY (LVL {#job.Levels})`
		upgrade.Visible = false
	else
		local nextLv = level + 1
		local quest = JobLook.Quest(job.Id, nextLv)
		local have = if quest then JobLook.StatOf(player, quest.Stat) else 1
		local goalN = if quest then quest.Goal else 1
		local ratio = math.clamp(have / math.max(goalN, 1), 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
		barFill.BackgroundColor3 = if ratio >= 1 then SEA_GREEN else GOLD_ACCENT
		masteryLabel.Text = if quest then `LVL {nextLv}: {quest.Icon} {quest.Text} ({math.min(have, goalN)}/{goalN})` else `LVL {nextLv} READY`
		upgrade.Visible = true
		if ratio >= 1 then
			upgrade.Text = `⬆️ LVL {nextLv} FREE`
			upgrade.BackgroundColor3 = SEA_GREEN
		else
			local skipCost = if job.SkipPrice then (job.SkipPrice[nextLv] or 60) else 60
			upgrade.Text = `⚡ SKIP 💎 {skipCost}`
			upgrade.BackgroundColor3 = Color3.fromRGB(168, 92, 210)
		end
	end

	-- Right panel: Pinned Starter Gear + Base Passives + Stacked Lvl 2 / 3 / 4 Perk Cards
	for _, ch in perksScroll:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	local showLv = math.max(level, 1)
	local starterLines = {}
	local starterMap = job.Levels[showLv] and job.Levels[showLv].Starter
	if starterMap then
		local keys = {}
		for k in starterMap do
			table.insert(keys, k)
		end
		table.sort(keys)
		for _, k in keys do
			local info = ItemInfo.Get(k)
			table.insert(starterLines, `{info.Icon} {starterMap[k]}× {info.Title}`)
		end
	end
	perkCard(1, "📌 STARTER GEAR", if #starterLines > 0 then table.concat(starterLines, "   ") else "Standard survival kit", Color3.fromRGB(255, 245, 212), GOLD_ACCENT, false)
	perkCard(2, "⚓ BASE PASSIVES (LVL 1)", perkSummary(job.Levels[1]), PARCHMENT, WOOD_MID, false)
	for lvIdx = 2, #job.Levels do
		local unlocked = level >= lvIdx
		local badge = if unlocked then `✓ LVL {lvIdx} UNLOCKED` else `🔒 LVL {lvIdx} MASTERY`
		local bg = if unlocked then Color3.fromRGB(224, 248, 228) else PARCHMENT_DARK
		local brd = if unlocked then SEA_GREEN else Color3.fromRGB(145, 128, 102)
		perkCard(lvIdx + 1, badge, perkSummary(job.Levels[lvIdx]), bg, brd, not unlocked)
	end

	-- Bottom center EQUIP / UNEQUIP / BUY (respects 2-hour Class Shop rotation for unowned paid classes)
	if level == 0 then
		if stock[job.Id] or job.Price[1] <= 0 then
			action.Text = `BUY  💎 {job.Price[1]}`
			action.BackgroundColor3 = Color3.fromRGB(218, 132, 34)
		else
			action.Text = "⏳ ROTATING SOON"
			action.BackgroundColor3 = Color3.fromRGB(115, 102, 86)
		end
	elseif mine then
		if job.Id ~= Config.CLASS_DEFAULT then
			action.Text = "UNEQUIP"
			action.BackgroundColor3 = Color3.fromRGB(112, 92, 74)
		else
			action.Text = "✓ EQUIPPED"
			action.BackgroundColor3 = Color3.fromRGB(78, 108, 92)
		end
	else
		action.Text = "EQUIP"
		action.BackgroundColor3 = SEA_GREEN
	end
end

-- Red dot on Classes button: active class ready to level up for free
local function refreshDot()
	local id = player:GetAttribute("Class")
	local job = JobLook.Find(id)
	local level = if job then levelOf(job.Id) else 0
	local can = false
	if job and level >= 1 and level < #job.Levels then
		local quest = JobLook.Quest(job.Id, level + 1)
		can = quest == nil or JobLook.StatOf(player, quest.Stat) >= quest.Goal
	end
	jobDot.Visible = can
end
player.AttributeChanged:Connect(function(attr)
	if attr == "Pearls" or attr == "Class" or attr == "BestDay" or attr:sub(1, 5) == "Stat_" or attr:sub(1, 4) == "Job_" then
		refreshDot()
		if picker.Visible or attr:sub(1, 5) == "Stat_" or attr == "BestDay" then
			refreshPicker()
		end
	end
end)
task.defer(refreshDot)

local function doPrimaryAction()
	local level = levelOf(selected)
	if level == 0 then
		jobsRemote:FireServer("Buy", selected)
	elseif player:GetAttribute("Class") == selected then
		if selected ~= Config.CLASS_DEFAULT then
			remote:FireServer("Class", Config.CLASS_DEFAULT)
		end
	else
		remote:FireServer("Class", selected)
	end
end

local function doUpgradeAction()
	local job = JobLook.Find(selected)
	if not job then
		return
	end
	local level = levelOf(job.Id)
	if level < 1 or level >= #job.Levels then
		return
	end
	local quest = JobLook.Quest(job.Id, level + 1)
	local have = if quest then JobLook.StatOf(player, quest.Stat) else 1
	if not quest or have >= quest.Goal then
		jobsRemote:FireServer("Buy", job.Id)
	else
		jobsRemote:FireServer("SkipMastery", job.Id)
	end
end

action.Activated:Connect(doPrimaryAction)
upgrade.Activated:Connect(doUpgradeAction)

closePicker = function()
	if not picker.Visible then
		return
	end
	picker.Visible = false
	player:SetAttribute("PanelOpen", false)
	if boothCamTween then
		boothCamTween:Cancel()
		boothCamTween = nil
	end
	if boothHero then
		boothHero:Destroy()
		boothHero = nil
	end
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
end

exitBtn.Activated:Connect(closePicker)

-- Drag-to-spin + Controller navigation (D-Pad / L1 / R1 browse, Right-Stick spin, A Equip/Buy, Y Level Up, B Exit)
do
	local UIS = game:GetService("UserInputService")
	local RunService = game:GetService("RunService")
	local dragging = false
	local lastDragX = 0
	local stickX = 0

	spinZone.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			lastDragX = input.Position.X
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local dx = input.Position.X - lastDragX
			lastDragX = input.Position.X
			boothYaw += dx * 0.012
		elseif picker.Visible and input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stickX = if math.abs(input.Position.X) > 0.18 then input.Position.X else 0
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stickX = 0
		end
	end)

	local function stepClass(delta: number)
		local total = #Config.CLASSES
		if total == 0 then
			return
		end
		local idx = 1
		for i, c in Config.CLASSES do
			if c.Id == selected then
				idx = i
				break
			end
		end
		idx = ((idx - 1 + delta) % total) + 1
		selected = Config.CLASSES[idx].Id
		boothYaw = 0
		refreshPicker()
	end
	UIS.InputBegan:Connect(function(input, _processed)
		if not picker.Visible then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.DPadLeft or kc == Enum.KeyCode.DPadUp then
			stepClass(-1)
		elseif kc == Enum.KeyCode.ButtonR1 or kc == Enum.KeyCode.DPadRight or kc == Enum.KeyCode.DPadDown then
			stepClass(1)
		elseif kc == Enum.KeyCode.ButtonA then
			doPrimaryAction()
		elseif kc == Enum.KeyCode.ButtonY and upgrade.Visible then
			doUpgradeAction()
		elseif kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.Escape then
			closePicker()
		end
	end)

	-- Animate live Boathouse Booth hero + all 8 Marina pedestal heroes smoothly
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		if picker.Visible and boothHero and boothHero.Parent then
			if math.abs(stickX) > 0.18 then
				boothYaw += stickX * dt * 2.4
			end
			JobLook.AnimateHero(boothHero, boothStageCF * CFrame.Angles(0, boothYaw, 0), now)
		end
		if player:GetAttribute("InLobby") == true then
			local idx = 0
			for _, m in CollectionService:GetTagged("LobbyHeroRig") do
				if m:IsA("Model") and m.Parent then
					idx += 1
					local feet = m:GetAttribute("PedestalFeetCF")
					if typeof(feet) == "CFrame" then
						JobLook.AnimateHero(m, feet, now + idx * 0.65)
					end
				end
			end
		end
	end)
end

player:GetAttributeChangedSignal("JobQuestFail"):Connect(function()
	upgrade.Text = "Do mastery first"
	task.delay(1.2, refreshPicker)
end)
player:GetAttributeChangedSignal("JobBuyFail"):Connect(function()
	local b = if levelOf(selected) == 0 then action else upgrade
	b.Text = "Not enough 💎"
	task.delay(1.2, refreshPicker)
end)
for _, c in Config.CLASSES do
	player:GetAttributeChangedSignal("Job_" .. c.Id):Connect(refreshPicker)
end

local facesDrawn = false
local function drawFaces()
	facesDrawn = true
	for _, r in rows do
		paintFace(r)
	end
end

local function openPicker(id: string?)
	if not facesDrawn then
		drawFaces()
	end
	selected = if id and JobLook.Find(id) then id else (player:GetAttribute("Class") :: string?) or Config.CLASS_DEFAULT
	boothYaw = 0
	picker.Visible = true
	player:SetAttribute("PanelOpen", true)
	refreshPicker()
	local _, camAnchor = findShowcaseBooth()
	local cam = workspace.CurrentCamera
	if cam and camAnchor then
		cam.CameraType = Enum.CameraType.Scriptable
		if boothCamTween then
			boothCamTween:Cancel()
		end
		boothCamTween = TweenService:Create(cam, TweenInfo.new(0.42, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { CFrame = camAnchor.CFrame })
		;(boothCamTween :: Tween):Play()
	end
end

local function refreshJob()
	refreshPicker()
end
player:GetAttributeChangedSignal("Class"):Connect(refreshJob)
player:GetAttributeChangedSignal("InLobby"):Connect(function()
	if player:GetAttribute("InLobby") ~= true then
		closePicker()
	end
end)
refreshJob()
-- The Crew Jobs booth on the plaza (LobbyWorld, tag LobbyJobs) and each mannequin in the Jobs shop (JobsService,
-- tag JobMannequin, attribute JobId) open the picker.
local function hookJobs(part: Instance)
	local prompt = part:FindFirstChildWhichIsA("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function()
			openPicker(part:GetAttribute("JobId") :: string?)
		end)
	end
end
for _, p in CollectionService:GetTagged("JobMannequin") do
	hookJobs(p)
end
CollectionService:GetInstanceAddedSignal("JobMannequin"):Connect(hookJobs)
for _, p in CollectionService:GetTagged("LobbyJobs") do
	hookJobs(p)
end
CollectionService:GetInstanceAddedSignal("LobbyJobs"):Connect(hookJobs)
-- the Diamonds panel's Jobs card (LobbyExtras) opens the same picker
HudBus.Register("JobPicker", function()
	openPicker(nil)
end)

-- The Classes ring on the plaza (LobbyWorld, tag LobbyJobs, attribute RingRadius; brother A 2026-12-14): walking in
-- opens the panel once, walking out shuts it. X (keys) or B (pad) or the close button shut it while inside; it opens
-- again only after walking out and back in. Floating Diamonds drift inside the shield wall (client-only, cheap).
do
	local UserInputService = game:GetService("UserInputService")
	local RunService = game:GetService("RunService")
	local RC = Config.LOBBY.JobRing
	local ring: BasePart? = nil
	local inside, openedByRing = false, false
	local gems: { { m: PVInstance, base: CFrame, phase: number, r: number, a: number } } = {}
	local function makeGems(center: Vector3, R: number)
		local folder = Instance.new("Folder")
		folder.Name = "ClassRingGems"
		folder.Parent = workspace
		local bm = ReplicatedStorage:FindFirstChild("BlenderModels")
		local src = bm and bm:FindFirstChild("Diamond")
		for i = 1, RC.Diamonds do
			local m: PVInstance
			if src and src:IsA("Model") then
				local g = src:Clone()
				g:ScaleTo(g:GetScale() * RC.DiamondSize / math.max(g:GetExtentsSize().Magnitude / 1.6, 0.01))
				m = g
			else -- until the Diamond model is there: a little glassy gem
				local p = Instance.new("Part")
				p.Size = Vector3.one * RC.DiamondSize * 0.7
				p.Material = Enum.Material.Glass
				p.Color = Color3.fromRGB(120, 220, 255)
				p.Transparency = 0.2
				m = p
			end
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
					d:Destroy() -- gentle, not a bright glow
				end
			end
			if m:IsA("BasePart") then
				m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.CastShadow = true, false, false, false, false
			end
			m.Parent = folder
			table.insert(gems, { m = m, base = CFrame.new(center), phase = i * 1.7, r = R * (0.35 + 0.4 * ((i * 37) % 10) / 10), a = i / RC.Diamonds * 2 * math.pi })
		end
	end
	local function findRing()
		for _, p in CollectionService:GetTagged("LobbyJobs") do
			if p:IsA("BasePart") and p:GetAttribute("RingRadius") then
				ring = p
				local c = p.Position - Vector3.new(0, p.Size.Y / 2, 0)
				makeGems(c, p:GetAttribute("RingRadius") :: number)
				return
			end
		end
	end
	findRing()
	if not ring then
		local conn: RBXScriptConnection
		conn = CollectionService:GetInstanceAddedSignal("LobbyJobs"):Connect(function()
			if not ring then
				findRing()
				if ring then
					conn:Disconnect()
				end
			end
		end)
	end
	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		local r = ring
		if not r or not r.Parent then
			return
		end
		t += dt
		local cam = workspace.CurrentCamera
		if cam and #gems > 0 and (cam.CFrame.Position - r.Position).Magnitude < 160 then
			for _, g in gems do
				local a = g.a + t * 0.25
				local y = 3 + 1.2 * math.sin(t * 0.8 + g.phase) + (g.phase % 2)
				g.m:PivotTo(g.base * CFrame.new(math.cos(a) * g.r, y, math.sin(a) * g.r) * CFrame.Angles(0, t * 0.9 + g.phase, math.rad(10)))
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.15)
			local r = ring
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local now = false
			if r and r.Parent and root then
				local d = root.Position - r.Position
				now = Vector2.new(d.X, d.Z).Magnitude < (r:GetAttribute("RingRadius") :: number) and math.abs(d.Y) < 14
			end
			if now and not inside then
				openPicker(nil)
				openedByRing = true
			elseif inside and not now then
				if openedByRing and picker.Visible then
					closePicker()
				end
				openedByRing = false
			end
			inside = now
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not picker.Visible then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonB or (input.KeyCode == Enum.KeyCode.X and not processed) then
			closePicker()
		end
	end)
end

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

-- 🎧 tip: the last seconds of the dome countdown, into the first moments of the run.
local tipGui = Instance.new("ScreenGui")
tipGui.Name = "HeadphonesTip"
tipGui.ResetOnSpawn = false
tipGui.IgnoreGuiInset = true
tipGui.DisplayOrder = 120 -- over the opening movie's bars
tipGui.Enabled = false
tipGui:SetAttribute("KeepInCutscene", true) -- the opening movie hides other screens, not this one
tipGui.Parent = playerGui
-- Brother A 2026-12-11: "for best with headphones use headphones icon and no background behind text": a headphones
-- picture, then the words with a thick dark outline straight on the screen (no box).
local tip = Instance.new("Frame")
tip.AnchorPoint = Vector2.new(0.5, 0)
tip.Position = UDim2.new(0.5, 0, 0, 70)
tip.Size = UDim2.new(0.94, 0, 0, 64)
tip.BackgroundTransparency = 1
tip.Parent = tipGui
local tipConstraint = Instance.new("UISizeConstraint")
tipConstraint.MaxSize = Vector2.new(560, 64)
tipConstraint.Parent = tip
local tipIcon = Instance.new("TextLabel")
tipIcon.Name = "Icon"
tipIcon.BackgroundTransparency = 1
tipIcon.Size = UDim2.fromOffset(64, 64)
tipIcon.TextScaled = true
tipIcon.Parent = tip
Icons.Put(tipIcon, "🎧", 2)
local tipText = Instance.new("TextLabel")
tipText.Name = "Words"
tipText.BackgroundTransparency = 1
tipText.Position = UDim2.fromOffset(74, 0)
tipText.Size = UDim2.new(1, -74, 1, 0)
tipText.TextXAlignment = Enum.TextXAlignment.Left
tipText.Text = "Best with headphones!"
tipText.TextScaled = true -- a phone's narrow screen shrinks the words to fit
tipText.Parent = tip
UiTheme.Text(tipText, 34, 3.5)
local tipFit = Instance.new("UITextSizeConstraint")
tipFit.MaxTextSize = 40
tipFit.Parent = tipText
local tipUntil = 0
local function showTip(seconds: number)
	tipUntil = math.max(tipUntil, os.clock() + seconds)
	if not tipGui.Enabled then
		tipGui.Enabled = true
		local s = tip:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		s.Parent = tip
		s.Scale = 0.6
		TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end
task.spawn(function()
	while true do
		task.wait(0.2)
		if tipGui.Enabled and os.clock() > tipUntil then
			tipGui.Enabled = false
		end
	end
end)

-- ============================================================================================================
-- PHASE 2: UNIFIED BOTTOM LOBBY DOCK + SUNNY BAY CASE FILE CORKBOARD + TOP-BAR CODES & INVITE + DAILY GIFT
-- ============================================================================================================
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

-- Clean top-center toast notification for Codes / Daily Gift / Companions
local toast = Instance.new("TextLabel")
toast.Name = "LobbyToast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 78)
toast.Size = UDim2.fromOffset(360, 42)
toast.BackgroundColor3 = WOOD_DARK
toast.BackgroundTransparency = 0.08
toast.TextColor3 = GOLD_ACCENT
toast.Font = Enum.Font.GothamBlack
toast.TextScaled = true
toast.Visible = false
toast.ZIndex = 30
toast.Parent = gui
Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 12)
UiTheme.Outline(toast, GOLD_ACCENT, 2)
local toastToken = 0
local function showToast(msg: string, col: Color3?)
	toastToken += 1
	local tok = toastToken
	toast.Text = msg
	toast.TextColor3 = col or GOLD_ACCENT
	toast.Visible = true
	task.delay(2.4, function()
		if tok == toastToken then
			toast.Visible = false
		end
	end)
end

-- 1. COMPACT, NO-BACKGROUND OUTLINED BOTTOM LOBBY DOCK (Lobby-Only: BADGES | CLASSES | CHARMS | COMPANIONS | DAILY GIFT)
local dockBar = Instance.new("Frame")
dockBar.Name = "BottomDock"
dockBar.AnchorPoint = Vector2.new(0.5, 1)
dockBar.Position = UDim2.new(0.5, 0, 1, -8)
dockBar.Size = UDim2.fromOffset(480, 62)
dockBar.BackgroundTransparency = 1
dockBar.Parent = gui
local dockList = Instance.new("UIListLayout")
dockList.FillDirection = Enum.FillDirection.Horizontal
dockList.HorizontalAlignment = Enum.HorizontalAlignment.Center
dockList.VerticalAlignment = Enum.VerticalAlignment.Center
dockList.Padding = UDim.new(0, 10)
dockList.Parent = dockBar

local function dockBtn(name: string, icon: string, labelText: string, accent: Color3): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(86, 60)
	b.BackgroundTransparency = 1
	b.Text = ""
	b.AutoButtonColor = false
	b.Parent = dockBar
	UiTheme.IconButton(b)
	local ic = Instance.new("TextLabel")
	ic.BackgroundTransparency = 1
	ic.Position = UDim2.fromScale(0, 0)
	ic.Size = UDim2.fromScale(1, 0.62)
	ic.TextScaled = true
	ic.Font = Enum.Font.FredokaOne
	ic.TextColor3 = Color3.new(1, 1, 1)
	ic.Text = icon
	ic.Parent = b
	UiTheme.Word(ic)
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Sub"
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromScale(-0.04, 0.62)
	lbl.Size = UDim2.fromScale(1.08, 0.36)
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextColor3 = accent
	lbl.Text = labelText
	lbl.Parent = b
	UiTheme.Word(lbl)
	lbl.TextColor3 = accent
	return b, lbl
end

local dockBadges, _ = dockBtn("Badges", "🏅", "BADGES", Color3.fromRGB(255, 218, 95))
local dockClasses, _ = dockBtn("Classes", "🧭", "CLASSES", Color3.fromRGB(125, 224, 255))
local dockCharms, _ = dockBtn("Charms", "🔮", "CHARMS", Color3.fromRGB(165, 210, 255))
local dockCompanions, _ = dockBtn("Companions", "🐾", "COMPANIONS", Color3.fromRGB(220, 175, 255))
local dockGift, dockGiftLbl = dockBtn("DailyLogin", "🎁", "DAILY GIFT", Color3.fromRGB(130, 255, 175))

-- Move the ready-to-level-up red dot onto the unified dock Classes button
jobDot.Parent = dockClasses

dockBadges.Activated:Connect(function()
	HudBus.Toggle("Badges")
end)
dockClasses.Activated:Connect(function()
	if picker.Visible then
		closePicker()
	else
		openPicker(nil)
	end
end)
dockCharms.Activated:Connect(function()
	HudBus.Toggle("Charms")
end)
dockCompanions.Activated:Connect(function()
	HudBus.Toggle("Companions")
end)
dockGift.Activated:Connect(function()
	HudBus.Toggle("DailyLogin")
end)

local function formatCountdown(sec: number): string
	local s = math.max(0, math.floor(sec))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local r = s % 60
	return string.format("%02d:%02d:%02d", h, m, r)
end

local function refreshDailyGift()
	local nextAt = tonumber(player:GetAttribute("DailyGiftNextAt")) or 0
	local left = nextAt - os.time()
	if left <= 0 then
		dockGiftLbl.Text = "CLAIM 💎"
		dockGiftLbl.TextColor3 = Color3.fromRGB(130, 255, 175)
	else
		dockGiftLbl.Text = formatCountdown(left)
		dockGiftLbl.TextColor3 = Color3.fromRGB(255, 232, 165)
	end
end

-- 2. TOP-BAR CODES (top-left, clear of TEST) & INVITE (top-right)
local codesBtn = Instance.new("TextButton")
codesBtn.Name = "CodesBtn"
codesBtn.AnchorPoint = Vector2.new(0, 0)
codesBtn.Position = UDim2.new(0, 92, 0, 58)
codesBtn.Size = UDim2.fromOffset(92, 34)
codesBtn.BackgroundColor3 = WOOD_DARK
codesBtn.TextColor3 = GOLD_ACCENT
codesBtn.Font = Enum.Font.GothamBlack
codesBtn.TextScaled = true
codesBtn.Text = "🎟️ CODES"
codesBtn.Parent = gui
Instance.new("UICorner", codesBtn).CornerRadius = UDim.new(0, 10)
UiTheme.Outline(codesBtn, GOLD_ACCENT, 2)

local inviteBtn = Instance.new("TextButton")
inviteBtn.Name = "InviteBtn"
inviteBtn.AnchorPoint = Vector2.new(1, 0)
inviteBtn.Position = UDim2.new(1, -14, 0, 58)
inviteBtn.Size = UDim2.fromOffset(96, 34)
inviteBtn.BackgroundColor3 = Color3.fromRGB(36, 120, 178)
inviteBtn.TextColor3 = Color3.new(1, 1, 1)
inviteBtn.Font = Enum.Font.GothamBlack
inviteBtn.TextScaled = true
inviteBtn.Text = "👥 INVITE"
inviteBtn.Parent = gui
Instance.new("UICorner", inviteBtn).CornerRadius = UDim.new(0, 10)
UiTheme.Outline(inviteBtn, Color3.fromRGB(140, 220, 255), 2)

inviteBtn.Activated:Connect(function()
	local ok = pcall(function()
		SocialService:PromptGameInvite(player)
	end)
	if not ok then
		showToast("👥 Invite friends via Roblox menu!", Color3.fromRGB(145, 225, 255))
	end
end)

-- Compact Weathered-Wood CODES Modal
local codesModal = woodPanel(gui, "CodesModal", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(360, 190), Vector2.new(0.5, 0.5))
codesModal.Visible = false
codesModal.ZIndex = 25
local codesHead = Instance.new("Frame")
codesHead.Size = UDim2.new(1, 0, 0, 40)
codesHead.BackgroundColor3 = WOOD_DARK
codesHead.Parent = codesModal
Instance.new("UICorner", codesHead).CornerRadius = UDim.new(0, 12)
local codesTitle = textLabel(codesHead, "Title", UDim2.fromOffset(12, 4), UDim2.new(1, -54, 1, -8), GOLD_ACCENT, Enum.Font.GothamBlack)
codesTitle.TextXAlignment = Enum.TextXAlignment.Left
codesTitle.Text = "🎟️ REDEEM CODE"
local codesClose = Instance.new("TextButton")
codesClose.AnchorPoint = Vector2.new(1, 0.5)
codesClose.Position = UDim2.new(1, -8, 0.5, 0)
codesClose.Size = UDim2.fromOffset(30, 30)
codesClose.BackgroundColor3 = Color3.fromRGB(185, 62, 54)
codesClose.TextColor3 = Color3.new(1, 1, 1)
codesClose.Font = Enum.Font.GothamBlack
codesClose.Text = "X"
codesClose.TextScaled = true
codesClose.Parent = codesHead
Instance.new("UICorner", codesClose).CornerRadius = UDim.new(0, 8)

local codeBox = Instance.new("TextBox")
codeBox.Name = "Input"
codeBox.Position = UDim2.new(0, 16, 0, 56)
codeBox.Size = UDim2.new(1, -32, 0, 42)
codeBox.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
codeBox.TextColor3 = INK_DARK
codeBox.PlaceholderColor3 = Color3.fromRGB(140, 125, 105)
codeBox.PlaceholderText = "Enter code (e.g. SUNNYBAY)"
codeBox.Text = ""
codeBox.ClearTextOnFocus = false
codeBox.Font = Enum.Font.GothamBold
codeBox.TextSize = 18
codeBox.Parent = codesModal
Instance.new("UICorner", codeBox).CornerRadius = UDim.new(0, 8)
UiTheme.Outline(codeBox, WOOD_MID, 2)

local codeMsg = textLabel(codesModal, "Msg", UDim2.new(0, 16, 0, 102), UDim2.new(1, -32, 0, 24), WOOD_DARK, Enum.Font.GothamBold)
codeMsg.Text = "Try SUNNYBAY, DAY100, or BLORP!"

local codeSubmit = Instance.new("TextButton")
codeSubmit.Position = UDim2.new(0.5, 0, 1, -14)
codeSubmit.AnchorPoint = Vector2.new(0.5, 1)
codeSubmit.Size = UDim2.fromOffset(180, 40)
codeSubmit.BackgroundColor3 = SEA_GREEN
codeSubmit.TextColor3 = Color3.new(1, 1, 1)
codeSubmit.Font = Enum.Font.GothamBlack
codeSubmit.TextScaled = true
codeSubmit.Text = "REDEEM"
codeSubmit.Parent = codesModal
Instance.new("UICorner", codeSubmit).CornerRadius = UDim.new(0, 10)

local function setCodesOpen(on: boolean)
	codesModal.Visible = on
	if not picker.Visible then
		player:SetAttribute("PanelOpen", on)
	end
end
codesBtn.Activated:Connect(function()
	setCodesOpen(not codesModal.Visible)
end)
codesClose.Activated:Connect(function()
	setCodesOpen(false)
end)
codeSubmit.Activated:Connect(function()
	if codeBox.Text ~= "" then
		codeMsg.Text = "Checking..."
		jobsRemote:FireServer("RedeemCode", codeBox.Text)
	end
end)

-- 3. SUNNY BAY CASE FILE CORKBOARD MODAL (4 tilted CLASSIFIED cards connected by red string)
local corkModal = Instance.new("Frame")
corkModal.Name = "CorkboardModal"
corkModal.AnchorPoint = Vector2.new(0.5, 0.5)
corkModal.Position = UDim2.fromScale(0.5, 0.5)
corkModal.Size = UDim2.fromScale(0.84, 0.78)
corkModal.BackgroundColor3 = Color3.fromRGB(162, 114, 72) -- cork texture tone
corkModal.Visible = false
corkModal.ZIndex = 24
corkModal.Parent = gui
do
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(320, 280)
	c.MaxSize = Vector2.new(780, 480)
	c.Parent = corkModal
	Instance.new("UICorner", corkModal).CornerRadius = UDim.new(0, 16)
	UiTheme.Outline(corkModal, WOOD_DARK, 8)
end

local corkHead = Instance.new("Frame")
corkHead.Size = UDim2.new(1, 0, 0, 46)
corkHead.BackgroundColor3 = WOOD_DARK
corkHead.Parent = corkModal
Instance.new("UICorner", corkHead).CornerRadius = UDim.new(0, 12)
local corkTitle = textLabel(corkHead, "Title", UDim2.fromOffset(16, 4), UDim2.new(1, -68, 1, -8), GOLD_ACCENT, Enum.Font.GothamBlack)
corkTitle.TextXAlignment = Enum.TextXAlignment.Left
corkTitle.Text = "📌 SUNNY BAY CASE FILE — SURVIVE 100 DAYS"
local corkClose = Instance.new("TextButton")
corkClose.AnchorPoint = Vector2.new(1, 0.5)
corkClose.Position = UDim2.new(1, -10, 0.5, 0)
corkClose.Size = UDim2.fromOffset(34, 34)
corkClose.BackgroundColor3 = Color3.fromRGB(185, 62, 54)
corkClose.TextColor3 = Color3.new(1, 1, 1)
corkClose.Font = Enum.Font.GothamBlack
corkClose.Text = "X"
corkClose.TextScaled = true
corkClose.Parent = corkHead
Instance.new("UICorner", corkClose).CornerRadius = UDim.new(0, 8)

-- Red string lines connecting the 4 pinned classified cards
local function redString(p0: Vector2, p1: Vector2)
	local mid = (p0 + p1) * 0.5
	local d = p1 - p0
	local line = Instance.new("Frame")
	line.Name = "RedString"
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(mid.X, mid.Y)
	line.Size = UDim2.new(d.Magnitude, 0, 0, 3)
	line.Rotation = math.deg(math.atan2(d.Y, d.X))
	line.BackgroundColor3 = Color3.fromRGB(205, 34, 38)
	line.BorderSizePixel = 0
	line.ZIndex = 25
	line.Parent = corkModal
end
redString(Vector2.new(0.26, 0.34), Vector2.new(0.74, 0.34))
redString(Vector2.new(0.74, 0.34), Vector2.new(0.26, 0.68))
redString(Vector2.new(0.26, 0.68), Vector2.new(0.74, 0.68))

local CASE_FILES = {
	{ Pos = UDim2.fromScale(0.26, 0.35), Rot = -3, Stamp = "CLASSIFIED #1", Head = "🌊 THE RISING FLOOD", Body = "March 14: Deepwell breached the reef shelf. By 2:15 PM, Sunny Bay went under." },
	{ Pos = UDim2.fromScale(0.74, 0.35), Rot = 2.5, Stamp = "CLASSIFIED #2", Head = "🏚️ THE SUNKEN CITY", Body = "Homes & sealed garages lie beneath the tide—filled with loot and lurking threats." },
	{ Pos = UDim2.fromScale(0.26, 0.68), Rot = 2, Stamp = "CLASSIFIED #3", Head = "📻 MISSING RESCUE CREW", Body = "Channel 6 went dark on Day 90. Mimics and giant sea bosses now prowl the bay." },
	{ Pos = UDim2.fromScale(0.74, 0.68), Rot = -2.5, Stamp = "CLASSIFIED #4", Head = "⛵ SURVIVE 100 DAYS", Body = "Last City Radio says Mom is safe. Build your raft, pick a class, and reach Day 100!" },
}
local storyPanels = (Config.STORY_BOARD and Config.STORY_BOARD.Panels) :: { { Image: string, Text: string } }?
for idx, cf in CASE_FILES do
	local note = Instance.new("Frame")
	note.Name = "Classified" .. idx
	note.AnchorPoint = Vector2.new(0.5, 0.5)
	note.Position = cf.Pos
	note.Size = UDim2.fromScale(0.42, 0.28)
	note.Rotation = cf.Rot
	note.BackgroundColor3 = PARCHMENT
	note.ZIndex = 26
	note.Parent = corkModal
	Instance.new("UICorner", note).CornerRadius = UDim.new(0, 6)
	UiTheme.Outline(note, Color3.fromRGB(120, 92, 62), 2)
	-- Red thumbtack pin at top center
	local pin = Instance.new("Frame")
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Position = UDim2.new(0.5, 0, 0, 4)
	pin.Size = UDim2.fromOffset(14, 14)
	pin.BackgroundColor3 = Color3.fromRGB(220, 42, 42)
	pin.ZIndex = 28
	pin.Parent = note
	Instance.new("UICorner", pin).CornerRadius = UDim.new(0.5, 0)
	-- Real press photo from Config.STORY_BOARD moved directly onto the pinned CLASSIFIED card
	local photoUrl = if storyPanels and storyPanels[idx] then storyPanels[idx].Image else ""
	if photoUrl ~= "" then
		local photo = Instance.new("ImageLabel")
		photo.Name = "Photo"
		photo.Position = UDim2.new(0, 8, 0, 10)
		photo.Size = UDim2.new(0.36, 0, 1, -20)
		photo.BackgroundColor3 = Color3.new(1, 1, 1)
		photo.ScaleType = Enum.ScaleType.Crop
		photo.Image = photoUrl
		photo.ZIndex = 27
		photo.Parent = note
		Instance.new("UICorner", photo).CornerRadius = UDim.new(0, 4)
		UiTheme.Outline(photo, Color3.new(1, 1, 1), 2)
	end
	local textX = if photoUrl ~= "" then 0.4 else 0.03
	local textW = if photoUrl ~= "" then 0.57 else 0.94
	local stamp = textLabel(note, "Stamp", UDim2.new(textX, 0, 0, 8), UDim2.new(textW, 0, 0, 16), Color3.fromRGB(188, 36, 36), Enum.Font.GothamBlack)
	stamp.TextXAlignment = Enum.TextXAlignment.Left
	stamp.Text = cf.Stamp
	stamp.ZIndex = 27
	local hd = textLabel(note, "Head", UDim2.new(textX, 0, 0, 24), UDim2.new(textW, 0, 0, 22), INK_DARK, Enum.Font.GothamBlack)
	hd.TextXAlignment = Enum.TextXAlignment.Left
	hd.Text = cf.Head
	hd.ZIndex = 27
	local bd = Instance.new("TextLabel")
	bd.BackgroundTransparency = 1
	bd.Position = UDim2.new(textX, 0, 0, 48)
	bd.Size = UDim2.new(textW, 0, 1, -54)
	bd.TextWrapped = true
	bd.TextScaled = true
	bd.Font = Enum.Font.GothamMedium
	bd.TextColor3 = Color3.fromRGB(58, 44, 30)
	bd.TextXAlignment = Enum.TextXAlignment.Left
	bd.TextYAlignment = Enum.TextYAlignment.Top
	bd.Text = cf.Body
	bd.ZIndex = 27
	bd.Parent = note
end

local corkPlay = Instance.new("TextButton")
corkPlay.Name = "CorkPlay"
corkPlay.AnchorPoint = Vector2.new(0.5, 1)
corkPlay.Position = UDim2.new(0.5, 0, 1, -10)
corkPlay.Size = UDim2.fromOffset(200, 44)
corkPlay.BackgroundColor3 = SEA_GREEN
corkPlay.TextColor3 = Color3.new(1, 1, 1)
corkPlay.Font = Enum.Font.GothamBlack
corkPlay.TextScaled = true
corkPlay.Text = "⛵ PLAY NOW"
corkPlay.ZIndex = 28
corkPlay.Parent = corkModal
Instance.new("UICorner", corkPlay).CornerRadius = UDim.new(0, 12)
UiTheme.Outline(corkPlay, WOOD_DARK, 3)

local function setCorkOpen(on: boolean)
	corkModal.Visible = on
	if not picker.Visible and not codesModal.Visible then
		player:SetAttribute("PanelOpen", on)
	end
end
corkClose.Activated:Connect(function()
	setCorkOpen(false)
end)
corkPlay.Activated:Connect(function()
	setCorkOpen(false)
	remote:FireServer("Play")
end)

-- Re-open Corkboard Case File from the dock's NewsWall ReadStory prompt
local function hookNoticeboard(d: Instance)
	if d:IsA("ProximityPrompt") and d.Name == "ReadStory" then
		d.Triggered:Connect(function()
			setCorkOpen(true)
		end)
	end
end
for _, d in workspace:GetDescendants() do
	hookNoticeboard(d)
end
workspace.DescendantAdded:Connect(hookNoticeboard)

-- Close Codes or Corkboard modals with Controller B or PC Escape
UserInputService.InputBegan:Connect(function(input, _processed)
	if input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape then
		if codesModal.Visible then
			setCodesOpen(false)
		elseif corkModal.Visible then
			setCorkOpen(false)
		end
	end
end)

jobsRemote.OnClientEvent:Connect(function(kind: string, ok: boolean, message: string)
	if kind == "CodeResult" then
		codeMsg.Text = message
		codeMsg.TextColor3 = if ok then Color3.fromRGB(24, 132, 68) else Color3.fromRGB(188, 48, 42)
		if ok then
			codeBox.Text = ""
			showToast(message, SEA_GREEN)
		end
	elseif kind == "GiftResult" then
		showToast(message, if ok then SEA_GREEN else GOLD_ACCENT)
		refreshDailyGift()
	end
end)

local shownCorkOnce = false
local lastLeft: number? = nil
local wasInLobby = player:GetAttribute("InLobby") == true
local function refresh()
	local inLobby = player:GetAttribute("InLobby") == true
	gui.Enabled = inLobby
	if wasInLobby and not inLobby then
		showTip(3.5) -- you just sailed: the tip stays a moment into the run
	end
	wasInLobby = inLobby
	if not inLobby then
		setGameHud(not dockNow()) -- before the server's InLobby arrives: still hidden
		card.Visible = false
		corkModal.Visible = false
		codesModal.Visible = false
		dockBar.Visible = false
		return
	end
	if not shownCorkOnce then
		shownCorkOnce = true
		task.delay(0.8, function()
			if player:GetAttribute("InLobby") == true and not picker.Visible and myBoat() == nil then
				setCorkOpen(true)
			end
		end)
	end
	setGameHud(false) -- again each time: some HUD scripts turn themselves back on
	refreshDailyGift()
	local boat = myBoat()
	local panelOpen = player:GetAttribute("PanelOpen") == true -- an open panel (Classes, Corkboard, Codes...) hides PLAY/dock under it
	local tallScreen = workspace.CurrentCamera == nil or workspace.CurrentCamera.ViewportSize.Y >= 500
	title.Visible = tallScreen and not panelOpen
	card.Visible = boat ~= nil and not panelOpen
	goal.Visible = boat == nil and not panelOpen and tallScreen
	play.Visible = boat == nil and not panelOpen
	arrowHolder.Visible = boat == nil and not panelOpen and tallScreen
	dockBar.Visible = not panelOpen
	codesBtn.Visible = not panelOpen
	inviteBtn.Visible = not panelOpen
	local open = workspace:GetAttribute("RunOpen") ~= false
	local closesAt = workspace:GetAttribute("RunClosesAt")
	local hurry = if typeof(closesAt) == "number" then math.ceil(closesAt - workspace:GetServerTimeNow()) else 0
	local notice = player:GetAttribute("LobbyNotice")
	goal.Text = if notice == "NoServer" then "😕 No new game yet. Try again!"
		elseif notice == "NewGame" then "⛵ Finding a new game..."
		elseif player:GetAttribute("LobbyBlocked") == true then "🔒 Friends only! Try 🌊 Everyone"
		elseif not open then "⛵ They sailed! Press NEW GAME"
		elseif hurry > 0 then `⏱️ Hurry! Boats leave in {hurry}`
		else "Press PLAY to start"
	playText.Text = if open then "PLAY" else "NEW GAME"
	playText.TextSize = if open then 62 else 46
	if notice == "NewGame" then
		showTip(6) -- off to a new server: the tip shows while it loads
	end
	if boat then
		local n = tonumber(boat:GetAttribute("Count")) or 1
		local seats = tonumber(boat:GetAttribute("Seats")) or 5
		local left = tonumber(boat:GetAttribute("Left"))
		if ribbon then
			ribbon.Text = tostring(boat:GetAttribute("Title") or "Play")
		end
		count.Text = `{n}/{seats} 👤` -- always "x/5" or "x/25" (brother A 2026-12-11)
		timer.Text = if left then tostring(left) else "…"
		if left and left <= 4 then
			showTip(5) -- the last seconds before you sail (brother A: before leaving the lobby)
		end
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
player:GetAttributeChangedSignal("PanelOpen"):Connect(refresh)
task.spawn(function()
	while true do
		task.wait(0.25)
		if gui.Enabled or player:GetAttribute("InLobby") == true then
			refresh()
		end
	end
end)
refresh()
