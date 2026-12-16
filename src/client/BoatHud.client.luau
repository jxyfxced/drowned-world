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
local tankFireEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TankFire") :: RemoteEvent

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

-- Amphibious MilitaryTank Cannon FIRE button (PC F, Controller R2, Mobile tap) for Gunner (Seat1) or solo Driver
local tankGui = Instance.new("ScreenGui")
tankGui.Name = "TankCannonHud"
tankGui.ResetOnSpawn = false
tankGui.Enabled = false
tankGui.Parent = playerGui

local fireBtn = Instance.new("TextButton")
fireBtn.Name = "FireCannon"
fireBtn.AnchorPoint = Vector2.new(1, 1)
fireBtn.Position = UDim2.new(1, -24, 1, -110)
fireBtn.Size = UDim2.fromOffset(118, 56)
fireBtn.TextScaled = true
fireBtn.Text = "FIRE [F]"
fireBtn.Parent = tankGui
UiTheme.Chunky(fireBtn, "close")

local function myTankForCannon(): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Parent
	if not (seat and m and m:IsA("Model") and m:GetAttribute("Boat") == "MilitaryTank") then
		return nil
	end
	local gunner = m:FindFirstChild("Seat1")
	local gunnerBusy = gunner ~= nil and gunner:IsA("Seat") and gunner.Occupant ~= nil
	if seat == gunner or (seat.Name == "DriverSeat" and not gunnerBusy) then
		return m
	end
	return nil
end

local function fireTankCannon()
	local m = myTankForCannon()
	local cam = workspace.CurrentCamera
	if not m or not cam then
		return
	end
	local now = workspace:GetServerTimeNow()
	local cd = (Config.MILITARY_TANK and Config.MILITARY_TANK.FireCooldown) or 1.8
	if now - num(m:GetAttribute("CannonFiredAt")) < cd then
		return
	end
	tankFireEvent:FireServer(m, cam.CFrame.LookVector)
end

fireBtn.Activated:Connect(fireTankCannon)
local cannonBound = false
RunService.RenderStepped:Connect(function()
	local m = myTankForCannon()
	local show = m ~= nil and player:GetAttribute("InCutscene") == nil
	tankGui.Enabled = show
	if show ~= cannonBound then
		cannonBound = show
		if show then
			ContextActionService:BindActionAtPriority("TankCannonFire", function(_, state: Enum.UserInputState)
				if state == Enum.UserInputState.Begin then
					fireTankCannon()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 110, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
		else
			ContextActionService:UnbindAction("TankCannonFire")
		end
	end
	if show and m then
		local cd = (Config.MILITARY_TANK and Config.MILITARY_TANK.FireCooldown) or 1.8
		local left = math.max(0, cd - (workspace:GetServerTimeNow() - num(m:GetAttribute("CannonFiredAt"))))
		fireBtn.Text = if left > 0.05 then string.format("%.1fs", left) else (if HudBus.IsTouch() then "FIRE" elseif HudBus.IsGamepad() then "FIRE [R2]" else "FIRE [F]")
	end
end)
