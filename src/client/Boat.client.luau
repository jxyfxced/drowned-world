--!strict
-- Boat hint (BoatService): while you sit in a crew boat, a small card at the bottom says how to drive and get out
-- (for the driver only the first Config.BOAT_BOOST.HintSeconds; then BoatHud.client's speed gauge has that spot).
-- While you're going fast at land or a wall (boat attribute SlowDown, set by the server) a big red "Slow down!"
-- shows. Remotes.BoatCrash (server: you crashed) throws your own character with the velocity it sends: the
-- character's physics belong to your client, so the fling happens here. Damage was already done on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudBus = require(script.Parent:WaitForChild("HudBus"))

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

local warnCard = Instance.new("TextLabel")
warnCard.Name = "SlowDown"
warnCard.AnchorPoint = Vector2.new(0.5, 0)
warnCard.Position = UDim2.fromScale(0.5, 0.22)
warnCard.Size = UDim2.fromOffset(280, 64)
warnCard.BackgroundColor3 = Color3.fromRGB(220, 40, 40)
warnCard.TextColor3 = Color3.new(1, 1, 1)
warnCard.Font = Enum.Font.FredokaOne
warnCard.TextScaled = true
warnCard.Text = "⚠️ Slow down!"
warnCard.Visible = false
warnCard.Parent = gui
local warnCorner = Instance.new("UICorner")
warnCorner.CornerRadius = UDim.new(0, 16)
warnCorner.Parent = warnCard
local warnStroke = Instance.new("UIStroke")
warnStroke.Thickness = 3
warnStroke.Color = Color3.new(1, 1, 1)
warnStroke.Parent = warnCard

local boatConn: RBXScriptConnection? = nil
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local driveTrack: AnimationTrack? = nil
local loaded: { [Animator]: AnimationTrack } = {}
local hintToken = 0
local driveAnim = Instance.new("Animation")
driveAnim.AnimationId = Config.BOAT_DRIVE_ANIM

local function watch(char: Model)
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
		local seat = hum.SeatPart
		local boat = seat and seat.Parent
		local inBoat = boat ~= nil and boat:GetAttribute("Boat") ~= nil
		gui.Enabled = inBoat
		if boatConn then
			boatConn:Disconnect()
			boatConn = nil
		end
		warnCard.Visible = false
		if inBoat and boat then
			local function show()
				warnCard.Visible = boat:GetAttribute("SlowDown") == true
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
			if HudBus.IsTouch() then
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
	if not (hum and root) or typeof(fling) ~= "Vector3" or fling.Magnitude > 200 then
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
