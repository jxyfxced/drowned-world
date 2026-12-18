--!strict
-- The update bosses on this screen (UpdateBossService; Config.UPDATE_BOSSES; story.md "The update bosses"). HELD:
-- does nothing unless UpdateBosses.On() (Studio: workspace attribute "UpdateBosses" = true turns it on while running).
-- Looks only: the server decides every move and hit.
--   * each boss's look: its Blender model (Config Look = BLENDER_MODELS key, after upload) or, until then, a stand-in
--     built from parts in its shape (gator, pelican, windmill turtle, octopus, cart heap, the tall keeper), moved to the
--     server's Home every frame (BulkMoveTo, drawn only within DRAW_RANGE); poses per Move (tell = rear up / shake,
--     Weak = slumped with the weak spot glowing, Death = the beaten pose; the Keeper shrinks back into old Walt and
--     his lantern turns warm yellow).
--   * the origin films' sets (Cutscenes "Origin<Id>", sets "UB_<Id>_1..4"): the animal before, the purple water,
--     the animal growing on screen with a roar and shake, the reveal. No words.
--   * sounds per move, the ink cloud (dark screen edge), the shove, the loot pop.
-- Hit = V, the mobile Hit button (HudBus "UpdateBossHit" from MobileHud) or a click / tap on the glowing weak spot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UpdateBosses = require(Shared:WaitForChild("UpdateBosses"))

local U = (Config :: any).UPDATE_BOSSES
if not U then
	return
end
if not UpdateBosses.On() then
	if not RunService:IsStudio() then
		return
	end
	repeat
		workspace:GetAttributeChangedSignal(U.TestAttribute):Wait()
	until UpdateBosses.On()
end

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local ItemPop = require(script.Parent:WaitForChild("ItemPop")) :: any
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin")) :: any
local CutsceneSets = require(script.Parent:WaitForChild("CutsceneSets")) :: any

local player = Players.LocalPlayer
local V = Vector3.new
local C3 = Color3.fromRGB
local DRAW_RANGE = 650
local HOLLOW = C3(150, 70, 230)

-- Stand-in shapes -------------------------------------------------------------------------------------------------------

local function piece(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Each shape: parts placed in boss space (feet at y 0, front = -Z), scaled by s. Returns { part -> offset }.
local SHAPES: { [string]: (Model, number) -> () } = {
	Gulp = function(m, s)
		local hide, belly = C3(56, 60, 52), C3(196, 186, 160)
		piece(m, "Torso", V(8, 4, 15) * s, CFrame.new(0, 4.0 * s, 0), hide, Enum.Material.Slate)
		piece(m, "Belly", V(7, 1.1, 13) * s, CFrame.new(0, 2.2 * s, 0), belly, Enum.Material.SmoothPlastic)
		piece(m, "Head", V(5, 2.6, 5) * s, CFrame.new(0, 4.2 * s, -9.5 * s), hide, Enum.Material.Slate)
		piece(m, "Snout", V(4, 1.6, 6) * s, CFrame.new(0, 3.6 * s, -14.5 * s), hide, Enum.Material.Slate)
		piece(m, "Jaw", V(3.8, 0.9, 6) * s, CFrame.new(0, 2.5 * s, -14 * s), belly, Enum.Material.SmoothPlastic)
		for i = 1, 4 do
			piece(m, "Tail", V((5 - i) * 1.4, (4 - i * 0.6), 4.5) * s, CFrame.new(0, (3.8 - i * 0.35) * s, (7 + i * 4.2) * s), hide, Enum.Material.Slate)
		end
		for _, x in { -1, 1 } do
			piece(m, "Eye", V(0.9, 0.9, 0.9) * s, CFrame.new(x * 1.4 * s, 5.6 * s, -10.5 * s), C3(230, 210, 60), Enum.Material.Neon, Enum.PartType.Ball)
			for _, z in { -5, 5 } do
				piece(m, "Leg", V(2.0, 3.2, 2.4) * s, CFrame.new(x * 4.6 * s, 1.6 * s, z * s), hide, Enum.Material.Slate)
				piece(m, "Foot", V(2.4, 0.6, 2.8) * s, CFrame.new(x * 4.8 * s, 0.3 * s, (z - 0.4) * s), hide, Enum.Material.Slate)
			end
		end
		for i = -3, 3 do -- the keeled back plates
			piece(m, "Plate", V(1, 0.8, 1.6) * s, CFrame.new((i % 2) * 1.5 * s - 0.75 * s, 6.3 * s, i * 2 * s), C3(80, 84, 74), Enum.Material.Slate)
		end
	end,
	Pelly = function(m, s)
		local brown, white = C3(120, 96, 74), C3(240, 236, 220)
		piece(m, "Body", V(9, 8, 12) * s, CFrame.new(0, 7.6 * s, 0), brown, Enum.Material.Fabric, Enum.PartType.Ball)
		piece(m, "Neck", V(2.4, 6, 2.4) * s, CFrame.new(0, 12.6 * s, -4 * s) * CFrame.Angles(math.rad(-20), 0, 0), white, Enum.Material.Fabric)
		piece(m, "Head", V(3.4, 3, 4) * s, CFrame.new(0, 15.8 * s, -5.6 * s), white, Enum.Material.Fabric, Enum.PartType.Ball)
		piece(m, "Beak", V(1.4, 1, 9) * s, CFrame.new(0, 15.4 * s, -10.5 * s), C3(230, 170, 80))
		piece(m, "Pouch", V(1.6, 2.4, 7) * s, CFrame.new(0, 13.8 * s, -9.5 * s), C3(210, 140, 110))
		for _, x in { -1, 1 } do
			piece(m, "Wing", V(12, 0.8, 7) * s, CFrame.new(x * 9 * s, 9.6 * s, 1 * s) * CFrame.Angles(0, 0, x * math.rad(-12)), brown, Enum.Material.Fabric)
			piece(m, "Leg", V(1.1, 4.6, 1.1) * s, CFrame.new(x * 2.1 * s, 2.3 * s, 0), C3(60, 60, 60))
			piece(m, "Foot", V(2.2, 0.4, 2.8) * s, CFrame.new(x * 2.1 * s, 0.2 * s, -0.7 * s), C3(74, 70, 66))
			piece(m, "Eye", V(0.6, 0.6, 0.6) * s, CFrame.new(x * 1.5 * s, 16.4 * s, -6.6 * s), C3(250, 230, 120), Enum.Material.Neon, Enum.PartType.Ball)
		end
	end,
	PuttPutt = function(m, s)
		local shell, skin = C3(84, 80, 58), C3(90, 96, 70)
		piece(m, "Shell", V(16, 8, 18) * s, CFrame.new(0, 6.8 * s, 0), shell, Enum.Material.Slate, Enum.PartType.Ball)
		piece(m, "Head", V(5, 4, 6) * s, CFrame.new(0, 4.8 * s, -10.5 * s), skin, Enum.Material.Slate)
		piece(m, "Beak", V(3, 1.4, 2) * s, CFrame.new(0, 4.4 * s, -13.8 * s), C3(60, 56, 44))
		piece(m, "Tongue", V(0.8, 0.5, 1.6) * s, CFrame.new(0, 3.8 * s, -13.6 * s), C3(250, 120, 150), Enum.Material.Neon)
		piece(m, "Mill", V(5, 9, 5) * s, CFrame.new(0, 13.8 * s, 0), C3(200, 60, 50), Enum.Material.WoodPlanks)
		piece(m, "MillRoof", V(6, 3, 6) * s, CFrame.new(0, 19.3 * s, 0), C3(90, 60, 40), Enum.Material.WoodPlanks)
		for i = 0, 3 do
			local p = piece(m, "Sail", V(1.4, 9, 0.3) * s, CFrame.new(0, 15.8 * s, -2.8 * s) * CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0, 4.5 * s, 0), C3(245, 240, 225), Enum.Material.Wood)
			p:SetAttribute("Sail", i)
		end
		for _, x in { -1, 1 } do
			for _, z in { -5.2, 5.2 } do
				piece(m, "Leg", V(3.0, 4.2, 3.2) * s, CFrame.new(x * 6.5 * s, 2.1 * s, z * s), skin, Enum.Material.Slate)
				piece(m, "Foot", V(3.4, 0.7, 3.8) * s, CFrame.new(x * 6.6 * s, 0.35 * s, (z - 0.3) * s), C3(74, 78, 58), Enum.Material.Slate)
			end
			piece(m, "Eye", V(0.7, 0.7, 0.7) * s, CFrame.new(x * 1.8 * s, 6.2 * s, -12.5 * s), C3(240, 200, 60), Enum.Material.Neon, Enum.PartType.Ball)
		end
	end,
	BigRed = function(m, s)
		local red = C3(200, 56, 48)
		piece(m, "Head", V(9, 10, 9) * s, CFrame.new(0, 9.5 * s, 2 * s), red, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for i = 0, 7 do
			local a = i / 8 * 2 * math.pi
			for k = 0, 3 do
				local h = (1.8 - k * 0.32) * s
				local y = math.max(h * 0.5, (4.2 - k * 1.2) * s)
				piece(m, "Arm", V(1.8 - k * 0.32, 1.8 - k * 0.32, 3.4) * s, CFrame.new(0, y, 2 * s) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -(4 + k * 3) * s), red, Enum.Material.SmoothPlastic)
			end
		end
		for _, x in { -1, 1 } do
			piece(m, "Eye", V(2, 2, 1) * s, CFrame.new(x * 2.6 * s, 8.5 * s, -2 * s), C3(250, 220, 90), Enum.Material.Neon, Enum.PartType.Ball)
		end
	end,
	Cartzilla = function(m, s)
		-- Remade Shopping-Cart Crustacean Colossus: four heavy caster-wheel legs, arched steel ribcage around teal core, CART RETURN jaw visor & twin pincer arms!
		for _, x in { -1, 1 } do
			for _, z in { -1.8, 1.8 } do
				piece(m, "LegStrut", V(0.95, 4.6, 0.95) * s, CFrame.new(x * 3.4 * s, 3.0 * s, z * s) * CFrame.Angles(z * 0.14, 0, -x * 0.18), C3(168, 174, 182), Enum.Material.Metal)
				local wh = piece(m, "Wheel", V(0.8, 2.2, 2.2) * s, CFrame.new(x * 3.6 * s, 1.1 * s, z * s), C3(36, 38, 42), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
				wh.CFrame = CFrame.new(x * 3.6 * s, 1.1 * s, z * s) * CFrame.Angles(0, 0, math.pi * 0.5)
			end
			-- Articulated shoulder hubs, forearms & snapping crusher pincers
			piece(m, "ShoulderHub", V(1.6, 2.6, 2.6) * s, CFrame.new(x * 4.6 * s, 11.2 * s, -0.3 * s), C3(132, 138, 148), Enum.Material.Metal, Enum.PartType.Cylinder)
			piece(m, "ForearmCage", V(1.8, 4.8, 2.0) * s, CFrame.new(x * 5.8 * s, 7.6 * s, -1.2 * s) * CFrame.Angles(0.28, 0, x * 0.12), C3(182, 188, 196), Enum.Material.DiamondPlate)
			piece(m, "RedGrip", V(0.4, 3.0, 0.4) * s, CFrame.new(x * 6.9 * s, 7.2 * s, -1.6 * s) * CFrame.Angles(0.35, 0, x * 0.2), C3(212, 42, 42), Enum.Material.SmoothPlastic)
			piece(m, "ClawJaw", V(2.0, 2.4, 3.0) * s, CFrame.new(x * 6.0 * s, 4.2 * s, -2.6 * s) * CFrame.Angles(0.35, 0, 0), C3(144, 148, 156), Enum.Material.CorrodedMetal)
		end
		-- Bent wire-ribbed carapace around glowing ocean-teal monster core
		for i = 1, 5 do
			local rz = (5.8 + i * 1.4) * s
			piece(m, "RibCage", V(7.6, 0.45, 5.2) * s, CFrame.new(0, rz, 0.4 * s) * CFrame.Angles(0.08 * i, 0, 0), C3(174, 180, 188), Enum.Material.Metal)
		end
		piece(m, "BackShell", V(7.0, 8.6, 2.6) * s, CFrame.new(0, 10.6 * s, 2.6 * s) * CFrame.Angles(-0.22, 0, 0), C3(166, 172, 180), Enum.Material.DiamondPlate)
		piece(m, "PushHandle", V(6.6, 0.55, 0.55) * s, CFrame.new(0, 15.6 * s, 1.8 * s), C3(210, 42, 42), Enum.Material.SmoothPlastic)
		piece(m, "Mouth", V(6.8, 2.0, 0.9) * s, CFrame.new(0, 13.4 * s, -4.1 * s) * CFrame.Angles(-0.2, 0, 0), C3(198, 42, 42), Enum.Material.Metal)
		for _, x in { -1, 1 } do
			piece(m, "Eye", V(1.1, 1.1, 0.6) * s, CFrame.new(x * 1.4 * s, 12.1 * s, -4.4 * s), C3(64, 232, 224), Enum.Material.Neon, Enum.PartType.Ball)
		end
		piece(m, "Core", V(4.2, 4.8, 3.6) * s, CFrame.new(0, 8.8 * s, -0.4 * s), C3(48, 224, 214), Enum.Material.Neon, Enum.PartType.Ball)
	end,
	Keeper = function(m, s)
		local coat, skin = C3(52, 70, 90), C3(120, 150, 130)
		for _, x in { -1, 1 } do
			piece(m, "Leg", V(1.3, 5.2, 1.3) * s, CFrame.new(x * 0.95 * s, 2.6 * s, 0), C3(40, 40, 46))
			piece(m, "Boot", V(1.6, 0.9, 2.3) * s, CFrame.new(x * 0.95 * s, 0.45 * s, -0.35 * s), C3(28, 30, 34), Enum.Material.Leather)
			piece(m, "Arm", V(1, 6, 1) * s, CFrame.new(x * 2.6 * s, 7.8 * s, 0) * CFrame.Angles(0, 0, x * 0.15), coat, Enum.Material.Fabric)
			piece(m, "Eye", V(0.6, 0.6, 0.3) * s, CFrame.new(x * 0.5 * s, 11.8 * s, -1.05 * s), C3(220, 170, 255), Enum.Material.Neon, Enum.PartType.Ball)
		end
		piece(m, "Coat", V(4, 6, 2.4) * s, CFrame.new(0, 8.0 * s, 0), coat, Enum.Material.Fabric)
		piece(m, "Head", V(2, 2.4, 2) * s, CFrame.new(0, 11.8 * s, 0), skin, Enum.Material.SmoothPlastic)
		piece(m, "Cap", V(2.4, 0.7, 2.4) * s, CFrame.new(0, 13.2 * s, 0), C3(30, 34, 50), Enum.Material.Fabric)
		piece(m, "Lantern", V(1.2, 1.6, 1.2) * s, CFrame.new(2.8 * s, 4.4 * s, -0.4 * s), HOLLOW, Enum.Material.Neon)
	end,
}

-- Builds the stand-in at scale s into a Model; returns it and each part's rest offset normalized so minY == 0.
local function standIn(id: string, s: number): (Model, { [BasePart]: CFrame })
	local m = Instance.new("Model")
	m.Name = id .. "Look"
	local fn = SHAPES[id]
	if fn then
		fn(m, s)
	end
	local minY = 0
	if #m:GetChildren() > 0 then
		local bbCF, bbSize = m:GetBoundingBox()
		minY = bbCF.Position.Y - bbSize.Y * 0.5
	end
	local lift = Vector3.new(0, -minY, 0)
	local rest = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.CFrame += lift
			rest[p] = p.CFrame
		end
	end
	return m, rest
end

local function pose(rest: { [BasePart]: CFrame }, at: CFrame, parts: { BasePart }, cfs: { CFrame }, extra: ((BasePart, CFrame) -> CFrame)?)
	for p, off in rest do
		table.insert(parts, p)
		table.insert(cfs, if extra then extra(p, at * off) else at * off)
	end
end

-- Origin film sets ---------------------------------------------------------------------------------------------------

local function after(c: any, t: number, fn: () -> ())
	task.delay(t, function()
		if c.folder.Parent then
			fn()
		end
	end)
end

-- Full-scale cave-lair origin & awakening cinematics (no small-to-big scaling gag).
local function spawnCutsceneBoss(folder: Instance, id: string, baseCF: CFrame, glowColor: Color3)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local bm = assets and assets:FindFirstChild("BlenderModels")
	local tpl = bm and bm:FindFirstChild(id)
	if tpl and tpl:IsA("Model") then
		local clone = tpl:Clone()
		for _, d in clone:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		clone:PivotTo(baseCF)
		clone.Parent = folder
		return
	end
	local m, rest = standIn(id, 1.0)
	m.Parent = folder
	local parts, cfs = {}, {}
	pose(rest, baseCF, parts, cfs)
	workspace:BulkMoveTo(parts, cfs)
	for p in rest do
		if p.Name == "Eye" or p.Name == "Lantern" or p.Name == "Core" then
			p.Color = glowColor
		end
	end
end

for id in U.Bosses do
	-- 1: player enters the cave mouth with a warm torch; the full-scale boss lurks ahead in the cavern
	CutsceneSets.Add("UB_" .. id .. "_1", function(c: any)
		local base = CFrame.lookAt(c.at, c.at + c.anchor.LookVector)
		spawnCutsceneBoss(c.folder, id, base * CFrame.new(0, 0, 10), C3(255, 210, 120))
		local torch = piece(c.folder, "ExplorerTorch", V(0.7, 3.6, 0.7), base * CFrame.new(-4, 2.2, -18), C3(110, 72, 42), Enum.Material.Wood)
		local flame = piece(c.folder, "TorchFlame", V(1.1, 1.1, 1.1), torch.CFrame * CFrame.new(0, 2.1, 0), C3(255, 184, 88), Enum.Material.Neon, Enum.PartType.Ball)
		local light = Instance.new("PointLight")
		light.Color = C3(255, 184, 88)
		light.Range = 36
		light.Brightness = 2.2
		light.Parent = flame
		Audio.Play("Thunder", c.at)
	end)
	-- 2: the full-scale boss spots the intruder and turns toward the cave entrance
	CutsceneSets.Add("UB_" .. id .. "_2", function(c: any)
		local base = CFrame.lookAt(c.at, c.at + c.anchor.LookVector)
		spawnCutsceneBoss(c.folder, id, base * CFrame.new(0, 0, 6), HOLLOW)
		local light = Instance.new("PointLight")
		light.Color = HOLLOW
		light.Range = 34
		light.Brightness = 2.6
		light.Parent = piece(c.folder, "EyeGlint", V(0.6, 0.6, 0.6), base * CFrame.new(0, 8, -2), HOLLOW, Enum.Material.Neon)
		Audio.Play("Splash", c.at, 0.75)
	end)
	-- 3: full-scale boss lunges out of the cave shadows (no small-to-big scaling!)
	CutsceneSets.Add("UB_" .. id .. "_3", function(c: any)
		local base = CFrame.lookAt(c.at, c.at + c.anchor.LookVector)
		spawnCutsceneBoss(c.folder, id, base * CFrame.new(0, 0, 6), HOLLOW)
		local light = Instance.new("PointLight")
		light.Color = HOLLOW
		light.Range = 42
		light.Brightness = 2.6
		light.Parent = piece(c.folder, "ShadowLight", V(0.5, 0.5, 0.5), base * CFrame.new(0, 7, -4), HOLLOW, Enum.Material.Neon)
		after(c, c.seconds * 0.35, function()
			Audio.Play("BossRoar", c.at, 0.9)
		end)
	end)
	-- 4: full-scale boss reveal in its cave shrine
	CutsceneSets.Add("UB_" .. id .. "_4", function(c: any)
		local base = CFrame.lookAt(c.at, c.at + c.anchor.LookVector)
		spawnCutsceneBoss(c.folder, id, base, HOLLOW)
		after(c, 0.6, function()
			Audio.Play("BossRoar", c.at, 0.65)
		end)
	end)
end

-- Looks in the game ---------------------------------------------------------------------------------------------------

type Look = {
	model: Model,
	anchor: Part,
	rest: { [BasePart]: CFrame },
	weakGlow: BasePart?,
	id: string,
	scale: number,
	skin: any?,
	skinBottomOffset: number,
	skinTry: number,
	lastPos: Vector3?,
	speed: number,
}
local looks: { [Model]: Look } = {}
local lookFolder = Instance.new("Folder")
lookFolder.Name = "UpdateBossLooks"
lookFolder.Parent = workspace

local function str(m: Instance, name: string): string
	local v = m:GetAttribute(name)
	return if typeof(v) == "string" then v else ""
end

local function myRoot(): BasePart?
	local ch = player.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function track(m: Instance)
	if not (m:IsA("Model") and m.Name == "Boss") or looks[m] then
		return
	end
	local id = str(m, "BossId")
	if id == "" or not U.Bosses[id] then
		return
	end
	local scaleAttr = m:GetAttribute("BossScale")
	local scale = if typeof(scaleAttr) == "number" and scaleAttr > 0 then scaleAttr else UpdateBosses.BOSS_SCALE
	local model, rest = standIn(id, scale)
	local raftName = m:GetAttribute("RaftName")
	if typeof(raftName) == "string" then
		model:SetAttribute("RaftName", raftName)
		model:SetAttribute("BossFightRaft", raftName)
	end
	local anchor = piece(model, "SkinAnchor", V(1, 1, 1), CFrame.new(), C3(255, 255, 255))
	anchor.Transparency = 1
	local glow = piece(model, "WeakGlow", V(1, 1, 1), CFrame.new(), C3(255, 190, 120), Enum.Material.Neon, Enum.PartType.Ball)
	glow.Transparency = 1
	looks[m] = {
		model = model,
		anchor = anchor,
		rest = rest,
		weakGlow = glow,
		id = id,
		scale = scale,
		skin = nil,
		skinBottomOffset = 0,
		skinTry = 0,
		lastPos = nil,
		speed = 0,
	}
end

local function trySkin(look: Look, m: Model, now: number)
	local key = U.Bosses[look.id].Look
	if look.skin or not key or now < look.skinTry then
		return
	end
	look.skinTry = now + 2
	local models = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = models and models:FindFirstChild(key)
	if not (t and t:IsA("Model")) then
		return
	end
	local _, size = t:GetBoundingBox()
	if size.X <= 0 or size.Y <= 0 or size.Z <= 0 then
		return
	end
	-- Weld the scaled Blender skin onto our client-only anchored SkinAnchor (never onto the server Body part),
	-- snap welded parts into anchor space immediately so GetBoundingBox() isn't skewed by the template's saved Y,
	-- then measure the exact scaled bounding-box bottom offset so feet rest cleanly ON TOP of the lair floor.
	local cf = look.anchor.CFrame
	local ok, skin = pcall(BlenderSkin.Attach, key, look.anchor, cf, cf, size * look.scale, nil)
	if ok and skin and skin.model then
		skin.model.Parent = look.model
		for _, d in skin.model:GetDescendants() do
			if d:IsA("BasePart") then
				local w = d:FindFirstChildOfClass("Weld")
				if w and w.Part0 == look.anchor then
					d.CFrame = cf * w.C0
				end
			end
		end
		local bbCF, bbSize = skin.model:GetBoundingBox()
		local pivotY = cf.Position.Y
		look.skinBottomOffset = math.max(bbSize.Y * 0.5, pivotY - (bbCF.Position.Y - bbSize.Y * 0.5))
		look.skin = skin
		local hasVisiblePart = false
		for _, d in skin.model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.95 and d.Size.Magnitude > 0.5 then
				if not d:IsA("MeshPart") or d.MeshId ~= "" then
					hasVisiblePart = true
					break
				end
			end
		end
		if hasVisiblePart then
			for p in look.rest do
				p.Transparency = 1
			end
		end
	end
end

local function watchRoot(root: Instance)
	local function scanLair(lair: Instance)
		for _, c in lair:GetChildren() do
			track(c)
		end
		lair.ChildAdded:Connect(track)
	end
	local function scanRaft(f: Instance)
		for _, lair in f:GetChildren() do
			scanLair(lair)
		end
		f.ChildAdded:Connect(scanLair)
	end
	for _, f in root:GetChildren() do
		scanRaft(f)
	end
	root.ChildAdded:Connect(scanRaft)
end
task.spawn(function()
	watchRoot(workspace:WaitForChild("UpdateBosses"))
end)

local inkUntil = 0
local ink = Instance.new("ScreenGui")
ink.Name = "UpdateBossInk"
ink.IgnoreGuiInset = true
ink.ResetOnSpawn = false
local inkFrame = Instance.new("Frame")
inkFrame.BorderSizePixel = 0
inkFrame.Size = UDim2.fromScale(1, 1)
inkFrame.BackgroundColor3 = C3(10, 6, 20)
inkFrame.BackgroundTransparency = 1
inkFrame.Parent = ink
ink.Parent = player:WaitForChild("PlayerGui")

local parts: { BasePart } = {}
local cfs: { CFrame } = {}
local driveParams: { speed: number, attackAt: number?, hitAt: number? } = { speed = 0 }
RunService.RenderStepped:Connect(function(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	table.clear(parts)
	table.clear(cfs)
	for m, look in looks do
		if not m.Parent then
			look.model:Destroy()
			looks[m] = nil
			continue
		end
		local home = m:GetAttribute("Home")
		local drawn = typeof(home) == "CFrame" and (home.Position - cam.CFrame.Position).Magnitude <= DRAW_RANGE
			and m:GetAttribute("Origin") ~= true
		look.model.Parent = if drawn then lookFolder else nil
		if not drawn or typeof(home) ~= "CFrame" then
			continue
		end
		trySkin(look, m, now)
		local floorAttr = m:GetAttribute("FloorTopY")
		local floorTopY = if typeof(floorAttr) == "number" then floorAttr else (home.Position.Y - UpdateBosses.GROUND_CLEARANCE)
		local baseY = math.max(home.Position.Y, floorTopY + UpdateBosses.GROUND_CLEARANCE)
		local groundedHome = CFrame.new(home.Position.X, baseY, home.Position.Z) * home.Rotation
		-- Track horizontal movement speed for BoneRig / walk animation
		local curPos = groundedHome.Position
		if look.lastPos then
			local dv = Vector3.new(curPos.X - (look.lastPos :: Vector3).X, 0, curPos.Z - (look.lastPos :: Vector3).Z)
			local spd = dv.Magnitude / math.max(dt, 1 / 240)
			if spd > 200 then
				spd = 0
			end
			look.speed += (spd - look.speed) * math.min(1, dt * 6)
		end
		look.lastPos = curPos

		local move = str(m, "Move")
		local state = str(m, "State")
		local t = serverNow - ((m:GetAttribute("MoveAt") :: number?) or 0)
		local at = groundedHome
		local extraLift = 0
		if string.sub(move, -4) == "Tell" then -- the tell: rears up and shivers (never dips below floor)
			extraLift = 0.6
			at = groundedHome * CFrame.new(0, extraLift, 0) * CFrame.Angles(math.rad(-6), math.sin(now * 30) * 0.02, 0)
		elseif move == "Weak" then
			extraLift = 0.25
			at = groundedHome * CFrame.new(0, extraLift, 0) * CFrame.Angles(math.rad(4), 0, math.rad(6))
		elseif move == "Death" or state == "Won" then
			if look.id == "Keeper" then
				at = groundedHome -- shrinks back into Walt below
			else
				extraLift = 0.35
				at = groundedHome * CFrame.new(0, extraLift, 0) * CFrame.Angles(0, 0, math.rad(10))
			end
		elseif move == "Roar" then
			at = groundedHome * CFrame.Angles(math.rad(-8) * math.abs(math.sin(now * 3)), 0, 0)
		end
		local spin = (move == "SailSpin" and t) or 0
		local keeperSmall = look.id == "Keeper" and (move == "Death" or state == "Won")
		local playerRoot = myRoot()
		local lookYaw = 0
		if playerRoot and state ~= "Won" and move ~= "Death" then
			local toPlayer = (playerRoot.Position - groundedHome.Position) * Vector3.new(1, 0, 1)
			if toPlayer.Magnitude > 0.5 then
				local worldYaw = math.atan2(-toPlayer.X, -toPlayer.Z)
				local _, bodyYaw = groundedHome:ToOrientation()
				lookYaw = math.clamp(((worldYaw - bodyYaw + math.pi) % (2 * math.pi)) - math.pi, -0.75, 0.75)
			end
		end
		local walkAmp = math.min(1, look.speed / 12)
		local breathe = math.sin(now * 2.4) * 0.04
		pose(look.rest, at, parts, cfs, function(p: BasePart, cf: CFrame): CFrame
			if spin > 0 and p:GetAttribute("Sail") ~= nil then
				local hub = at * CFrame.new(0, 15.8 * look.scale, -2.8 * look.scale)
				return hub * CFrame.Angles(0, 0, spin * 9) * hub:ToObjectSpace(cf)
			end
			if keeperSmall then
				local rel = at:ToObjectSpace(cf)
				return at * CFrame.new(rel.Position * 0.55) * rel.Rotation
			end
			local n = p.Name
			if n == "Head" or n == "Skull" or n == "Eye" or n == "EyeL" or n == "EyeR" or n == "Pupil" then
				return cf * CFrame.Angles(breathe * 0.6, lookYaw, 0)
			elseif n:find("Arm") or n:find("Wing") or n:find("Club") or n:find("Claw") or n:find("Tentacle") then
				local side = if n:find("L") then 1 else -1
				return cf * CFrame.Angles(math.sin(now * 6.5) * (0.14 + 0.25 * walkAmp) * side, breathe * side, math.cos(now * 3.2) * 0.08 * side)
			elseif n:find("Leg") or n:find("Foot") or n:find("Wheel") then
				local side = if n:find("L") then 1 else -1
				return cf * CFrame.Angles(math.sin(now * 7.5) * 0.32 * walkAmp * side, 0, 0)
			elseif n:find("Tail") or n:find("Jaw") then
				return cf * CFrame.Angles(math.sin(now * 4.5) * 0.12, math.sin(now * 3.4) * 0.22, 0)
			end
			return cf
		end)
		if keeperSmall then
			for p in look.rest do
				if p.Name == "Eye" then
					p.Color = C3(60, 50, 40)
				elseif p.Name == "Lantern" then
					p.Color = C3(255, 220, 120)
				elseif p.Name == "Barnacle" then
					p.Transparency = 1
				end
			end
		end
		local weak = m:FindFirstChild("Weak")
		if look.weakGlow and weak and weak:IsA("BasePart") then
			local open = weak:GetAttribute("Open") == true
			look.weakGlow.Size = weak.Size
			look.weakGlow.Transparency = if open then 0.25 + 0.2 * math.sin(now * 8) else 1
			table.insert(parts, look.weakGlow)
			table.insert(cfs, weak.CFrame)
		end
		if look.skin and look.skin.model then
			local anchorCF = UpdateBosses.GroundedCFrame(at, floorTopY, look.skinBottomOffset, UpdateBosses.GROUND_CLEARANCE + extraLift)
			look.anchor.CFrame = anchorCF
			local boneState = if move == "Death" or state == "Won" then "Beaten"
				elseif string.sub(move, -4) == "Tell" or move == "Roar" then "Tell"
				elseif move ~= "" and move ~= "Idle" and move ~= "Weak" then "Attack"
				elseif look.speed > 0.8 then "Walk"
				else "Idle"
			driveParams.speed = look.speed
			driveParams.lookYaw = math.deg(lookYaw)
			BlenderSkin.Drive(look.skin, boneState, now, driveParams, anchorCF)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	inkFrame.BackgroundTransparency = if now < inkUntil then 0.35 else math.min(1, inkFrame.BackgroundTransparency + 0.03)
end)

-- Hitting ---------------------------------------------------------------------------------------------------------------

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("UpdateBoss") :: RemoteEvent

local function tryHit(): boolean
	local r = myRoot()
	if not r then
		return false
	end
	local best: string? = nil
	local bestD = math.huge
	for m, look in looks do
		local body = m:FindFirstChild("Body")
		if body and body:IsA("BasePart") and str(m, "State") == "Fight" then
			local d = (body.Position - r.Position).Magnitude - body.Size.Magnitude / 2
			if d < U.HitRange + 2 and d < bestD then
				best, bestD = look.id, d
			end
		end
	end
	if best then
		remote:FireServer("Hit", best)
		return true
	end
	return false
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		tryHit()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local cam = workspace.CurrentCamera
		for m in looks do
			local weak = m:FindFirstChild("Weak")
			if cam and weak and weak:IsA("BasePart") and weak:GetAttribute("Open") == true then
				local s, on = cam:WorldToViewportPoint(weak.Position)
				if on and (Vector2.new(s.X, s.Y) - Vector2.new(input.Position.X, input.Position.Y)).Magnitude < 90 then
					tryHit()
					return
				end
			end
		end
	end
end)

HudBus.RegisterAction("UpdateBossHit", function(down: boolean)
	if down then
		tryHit()
	end
end)

-- Server cues -----------------------------------------------------------------------------------------------------------

local SOUNDS: { [string]: { string | number } } = {
	Weak = { "WeakSpotOpen", 1 }, Angry = { "BossRoar", 0.9 }, Beaten = { "BossBeaten", 1 }, Bonk = { "HitMetal", 0.8 },
	WaveMaker = { "Splash", 0.6 }, SlideRush = { "BossRoar", 1.1 }, RollSnap = { "BossImpact", 1 },
	DiveBomb = { "Splash", 0.8 }, PouchScoop = { "Splash", 1.2 }, WingGust = { "Creak", 1.4 },
	Snap = { "BossImpact", 0.9 }, SailSpin = { "Creak", 0.7 }, BallBurp = { "BossImpact", 1.4 },
	HoseLash = { "BossImpact", 1.1 }, LadderSlam = { "HitMetal", 0.6 }, InkCloud = { "Splash", 0.5 },
	CartStampede = { "HitMetal", 1.2 }, CorralCrush = { "HitMetal", 0.7 }, PriceGun = { "BossImpact", 1.6 },
	LampSweep = { "WeakSpotOpen", 0.6 }, FogHorn = { "Horn", 0.5 }, Lantern = { "BossImpact", 1.2 },
}

remote.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Push" and typeof(a) == "Vector3" then
		local r = if Config.PLAYER_KNOCKBACK then myRoot() else nil -- hits never push you (Config.PLAYER_KNOCKBACK)
		if r then
			r.AssemblyLinearVelocity = a
		end
	elseif action == "Fx" and typeof(a) == "string" then
		local at = if typeof(b) == "Vector3" then b else nil
		local snd = SOUNDS[a]
		if snd then
			Audio.Play(snd[1] :: string, at, snd[2] :: number)
		elseif string.sub(a, -4) == "Tell" then
			Audio.Play("BossRoar", at, 1.3)
		end
		if a == "InkCloud" then
			inkUntil = os.clock() + 3
		end
	elseif action == "Won" and typeof(a) == "table" and typeof(b) == "Vector3" then
		Audio.Play("Coin", b)
		local i = 0
		for item, n in a do
			if typeof(item) == "string" and typeof(n) == "number" then
				i += 1
				local at = b + V(math.cos(i * 1.9) * 2.5, i * 0.4, math.sin(i * 1.9) * 2.5)
				task.delay(i * 0.25, function()
					ItemPop.Show(item, at, n)
				end)
			end
		end
	end
end)
