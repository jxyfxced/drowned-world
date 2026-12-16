--!strict
-- BoatHud (brother A 2026-12-11: "add boat speed ui too simple", "some faster if boat has boost never long boosts",
-- "Add boost to some boats"). Only for the driver, after the "how to drive" card (Boat.client) has had its few seconds:
--  * A small round-ended gauge at the bottom centre, above the tool bar: a big bold speed number and a short bar that
--    fills with speed (aqua; orange while boosting; a white tick marks the normal top speed on boost boats).
--  * Boats with a boost (Config.BOATS Boost = true) also get the shared round BoostMeter right of the gauge: its
--    ring fills while it recharges, drains during the boost, glows when ready; key / pad button / tap in the middle.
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
local Audio = require(script.Parent:WaitForChild("Audio"))

local B = Config.BOAT_BOOST
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local boostEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BoatBoost") :: RemoteEvent
local subSonarEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SubSonar") :: RemoteEvent

local AQUA = Color3.fromRGB(70, 215, 255)
local HOT = Color3.fromRGB(255, 150, 30)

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

local NARROW, HIGH = 160, 56
-- holder: placed and shrunk for phones (HudScale); body: pops in with its own scale
local holder = Instance.new("Frame")
holder.Name = "Gauge"
holder.AnchorPoint = Vector2.new(0.5, 1)
holder.Position = UDim2.new(0.5, 0, 1, -100) -- above the tool bar (bottom -12, 64 high), in the driving card's spot
holder.Size = UDim2.fromOffset(NARROW, HIGH)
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

-- the boost: the shared round BoostMeter (orange ring, blue body, 🔥), right of the gauge
local BoostMeter = require(script.Parent:WaitForChild("BoostMeter"))
local tryBoost: () -> () = function() end
local meter = BoostMeter.new({
	parent = gui,
	name = "BoostMeter",
	position = UDim2.new(0.5, NARROW / 2 + 54, 1, -128),
	icon = "🔥",
	fill = Color3.fromRGB(255, 170, 60),
	ready = Color3.fromRGB(255, 220, 90),
	active = HOT,
	body = Color3.fromRGB(40, 110, 220),
	key = Enum.KeyCode.LeftShift,
	pad = Enum.KeyCode.ButtonX,
	onTap = function()
		tryBoost()
	end,
})

-- State --------------------------------------------------------------------------------------------------------

local boat: Model? = nil -- the boat I drive
local info: any = nil
local seatedAt = 0
local shown = 0 -- smoothed speed
local lastPos: Vector3? = nil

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

function tryBoost()
	local m = boat
	if not m or not info or not info.Boost then
		return
	end
	local now = workspace:GetServerTimeNow()
	if now < num(m:GetAttribute("BoostReady")) then
		meter:Shake() -- not ready yet
		return
	end
	-- start it here at once (the server checks it and sets the real times, which replace these)
	m:SetAttribute("BoostUntil", now + B.Seconds)
	m:SetAttribute("BoostReady", now + B.Seconds + B.Cooldown)
	boostEvent:FireServer(m)
	Audio.Play("BoatBoost")
	meter:Whoosh()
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
	meter:SetVisible(false)
	topTick.Visible = canBoost
	if info then
		topTick.Position = UDim2.fromScale(1 / B.SpeedMult, 0.5)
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
	-- the ring: drains while boosting, fills back up while it recharges, glows when ready
	meter:SetVisible(gui.Enabled)
	meter:DockTouch("Boost") -- phones: the ring sits on the big thumb button
	if boosting then
		meter:Update(math.clamp((num(m:GetAttribute("BoostUntil")) - now) / B.Seconds, 0, 1), "active")
	else
		local left = math.clamp((readyAt - now) / B.Cooldown, 0, 1)
		meter:Update(1 - left, if left <= 0 then "ready" else "charge")
	end
end)

-- Deepwell SalvageSub HUD: Sonar Pulse (PC F, Controller R1, Mobile SONAR), Dive/Rise controls & Depth readout
local subGui = Instance.new("ScreenGui")
subGui.Name = "SubControlsHud"
subGui.ResetOnSpawn = false
subGui.Enabled = false
subGui.Parent = playerGui

local depthPill = Instance.new("TextLabel")
depthPill.Name = "DepthReadout"
depthPill.AnchorPoint = Vector2.new(1, 1)
depthPill.Position = UDim2.new(1, -24, 1, -174)
depthPill.Size = UDim2.fromOffset(126, 34)
depthPill.BackgroundColor3 = Color3.fromRGB(16, 44, 68)
depthPill.BackgroundTransparency = 0.18
depthPill.TextColor3 = Color3.fromRGB(120, 238, 255)
depthPill.TextScaled = true
depthPill.Text = "SURFACE"
depthPill.Parent = subGui
round(depthPill, UDim.new(0.5, 0))
UiTheme.Outline(depthPill, Color3.fromRGB(48, 175, 220), 2)
UiTheme.Text(depthPill, 18, 2)

local sonarBtn = Instance.new("TextButton")
sonarBtn.Name = "SubSonar"
sonarBtn.AnchorPoint = Vector2.new(1, 1)
sonarBtn.Position = UDim2.new(1, -24, 1, -110)
sonarBtn.Size = UDim2.fromOffset(126, 56)
sonarBtn.TextScaled = true
sonarBtn.Text = "SONAR [F]"
sonarBtn.Parent = subGui
UiTheme.Chunky(sonarBtn, "info")

local clawBtn = Instance.new("TextButton")
clawBtn.Name = "SubClaw"
clawBtn.AnchorPoint = Vector2.new(1, 1)
clawBtn.Position = UDim2.new(1, -24, 1, -214)
clawBtn.Size = UDim2.fromOffset(126, 44)
clawBtn.TextScaled = true
clawBtn.Text = "CLAW [R]"
clawBtn.Parent = subGui
UiTheme.Chunky(clawBtn, "go")

local exitBtn = Instance.new("TextButton")
exitBtn.Name = "SubExit"
exitBtn.AnchorPoint = Vector2.new(1, 1)
exitBtn.Position = UDim2.new(1, -24, 1, -264)
exitBtn.Size = UDim2.fromOffset(126, 38)
exitBtn.TextScaled = true
exitBtn.Text = "EXIT [X]"
exitBtn.Parent = subGui
UiTheme.Chunky(exitBtn, "warn")

local riseBtn = Instance.new("TextButton")
riseBtn.Name = "SubRise"
riseBtn.AnchorPoint = Vector2.new(1, 1)
riseBtn.Position = UDim2.new(1, -162, 1, -168)
riseBtn.Size = UDim2.fromOffset(92, 50)
riseBtn.TextScaled = true
riseBtn.Text = "⬆ RISE"
riseBtn.Visible = false
riseBtn.Parent = subGui
UiTheme.Chunky(riseBtn, "ok")

local diveBtn = Instance.new("TextButton")
diveBtn.Name = "SubDive"
diveBtn.AnchorPoint = Vector2.new(1, 1)
diveBtn.Position = UDim2.new(1, -162, 1, -110)
diveBtn.Size = UDim2.fromOffset(92, 50)
diveBtn.TextScaled = true
diveBtn.Text = "⬇ DIVE"
diveBtn.Visible = false
diveBtn.Parent = subGui
UiTheme.Chunky(diveBtn, "warn")

local function mySub(): (Model?, boolean)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Parent
	if not (seat and m and m:IsA("Model") and m:GetAttribute("Boat") == "SalvageSub") then
		return nil, false
	end
	return m, seat.Name == "DriverSeat"
end

local function fireSubSonar()
	local m = mySub()
	if not m then
		return
	end
	local now = workspace:GetServerTimeNow()
	local cd = (Config.SALVAGE_SUB and Config.SALVAGE_SUB.SonarCooldown) or 4.0
	if now - num(m:GetAttribute("SonarFiredAt")) < cd then
		return
	end
	subSonarEvent:FireServer(m)
end

local function fireSubClaw()
	local m = mySub()
	if m then
		subSonarEvent:FireServer(m, "Claw")
	end
end

local function fireSubExit()
	local m = mySub()
	if m then
		subSonarEvent:FireServer(m, "Exit")
	end
end

sonarBtn.Activated:Connect(fireSubSonar)
clawBtn.Activated:Connect(fireSubClaw)
exitBtn.Activated:Connect(fireSubExit)

local diveKeyHeld, riseKeyHeld, spaceRiseHeld = false, false, false
local touchDiveHeld, touchRiseHeld = false, false

diveBtn.MouseButton1Down:Connect(function()
	touchDiveHeld = true
end)
diveBtn.MouseButton1Up:Connect(function()
	touchDiveHeld = false
end)
diveBtn.MouseLeave:Connect(function()
	touchDiveHeld = false
end)
riseBtn.MouseButton1Down:Connect(function()
	touchRiseHeld = true
end)
riseBtn.MouseButton1Up:Connect(function()
	touchRiseHeld = false
end)
riseBtn.MouseLeave:Connect(function()
	touchRiseHeld = false
end)

local sonarBound = false
local diveBound = false
RunService.RenderStepped:Connect(function()
	local m, isDriver = mySub()
	local show = m ~= nil and player:GetAttribute("InCutscene") == nil
	subGui.Enabled = show
	if show ~= sonarBound then
		sonarBound = show
		if show then
			ContextActionService:BindActionAtPriority("SubSonarPulse", function(_, state: Enum.UserInputState)
				if state == Enum.UserInputState.Begin then
					fireSubSonar()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 110, Enum.KeyCode.F, Enum.KeyCode.ButtonR1)
			ContextActionService:BindActionAtPriority("SubClawGrab", function(_, state: Enum.UserInputState)
				if state == Enum.UserInputState.Begin then
					fireSubClaw()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 110, Enum.KeyCode.R, Enum.KeyCode.ButtonY)
			ContextActionService:BindActionAtPriority("SubExitAction", function(_, state: Enum.UserInputState)
				if state == Enum.UserInputState.Begin then
					fireSubExit()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 112, Enum.KeyCode.X, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
		else
			ContextActionService:UnbindAction("SubSonarPulse")
			ContextActionService:UnbindAction("SubClawGrab")
			ContextActionService:UnbindAction("SubExitAction")
		end
	end
	local wantDive = show and isDriver
	if wantDive ~= diveBound then
		diveBound = wantDive
		diveKeyHeld, riseKeyHeld, spaceRiseHeld = false, false, false
		touchDiveHeld, touchRiseHeld = false, false
		if wantDive then
			ContextActionService:BindActionAtPriority("SubDiveAction", function(_, state: Enum.UserInputState)
				if state == Enum.UserInputState.Begin then
					diveKeyHeld = true
				elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					diveKeyHeld = false
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 115, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonL2)
			ContextActionService:BindActionAtPriority("SubRiseAction", function(_, state: Enum.UserInputState)
				if state == Enum.UserInputState.Begin then
					riseKeyHeld = true
				elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					riseKeyHeld = false
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 115, Enum.KeyCode.ButtonR2)
			ContextActionService:BindActionAtPriority("SubSpaceRise", function(_, state: Enum.UserInputState)
				local curSub = mySub()
				local depth = if curSub then num(curSub:GetAttribute("SubDepth")) else 0
				if state == Enum.UserInputState.Begin then
					if depth < -1.0 then
						spaceRiseHeld = true
						return Enum.ContextActionResult.Sink
					end
					return Enum.ContextActionResult.Pass
				elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					if spaceRiseHeld then
						spaceRiseHeld = false
						return Enum.ContextActionResult.Sink
					end
					return Enum.ContextActionResult.Pass
				end
				return Enum.ContextActionResult.Pass
			end, false, Enum.ContextActionPriority.High.Value + 120, Enum.KeyCode.Space)
		else
			ContextActionService:UnbindAction("SubDiveAction")
			ContextActionService:UnbindAction("SubRiseAction")
			ContextActionService:UnbindAction("SubSpaceRise")
			HudBus.SetState("SubDive", nil)
		end
	end
	if wantDive then
		local axis = (if riseKeyHeld or spaceRiseHeld or touchRiseHeld then 1 else 0)
			- (if diveKeyHeld or touchDiveHeld then 1 else 0)
		HudBus.SetState("SubDive", axis)
	end
	local showTouchDive = wantDive and HudBus.IsTouch()
	riseBtn.Visible = showTouchDive
	diveBtn.Visible = showTouchDive
	if show then
		if HudBus.IsTouch() then
			-- Sit cleanly above MobileHud's Jump / Boost / Seat cluster on phones
			sonarBtn.Position = UDim2.new(1, -18, 1, -214)
			depthPill.Position = UDim2.new(1, -18, 1, -276)
			clawBtn.Position = UDim2.new(1, -18, 1, -316)
			exitBtn.Position = UDim2.new(1, -18, 1, -364)
			riseBtn.Position = UDim2.new(1, -154, 1, -270)
			diveBtn.Position = UDim2.new(1, -154, 1, -214)
		else
			sonarBtn.Position = UDim2.new(1, -24, 1, -110)
			depthPill.Position = UDim2.new(1, -24, 1, -174)
			clawBtn.Position = UDim2.new(1, -24, 1, -214)
			exitBtn.Position = UDim2.new(1, -24, 1, -264)
		end
	end
	if show and m then
		local depth = math.max(0, -num(m:GetAttribute("SubDepth")))
		depthPill.Text = if depth < 0.8 then "SURFACE" else string.format("DEPTH %.0fm", depth)
		local cd = (Config.SALVAGE_SUB and Config.SALVAGE_SUB.SonarCooldown) or 4.0
		local left = math.max(0, cd - (workspace:GetServerTimeNow() - num(m:GetAttribute("SonarFiredAt"))))
		sonarBtn.Text = if left > 0.05 then string.format("%.1fs", left) else (if HudBus.IsTouch() then "SONAR" elseif HudBus.IsGamepad() then "SONAR [R1]" else "SONAR [F]")
		clawBtn.Text = if HudBus.IsTouch() then "CLAW" elseif HudBus.IsGamepad() then "CLAW [Y]" else "CLAW [R]"
		exitBtn.Text = if HudBus.IsTouch() then "EXIT" elseif HudBus.IsGamepad() then "EXIT [B]" else "EXIT [X]"
	end
end)
