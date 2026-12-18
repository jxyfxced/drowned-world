--!strict
-- Radiation Santa visual model, glow, crystals, attack VFX & hit controls (SantaBossService).
-- Clones ReplicatedStorage.Assets.RadiationSanta (or loads fallback Config.SANTA_BOSS.ModelAssetId), attaches pulsing
-- neon toxic crystals + reactor mist + aura over the server's invisible Body & Weak hitboxes, animates segments per
-- Move, draws flying toxic gift bombs, and hooks melee hits (V / click / HudBus "Swing").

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
	local okPbr, mp = pcall(function()
		return game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri("rbxassetid://113482934227705"), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if okPbr and mp then
		local m = Instance.new("Model")
		m.Name = "RadiationSanta"
		mp.Name = "RadiationSanta"
		mp.Anchored = true
		mp.CanCollide = false
		mp.Size = Vector3.new(13.04, 18.19, 9.30)
		mp.TextureID = "rbxassetid://134589545909571"
		mp.Material = Enum.Material.SmoothPlastic
		mp.Parent = m
		m.PrimaryPart = mp
		m:SetAttribute("IsPbrMesh", true)
		template = m
		return
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local m = assets and assets:FindFirstChild("RadiationSanta")
	if m and m:IsA("Model") then
		template = m
		return
	end
	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(C.ModelAssetId)
	end)
	if ok and loaded then
		local found = loaded:FindFirstChildWhichIsA("Model", true)
		if found then
			found.Parent = nil
			template = found
		end
		loaded:Destroy()
	end
end)

type SantaLook = {
	boss: Model,
	skin: Model?,
	skinTry: number,
	parts: { [string]: { inst: BasePart, rel: CFrame } },
	crystals: { Part },
	sackGlow: PointLight?,
	flash: Highlight?,
	lastHp: number?,
	hitAt: number,
	hammer: BasePart?,
}

local looks: { [Model]: SantaLook } = {}

local function cloneSkin(rec: SantaLook)
	if rec.skin or os.clock() < rec.skinTry or not template then
		return
	end
	rec.skinTry = os.clock() + 1
	local clone = template:Clone()
	clone.Name = "SantaSkin"
	local scale = if template:GetAttribute("IsPbrMesh") then (C.PbrScale or 1.15) else (C.Scale or 2.2)
	clone:ScaleTo(scale)
	local pcf = clone:GetPivot()
	local _, sz = clone:GetBoundingBox()
	-- Record each segmented mesh part relative to bottom center of model
	local minY = math.huge
	for _, p in clone:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.CastShadow = true
			local bottom = p.Position.Y - p.Size.Y * 0.5
			if bottom < minY then
				minY = bottom
			end
		end
	end
	local footBase = CFrame.new(pcf.Position.X, minY, pcf.Position.Z) * pcf.Rotation
	for _, p in clone:GetDescendants() do
		if p:IsA("BasePart") then
			rec.parts[p.Name] = { inst = p, rel = footBase:ToObjectSpace(p.CFrame) }
		end
	end

	-- Subtle cold mist light on reactor_sack_geom (no blocky neon crystals)
	local sack = rec.parts.reactor_sack_geom
	if sack then
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(145, 225, 255)
		glow.Range = 20
		glow.Brightness = 1.4
		glow.Shadows = false
		glow.Parent = sack.inst
		rec.sackGlow = glow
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
			local core = Instance.new("SelectionBox")
			core.Color3 = FROST
			core.LineThickness = 0.12
			core.Adornee = gift
			core.Parent = gift
			gift.Parent = fxFolder
			local t0 = os.clock()
			local dur = 0.72
			while os.clock() - t0 < dur and gift.Parent do
				local a = math.clamp((os.clock() - t0) / dur, 0, 1)
				local p = from:Lerp(to + Vector3.new(0, 1.8, 0), a) + Vector3.new(0, math.sin(a * math.pi) * 18, 0)
				gift.CFrame = CFrame.new(p) * CFrame.Angles(a * 5, a * 7, 0)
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
		elseif a == "ToxicPop" and pos then
			Audio.Play("Splash", pos, 0.9)
			boomFx(pos, FROST, 20)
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
	if player:GetAttribute("InLobby") == true then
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
				parts = {},
				crystals = {},
				sackGlow = nil,
				flash = nil,
				lastHp = boss:GetAttribute("Health") :: number?,
				hitAt = -10,
			}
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
end

RunService.RenderStepped:Connect(function()
	scanBosses()
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero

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
			continue
		end

		local hp = boss:GetAttribute("Health") :: number?
		if typeof(hp) == "number" and typeof(rec.lastHp) == "number" and hp < rec.lastHp then
			rec.hitAt = t
		end
		rec.lastHp = hp

		if rec.flash then
			rec.flash.Enabled = (t - rec.hitAt) < 0.14
		end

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

		-- Procedural per-segment pose
		local leanX, twistY, breathY = 0, 0, math.sin(t * 2.4) * 0.16
		local rArmRot, lArmRot = CFrame.identity, CFrame.identity
		if state == "Won" then
			leanX = -0.35
			breathY = -1.8 + math.sin(t * 1.5) * 0.08
		elseif move == "SlamTell" then
			leanX = 0.18
			rArmRot = CFrame.Angles(math.rad(68), 0, 0)
		elseif move == "Slam" then
			leanX = -0.32
			rArmRot = CFrame.Angles(math.rad(-75), 0, 0)
		elseif move == "SpinTell" then
			rArmRot = CFrame.Angles(0, 0, math.rad(-45))
			lArmRot = CFrame.Angles(0, 0, math.rad(45))
		elseif move == "Spin" then
			twistY = t * 14
			rArmRot = CFrame.Angles(math.rad(-25), 0, math.rad(-60))
		elseif move == "Weak" then
			leanX = -0.45 -- bends forward so glowing Reactor Sack points right at attackers!
			breathY = -0.4 + math.sin(t * 7) * 0.15
		elseif move == "GiftTell" then
			lArmRot = CFrame.Angles(math.rad(48), 0, 0)
		end

		local rootCF = at * CFrame.new(0, breathY, 0) * CFrame.Angles(leanX, twistY, 0)
		local listP, listCF = {}, {}
		for name, item in rec.parts do
			local cf = rootCF * item.rel
			if name == "right_arm_geom" or name == "candy_hammer_geom" then
				cf = rootCF * item.rel * rArmRot
			elseif name == "left_arm_geom" then
				cf = rootCF * item.rel * lArmRot
			end
			table.insert(listP, item.inst)
			table.insert(listCF, cf)
		end
		workspace:BulkMoveTo(listP, listCF)
	end
end)
