--!strict
-- A little light at night (boss phone test 2026-12-12: nights are dark, good, "but it's too black"). Config.NIGHT_GLOW.
-- Nights stay dark; this only shows that things are there, on this screen (client display, no server cost):
--   * a dim, warm, short light round every player (you see your own hands and feet, and your crew),
--   * small soft glows on what is near: lights and fires (torches, lamps, the raft's lanterns), pick-ups (floating
--     debris, chests, sea loot, bottles, drops) and enemy eyes. The nearest NIGHT_GLOW.Max only, within Range.
--   * night cutscenes: a key light at what the shot looks at (CutsceneFocus) and a rim outline + light on each enemy
--     in front of the camera, so a saucer or a mimic reads clearly instead of a black shape.
-- Fades in and out with the lanterns (LOOK_LANTERN_ON / OFF).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local G = Config.NIGHT_GLOW
local player = Players.LocalPlayer
local TEXTURE = "rbxasset://textures/particles/smoke_main.dds" -- soft round puff (Swim / vents use it too)

-- 0 by day, 1 at night, eased in between (the lanterns' ramp)
local function nightFactor(): number
	local t = Lighting.ClockTime
	local on, off = Config.LOOK_LANTERN_ON, Config.LOOK_LANTERN_OFF
	if t >= on[2] or t < off[1] then
		return 1
	elseif t >= on[1] and t < on[2] then
		return (t - on[1]) / (on[2] - on[1])
	elseif t >= off[1] and t < off[2] then
		return 1 - (t - off[1]) / (off[2] - off[1])
	end
	return 0
end

-- Player lights ---------------------------------------------------------------------------------------------------
local function playerLight(char: Model?, f: number)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local l = root:FindFirstChild("NightGlowLight") :: PointLight?
	if not l then
		if f <= 0.01 then
			return
		end
		local nl = Instance.new("PointLight")
		nl.Name = "NightGlowLight"
		nl.Color = G.Player.Color
		nl.Range = G.Player.Range
		nl.Shadows = false
		nl.Parent = root
		l = nl
	end
	local pl = l :: PointLight
	pl.Brightness = G.Player.Brightness * f
	pl.Enabled = f > 0.01
end

-- Glows -----------------------------------------------------------------------------------------------------------
local function halo(parent: Instance, size: number, alpha: number, color: Color3): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "NightGlow"
	pe.Texture = TEXTURE
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new(size)
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, alpha),
		NumberSequenceKeypoint.new(0.7, alpha), NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(1.4, 1.8)
	pe.Rate = 2.5
	pe.Speed = NumberRange.new(0)
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-15, 15)
	pe.LockedToPart = true
	pe.Parent = parent
	return pe
end

-- lights and fires anywhere (kept up to date by events, never a full scan per frame)
local lights: { [Instance]: boolean } = {}
local function consider(d: Instance)
	if (d:IsA("PointLight") or d:IsA("Fire")) and d.Name ~= "NightGlowLight" and d.Name ~= "NightGlowRim" then
		local p = d.Parent
		if p and p:IsA("BasePart") and not (p.Parent and p.Parent:FindFirstChildOfClass("Humanoid")) then
			lights[d] = true
		end
	end
end
for _, d in workspace:GetDescendants() do
	consider(d)
end
workspace.DescendantAdded:Connect(consider)
workspace.DescendantRemoving:Connect(function(d)
	lights[d] = nil
end)

local PICKUP_FOLDERS = { "FloatingDebris", "Chests", "SeaLoot", "LootSpots", "TreasureBottles", "SupplyDrops", "DawnChests", "Loose" }
local ENEMY_FOLDERS = { "Mimics", "Mutants", "Iguanas", "Dogs", "NightHunters", "Aliens", "NeonBabies", "NeonBoss", "HoodBosses" }
local EYE_NAMES: { [string]: boolean } = { Eye = true, EyeL = true, EyeR = true, Eyes = true, EyeLens = true }

local function partOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	elseif inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

type Want = { part: BasePart, kind: string, color: Color3, d: number }
local glows: { [BasePart]: ParticleEmitter } = {}

local function gather(camPos: Vector3): { Want }
	local out: { Want } = {}
	local range = G.Range
	local function add(p: BasePart?, kind: string, color: Color3)
		if p and p:IsDescendantOf(workspace) then
			local d = (p.Position - camPos).Magnitude
			if d <= range then
				table.insert(out, { part = p, kind = kind, color = color, d = d })
			end
		end
	end
	for l in lights do
		local on = (l :: any).Enabled
		if on then
			local col = if l:IsA("Fire") then (l :: Fire).Color else (l :: PointLight).Color
			add(l.Parent :: BasePart, "Lamp", col)
		end
	end
	for _, name in PICKUP_FOLDERS do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, c in f:GetChildren() do
				add(partOf(c), "Pickup", G.Pickup.Color)
			end
		end
	end
	for _, name in ENEMY_FOLDERS do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, m in f:GetChildren() do
				local p0 = partOf(m)
				if p0 and (p0.Position - camPos).Magnitude <= range then
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") and EYE_NAMES[d.Name] then
							add(d, "Eye", G.Eye.Color)
						end
					end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.d < b.d
	end)
	return out
end

local function clearGlows()
	for p, pe in glows do
		pe:Destroy()
		glows[p] = nil
	end
end

local function refreshGlows(f: number)
	local cam = workspace.CurrentCamera
	if f < 0.4 or not cam then
		clearGlows()
		return
	end
	local keep: { [BasePart]: boolean } = {}
	local wants = gather(cam.CFrame.Position)
	for i = 1, math.min(#wants, G.Max) do
		local w = wants[i]
		keep[w.part] = true
		local pe = glows[w.part]
		if not pe or not pe.Parent then
			local style = G[w.kind]
			glows[w.part] = halo(w.part, style.Size, style.Alpha, w.color)
		end
	end
	for p, pe in glows do
		if not keep[p] or not p.Parent then
			pe:Destroy()
			glows[p] = nil
		end
	end
end

-- Night cutscenes: key light + enemy rims ---------------------------------------------------------------------------
local cutFolder: Folder? = nil
local keyPart: Part? = nil
local rims: { [Model]: { Highlight | PointLight } } = {}
local rimScanAt = 0

local function endCut()
	if cutFolder then
		cutFolder:Destroy()
		cutFolder = nil
	end
	keyPart = nil
	for _, list in rims do
		for _, x in list do
			x:Destroy()
		end
	end
	table.clear(rims)
end

local function nightCut(): boolean
	local grade = Lighting:FindFirstChild("CutsceneNight")
	return player:GetAttribute("InCutscene") ~= nil
		and (nightFactor() > 0.5 or (grade ~= nil and grade:IsA("ColorCorrectionEffect") and grade.Enabled))
end

local function enemyModels(): { Model }
	local list: { Model } = {}
	for _, name in ENEMY_FOLDERS do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, m in f:GetChildren() do
				if m:IsA("Model") then
					table.insert(list, m)
				end
			end
		end
	end
	for _, m in CollectionService:GetTagged("BossBar") do
		if m:IsA("Model") then
			table.insert(list, m)
		end
	end
	return list
end

local function updateRims(cam: Camera)
	local R = G.CutRim
	local camCF = cam.CFrame
	local scored: { { m: Model, p: BasePart, d: number } } = {}
	for _, m in enemyModels() do
		local p = partOf(m)
		if p then
			local off = p.Position - camCF.Position
			local d = off.Magnitude
			if d <= R.Reach and d > 0.1 and off.Unit:Dot(camCF.LookVector) > 0.3 then
				table.insert(scored, { m = m, p = p, d = d })
			end
		end
	end
	table.sort(scored, function(a, b)
		return a.d < b.d
	end)
	local keep: { [Model]: boolean } = {}
	for i = 1, math.min(#scored, R.Max) do
		local s = scored[i]
		keep[s.m] = true
		if not rims[s.m] then
			local hl = Instance.new("Highlight")
			hl.Name = "NightGlowRim"
			hl.Adornee = s.m
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.OutlineColor = R.Outline
			hl.OutlineTransparency = 0.15
			hl.FillColor = R.Color
			hl.FillTransparency = R.Fill
			hl.Parent = cutFolder
			local size = s.m:GetExtentsSize().Magnitude
			local pl = Instance.new("PointLight")
			pl.Name = "NightGlowRim"
			pl.Color = R.Color
			pl.Brightness = R.Brightness
			pl.Range = math.clamp(size * 1.2, 10, 60)
			pl.Shadows = false
			pl.Parent = s.p
			rims[s.m] = { hl, pl }
		end
	end
	for m, list in rims do
		if not keep[m] or not m.Parent then
			for _, x in list do
				x:Destroy()
			end
			rims[m] = nil
		end
	end
end

local function stepCut()
	local cam = workspace.CurrentCamera
	if not cam or not nightCut() then
		if cutFolder then
			endCut()
		end
		return
	end
	if not cutFolder then
		local f = Instance.new("Folder")
		f.Name = "NightCutLight"
		f.Parent = workspace
		cutFolder = f
		local k = Instance.new("Part")
		k.Name = "KeyLight"
		k.Anchored = true
		k.CanCollide = false
		k.CanQuery = false
		k.CanTouch = false
		k.Transparency = 1
		k.Size = Vector3.one
		k.Parent = f
		local pl = Instance.new("PointLight")
		pl.Name = "NightGlowRim"
		pl.Color = G.CutKey.Color
		pl.Brightness = G.CutKey.Brightness
		pl.Range = G.CutKey.Range
		pl.Shadows = false
		pl.Parent = k
		keyPart = k
	end
	local camCF = cam.CFrame
	local focusDist = player:GetAttribute("CutsceneFocus")
	local dist = if typeof(focusDist) == "number" then math.clamp(focusDist, 4, 400) else 25
	local focus = camCF.Position + camCF.LookVector * dist
	local toCam = camCF.Position - focus
	toCam = if toCam.Magnitude > 0.1 then toCam.Unit else Vector3.zero
	local kp = keyPart
	if kp then
		kp.CFrame = CFrame.new(focus + toCam * math.min(G.CutKey.Toward, dist * 0.6) + Vector3.new(0, G.CutKey.Up, 0))
	end
	local now = os.clock()
	if now >= rimScanAt then
		rimScanAt = now + 0.25
		updateRims(cam)
	end
end

-- Loops -------------------------------------------------------------------------------------------------------------
local scanAt = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < scanAt then
		return
	end
	scanAt = now + G.Scan
	local f = nightFactor()
	for _, p in Players:GetPlayers() do
		playerLight(p.Character, f)
	end
	refreshGlows(f)
end)
RunService:BindToRenderStep("NightCutLight", Enum.RenderPriority.Camera.Value + 3, stepCut)
