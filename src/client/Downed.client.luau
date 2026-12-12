--!strict
-- Downed, not dead (DownedService). Turns this character's Dead state off so health 0 goes to the server's downed
-- rule instead. While you are down (you can't move): a red edge on the screen, "Wait for help!", the seconds left
-- and three menu-style tiles along the bottom (brother A 2026-12-10: "exit button (to lobby) and spectate button (only your
-- crew or friends or anyone that gets in radius)"):
--   Exit     -> to the lobby (tap twice: "Sure?" first, so a kid can't leave by accident)
--   Watch    -> the camera follows a crewmate, a friend or anyone near (tap again for the next one, then back)
--   Shot     -> only with a 💉 Revive Shot in your bag: get up yourself (your arm jabs at an arm or a leg)
-- Keys on PC: X = Exit, V = Watch, R = Shot. The red glow and 💀 "Revive" badge come from the server.
-- Death, stim and Medkit (brother A queue 2026-12-11):
--   * The fall: whoever goes down tips over backwards onto their back (a short tweened pose, on every screen).
--   * The seconds left sit in a ring; while a crewmate holds Revive on you it fills green and the title says who.
--   * Using a Medkit plays the short Heal clip (server: a kit in your hand); the Revive Shot (our stim) ends with a
--     cheer and a speed boost ("Super fast!"). Clips are Config.ACTION_ANIMS (no new uploads).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

local edge = Instance.new("Frame")
edge.AnchorPoint = Vector2.new(0.5, 0.5)
edge.Position = UDim2.fromScale(0.5, 0.5)
edge.Size = UDim2.new(1, -40, 1, -40) -- the stroke draws outside the frame: inset so it shows on screen
edge.BackgroundTransparency = 1
edge.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(220, 30, 30)
stroke.Thickness = 40
stroke.Transparency = 0.35
stroke.Parent = edge

local title = Instance.new("TextLabel")
title.Name = "Title"
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.22)
title.Size = UDim2.fromOffset(520, 70)
title.BackgroundTransparency = 1
title.Font = Enum.Font.LuckiestGuy
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 90, 80)
title.TextStrokeTransparency = 0
title.Text = "Wait for help!"
title.Parent = gui

-- The revive ring above the buttons (higher up it sat on the 💀 badge over your head): the seconds left in the
-- middle, a dark track that fills green clockwise while someone holds Revive on you (two half-discs, each turned by
-- a hard-edged gradient, like PromptLook's hold ring).
local RING_GREEN = Color3.fromRGB(110, 240, 130)
local ring = Instance.new("Frame")
ring.Name = "ReviveRing"
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.new(0.5, 0, 1, -330)
ring.Size = UDim2.fromOffset(116, 116)
ring.BackgroundColor3 = UiTheme.INK
ring.BackgroundTransparency = 0.25
ring.Parent = gui
do
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Thickness = 3
	rim.Color = Color3.new(1, 1, 1)
	rim.Parent = ring
end
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local ringGrads: { UIGradient } = {}
for i, side in { 1, 0 } do -- right half, then left half
	local clip = Instance.new("Frame")
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Position = UDim2.fromScale(side * 0.5, 0)
	clip.Size = UDim2.fromScale(0.5, 1)
	clip.Parent = ring
	local disc = Instance.new("Frame")
	disc.BackgroundColor3 = RING_GREEN
	disc.BorderSizePixel = 0
	disc.Position = UDim2.fromScale(-side, 0)
	disc.Size = UDim2.fromScale(2, 1)
	disc.Parent = clip
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0.5, 0)
	dc.Parent = disc
	local g = Instance.new("UIGradient")
	g.Transparency = HALF
	g.Rotation = if i == 1 then 0 else 180
	g.Parent = disc
	ringGrads[i] = g
end
local hole = Instance.new("Frame") -- the middle stays dark so the number reads
hole.AnchorPoint = Vector2.new(0.5, 0.5)
hole.Position = UDim2.fromScale(0.5, 0.5)
hole.Size = UDim2.fromScale(0.72, 0.72)
hole.BackgroundColor3 = UiTheme.INK
hole.ZIndex = 2
hole.Parent = ring
do
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0.5, 0)
	hc.Parent = hole
end

local count = title:Clone()
count.Name = "Count"
count.AnchorPoint = Vector2.new(0.5, 0.5)
count.Position = UDim2.fromScale(0.5, 0.5)
count.Size = UDim2.fromScale(0.62, 0.5)
count.TextColor3 = Color3.new(1, 1, 1)
count.Text = ""
count.ZIndex = 3
count.Parent = ring

local watching = title:Clone()
watching.Name = "Watching"
watching.Position = UDim2.fromScale(0.5, 0.39)
watching.Size = UDim2.fromOffset(420, 36)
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
local TILE = 118
local tray = Instance.new("Frame")
tray.Name = "Tray"
tray.AnchorPoint = Vector2.new(0.5, 1)
tray.Position = UDim2.new(0.5, 0, 1, -104) -- above the hotbar
tray.Size = UDim2.fromOffset(3 * TILE + 2 * 22 + 36, TILE + 36)
tray.BackgroundColor3 = UiTheme.INK
tray.BackgroundTransparency = 0.35
tray.Parent = gui
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 24)
	c.Parent = tray
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(1, 1, 1)
	s.Transparency = 0.7
	s.Thickness = 2
	s.Parent = tray
end

local function roundButton(name: string, word: string, key: Enum.KeyCode, pad: Enum.KeyCode, kind: string, x: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(0.5, x, 0.5, 0)
	b.Size = UDim2.fromOffset(TILE, TILE)
	b.Text = ""
	b.Modal = true -- frees the mouse in first person so the buttons can be clicked
	b:SetAttribute("Word", word)
	b:SetAttribute("Key", key.Name)
	b.Parent = tray
	UiTheme.Chunky(b, kind)
	b.Text = ""
	local art = Instance.new("Frame") -- the drawn picture sits in the top part
	art.Name = "Art"
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.4)
	art.Size = UDim2.fromOffset(70, 60)
	art.BackgroundTransparency = 1
	art.Parent = b
	local label = Instance.new("TextLabel")
	label.Name = "Word"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -8)
	label.Size = UDim2.new(1, -14, 0, 26)
	label.BackgroundTransparency = 1
	label.Text = word
	label.Parent = b
	UiTheme.Word(label, 24)
	label.TextScaled = true
	local chip = Instance.new("TextLabel") -- the PC key, a little white chip in the corner
	chip.Name = "Key"
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.Position = UDim2.new(1, 6, 0, -6)
	chip.Size = UDim2.fromOffset(30, 30)
	chip.BackgroundColor3 = Color3.new(1, 1, 1)
	chip.Font = Enum.Font.FredokaOne
	chip.TextSize = 18
	chip.TextColor3 = UiTheme.INK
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
local GAP = TILE + 22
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

local shotButton = roundButton("Shot", "Get up", Enum.KeyCode.R, Enum.KeyCode.ButtonX, "go", 0)
-- Syringe: a white barrel with a green fill, a needle and a plunger.
local barrel = shape(artOf(shotButton), UDim2.fromOffset(46, 16), UDim2.fromScale(0.5, 0.5), WHITE, UDim.new(0, 4))
barrel.Rotation = -35
shape(barrel, UDim2.fromOffset(24, 10), UDim2.new(0.5, 4, 0.5, 0), Color3.fromRGB(110, 240, 130), UDim.new(0, 3))
shape(barrel, UDim2.fromOffset(16, 3), UDim2.new(0, -8, 0.5, 0), Color3.fromRGB(220, 225, 235), nil)
shape(barrel, UDim2.fromOffset(4, 22), UDim2.new(1, 2, 0.5, 0), WHITE, nil)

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
local function shoulder(): Motor6D?
	local c = player.Character
	if not c then
		return nil
	end
	local m = c:FindFirstChild("RightShoulder", true) or c:FindFirstChild("Right Shoulder", true)
	return if m and m:IsA("Motor6D") then m else nil
end
player:GetAttributeChangedSignal("ShotUse"):Connect(function()
	if player:GetAttribute("ShotUse") ~= nil then
		jabUntil = os.clock() + D.ShotSeconds
	end
end)
RunService.PreRender:Connect(function()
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

-- The fall: anyone who goes down tips over backwards onto their back. The server lays the body flat at once; here
-- the root joint starts the body upright and lets it fall, faster and faster, over DOWNED.FallSeconds (R15 only).
local falls: { [Model]: number } = {} -- character -> os.clock() the fall began
local function watchFalls(other: Player)
	other:GetAttributeChangedSignal("Downed"):Connect(function()
		local c = other.Character
		if c and typeof(other:GetAttribute("Downed")) == "number" then
			falls[c] = os.clock()
		end
	end)
end
for _, other in Players:GetPlayers() do
	watchFalls(other)
end
Players.PlayerAdded:Connect(watchFalls)
RunService.PreRender:Connect(function()
	for c, at in falls do
		local t = (os.clock() - at) / D.FallSeconds
		local lower = c:FindFirstChild("LowerTorso")
		local joint = lower and lower:FindFirstChild("Root")
		local hum = c:FindFirstChildOfClass("Humanoid")
		if t >= 1 or not c.Parent or not (joint and joint:IsA("Motor6D")) or not hum then
			falls[c] = nil
			continue
		end
		local up = 1 - t * t -- 1 = standing, 0 = flat
		local lift = hum.HipHeight + 0.4 -- the hips start where a standing body has them
		-- lying on the back, the root's -Z points up: lift along it and turn the body back up
		joint.Transform = CFrame.new(0, 0, -lift * up) * CFrame.Angles(math.rad(-90) * up, 0, 0)
	end
end)

local function refreshMine()
	local down = typeof(player:GetAttribute("Downed")) == "number"
	if gui.Enabled and not down then
		watchSelf()
	end
	gui.Enabled = down
	if down then
		exitArmed = 0
		resetWord(exitButton)
	end
end
player:GetAttributeChangedSignal("Downed"):Connect(refreshMine)
player.CharacterAdded:Connect(function()
	watchIndex = 0
	watching.Text = ""
end)
refreshMine()

RunService.RenderStepped:Connect(function()
	if not gui.Enabled then
		return
	end
	local untilT = player:GetAttribute("Downed")
	if typeof(untilT) == "number" then
		count.Text = tostring(math.max(0, math.ceil(untilT - os.time())))
	end
	local shot = hasShot()
	if shotButton.Visible ~= shot then -- two tiles close up when there is no Revive Shot
		shotButton.Visible = shot
		tray.Size = UDim2.fromOffset((if shot then 3 else 2) * TILE + (if shot then 2 else 1) * 22 + 36, TILE + 36)
		exitButton.Position = UDim2.new(0.5, if shot then -GAP else -GAP / 2, 0.5, 0)
		watchButton.Position = UDim2.new(0.5, if shot then GAP else GAP / 2, 0.5, 0)
	end
	if exitArmed > 0 and os.clock() - exitArmed >= 3 then
		exitArmed = 0
		resetWord(exitButton)
	end
	stroke.Transparency = 0.35 + 0.25 * math.sin(os.clock() * 4)
	-- short (phone) screens: no room between the title and the tray, so the ring sits beside the tray instead
	local cam = workspace.CurrentCamera
	local ringPos = if cam and cam.ViewportSize.Y < 600
		then UDim2.new(0.5, tray.Size.X.Offset / 2 + 16 + 58, 1, -104 - (TILE + 36) / 2)
		else UDim2.new(0.5, 0, 1, -330)
	if ring.Position ~= ringPos then
		ring.Position = ringPos
	end
	-- the revive ring: fills while someone holds Revive on you
	local at = player:GetAttribute("ReviveAt")
	local by = player:GetAttribute("ReviveBy")
	-- (a helper who left mid-hold never sends "hold ended": a hold older than ReviveHold + 1 s is over)
	if typeof(at) == "number" and workspace:GetServerTimeNow() - at < D.ReviveHold + 1 then
		local deg = math.clamp((workspace:GetServerTimeNow() - at) / D.ReviveHold, 0, 1) * 360
		ringGrads[1].Rotation = math.min(deg, 180)
		ringGrads[2].Rotation = 180 + math.max(0, deg - 180)
		title.Text = if typeof(by) == "string" then `{by} is helping!` else "Help is here!"
		title.TextColor3 = RING_GREEN
	else
		ringGrads[1].Rotation = 0
		ringGrads[2].Rotation = 180
		title.Text = "Wait for help!"
		title.TextColor3 = Color3.fromRGB(255, 90, 80)
	end
end)
