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

-- Crew job: a button top-left ("🎣 Fisher") opens 3 big cards. Picking is saved (LobbyService -> SaveService).
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local jobButton = Instance.new("TextButton")
jobButton.Name = "Job"
jobButton.AnchorPoint = Vector2.new(0, 0.5)
jobButton.Position = UDim2.new(0, 14, 0.5, 0)
jobButton.Size = UDim2.fromOffset(80, 80)
jobButton.Text = ""
jobButton.Parent = gui

-- Phones (brother A 2026-12-10: "put lobby ui higher for mobile"): a phone held sideways is ~340 high and Roblox's
-- thumbstick and jump button fill its bottom corners, so the PLAY button, the boat card and the Classes button sit
-- higher there and PLAY is a bit smaller. The title and goal line hide (they ran into the day pill and PLAY).
local function fitShort()
	local cam = workspace.CurrentCamera
	local short = cam ~= nil and cam.ViewportSize.Y < 500
	title.Visible = not short
	goal.Visible = not short
	-- brother A 2026-12-10: "play button is too big", "play button stays lower bottom middle": a phone has room
	-- between the thumbstick and the jump button for a 200-wide PLAY at the very bottom.
	play.Size = if short then UDim2.fromOffset(200, 58) else UDim2.fromOffset(250, 72)
	play.Position = UDim2.new(0.5, 0, 1, if short then -10 else -22)
	playText.TextSize = if short then 40 else 48
	arrowHolder.Position = UDim2.new(0.5, 0, 1, -118)
	arrowHolder.Visible = not short -- no room above PLAY on a phone (it hit the pearl counter); PLAY says it all
	card.Position = UDim2.new(0.5, 0, 1, if short then -10 else -22) -- where PLAY sits
	card.Size = if short then UDim2.fromOffset(280, 54) else UDim2.fromOffset(330, 62)
	-- middle left (brother A 2026-12-10: "classes should be on middle left ... in the lobby shouldn't be able to view
	-- in game": this whole gui is off outside the lobby). The pearl counter sits in the bottom-left corner below it.
	jobButton.Position = UDim2.new(0, 14, 0.5, 0)
end
fitShort()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitShort)
end
-- A picture with a small "Classes" under it, like the Quests / Badges buttons (brother A 2026-12-10: "make classes
-- text smaller and add icon"; before: just the big word). The red dot: Pearls enough AND the quest done.
UiTheme.IconButton(jobButton)
local jobPic = Instance.new("TextLabel")
jobPic.Name = "Pic"
jobPic.BackgroundTransparency = 1
jobPic.Position = UDim2.fromScale(0.12, 0.02)
jobPic.Size = UDim2.fromScale(0.76, 0.64)
jobPic.TextScaled = true
jobPic.Text = ""
jobPic.Parent = jobButton
UiTheme.Word(jobPic)
Icons.Put(jobPic, "Compass", 0) -- brother A 2026-12-10: "change classes icon to compass"
jobPic.TextTransparency = 1 -- brother A 2026-12-14: no fallback word peeking out behind the compass, only the picture
local jobWord = Instance.new("TextLabel")
jobWord.Name = "Word"
jobWord.BackgroundTransparency = 1
jobWord.Position = UDim2.fromScale(-0.1, 0.66)
jobWord.Size = UDim2.fromScale(1.2, 0.3)
jobWord.TextScaled = true
jobWord.Text = "Classes"
jobWord.Parent = jobButton
UiTheme.Word(jobWord)
local jobDot = Instance.new("Frame")
jobDot.Name = "Dot"
jobDot.AnchorPoint = Vector2.new(0.5, 0.5)
jobDot.Position = UDim2.new(1, -6, 0, 6)
jobDot.Size = UDim2.fromOffset(18, 18)
jobDot.BackgroundColor3 = Color3.fromRGB(235, 40, 40)
jobDot.Visible = false
jobDot.Parent = jobButton
Instance.new("UICorner", jobDot).CornerRadius = UDim.new(0.5, 0)
local dotRing = Instance.new("UIStroke")
dotRing.Thickness = 2.5
dotRing.Color = Color3.new(1, 1, 1)
dotRing.Parent = jobDot
local jobPulse = Instance.new("UIScale")
jobPulse.Parent = jobButton
TweenService:Create(jobPulse, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.05 }):Play()

local picker = Instance.new("Frame")
picker.Name = "JobPicker"
picker.AnchorPoint = Vector2.new(0.5, 0.5)
picker.Position = UDim2.fromScale(0.5, 0.5)
picker.Size = UDim2.fromScale(0.86, 0.8)
local pickerMax = Instance.new("UISizeConstraint")
pickerMax.MaxSize = Vector2.new(820, 440)
pickerMax.Parent = picker
picker.Visible = false
picker.Parent = gui
UiTheme.Skin(gui, picker, "Classes", "🧭", function()
	picker.Visible = false
end)
UiTheme.Story(picker, "cork") -- the marina's job board
-- Open, the Classes panel draws over the Dock buttons and PLAY (UiTheme.Modal raises this gui and dims the rest).
-- Phone (brother A 2026-12-12: "the panel covers Quests, Badges and Settings"): it sits a little left of the middle
-- and UiTheme.PanelFit keeps it narrow, so the right-hand Dock buttons stay in view beside it.
local function placePicker()
	picker.Position = if UiTheme.IsShort() then UDim2.fromScale(0.42, 0.52) else UDim2.fromScale(0.5, 0.5)
end
placePicker()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placePicker)
end

-- Job picker (B-AI, brother A: like 99 Nights' class shop): the job list on the left, the character big in the
-- middle, its perks on the right, buy / level up / pick, a big Exit. JobsService checks every buy (Remotes.Jobs).
local JobLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JobLook"))
local ClassPose = require(script.Parent:WaitForChild("ClassPose"))
local jobsRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Jobs") :: RemoteEvent
local selected: string = Config.CLASS_DEFAULT

local function levelOf(id: string): number
	return tonumber(player:GetAttribute("Job_" .. id)) or 0
end

local function textLabel(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.TextScaled = true
	t.Font = UiTheme.TITLE_FONT
	t.TextColor3 = color or UiTheme.TEXT
	t.Parent = parent
	return t
end

local list = Instance.new("ScrollingFrame")
list.Name = "Jobs"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Position = UDim2.new(0, 14, 0, 44)
list.Size = UDim2.new(0.3, -14, 1, -58)
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollBarThickness = 6
list.Parent = picker
-- a clean 2x4 grid of class cards for the 8 Sunny Bay survival classes (PC, Controller & Mobile friendly)
local listLayout = Instance.new("UIGridLayout")
listLayout.CellPadding = UDim2.fromOffset(8, 8)
listLayout.CellSize = UDim2.new(0.5, -8, 0, 92)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list
local function fitTiles()
	local w = list.AbsoluteSize.X
	if w > 0 then
		listLayout.CellSize = UDim2.new(0.5, -8, 0, math.clamp(math.floor((w * 0.5 - 8) * 0.92), 76, 118))
	end
end
list:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTiles)

local middle = Instance.new("Frame")
middle.Name = "Character"
middle.BackgroundTransparency = 1
middle.Position = UDim2.new(0.3, 8, 0, 44)
middle.Size = UDim2.new(0.36, -8, 1, -58)
middle.Parent = picker
local view = Instance.new("ViewportFrame")
view.Name = "View"
view.BackgroundTransparency = 1
view.Position = UDim2.fromScale(0, 0.2) -- under the catchphrase bubble
view.Size = UDim2.fromScale(1, 0.54)
view.Ambient = Color3.fromRGB(170, 170, 170)
view.LightColor = Color3.fromRGB(255, 250, 235)
view.LightDirection = Vector3.new(-0.4, -1, 0.6)
view.Parent = middle
local viewCam = Instance.new("Camera")
viewCam.FieldOfView = 40
viewCam.CFrame = CFrame.lookAt(Vector3.new(0, 3.3, -10.5), Vector3.new(0, 2.7, 0))
viewCam.Parent = view
view.CurrentCamera = viewCam
-- the pedestal the character stands on (a round stage, like the hits' shop stands)
local stage = Instance.new("Part")
stage.Name = "Pedestal"
stage.Shape = Enum.PartType.Cylinder
stage.Size = Vector3.new(0.8, 4.6, 4.6)
stage.CFrame = CFrame.new(0, -0.4, 0) * CFrame.Angles(0, 0, math.rad(90))
stage.Color = Color3.fromRGB(255, 205, 90)
stage.Material = Enum.Material.SmoothPlastic
stage.Anchored = true
stage.Parent = view
local rim = stage:Clone()
rim.Name = "PedestalRim"
rim.Size = Vector3.new(0.5, 5.2, 5.2)
rim.CFrame = CFrame.new(0, -0.75, 0) * CFrame.Angles(0, 0, math.rad(90))
rim.Color = Color3.fromRGB(120, 70, 30)
rim.Parent = view
local jobName = textLabel(middle, "Name", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.12))
UiTheme.Text(jobName)
local jobStars = textLabel(middle, "Stars", UDim2.fromScale(0, 0.74), UDim2.fromScale(1, 0.08), UiTheme.EDGE)
-- the class hero's catchphrase in a speech bubble over the character (Config.CLASS_HEROES Line)
local bubble = Instance.new("TextLabel")
bubble.Name = "Line"
bubble.AnchorPoint = Vector2.new(0.5, 0)
bubble.Position = UDim2.fromScale(0.5, 0.125)
bubble.Size = UDim2.fromScale(0.96, 0.075)
bubble.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
bubble.TextColor3 = Color3.fromRGB(40, 40, 50)
bubble.Font = Enum.Font.FredokaOne
bubble.TextScaled = true
bubble.ZIndex = 3
bubble.Parent = middle
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = bubble
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = bubble
end

local right = Instance.new("Frame")
right.Name = "Perks"
right.BackgroundTransparency = 1
right.Position = UDim2.new(0.66, 4, 0, 44)
right.Size = UDim2.new(0.34, -18, 1, -58)
right.Parent = picker
local perkTitle = textLabel(right, "Title", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.1), UiTheme.EDGE)
local perkText = textLabel(right, "Now", UDim2.fromScale(0, 0.1), UDim2.fromScale(1, 0.3))
perkText.TextXAlignment = Enum.TextXAlignment.Left
local perkMax = Instance.new("UITextSizeConstraint")
perkMax.MaxTextSize = 26
perkMax.Parent = perkText
perkText.TextYAlignment = Enum.TextYAlignment.Top
local nextTitle = textLabel(right, "NextTitle", UDim2.fromScale(0, 0.42), UDim2.fromScale(1, 0.08), UiTheme.SOFT)
local nextText = textLabel(right, "Next", UDim2.fromScale(0, 0.5), UDim2.fromScale(1, 0.18), UiTheme.SOFT)
nextText.TextXAlignment = Enum.TextXAlignment.Left
nextText.TextYAlignment = Enum.TextYAlignment.Top
local action = Instance.new("TextButton")
action.Name = "Action"
action.AnchorPoint = Vector2.new(0.5, 1)
action.Position = UDim2.fromScale(0.5, 1)
action.Size = UDim2.new(0.86, 0, 0.15, 0)
action.TextScaled = true
action.Parent = middle
local upgrade = Instance.new("TextButton")
upgrade.Name = "Upgrade"
upgrade.AnchorPoint = Vector2.new(0.5, 1)
upgrade.Position = UDim2.fromScale(0.5, 1)
upgrade.Size = UDim2.new(1, 0, 0, 44)
upgrade.TextScaled = true
upgrade.Parent = right

type Row = { id: string, button: TextButton, state: TextLabel, face: ViewportFrame }
local rows: { Row } = {}
local shown: Model? = nil
local shownBase = CFrame.new()
local shownPose: ClassPose.State? = nil
local refreshPicker: () -> ()

-- A tile's picture: the class character's head and shoulders (the real avatar once ClassModels has it).
local function paintFace(r: Row)
	r.face:ClearAllChildren()
	local job = JobLook.Find(r.id)
	if not job then
		return
	end
	local m = JobLook.Build(job, CFrame.new())
	JobLook.Dress(job, m, true) -- the hero's hat / cape on the tile too: each class has its own shape
	local _, size = m:GetBoundingBox()
	local h = math.min(size.Y, 6.4)
	m.Parent = r.face
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0.6, h * 0.8, -5.2), Vector3.new(0, h * 0.74, 0))
	cam.Parent = r.face
	r.face.CurrentCamera = cam
end

for i, c in Config.CLASSES do
	local b = Instance.new("TextButton")
	b.Name = c.Id
	b.LayoutOrder = i
	b.Text = ""
	b.AutoButtonColor = true
	b.Parent = list
	UiTheme.Row(b :: any)
	local face = Instance.new("ViewportFrame")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.Size = UDim2.new(1, 0, 0.72, 0)
	face.Ambient = Color3.fromRGB(180, 180, 180)
	face.LightColor = Color3.fromRGB(255, 250, 235)
	face.LightDirection = Vector3.new(-0.4, -1, 0.6)
	face.Parent = b
	local accentBar = Instance.new("Frame")
	accentBar.Name = "Accent"
	accentBar.Size = UDim2.new(1, 0, 0, 4)
	accentBar.Position = UDim2.new(0, 0, 0, 0)
	accentBar.BackgroundColor3 = c.Accent or UiTheme.EDGE
	accentBar.BorderSizePixel = 0
	accentBar.Parent = b
	local titleTag = textLabel(b, "Title", UDim2.new(0, 4, 0.62, 0), UDim2.new(1, -8, 0.17, 0), c.Accent or UiTheme.TEXT)
	titleTag.Text = `{c.Icon} {c.Title}`
	UiTheme.Text(titleTag)
	local state = textLabel(b, "State", UDim2.new(0, 4, 0.79, 0), UDim2.new(1, -8, 0.19, 0))
	UiTheme.Text(state)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Picked"
	stroke.Thickness = 3
	stroke.Color = c.Accent or UiTheme.EDGE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	b.Activated:Connect(function()
		selected = c.Id
		refreshPicker()
	end)
	local r: Row = { id = c.Id, button = b, state = state, face = face }
	table.insert(rows, r)
end

local function lines(t: { string }): string
	return if #t > 0 then table.concat(t, "\n") else "—"
end

refreshPicker = function()
	local job = JobLook.Find(selected) or Config.CLASSES[1]
	local level = levelOf(job.Id)
	local mine = player:GetAttribute("Class") == job.Id
	for _, r in rows do
		local lv = levelOf(r.id)
		local c = JobLook.Find(r.id)
		r.state.Text = if player:GetAttribute("Class") == r.id then "✓ Lv " .. lv
			elseif lv > 0 then "Lv " .. lv
			elseif c and c.Price[1] > 0 then "💎 " .. c.Price[1]
			else "FREE"
		r.button.BackgroundTransparency = if r.id == job.Id then 0 else 0.35
		local pickedStroke = r.button:FindFirstChild("Picked")
		if pickedStroke and pickedStroke:IsA("UIStroke") then
			pickedStroke.Enabled = r.id == job.Id
		end
	end
	if not shown or shown.Name ~= job.Id then
		if shown then
			shown:Destroy()
		end
		shown = JobLook.Build(job, CFrame.new())
		JobLook.Dress(job, shown :: Model, true) -- what you wear when you pick it (on your own avatar)
		shownBase = (shown :: Model):GetPivot()
		local heroOf = JobLook.Hero(job)
		shownPose = ClassPose.Start(shown :: Model, if heroOf then heroOf.Pose else "")
		;(shown :: Model).Parent = view
	end
	local hero = JobLook.Hero(job)
	stage.Color = job.Accent or Color3.fromRGB(255, 205, 90)
	jobName.Text = if hero then hero.Hero else `{job.Icon} {job.Title}`
	bubble.Visible = hero ~= nil
	bubble.Text = if hero then `“{hero.Line}”` else ""
	local dots = ""
	for n = 1, #job.Levels do
		dots ..= if n <= level then "●" else "○"
	end
	jobStars.Text = if hero then `{job.Icon} {job.Title}  {string.rep("★", job.Stars)} {dots}` else `{string.rep("★", job.Stars)}   {dots}`
	local showLevel = math.max(level, 1)
	perkTitle.Text = if level > 0 then `Level {level}` else "Level 1"
	perkText.Text = lines(JobLook.PerkLines(job.Levels[showLevel]))
	if level >= 1 and level < #job.Levels then
		nextTitle.Text = `Level {level + 1}`
		nextText.Text = lines(JobLook.PerkLines(job.Levels[level + 1]))
	else
		nextTitle.Text = ""
		nextText.Text = ""
	end
	if level == 0 then
		action.Text = `Buy  💎 {job.Price[1]}`
		UiTheme.Button(action, "main")
	elseif mine then
		action.Text = "✓ Yours"
		UiTheme.Button(action, "off")
	else
		action.Text = "Pick"
		UiTheme.Button(action, "go")
	end
	upgrade.Visible = level >= 1
	if level >= #job.Levels then
		upgrade.Text = "MAX level"
		UiTheme.Button(upgrade, "off")
	elseif level >= 1 then
		local quest = JobLook.Quest(job.Id, level + 1)
		local have = if quest then JobLook.StatOf(player, quest.Stat) else 0
		if quest and have < quest.Goal then -- the quest first: what to do and how far you are
			upgrade.Text = `{quest.Icon} {quest.Text}  {have}/{quest.Goal}`
			UiTheme.Button(upgrade, "off")
		else
			upgrade.Text = "⬆️ Level up!" -- free once the quest is done (Config.CLASSES)
			UiTheme.Button(upgrade, "purple")
		end
	end
end

-- Red dot on "Classes": your class can level up now (its quest is done).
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
		if attr:sub(1, 5) == "Stat_" or attr == "BestDay" then
			refreshPicker()
		end
	end
end)
task.defer(refreshDot)

action.Activated:Connect(function()
	local level = levelOf(selected)
	if level == 0 then
		jobsRemote:FireServer("Buy", selected)
	elseif player:GetAttribute("Class") ~= selected then
		remote:FireServer("Class", selected)
	end
end)
upgrade.Activated:Connect(function()
	jobsRemote:FireServer("Buy", selected)
end)

-- Controller navigation inside the 8-Class Picker: D-Pad / L1 / R1 cycle classes, A = Buy/Pick, Y = Level Up.
do
	local UIS = game:GetService("UserInputService")
	local padHint = textLabel(picker, "PadHint", UDim2.new(0, 14, 1, -24), UDim2.new(1, -28, 0, 20), UiTheme.SOFT)
	padHint.Text = "L1/R1 or D-Pad: Browse  ·  A: Pick / Buy  ·  Y: Level Up  ·  B: Close"
	padHint.Visible = UIS.GamepadEnabled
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
		refreshPicker()
	end
	UIS.InputBegan:Connect(function(input, _processed)
		if not picker.Visible then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.DPadLeft then
			stepClass(-1)
		elseif kc == Enum.KeyCode.ButtonR1 or kc == Enum.KeyCode.DPadRight then
			stepClass(1)
		elseif kc == Enum.KeyCode.DPadUp then
			stepClass(-2)
		elseif kc == Enum.KeyCode.DPadDown then
			stepClass(2)
		elseif kc == Enum.KeyCode.ButtonA then
			local level = levelOf(selected)
			if level == 0 then
				jobsRemote:FireServer("Buy", selected)
			elseif player:GetAttribute("Class") ~= selected then
				remote:FireServer("Class", selected)
			end
		elseif kc == Enum.KeyCode.ButtonY and upgrade.Visible then
			jobsRemote:FireServer("Buy", selected)
		end
	end)
end
player:GetAttributeChangedSignal("JobQuestFail"):Connect(function()
	upgrade.Text = "Do the quest first"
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
-- slow turn of the character while the picker is open
task.spawn(function()
	local angle = 0
	while true do
		local dt = task.wait()
		if picker.Visible and shown then
			angle += dt * 0.8
			local turn = CFrame.Angles(0, math.sin(angle) * 0.6, 0) * shownBase
			if shownPose and shownPose.model == shown then
				ClassPose.Apply(shownPose, turn, angle / 0.8) -- the hero's signature move (CLASS_HEROES Pose)
			else
				shown:PivotTo(turn)
			end
		end
	end
end)

-- tile pictures: drawn the first time the picker opens, and again when the real characters arrive
local facesDrawn = false
local function drawFaces()
	facesDrawn = true
	fitTiles()
	for _, r in rows do
		paintFace(r)
	end
end
task.spawn(function()
	local models = ReplicatedStorage:WaitForChild("ClassModels", 120)
	if not models then
		return
	end
	task.wait(1) -- they arrive together
	if facesDrawn then
		drawFaces()
	end
	if shown then
		shown:Destroy()
		shown = nil
		refreshPicker()
	end
end)

local function openPicker(id: string?)
	if not facesDrawn then
		drawFaces()
	end
	selected = if id and JobLook.Find(id) then id else (player:GetAttribute("Class") :: string?) or Config.CLASS_DEFAULT
	refreshPicker()
	picker.Visible = true
end

local function refreshJob()
	refreshPicker()
end
player:GetAttributeChangedSignal("Class"):Connect(refreshJob)
refreshJob()
jobButton.Activated:Connect(function()
	if picker.Visible then
		picker.Visible = false
	else
		openPicker(nil)
	end
end)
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
					picker.Visible = false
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
			picker.Visible = false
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
		return
	end
	setGameHud(false) -- again each time: some HUD scripts turn themselves back on
	local boat = myBoat()
	local panelOpen = player:GetAttribute("PanelOpen") == true -- an open panel (Classes, Crew...) hides PLAY under it
	card.Visible = boat ~= nil and not panelOpen
	goal.Visible = boat == nil and (workspace.CurrentCamera == nil or workspace.CurrentCamera.ViewportSize.Y >= 500)
	play.Visible = boat == nil and not panelOpen
	arrow.Visible = boat == nil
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
