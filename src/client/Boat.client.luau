--!strict
-- Boat hint (BoatService): while you sit in a crew boat, a small card at the bottom says how to drive and get out
-- (for the driver only the first Config.BOAT_BOOST.HintSeconds; then BoatHud.client's speed gauge has that spot).
-- While you're going fast at land or a wall (boat attribute SlowDown, set by the server) a red crash cue flashes at
-- the top edge (the danger is ahead) with two tiny words (EdgeWarn; no banners mid-screen). Remotes.BoatCrash (server: you crashed) throws your own character with the velocity it sends: the
-- character's physics belong to your client, so the fling happens here. Damage was already done on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "BoatHint"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local card = Instance.new("TextLabel")
card.AnchorPoint = Vector2.new(0.5, 1)
card.Position = UDim2.new(0.5, 0, 1, -110)
card.Size = UDim2.fromOffset(300, 38)
card.BackgroundColor3 = Color3.fromRGB(20, 40, 70)
card.BackgroundTransparency = 0.25
card.TextColor3 = Color3.new(1, 1, 1)
card.Font = Enum.Font.FredokaOne
card.TextScaled = true
card.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = card
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 10)
pad.PaddingRight = UDim.new(0, 10)
pad.PaddingTop = UDim.new(0, 4)
pad.PaddingBottom = UDim.new(0, 4)
pad.Parent = card

local function slowCue(on: boolean)
	if on then
		EdgeWarn.Show("BoatSlow", { icon = "💥", color = Color3.fromRGB(255, 60, 50), word = "Slow down" })
	else
		EdgeWarn.Hide("BoatSlow")
	end
end

local boatConn: RBXScriptConnection? = nil
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local seatEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BoatSeat") :: RemoteEvent
local SWAP = Config.BOAT_SEAT_SWAP

-- Seat swap (Config.BOAT_SEAT_SWAP, brother A "seat switching while driving"): a seat-with-arrows button left of the
-- card / speed gauge (PC, controller; its key under it), the 🪑↔️ button above jump on phones (MobileHud, HudBus
-- action "BoatSeat"). It asks the server for the next free seat by number; BoatService checks and moves you.
local swapButton = Instance.new("TextButton")
swapButton.Name = "SeatSwap"
swapButton.AnchorPoint = Vector2.new(0.5, 1)
local SWAP_POS = UDim2.new(0.5, -196, 1, -102) -- left of the 300-wide card and the speed gauge, same height
swapButton.Position = SWAP_POS
swapButton.Size = UDim2.fromOffset(54, 54)
swapButton.Text = "🪑↔️"
swapButton.TextSize = 22
swapButton.Font = Enum.Font.FredokaOne
swapButton.AutoButtonColor = true
swapButton.Parent = gui
UiTheme.Gloss(swapButton, UiTheme.KINDS.info[1], UiTheme.KINDS.info[2])
UiTheme.Outline(swapButton, UiTheme.KINDS.info[3], 3)
local swapCorner = Instance.new("UICorner")
swapCorner.CornerRadius = UDim.new(0.5, 0)
swapCorner.Parent = swapButton
local swapPop = Instance.new("UIScale")
swapPop.Parent = swapButton
local swapKey = Instance.new("TextLabel") -- the key, like the boost button's chip
swapKey.Name = "Key"
swapKey.AnchorPoint = Vector2.new(0.5, 0)
swapKey.Position = UDim2.new(0.5, 0, 1, -8)
swapKey.Size = UDim2.fromOffset(30, 18)
swapKey.BackgroundColor3 = Color3.new(1, 1, 1)
swapKey.TextColor3 = UiTheme.INK
swapKey.Font = Enum.Font.FredokaOne
swapKey.TextScaled = true
swapKey.ZIndex = 3
swapKey.Parent = swapButton
local keyCorner = Instance.new("UICorner")
keyCorner.CornerRadius = UDim.new(0, 6)
keyCorner.Parent = swapKey
local keyStroke = Instance.new("UIStroke")
keyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
keyStroke.Color = UiTheme.INK
keyStroke.Thickness = 2
keyStroke.Parent = swapKey

local function swapLook()
	-- phones press MobileHud's button instead; the key follows the device in use
	swapButton.Visible = not HudBus.IsTouch()
	if HudBus.IsGamepad() then
		local label = PadMap.Label(SWAP.Pad)
		swapKey.Text = if label.Text ~= "" then label.Text else "←"
		swapKey.TextColor3 = label.Color or UiTheme.INK
	else
		swapKey.Text = UserInputService:GetStringForKeyCode(SWAP.Key)
		swapKey.TextColor3 = UiTheme.INK
	end
end

-- The seats of a boat in the server's order: 1 = the wheel, then Seat1, Seat2, ... (BoatService.seatList).
local function seatList(m: Instance): { BasePart }
	local list: { BasePart } = {}
	local driver = m:FindFirstChild("DriverSeat")
	if driver and driver:IsA("VehicleSeat") then
		table.insert(list, driver)
	end
	local i = 1
	while true do
		local s = m:FindFirstChild(`Seat{i}`)
		if not (s and s:IsA("Seat")) then
			break
		end
		table.insert(list, s)
		i += 1
	end
	return list
end

local function occupied(s: BasePart): boolean
	return (s :: any).Occupant ~= nil
end

local swapAt = 0
local function trySwap()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local seat = hum.SeatPart
	local boat = seat and seat.Parent
	if not seat or not boat or boat:GetAttribute("Boat") == nil then
		return
	end
	if os.clock() - swapAt < SWAP.Cooldown then
		return
	end
	-- the next free seat after mine, round the boat
	local list = seatList(boat)
	local mine = table.find(list, seat) or 0
	for step = 1, #list - 1 do
		local i = (mine + step - 1) % #list + 1
		if not occupied(list[i]) then
			swapAt = os.clock()
			seatEvent:FireServer(i)
			swapPop.Scale = 1.25
			TweenService:Create(swapPop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			return
		end
	end
	-- every seat taken: a little shake says "no"
	local base = SWAP_POS -- not the live Position: a 2nd press mid-shake would keep the offset
	local t = TweenService:Create(swapButton, TweenInfo.new(0.05, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Position = base + UDim2.fromOffset(4, 0) })
	t:Play()
	t.Completed:Once(function()
		swapButton.Position = base
	end)
end

swapButton.Activated:Connect(trySwap)
HudBus.RegisterAction("BoatSeat", function(down: boolean)
	if down then
		trySwap()
	end
end)

local swapBound = false
local function bindSwap(on: boolean)
	if on == swapBound then
		return
	end
	swapBound = on
	HudBus.SetState("BoatSeats", on) -- MobileHud shows its 🪑↔️ button
	if on then
		ContextActionService:BindActionAtPriority("BoatSeatSwap", function(_, state: Enum.UserInputState)
			if state == Enum.UserInputState.Begin then
				trySwap()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 100, SWAP.Key, SWAP.Pad)
	else
		ContextActionService:UnbindAction("BoatSeatSwap")
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(swapLook)

-- While you sit in a boat its own Drive / Ride prompts stay off on your screen: an empty seat's prompt sat right next
-- to you, over your character (brother A: "Ride button must not cover the player"); the swap button does that job.
local quietBoat: Instance? = nil
local quietConns: { RBXScriptConnection } = {}
local function boatPrompts(m: Instance): { ProximityPrompt }
	local list: { ProximityPrompt } = {}
	for _, s in m:GetChildren() do
		for _, name in { "DrivePrompt", "RidePrompt" } do
			local p = s:FindFirstChild(name)
			if p and p:IsA("ProximityPrompt") then
				table.insert(list, p)
			end
		end
	end
	return list
end
local function quiet(m: Instance?)
	if m == quietBoat then
		return
	end
	for _, c in quietConns do
		c:Disconnect()
	end
	table.clear(quietConns)
	local old = quietBoat
	if old and old.Parent then
		for _, p in boatPrompts(old) do
			local s = p.Parent
			p.Enabled = s ~= nil and s:IsA("BasePart") and not occupied(s) -- back to what the server says
		end
	end
	quietBoat = m
	if m then
		for _, p in boatPrompts(m) do
			p.Enabled = false
			table.insert(quietConns, p:GetPropertyChangedSignal("Enabled"):Connect(function()
				if p.Enabled then
					p.Enabled = false -- the server opened it (someone got out): still off for me while I sit here
				end
			end))
		end
	end
end
local driveTrack: AnimationTrack? = nil
local loaded: { [Animator]: AnimationTrack } = {}
local hintToken = 0
local driveAnim = Instance.new("Animation")
driveAnim.AnimationId = Config.BOAT_DRIVE_ANIM

local function watch(char: Model)
	slowCue(false) -- a new body: not in a boat any more
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	quiet(nil) -- a new body: nothing left switched off from the last one
	bindSwap(false)
	gui.Enabled = false
	hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
		local seat = hum.SeatPart
		local boat = seat and seat.Parent
		local inBoat = boat ~= nil and boat:GetAttribute("Boat") ~= nil
		gui.Enabled = inBoat
		quiet(if inBoat then boat else nil)
		bindSwap(inBoat)
		if inBoat then
			swapLook()
		end
		if boatConn then
			boatConn:Disconnect()
			boatConn = nil
		end
		slowCue(false)
		if inBoat and boat then
			local function show()
				slowCue(boat:GetAttribute("SlowDown") == true)
			end
			boatConn = boat:GetAttributeChangedSignal("SlowDown"):Connect(show)
			show()
		end
		if driveTrack then
			driveTrack:Stop(0.25)
			driveTrack = nil
		end
		if inBoat and seat then
			local driver = seat.Name == "DriverSeat"
			-- at the wheel: hands on the handlebars (the track plays from our own character, so everyone sees it)
			local animator = hum:FindFirstChildOfClass("Animator")
			if driver and animator then
				local track = loaded[animator]
				if not track then -- load once per character, reuse each time you take the wheel
					local ok, t = pcall(function()
						return animator:LoadAnimation(driveAnim)
					end)
					if ok and t then
						t.Priority = Enum.AnimationPriority.Action
						t.Looped = true
						loaded[animator] = t
						animator.Destroying:Connect(function()
							loaded[animator] = nil
						end)
						track = t
					end
				end
				if track then
					track:Play(0.3)
					driveTrack = track
				end
			end
			local isTank = boat ~= nil and boat:GetAttribute("Boat") == "MilitaryTank"
			local isGunner = isTank and seat:GetAttribute("Role") == "Gunner"
			if isTank then
				if HudBus.IsTouch() then
					card.Text = if driver then "🪖 Stick drive · Tap FIRE · ⬆ Out"
						elseif isGunner then "🎯 Look to aim · Tap FIRE · ⬆ Out"
						else "🪖 Tank Passenger · ⬆ Jump out"
				else
					card.Text = if driver then "🪖 W S drive · A D turn · F fire · Z seat"
						elseif isGunner then "🎯 Look to aim turret · F / R2 fire · Z seat"
						else "🪖 Tank Passenger · Z switch seat · Space out"
				end
			elseif HudBus.IsTouch() then
				card.Text = if driver then "🕹️ Stick to drive · ⬆ Jump out" else "🚤 Riding! ⬆ Jump out"
			else
				card.Text = if driver then "🚤 W S go · A D turn · Space out" else "🚤 Riding! Space to get out"
			end
			-- the driver's card shows for a few seconds, then the speed gauge (BoatHud.client) takes its spot
			card.Visible = true
			hintToken += 1
			local token = hintToken
			if driver then
				task.delay(Config.BOAT_BOOST.HintSeconds, function()
					if token == hintToken and hum.SeatPart == seat then
						card.Visible = false
					end
				end)
			end
		end
	end)
end
if player.Character then
	task.spawn(watch, player.Character)
end
player.CharacterAdded:Connect(watch)

-- You crashed: tumble off the boat (no walking for a moment), then stand up again.
local crash = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BoatCrash") :: RemoteEvent
crash.OnClientEvent:Connect(function(fling: Vector3)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not Config.PLAYER_KNOCKBACK or not (hum and root) or typeof(fling) ~= "Vector3" or fling.Magnitude > 200 then
		return
	end
	hum.Sit = false
	hum.PlatformStand = true
	root.AssemblyLinearVelocity = fling
	root.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
	task.delay(1.1, function()
		if hum.Parent then
			hum.PlatformStand = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end)

-- Stowed while driving (boss 2026-12-14): whoever sits at a boat's controls has both hands on them, so what they hold
-- (net, weapon, tool, medkit) is hidden on this screen until they get up. Everyone's screen does this for every driver.
local HELD = { "HeldTool", "HeldWeapon", "MedkitInHand" }
local stowed: { [Instance]: boolean } = {}
local function setHeld(x: Instance, hide: boolean)
	local all = x:GetDescendants()
	table.insert(all, x)
	for _, d in all do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end
task.spawn(function()
	while true do
		task.wait(0.25)
		local now: { [Instance]: boolean } = {}
		for _, plr in Players:GetPlayers() do
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local seat = hum and hum.SeatPart
			local boat = seat and seat.Parent
			if char and seat and boat and seat.Name == "DriverSeat" and boat:GetAttribute("Boat") ~= nil then
				for _, n in HELD do
					local x = char:FindFirstChild(n)
					if x then
						now[x] = true
						setHeld(x, true)
					end
				end
			end
		end
		for x in stowed do
			if not now[x] and x.Parent then
				setHeld(x, false)
			end
		end
		stowed = now
	end
end)
