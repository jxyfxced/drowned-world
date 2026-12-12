--!strict
-- Diving (brother A 2026-12-11: "dive mechanism to go under water? or should have a skuba suit?" -> "Both").
-- While you swim, hold Dive to swim straight down; let go and you float slowly back up (slow enough to grab the
-- sea-floor loot, SeaLootService). Jump still swims up fast. Config.DIVE.
--   PC: hold Ctrl (or C; C is Dance only on land, Emotes.client).  Controller: hold L2 (Dance only on land).
--   Phone: the round 🤿 button (MobileHud.client), only while swimming.
-- Your own character only: Roblox lets each player move their own body. The server owns air and drowning
-- (AirService) and says whether you wear Scuba Gear (player attribute Scuba): then you swim ScubaSwim faster.
-- HudBus state "Swimming" (true / nil) tells the phone buttons and the key hint when to show.
-- Better swimming (2026-12-11, Config.SWIM, with Swim.client): deeper than SWIM.HoverFrom you HOVER when you let go
-- (no sinking, no drifting up; only a gentle rise when air runs low). Up: Jump (Space / A / the jump button) or the
-- phone's ⬆ button (HudBus action "SwimUp"). HudBus state "SwimDeep" (true / nil): under water, past HoverFrom.
-- While Swim.client's burst kick runs (HudBus state "SwimKick") it drives the body and this push lets go.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))

local D = Config.DIVE
local S = Config.SWIM
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local player = Players.LocalPlayer

-- Held by any of: keys, the pad trigger, the phone button.
local holds: { [any]: boolean } = {}
local function diving(): boolean
	return next(holds) ~= nil
end

local KEYS: { [Enum.KeyCode]: boolean } = {}
for _, k in D.Keys :: { Enum.KeyCode } do
	KEYS[k] = true
end

local swimming = false
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or not swimming then
		return -- on land these keys keep their own jobs (Dance)
	end
	if KEYS[input.KeyCode] or input.KeyCode == D.Pad then
		holds[input.KeyCode] = true
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	holds[input.KeyCode] = nil
end)
HudBus.RegisterAction("Dive", function(down: boolean)
	if down then
		holds.Phone = true
	else
		holds.Phone = nil
	end
end)
-- The phone's ⬆ / ⬇ under water (MobileHud).
local upHeld = false
HudBus.RegisterAction("SwimUp", function(down: boolean)
	upHeld = down
end)
HudBus.RegisterAction("SwimDown", function(down: boolean)
	if down then
		holds.PhoneDown = true
	else
		holds.PhoneDown = nil
	end
end)

-- One line-only velocity on the root: pushes straight down (or slowly up), leaves sideways swimming alone.
local push: LinearVelocity? = nil
local function setupPush(root: BasePart)
	local a = Instance.new("Attachment")
	a.Name = "DiveAttachment"
	a.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "DivePush"
	lv.Attachment0 = a
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = Vector3.new(0, 1, 0)
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitsEnabled = true
	lv.MaxForce = 20000
	lv.Enabled = false
	lv.Parent = root
	push = lv
end

local function setSwimming(on: boolean)
	if on == swimming then
		return
	end
	swimming = on
	if not on then
		table.clear(holds)
		upHeld = false
	end
	HudBus.SetState("Swimming", if on then true else nil)
end

-- Key hint (PC / controller) while you swim at the surface: [Ctrl] 🤿 at the bottom middle. Gone once you are under
-- (the bubble ring, AirHud.client, shows there instead) and on phones (the 🤿 button is the hint).
local gui = Instance.new("ScreenGui")
gui.Name = "DiveHint"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")
local hint = Instance.new("Frame")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -122)
hint.Size = UDim2.fromOffset(96, 44)
hint.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
hint.BackgroundTransparency = 0.25
hint.Visible = false
hint.Parent = gui
local hc = Instance.new("UICorner")
hc.CornerRadius = UDim.new(1, 0)
hc.Parent = hint
local chip = KeyHint.Chip(hint, (D.Keys :: { Enum.KeyCode })[1], D.Pad, 34, 15)
chip.Frame.AnchorPoint = Vector2.new(0, 0.5)
chip.Frame.Position = UDim2.new(0, 8, 0.5, 0)
local icon = Instance.new("TextLabel")
icon.BackgroundTransparency = 1
icon.AnchorPoint = Vector2.new(1, 0.5)
icon.Position = UDim2.new(1, -8, 0.5, 0)
icon.Size = UDim2.fromOffset(40, 40)
icon.Font = Enum.Font.FredokaOne
icon.TextSize = 28
icon.Text = "🤿⬇"
icon.TextScaled = true
icon.Parent = hint

local function updateHint()
	hint.Visible = swimming and player:GetAttribute("Underwater") ~= true and not diving()
		and KeyHint.Mode() ~= "Touch" and player:GetAttribute("InCutscene") == nil
end

local function onCharacter(character: Model)
	push = nil
	setSwimming(false)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not root or not hum then
		return
	end
	setupPush(root)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

RunService.Heartbeat:Connect(function()
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	local lv = push
	if not hum or not root or not lv or lv.Parent ~= root then
		setSwimming(false)
		HudBus.SetState("SwimDeep", nil)
		updateHint()
		return
	end
	local depth = SURFACE - root.Position.Y
	local inWater = hum.Health > 0 and hum.SeatPart == nil and player:GetAttribute("Downed") == nil
		and (hum:GetState() == Enum.HumanoidStateType.Swimming or (depth > 1 and player:GetAttribute("Underwater") == true))
	setSwimming(inWater)
	HudBus.SetState("SwimDeep", if inWater and depth > S.HoverFrom then true else nil)
	updateHint()
	if not inWater or HudBus.GetState("SwimKick") == true then
		lv.Enabled = false -- out of the water, or the burst kick (Swim.client) is moving you
		return
	end
	local deep = depth > S.HoverFrom
	if diving() then
		lv.LineVelocity = -D.Speed * (if player:GetAttribute("Scuba") == true then D.ScubaSwim else 1)
		lv.Enabled = true
	elseif deep and (hum.Jump or upHeld) then
		lv.LineVelocity = S.UpSpeed
		lv.Enabled = true
	elseif deep then
		-- hover: stay at this depth; with little air left drift gently up so a kid never sinks out of breath
		local max = (player:GetAttribute("AirMax") :: number?) or 1
		local air = (player:GetAttribute("Air") :: number?) or max
		lv.LineVelocity = if air / math.max(max, 1) < D.LowAir then S.HoverRise else 0
		lv.Enabled = true
	else
		lv.Enabled = false -- at the surface: Roblox's own swimming
	end
	-- Scuba Gear: a bit faster sideways under water (the server decides who has it).
	if depth > D.FloatFrom and player:GetAttribute("Scuba") == true and hum.MoveDirection.Magnitude > 0.1 then
		local v = root.AssemblyLinearVelocity
		local want = hum.MoveDirection * hum.WalkSpeed * D.ScubaSwim
		root.AssemblyLinearVelocity = Vector3.new(want.X, v.Y, want.Z)
	end
end)
