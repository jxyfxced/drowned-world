--!strict
-- Fight feel on your screen (A-AI 2026-12-11; brother A: "I don't want static fighting. It feels boring.").
-- Config.COMBAT_FEEL; the server half is CombatFeelService (it owns the dodge i-frames, the combo and the damage).
--   Dodge roll: R (PC), R3 (controller, PadMap), the round 💨 button beside Hit on phones (MobileHud) -> HudBus
--     action "Dodge". You roll the way you walk (backward when standing still), with a whoosh and a dust puff; the
--     server makes you safe from hits for a moment. HudBus state "DodgeReadyAt" = os.clock() it can roll again.
--   A landed hit (CombatFeelService.Landed): the swing pose freezes for a blink (hit-stop), the camera punches toward
--     it, a spark + flash pops there; the weapon's combo finisher (Config.COMBOS) does all of it bigger.
--   Getting hit: a red edge flash, a short camera jolt and a small shove backward.
-- Camera moves skip when the player's "Reduce motion" setting is on (GuiService.ReducedMotionEnabled).
-- Cheap: one pooled emitter attachment, a few pooled flash balls, one render-step bind that does nothing when idle.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local F = Config.COMBAT_FEEL
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CombatFeel") :: RemoteEvent

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function calm(): boolean
	local ok, on = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and on == true
end

-- Effects pool ----------------------------------------------------------------------------------------------------

local fxAt = Instance.new("Attachment")
fxAt.Name = "CombatFeelFx"
fxAt.Parent = workspace.Terrain

local spark = Instance.new("ParticleEmitter")
spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
spark.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 140, 40))
spark.LightEmission = 1
spark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
spark.Lifetime = NumberRange.new(0.15, 0.3)
spark.Speed = NumberRange.new(14, 26)
spark.SpreadAngle = Vector2.new(180, 180)
spark.Drag = 6
spark.Rate = 0
spark.Enabled = false
spark.Parent = fxAt

local dust = Instance.new("ParticleEmitter")
dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
dust.Color = ColorSequence.new(Color3.fromRGB(235, 220, 190))
dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) })
dust.Lifetime = NumberRange.new(0.35, 0.55)
dust.Speed = NumberRange.new(4, 8)
dust.SpreadAngle = Vector2.new(80, 10)
dust.EmissionDirection = Enum.NormalId.Top
dust.Acceleration = Vector3.new(0, 2, 0)
dust.Drag = 4
dust.Rate = 0
dust.Enabled = false
dust.Parent = fxAt

local function emit(e: ParticleEmitter, at: Vector3, n: number)
	fxAt.WorldPosition = at
	e:Emit(if lite() then math.max(1, math.floor(n / 2)) else n)
end

-- A bright ball that swells and fades where the hit landed (3 reused, so fast combos never pile up parts).
local flashes: { Part } = {}
local nextFlash = 1
for i = 1, 3 do
	local p = Instance.new("Part")
	p.Name = "HitFlash"
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one
	flashes[i] = p
end
local flashFolder = Instance.new("Folder")
flashFolder.Name = "CombatFeelFlashes"
flashFolder.Parent = workspace
for _, p in flashes do
	p.Parent = flashFolder
end

local function flash(at: Vector3, big: boolean)
	local p = flashes[nextFlash]
	nextFlash = nextFlash % #flashes + 1
	p.Color = if big then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(255, 250, 220)
	p.CFrame = CFrame.new(at)
	p.Size = Vector3.one * (if big then 1.2 else 0.6)
	p.Transparency = 0.1
	local size = if big then 5 else 2.4
	TweenService:Create(p, TweenInfo.new(if big then 0.22 else 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * size,
		Transparency = 1,
	}):Play()
end

-- Camera punch ----------------------------------------------------------------------------------------------------
-- A small push of the camera along `dir` that springs back fast (on top of ActionAnims.Kick's shake).
local punchDir = Vector3.zero
local punch = 0
RunService:BindToRenderStep("CombatFeelPunch", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if punch <= 0.001 then
		return
	end
	if player:GetAttribute("InCutscene") == nil then
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame + punchDir * punch
	end
	punch = math.max(0, punch - dt * 6)
end)

local function cameraHit(toward: Vector3?, amount: number, shake: number)
	if calm() or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	local cam = workspace.CurrentCamera
	if toward and cam then
		local d = toward - cam.CFrame.Position
		if d.Magnitude > 0.1 then
			punchDir = d.Unit
			punch = math.max(punch, amount)
		end
	end
	ActionAnims.Kick(shake)
end

-- A short push of your own body (you own your character, so it moves at once). One at a time.
local pushAttach: Attachment? = nil
local function shove(root: BasePart, vel: Vector3, seconds: number)
	if pushAttach then
		pushAttach:Destroy()
	end
	local att = Instance.new("Attachment")
	att.Name = "FeelPush"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(vel.X, vel.Z)
	lv.MaxForce = root.AssemblyMass * 1500
	lv.Parent = att
	pushAttach = att
	task.delay(seconds, function()
		att:Destroy()
		if pushAttach == att then
			pushAttach = nil
		end
	end)
end

-- Hit-stop: your swing pose freezes for a blink when it lands.
local function hitStop(seconds: number)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local frozen: { [AnimationTrack]: number } = {}
	for _, t in animator:GetPlayingAnimationTracks() do
		local pr = t.Priority
		if (pr == Enum.AnimationPriority.Action or pr == Enum.AnimationPriority.Action2) and t.Speed > 0 then
			frozen[t] = t.Speed
			t:AdjustSpeed(0)
		end
	end
	if next(frozen) then
		task.delay(seconds, function()
			for t, speed in frozen do
				if t.IsPlaying then
					t:AdjustSpeed(speed)
				end
			end
		end)
	end
end

-- A landed hit ----------------------------------------------------------------------------------------------------

remote.OnClientEvent:Connect(function(kind: any, at: any, _step: any, fin: any)
	if kind ~= "Hit" or typeof(at) ~= "Vector3" then
		return
	end
	local big = fin == true -- the weapon's combo finisher (Config.COMBOS)
	hitStop(if big then F.FinisherHitStop else F.HitStop)
	emit(spark, at, if big then 22 else 10)
	flash(at, big)
	cameraHit(at, if big then 0.5 else 0.25, if big then F.FinisherPunch else F.Punch)
end)

-- Dodge roll ------------------------------------------------------------------------------------------------------

local readyAt = 0
local function dodge()
	local now = os.clock()
	if now < readyAt or player:GetAttribute("InCutscene") ~= nil or player:GetAttribute("Downed") ~= nil
		or HudBus.GetState("Building") == true then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") or hum.Health <= 0 or hum.SeatPart ~= nil or hum.Sit then
		return
	end
	if hum:GetState() == Enum.HumanoidStateType.Swimming then
		return -- no rolling in the water
	end
	readyAt = now + F.DodgeCooldown
	HudBus.SetState("DodgeReadyAt", readyAt)
	remote:FireServer("Dodge")
	local move = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
	local back = move.Magnitude < 0.1
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local dir = if not back then move.Unit elseif look.Magnitude > 0.01 then -look.Unit else Vector3.zero
	ActionAnims.Roll(if back then 1 else -1, F.DodgeTime)
	shove(root, dir * F.DodgeSpeed, F.DodgeTime)
	Audio.Play("Whoosh", root.Position, 1.3)
	emit(dust, root.Position - Vector3.new(0, 2.6, 0), 8)
	task.delay(F.DodgeTime * 0.8, function()
		if root.Parent then
			emit(dust, root.Position - Vector3.new(0, 2.6, 0), 5) -- a second puff where you land
		end
	end)
end

HudBus.RegisterAction("Dodge", function(down: boolean)
	if down then
		dodge()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.R then
		dodge()
	end
end)

-- R3 also cycles Roblox's own gamepad camera zoom ("RbxCameraGamepadZoom"): take it first so a dodge doesn't zoom.
-- (Gamepad.client may call the Dodge action as well; the cooldown makes the second call do nothing.)
ContextActionService:BindActionAtPriority("CombatFeelDodgePad", function(_, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin and HudBus.GetState("Building") ~= true then
		dodge()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonR3)

-- Getting hit -----------------------------------------------------------------------------------------------------

local function watch(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	local last = hum.Health
	hum.HealthChanged:Connect(function(h: number)
		local lost = last - h
		last = h
		if lost < F.HurtMin or h <= 0 or player:GetAttribute("InCutscene") ~= nil then
			return
		end
		EdgeWarn.Pulse(Color3.fromRGB(255, 50, 50), 1)
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local back = -Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		cameraHit(if back.Magnitude > 0.01 then workspace.CurrentCamera.CFrame.Position + back else nil, 0.3, F.HurtPunch)
		if back.Magnitude > 0.01 and hum.SeatPart == nil and player:GetAttribute("Downed") == nil
			and hum:GetState() ~= Enum.HumanoidStateType.Swimming then
			shove(root, back.Unit * F.HurtKnockSpeed, F.HurtKnockTime)
		end
	end)
end
player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end
