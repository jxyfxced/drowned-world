--!strict
-- TrophyLook (B-AI): the boss trophies' looks (Config.BOSS_TROPHY). RaftService builds one on a floor:
--
--   TrophyLook.Build(kind, folder, base, stars)   -- base = CFrame on the floor's top, -Z = the way it faces
--   TrophyLook.SetStars(folder, stars)            -- redraws the gold stars on the plate (★★/★★★ rematch wins)
--
-- A wooden plinth with a gold plate on the front and the boss's piece on top: Shellback's red claw with its glowing
-- joint, Big Sal's red valve wheel on a rusty pipe, a little green Iggy statue with a gold crown. Built from parts
-- (placeholder art, docs/art-needed.md). Look only: no collision, no touch, no camera bump.

local Config = require(script.Parent:WaitForChild("Config"))

local TrophyLook = {}

local function part(folder: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = size.Magnitude > 1.5
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local SHELL = Color3.fromRGB(205, 62, 42)
local SHELL_DARK = Color3.fromRGB(120, 30, 25)
local GLOW = Color3.fromRGB(255, 150, 40)
local RUST = Color3.fromRGB(130, 90, 70)
local VALVE = Color3.fromRGB(215, 40, 35)
local IGGY = Color3.fromRGB(80, 170, 70)
local IGGY_DARK = Color3.fromRGB(50, 120, 50)
local SPINE = Color3.fromRGB(240, 140, 40)
local UP = CFrame.Angles(0, 0, math.rad(90)) -- turns a Cylinder (axis X) to stand up

local PLINTH_H = 1.6

local function claw(folder: Instance, top: CFrame)
	-- forearm rising from the plinth, leaning back, the glowing joint (the weak spot) at the elbow
	part(folder, Vector3.new(0.9, 0.9, 0.9), top * CFrame.new(0, 0.45, 0.3), GLOW, Enum.Material.Neon, Enum.PartType.Ball)
	part(folder, Vector3.new(0.8, 2.2, 0.8), top * CFrame.new(0, 1.5, 0.1) * CFrame.Angles(math.rad(-12), 0, 0), SHELL)
	-- the big claw: palm + an upper pincer that opens up and a fixed lower one
	local palm = top * CFrame.new(0, 3, -0.2) * CFrame.Angles(math.rad(-20), 0, 0)
	part(folder, Vector3.new(1.5, 1.5, 1.9), palm, SHELL, nil, Enum.PartType.Ball)
	local upper = palm * CFrame.new(0, 0.45, -0.8) * CFrame.Angles(math.rad(30), 0, 0)
	part(folder, Vector3.new(0.7, 0.55, 1.9), upper * CFrame.new(0, 0, -0.8), SHELL)
	part(folder, Vector3.new(0.5, 0.45, 0.6), upper * CFrame.new(0, -0.1, -1.9), SHELL_DARK)
	local lower = palm * CFrame.new(0, -0.35, -0.8) * CFrame.Angles(math.rad(-12), 0, 0)
	part(folder, Vector3.new(0.75, 0.6, 1.7), lower * CFrame.new(0, 0, -0.7), SHELL)
	part(folder, Vector3.new(0.55, 0.5, 0.6), lower * CFrame.new(0, 0.1, -1.7), SHELL_DARK)
	for i = -1, 1 do -- little bumps on the shell
		part(folder, Vector3.new(0.3, 0.3, 0.3), palm * CFrame.new(i * 0.4, 0.7, 0.1), SHELL_DARK, nil, Enum.PartType.Ball)
	end
end

local function valve(folder: Instance, top: CFrame)
	-- rusty pipe up from the plinth, an elbow facing front, the red wheel on its end
	part(folder, Vector3.new(2.4, 0.7, 0.7), top * CFrame.new(0, 1.2, 0.3) * UP, RUST, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	part(folder, Vector3.new(0.9, 0.9, 0.9), top * CFrame.new(0, 2.5, 0.3), RUST, Enum.Material.CorrodedMetal, Enum.PartType.Ball)
	local face = CFrame.Angles(0, math.rad(90), 0) -- Cylinder axis X -> along Z
	part(folder, Vector3.new(1.2, 0.7, 0.7), top * CFrame.new(0, 2.5, -0.3) * face, RUST, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	local wheel = top * CFrame.new(0, 2.5, -1)
	part(folder, Vector3.new(0.4, 0.6, 0.6), wheel * face, VALVE, nil, Enum.PartType.Cylinder) -- hub
	local segments, r = 10, 1.15
	for i = 0, segments - 1 do
		local a = i / segments * math.pi * 2
		local seg = 2 * r * math.tan(math.pi / segments) + 0.08
		part(folder, Vector3.new(seg, 0.28, 0.28), wheel * CFrame.Angles(0, 0, a) * CFrame.new(0, r, 0), VALVE)
	end
	for i = 0, 3 do -- spokes
		part(folder, Vector3.new(0.16, r * 2, 0.16), wheel * CFrame.Angles(0, 0, i * math.pi / 4 + math.pi / 8), VALVE)
	end
end

local function iggy(folder: Instance, top: CFrame)
	-- a little iguana statue standing proud, head up, tail curled round the plinth, gold crown (he was the king)
	local body = top * CFrame.new(0, 0.75, 0.1)
	part(folder, Vector3.new(1.2, 0.9, 2.2), body, IGGY, nil, Enum.PartType.Ball)
	local neck = body * CFrame.new(0, 0.5, -1) * CFrame.Angles(math.rad(35), 0, 0)
	part(folder, Vector3.new(0.6, 0.6, 0.9), neck, IGGY)
	local head = body * CFrame.new(0, 1.05, -1.45)
	part(folder, Vector3.new(0.85, 0.7, 1.1), head, IGGY, nil, Enum.PartType.Ball)
	part(folder, Vector3.new(0.5, 0.35, 0.5), head * CFrame.new(0, -0.15, -0.55), IGGY_DARK, nil, Enum.PartType.Ball) -- snout
	part(folder, Vector3.new(0.4, 0.5, 0.25), head * CFrame.new(0, -0.45, 0), SPINE) -- dewlap
	for s = -1, 1, 2 do
		part(folder, Vector3.new(0.2, 0.2, 0.2), head * CFrame.new(s * 0.36, 0.12, -0.2), Config.BOSS_TROPHY.Gold, Enum.Material.Neon, Enum.PartType.Ball)
		-- legs
		part(folder, Vector3.new(0.3, 0.7, 0.3), body * CFrame.new(s * 0.6, -0.4, -0.6) * CFrame.Angles(0, 0, s * math.rad(25)), IGGY_DARK)
		part(folder, Vector3.new(0.3, 0.7, 0.3), body * CFrame.new(s * 0.6, -0.4, 0.6) * CFrame.Angles(0, 0, s * math.rad(25)), IGGY_DARK)
	end
	-- crown: a gold ring with 4 points
	local crown = head * CFrame.new(0, 0.45, 0.05)
	part(folder, Vector3.new(0.18, 0.6, 0.6), crown * UP, Config.BOSS_TROPHY.Gold, Enum.Material.Metal, Enum.PartType.Cylinder)
	for i = 0, 3 do
		part(folder, Vector3.new(0.14, 0.3, 0.14), crown * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0.2, -0.25), Config.BOSS_TROPHY.Gold, Enum.Material.Metal)
	end
	-- back spines
	for i = 0, 3 do
		part(folder, Vector3.new(0.12, 0.35, 0.3), body * CFrame.new(0, 0.5, -0.6 + i * 0.4), SPINE)
	end
	-- tail: curls round toward the front-right
	local t = body * CFrame.new(0, -0.15, 1)
	local size = 0.5
	for _ = 1, 6 do
		t = t * CFrame.Angles(0, math.rad(32), 0) * CFrame.new(0, 0, 0.45)
		part(folder, Vector3.new(size, size * 0.8, 0.6), t, IGGY)
		size = math.max(size * 0.82, 0.18)
	end
end

local CHEST = Color3.fromRGB(196, 112, 62)
local KEYHOLE = Color3.fromRGB(190, 90, 255)

local function lid(folder: Instance, top: CFrame)
	-- Big Lid's little twin: a wooden chest with gold bands, lid tipped open, the purple keyhole glowing on its front
	local gold = Config.BOSS_TROPHY.Gold
	local body = top * CFrame.new(0, 0.55, 0)
	part(folder, Vector3.new(2, 1.1, 1.5), body, CHEST, Enum.Material.Wood)
	for s = -1, 1, 2 do
		part(folder, Vector3.new(0.18, 1.14, 1.54), body * CFrame.new(s * 0.75, 0, 0), gold, Enum.Material.Metal)
	end
	local hinge = top * CFrame.new(0, 1.1, 0.75) * CFrame.Angles(math.rad(35), 0, 0)
	part(folder, Vector3.new(2, 0.45, 1.5), hinge * CFrame.new(0, 0.22, -0.75), CHEST, Enum.Material.Wood)
	part(folder, Vector3.new(1.6, 0.2, 1.2), body * CFrame.new(0, 0.5, 0), KEYHOLE, Enum.Material.Neon) -- the glow inside
	part(folder, Vector3.new(0.5, 0.6, 0.1), body * CFrame.new(0, 0.05, -0.78), gold, Enum.Material.Metal)
	part(folder, Vector3.new(0.18, 0.32, 0.06), body * CFrame.new(0, 0, -0.84), KEYHOLE, Enum.Material.Neon)
end

-- Fin's pool flag (story.md §4b "Fin"): the Marlowe kids' pool flag on a little pole, a blue shark fin painted on.
local FLAG_BLUE = Color3.fromRGB(60, 150, 235)
local FLAG_WHITE = Color3.fromRGB(245, 245, 240)
local function finFlag(folder: Instance, top: CFrame)
	part(folder, Vector3.new(3.2, 0.18, 0.18), top * CFrame.new(-0.9, 1.6, 0) * UP, Color3.fromRGB(230, 230, 230), Enum.Material.Metal, Enum.PartType.Cylinder)
	part(folder, Vector3.new(0.35, 0.35, 0.35), top * CFrame.new(-0.9, 3.25, 0), Config.BOSS_TROPHY.Gold, Enum.Material.Metal, Enum.PartType.Ball)
	local flag = top * CFrame.new(0.15, 2.5, 0) * CFrame.Angles(0, 0, math.rad(-4))
	part(folder, Vector3.new(2, 1.3, 0.08), flag, FLAG_WHITE, Enum.Material.Fabric)
	part(folder, Vector3.new(2, 0.18, 0.1), flag * CFrame.new(0, -0.55, 0), FLAG_BLUE, Enum.Material.Fabric)
	-- the fin: a blue wedge standing on the wave stripe, both faces
	for s = -1, 1, 2 do
		local w = part(folder, Vector3.new(0.06, 0.8, 0.8), flag * CFrame.new(0.1, -0.05, s * 0.05) * CFrame.Angles(0, math.rad(90), 0), FLAG_BLUE)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Wedge
		mesh.Parent = w
	end
end


local function neon(folder: Instance, top: CFrame)
	-- Neon's lamp: a little glowing jelly in a glass jar, pink bell and four curly cyan arms (it swam home)
	local JAR = Color3.fromRGB(200, 240, 255)
	local BELL = Color3.fromRGB(255, 130, 210)
	local ARM = Color3.fromRGB(110, 235, 255)
	part(folder, Vector3.new(0.3, 2, 2), top * CFrame.new(0, 0.15, 0) * UP, Config.BOSS_TROPHY.Gold, Enum.Material.Metal, Enum.PartType.Cylinder)
	local jar = part(folder, Vector3.new(2.6, 1.9, 1.9), top * CFrame.new(0, 1.6, 0) * UP, JAR, Enum.Material.Glass, Enum.PartType.Cylinder)
	jar.Transparency = 0.6
	part(folder, Vector3.new(0.3, 2, 2), top * CFrame.new(0, 3, 0) * UP, Config.BOSS_TROPHY.Gold, Enum.Material.Metal, Enum.PartType.Cylinder)
	local bell = part(folder, Vector3.new(1.3, 0.9, 1.3), top * CFrame.new(0, 2.2, 0), BELL, Enum.Material.Neon, Enum.PartType.Ball)
	local glow = Instance.new("PointLight")
	glow.Color = BELL
	glow.Range = 8
	glow.Brightness = 1.5
	glow.Shadows = false
	glow.Parent = bell
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local arm = top * CFrame.new(math.cos(a) * 0.35, 1.45, math.sin(a) * 0.35) * CFrame.Angles(math.sin(a) * 0.3, 0, -math.cos(a) * 0.3)
		part(folder, Vector3.new(0.14, 0.9, 0.14), arm, ARM, Enum.Material.Neon)
	end
end

local function crown(folder: Instance, top: CFrame)
	-- Big Mardi's Krewe Crown: the gold paper crown off the float's dragon head, with purple and green beads
	local GOLD = Config.BOSS_TROPHY.Gold
	part(folder, Vector3.new(0.6, 1.9, 1.9), top * CFrame.new(0, 0.5, 0) * UP, GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
	for i = 0, 4 do
		local a = i * math.pi * 2 / 5
		part(folder, Vector3.new(0.3, 0.9, 0.3), top * CFrame.new(math.cos(a) * 0.8, 1.2, math.sin(a) * 0.8), GOLD, Enum.Material.Metal)
		part(folder, Vector3.new(0.32, 0.32, 0.32), top * CFrame.new(math.cos(a) * 0.8, 1.75, math.sin(a) * 0.8), if i % 2 == 0 then Color3.fromRGB(130, 50, 160) else Color3.fromRGB(50, 160, 70), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
end

local function feather(folder: Instance, top: CFrame)
	-- Scorchbill's feather: a long blue-grey heron feather, its tip singed black, in a little stand
	part(folder, Vector3.new(0.5, 0.4, 0.5), top * CFrame.new(0, 0.2, 0), Config.BOSS_TROPHY.Gold, Enum.Material.Metal)
	local f = top * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, math.rad(12))
	part(folder, Vector3.new(0.08, 3, 0.08), f, Color3.fromRGB(230, 230, 220), Enum.Material.SmoothPlastic)
	part(folder, Vector3.new(0.05, 2.4, 0.7), f * CFrame.new(0, 0.2, 0.3), Color3.fromRGB(120, 134, 150), Enum.Material.Fabric)
	part(folder, Vector3.new(0.05, 0.5, 0.6), f * CFrame.new(0, 1.55, 0.28), Color3.fromRGB(30, 28, 26), Enum.Material.Fabric)
end

local function specTag(folder: Instance, top: CFrame)
	-- Specimen X's collar tag: a steel tag on a broken steel collar link, with a teal glow line
	part(folder, Vector3.new(0.5, 0.4, 0.5), top * CFrame.new(0, 0.2, 0), Config.BOSS_TROPHY.Gold, Enum.Material.Metal)
	part(folder, Vector3.new(1.6, 2.2, 0.15), top * CFrame.new(0, 1.6, 0), Color3.fromRGB(196, 198, 204), Enum.Material.Metal)
	part(folder, Vector3.new(1.2, 0.12, 0.17), top * CFrame.new(0, 1.9, 0), Color3.fromRGB(80, 230, 210), Enum.Material.Neon)
	part(folder, Vector3.new(0.3, 0.8, 0.3), top * CFrame.new(0, 2.9, 0), Color3.fromRGB(150, 150, 156), Enum.Material.Metal)
end

local function stopSign(folder: Instance, top: CFrame)
	-- Big Yellow's Bus Stop Sign: the red STOP arm off Bus 7's side, on its hinge bracket (it left it behind)
	local RED = Color3.fromRGB(205, 30, 30)
	local WHITE = Color3.fromRGB(245, 245, 240)
	part(folder, Vector3.new(0.5, 0.4, 0.5), top * CFrame.new(0, 0.2, 0), Config.BOSS_TROPHY.Gold, Enum.Material.Metal)
	part(folder, Vector3.new(0.18, 1.6, 0.18), top * CFrame.new(0, 1.1, 0), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
	local face = top * CFrame.new(0, 2.6, 0)
	for i = 0, 3 do -- an octagon from four turned bars, a white rim behind
		part(folder, Vector3.new(2.1, 0.88, 0.12), face * CFrame.Angles(0, 0, i * math.pi / 4), WHITE, Enum.Material.SmoothPlastic)
		part(folder, Vector3.new(1.9, 0.79, 0.16), face * CFrame.new(0, 0, -0.02) * CFrame.Angles(0, 0, i * math.pi / 4), RED, Enum.Material.SmoothPlastic)
	end
	local plate = part(folder, Vector3.new(1.6, 0.6, 0.02), face * CFrame.new(0, 0, -0.11), RED, Enum.Material.SmoothPlastic)
	plate.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(200, 75)
	gui.Parent = plate
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = WHITE
	t.Text = "STOP"
	t.Parent = gui
end

local function santaReactor(folder: Instance, top: CFrame)
	-- Glowing green reactor sack on a mini sled + crooked Santa hat on top (Radiation Santa trophy)
	local sack = part(folder, Vector3.new(1.7, 1.9, 1.7), top * CFrame.new(0, 1.05, 0.1), Color3.fromRGB(50, 210, 95), Enum.Material.Neon, Enum.PartType.Ball)
	sack.Name = "ReactorCore"
	part(folder, Vector3.new(1.9, 0.32, 1.9), top * CFrame.new(0, 0.2, 0), Config.BOSS_TROPHY.Gold, Enum.Material.Metal)
	part(folder, Vector3.new(1.2, 0.4, 1.2), top * CFrame.new(0, 2.0, 0.1), Color3.fromRGB(245, 248, 255), Enum.Material.Fabric, Enum.PartType.Ball)
	part(folder, Vector3.new(0.95, 1.2, 0.95), top * CFrame.new(0.1, 2.5, 0.15) * CFrame.Angles(0, 0, math.rad(-14)), Color3.fromRGB(215, 36, 36), Enum.Material.Fabric)
	part(folder, Vector3.new(0.4, 0.4, 0.4), top * CFrame.new(0.45, 3.05, 0.25), Color3.fromRGB(250, 250, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
end

-- The update bosses' trophies (held): one simple piece each on the plinth.
local function simple(size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, lift: number?)
	return function(folder: Instance, at: CFrame)
		local p = part(folder, size, at * CFrame.new(0, (lift or size.Y / 2), 0), color, material)
		if shape then
			p.Shape = shape
		end
	end
end

local LOOKS: { [string]: (Instance, CFrame) -> () } = { TrophyNoDiving = simple(Vector3.new(2.4, 1.6, 0.2), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic), TrophyPelican = simple(Vector3.new(0.4, 3, 0.9), Color3.fromRGB(150, 120, 90), Enum.Material.Fabric), TrophySail = simple(Vector3.new(0.3, 3, 1.2), Color3.fromRGB(230, 70, 60), Enum.Material.Wood), TrophyHelmet = simple(Vector3.new(1.8, 1.8, 1.8), Color3.fromRGB(220, 40, 30), Enum.Material.SmoothPlastic, Enum.PartType.Ball), TrophyCart = simple(Vector3.new(1.6, 1.2, 2.2), Color3.fromRGB(255, 200, 60), Enum.Material.Metal), TrophyLantern = simple(Vector3.new(1, 1.6, 1), Color3.fromRGB(255, 220, 120), Enum.Material.Neon), TrophyStop = stopSign, TrophyClaw = claw, TrophyValve = valve, TrophyIggy = iggy, TrophyLid = lid, TrophyFin = finFlag, TrophyNeon = neon, TrophyCrown = crown, TrophyFeather = feather, TrophyTag = specTag, TrophySantaHat = santaReactor }

function TrophyLook.Build(kind: string, folder: Instance, base: CFrame, stars: number?)
	local look = LOOKS[kind]
	if not look then
		return
	end
	local cfg = Config.BOSS_TROPHY
	part(folder, Vector3.new(3.2, PLINTH_H, 3.2), base * CFrame.new(0, PLINTH_H / 2, 0), cfg.Plinth, Enum.Material.Wood)
	part(folder, Vector3.new(3.5, 0.25, 3.5), base * CFrame.new(0, PLINTH_H + 0.12, 0), cfg.Plinth, Enum.Material.Wood)
	local plate = part(folder, Vector3.new(2.2, 0.8, 0.1), base * CFrame.new(0, PLINTH_H / 2, -1.62), cfg.Gold, Enum.Material.Metal)
	plate.Name = "TrophyPlate"
	look(folder, base * CFrame.new(0, PLINTH_H + 0.25, 0))
	TrophyLook.SetStars(folder, stars or 1)
end

function TrophyLook.SetStars(folder: Instance, stars: number)
	local plate = folder:FindFirstChild("TrophyPlate") :: BasePart?
	if not plate then
		return
	end
	for _, c in folder:GetChildren() do
		if c.Name == "TrophyStar" then
			c:Destroy()
		end
	end
	local n = math.clamp(math.floor(stars), 1, 3)
	for i = 1, n do
		local x = (i - (n + 1) / 2) * 0.6
		-- a star = two small squares turned 45° apart, sitting just in front of the plate
		for _, a in { 0, 45 } do
			local s = part(folder, Vector3.new(0.32, 0.32, 0.06), plate.CFrame * CFrame.new(x, 0, -0.07) * CFrame.Angles(0, 0, math.rad(a)), Color3.fromRGB(255, 245, 200), Enum.Material.Neon)
			s.Name = "TrophyStar"
		end
	end
end

return TrophyLook
