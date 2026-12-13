--!strict
-- Better swimming (brother A 2026-12-11: "a better swimming type of mechanism to where it's easier to fight,
-- underwater and be underwater, but it still be some type of animation"). Config.SWIM. Works with Dive.client
-- (hover, up and down) and SwimService (the server checks the kick and the air vents). Only while you are under water
-- (HudBus state "SwimDeep", set by Dive.client); on land nothing here does anything, so land controls stay the same.
--   * Burst kick = the dodge under water: PC Shift, controller L3 (click the move stick: Run on land), phone 💨.
--     The client moves you at once (your own body); the server sets Dodging for the i-frames after its own checks.
--     A cooldown wipe on the 💨 icon / button shows when it is ready again.
--   * Real animations (Studio AI, R15): breaststroke while moving, treading water while hovering, the kick, a jab.
--   * Hits aim up and down: a ring sits on the nearest enemy / open weak spot in front of the camera (3D cone); a
--     swing turns you to it and pulls you close. The server still checks every hit's distance as before.
--   * The camera sits a bit further back under water (third person only).
-- One Heartbeat loop. Nothing here decides damage or air.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any

local S = Config.SWIM
local D = Config.DIVE
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local swimEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Swim") :: RemoteEvent

local function deep(): boolean
	return HudBus.GetState("SwimDeep") == true and player:GetAttribute("InCutscene") == nil
		and player:GetAttribute("Downed") == nil
end

-- Character bits ------------------------------------------------------------------------------------------------

type Tracks = { Stroke: AnimationTrack?, Tread: AnimationTrack?, Kick: AnimationTrack?, Jab: AnimationTrack? }
local tracks: Tracks = {}
local push: LinearVelocity? = nil
local trail: ParticleEmitter? = nil

local function load(animator: Animator, id: string, priority: Enum.AnimationPriority, looped: boolean): AnimationTrack?
	if id == "" then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. id
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and track then
		track.Priority = priority
		track.Looped = looped
		return track
	end
	return nil
end

local function onCharacter(character: Model)
	tracks = {}
	push = nil
	trail = nil
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not root or not hum then
		return
	end
	local animator = hum:WaitForChild("Animator", 10) :: Animator?
	if animator then
		tracks.Stroke = load(animator, S.Anims.Stroke, Enum.AnimationPriority.Movement, true)
		tracks.Tread = load(animator, S.Anims.Tread, Enum.AnimationPriority.Movement, true)
		tracks.Kick = load(animator, S.Anims.Kick, Enum.AnimationPriority.Action, false)
		tracks.Jab = load(animator, S.Anims.Jab, Enum.AnimationPriority.Action4, false)
	end
	-- The kick / lunge push: off until a kick, then it sets your whole speed for a moment.
	local a = Instance.new("Attachment")
	a.Name = "SwimKickAttachment"
	a.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "SwimKickPush"
	lv.Attachment0 = a
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitsEnabled = true
	lv.MaxForce = 40000
	lv.Enabled = false
	lv.Parent = root
	push = lv
	-- A puff of bubbles behind you on a kick.
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "KickBubbles"
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1.1) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.6, 1.2)
	pe.Speed = NumberRange.new(2, 5)
	pe.SpreadAngle = Vector2.new(60, 60)
	pe.Acceleration = Vector3.new(0, 4, 0)
	pe.Rate = 0
	pe.LightEmission = 0.3
	pe.Parent = a
	trail = pe
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Kick and lunge --------------------------------------------------------------------------------------------------

local moveUntil = 0 -- the push runs until this time
local moveFrom = 0
local moveDir = Vector3.zero
local moveSpeed = 0
local moveStopAt: BasePart? = nil -- lunge: stop once this close to it
local readyAt = 0 -- next kick allowed (client side; the server checks its own)

local function startPush(dir: Vector3, speed: number, seconds: number, stopAt: BasePart?)
	local now = os.clock()
	moveFrom, moveUntil = now, now + seconds
	moveDir, moveSpeed, moveStopAt = dir.Unit, speed, stopAt
	HudBus.SetState("SwimKick", true) -- Dive.client lets go of its up/down push meanwhile
end

local function kickDir(root: BasePart, hum: Humanoid): Vector3
	local cam = workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else root.CFrame.LookVector
	local move = hum.MoveDirection
	if move.Magnitude > 0.1 then
		-- swimming forward: go where the camera looks (up and down too); sideways / back: the way you push
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 and move.Unit:Dot(flat.Unit) > 0.5 then
			return look
		end
		return move
	end
	return if look.Magnitude > 0.01 then look else root.CFrame.LookVector
end

local function kick()
	local now = os.clock()
	if now < readyAt or not deep() then
		return
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not hum or not root or not push or hum.Health <= 0 then
		return
	end
	readyAt = now + S.KickCooldown
	swimEvent:FireServer("Kick")
	startPush(kickDir(root, hum), S.KickSpeed, S.KickSeconds, nil)
	local kt = tracks.Kick
	if kt then
		kt:Play(0.05, 1, 1.4)
	end
	if trail then
		trail:Emit(14)
	end
	Audio.Play("Bubbles", root.Position, 1.5)
end

-- Aim up and down ------------------------------------------------------------------------------------------------

local FOLDERS = { "Mimics", "Mutants", "Iguanas", "Dogs", "NightHunters", "Aliens", "NeonBabies" }
local SKIP_STATE: { [string]: boolean } = { Beaten = true, Flop = true, Under = true, Wait = true }
local COS_CONE = math.cos(math.rad(S.AimCone))

local function partOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart
	end
	return nil
end

-- The nearest enemy / open weak spot within AimRange whose direction is inside the cone round the camera's look.
local function findTarget(root: BasePart): BasePart?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local look = cam.CFrame.LookVector
	local best: BasePart? = nil
	local bestScore = math.huge
	local function consider(p: BasePart)
		local off = p.Position - root.Position
		local d = off.Magnitude
		if d > S.AimRange or d < 0.01 then
			return
		end
		local dot = off.Unit:Dot(look)
		if dot < COS_CONE and d > 6 then
			return -- behind / beside you (very close ones always count)
		end
		local score = d * (1.6 - dot) -- near and in front first
		if score < bestScore then
			best, bestScore = p, score
		end
	end
	for _, name in FOLDERS do
		local folder = workspace:FindFirstChild(name)
		if folder then
			for _, child in folder:GetChildren() do
				local state = child:GetAttribute("State")
				if (typeof(state) == "string" and SKIP_STATE[state]) or child:GetAttribute("Owner") ~= nil then
					continue
				end
				local p = partOf(child)
				if p then
					consider(p)
				end
			end
		end
	end
	for _, spot in CollectionService:GetTagged("BossWeakSpot") do
		if spot:IsA("BasePart") and spot:GetAttribute("Open") == true then
			consider(spot)
		end
	end
	return best
end

local ring = Instance.new("BillboardGui")
ring.Name = "SwimAimRing"
ring.Size = UDim2.fromOffset(40, 40)
ring.AlwaysOnTop = true
ring.Enabled = false
ring.ResetOnSpawn = false
ring.LightInfluence = 0
local circle = Instance.new("Frame")
circle.AnchorPoint = Vector2.new(0.5, 0.5)
circle.Position = UDim2.fromScale(0.5, 0.5)
circle.Size = UDim2.fromScale(1, 1)
circle.BackgroundTransparency = 1
circle.Parent = ring
Instance.new("UICorner", circle).CornerRadius = UDim.new(1, 0)
local ringStroke = Instance.new("UIStroke")
ringStroke.Thickness = 3
ringStroke.Color = Color3.fromRGB(255, 225, 120)
ringStroke.Parent = circle
ring.Parent = playerGui

local target: BasePart? = nil

local function swingUnder()
	if not deep() then
		return
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not hum or not root then
		return
	end
	local jt = tracks.Jab
	if jt then
		jt:Play(0.05, 1, 1.5)
	end
	local aim = target
	if not aim or not aim.Parent then
		return
	end
	local off = aim.Position - root.Position
	local flat = Vector3.new(off.X, 0, off.Z)
	if flat.Magnitude > 0.5 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flat) -- face it (no tilt: the body stays upright)
	end
	if off.Magnitude > S.LungeStop and push then
		startPush(off, S.LungeSpeed, S.LungeSeconds, aim)
	end
end

-- Input -----------------------------------------------------------------------------------------------------------

local KICK_KEYS: { [Enum.KeyCode]: boolean } = {}
for _, k in S.KickKeys :: { Enum.KeyCode } do
	KICK_KEYS[k] = true
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or not deep() then
		return
	end
	if KICK_KEYS[input.KeyCode] or input.KeyCode == S.KickPad then
		kick()
	elseif input.KeyCode == Enum.KeyCode.V then
		swingUnder() -- Weapon.client and the enemy clients still send the hit itself (a click goes through "Swing")
	end
end)
HudBus.RegisterAction("SwimKick", function(down: boolean)
	if down then
		kick()
	end
end)
-- The phone's Hit button and the controller's Hit / Use set "Swing" (MobileHud's Hit action).
HudBus.StateChanged:Connect(function(key: string)
	if key == "Swing" then
		swingUnder()
	end
end)
swimEvent.OnClientEvent:Connect(function(what: string, ok: boolean)
	if what == "Kick" and ok ~= true then
		readyAt = math.min(readyAt, os.clock() + 0.3) -- not allowed now: free to try again soon
	end
end)

-- PC / controller hint under water: [Space]⬆  [C]⬇  [Shift]💨, no words. The 💨 one has the cooldown wipe.

local gui = Instance.new("ScreenGui")
gui.Name = "SwimHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Enabled = false
gui.Parent = playerGui
local bar = Instance.new("Frame")
bar.Name = "Keys"
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -122)
bar.Size = UDim2.fromOffset(268, 50)
bar.BackgroundColor3 = Color3.fromRGB(20, 40, 60)
bar.BackgroundTransparency = 0.3
bar.Parent = gui
Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.Padding = UDim.new(0, 10)
list.Parent = bar

-- A cooldown wipe: a dark cover inside a round clip that shrinks away as the kick gets ready.
local function addWipe(parent: GuiObject): Frame
	local clip = Instance.new("CanvasGroup")
	clip.Name = "KickWipe"
	clip.BackgroundTransparency = 1
	clip.Size = UDim2.fromScale(1, 1)
	clip.ZIndex = (parent.ZIndex or 1) + 2
	clip.Parent = parent
	Instance.new("UICorner", clip).CornerRadius = UDim.new(1, 0)
	local cover = Instance.new("Frame")
	cover.Name = "Cover"
	cover.AnchorPoint = Vector2.new(0, 1)
	cover.Position = UDim2.fromScale(0, 1)
	cover.Size = UDim2.fromScale(1, 0)
	cover.BackgroundColor3 = Color3.fromRGB(10, 20, 30)
	cover.BackgroundTransparency = 0.35
	cover.BorderSizePixel = 0
	cover.Parent = clip
	return cover
end

local function keyItem(order: number, key: Enum.KeyCode, pad: Enum.KeyCode, icon: string): Frame
	local item = Instance.new("Frame")
	item.LayoutOrder = order
	item.BackgroundTransparency = 1
	item.Size = UDim2.fromOffset(80, 44)
	item.Parent = bar
	local chip = KeyHint.Chip(item, key, pad, 34, 13)
	chip.Frame.AnchorPoint = Vector2.new(0, 0.5)
	chip.Frame.Position = UDim2.new(0, 0, 0.5, 0)
	local bubble = Instance.new("TextLabel")
	bubble.Name = "Icon"
	bubble.AnchorPoint = Vector2.new(1, 0.5)
	bubble.Position = UDim2.new(1, 0, 0.5, 0)
	bubble.Size = UDim2.fromOffset(40, 40)
	bubble.BackgroundColor3 = Color3.fromRGB(70, 170, 230)
	bubble.Font = Enum.Font.FredokaOne
	bubble.TextScaled = true
	bubble.Text = icon
	bubble.Parent = item
	Instance.new("UICorner", bubble).CornerRadius = UDim.new(1, 0)
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Thickness = 2
	st.Color = Color3.fromRGB(230, 250, 255)
	st.Parent = bubble
	return bubble
end
keyItem(1, Enum.KeyCode.Space, Enum.KeyCode.ButtonA, "⬆")
keyItem(2, (D.Keys :: { Enum.KeyCode })[3] or Enum.KeyCode.C, D.Pad, "⬇")
local kickIcon = keyItem(3, (S.KickKeys :: { Enum.KeyCode })[1], S.KickPad, "💨")
local wipes: { [Instance]: Frame } = { [kickIcon] = addWipe(kickIcon) }

-- The phone's 💨 button (MobileHud makes it): give it the same wipe once it exists. Looked up at most once a second
-- (a deep search every frame is too much for phones), and only on touch.
local phoneKickAt = 0
local phoneKickButton: GuiObject? = nil
local function phoneKick(now: number): GuiObject?
	local b = phoneKickButton
	if b and b.Parent then
		return b
	end
	if now < phoneKickAt or KeyHint.Mode() ~= "Touch" then
		return nil
	end
	phoneKickAt = now + 1
	local hud = playerGui:FindFirstChild("MobileHud")
	local found = hud and hud:FindFirstChild("Kick", true)
	phoneKickButton = if found and found:IsA("GuiObject") then found else nil
	return phoneKickButton
end

-- Camera a bit further back under water (third person only); put back when you come up.
local savedZoom: number? = nil
local setZoom = 0
local function setCamera(on: boolean)
	if on and not savedZoom and player:GetAttribute("SetFirstPerson") ~= true then
		savedZoom = player.CameraMinZoomDistance
		setZoom = math.max(player.CameraMinZoomDistance, S.CameraMinZoom)
		player.CameraMinZoomDistance = setZoom
	elseif not on and savedZoom then
		-- only put it back if nothing else (CameraView's first-person switch) changed it meanwhile
		if player.CameraMinZoomDistance == setZoom then
			player.CameraMinZoomDistance = savedZoom
		end
		savedZoom = nil
	end
end

-- Air vents: a happy gulp when the bubbles fill you up (SwimService sets InBubbles).
player:GetAttributeChangedSignal("InBubbles"):Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if player:GetAttribute("InBubbles") == true and root then
		Audio.Play("Bubbles", root.Position, 1.25)
		if trail then
			trail:Emit(6)
		end
	end
end)

-- The one loop ----------------------------------------------------------------------------------------------------

local scanAt = 0
local wasDeep = false
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	local isDeep = deep() and hum ~= nil and root ~= nil and hum.Health > 0
	if isDeep ~= wasDeep then
		wasDeep = isDeep
		HudBus.SetState("SwimAim", if isDeep then true else nil) -- AimAssist steps aside under water
		setCamera(isDeep)
		if not isDeep then
			target = nil
			ring.Enabled = false
		end
	end
	gui.Enabled = isDeep and KeyHint.Mode() ~= "Touch"

	-- The push (kick or lunge), fading out over its time.
	local lv = push
	if lv and lv.Parent then
		local active = now < moveUntil and isDeep
		if active and moveStopAt and root then
			local stopAt = moveStopAt :: BasePart
			if not stopAt.Parent or (stopAt.Position - root.Position).Magnitude <= S.LungeStop then
				active = false
			end
		end
		if active then
			local t = (now - moveFrom) / math.max(moveUntil - moveFrom, 0.01)
			lv.VectorVelocity = moveDir * moveSpeed * (1 - 0.6 * t)
			lv.Enabled = true
		else
			lv.Enabled = false
			moveUntil = 0
			HudBus.SetState("SwimKick", nil)
		end
	elseif HudBus.GetState("SwimKick") ~= nil then
		HudBus.SetState("SwimKick", nil) -- the body went (respawn): never leave Dive.client's push off
	end

	-- Cooldown wipes.
	local share = math.clamp((readyAt - now) / S.KickCooldown, 0, 1)
	local pk = phoneKick(now)
	if pk and not wipes[pk] then
		wipes[pk] = addWipe(pk)
	end
	for owner, cover in wipes do
		if owner.Parent then
			cover.Size = UDim2.fromScale(1, share)
		else
			wipes[owner] = nil
		end
	end

	-- Animations, at the top and under water (2026-12-13 water feel): stroke while you move, its pace matched to
	-- your speed; tread water while you float still. Stopped on land and while climbing out.
	local inWater = hum ~= nil and root ~= nil and hum.Health > 0 and HudBus.GetState("Swimming") == true
		and HudBus.GetState("ClimbOut") == nil and player:GetAttribute("InCutscene") == nil
	if trail then
		trail.Rate = if isDeep then S.BubbleRate else 0 -- a few bubbles from you while under
	end
	if not inWater or not hum or not root then
		for _, t in { tracks.Stroke, tracks.Tread } do
			if t and t.IsPlaying then
				t:Stop(0.3)
			end
		end
		return
	end
	local v = root.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(v.X, 0, v.Z).Magnitude
	local swimSpeed = math.max(hum.WalkSpeed * S.SpeedShare, 1)
	local moving = (hum.MoveDirection.Magnitude > 0.1 and flatSpeed > 1.5) or (isDeep and math.abs(v.Y) > 4)
	local want, other = if moving then tracks.Stroke else tracks.Tread, if moving then tracks.Tread else tracks.Stroke
	if other and other.IsPlaying then
		other:Stop(0.3)
	end
	if want then
		-- the generated stroke is slow (5 s): 1.6x is a lively kid pace at full swim speed
		local rate = if moving then 1.6 * math.clamp(math.max(flatSpeed, math.abs(v.Y)) / swimSpeed, 0.55, 1.5) else 1
		if not want.IsPlaying then
			want:Play(0.3, 1, rate)
		else
			want:AdjustSpeed(rate)
		end
	end
	if not isDeep then
		return
	end
	-- Aim ring, a few times a second.
	if now >= scanAt then
		scanAt = now + 0.12
		target = findTarget(root)
		ring.Adornee = target
		ring.Enabled = target ~= nil
	end
end)
