--!strict
-- Downed, not dead (DownedService). Turns this character's Dead state off so health 0 goes to the server's downed
-- rule instead. While you are down (you can't move): a red edge on the screen, "Wait for help!", the seconds left
-- and three menu-style tiles along the bottom (brother A 2026-12-10: "exit button (to lobby) and spectate button (only your
-- crew or friends or anyone that gets in radius)"):
--   Exit     -> to the lobby (tap twice: "Sure?" first, so a kid can't leave by accident)
--   Watch    -> the camera follows a crewmate, a friend or anyone near (tap again for the next one, then back)
--   Shot     -> only with a 💉 Revive Shot in your bag: get up yourself (your arm jabs at an arm or a leg)
-- Keys on PC: X = Exit, V = Watch, R = Shot. The red glow and the knocked-out badge come from the server.
-- Death, stim and Medkit (brother A queue 2026-12-11):
--   * The fall and the knocked-out body (limp, breathing, weak twitches): see "The down animation" below.
--   * The seconds left sit in a ring; while a crewmate holds Revive on you it fills green and the title says who.
--   * Using a Medkit plays the short Heal clip (server: a kit in your hand); the Revive Shot (our stim) ends with a
--     cheer and a speed boost ("Super fast!"). Clips are Config.ACTION_ANIMS (no new uploads).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local D = Config.DOWNED
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DownedRequest") :: RemoteEvent

local function onCharacter(character: Model)
	local hum = character:WaitForChild("Humanoid", 10)
	if hum and hum:IsA("Humanoid") then
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))
local chipRefresh: { [TextButton]: () -> () } = {} -- each button's key chip: letter on PC, picture on a controller

-- Your own screen ------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Downed"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Smaller on every screen (boss 2026-12-13: "ui is too big when down for mobile probably pc as well"): a thin red edge,
-- a short title, a small ring and three small tiles. On a short (phone) screen the title, ring and tray shrink a little
-- more with a UIScale (FIT), still thumb-sized.
local FIT_MIN = 0.78 -- smallest shrink on a ~390-high phone
local function fitScale(): number
	local cam = workspace.CurrentCamera
	local h = if cam then cam.ViewportSize.Y else 720
	return math.clamp(h / 720, FIT_MIN, 1)
end
local fits: { UIScale } = {}
local function addFit(obj: GuiObject)
	local s = Instance.new("UIScale")
	s.Name = "Fit"
	s.Parent = obj
	table.insert(fits, s)
end

local dim = Instance.new("Frame") -- the world goes a little dark while you are out (darker near the end)
dim.Name = "Dim"
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = Color3.new(0, 0, 0)
dim.BackgroundTransparency = 0.85
dim.BorderSizePixel = 0
dim.ZIndex = 0
dim.Parent = gui

local edge = Instance.new("Frame")
edge.AnchorPoint = Vector2.new(0.5, 0.5)
edge.Position = UDim2.fromScale(0.5, 0.5)
edge.Size = UDim2.new(1, -22, 1, -22) -- the stroke draws outside the frame: inset so it shows on screen
edge.BackgroundTransparency = 1
edge.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(220, 30, 30)
stroke.Thickness = 22
stroke.Transparency = 0.35
stroke.Parent = edge

local title = Instance.new("TextLabel")
title.Name = "Title"
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.2)
title.Size = UDim2.fromOffset(320, 42)
title.BackgroundTransparency = 1
title.Font = Enum.Font.LuckiestGuy
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 90, 80)
title.TextStrokeTransparency = 0
title.Text = "Wait for help!"
title.Parent = gui
addFit(title)

-- The ring above the buttons: the seconds left in the middle, a coloured band that drains smoothly as time runs out
-- (yellow, turning red in the last 5 s with a heartbeat pulse), and a green band that fills clockwise over it while
-- someone holds Revive on you. Each band is two half-discs turned by a hard-edged gradient (like PromptLook's ring).
local RING = 84
local RING_GREEN = Color3.fromRGB(110, 240, 130)
local TIME_YELLOW = Color3.fromRGB(255, 210, 60)
local TIME_RED = Color3.fromRGB(240, 50, 40)
local ringHolder = Instance.new("Frame") -- the holder takes the phone shrink, the ring inside takes the heartbeat
ringHolder.Name = "ReviveRingHolder"
ringHolder.AnchorPoint = Vector2.new(0.5, 0.5)
ringHolder.Size = UDim2.fromOffset(RING, RING)
ringHolder.BackgroundTransparency = 1
ringHolder.Parent = gui
addFit(ringHolder)
local ring = Instance.new("Frame")
ring.Name = "ReviveRing"
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.5)
ring.Size = UDim2.fromScale(1, 1)
ring.BackgroundColor3 = UiTheme.INK
ring.BackgroundTransparency = 0.25
ring.Parent = ringHolder
local beat = Instance.new("UIScale")
beat.Name = "Beat"
beat.Parent = ring
do
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Thickness = 2.5
	rim.Color = Color3.new(1, 1, 1)
	rim.Parent = ring
end
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})
type Band = { grads: { UIGradient }, discs: { Frame } }
local function band(color: Color3, z: number): Band
	local b: Band = { grads = {}, discs = {} }
	for i, side in { 1, 0 } do -- right half, then left half
		local clip = Instance.new("Frame")
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Position = UDim2.fromScale(side * 0.5, 0)
		clip.Size = UDim2.fromScale(0.5, 1)
		clip.ZIndex = z
		clip.Parent = ring
		local disc = Instance.new("Frame")
		disc.BackgroundColor3 = color
		disc.BorderSizePixel = 0
		disc.Position = UDim2.fromScale(-side, 0)
		disc.Size = UDim2.fromScale(2, 1)
		disc.ZIndex = z
		disc.Parent = clip
		local dc = Instance.new("UICorner")
		dc.CornerRadius = UDim.new(0.5, 0)
		dc.Parent = disc
		local g = Instance.new("UIGradient")
		g.Transparency = HALF
		g.Rotation = if i == 1 then 0 else 180
		g.Parent = disc
		b.grads[i] = g
		b.discs[i] = disc
	end
	return b
end
local function setBand(b: Band, frac: number) -- 0 = empty, 1 = full circle (clockwise from the top)
	local deg = math.clamp(frac, 0, 1) * 360
	b.grads[1].Rotation = math.min(deg, 180)
	b.grads[2].Rotation = 180 + math.max(0, deg - 180)
end
local timeBand = band(TIME_YELLOW, 1)
local helpBand = band(RING_GREEN, 2)
setBand(helpBand, 0)
local hole = Instance.new("Frame") -- the middle stays dark so the number reads
hole.AnchorPoint = Vector2.new(0.5, 0.5)
hole.Position = UDim2.fromScale(0.5, 0.5)
hole.Size = UDim2.fromScale(0.76, 0.76)
hole.BackgroundColor3 = UiTheme.INK
hole.ZIndex = 3
hole.Parent = ring
do
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0.5, 0)
	hc.Parent = hole
end

local count = Instance.new("TextLabel")
count.Name = "Count"
count.AnchorPoint = Vector2.new(0.5, 0.5)
count.Position = UDim2.fromScale(0.5, 0.52)
count.Size = UDim2.fromScale(0.6, 0.52)
count.BackgroundTransparency = 1
count.Font = Enum.Font.LuckiestGuy
count.TextScaled = true
count.TextColor3 = Color3.new(1, 1, 1)
count.TextStrokeTransparency = 0
count.Text = ""
count.ZIndex = 4
count.Parent = ring

local watching = title:Clone()
watching.Name = "Watching"
watching.Position = UDim2.new(0.5, 0, 0.2, 72)
watching.Size = UDim2.fromOffset(300, 28)
watching.TextColor3 = Color3.fromRGB(255, 230, 90)
watching.Text = ""
watching.Parent = gui

-- Round buttons with plain drawn icons (no emoji: brother A wants plain icons) and a word under each.
local function shape(parent: Instance, size: UDim2, pos: UDim2, color: Color3, radius: UDim?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	if radius then
		local c = Instance.new("UICorner")
		c.CornerRadius = radius
		c.Parent = f
	end
	return f
end

local function wordOf(b: TextButton): TextLabel
	return b:FindFirstChild("Word") :: TextLabel
end

-- The buttons look like the rest of the game's menus (brother A 2026-12-11: "they look ... just put there"): chunky
-- coloured tiles (UiTheme.Chunky) with the picture and the word inside, a key chip on PC, all on one dark tray.
local TILE = 76
local SPACE = 14 -- between tiles
local PAD = 10 -- tray edge
local tray = Instance.new("Frame")
tray.Name = "Tray"
tray.AnchorPoint = Vector2.new(0.5, 1)
tray.Position = UDim2.new(0.5, 0, 1, -104) -- above the hotbar
tray.Size = UDim2.fromOffset(3 * TILE + 2 * SPACE + 2 * PAD, TILE + 2 * PAD)
tray.BackgroundColor3 = UiTheme.INK
tray.BackgroundTransparency = 0.35
tray.Parent = gui
addFit(tray)
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 18)
	c.Parent = tray
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(1, 1, 1)
	s.Transparency = 0.7
	s.Thickness = 2
	s.Parent = tray
end

local function roundButton(name: string, word: string, key: Enum.KeyCode, pad: Enum.KeyCode, kind: string, x: number, parent: Instance?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(0.5, x, 0.5, 0)
	b.Size = UDim2.fromOffset(TILE, TILE)
	b.Text = ""
	b.Modal = true -- frees the mouse in first person so the buttons can be clicked
	b:SetAttribute("Word", word)
	b:SetAttribute("Key", key.Name)
	b.Parent = parent or tray
	UiTheme.Chunky(b, kind)
	b.Text = ""
	local art = Instance.new("Frame") -- the drawn picture sits in the top part (drawn at 70x60, shrunk to fit the tile)
	art.Name = "Art"
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.4)
	art.Size = UDim2.fromOffset(70, 60)
	art.BackgroundTransparency = 1
	art.Parent = b
	local artScale = Instance.new("UIScale")
	artScale.Scale = 0.66
	artScale.Parent = art
	local label = Instance.new("TextLabel")
	label.Name = "Word"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -5)
	label.Size = UDim2.new(1, -10, 0, 19)
	label.BackgroundTransparency = 1
	label.Text = word
	label.Parent = b
	UiTheme.Word(label, 18)
	label.TextScaled = true
	local chip = Instance.new("TextLabel") -- the PC key, a little white chip in the corner
	chip.Name = "Key"
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.Position = UDim2.new(1, 5, 0, -5)
	chip.Size = UDim2.fromOffset(24, 24)
	chip.BackgroundColor3 = Color3.new(1, 1, 1)
	chip.Font = Enum.Font.FredokaOne
	chip.TextSize = 15
	chip.TextColor3 = UiTheme.INK
	chip.ZIndex = 3
	chip.Parent = b
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = chip
	local cs = Instance.new("UIStroke")
	cs.Color = UiTheme.INK
	cs.Thickness = 2
	cs.Parent = chip
	local glyph = Instance.new("ImageLabel") -- controller: Roblox's picture of the button, no white chip behind it
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.fromScale(1.2, 1.2)
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.5)
	glyph.ScaleType = Enum.ScaleType.Fit
	glyph.ZIndex = 3
	glyph.Parent = chip
	local function refresh()
		local mode = KeyHint.Mode()
		local img = if mode == "Gamepad" then KeyHint.PadImage(pad) else ""
		glyph.Image = img
		glyph.Visible = img ~= ""
		chip.BackgroundTransparency = if img ~= "" then 1 else 0
		cs.Enabled = img == ""
		chip.Text = if img ~= "" then "" elseif mode == "Gamepad" then PadMap.Short(pad) else KeyHint.KeyText(key)
		chip.Visible = mode ~= "Touch" -- a phone taps the tile itself
	end
	chipRefresh[b] = refresh
	KeyHint.Watch(refresh)
	return b
end
local function artOf(b: TextButton): Frame
	return b:FindFirstChild("Art") :: Frame
end
local function resetWord(b: TextButton)
	wordOf(b).Text = tostring(b:GetAttribute("Word"))
	local refresh = chipRefresh[b]
	if refresh then
		refresh()
	end
end

local WHITE = Color3.new(1, 1, 1)
local GAP = TILE + SPACE
local exitButton = roundButton("Exit", "Leave", Enum.KeyCode.X, Enum.KeyCode.ButtonSelect, "close", -GAP)
-- Door: a white door in a dark frame with a knob, and an arrow out.
local door = shape(artOf(exitButton), UDim2.fromOffset(34, 50), UDim2.new(0.5, -6, 0.5, 0), UiTheme.INK, UDim.new(0, 6))
shape(door, UDim2.fromOffset(26, 42), UDim2.fromScale(0.5, 0.5), WHITE, UDim.new(0, 4))
shape(door, UDim2.fromOffset(7, 7), UDim2.new(0.5, 7, 0.5, 2), UiTheme.INK, UDim.new(0.5, 0))
local arrow = shape(artOf(exitButton), UDim2.fromOffset(22, 8), UDim2.new(0.5, 20, 0.5, 0), WHITE, UDim.new(0, 3))
local tip = shape(arrow, UDim2.fromOffset(12, 12), UDim2.new(1, 0, 0.5, 0), WHITE, UDim.new(0, 2))
tip.Rotation = 45

local watchButton = roundButton("Spectate", "Watch", Enum.KeyCode.V, Enum.KeyCode.ButtonY, "purple", GAP)
-- Eye: a white almond with a blue iris and a dark pupil.
local eye = shape(artOf(watchButton), UDim2.fromOffset(62, 34), UDim2.fromScale(0.5, 0.5), WHITE, UDim.new(0.5, 0))
shape(eye, UDim2.fromOffset(26, 26), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(70, 140, 230), UDim.new(0.5, 0))
shape(eye, UDim2.fromOffset(12, 12), UDim2.fromScale(0.5, 0.5), UiTheme.INK, UDim.new(0.5, 0))
shape(eye, UDim2.fromOffset(5, 5), UDim2.new(0.5, 4, 0.5, -4), WHITE, UDim.new(0.5, 0))

-- The Shot tile (boss 2026-12-13: "a ui to use it if you got it once your down"): same size as the others but it
-- glows (a soft pulsing halo behind it) and bounces in the moment you go down, so you notice it. It sits in a slot
-- whose UIScale does the bounce (the tile's own UIScale is the press squish).
local shotSlot = Instance.new("Frame")
shotSlot.Name = "ShotSlot"
shotSlot.AnchorPoint = Vector2.new(0.5, 0.5)
shotSlot.Position = UDim2.fromScale(0.5, 0.5)
shotSlot.Size = UDim2.fromOffset(TILE, TILE)
shotSlot.BackgroundTransparency = 1
shotSlot.Parent = tray
local pop = Instance.new("UIScale")
pop.Name = "Pop"
pop.Parent = shotSlot
local halo = Instance.new("Frame")
halo.Name = "Halo"
halo.AnchorPoint = Vector2.new(0.5, 0.5)
halo.Position = UDim2.fromScale(0.5, 0.5)
halo.Size = UDim2.fromOffset(TILE + 8, TILE + 8)
halo.BackgroundColor3 = Color3.fromRGB(170, 255, 120)
halo.BackgroundTransparency = 0.4
halo.BorderSizePixel = 0

halo.Parent = shotSlot
do
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 20)
	hc.Parent = halo
end
local shotButton = roundButton("Shot", "Get up", Enum.KeyCode.R, Enum.KeyCode.ButtonX, "go", 0, shotSlot)
-- Syringe, drawn in a group turned 40 degrees: needle, hub, a clear barrel with green medicine and tick marks, the
-- finger grip, the plunger rod and its thumb pad.
do
	local INK = UiTheme.INK
	local STEEL = Color3.fromRGB(205, 212, 225)
	local syr = Instance.new("Frame")
	syr.Name = "Syringe"
	syr.AnchorPoint = Vector2.new(0.5, 0.5)
	syr.Position = UDim2.fromScale(0.5, 0.5)
	syr.Size = UDim2.fromOffset(76, 18)
	syr.BackgroundTransparency = 1
	syr.Rotation = -40
	syr.Parent = artOf(shotButton)
	local function piece(size: Vector2, x: number, color: Color3, r: number?, outline: number?): Frame
		local f = shape(syr, UDim2.fromOffset(size.X, size.Y), UDim2.new(0, x, 0.5, 0), color, if r then UDim.new(0, r) else nil)
		if outline then
			local s = Instance.new("UIStroke")
			s.Color = INK
			s.Thickness = outline
			s.Parent = f
		end
		return f
	end
	piece(Vector2.new(16, 2.5), 8, STEEL, nil, 1) -- needle
	piece(Vector2.new(6, 8), 18, STEEL, 2, 2) -- hub
	local barrel = piece(Vector2.new(34, 16), 38, WHITE, 4, 2.5)
	shape(barrel, UDim2.fromOffset(22, 10), UDim2.new(0, 13, 0.5, 0), Color3.fromRGB(110, 235, 120), UDim.new(0, 3))
	for i = 1, 3 do -- tick marks on the barrel
		shape(barrel, UDim2.fromOffset(2, 6), UDim2.new(0, 6 + i * 6, 0, 3), INK, nil)
	end
	piece(Vector2.new(4, 26), 57, WHITE, 2, 2) -- finger grip
	piece(Vector2.new(12, 4), 65, STEEL, nil, 1.5) -- plunger rod
	piece(Vector2.new(4, 14), 73, WHITE, 2, 2) -- thumb pad
end

local haloTweens: { Tween } = {}
local function setGlow(on: boolean)
	for _, t in haloTweens do
		t:Cancel()
	end
	table.clear(haloTweens)
	if not on then
		return
	end
	halo.Size = UDim2.fromOffset(TILE + 6, TILE + 6)
	halo.BackgroundTransparency = 0.35
	local info = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local t = TweenService:Create(halo, info, { Size = UDim2.fromOffset(TILE + 20, TILE + 20), BackgroundTransparency = 0.8 })
	t:Play()
	table.insert(haloTweens, t)
end
local function bounceShot()
	pop.Scale = 0.2
	TweenService:Create(pop, TweenInfo.new(0.55, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Exit -----------------------------------------------------------------------------------------------------
local exitArmed = 0
local function pressExit()
	if exitArmed > 0 and os.clock() - exitArmed < 3 then
		exitArmed = 0
		requestEvent:FireServer("Exit")
		wordOf(exitButton).Text = "Leaving..."
	else
		exitArmed = os.clock()
		wordOf(exitButton).Text = "Sure?"
	end
end
exitButton.Activated:Connect(pressExit)

-- Watch (spectate) -----------------------------------------------------------------------------------------
local watchIndex = 0
local friendCache: { [number]: boolean } = {}
local function isFriend(other: Player): boolean
	local known = friendCache[other.UserId]
	if known == nil then
		local ok, yes = pcall(function()
			return player:IsFriendsWith(other.UserId)
		end)
		known = ok and yes == true
		friendCache[other.UserId] = known
	end
	return known == true
end

local function canWatch(other: Player): boolean
	local c = other.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if other == player or not root or not root:IsA("BasePart") or other:GetAttribute("InLobby") == true then
		return false
	end
	local crew = player:GetAttribute("CrewId")
	if crew ~= nil and other:GetAttribute("CrewId") == crew then
		return true
	end
	if isFriend(other) then
		return true
	end
	local mine = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return mine ~= nil and mine:IsA("BasePart") and (mine.Position - root.Position).Magnitude <= D.SpectateReach
end

local function watchSelf()
	watchIndex = 0
	watching.Text = ""
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
end

local function pressWatch()
	local list = {}
	for _, other in Players:GetPlayers() do
		if canWatch(other) then
			table.insert(list, other)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	watchIndex += 1
	if watchIndex > #list then
		watchSelf()
		if #list == 0 then
			watching.Text = "No one near"
			task.delay(1.5, function()
				if watchIndex == 0 then
					watching.Text = ""
				end
			end)
		end
		return
	end
	local other = list[watchIndex]
	local hum = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
		watching.Text = `Watching {other.DisplayName}`
	end
end
watchButton.Activated:Connect(pressWatch)

-- Shot -----------------------------------------------------------------------------------------------------
local function hasShot(): boolean
	local n = player:GetAttribute("Item_ReviveShot")
	return typeof(n) == "number" and n > 0
end
local function pressShot()
	if hasShot() then
		requestEvent:FireServer("Shot")
	end
end
shotButton.Activated:Connect(pressShot)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not gui.Enabled then
		return
	end
	if input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.ButtonSelect then
		pressExit()
	elseif input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.ButtonY then
		pressWatch()
	elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX then
		pressShot()
	end
end)

-- The jab: your arm swings to the other arm or to a leg a few times (local; the server shows the syringe).
local jabUntil = 0
local function shoulder(): any -- a Motor6D, or an AnimationConstraint on upgraded R15 avatars (both have Transform)
	local c = player.Character
	if not c then
		return nil
	end
	local m = c:FindFirstChild("RightShoulder", true) or c:FindFirstChild("Right Shoulder", true)
	return if m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) then m else nil
end
player:GetAttributeChangedSignal("ShotUse"):Connect(function()
	if player:GetAttribute("ShotUse") ~= nil then
		jabUntil = os.clock() + D.ShotSeconds
	end
end)
RunService.PreSimulation:Connect(function()
	if os.clock() > jabUntil then
		return
	end
	local m = shoulder()
	if not m then
		return
	end
	local jab = 0.5 + 0.5 * math.sin(os.clock() * 14)
	m.Transform = if player:GetAttribute("ShotUse") == "Leg" then CFrame.Angles(math.rad(-20 - 30 * jab), 0, math.rad(10))
		else CFrame.Angles(math.rad(-70), 0, math.rad(60 + 25 * jab))
end)

-- Little messages (also when you are not down: "Need a Medkit" when you try to revive a stranger) -------------
local toastGui = Instance.new("ScreenGui")
toastGui.Name = "DownedToast"
toastGui.ResetOnSpawn = false
toastGui.DisplayOrder = 21
toastGui.Parent = player:WaitForChild("PlayerGui")
local toast = title:Clone()
toast.Name = "Toast"
toast.Position = UDim2.fromScale(0.5, 0.6)
toast.Size = UDim2.fromOffset(460, 44)
toast.TextColor3 = Color3.new(1, 1, 1)
toast.Visible = false
toast.Parent = toastGui
local toastId = 0
local function say(text: string)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.Visible = true
	task.delay(2.5, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end
requestEvent.OnClientEvent:Connect(function(kind: any, what: any)
	if kind == "Need" and what == "Medkit" then
		say("Need a 💊 Medkit")
	elseif kind == "ExitFailed" then
		say("Can't leave right now")
		resetWord(exitButton)
	end
end)

-- Medkit use: the short Heal clip (the server puts the kit in your hand). The stim: a cheer and "Super fast!".
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
player:GetAttributeChangedSignal("HealAnim"):Connect(function()
	ActionAnims.Play("Heal")
end)
player:GetAttributeChangedSignal("StimUntil"):Connect(function()
	if typeof(player:GetAttribute("StimUntil")) == "number" then
		task.delay(0.2, ActionAnims.Play, "StimUp")
		say("⚡ Super fast!")
	end
end)

-- The down animation, on every screen (boss 2026-12-13: "a better down animation before countdown ends"; Dec 12:
-- "limbs moved like the avatar is unconscious"). The server lays the body flat on its back at once; here (R15):
--   1. the fall (DOWNED.FallSeconds): the knees give, the body tips back faster and faster with the arms thrown up,
--      lands with a small bounce and the limbs flop loose;
--   2. out cold until the timer ends: limp arms and legs, the head rolled to one side, slow breathing, and now and then
--      a weak twitch or a hand reaching up. Breathing and twitches get slower and weaker as the timer runs down.
-- Joint Transforms (Motor6D or the upgraded AnimationConstraint joints) are set in PreSimulation, after the Animator.
local LIMP: { [string]: CFrame } = { -- lying on the back, everything loose
	Waist = CFrame.Angles(math.rad(-4), math.rad(6), 0),
	Neck = CFrame.Angles(math.rad(-8), math.rad(38), math.rad(10)),
	RightShoulder = CFrame.Angles(math.rad(-4), math.rad(-10), math.rad(64)),
	LeftShoulder = CFrame.Angles(math.rad(6), math.rad(8), math.rad(-46)),
	RightElbow = CFrame.Angles(math.rad(30), 0, 0),
	LeftElbow = CFrame.Angles(math.rad(14), 0, 0),
	RightWrist = CFrame.Angles(math.rad(-12), 0, math.rad(14)),
	LeftWrist = CFrame.Angles(math.rad(-8), 0, math.rad(-10)),
	RightHip = CFrame.Angles(math.rad(8), math.rad(-12), math.rad(12)),
	LeftHip = CFrame.Angles(math.rad(18), math.rad(10), math.rad(-7)),
	RightKnee = CFrame.Angles(math.rad(-12), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-30), 0, 0),
	RightAnkle = CFrame.Angles(math.rad(-20), 0, math.rad(-12)),
	LeftAnkle = CFrame.Angles(math.rad(-14), 0, math.rad(10)),
}
local BUCKLE: { [string]: CFrame } = { -- the first moment: knees give, the body sags forward
	Waist = CFrame.Angles(math.rad(14), 0, 0),
	Neck = CFrame.Angles(math.rad(18), 0, 0),
	RightHip = CFrame.Angles(math.rad(34), 0, 0),
	LeftHip = CFrame.Angles(math.rad(28), 0, 0),
	RightKnee = CFrame.Angles(math.rad(-55), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-48), 0, 0),
	RightShoulder = CFrame.Angles(math.rad(10), 0, math.rad(10)),
	LeftShoulder = CFrame.Angles(math.rad(10), 0, math.rad(-10)),
}
local TWITCH = { "RightShoulder", "LeftShoulder", "Neck", "RightHip", "LeftShoulder", "RightShoulder" }
local TWITCH_SECONDS = 1.1

type Body = {
	at: number, -- os.clock() the fall began
	owner: Player,
	motors: { [string]: any },
	nextTwitch: number,
	twitchAt: number,
	twitchJoint: string,
	twitchSide: number,
	phase: number, -- breathing offset so two bodies don't breathe together
}
local bodies: { [Model]: Body } = {}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function release(c: Model, body: Body)
	for _, m in body.motors do
		if m.Parent then
			m.Transform = CFrame.identity
		end
	end
	bodies[c] = nil
end

-- The badge's dizzy stars turn slowly (one looping tween per badge, nothing per frame).
local function spinStars(c: Model)
	local head = c:WaitForChild("Head", 3)
	local tag = head and head:WaitForChild("DownedTag", 3)
	local stars = tag and tag:FindFirstChild("Stars")
	if stars and stars:IsA("GuiObject") then
		TweenService:Create(stars, TweenInfo.new(6, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()
	end
end

local function watchBody(other: Player)
	other:GetAttributeChangedSignal("Downed"):Connect(function()
		local c = other.Character
		if not c then
			return
		end
		if typeof(other:GetAttribute("Downed")) ~= "number" then
			local body = bodies[c]
			if body then
				release(c, body)
			end
			return
		end
		local motors: { [string]: any } = {}
		for _, d in c:GetDescendants() do
			if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
				motors[d.Name] = d
			end
		end
		bodies[c] = {
			at = os.clock(),
			owner = other,
			motors = motors,
			nextTwitch = os.clock() + D.FallSeconds + 1.5 + math.random() * 2,
			twitchAt = -100,
			twitchJoint = "RightShoulder",
			twitchSide = 1,
			phase = math.random() * 6,
		}
		task.spawn(spinStars, c)
	end)
end
for _, other in Players:GetPlayers() do
	watchBody(other)
end
Players.PlayerAdded:Connect(watchBody)

RunService.PreSimulation:Connect(function()
	if next(bodies) == nil then
		return
	end
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	for c, body in bodies do
		local hum = c:FindFirstChildOfClass("Humanoid")
		local root = body.motors.Root
		if not c.Parent or not hum or not root or typeof(body.owner:GetAttribute("Downed")) ~= "number" then
			release(c, body)
			continue
		end
		local untilT = body.owner:GetAttribute("Downed") :: number
		local life = math.clamp((untilT - serverNow) / D.Seconds, 0, 1) -- 1 = just went down, 0 = timer ending
		local t = (now - body.at) / D.FallSeconds -- 0..1 during the fall
		local mine = body.owner == player and now < jabUntil -- the stim jab owns the right arm

		-- the body: upright -> tipping back -> a small bounce on landing -> flat
		local lift = hum.HipHeight + 0.4
		if t < 1 then
			local tip = smooth((t - 0.12) / 0.78)
			tip = tip * tip -- faster and faster
			local up = 1 - tip
			local sag = 0.5 * smooth(t / 0.25) * up -- the knees give first
			local bounce = if t > 0.9 then math.sin((t - 0.9) / 0.1 * math.pi) * 0.25 else 0
			-- lying on the back the root's -Z points up: lift along it and turn the body back up
			root.Transform = CFrame.new(0, 0, -(lift - sag) * up - bounce) * CFrame.Angles(math.rad(-90) * up, 0, 0)
		else
			local after = (now - body.at) - D.FallSeconds
			local settle = if after < 0.35 then math.sin(after / 0.35 * math.pi) * 0.08 else 0
			root.Transform = CFrame.new(0, 0, -settle)
		end

		-- the limbs: buckle, arms thrown up in the fall, then limp
		local buckle = if t < 1 then smooth(t / 0.2) * (1 - smooth((t - 0.3) / 0.4)) else 0
		local limp = smooth((t - 0.35) / 0.65)
		local fling = if t < 1 then math.sin(math.clamp((t - 0.2) / 0.8, 0, 1) * math.pi) else 0
		local breathRate = 0.18 + 0.17 * life -- breaths per second, slower near the end
		local breath = math.sin((now + body.phase) * breathRate * math.pi * 2) * (0.35 + 0.65 * life) * limp
		-- now and then a weak twitch or reach (rarer and weaker near the end)
		if t >= 1 and now >= body.nextTwitch then
			body.twitchAt = now
			body.twitchJoint = TWITCH[math.random(#TWITCH)]
			body.twitchSide = if math.random() < 0.5 then -1 else 1
			body.nextTwitch = now + 2.5 + (1 - life) * 4 + math.random() * 2.5
		end
		local tw = (now - body.twitchAt) / TWITCH_SECONDS
		local twitch = if tw < 1 then math.sin(tw * math.pi) ^ 2 * (0.3 + 0.7 * life) else 0
		for name, m in body.motors do
			if name == "Root" or (mine and (name == "RightShoulder" or name == "RightElbow")) then
				continue
			end
			local pose = LIMP[name]
			if not pose then
				continue
			end
			local cf = CFrame.identity:Lerp(BUCKLE[name] or CFrame.identity, buckle):Lerp(pose, limp)
			if name == "RightShoulder" or name == "LeftShoulder" then
				cf = CFrame.Angles(math.rad(70) * fling, 0, 0) * cf -- arms thrown up as you go over
				cf *= CFrame.Angles(math.rad(-2) * breath, 0, 0)
			elseif name == "Waist" then
				cf *= CFrame.Angles(math.rad(4) * breath, 0, 0) -- the chest rises and falls
			elseif name == "Neck" then
				cf *= CFrame.Angles(math.rad(-2) * breath, 0, 0)
			end
			if twitch > 0 and name == body.twitchJoint then
				if name == "Neck" then
					cf = CFrame.Angles(math.rad(14) * twitch, math.rad(-20) * twitch, 0) * cf -- the head lifts a little
				elseif name == "RightHip" then
					cf = CFrame.Angles(math.rad(22) * twitch, 0, 0) * cf -- a knee draws up
				else
					cf = CFrame.Angles(math.rad(48) * twitch, 0, 0) * cf -- a hand reaches up
				end
			elseif twitch > 0 and body.twitchJoint == "RightShoulder" and name == "RightElbow"
				or twitch > 0 and body.twitchJoint == "LeftShoulder" and name == "LeftElbow" then
				cf *= CFrame.Angles(math.rad(30) * twitch, 0, 0)
			elseif twitch > 0 and body.twitchJoint == "RightHip" and name == "RightKnee" then
				cf *= CFrame.Angles(math.rad(-35) * twitch, 0, 0)
			end
			m.Transform = cf
		end
	end
end)

local wasShot = false
local function refreshMine()
	local down = typeof(player:GetAttribute("Downed")) == "number"
	if gui.Enabled and not down then
		watchSelf()
	end
	gui.Enabled = down
	if down then
		exitArmed = 0
		resetWord(exitButton)
		wasShot = false -- the per-frame check below pops the Shot tile in if you have one
	else
		setGlow(false)
	end
end
player:GetAttributeChangedSignal("Downed"):Connect(refreshMine)
player.CharacterAdded:Connect(function()
	watchIndex = 0
	watching.Text = ""
end)
refreshMine()

local lastSecond = -1
RunService.RenderStepped:Connect(function()
	if not gui.Enabled then
		return
	end
	local serverNow = workspace:GetServerTimeNow()
	local untilT = player:GetAttribute("Downed")
	local left = if typeof(untilT) == "number" then math.max(0, untilT - serverNow) else 0
	local secs = math.ceil(left)
	-- the time band drains smoothly; yellow, turning red over the last 5 s, with a heartbeat each second there
	setBand(timeBand, left / D.Seconds)
	local hot = 1 - math.clamp((left - 0) / 5, 0, 1)
	local col = TIME_YELLOW:Lerp(TIME_RED, hot)
	for _, disc in timeBand.discs do
		disc.BackgroundColor3 = col
	end
	if secs ~= lastSecond then
		lastSecond = secs
		count.Text = tostring(secs)
		count.TextColor3 = if secs <= 5 then Color3.fromRGB(255, 120, 100) else Color3.new(1, 1, 1)
		if secs <= 5 and secs > 0 then
			beat.Scale = 1.14
			TweenService:Create(beat, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
	dim.BackgroundTransparency = 0.85 - 0.15 * (1 - math.clamp(left / D.Seconds, 0, 1))
	local shot = hasShot()
	if wasShot ~= shot then -- two tiles close up when there is no Revive Shot; the Shot tile bounces in and glows
		wasShot = shot
		shotSlot.Visible = shot
		tray.Size = UDim2.fromOffset((if shot then 3 else 2) * TILE + (if shot then 2 else 1) * SPACE + 2 * PAD, TILE + 2 * PAD)
		exitButton.Position = UDim2.new(0.5, if shot then -GAP else -GAP / 2, 0.5, 0)
		watchButton.Position = UDim2.new(0.5, if shot then GAP else GAP / 2, 0.5, 0)
		setGlow(shot)
		if shot then
			bounceShot()
		end
	end
	if exitArmed > 0 and os.clock() - exitArmed >= 3 then
		exitArmed = 0
		resetWord(exitButton)
	end
	stroke.Transparency = 0.35 + 0.25 * math.sin(os.clock() * 4)
	-- layout: the ring sits above the tray; on short (phone) screens there's no room under the title, so it sits
	-- beside the tray instead. Everything shrinks a little on short screens (FIT).
	local fit = fitScale()
	if fits[1].Scale ~= fit then
		for _, s in fits do
			s.Scale = fit
		end
	end
	local cam = workspace.CurrentCamera
	local trayH = (TILE + 2 * PAD) * fit
	local ringPos = if cam and cam.ViewportSize.Y < 600
		then UDim2.new(0.5, (tray.Size.X.Offset / 2 + 12 + RING / 2) * fit, 1, -104 - trayH / 2)
		else UDim2.new(0.5, 0, 1, -104 - trayH - 18 - RING / 2 * fit)
	if ringHolder.Position ~= ringPos then
		ringHolder.Position = ringPos
	end
	-- the green band: fills while someone holds Revive on you
	local at = player:GetAttribute("ReviveAt")
	local by = player:GetAttribute("ReviveBy")
	-- (a helper who left mid-hold never sends "hold ended": a hold older than ReviveHold + 1 s is over)
	if typeof(at) == "number" and serverNow - at < D.ReviveHold + 1 then
		setBand(helpBand, (serverNow - at) / D.ReviveHold)
		title.Text = if typeof(by) == "string" then `{by} is helping!` else "Help is here!"
		title.TextColor3 = RING_GREEN
	else
		setBand(helpBand, 0)
		title.Text = "Wait for help!"
		title.TextColor3 = Color3.fromRGB(255, 90, 80)
	end
end)
