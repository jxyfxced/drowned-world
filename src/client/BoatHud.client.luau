--!strict
-- BoatHud (brother A 2026-12-11: "add boat speed ui too simple", "some faster if boat has boost never long boosts",
-- "Add boost to some boats"). Only for the driver, after the "how to drive" card (Boat.client) has had its few seconds:
--  * A small round-ended gauge at the bottom centre, above the tool bar: a big bold speed number and a short bar that
--    fills with speed (aqua; orange while boosting; a white tick marks the normal top speed on boost boats).
--  * Boats with a boost (Config.BOATS Boost = true) also get a round 🔥 button on the gauge: a dark disc covers it and
--    shrinks while it recharges; ready = it glows. Its key shows under it (Shift, or the controller's X / □).
--  * Boost: PC LeftShift, controller ButtonX (bound above the prompts while you drive, so it never opens one), phone the
--    big round 🔥 button left of jump (MobileHud, HudBus action "BoatBoost"). This screen starts the burst at once
--    (sets the model's BoostUntil / BoostReady here) and asks the server (Remotes.BoatBoost), which checks it and sets
--    the real ones. BoatView.client runs the boat, prop, spray and view kick from BoostUntil.
-- Tunables: Config.BOAT_BOOST, Config.BOATS.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local B = Config.BOAT_BOOST
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local boostEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BoatBoost") :: RemoteEvent

local AQUA = Color3.fromRGB(70, 215, 255)
local HOT = Color3.fromRGB(255, 150, 30)
local K = UiTheme.KINDS.main

local function round(obj: GuiObject, r: UDim)
	local c = obj:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = obj
end

-- The gauge ------------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "BoatGauge" -- HudScale shrinks it on short (phone) screens
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = playerGui

local WIDE, NARROW, HIGH = 214, 160, 56
-- holder: placed and shrunk for phones (HudScale); body: pops in with its own scale
local holder = Instance.new("Frame")
holder.Name = "Gauge"
holder.AnchorPoint = Vector2.new(0.5, 1)
holder.Position = UDim2.new(0.5, 0, 1, -100) -- above the tool bar (bottom -12, 64 high), in the driving card's spot
holder.Size = UDim2.fromOffset(WIDE, HIGH)
holder.BackgroundTransparency = 1
holder.Parent = gui

local body = Instance.new("Frame")
body.Name = "Body"
body.AnchorPoint = Vector2.new(0.5, 0.5)
body.Position = UDim2.fromScale(0.5, 0.5)
body.Size = UDim2.fromScale(1, 1)
body.Parent = holder
UiTheme.Gloss(body, UiTheme.BODY_TOP, UiTheme.BODY)
round(body, UDim.new(0.5, 0))
UiTheme.Outline(body, UiTheme.EDGE, 3)
local pop = Instance.new("UIScale")
pop.Parent = body

local number = Instance.new("TextLabel")
number.Name = "Speed"
number.BackgroundTransparency = 1
number.Position = UDim2.fromOffset(10, 0)
number.Size = UDim2.new(0, 62, 1, 0)
number.Text = "0"
number.TextXAlignment = Enum.TextXAlignment.Center
number.Parent = body
UiTheme.Text(number, 34, 3)

local track = Instance.new("Frame")
track.Name = "Track"
track.AnchorPoint = Vector2.new(0, 0.5)
track.Position = UDim2.new(0, 78, 0.5, 0)
track.Size = UDim2.fromOffset(72, 14)
track.BackgroundColor3 = UiTheme.INK
track.BackgroundTransparency = 0.15
track.Parent = body
round(track, UDim.new(0.5, 0))

local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = AQUA
fill.BorderSizePixel = 0
fill.Parent = track
round(fill, UDim.new(0.5, 0))
local fillGlow = Instance.new("UIStroke")
fillGlow.Color = HOT
fillGlow.Thickness = 0
fillGlow.Transparency = 0.2
fillGlow.Parent = fill

local topTick = Instance.new("Frame") -- the normal top speed, on boats that can go past it
topTick.Name = "Top"
topTick.AnchorPoint = Vector2.new(0.5, 0.5)
topTick.Size = UDim2.new(0, 3, 1, 6)
topTick.BackgroundColor3 = Color3.new(1, 1, 1)
topTick.BorderSizePixel = 0
topTick.ZIndex = 3
topTick.Parent = track

-- the boost button on the gauge
local glow = Instance.new("Frame")
glow.Name = "Glow"
glow.AnchorPoint = Vector2.new(0.5, 0.5)
glow.Position = UDim2.new(1, -33, 0.5, 0)
glow.Size = UDim2.fromOffset(58, 58)
glow.BackgroundColor3 = Color3.fromRGB(255, 220, 90)
glow.BackgroundTransparency = 1
glow.Parent = body
round(glow, UDim.new(0.5, 0))

local icon = Instance.new("TextLabel")
icon.Name = "Boost"
icon.AnchorPoint = Vector2.new(0.5, 0.5)
local ICON_POS = UDim2.new(1, -33, 0.5, 0)
icon.Position = ICON_POS
icon.Size = UDim2.fromOffset(46, 46)
icon.Text = "🔥"
icon.TextSize = 26
icon.Font = Enum.Font.FredokaOne
icon.ZIndex = 2 -- over the glow
icon.Parent = body
UiTheme.Gloss(icon, K[1], K[2])
round(icon, UDim.new(0.5, 0))
local iconStroke = UiTheme.Outline(icon, K[3], 3)
local iconPop = Instance.new("UIScale")
iconPop.Parent = icon

local shade = Instance.new("Frame") -- shrinks away while the boost recharges
shade.Name = "Shade"
shade.AnchorPoint = Vector2.new(0.5, 0.5)
shade.Position = UDim2.fromScale(0.5, 0.5)
shade.Size = UDim2.fromScale(0, 0)
shade.BackgroundColor3 = UiTheme.INK
shade.BackgroundTransparency = 0.35
shade.ZIndex = 2
shade.Parent = icon
round(shade, UDim.new(0.5, 0))

local chip = Instance.new("TextLabel") -- the key, like the hits' key hints
chip.Name = "Key"
chip.AnchorPoint = Vector2.new(0.5, 0)
chip.Position = UDim2.new(0.5, 0, 1, -8)
chip.Size = UDim2.fromOffset(40, 18)
chip.BackgroundColor3 = Color3.new(1, 1, 1)
chip.TextColor3 = UiTheme.INK
chip.Font = Enum.Font.FredokaOne
chip.TextScaled = true
chip.ZIndex = 4
chip.Parent = icon
round(chip, UDim.new(0, 6))
local chipStroke = Instance.new("UIStroke")
chipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
chipStroke.Color = UiTheme.INK
chipStroke.Thickness = 2
chipStroke.Parent = chip

-- State --------------------------------------------------------------------------------------------------------

local boat: Model? = nil -- the boat I drive
local info: any = nil
local seatedAt = 0
local shown = 0 -- smoothed speed
local lastPos: Vector3? = nil
local phoneShade: Frame? = nil

local function myBoat(): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local seat = hum.SeatPart
	if seat and seat:IsA("VehicleSeat") and seat.Name == "DriverSeat" then
		local m = seat.Parent
		if m and m:IsA("Model") and m:GetAttribute("Boat") then
			return m
		end
	end
	return nil
end

local function num(v: any): number
	return if typeof(v) == "number" then v else 0
end

local function shake(obj: GuiObject, base: UDim2) -- base: its resting spot (a second shake must not shift it)
	local t = TweenService:Create(obj, TweenInfo.new(0.05, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Position = base + UDim2.fromOffset(4, 0) })
	t:Play()
	t.Completed:Once(function()
		obj.Position = base
	end)
end

local function tryBoost()
	local m = boat
	if not m or not info or not info.Boost then
		return
	end
	local now = workspace:GetServerTimeNow()
	if now < num(m:GetAttribute("BoostReady")) then
		shake(icon, ICON_POS) -- not ready yet
		return
	end
	-- start it here at once (the server checks it and sets the real times, which replace these)
	m:SetAttribute("BoostUntil", now + B.Seconds)
	m:SetAttribute("BoostReady", now + B.Seconds + B.Cooldown)
	boostEvent:FireServer(m)
	Audio.Play("BoatBoost")
	iconPop.Scale = 1.3
	TweenService:Create(iconPop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

HudBus.RegisterAction("BoatBoost", function(down: boolean)
	if down then
		tryBoost()
	end
end)

local bound = false
local function bind(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		-- above the prompts (X opens a prompt on foot) and Sprint (Shift runs on foot)
		ContextActionService:BindActionAtPriority("BoatBoost", function(_, state: Enum.UserInputState)
			if state == Enum.UserInputState.Begin then
				tryBoost()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 100, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonX)
	else
		ContextActionService:UnbindAction("BoatBoost")
	end
end

-- The phone's 🔥 button (MobileHud) gets the same shrinking dark disc while it recharges.
local function phoneButtonShade(): Frame?
	if phoneShade and phoneShade.Parent then
		return phoneShade
	end
	local mobile = playerGui:FindFirstChild("MobileHud")
	local button = mobile and mobile:FindFirstChild("Boost", true)
	if not (button and button:IsA("GuiObject")) then
		return nil
	end
	local s = shade:Clone()
	s.Parent = button
	phoneShade = s
	return s
end

-- The key under the 🔥: follows the device in use (checked when the gauge pops in, too).
-- Controller: Roblox's own picture of the button (KeyHint), no white key box behind it.
local padGlyph = Instance.new("ImageLabel")
padGlyph.Name = "Pad"
padGlyph.BackgroundTransparency = 1
padGlyph.AnchorPoint = Vector2.new(0.5, 0)
padGlyph.Position = UDim2.new(0.5, 0, 0, -4)
padGlyph.Size = UDim2.fromOffset(28, 28)
padGlyph.ScaleType = Enum.ScaleType.Fit
padGlyph.ZIndex = 5
padGlyph.Parent = chip
local function keyChip()
	local mode = KeyHint.Mode()
	local img = if mode == "Gamepad" then KeyHint.PadImage(Enum.KeyCode.ButtonX) else ""
	padGlyph.Image = img
	padGlyph.Visible = img ~= ""
	chip.BackgroundTransparency = if img ~= "" then 1 else 0
	chipStroke.Enabled = img == ""
	if img ~= "" then
		chip.Text = ""
	elseif mode == "Gamepad" then
		local label = PadMap.Label(Enum.KeyCode.ButtonX)
		chip.Text = if label.Text ~= "" then label.Text else "X"
		chip.TextColor3 = label.Color or UiTheme.INK
	else
		chip.Text = KeyHint.KeyText(Enum.KeyCode.LeftShift)
		chip.TextColor3 = UiTheme.INK
	end
	chip.Visible = mode ~= "Touch" -- phones press the big 🔥 button instead
end
KeyHint.Watch(keyChip) -- swaps live when you pick up a controller at the wheel

local function setBoat(m: Model?)
	boat = m
	info = if m then Config.BOATS[m:GetAttribute("Boat") :: string] else nil
	local canBoost = info ~= nil and info.Boost == true
	bind(canBoost)
	HudBus.SetState("BoatBoost", canBoost)
	seatedAt = os.clock()
	shown, lastPos = 0, nil
	gui.Enabled = false
	pop.Scale = 0.6
	-- the narrow gauge (no boost button) on boats without a boost
	holder.Size = UDim2.fromOffset(if canBoost then WIDE else NARROW, HIGH)
	glow.Visible, icon.Visible, topTick.Visible = canBoost, canBoost, canBoost
	if info then
		topTick.Position = UDim2.fromScale(1 / B.SpeedMult, 0.5)
		keyChip()
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	local m = myBoat()
	if m ~= boat then
		setBoat(m)
	end
	if not m or not info then
		return
	end
	-- after the driving card's few seconds, pop the gauge in
	local want = os.clock() - seatedAt >= B.HintSeconds and player:GetAttribute("InCutscene") == nil
	if want ~= gui.Enabled then
		gui.Enabled = want
		if want then
			keyChip()
			pop.Scale = 0.6
			TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
	-- speed: how far the boat moved on the water this frame (BoatView moves it every frame), smoothed
	local hull = m.PrimaryPart
	if hull and dt > 0 then
		local p = hull.Position
		local last = lastPos
		if last then
			local raw = Vector3.new(p.X - last.X, 0, p.Z - last.Z).Magnitude / dt
			if raw < info.Speed * 3 then -- not a snap back to the server's spot
				shown += (raw - shown) * math.min(1, dt * 6)
			end
		end
		lastPos = p
	end
	local now = workspace:GetServerTimeNow()
	local boosting = now < num(m:GetAttribute("BoostUntil"))
	local readyAt = num(m:GetAttribute("BoostReady"))
	local top = info.Speed * (if info.Boost then B.SpeedMult else 1)
	if gui.Enabled then
		number.Text = tostring(math.floor(shown + 0.5))
		fill.Size = UDim2.fromScale(math.clamp(shown / top, 0, 1), 1)
		fill.BackgroundColor3 = if boosting then HOT else AQUA
		fillGlow.Thickness = if boosting then 3 else 0
	end
	if not info.Boost then
		return
	end
	-- the 🔥 button: dark disc shrinks while recharging; ready = a soft gold pulse; boosting = bright
	local left = if boosting then 0 else math.clamp((readyAt - now) / B.Cooldown, 0, 1)
	local size = UDim2.fromScale(left, left)
	shade.Size = size
	local ps = phoneButtonShade()
	if ps then
		ps.Size = size
	end
	if boosting then
		glow.BackgroundTransparency = 0.15
		iconStroke.Color = Color3.new(1, 1, 1)
	elseif left <= 0 then
		glow.BackgroundTransparency = 0.55 + 0.25 * math.sin(os.clock() * 5)
		iconStroke.Color = K[3]
	else
		glow.BackgroundTransparency = 1
		iconStroke.Color = K[3]
	end
end)
