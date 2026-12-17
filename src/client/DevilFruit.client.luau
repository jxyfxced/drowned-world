--!strict
-- Client controller for mutated devil fruits: triggers active bursts, plays world VFX/SFX,
-- executes bounded raycast-clamped movement impulses, updates additive FruitFovOffset for CameraView,
-- and renders the StrokeThickness = 0 buff/power HUD.

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DevilFruitConfig = require(Shared:WaitForChild("DevilFruitConfig"))
local CanAct = require(Shared:WaitForChild("CanAct"))
local ModelPreview = require(Shared:WaitForChild("ModelPreview"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild(DevilFruitConfig.RemoteName) :: RemoteEvent

local fovToken = 0
local localImpulseSeq = 0
local activeTriggerPush: LinearVelocity? = nil

-- Raycast params used strictly for movement dash safety clamping
local dashRayParams = RaycastParams.new()
dashRayParams.FilterType = Enum.RaycastFilterType.Exclude
dashRayParams.IgnoreWater = true
dashRayParams.RespectCanCollide = true

local function playSfx(soundId: string, parent: Instance?, volume: number, pitch: number?)
	if soundId == "" or not parent then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 90
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 4)
end

local function setFovKick(offset: number, holdSeconds: number)
	fovToken += 1
	local tok = fovToken
	if math.abs(offset) <= 0.01 then
		player:SetAttribute("FruitFovOffset", nil)
		return
	end
	player:SetAttribute("FruitFovOffset", offset)
	task.delay(holdSeconds, function()
		if fovToken == tok and player.Parent then
			player:SetAttribute("FruitFovOffset", nil)
		end
	end)
end

local function clearImpulse()
	if activeTriggerPush and activeTriggerPush.Parent then
		local att = activeTriggerPush.Attachment0
		activeTriggerPush:Destroy()
		if att and att.Parent then
			att:Destroy()
		end
	end
	activeTriggerPush = nil
end

local function applyBoundedImpulse(velocity: Vector3, duration: number, maxDist: number?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or hum.Health <= 0 or not root or hum.SeatPart ~= nil then
		return
	end

	clearImpulse()
	local actualVel = velocity
	local actualDur = duration

	-- Forward/directional raycast clamp prevents high-speed dash clipping through walls or thin raft planks
	if maxDist and velocity.Magnitude > 1 then
		dashRayParams.FilterDescendantsInstances = { char }
		local dir = velocity.Unit
		local distCheck = math.min(maxDist, velocity.Magnitude * duration + 2)
		local hit = Workspace:Raycast(root.Position, dir * distCheck, dashRayParams)
		if hit then
			local safeDist = math.max(0, hit.Distance - 2.5)
			if safeDist < 1.5 then
				return
			end
			actualDur = math.min(duration, safeDist / math.max(velocity.Magnitude, 1))
		end
	end

	local att = Instance.new("Attachment")
	att.Name = "FruitImpulseAttachment"
	att.Parent = root

	local lv = Instance.new("LinearVelocity")
	lv.Name = "FruitImpulse"
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitsEnabled = true
	lv.MaxForce = 55000
	lv.VectorVelocity = actualVel
	lv.Parent = root
	activeTriggerPush = lv

	localImpulseSeq += 1
	local seq = localImpulseSeq
	task.delay(actualDur, function()
		if localImpulseSeq == seq then
			clearImpulse()
		end
	end)
end

-- World VFX helpers -------------------------------------------------------------------------------------

local function spawnRingWave(origin: Vector3, color: Color3, startSize: number, endSize: number, dur: number)
	local ring = Instance.new("Part")
	ring.Name = "FruitRingFx"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.25
	ring.Size = Vector3.new(0.28, startSize, startSize)
	ring.CFrame = CFrame.new(origin) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.12, endSize, endSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, dur + 0.08)
end

local function spawnEmitterBurst(root: BasePart, def: DevilFruitConfig.FruitDef, lifetime: number, rate: number, count: number)
	local att = Instance.new("Attachment")
	att.Name = "FruitVfxAtt"
	att.Parent = root

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = def.Vfx.ParticleTexture
	pe.Color = ColorSequence.new(def.Vfx.Primary, def.Vfx.Glow)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.5, 1.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(0.35, 0.85)
	pe.Speed = NumberRange.new(6, 16)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.LightEmission = 0.55
	pe.Rate = rate
	pe.Parent = att
	pe:Emit(count)

	local light = Instance.new("PointLight")
	light.Color = def.Vfx.Glow
	light.Range = 16
	light.Brightness = 1.6
	light.Parent = att

	task.delay(lifetime * 0.65, function()
		if pe.Parent then
			pe.Enabled = false
		end
	end)
	Debris:AddItem(att, lifetime + 0.6)
end

local function spawnFogShroud(origin: Vector3, caster: Player, def: DevilFruitConfig.FruitDef)
	local radius = def.FogRadius or 26
	local dur = def.FogDuration or 10
	local isLocalFP = caster == player and player.CameraMode == Enum.CameraMode.LockFirstPerson
	-- Keep local-player fog subtle in 1P camera so view stays clear while stealth is active
	local trans = if isLocalFP then (def.LocalFogTransparency or 0.88) elseif caster == player then 0.78 else 0.42

	local cloud = Instance.new("Part")
	cloud.Name = "FruitFogShroud"
	cloud.Shape = Enum.PartType.Ball
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.CastShadow = false
	cloud.Material = Enum.Material.SmoothPlastic
	cloud.Color = def.Vfx.Primary
	cloud.Transparency = 0.96
	cloud.Size = Vector3.new(4, 4, 4)
	cloud.CFrame = CFrame.new(origin)
	cloud.Parent = Workspace

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = def.Vfx.ParticleTexture
	pe.Color = ColorSequence.new(def.Vfx.Primary, def.Vfx.Secondary)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.5), NumberSequenceKeypoint.new(1, 7.5) })
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, math.clamp(trans + 0.05, 0.55, 0.95)),
		NumberSequenceKeypoint.new(0.4, trans),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(1.8, 3.0)
	pe.Speed = NumberRange.new(1.5, 4.0)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = if isLocalFP then 14 else 32
	pe.Shape = Enum.ParticleEmitterShape.Sphere
	pe.Parent = cloud

	TweenService:Create(cloud, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 1.4, radius * 0.9, radius * 1.4),
		Transparency = math.clamp(trans + 0.06, 0.65, 0.96),
	}):Play()

	task.delay(dur - 0.8, function()
		if pe.Parent then
			pe.Enabled = false
		end
		if cloud.Parent then
			TweenService:Create(cloud, TweenInfo.new(0.75), { Transparency = 1 }):Play()
		end
	end)
	Debris:AddItem(cloud, dur + 0.2)
end

-- Local Trigger Mechanics -------------------------------------------------------------------------------

local function runLocalBurst(def: DevilFruitConfig.FruitDef, origin: Vector3, serverLook: Vector3)
	setFovKick(def.FovKick, 0.55)

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera
	if not root then
		return
	end

	local lookDir = if cam then cam.CFrame.LookVector else serverLook
	local flat = Vector3.new(lookDir.X, 0, lookDir.Z)
	local fwd = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit

	if def.Id == "TideStretchMelon" then
		applyBoundedImpulse(fwd * (def.ReboundForward or 64) + Vector3.new(0, def.ReboundUp or 28, 0), 0.24, 24)
	elseif def.Id == "AbyssTunaFruit" then
		local dir = if player:GetAttribute("Underwater") == true or HudBus.GetState("SwimDeep") == true then lookDir.Unit else fwd
		applyBoundedImpulse(dir * (def.LungeImpulse or 72), 0.26, 22)
	elseif def.Id == "ArcDragonfruit" then
		applyBoundedImpulse(fwd * (def.DashImpulse or 82), 0.18, def.DashMaxDistance or 26)
	elseif def.Id == "FaultMango" then
		local assistDir = if lookDir.Magnitude > 0.1 and (player:GetAttribute("Underwater") == true or HudBus.GetState("Swimming") == true)
			then lookDir.Unit
			else fwd
		applyBoundedImpulse(assistDir * (def.GlideImpulse or 58), 0.28, 22)
	elseif def.Id == "AnchorApple" then
		-- Dive-slam straight downward while ensuring minimum clearance above sea floor/deck
		applyBoundedImpulse(Vector3.new(0, -(def.SlamDownSpeed or 95), 0), 0.30, 32)
	end
end

-- HUD (StrokeThickness = 0 clean theme) -----------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "DevilFruitHud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 3
gui.Enabled = false
gui.Parent = playerGui

local container = Instance.new("Frame")
container.Name = "Container"
container.AnchorPoint = Vector2.new(0, 1)
container.Position = UDim2.new(0, 14, 1, -84)
container.Size = UDim2.fromOffset(214, 160)
container.BackgroundTransparency = 1
container.BorderSizePixel = 0
container.Parent = gui

local listLayout = Instance.new("UIListLayout")
listLayout.FillDirection = Enum.FillDirection.Vertical
listLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
listLayout.Padding = UDim.new(0, 6)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = container

local powerBtn = Instance.new("TextButton")
powerBtn.Name = "PowerTrigger"
powerBtn.LayoutOrder = 999
powerBtn.Size = UDim2.fromOffset(214, 42)
powerBtn.BackgroundColor3 = Color3.fromRGB(24, 34, 48)
powerBtn.BackgroundTransparency = 0.12
powerBtn.BorderSizePixel = 0
powerBtn.AutoButtonColor = false
powerBtn.Text = ""
powerBtn.Visible = false
powerBtn.Parent = container

local powerCorner = Instance.new("UICorner")
powerCorner.CornerRadius = UDim.new(0, 10)
powerCorner.Parent = powerBtn

local cdFill = Instance.new("Frame")
cdFill.Name = "CooldownFill"
cdFill.Size = UDim2.fromScale(1, 1)
cdFill.BackgroundColor3 = Color3.fromRGB(70, 165, 225)
cdFill.BackgroundTransparency = 0.65
cdFill.BorderSizePixel = 0
cdFill.ZIndex = 1
cdFill.Parent = powerBtn

local cdCorner = Instance.new("UICorner")
cdCorner.CornerRadius = UDim.new(0, 10)
cdCorner.Parent = cdFill

local powerText = Instance.new("TextLabel")
powerText.Size = UDim2.new(1, -16, 1, 0)
powerText.Position = UDim2.fromOffset(8, 0)
powerText.BackgroundTransparency = 1
powerText.BorderSizePixel = 0
powerText.Font = Enum.Font.GothamBold
powerText.TextSize = 15
powerText.TextColor3 = Color3.new(1, 1, 1)
powerText.TextXAlignment = Enum.TextXAlignment.Left
powerText.ZIndex = 2
powerText.Parent = powerBtn

type BuffCard = {
	frame: TextButton,
	fill: Frame,
	timer: TextLabel,
	id: string,
}
local cards: { [string]: BuffCard } = {}

local function getOrCreateCard(def: DevilFruitConfig.FruitDef, orderIdx: number): BuffCard
	local existing = cards[def.Id]
	if existing then
		return existing
	end
	local btn = Instance.new("TextButton")
	btn.Name = "Fruit_" .. def.Id
	btn.LayoutOrder = orderIdx
	btn.Size = UDim2.fromOffset(214, 34)
	btn.BackgroundColor3 = Color3.fromRGB(18, 24, 34)
	btn.BackgroundTransparency = 0.18
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = container

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

	local iconHolder = Instance.new("TextLabel")
	iconHolder.Size = UDim2.fromOffset(26, 26)
	iconHolder.Position = UDim2.fromOffset(5, 4)
	iconHolder.BackgroundTransparency = 1
	iconHolder.BorderSizePixel = 0
	iconHolder.Text = def.Icon
	iconHolder.TextScaled = true
	iconHolder.Font = Enum.Font.GothamBold
	iconHolder.Parent = btn
	if ModelPreview.Has(def.Id) then
		iconHolder.Text = ""
		ModelPreview.Attach(iconHolder, def.Id, {
			Transparent = true,
			StrokeThickness = 0,
			YawDeg = 35,
			PitchDeg = 18,
		})
	end

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -80, 0, 18)
	title.Position = UDim2.fromOffset(36, 3)
	title.BackgroundTransparency = 1
	title.BorderSizePixel = 0
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = def.Short
	title.Parent = btn

	local timerLbl = Instance.new("TextLabel")
	timerLbl.Size = UDim2.fromOffset(40, 18)
	timerLbl.Position = UDim2.new(1, -44, 0, 3)
	timerLbl.BackgroundTransparency = 1
	timerLbl.BorderSizePixel = 0
	timerLbl.Font = Enum.Font.GothamBold
	timerLbl.TextSize = 12
	timerLbl.TextColor3 = def.Vfx.Glow
	timerLbl.TextXAlignment = Enum.TextXAlignment.Right
	timerLbl.Parent = btn

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -44, 0, 4)
	barBg.Position = UDim2.fromOffset(36, 24)
	barBg.BackgroundColor3 = Color3.fromRGB(45, 55, 70)
	barBg.BorderSizePixel = 0
	barBg.Parent = btn
	local barBgC = Instance.new("UICorner")
	barBgC.CornerRadius = UDim.new(1, 0)
	barBgC.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = def.Vfx.Primary
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	local fillC = Instance.new("UICorner")
	fillC.CornerRadius = UDim.new(1, 0)
	fillC.Parent = fill

	btn.Activated:Connect(function()
		remote:FireServer("SelectPrimary", def.Id)
	end)

	local card: BuffCard = { frame = btn, fill = fill, timer = timerLbl, id = def.Id }
	cards[def.Id] = card
	return card
end

local function triggerPrimary()
	if not CanAct.Check(player) or player:GetAttribute("InCutscene") ~= nil or player:GetAttribute("InLobby") == true then
		return
	end
	local primary = player:GetAttribute("FruitPrimary")
	if typeof(primary) == "string" and DevilFruitConfig.IsFruit(primary) then
		remote:FireServer("Trigger", primary)
	end
end

powerBtn.Activated:Connect(triggerPrimary)

ContextActionService:BindAction("DevilFruitTrigger", function(_, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() then
		triggerPrimary()
	end
	return Enum.ContextActionResult.Pass
end, false, DevilFruitConfig.TriggerKey, DevilFruitConfig.PadTriggerKey)

-- Remote VFX & State Loop -------------------------------------------------------------------------------

remote.OnClientEvent:Connect(function(kind: any, caster: any, fruitId: any, extra1: any, origin: any, look: any)
	if typeof(caster) ~= "Instance" or not caster:IsA("Player") then
		return
	end
	local char = caster.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local def = DevilFruitConfig.Get(fruitId)

	if kind == "Consume" and def then
		if root then
			spawnEmitterBurst(root, def, 1.4, 24, 18)
			spawnRingWave(root.Position, def.Vfx.Primary, 2, 12, 0.5)
			playSfx(def.Sfx.Consume, root, 0.8, 1.0)
		end
	elseif kind == "Trigger" and def then
		local pos = if typeof(origin) == "Vector3" then origin elseif root then root.Position else nil
		if pos and root then
			playSfx(def.Sfx.Trigger, root, 0.75, def.Sfx.Pitch)
			spawnEmitterBurst(root, def, 0.9, 36, 26)
			if def.Id == "QuakeCoconut" or def.Id == "CinderPapaya" or def.Id == "RimeBerry" then
				spawnRingWave(pos - Vector3.new(0, 2, 0), def.Vfx.Glow, 3, (def.ShockwaveRadius or 18) * 1.5, 0.45)
			elseif def.Id == "FogPomegranate" then
				spawnFogShroud(pos, caster, def)
			else
				spawnRingWave(pos, def.Vfx.Primary, 2, 14, 0.35)
			end
		end
		if caster == player then
			runLocalBurst(def, pos or Vector3.zero, if typeof(look) == "Vector3" then look else Vector3.new(0, 0, -1))
		end
	elseif kind == "SlamImpact" and def and typeof(extra1) == "Vector3" then
		spawnRingWave(extra1 - Vector3.new(0, 2.2, 0), def.Vfx.Glow, 4, (def.SlamRadius or 24) * 1.6, 0.45)
		if root then
			playSfx(def.Sfx.Hit, root, 0.85, 0.7)
		end
	elseif kind == "Zap" and def and typeof(extra1) == "Vector3" then
		spawnRingWave(extra1, def.Vfx.Secondary, 1.5, 8, 0.25)
		if root then
			playSfx(def.Sfx.Hit, root, 0.5, 1.2)
		end
	end
end)

player.CharacterAdded:Connect(function(char)
	clearImpulse()
	setFovKick(0, 0)
	local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			clearImpulse()
			setFovKick(0, 0)
		end)
	end
end)
player.CharacterRemoving:Connect(function()
	clearImpulse()
	setFovKick(0, 0)
end)

RunService.RenderStepped:Connect(function()
	local nowServer = Workspace:GetServerTimeNow()
	local inLobby = player:GetAttribute("InLobby") == true
	local inCut = player:GetAttribute("InCutscene") ~= nil
	local activeCount = 0

	for idx, id in DevilFruitConfig.Order do
		local def = DevilFruitConfig.Get(id)
		local exp = player:GetAttribute("FruitBuff_" .. id)
		if def and typeof(exp) == "number" and exp > nowServer and not inLobby then
			activeCount += 1
			local card = getOrCreateCard(def, idx)
			card.frame.Visible = true
			local left = math.max(0, exp - nowServer)
			card.timer.Text = string.format("%.0fs", left)
			card.fill.Size = UDim2.fromScale(math.clamp(left / math.max(def.Duration, 1), 0, 1), 1)
			local isPrim = player:GetAttribute("FruitPrimary") == id
			card.frame.BackgroundColor3 = if isPrim then Color3.fromRGB(28, 44, 66) else Color3.fromRGB(18, 24, 34)
		elseif cards[id] then
			cards[id].frame.Visible = false
		end
	end

	local primaryId = player:GetAttribute("FruitPrimary")
	local pDef = DevilFruitConfig.Get(primaryId)
	if activeCount > 0 and pDef and not inLobby and not inCut then
		gui.Enabled = true
		powerBtn.Visible = true
		local cdUntil = player:GetAttribute("FruitCooldown_" .. pDef.Id)
		local rem = if typeof(cdUntil) == "number" then math.max(0, cdUntil - nowServer) else 0
		local readyShare = 1 - math.clamp(rem / math.max(pDef.TriggerCooldown, 0.1), 0, 1)
		cdFill.Size = UDim2.fromScale(readyShare, 1)
		cdFill.BackgroundColor3 = pDef.Vfx.Primary
		local keyHint = if HudBus.IsTouch() then "Tap" elseif HudBus.IsGamepad() then "↑" else "Z"
		powerText.Text = if rem > 0.05
			then string.format("%s %s (%.1fs)", pDef.Icon, pDef.PowerName, rem)
			else string.format("[%s] %s %s", keyHint, pDef.Icon, pDef.PowerName)
	else
		gui.Enabled = false
		powerBtn.Visible = false
	end
end)
