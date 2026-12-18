--!strict
-- Frostbite Santa visual model, cryo glow, attack VFX, Snow Crab henchmen & hit controls (SantaBossService).
-- Clones ReplicatedStorage.Assets.RadiationSanta (or loads fallback Config.SANTA_BOSS.ModelAssetId), ensures pure
-- Frostbite cryo/ice visuals (zero radiation/slime), animates multi-axis limb/weapon/cape motion on walk/turn/windup/
-- slam/charge/summon, tracks the player dynamically with head/eyes, renders JointRig Snow Crabs, and hooks melee hits.

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local ItemPop = require(script.Parent:WaitForChild("ItemPop")) :: any
local JointRig = require(script.Parent:WaitForChild("JointRig"))

local C = (Config :: any).SANTA_BOSS
if not C or not C.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SantaBoss") :: RemoteEvent
local snowFolder = workspace:WaitForChild("SnowBiomes")

local FROST = Color3.fromRGB(115, 220, 255)
local ANGRY = Color3.fromRGB(255, 65, 50)

local fxFolder = Instance.new("Folder")
fxFolder.Name = "SantaBossFx"
fxFolder.Parent = workspace

local looksFolder = Instance.new("Folder")
looksFolder.Name = "SantaBossLooks"
looksFolder.Parent = workspace

local template: Model? = nil
task.spawn(function()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local preloaded = assets and assets:FindFirstChild("RadiationSanta")
	if preloaded and preloaded:IsA("Model") then
		local m = preloaded:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		m:SetAttribute("IsPbrMesh", true)
		template = m
		return
	end
	local assetId = (C and C.ModelAssetId) or 137507447932633
	local okLoad, loaded = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if okLoad and loaded then
		local found = loaded:FindFirstChildWhichIsA("Model") or loaded
		if found:IsA("Model") then
			local m = found:Clone()
			m.Name = "RadiationSanta"
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
				end
			end
			m:SetAttribute("IsPbrMesh", true)
			template = m
			loaded:Destroy()
			return
		end
		loaded:Destroy()
	end
end)

type PartRec = { inst: BasePart, rel: CFrame, pivot: Vector3, role: string }
type BoneRec = { inst: Bone, rot: CFrame, rotInv: CFrame, role: string }

type SantaLook = {
	boss: Model,
	skin: Model?,
	skinTry: number,
	isPbr: boolean,
	hasHeadPart: boolean,
	parts: { [string]: PartRec },
	bones: { BoneRec },
	rArmPivot: Vector3?,
	eyes: { BasePart },
	eyeRels: { CFrame },
	eyeY: number,
	headPivotY: number,
	crystals: { Part },
	sackGlow: PointLight?,
	flash: Highlight?,
	lastHp: number?,
	hitAt: number,
	lastAt: CFrame?,
	walkPhase: number,
	speedS: number,
	turnS: number,
	lookYaw: number,
	lookPitch: number,
	leanX: number,
	leanZ: number,
	twistY: number,
	bobY: number,
	rArm: Vector3,
	lArm: Vector3,
	weapon: Vector3,
	cape: Vector3,
	lLegX: number,
	rLegX: number,
}

type CrabLook = {
	model: Model,
	rig: JointRig.Rig,
	lastHp: number?,
	hitAt: number,
	tinted: boolean,
}

local looks: { [Model]: SantaLook } = {}
local crabLooks: { [Model]: CrabLook } = {}

local function roleOfPart(name: string): string
	local n = string.lower(name)
	if n == "armr" or string.find(n, "right_arm") or string.find(n, "r_arm") or string.find(n, "rightarm") or string.find(n, "arm_r") then
		return "rArm"
	elseif n == "arml" or string.find(n, "left_arm") or string.find(n, "l_arm") or string.find(n, "leftarm") or string.find(n, "arm_l") then
		return "lArm"
	elseif string.find(n, "hammer") or string.find(n, "weapon") or string.find(n, "candy") then
		return "weapon"
	elseif string.find(n, "head") or string.find(n, "hat") or string.find(n, "beard") or string.find(n, "face") then
		return "head"
	elseif string.find(n, "cape") or string.find(n, "cloak") or string.find(n, "coat") or string.find(n, "scarf") or string.find(n, "sack") then
		return "cape"
	elseif n == "legl" or string.find(n, "left_leg") or string.find(n, "l_leg") or string.find(n, "leftleg") or string.find(n, "leg_l") then
		return "lLeg"
	elseif n == "legr" or string.find(n, "right_leg") or string.find(n, "r_leg") or string.find(n, "rightleg") or string.find(n, "leg_r") then
		return "rLeg"
	end
	return "body"
end

local function isGreenish(col: Color3): boolean
	return col.G > col.R * 1.22 and col.G > col.B * 1.12
end

local function cloneSkin(rec: SantaLook)
	if rec.skin or os.clock() < rec.skinTry or not template then
		return
	end
	rec.skinTry = os.clock() + 1
	local clone = template:Clone()
	clone.Name = "SantaSkin"
	-- Clear FBX Z-up -90 deg PrimaryPart.PivotOffset so bounding-box height & footBase stay upright and world-aligned
	if clone.PrimaryPart then
		clone.PrimaryPart.PivotOffset = CFrame.identity
	end
	clone.WorldPivot = CFrame.identity
	local _, rawSz = clone:GetBoundingBox()
	local targetH = C.BodySize.Y * (C.PbrScale or 1.15)
	if rawSz.Y > 0.1 then
		clone:ScaleTo(clone:GetScale() * (targetH / rawSz.Y))
	end
	local isPbr = template:GetAttribute("IsPbrMesh") == true or clone:FindFirstChildWhichIsA("Bone", true) ~= nil
	rec.isPbr = isPbr
	local pcf = clone:GetPivot()
	local _, sz = clone:GetBoundingBox()
	rec.headPivotY = sz.Y * 0.72
	-- Record each segmented mesh part relative to bottom center of model & sanitize any green/radiation visuals
	local minY = math.huge
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.CastShadow = true
			if isGreenish(d.Color) then
				d.Color = FROST
			end
			local bottom = d.Position.Y - d.Size.Y * 0.5
			if bottom < minY then
				minY = bottom
			end
		elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
			if isGreenish(d.Color) then
				d.Color = FROST
			end
		elseif d:IsA("ParticleEmitter") then
			d.Color = ColorSequence.new(Color3.fromRGB(220, 248, 255), FROST)
		end
	end
	local footBase = CFrame.new(pcf.Position.X, minY, pcf.Position.Z) * pcf.Rotation
	local hasHead = false
	for _, p in clone:GetDescendants() do
		if p:IsA("BasePart") then
			local role = roleOfPart(p.Name)
			if role == "head" then
				hasHead = true
			end
			local rel = footBase:ToObjectSpace(p.CFrame)
			local ps = p.Size
			local piv = rel.Position
			if role == "rArm" then
				piv = rel.Position + Vector3.new(-ps.X * 0.22, ps.Y * 0.36, 0)
				rec.rArmPivot = piv
			elseif role == "lArm" then
				piv = rel.Position + Vector3.new(ps.X * 0.22, ps.Y * 0.36, 0)
			elseif role == "weapon" then
				piv = rel.Position + Vector3.new(0, -ps.Y * 0.32, 0)
			elseif role == "head" then
				piv = rel.Position + Vector3.new(0, -ps.Y * 0.36, 0)
			elseif role == "cape" then
				piv = rel.Position + Vector3.new(0, ps.Y * 0.4, -ps.Z * 0.25)
			elseif role == "lLeg" or role == "rLeg" then
				piv = rel.Position + Vector3.new(0, ps.Y * 0.42, 0)
			end
			rec.parts[p.Name] = { inst = p, rel = rel, pivot = piv, role = role }
		elseif p:IsA("Bone") then
			local ln = string.lower(p.Name)
			local brole = if string.find(ln, "spine") or string.find(ln, "chest") or string.find(ln, "torso") then "spine" else roleOfPart(p.Name)
			if brole ~= "body" then
				local r = footBase:ToObjectSpace(p.WorldCFrame).Rotation
				table.insert(rec.bones, { inst = p, rot = r, rotInv = r:Inverse(), role = brole })
			end
		end
	end
	rec.hasHeadPart = hasHead

	-- Pure Frostbite cryo mist & cold glow on reactor_sack_geom (or primary part)
	local sack = rec.parts.reactor_sack_geom
	local mistHost = if sack then sack.inst else clone.PrimaryPart
	if mistHost then
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(145, 225, 255)
		glow.Range = 22
		glow.Brightness = 1.6
		glow.Shadows = false
		glow.Parent = mistHost
		rec.sackGlow = glow

		local mist = Instance.new("ParticleEmitter")
		mist.Name = "CryoMist"
		mist.Color = ColorSequence.new(Color3.fromRGB(225, 248, 255), FROST)
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.4) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		mist.Lifetime = NumberRange.new(0.7, 1.3)
		mist.Rate = 14
		mist.Speed = NumberRange.new(1.5, 4)
		mist.SpreadAngle = Vector2.new(180, 180)
		mist.Parent = mistHost
	end

	-- Glowing cryo eyes (follow head part when segmented, or upper-front on PBR)
	local eyeHost: PartRec? = nil
	for _, item in rec.parts do
		if item.role == "head" then
			eyeHost = item
			break
		end
	end
	local eyeY = if eyeHost then eyeHost.rel.Position.Y + eyeHost.inst.Size.Y * 0.1 else sz.Y * 0.83
	local eyeZ = if eyeHost then eyeHost.rel.Position.Z - eyeHost.inst.Size.Z * 0.44 else -sz.Z * 0.32
	local eyeX = if eyeHost then eyeHost.inst.Size.X * 0.18 else 0.75
	rec.eyeY = eyeY
	for _, sx in { -1, 1 } do
		local eye = Instance.new("Part")
		eye.Name = "SantaEye"
		eye.Shape = Enum.PartType.Ball
		eye.Material = Enum.Material.Neon
		eye.Color = FROST
		eye.Size = Vector3.new(0.55, 0.55, 0.55)
		eye.Anchored = true
		eye.CanCollide, eye.CanQuery, eye.CanTouch, eye.CastShadow = false, false, false, false
		eye.Parent = clone
		table.insert(rec.eyes, eye)
		table.insert(rec.eyeRels, CFrame.new(sx * eyeX, eyeY, eyeZ))
	end

	local hl = Instance.new("Highlight")
	hl.FillColor = Color3.new(1, 1, 1)
	hl.FillTransparency = 0.35
	hl.OutlineTransparency = 1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Enabled = false
	hl.Parent = clone
	rec.flash = hl

	clone.Parent = looksFolder
	rec.skin = clone
end

local function boomFx(pos: Vector3, col: Color3, maxSize: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = col
	p.Size = Vector3.new(2, 2, 2)
	p.CFrame = CFrame.new(pos)
	p.Transparency = 0.2
	p.Parent = fxFolder
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(maxSize, maxSize, maxSize),
		Transparency = 1,
	}):Play()
	task.delay(0.5, function()
		p:Destroy()
	end)
end

local function throwGifts(from: Vector3, spots: { Vector3 })
	for _, to in spots do
		task.spawn(function()
			local gift = Instance.new("Part")
			gift.Anchored = true
			gift.CanCollide, gift.CanQuery, gift.CanTouch = false, false, false
			gift.Size = Vector3.new(3.2, 3.2, 3.2)
			gift.Color = Color3.fromRGB(220, 40, 40)
			gift.Material = Enum.Material.SmoothPlastic
			local ribbon = Instance.new("Part")
			ribbon.Anchored = true
			ribbon.CanCollide, ribbon.CanQuery, ribbon.CanTouch = false, false, false
			ribbon.Size = Vector3.new(3.35, 0.55, 3.35)
			ribbon.Color = FROST
			ribbon.Material = Enum.Material.Neon
			ribbon.Parent = gift
			gift.Parent = fxFolder
			local t0 = os.clock()
			local dur = 0.72
			while os.clock() - t0 < dur and gift.Parent do
				local a = math.clamp((os.clock() - t0) / dur, 0, 1)
				local p = from:Lerp(to + Vector3.new(0, 1.8, 0), a) + Vector3.new(0, math.sin(a * math.pi) * 18, 0)
				local cf = CFrame.new(p) * CFrame.Angles(a * 5, a * 7, 0)
				gift.CFrame = cf
				ribbon.CFrame = cf
				RunService.Heartbeat:Wait()
			end
			gift:Destroy()
		end)
	end
end

-- Server events -> sound & VFX --------------------------------------------------------------------------------------

remote.OnClientEvent:Connect(function(kind: string, a: any, b: any, _boss: any, extra: any)
	if kind == "Fx" then
		local pos = if typeof(b) == "Vector3" then b else nil
		if a == "Warn" then
			Audio.Play("Growl", pos, 0.7)
		elseif a == "Slam" then
			Audio.Play("Crash", pos, 0.9)
			if pos then
				boomFx(pos, Color3.fromRGB(255, 190, 90), 22)
			end
		elseif a == "GiftThrow" and typeof(extra) == "table" and pos then
			Audio.Play("BossRoar", pos, 0.6)
			throwGifts(pos + Vector3.new(0, 7, 0), extra :: { Vector3 })
		elseif a == "FrostPop" or a == "ToxicPop" then
			if pos then
				Audio.Play("Splash", pos, 0.9)
				boomFx(pos, FROST, 20)
			end
		elseif a == "CrabEmerge" and pos then
			Audio.Play("Splash", pos, 0.7)
			boomFx(pos, Color3.fromRGB(215, 245, 255), 14)
		elseif a == "CrabPop" and pos then
			Audio.Play("Splash", pos, 0.65)
			boomFx(pos, FROST, 12)
		elseif a == "Roar" then
			Audio.Play("BossRoar", pos, 0.95)
		elseif a == "Blizzard" and pos then
			Audio.Play("Crash", pos, 0.85)
			boomFx(pos, Color3.fromRGB(160, 235, 255), 48)
		elseif a == "Win" and pos then
			Audio.Play("Win", pos, 1.0)
			boomFx(pos + Vector3.new(0, 6, 0), Color3.fromRGB(255, 240, 160), 34)
		end
	elseif kind == "Push" and typeof(a) == "Vector3" then
		if player:GetAttribute("InCutscene") ~= nil or not Config.PLAYER_KNOCKBACK then
			return
		end
		local ch = player.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp.AssemblyLinearVelocity = a
		end
	elseif kind == "Won" and typeof(a) == "table" and typeof(b) == "Vector3" then
		ItemPop.Burst(b + Vector3.new(0, 6, 0), a.Coins or 45)
	end
end)

-- Melee hit input (V, tap/click, MobileHud Swing) -------------------------------------------------------------------

local function tryHit()
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or player:GetAttribute("Downed") ~= nil then
		return
	end
	remote:FireServer("Hit")
end

player:GetAttributeChangedSignal("LastSwing"):Connect(tryHit)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		tryHit()
	end
end)

-- Pose loop ----------------------------------------------------------------------------------------------------------

local function scanBosses()
	for _, biome in snowFolder:GetChildren() do
		local boss = biome:FindFirstChild("RadiationSanta")
		if boss and boss:IsA("Model") and not looks[boss] then
			looks[boss] = {
				boss = boss,
				skin = nil,
				skinTry = 0,
				isPbr = false,
				hasHeadPart = false,
				parts = {},
				bones = {},
				rArmPivot = nil,
				eyes = {},
				eyeRels = {},
				eyeY = 12,
				headPivotY = 14,
				crystals = {},
				sackGlow = nil,
				flash = nil,
				lastHp = boss:GetAttribute("Health") :: number?,
				hitAt = -10,
				lastAt = nil,
				walkPhase = 0,
				speedS = 0,
				turnS = 0,
				lookYaw = 0,
				lookPitch = 0,
				leanX = 0,
				leanZ = 0,
				twistY = 0,
				bobY = 0,
				rArm = Vector3.zero,
				lArm = Vector3.zero,
				weapon = Vector3.zero,
				cape = Vector3.zero,
				lLegX = 0,
				rLegX = 0,
			}
		end
		for _, child in biome:GetChildren() do
			if child.Name == "SnowCrab" and child:IsA("Model") and not crabLooks[child] then
				local rig = JointRig.Build("Crab", 1.35, nil, false)
				if rig then
					rig.model.Name = "SnowCrabRig"
					rig.model.Parent = looksFolder
					JointRig.SetEyes(rig, FROST, 0.22)
					crabLooks[child] = {
						model = child,
						rig = rig,
						lastHp = child:GetAttribute("Health") :: number?,
						hitAt = -10,
						tinted = false,
					}
				end
			end
		end
	end
	for boss, rec in looks do
		if not boss.Parent then
			if rec.skin then
				rec.skin:Destroy()
			end
			looks[boss] = nil
		end
	end
	for crab, rec in crabLooks do
		if not crab.Parent then
			rec.rig.model:Destroy()
			crabLooks[crab] = nil
		end
	end
end

local function damp(cur: number, goal: number, rate: number, dt: number): number
	return cur + (goal - cur) * (1 - math.exp(-rate * dt))
end

local function dampV3(cur: Vector3, goal: Vector3, rate: number, dt: number): Vector3
	return cur:Lerp(goal, 1 - math.exp(-rate * dt))
end

RunService.RenderStepped:Connect(function(rawDt: number)
	scanBosses()
	local dt = math.clamp(rawDt, 0.001, 0.1)
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local playerPos = if hrp and hrp:IsA("BasePart") then hrp.Position else camPos

	for boss, rec in looks do
		cloneSkin(rec)
		local skin = rec.skin
		if not skin then
			continue
		end
		local at = boss:GetAttribute("At")
		local hideOrigin = boss:GetAttribute("Origin") == true
		local near = typeof(at) == "CFrame" and (at.Position - camPos).Magnitude <= 520
		skin.Parent = if near and not hideOrigin then looksFolder else nil
		if not near or hideOrigin or typeof(at) ~= "CFrame" then
			rec.lastAt = nil
			continue
		end

		local hp = boss:GetAttribute("Health") :: number?
		if typeof(hp) == "number" and typeof(rec.lastHp) == "number" and hp < rec.lastHp then
			rec.hitAt = t
		end
		rec.lastHp = hp

		local hitAge = t - rec.hitAt
		if rec.flash then
			rec.flash.Enabled = hitAge < 0.14
		end
		local hk = if hitAge >= 0 and hitAge < 0.32 then math.sin((1 - hitAge / 0.32) * math.pi) else 0

		local state = tostring(boss:GetAttribute("State") or "Idle")
		local move = tostring(boss:GetAttribute("Move") or "Idle")
		local weakOpen = boss:GetAttribute("WeakOpen") == true
		local angry = boss:GetAttribute("Angry") == true

		if rec.sackGlow then
			rec.sackGlow.Brightness = if weakOpen then 4.5 + math.sin(t * 14) * 1.5 elseif angry then 3.2 else 2.2
			rec.sackGlow.Color = if weakOpen then Color3.fromRGB(175, 240, 255) elseif angry then ANGRY else FROST
		end
		for _, cr in rec.crystals do
			cr.Color = if weakOpen then Color3.fromRGB(175, 240, 255) elseif angry then ANGRY else FROST
		end

		-- Compute movement speed & turn rate from At delta
		local instSpeed, instTurn = 0, 0
		if rec.lastAt then
			local dp = at.Position - rec.lastAt.Position
			instSpeed = Vector3.new(dp.X, 0, dp.Z).Magnitude / dt
			local _, yNow, _ = at:ToEulerAnglesYXZ()
			local _, yPrev, _ = rec.lastAt:ToEulerAnglesYXZ()
			local dy = ((yNow - yPrev + math.pi) % (2 * math.pi)) - math.pi
			instTurn = dy / dt
		end
		rec.lastAt = at
		rec.speedS = damp(rec.speedS, math.min(instSpeed, 48), 10, dt)
		rec.turnS = damp(rec.turnS, math.clamp(instTurn, -6, 6), 10, dt)
		local moveFrac = math.clamp(rec.speedS / 16, 0, 1.5)
		rec.walkPhase = (rec.walkPhase + dt * (2.2 + rec.speedS * 0.42)) % (math.pi * 2)

		-- Dynamic head/eye tracking toward player
		local relP = at:PointToObjectSpace(playerPos)
		local wantYaw, wantPitch = 0, 0
		if state ~= "Won" and relP.Magnitude < 180 and move ~= "Spin" then
			wantYaw = math.clamp(math.atan2(-relP.X, -relP.Z), -math.rad(55), math.rad(55))
			local flatD = math.max(1, math.sqrt(relP.X * relP.X + relP.Z * relP.Z))
			wantPitch = math.clamp(math.atan2(relP.Y - rec.eyeY, flatD), -math.rad(22), math.rad(22))
		end
		rec.lookYaw = damp(rec.lookYaw, wantYaw, 8, dt)
		rec.lookPitch = damp(rec.lookPitch, wantPitch, 8, dt)

		local eyeCol = if weakOpen then Color3.fromRGB(190, 248, 255) elseif angry then ANGRY else FROST
		for _, eye in rec.eyes do
			eye.Color = eyeCol
			eye.Transparency = if state == "Won" then 1 else 0
		end

		-- Multi-axis procedural goals (walk, turn, windup, slam, charge, summon, spin, weak, hit)
		local ph = rec.walkPhase
		local walkSway = math.sin(ph) * moveFrac
		local walkBounce = math.abs(math.sin(ph)) * moveFrac
		local turnBank = math.clamp(rec.turnS * 0.08, -0.24, 0.24)

		local gLeanX = -0.05 * moveFrac + math.sin(t * 2.1) * 0.025
		local gLeanZ = turnBank + walkSway * 0.055
		local gTwistY = walkSway * 0.08 + (if not rec.hasHeadPart then rec.lookYaw * 0.22 else 0)
		local gBobY = math.sin(t * 2.4) * 0.16 + walkBounce * 0.55

		local gRArm = Vector3.new(-walkSway * 26, walkSway * 8, -4 - walkBounce * 5)
		local gLArm = Vector3.new(walkSway * 26, -walkSway * 8, 4 + walkBounce * 5)
		local gWeapon = Vector3.new(-walkSway * 12, 0, -walkSway * 8)
		local gCape = Vector3.new(10 * moveFrac + walkBounce * 8, -rec.turnS * 12 + walkSway * 9, math.sin(t * 2.7) * 4)
		local gLLeg = -walkSway * 30
		local gRLeg = walkSway * 30
		local rate = 12

		if state == "Won" then
			gLeanX = -0.42
			gBobY = -1.9 + math.sin(t * 1.5) * 0.08
			gRArm = Vector3.new(-28, -10, -18)
			gLArm = Vector3.new(-28, 10, 18)
			gWeapon = Vector3.new(-20, 0, -15)
			gCape = Vector3.new(18, 0, 0)
		elseif move == "SlamTell" then
			gLeanX = 0.24
			gTwistY = -0.25
			gRArm = Vector3.new(78 + math.sin(t * 32) * 5, 14, -18)
			gLArm = Vector3.new(-18, -12, 22)
			gWeapon = Vector3.new(24, 0, -10)
			gCape = Vector3.new(26, 12, math.sin(t * 24) * 5)
		elseif move == "Slam" then
			rate = 24
			gLeanX = -0.38
			gTwistY = 0.22
			gRArm = Vector3.new(-82, -12, 10)
			gWeapon = Vector3.new(-32, 0, 12)
			gCape = Vector3.new(-22, -10, 0)
		elseif move == "ChargeTell" then
			gLeanX = -0.26
			gBobY = -0.35
			gRArm = Vector3.new(-32, 8, -22)
			gLArm = Vector3.new(35, -10, 18)
			gWeapon = Vector3.new(-18, 0, -12)
			gCape = Vector3.new(22, 0, math.sin(t * 28) * 6)
		elseif move == "Charge" then
			rate = 18
			gLeanX = -0.32
			gBobY = walkBounce * 0.75
			gRArm = Vector3.new(-42, 0, -24)
			gLArm = Vector3.new(45 + walkSway * 22, 0, 16)
			gWeapon = Vector3.new(-26, 0, -14)
			gCape = Vector3.new(38, walkSway * 14, 0)
		elseif move == "SummonTell" then
			gLeanX = 0.22
			gRArm = Vector3.new(115 + math.sin(t * 28) * 4, 0, -20)
			gLArm = Vector3.new(115 + math.sin(t * 28 + 1) * 4, 0, 20)
			gWeapon = Vector3.new(18, 0, 0)
			gCape = Vector3.new(24, 0, math.sin(t * 22) * 6)
		elseif move == "Summon" then
			rate = 20
			gLeanX = -0.28
			gRArm = Vector3.new(-45, 0, -15)
			gLArm = Vector3.new(-45, 0, 15)
			gCape = Vector3.new(-16, 0, 0)
		elseif move == "SpinTell" then
			gRArm = Vector3.new(12, 0, -52)
			gLArm = Vector3.new(12, 0, 52)
			gCape = Vector3.new(18, 0, 0)
		elseif move == "Spin" then
			rate = 20
			gTwistY = (t * 14) % (math.pi * 2)
			gRArm = Vector3.new(-25, 0, -68)
			gLArm = Vector3.new(-25, 0, 68)
			gWeapon = Vector3.new(-15, 0, -20)
			gCape = Vector3.new(42, -28, 12)
		elseif move == "Weak" then
			gLeanX = -0.45
			gBobY = -0.4 + math.sin(t * 7) * 0.15
			gRArm = Vector3.new(-22, 0, -10)
			gLArm = Vector3.new(-22, 0, 10)
			gWeapon = Vector3.new(-18, 0, 0)
			gCape = Vector3.new(-12, 0, 0)
		elseif move == "GiftTell" then
			gTwistY = -0.18
			gLArm = Vector3.new(58, -14, 18)
			gCape = Vector3.new(14, 8, 0)
		elseif move == "GiftBoom" then
			rate = 20
			gTwistY = 0.22
			gLArm = Vector3.new(-48, 18, 10)
		end

		if hk > 0 then
			gLeanX += 0.18 * hk
			gLeanZ += math.sin(t * 36) * 0.12 * hk
			gRArm += Vector3.new(16 * hk, 0, -18 * hk)
			gLArm += Vector3.new(16 * hk, 0, 18 * hk)
			gCape += Vector3.new(22 * hk, 0, 0)
		end

		local function clampV3(v: Vector3, lo: Vector3, hi: Vector3): Vector3
			return Vector3.new(math.clamp(v.X, lo.X, hi.X), math.clamp(v.Y, lo.Y, hi.Y), math.clamp(v.Z, lo.Z, hi.Z))
		end

		rec.leanX = math.clamp(damp(rec.leanX, gLeanX, rate, dt), -0.52, 0.42)
		rec.leanZ = math.clamp(damp(rec.leanZ, gLeanZ, rate, dt), -0.35, 0.35)
		if move == "Spin" then
			rec.twistY = gTwistY
		else
			local curY = ((rec.twistY + math.pi) % (math.pi * 2)) - math.pi
			local diffY = ((gTwistY - curY + math.pi) % (math.pi * 2)) - math.pi
			rec.twistY = curY + diffY * (1 - math.exp(-rate * dt))
		end
		rec.bobY = damp(rec.bobY, gBobY, rate, dt)
		rec.rArm = clampV3(dampV3(rec.rArm, gRArm, rate, dt), Vector3.new(-105, -45, -75), Vector3.new(115, 45, 55))
		rec.lArm = clampV3(dampV3(rec.lArm, gLArm, rate, dt), Vector3.new(-105, -45, -55), Vector3.new(120, 45, 75))
		rec.weapon = clampV3(dampV3(rec.weapon, gWeapon, rate, dt), Vector3.new(-55, -35, -45), Vector3.new(55, 35, 45))
		rec.cape = clampV3(dampV3(rec.cape, gCape, rate * 0.75, dt), Vector3.new(-35, -40, -25), Vector3.new(55, 40, 25))
		rec.lLegX = math.clamp(damp(rec.lLegX, gLLeg, rate, dt), -60, 60)
		rec.rLegX = math.clamp(damp(rec.rLegX, gRLeg, rate, dt), -60, 60)

		local rArmRot = CFrame.Angles(math.rad(rec.rArm.X), math.rad(rec.rArm.Y), math.rad(rec.rArm.Z))
		local lArmRot = CFrame.Angles(math.rad(rec.lArm.X), math.rad(rec.lArm.Y), math.rad(rec.lArm.Z))
		local weaponLocalRot = CFrame.Angles(math.rad(rec.weapon.X), math.rad(rec.weapon.Y), math.rad(rec.weapon.Z))
		local capeRot = CFrame.Angles(math.rad(rec.cape.X), math.rad(rec.cape.Y), math.rad(rec.cape.Z))
		local headRot = CFrame.Angles(rec.lookPitch, rec.lookYaw, -rec.lookYaw * 0.18)

		local rootCF = at * CFrame.new(0, rec.bobY, 0) * CFrame.Angles(rec.leanX, rec.twistY, rec.leanZ)
		local rShoulderCF = if rec.rArmPivot then CFrame.new(rec.rArmPivot) * rArmRot * CFrame.new(-rec.rArmPivot) else CFrame.identity
		local headPartRec: PartRec? = nil
		local listP, listCF = {}, {}
		for _, item in rec.parts do
			local localCF = item.rel
			if item.role == "rArm" then
				localCF = CFrame.new(item.pivot) * rArmRot * CFrame.new(item.rel.Position - item.pivot) * item.rel.Rotation
			elseif item.role == "weapon" then
				local weapCF = CFrame.new(item.pivot) * weaponLocalRot * CFrame.new(item.rel.Position - item.pivot) * item.rel.Rotation
				localCF = if rec.rArmPivot then rShoulderCF * weapCF else weapCF
			elseif item.role == "lArm" then
				localCF = CFrame.new(item.pivot) * lArmRot * CFrame.new(item.rel.Position - item.pivot) * item.rel.Rotation
			elseif item.role == "head" then
				headPartRec = item
				localCF = CFrame.new(item.pivot) * headRot * CFrame.new(item.rel.Position - item.pivot) * item.rel.Rotation
			elseif item.role == "cape" then
				localCF = CFrame.new(item.pivot) * capeRot * CFrame.new(item.rel.Position - item.pivot) * item.rel.Rotation
			elseif item.role == "lLeg" then
				localCF = CFrame.new(item.pivot) * CFrame.Angles(math.rad(rec.lLegX), 0, 0) * CFrame.new(item.rel.Position - item.pivot) * item.rel.Rotation
			elseif item.role == "rLeg" then
				localCF = CFrame.new(item.pivot) * CFrame.Angles(math.rad(rec.rLegX), 0, 0) * CFrame.new(item.rel.Position - item.pivot) * item.rel.Rotation
			end
			table.insert(listP, item.inst)
			table.insert(listCF, rootCF * localCF)
		end
		-- Also articulate skinned Bone rigs (e.g. single-mesh FBX) so every skeletal limb & eye socket tracks cleanly
		local hasHeadBone = false
		for _, br in rec.bones do
			local euler = CFrame.identity
			if br.role == "rArm" or br.role == "weapon" then
				euler = rArmRot
			elseif br.role == "lArm" then
				euler = lArmRot
			elseif br.role == "head" then
				hasHeadBone = true
				euler = headRot
			elseif br.role == "cape" then
				euler = capeRot
			elseif br.role == "lLeg" then
				euler = CFrame.Angles(math.rad(rec.lLegX), 0, 0)
			elseif br.role == "rLeg" then
				euler = CFrame.Angles(math.rad(rec.rLegX), 0, 0)
			elseif br.role == "spine" then
				euler = CFrame.Angles(rec.leanX * 0.45, rec.lookYaw * 0.2, rec.leanZ * 0.45)
			end
			br.inst.Transform = br.rotInv * euler * br.rot
		end
		for i, eye in rec.eyes do
			local eyeShift = CFrame.new(math.sin(rec.lookYaw) * 0.12, math.sin(rec.lookPitch) * 0.08, 0)
			local eyeBase = if headPartRec
				then rootCF * CFrame.new(headPartRec.pivot) * headRot * CFrame.new(-headPartRec.pivot)
				elseif hasHeadBone then rootCF * CFrame.new(0, rec.headPivotY, 0) * headRot * CFrame.new(0, -rec.headPivotY, 0)
				else rootCF
			table.insert(listP, eye)
			table.insert(listCF, eyeBase * rec.eyeRels[i] * eyeShift)
		end
		workspace:BulkMoveTo(listP, listCF)
	end

	-- Snow Crab henchmen via JointRig
	for crab, rec in crabLooks do
		local at = crab:GetAttribute("At")
		local near = typeof(at) == "CFrame" and (at.Position - camPos).Magnitude <= 320
		rec.rig.model.Parent = if near then looksFolder else nil
		if not near or typeof(at) ~= "CFrame" then
			continue
		end
		if not rec.tinted then
			rec.tinted = true
			for _, j in rec.rig.joints do
				if j.mesh then
					j.mesh.VertexColor = Vector3.new(0.75, 0.95, 1.18)
				end
			end
		end
		local hp = crab:GetAttribute("Health") :: number?
		if typeof(hp) == "number" and typeof(rec.lastHp) == "number" and hp < rec.lastHp then
			rec.hitAt = t
		end
		rec.lastHp = hp

		local cState = tostring(crab:GetAttribute("State") or "Chase")
		local spd = tonumber(crab:GetAttribute("Speed")) or 0
		local stateAt = (crab:GetAttribute("StateAt") :: number?) or 0
		local emergeLift = 0
		if cState == "Emerge" then
			local eAlpha = math.clamp((workspace:GetServerTimeNow() - stateAt) / 0.65, 0, 1)
			local ease = 1 - (1 - eAlpha) ^ 3
			emergeLift = -3.2 * (1 - ease)
		end
		local rel = at:PointToObjectSpace(playerPos)
		local yawDeg = if rel.Magnitude < 90 then math.deg(math.atan2(-rel.X, -rel.Z)) else nil
		local flatD = math.max(1, math.sqrt(rel.X * rel.X + rel.Z * rel.Z))
		local pitchDeg = if rel.Magnitude < 90 then math.deg(math.atan2(rel.Y - 1.5, flatD)) else nil
		local rigState = if cState == "Emerge" then "Evolve" else cState
		JointRig.Pose(rec.rig, at * CFrame.new(0, 1.1 + emergeLift, 0), rigState, t, dt, {
			speed = spd,
			hitAt = crab:GetAttribute("HitAt") :: number? or rec.hitAt,
			attackAt = crab:GetAttribute("AttackAt") :: number?,
			stateAt = stateAt,
			lookYaw = yawDeg,
			lookPitch = pitchDeg,
		})
		workspace:BulkMoveTo(rec.rig.parts, rec.rig.cframes)
	end
end)
