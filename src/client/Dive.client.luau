--!strict
-- Diving (brother A 2026-12-11: "dive mechanism to go under water? or should have a skuba suit?" -> "Both").
-- While you swim, hold Dive to swim straight down; let go and you float slowly back up (slow enough to grab the
-- sea-floor loot, SeaLootService). Jump still swims up fast. Config.DIVE.
--   PC: hold Ctrl (or C).  Controller: hold L2.
--   Phone: the round 🤿 button (MobileHud.client), only while swimming.
-- Your own character only: Roblox lets each player move their own body. The server owns air and drowning
-- (AirService) and says whether you wear Scuba Gear (player attribute Scuba): then you swim ScubaSwim faster.
-- HudBus state "Swimming" (true / nil) tells the phone buttons and the key hint when to show.
-- Better swimming (2026-12-11, Config.SWIM, with Swim.client): deeper than SWIM.HoverFrom you HOVER when you let go
-- (no sinking, no drifting up; only a gentle rise when air runs low). Up: Jump (Space / A / the jump button) or the
-- phone's ⬆ button (HudBus action "SwimUp"). HudBus state "SwimDeep" (true / nil): under water, past HoverFrom.
-- While Swim.client's burst kick runs (HudBus state "SwimKick") it drives the body and this push lets go.
-- Water feel (boss 2026-12-13 "actually looking like in water without swimming completely freely"): in the water this
-- push owns the whole body speed. You speed up and slow down smoothly (Accel / Drag, no instant stops), each stroke is
-- a push (StrokePulse), you are slower than on land (SpeedShare), under water you float gently back up (Buoyancy)
-- unless you hold Dive, and swimming forward follows the camera up and down. At the top you sit IN the water: the
-- body's middle SurfaceSink under the sea line, bobbing (BobHeight). Low air still lifts you (HoverRise).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local WaterFx = require(script.Parent:WaitForChild("WaterFx")) :: any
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
		return -- on land these keys do nothing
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
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitsEnabled = true
	lv.MaxForce = 30000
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

-- The body's speed in the water (kept between frames: that is the momentum).
local vel = Vector3.zero
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.IgnoreWater = true
floorParams.RespectCanCollide = true
local wasIn = false
local strokeT = 0
local topY = SURFACE -- the real top of the water where you swim (terrain cells sit a bit above the sea line)
local topAt = 0
local hasTop = false
local ownLift = false -- we set Humanoid.CameraOffset (nothing else uses it)

-- Held in the water = always the Swimming state (boss 2026-12-14 "I can't swim, I'm walking on water"): holding the body
-- at the water top made Roblox flip Swimming -> Running/Freefall/GettingUp every half second, so the walk animation
-- played and you looked like you walked on the water. While we hold you, the land states are off and we put Swimming
-- back; they come back the moment you are out (standing on a floor, climbing out, a seat, a cutscene, dead).
local LAND_STATES = {
	Enum.HumanoidStateType.Running,
	Enum.HumanoidStateType.RunningNoPhysics,
	Enum.HumanoidStateType.Landed,
	Enum.HumanoidStateType.GettingUp,
}
local lockedHum: Humanoid? = nil
local function lockSwim(hum: Humanoid?)
	if lockedHum == hum then
		return
	end
	if lockedHum and lockedHum.Parent then
		for _, st in LAND_STATES do
			lockedHum:SetStateEnabled(st, true)
		end
	end
	lockedHum = hum
	if hum then
		for _, st in LAND_STATES do
			hum:SetStateEnabled(st, false)
		end
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	local lv = push
	if not hum or not root or not lv or lv.Parent ~= root then
		setSwimming(false)
		HudBus.SetState("SwimDeep", nil)
		updateHint()
		wasIn = false
		lockSwim(nil)
		return
	end
	-- Air-tight SalvageSub cabin: pause swimming/diving & prevent oxygen-drain swim cues while seated inside
	if player:GetAttribute("InSubmarine") == true then
		lv.Enabled = false
		setSwimming(false)
		HudBus.SetState("SwimDeep", nil)
		updateHint()
		wasIn = false
		lockSwim(nil)
		return
	end
	local depth = SURFACE - root.Position.Y
	-- in the water by height against the real water top here (Roblox flips between Swimming and Freefall at the
	-- water line once we hold the body there, so its state alone can't say)
	local now = os.clock()
	if now >= topAt then
		topAt = now + 0.25
		local top = WaterFx.Top(root.Position)
		topY = top or SURFACE
		hasTop = top ~= nil
	end
	local inTop = hasTop and root.Position.Y < topY - 0.4 and hum.FloorMaterial == Enum.Material.Air
	-- feet on a floor in shallow water (a beach, a ramp, a sunken roof): you wade and walk, not swim
	local standing = false
	if depth < S.HoverFrom then
		floorParams.FilterDescendantsInstances = { character :: Model }
		standing = workspace:Raycast(root.Position, Vector3.new(0, -(hum.HipHeight + root.Size.Y / 2 + 0.4), 0), floorParams) ~= nil
	end
	local inWater = hum.Health > 0 and hum.SeatPart == nil and player:GetAttribute("Downed") == nil and not standing
		and (hum:GetState() == Enum.HumanoidStateType.Swimming or inTop or (depth > 1 and player:GetAttribute("Underwater") == true))
	setSwimming(inWater)
	HudBus.SetState("SwimDeep", if inWater and depth > S.HoverFrom then true else nil)
	updateHint()
	if inWater and not wasIn then
		local v0 = root.AssemblyLinearVelocity -- a jump in carries you under a bit before you float up
		vel = Vector3.new(v0.X, math.max(v0.Y, -S.EntrySink), v0.Z) -- (not too deep: a few studs)
	end
	wasIn = inWater
	-- at the top the body sits low in the water: lift the camera's focus so it stays over the waves (a camera half in
	-- the water line looked like the map glitching, boss phone test 2026-12-13)
	local lift = if inWater and depth <= S.HoverFrom and not diving() then S.SurfaceCamLift else 0
	if hum.CameraOffset.Y ~= lift and (lift > 0 or ownLift) then
		local y = hum.CameraOffset.Y + (lift - hum.CameraOffset.Y) * math.min(1, dt * 4)
		if math.abs(y - lift) < 0.02 then
			y = lift
		end
		hum.CameraOffset = Vector3.new(0, y, 0)
		ownLift = y > 0
	end
	if not inWater or HudBus.GetState("SwimKick") == true or HudBus.GetState("ClimbOut") == true
		or player:GetAttribute("InCutscene") ~= nil then
		lv.Enabled = false -- out of the water, climbing out, or the burst kick (Swim.client) is moving you
		vel = root.AssemblyLinearVelocity -- the kick's speed carries on as a glide afterwards
		lockSwim(if inWater and HudBus.GetState("SwimKick") == true then hum else nil)
		return
	end
	lockSwim(hum)
	local st = hum:GetState()
	if st ~= Enum.HumanoidStateType.Swimming and st ~= Enum.HumanoidStateType.Jumping and st ~= Enum.HumanoidStateType.Climbing
		and st ~= Enum.HumanoidStateType.Physics and (not hasTop or root.Position.Y < topY) then
		hum:ChangeState(Enum.HumanoidStateType.Swimming)
	end
	local deep = depth > S.HoverFrom
	local scuba = player:GetAttribute("Scuba") == true
	local speed = hum.WalkSpeed * S.SpeedShare * (if scuba and deep then D.ScubaSwim else 1)
	local move = hum.MoveDirection
	local moving = move.Magnitude > 0.1
	-- strokes in pushes: speed swings round the average in time with the stroke
	if moving then
		strokeT += dt / S.StrokeSeconds
	else
		strokeT = 0
	end
	local pulse = 1 + S.StrokePulse * math.sin(strokeT * math.pi * 2)
	local want = move * speed * pulse
	-- under water, swimming forward follows the camera up and down (past a small tilt)
	local cam = workspace.CurrentCamera
	if deep and moving and cam then
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 and move.Unit:Dot(flat.Unit) > 0.5 then
			local ly = look.Y
			local over = math.max(0, math.abs(ly) - S.PitchDeadzone) / (1 - S.PitchDeadzone)
			local tilt = math.sign(ly) * over
			want = want * math.sqrt(1 - tilt * tilt) + Vector3.new(0, tilt * speed * pulse, 0)
		end
	end
	-- up and down
	local max = (player:GetAttribute("AirMax") :: number?) or 1
	local air = (player:GetAttribute("Air") :: number?) or max
	local lowAir = air / math.max(max, 1) < D.LowAir
	local vy: number
	if diving() then
		vy = -D.Speed * (if scuba then D.ScubaSwim else 1)
	elseif deep and (hum.Jump or upHeld) then
		vy = S.UpSpeed
	elseif deep then
		vy = want.Y + (if lowAir then S.HoverRise else S.Buoyancy) -- float gently back up
	else
		-- at the top: sit in the water, head and shoulders out, bobbing with the waves
		local t = os.clock()
		local targetY = topY - S.SurfaceSink + math.sin(t * S.BobSpeed * math.pi * 2) * S.BobHeight
		vy = math.clamp((targetY - root.Position.Y) * S.SurfaceSpring, -10, 10)
	end
	-- never push down into the sea floor (or a sunken roof): pressing a body into the sand can slip it through
	-- (boss phone test 2026-12-13 "keep falling"); PlayerSafetyService catches anyone who still gets under
	if vy < 0 or want.Y < 0 then
		floorParams.FilterDescendantsInstances = { character :: Model }
		if workspace:Raycast(root.Position, Vector3.new(0, -(hum.HipHeight + root.Size.Y / 2 + Config.PLAYER_SAFETY.FloorGap), 0), floorParams) then
			vy = math.max(vy, 0)
			if vel.Y < 0 then
				vel = Vector3.new(vel.X, 0, vel.Z)
			end
		end
	end
	want = Vector3.new(want.X, vy, want.Z)
	-- momentum: glide toward the wanted speed (Accel when pushing, Drag when letting go)
	local rate = if moving or diving() or upHeld then S.Accel else S.Drag
	local k = 1 - math.exp(-rate * dt)
	local ky = if deep then k else 1 - math.exp(-S.SurfaceSpring * dt)
	vel = Vector3.new(vel.X + (want.X - vel.X) * k, vel.Y + (want.Y - vel.Y) * ky, vel.Z + (want.Z - vel.Z) * k)
	lv.VectorVelocity = vel
	lv.Enabled = true
end)
