--!strict
-- The fire bosses: Big Mardi (the parade-float dragon in the Krewe Float Barn) and Scorchbill (the heron-iguana wyvern
-- on the airstrip's fuel pad). story.md "The fire bosses"; Config FIRE_BOSSES; looks: FireBoss.client (the Blender
-- models art/blender/scripts/real/bigmardi.py / scorchbill.py, or a part stand-in until they are loaded).
--
-- One arena per crew raft and boss, built here from parts (no template in the shared place), at the crew's town +
-- Bearing/Distance (Big Mardi) or beside that crew's Airstrip outer place (Scorchbill). "Not happened yet": an arena
-- only appears once the raft has the boss's AfterFlag (Seen_RaftFire: SupplyBenchService, the first raft fire at
-- level 2; Seen_TowerStrike: StormNightService, a storm night's bolt on the airstrip tower).
--
-- The fight (the server decides every hit; the client only shows):
--   Sleep  - Big Mardi lies in the barn, Scorchbill sits on the fuel tank. A crew player within WakeRange wakes it:
--            the crew sees the intro cutscene, NoticeDelay seconds later State = "Fight".
--   Moves  - each starts with red warnings (BossKit.Tell; BossLife.client fills them): Breath (a fan of strips: fire
--            cone), Tail (a ring round it), Charge (a strip; the body rolls along it), Beads / Spit (circles, things
--            land on them), Dive (she climbs, a strip across the pad, she sweeps along it), Gust (a ring; push).
--   Window - after a move the weak spot (tag BossWeakSpot, attribute Open) glows OpenSeconds (OpenAfter[move] for
--            some): hit it. A hit anywhere else on the body bonks off.
--   Switch - the arena's switch (ProximityPrompt; Big Mardi: the GAS valve, Scorchbill: RUNWAY LIGHTS, only while she
--            is up): the move in flight stops, it crashes/flops (Move "Down") and the weak spot stays open Stun s.
--   Phases - at Phases[i].At of health: faster, more moves; Hazard = burning patches that stay and tick.
--   Win    - health 0: loot to each fighter, Ship's Log line, raft Beat_<key> (run goal + trophy), it leaves.
--            Lose: nobody of the crew in the arena for LeaveGrace s: it rests again (full health), RetrySeconds later.
--
-- Replicated: workspace.FireBosses.<raft name>.<key> (Folder): "Arena" (Model) and the boss Model "<key>" (tags
--   BossBar + FireBoss): attributes Key, BossName, RaftName, Health, MaxHealth, Difficulty, BossActive, State
--   ("Sleep"|"Fight"|"Won"), Phase, Home (CFrame), Move, MoveAt, MoveTell, MoveTo (Vector3), Up (bool), Flash (server
--   time of the last switch), Mood/MoodAt. Parts: "Body" (invisible box the look rides on), "Weak" (weak spot).
-- Remotes.FireBoss: client -> server ("Hit", key). Server -> client ("Hit", ok, reason), ("Bonk", at), ("Push", velocity),
--   ("Throw", key, from, spots, landAt, kind), ("Loot", at, reward), ("Won", line), ("Note", text), ("Strike", at).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local BossVoices = require(Shared:WaitForChild("BossVoices"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService"))
local InventoryService = require(Services:WaitForChild("InventoryService"))
local ShipsLogService = require(Services:WaitForChild("ShipsLogService"))
local CutsceneService = require(Services:WaitForChild("CutsceneService"))
local HitMarkerService = require(Services:WaitForChild("HitMarkerService"))
local GearService = require(Services:WaitForChild("GearService"))
local BossVoiceService = require(Services:WaitForChild("BossVoiceService"))
local BossKit = require((Services.Parent :: Instance):WaitForChild("BossKit"))
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow"))
local BiomeWorld = require((Services.Parent :: Instance):WaitForChild("BiomeWorld")) :: any

local FireBossService = {}

local F = Config.FIRE_BOSSES
local RED = Color3.fromRGB(255, 45, 35)
local WEAK_ON = Color3.fromRGB(255, 150, 60)
local WEAK_OFF = Color3.fromRGB(120, 60, 40)
local TIN = Color3.fromRGB(150, 156, 160)
local CONCRETE = Color3.fromRGB(170, 166, 156)
local WOOD = Color3.fromRGB(120, 90, 60)

type Boss = {
	key: string,
	def: any,
	raft: Model,
	folder: Folder,
	model: Model,
	body: Part,
	weak: Part,
	home: CFrame, -- the body's resting place in the fight (its middle), -Z = its front
	sleep: CFrame, -- the body's place while it sleeps (Scorchbill: on the tank)
	arena: CFrame, -- the arena floor middle, -Z = toward the entrance
	floorY: number,
	half: Vector2, -- arena half size (X, Z)
	state: string,
	health: number,
	maxHealth: number,
	phase: number,
	busy: boolean,
	nextAttack: number,
	emptySince: number?,
	retryAt: number,
	waking: boolean,
	saidLow: boolean,
	token: number,
	tells: { BasePart },
	up: boolean,
	switchAt: number,
	nextHazard: number,
	hazards: { { part: BasePart, untilT: number, nextTick: number } },
	lights: { BasePart },
	tower: Vector3?,
	-- Specimen X: the alien crew (def.Grunts) and their saucer
	grunts: { Model },
	nextGrunt: number,
	saucer: Vector3?,
	workSpots: { Vector3 },
}

local root: Folder
local remote: RemoteEvent
local bosses: { [Model]: { [string]: Boss } } = {}
local activeFighters: { [Boss]: { [Player]: boolean } } = {}
local lastHit: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function aliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local r = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and r and r:IsA("BasePart") then
		return r, humanoid
	end
	return nil, nil
end

-- Crew of this raft, alive, inside the arena.
local function fighters(b: Boss): { Player }
	local list = {}
	local at = flat(b.arena.Position)
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == b.raft then
			local r = aliveRoot(p)
			if r and (flat(r.Position) - at).Magnitude <= b.def.LeashRange then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function clearFighters(b: Boss)
	local set = activeFighters[b]
	if not set then
		return
	end
	local raftName = b.raft.Name
	for p in set do
		if p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
			p:SetAttribute("ActiveBossRaft", nil)
		end
	end
	activeFighters[b] = nil
end

local function syncFighters(b: Boss)
	if b.state ~= "Fight" then
		clearFighters(b)
		return
	end
	local raftName = b.raft.Name
	local current: { [Player]: boolean } = {}
	for _, p in fighters(b) do
		current[p] = true
		if p:GetAttribute("ActiveBossRaft") ~= raftName then
			p:SetAttribute("ActiveBossRaft", raftName)
		end
	end
	local prev = activeFighters[b]
	if prev then
		for p in prev do
			if not current[p] and p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
				p:SetAttribute("ActiveBossRaft", nil)
			end
		end
	end
	activeFighters[b] = current
end

local function say(b: Boss, moment: string)
	BossVoiceService.Say(b.def.Voice, moment, b.body)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function deco(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = part(parent, name, size, cf, color, material, shape)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3, bg: Color3?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 30
	g.LightInfluence = 0.6
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = if bg then 0 else 1
	if bg then
		t.BackgroundColor3 = bg
	end
	t.TextColor3 = color
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.Text = text
	t.Parent = g
	g.Parent = p
end

local function prompt(at: BasePart, text: string, hold: number, range: number): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = text
	pp.ObjectText = ""
	pp.HoldDuration = hold
	pp.MaxActivationDistance = range
	pp.RequiresLineOfSight = false
	pp.Parent = at
	return pp
end

-- Arenas -------------------------------------------------------------------------------------------------------------

-- The Krewe Float Barn: a tin barn on a concrete slab just above the water, the big doors open toward town (-Z).
-- Returns the arena CFrame (floor middle), the switch part, half size.
local function buildBarn(m: Model, base: CFrame): (BasePart, Vector2)
	local W, D, H = 64, 56, 22
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	part(m, "Slab", Vector3.new(W + 8, 6, D + 14), L(0, -1, -4), CONCRETE, Enum.Material.Concrete)
	part(m, "Ramp", Vector3.new(16, 2, 10), L(0, -1, -D / 2 - 14) * CFrame.Angles(math.rad(-12), 0, 0), CONCRETE, Enum.Material.Concrete)
	-- walls: back, sides, and the front either side of the open doors
	part(m, "WallBack", Vector3.new(W, H, 1), L(0, 2 + H / 2, D / 2), TIN, Enum.Material.Metal)
	for _, s in { -1, 1 } do
		part(m, "WallSide", Vector3.new(1, H, D), L(s * W / 2, 2 + H / 2, 0), TIN, Enum.Material.Metal)
		part(m, "WallFront", Vector3.new(W / 2 - 13, H, 1), L(s * (W / 4 + 6.5), 2 + H / 2, -D / 2), TIN, Enum.Material.Metal)
		-- the big sliding doors, pushed open (smashed outward a bit)
		local door = part(m, "Door", Vector3.new(13, H - 4, 0.6), L(s * 19.5, 2 + (H - 4) / 2, -D / 2 - 1.2) * CFrame.Angles(0, math.rad(s * 8), 0), Color3.fromRGB(120, 60, 130), Enum.Material.Metal)
		if s == 1 then
			sign(door, Enum.NormalId.Front, "KREWE OF PELICANS\nFLOAT BARN", Color3.fromRGB(255, 220, 90))
		end
	end
	part(m, "Header", Vector3.new(26, 4, 1), L(0, H, -D / 2), TIN, Enum.Material.Metal)
	-- the roof: tin strips with gaps (light falls in; the camera sees in)
	for i = 0, 5 do
		local z = -D / 2 + 5 + i * 9.5
		local r = deco(m, "Roof", Vector3.new(W + 2, 0.6, 5.5), L(0, 2 + H + 2, z) * CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 4 or -4)), Color3.fromRGB(120, 130, 136), Enum.Material.Metal)
		r.CastShadow = true
	end
	-- the flyer on the door frame and the Fish and Wildlife notice
	local flyer = deco(m, "Flyer", Vector3.new(4, 5, 0.1), L(-14, 7, -D / 2 - 0.6), Color3.fromRGB(240, 232, 200))
	sign(flyer, Enum.NormalId.Front, "KREWE OF PELICANS\nFLOAT BARN LOCKED\nTILL PARADE DAY\n\nDON'T LEAVE THE\nPROPANE ON BIG MARDI\nIT LEAKS!\n- Capt. Lou  3/13", Color3.fromRGB(70, 40, 90))
	local notice = deco(m, "Notice", Vector3.new(4, 4, 0.1), L(14, 7, -D / 2 - 0.6), Color3.fromRGB(250, 250, 240))
	sign(notice, Enum.NormalId.Front, "FISH & WILDLIFE\nESCAPED NILE MONITOR\n'CHOMPER' · 6 FT\nDO NOT APPROACH\nlast seen near Krewe barn\n2/28", Color3.fromRGB(150, 30, 30))
	-- old floats and props along the walls (things a float barn has)
	local swan = part(m, "OldFloat", Vector3.new(10, 4, 16), L(-W / 2 + 7, 4, 10), Color3.fromRGB(220, 210, 240), Enum.Material.SmoothPlastic)
	sign(swan, Enum.NormalId.Front, "KING CAKE", Color3.fromRGB(120, 40, 150))
	part(m, "OldFloat", Vector3.new(10, 3.5, 12), L(W / 2 - 7, 3.75, 14), Color3.fromRGB(60, 150, 80), Enum.Material.SmoothPlastic)
	for i = 0, 4 do -- crates of beads and doubloons
		part(m, "BeadCrate", Vector3.new(3, 2.5, 3), L(-W / 2 + 4 + i * 3.4, 3.25, -D / 2 + 5), WOOD, Enum.Material.WoodPlanks)
	end
	for i = 0, 5 do -- strings of beads hanging from the rafters
		local c = ({ Color3.fromRGB(130, 50, 160), Color3.fromRGB(50, 160, 70), Color3.fromRGB(240, 190, 40) })[i % 3 + 1]
		deco(m, "Beads", Vector3.new(0.4, 6, 0.4), L(-20 + i * 8, H - 2, -4 + (i % 2) * 8), c, Enum.Material.Neon)
	end
	-- the red GAS valve on the right wall (the switch), with its pipe running up to the propane line
	local box = part(m, "GasValve", Vector3.new(1.2, 3, 3), L(W / 2 - 1.2, 5, -8), Color3.fromRGB(200, 40, 40), Enum.Material.Metal)
	sign(box, Enum.NormalId.Left, "GAS\nOFF", Color3.fromRGB(255, 255, 255))
	deco(m, "GasPipe", Vector3.new(0.6, H - 6, 0.6), L(W / 2 - 1.1, 2 + (H - 3) / 2 + 3, -8), Color3.fromRGB(230, 200, 60), Enum.Material.Metal)
	local wheel = deco(m, "ValveWheel", Vector3.new(0.4, 2.2, 2.2), L(W / 2 - 2.0, 5, -8), Color3.fromRGB(240, 60, 50), Enum.Material.Metal, Enum.PartType.Cylinder)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 90, 70)
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = wheel
	-- warm work lights so the barn reads at night
	for _, x in { -18, 18 } do
		local lamp = deco(m, "Lamp", Vector3.new(1.4, 0.6, 1.4), L(x, 2 + H - 1, 4), Color3.fromRGB(255, 230, 170), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Range = 34
		pl.Brightness = 1.2
		pl.Color = Color3.fromRGB(255, 220, 170)
		pl.Parent = lamp
	end
	return box, Vector2.new(W / 2 - 2, D / 2 - 2)
end

-- The airstrip's fuel pad: concrete, the round JET A tank at the back, runway lights along both edges, the switch box.
local function buildPad(m: Model, base: CFrame, b: { lights: { BasePart } }): (BasePart, Vector2, Vector3)
	local W, D = 70, 66
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	part(m, "Pad", Vector3.new(W, 6, D), L(0, -1, 0), CONCRETE, Enum.Material.Concrete)
	part(m, "Taxiway", Vector3.new(14, 5.8, 40), L(-W / 2 - 4, -1, -6), CONCRETE, Enum.Material.Concrete)
	-- Enclosed airfield blast walls (back, right, front, and left wings leaving the taxiway open)
	local barrier = Color3.fromRGB(168, 166, 158)
	part(m, "PadWallBack", Vector3.new(W, 4.6, 1.8), L(0, 4.3, D / 2 - 0.9), barrier, Enum.Material.Concrete)
	part(m, "PadWallFront", Vector3.new(W, 4.6, 1.8), L(0, 4.3, -D / 2 + 0.9), barrier, Enum.Material.Concrete)
	part(m, "PadWallRight", Vector3.new(1.8, 4.6, D), L(W / 2 - 0.9, 4.3, 0), barrier, Enum.Material.Concrete)
	part(m, "PadWallLeftTop", Vector3.new(1.8, 4.6, D * 0.34), L(-W / 2 + 0.9, 4.3, D * 0.33), barrier, Enum.Material.Concrete)
	part(m, "PadWallLeftBot", Vector3.new(1.8, 4.6, D * 0.24), L(-W / 2 + 0.9, 4.3, -D * 0.38), barrier, Enum.Material.Concrete)
	for i = 0, 5 do -- yellow taxi line
		deco(m, "TaxiLine", Vector3.new(0.6, 0.1, 4), L(-W / 2 - 4, 2.05, -22 + i * 7), Color3.fromRGB(240, 200, 40), Enum.Material.SmoothPlastic)
	end
	-- the round jet-fuel tank (she nests on top), its stencil, a ladder and a fence
	local tank = part(m, "FuelTank", Vector3.new(14, 18, 18), L(0, 2 + 7, D / 2 - 12) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(226, 226, 220), Enum.Material.Metal, Enum.PartType.Cylinder)
	local plate = deco(m, "Stencil", Vector3.new(12, 4, 0.2), L(0, 9, D / 2 - 21.2), Color3.fromRGB(226, 226, 220))
	sign(plate, Enum.NormalId.Front, "JET A\nDEEPWELL CHARTER · SITE B RUN", Color3.fromRGB(200, 40, 30))
	deco(m, "TankRim", Vector3.new(0.6, 19, 19), L(0, 16.2, D / 2 - 12) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 190, 186), Enum.Material.Metal, Enum.PartType.Cylinder)
	for i = 0, 6 do -- the nest: sticks round the tank top
		local a = i / 7 * math.pi * 2
		deco(m, "NestStick", Vector3.new(0.5, 0.5, 6), L(math.cos(a) * 6, 16.7, D / 2 - 12 + math.sin(a) * 6) * CFrame.Angles(0, a, math.rad(10)), Color3.fromRGB(110, 84, 56), Enum.Material.Wood)
	end
	local _ = tank
	-- runway lights: two rows of posts along the pad edges; dim until the switch, then a blinding flash
	for _, s in { -1, 1 } do
		for i = 0, 7 do
			local z = -D / 2 + 4 + i * 8
			deco(m, "LightPost", Vector3.new(0.5, 2, 0.5), L(s * (W / 2 - 2), 3, z), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
			local bulb = deco(m, "RunwayLight", Vector3.new(1.2, 1, 1.2), L(s * (W / 2 - 2), 4.5, z), Color3.fromRGB(120, 110, 70), Enum.Material.Glass)
			local pl = Instance.new("PointLight")
			pl.Name = "Glow"
			pl.Range = 10
			pl.Brightness = 0.4
			pl.Color = Color3.fromRGB(255, 230, 160)
			pl.Parent = bulb
			table.insert(b.lights, bulb)
		end
	end
	-- the switch box (front left)
	local box = part(m, "LightSwitch", Vector3.new(2.6, 3.4, 1.4), L(-W / 2 + 6, 3.7, -D / 2 + 4), Color3.fromRGB(240, 200, 60), Enum.Material.Metal)
	sign(box, Enum.NormalId.Front, "RUNWAY\nLIGHTS", Color3.fromRGB(30, 30, 30))
	-- a windsock and a tower log on a post
	local logBoard = deco(m, "TowerLog", Vector3.new(4, 3, 0.2), L(-W / 2 + 12, 4, -D / 2 + 1), Color3.fromRGB(240, 236, 220))
	sign(logBoard, Enum.NormalId.Front, "TOWER LOG 3/14 16:02\nBird strike on the fuel\ntank again. That heron.\nLightning cell west.", Color3.fromRGB(40, 40, 60))
	return box, Vector2.new(W / 2 - 3, D / 2 - 3), L(0, 18, D / 2 - 12).Position
end

-- Specimen X's Hatchery on the sandbar past the wreck: a wet sand bar, a poured lab floor, the cracked growth tank
-- (it sleeps inside), coolant pipes and the blue COOLANT valve, the aliens' parked saucer, a scaffold and crates.
-- Returns the valve, the half size, the tank middle, the saucer spot and the aliens' work spots.
local function buildHatchery(m: Model, base: CFrame): (BasePart, Vector2, Vector3, Vector3, { Vector3 })
	local W, D = 76, 68
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local SAND = Color3.fromRGB(214, 196, 150)
	local STEEL = Color3.fromRGB(176, 182, 190)
	local TEAL = Color3.fromRGB(80, 230, 210)
	part(m, "Sandbar", Vector3.new(W + 24, 6, D + 24), L(0, -1.2, 0), SAND, Enum.Material.Sand)
	part(m, "LabFloor", Vector3.new(W, 6, D), L(0, -1, 0), Color3.fromRGB(196, 200, 204), Enum.Material.Concrete)
	-- Enclosed containment perimeter walls around the lab slab (front entry gap left open)
	part(m, "LabWallBack", Vector3.new(W, 4.8, 1.8), L(0, 4.4, D / 2 - 0.9), STEEL, Enum.Material.Metal)
	part(m, "LabWallLeft", Vector3.new(1.8, 4.8, D), L(-W / 2 + 0.9, 4.4, 0), STEEL, Enum.Material.Metal)
	part(m, "LabWallRight", Vector3.new(1.8, 4.8, D), L(W / 2 - 0.9, 4.4, 0), STEEL, Enum.Material.Metal)
	part(m, "LabWallFrontL", Vector3.new(W * 0.35, 4.8, 1.8), L(-W * 0.325, 4.4, -D / 2 + 0.9), STEEL, Enum.Material.Metal)
	part(m, "LabWallFrontR", Vector3.new(W * 0.35, 4.8, 1.8), L(W * 0.325, 4.4, -D / 2 + 0.9), STEEL, Enum.Material.Metal)
	for i = -3, 3 do -- floor seams
		deco(m, "Seam", Vector3.new(0.3, 0.1, D), L(i * 10, 2.05, 0), Color3.fromRGB(150, 156, 162), Enum.Material.SmoothPlastic)
	end
	-- the growth tank: a steel base ring, a tall glass cylinder (cracked), a steel cap, cables
	local tz = D / 2 - 16
	part(m, "TankBase", Vector3.new(3, 22, 22), L(0, 3.5, tz) * CFrame.Angles(0, 0, math.rad(90)), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
	local glass = deco(m, "TankGlass", Vector3.new(16, 20, 20), L(0, 13, tz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(170, 230, 230), Enum.Material.Glass, Enum.PartType.Cylinder)
	glass.Transparency = 0.7
	deco(m, "TankCap", Vector3.new(2.4, 22, 22), L(0, 22, tz) * CFrame.Angles(0, 0, math.rad(90)), STEEL, Enum.Material.Metal, Enum.PartType.Cylinder)
	for i = 0, 3 do -- glass shards on the floor in front (it cracked)
		deco(m, "Shard", Vector3.new(1.4, 0.2, 2), L(-4 + i * 2.6, 2.1, tz - 12 - (i % 2) * 2) * CFrame.Angles(0, i * 0.8, 0), Color3.fromRGB(190, 240, 240), Enum.Material.Glass)
	end
	local glow = deco(m, "TankGlow", Vector3.new(1, 1, 1), L(0, 13, tz), TEAL, Enum.Material.Neon)
	glow.Transparency = 1
	local pl = Instance.new("PointLight")
	pl.Color = TEAL
	pl.Range = 26
	pl.Brightness = 1.6
	pl.Parent = glow
	local plate = deco(m, "TankPlate", Vector3.new(8, 2.4, 0.2), L(0, 5.4, tz - 11.1), STEEL, Enum.Material.Metal)
	sign(plate, Enum.NormalId.Front, "SPECIMEN X · LINE 14-C\nKEEP BELOW 4 °C", Color3.fromRGB(20, 60, 70))
	-- coolant pipes from the tank to the valve stand (front left), frosted blue
	local valveAt = Vector3.new(-14, 0, tz - 8)
	for i = 0, 2 do
		deco(m, "CoolantPipe", Vector3.new(1.2, 1.2, 10), L(-6 - i * 3, 3 + i * 0.4, tz - 4) * CFrame.Angles(0, math.rad(-40), 0), Color3.fromRGB(150, 200, 235), Enum.Material.Metal)
	end
	part(m, "ValveStand", Vector3.new(2.4, 3.6, 2.4), L(valveAt.X, 3.8, valveAt.Z), STEEL, Enum.Material.Metal)
	local valve = part(m, "CoolantValve", Vector3.new(0.6, 3.2, 3.2), L(valveAt.X, 6.2, valveAt.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 140, 255), Enum.Material.Metal, Enum.PartType.Cylinder)
	local tag = deco(m, "ValveTag", Vector3.new(3.4, 1.2, 0.2), L(valveAt.X, 4, valveAt.Z - 1.3), Color3.fromRGB(40, 140, 255))
	sign(tag, Enum.NormalId.Front, "COOLANT", Color3.fromRGB(255, 255, 255))
	-- the aliens' saucer, parked on three legs (front right), its hatch ramp down
	local sx, sz = 24, 6
	deco(m, "SaucerDisc", Vector3.new(2.2, 18, 18), L(sx, 6, sz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 205, 214), Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(m, "SaucerRing", Vector3.new(0.8, 18.6, 18.6), L(sx, 5.6, sz) * CFrame.Angles(0, 0, math.rad(90)), TEAL, Enum.Material.Neon, Enum.PartType.Cylinder)
	deco(m, "SaucerDome", Vector3.new(7, 5, 7), L(sx, 8, sz), Color3.fromRGB(150, 220, 230), Enum.Material.Glass, Enum.PartType.Ball).Transparency = 0.4
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		deco(m, "SaucerLeg", Vector3.new(0.6, 4, 0.6), L(sx + math.cos(a) * 6, 3.5, sz + math.sin(a) * 6), Color3.fromRGB(120, 124, 130), Enum.Material.Metal)
	end
	deco(m, "SaucerRamp", Vector3.new(4, 0.4, 7), L(sx - 7, 3.6, sz) * CFrame.Angles(math.rad(0), math.rad(90), math.rad(-22)), Color3.fromRGB(160, 166, 176), Enum.Material.DiamondPlate)
	-- a scaffold beside the tank and supply crates (what they used to build it)
	for _, x in { 13, 13 + 6 } do
		for _, z in { tz - 3, tz + 3 } do
			deco(m, "Scaffold", Vector3.new(0.5, 16, 0.5), L(x, 10, z), Color3.fromRGB(230, 190, 60), Enum.Material.Metal)
		end
	end
	deco(m, "ScaffoldDeck", Vector3.new(7, 0.4, 7), L(16, 12, tz), Color3.fromRGB(140, 110, 70), Enum.Material.WoodPlanks)
	for i = 0, 2 do
		local c = deco(m, "Crate", Vector3.new(3, 3, 3), L(-W / 2 + 6 + i * 3.4, 3.5, D / 2 - 6), Color3.fromRGB(150, 156, 168), Enum.Material.Metal)
		if i == 1 then
			sign(c, Enum.NormalId.Front, "SAMPLE\nCORE", TEAL)
		end
	end
	-- low sand walls so the fight stays on the bar (gaps for the way in at the front)
	for _, sxSide in { -1, 1 } do
		part(m, "Dune", Vector3.new(4, 4, D), L(sxSide * (W / 2 + 2), 2, 0), SAND, Enum.Material.Sand)
	end
	part(m, "DuneBack", Vector3.new(W, 4, 4), L(0, 2, D / 2 + 2), SAND, Enum.Material.Sand)
	local tank = L(0, 13, tz).Position
	local saucer = L(sx - 7, 2, sz).Position
	local spots = { L(-6, 2, tz - 10).Position, L(6, 2, tz - 10).Position, L(16, 12.4, tz).Position, L(-10, 2, tz - 2).Position }
	return valve, Vector2.new(W / 2 - 3, D / 2 - 3), tank, saucer, spots
end

-- Moving the body ------------------------------------------------------------------------------------------------------

local function moveBody(b: Boss, to: CFrame, seconds: number, style: Enum.EasingStyle?)
	if seconds <= 0 then
		b.body.CFrame = to
		return
	end
	TweenService:Create(b.body, TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = to }):Play()
end

local function setWeak(b: Boss, open: boolean)
	b.weak:SetAttribute("Open", open)
	b.weak.Color = if open then WEAK_ON else WEAK_OFF
	b.weak.Transparency = if open then 0.35 else 1
	local light = b.weak:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = open
	end
end

local function setMove(b: Boss, move: string, tell: number?, to: Vector3?)
	b.model:SetAttribute("Move", move)
	b.model:SetAttribute("MoveAt", now())
	b.model:SetAttribute("MoveTell", tell or 0)
	if to then
		b.model:SetAttribute("MoveTo", to)
	end
end

local function setState(b: Boss, state: string)
	b.state = state
	local active = if state == "Fight" then true else nil
	b.model:SetAttribute("State", state)
	b.model:SetAttribute("Health", b.health)
	b.model:SetAttribute("MaxHealth", b.maxHealth)
	b.model:SetAttribute("BossActive", active)
	local arena = b.folder:FindFirstChild("Arena")
	if arena then
		arena:SetAttribute("BossActive", active)
	end
	if state == "Fight" then
		syncFighters(b)
	else
		clearFighters(b)
	end
end

local function setUp(b: Boss, up: boolean)
	b.up = up
	b.model:SetAttribute("Up", up)
end

local function clearTells(b: Boss)
	for _, t in b.tells do
		t:Destroy()
	end
	table.clear(b.tells)
end

local function tellPart(b: Boss, size: Vector3, cf: CFrame, shape: Enum.PartType?): Part
	local p = deco(b.model, "Tell", size, cf, RED, Enum.Material.Neon, shape)
	p.Transparency = 0.65
	p.CastShadow = false
	p:SetAttribute("RaftName", b.raft.Name)
	table.insert(b.tells, p)
	return p
end

local function speed(b: Boss): number
	local ph = b.def.Phases[b.phase] or b.def.Phases[1]
	return ph.Speed
end

local function tellTime(b: Boss, base: number): number
	return math.max(b.def.MinTell, base * speed(b))
end

local hurtGrunt: (b: Boss, g: Model, amount: number, by: Player?) -> ()

-- Specimen X: when a dragon warning lands, every alien inside it is hit too (Grunts.DragonDamage)
local function gruntsIn(b: Boss, seconds: number, inside: (Vector3) -> boolean)
	local G = b.def.Grunts
	if not G then
		return
	end
	local token = b.token
	task.delay(seconds, function()
		if b.token ~= token then
			return
		end
		for _, g in table.clone(b.grunts) do
			local gb = g.PrimaryPart
			if gb and (g:GetAttribute("Health") or 0) > 0 and inside(gb.Position) then
				hurtGrunt(b, g, G.DragonDamage, nil)
			end
		end
	end)
end

local function tellCircle(b: Boss, at: Vector3, radius: number, seconds: number, noGrunts: boolean?): number
	local p = tellPart(b, Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(Vector3.new(at.X, b.floorY + 0.15, at.Z)) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
	if not noGrunts then
		gruntsIn(b, seconds, function(v)
			return (flat(v) - flat(at)).Magnitude <= radius
		end)
	end
	return BossKit.Tell(p, seconds)
end

-- A strip from `from` along `dir` (flat), length, width.
local function tellStrip(b: Boss, from: Vector3, dir: Vector3, width: number, length: number, seconds: number): number
	local f = Vector3.new(from.X, b.floorY + 0.15, from.Z)
	local cf = CFrame.lookAt(f, f + dir) * CFrame.new(0, 0, -length / 2)
	local p = tellPart(b, Vector3.new(width, 0.2, length), cf)
	gruntsIn(b, seconds, function(v)
		local rel = cf:PointToObjectSpace(Vector3.new(v.X, cf.Position.Y, v.Z))
		return math.abs(rel.X) <= width / 2 and math.abs(rel.Z) <= length / 2
	end)
	return BossKit.Tell(p, seconds)
end

local function live(b: Boss, token: number): boolean
	return b.token == token and b.state == "Fight" and b.model.Parent ~= nil
end

local function hurt(b: Boss, p: Player, hum: Humanoid, amount: number)
	if RaftService.GetPlayRaft(p) ~= b.raft then
		return
	end
	if not BossKit.CanHurt(hum) then
		return
	end
	local was = hum.Health
	GearService.Hurt(hum, amount)
	if was > 0 and hum.Health <= 0 then
		say(b, "PlayerDown")
	end
end

local function push(p: Player, from: Vector3, power: number, up: number)
	local r = aliveRoot(p)
	if not r or p:GetAttribute("Dodging") == true then
		return
	end
	local d = flat(r.Position - from)
	d = if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis
	remote:FireClient(p, "Push", d * power + Vector3.new(0, up, 0))
end

local function nearFloor(b: Boss, r: BasePart): boolean
	return math.abs(r.Position.Y - b.floorY) < 9
end

local function front(b: Boss): Vector3
	return (b.body.CFrame * CFrame.new(0, 0, -b.def.BodySize.Z / 2)).Position
end

-- inside the arena (flat), kept a little in from the walls
local function clampArena(b: Boss, v: Vector3): Vector3
	local rel = b.arena:PointToObjectSpace(v)
	local x = math.clamp(rel.X, -b.half.X + 3, b.half.X - 3)
	local z = math.clamp(rel.Z, -b.half.Y + 3, b.half.Y - 3)
	local w = b.arena:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(w.X, b.floorY, w.Z)
end

local function pickTarget(list: { Player }): Player?
	if #list == 0 then
		return nil
	end
	return list[math.random(1, #list)]
end

local function faceTo(b: Boss, at: Vector3, seconds: number)
	local pos = b.body.Position
	local d = flat(at - pos)
	if d.Magnitude < 0.5 then
		return
	end
	moveBody(b, CFrame.lookAt(pos, pos + d.Unit), seconds)
end

-- Moves ----------------------------------------------------------------------------------------------------------------

local function breath(b: Boss, token: number, target: Player?)
	local S = b.def.Breath
	local r = target and aliveRoot(target)
	local dir = if r then flat(r.Position - b.body.Position) else flat(b.body.CFrame.LookVector)
	dir = if dir.Magnitude > 0.5 then dir.Unit else flat(b.home.LookVector).Unit
	faceTo(b, b.body.Position + dir * 10, 0.3)
	local tell = tellTime(b, S.Tell)
	say(b, "Attack")
	local from = b.body.Position + dir * (b.def.BodySize.Z / 2)
	setMove(b, "Breath", tell, from + dir * S.Length)
	local half = math.rad(S.Arc / 2)
	for i = -2, 2 do
		local d = CFrame.fromAxisAngle(Vector3.yAxis, half * i / 2):VectorToWorldSpace(dir)
		tellStrip(b, from, d, 4, S.Length, tell)
	end
	task.wait(tell)
	if not live(b, token) then
		return
	end
	clearTells(b)
	for _, p in fighters(b) do
		local pr, hum = aliveRoot(p)
		if pr and hum and nearFloor(b, pr) then
			local v = flat(pr.Position - from)
			if v.Magnitude <= S.Length and (v.Magnitude < 2.5 or v.Unit:Dot(dir) >= math.cos(half + 0.1)) then
				hurt(b, p, hum, S.Damage)
				push(p, from, S.Push, 14)
			end
		end
	end
	task.wait(0.9) -- the flames roll on a moment (FireBoss.client)
end

local function tail(b: Boss, token: number)
	local S = b.def.Tail
	local at = b.body.Position
	local tell = tellTime(b, S.Tell)
	say(b, "Attack")
	setMove(b, "Tail", tell, at)
	tellCircle(b, at, S.Radius, tell)
	task.wait(tell)
	if not live(b, token) then
		return
	end
	clearTells(b)
	BossKit.Wave(b.model, Vector3.new(at.X, b.floorY, at.Z), S.Radius, 0.5)
	for _, p in fighters(b) do
		local pr, hum = aliveRoot(p)
		if pr and hum and nearFloor(b, pr) and hum.FloorMaterial ~= Enum.Material.Air and (flat(pr.Position) - flat(at)).Magnitude <= S.Radius then
			hurt(b, p, hum, S.Damage)
			push(p, at, S.Push, 24)
		end
	end
end

local function charge(b: Boss, token: number, target: Player?)
	local S = b.def.Charge
	local r = target and aliveRoot(target)
	local start = b.body.Position
	local dir = if r then flat(r.Position - start) else flat(b.body.CFrame.LookVector)
	dir = if dir.Magnitude > 0.5 then dir.Unit else flat(b.home.LookVector).Unit
	local stop = clampArena(b, start + dir * S.Length)
	local len = (flat(stop) - flat(start)).Magnitude
	if len < 6 then
		return tail(b, token) -- no room to roll: a tail whip instead
	end
	faceTo(b, stop, 0.3)
	local tell = tellTime(b, S.Tell)
	say(b, "Attack")
	setMove(b, "Charge", tell, stop)
	tellStrip(b, start, dir, S.Width, len + b.def.BodySize.Z / 2, tell)
	task.wait(tell)
	if not live(b, token) then
		return
	end
	clearTells(b)
	local endCF = CFrame.lookAt(Vector3.new(stop.X, start.Y, stop.Z), Vector3.new(stop.X, start.Y, stop.Z) + dir)
	moveBody(b, endCF, S.Seconds, Enum.EasingStyle.Quad)
	local hit: { [Player]: boolean } = {}
	local t0 = os.clock()
	while os.clock() - t0 < S.Seconds + 0.1 do
		task.wait(0.05)
		if not live(b, token) then
			return
		end
		local pos = b.body.Position
		for _, p in fighters(b) do
			local pr, hum = aliveRoot(p)
			if pr and hum and not hit[p] and nearFloor(b, pr) then
				local rel = b.body.CFrame:PointToObjectSpace(pr.Position)
				if math.abs(rel.X) <= S.Width / 2 + 1 and math.abs(rel.Z) <= b.def.BodySize.Z / 2 + 2 then
					hit[p] = true
					hurt(b, p, hum, S.Damage)
					push(p, pos, S.Push, 26)
				end
			end
		end
	end
	-- walk back home
	moveBody(b, b.home, 1.6)
	task.wait(0.6)
end

-- Things that land on circles: Mardi Gras beads (Big Mardi) or burning fuel blobs (Scorchbill, from the air).
local function rain(b: Boss, token: number, move: string, list: { Player })
	local S = b.def[move]
	local airborne = move == "Spit"
	if airborne then
		setUp(b, true)
		moveBody(b, b.home + Vector3.new(0, S.Height, 0), 0.8)
	end
	local spots: { Vector3 } = {}
	for _, p in list do
		local r = aliveRoot(p)
		if r and #spots < S.Count then
			table.insert(spots, clampArena(b, r.Position))
		end
	end
	while #spots < S.Count do
		local a = math.random() * math.pi * 2
		local dist = 6 + math.random() * (S.Spread - 6)
		table.insert(spots, clampArena(b, b.home.Position + Vector3.new(math.cos(a) * dist, 0, math.sin(a) * dist)))
	end
	local tell = tellTime(b, S.Tell)
	say(b, "Attack")
	setMove(b, move, tell, spots[1])
	for _, s in spots do
		tellCircle(b, s, S.Radius, tell)
	end
	local from = if airborne then b.home.Position + Vector3.new(0, S.Height, 0) else front(b) + Vector3.new(0, 3, 0)
	for _, p in fighters(b) do
		remote:FireClient(p, "Throw", b.key, from, spots, now() + tell, move)
	end
	task.wait(tell)
	if not live(b, token) then
		return
	end
	clearTells(b)
	for _, p in fighters(b) do
		local pr, hum = aliveRoot(p)
		if pr and hum and nearFloor(b, pr) then
			for _, s in spots do
				if (flat(pr.Position) - flat(s)).Magnitude <= S.Radius then
					hurt(b, p, hum, S.Damage)
					push(p, s, S.Push, 16)
					break
				end
			end
		end
	end
	if airborne then
		task.wait(0.4)
		if not live(b, token) then
			return
		end
		moveBody(b, b.home, 0.9)
		task.wait(0.9)
		setUp(b, false)
	end
end

local function addHazard(b: Boss, at: Vector3)
	local H = b.def.Hazard
	if #b.hazards >= H.Max then
		local oldest = table.remove(b.hazards, 1)
		if oldest then
			oldest.part:Destroy()
		end
	end
	local p = deco(b.model, "Burning", Vector3.new(0.3, H.Radius * 2, H.Radius * 2), CFrame.new(Vector3.new(at.X, b.floorY + 0.12, at.Z)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 120, 30), Enum.Material.Neon, Enum.PartType.Cylinder)
	p.Transparency = 0.25
	local fire = Instance.new("Fire")
	fire.Size = H.Radius * 1.4
	fire.Heat = 9
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
	fire.Parent = p
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Range = H.Radius * 3
	light.Brightness = 1.5
	light.Parent = p
	table.insert(b.hazards, { part = p, untilT = os.clock() + H.Seconds, nextTick = 0 })
end

local function dive(b: Boss, token: number, target: Player?)
	local S = b.def.Dive
	setUp(b, true)
	local up = b.home + Vector3.new(0, S.Height, 0)
	moveBody(b, up, S.Climb)
	task.wait(S.Climb)
	if not live(b, token) then
		return
	end
	local r = target and aliveRoot(target)
	local aim = if r then clampArena(b, r.Position) else b.home.Position
	-- a line across the pad through the target, from one side to the other
	local a = math.random() * math.pi * 2
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	local startP = clampArena(b, aim - dir * S.Length / 2)
	local endP = clampArena(b, aim + dir * S.Length / 2)
	local len = (flat(endP) - flat(startP)).Magnitude
	if len < 10 then
		endP = clampArena(b, aim + dir * 20)
		startP = clampArena(b, aim - dir * 20)
		len = (flat(endP) - flat(startP)).Magnitude
	end
	dir = flat(endP - startP).Unit
	local tell = tellTime(b, S.Tell)
	say(b, "Attack")
	setMove(b, "Dive", tell, endP)
	tellStrip(b, startP, dir, S.Width, len, tell)
	moveBody(b, CFrame.lookAt(startP + Vector3.new(0, S.Height, 0), startP + Vector3.new(0, S.Height, 0) + dir), tell * 0.8)
	task.wait(tell)
	if not live(b, token) then
		return
	end
	clearTells(b)
	local low = b.def.BodySize.Y / 2 + 1
	moveBody(b, CFrame.lookAt(startP + Vector3.new(0, low, 0), startP + Vector3.new(0, low, 0) + dir), 0.25)
	task.wait(0.25)
	if not live(b, token) then
		return
	end
	moveBody(b, CFrame.lookAt(endP + Vector3.new(0, low, 0), endP + Vector3.new(0, low, 0) + dir), S.Seconds, Enum.EasingStyle.Linear)
	local hit: { [Player]: boolean } = {}
	local t0 = os.clock()
	local hazard = (b.def.Phases[b.phase] or {}).Hazard == true
	local dropped = 0
	while os.clock() - t0 < S.Seconds do
		task.wait(0.05)
		if not live(b, token) then
			return
		end
		local pos = b.body.Position
		if hazard and dropped < 3 and os.clock() - t0 >= S.Seconds * (dropped + 0.5) / 3 then
			dropped += 1
			addHazard(b, pos) -- the last phase: the dive leaves a line of fire
		end
		for _, p in fighters(b) do
			local pr, hum = aliveRoot(p)
			if pr and hum and not hit[p] and nearFloor(b, pr) and (flat(pr.Position) - flat(pos)).Magnitude <= S.Width / 2 + 2 then
				hit[p] = true
				hurt(b, p, hum, S.Damage)
				push(p, pos, S.Push, 24)
			end
		end
	end
	-- back up and round to her spot
	moveBody(b, b.home + Vector3.new(0, S.Height * 0.6, 0), 0.8)
	task.wait(0.8)
	if not live(b, token) then
		return
	end
	moveBody(b, b.home, 0.8)
	task.wait(0.8)
	setUp(b, false)
end

local function gust(b: Boss, token: number)
	local S = b.def.Gust
	local at = b.body.Position
	local tell = tellTime(b, S.Tell)
	say(b, "Attack")
	setMove(b, "Gust", tell, at)
	tellCircle(b, at, S.Radius, tell)
	task.wait(tell)
	if not live(b, token) then
		return
	end
	clearTells(b)
	BossKit.Wave(b.model, Vector3.new(at.X, b.floorY, at.Z), S.Radius, 0.6)
	for _, p in fighters(b) do
		local pr, hum = aliveRoot(p)
		if pr and hum and nearFloor(b, pr) and (flat(pr.Position) - flat(at)).Magnitude <= S.Radius then
			hurt(b, p, hum, S.Damage)
			push(p, at, S.Push, 30)
		end
	end
end

-- One attack, then the weak-spot window, then a breather until the next attack.
local function attack(b: Boss, list: { Player })
	local token = b.token
	b.busy = true
	local moves = (b.def.Phases[b.phase] or b.def.Phases[1]).Moves
	local move = moves[math.random(1, #moves)]
	local target = pickTarget(list)
	if move == "Breath" then
		breath(b, token, target)
	elseif move == "Tail" then
		tail(b, token)
	elseif move == "Charge" then
		charge(b, token, target)
	elseif move == "Beads" or move == "Spit" then
		rain(b, token, move, list)
	elseif move == "Dive" then
		dive(b, token, target)
	else
		gust(b, token)
	end
	if not live(b, token) then
		return
	end
	local open = (b.def.OpenAfter :: any)[move] or b.def.OpenSeconds
	if open > 0 then
		setMove(b, "Open", open)
		setWeak(b, true)
		BossKit.Mood(b.model, "Stagger")
		task.wait(open)
		if not live(b, token) then
			return
		end
		setWeak(b, false)
	end
	setMove(b, "Idle")
	BossKit.Mood(b.model, "Taunt")
	b.nextAttack = os.clock() + b.def.Gap * speed(b)
	b.busy = false
end

-- Specimen X's alien crew ---------------------------------------------------------------------------------------------
-- Each grunt is a Model "Grunt" (tag AlienGrunt; attributes Health, MaxHealth, Work, Shoot) with an invisible box
-- "Body" the client's look rides on. While the dragon sleeps they "work" at the tank; in the fight they walk to keep
-- Keep studs from a crew player, aim a red circle (Tell) and zap it; the dragon's own warnings hit them too.

local function gruntMove(g: Model, to: Vector3, seconds: number)
	local gb = g.PrimaryPart :: BasePart?
	if not gb then
		return
	end
	local d = flat(to - gb.Position)
	local look = if d.Magnitude > 0.2 then d.Unit else flat(gb.CFrame.LookVector)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	TweenService:Create(gb, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + look) }):Play()
end

local function spawnGrunt(b: Boss, at: Vector3, work: Vector3?): Model
	local G = b.def.Grunts
	local g = Instance.new("Model")
	g.Name = "Grunt"
	local y = b.floorY + 2.4
	local gb = part(g, "Body", Vector3.new(2, 4.8, 1.6), CFrame.new(at.X, y, at.Z), Color3.fromRGB(150, 160, 170))
	gb.Transparency = 1
	gb.CanCollide = false
	gb.CanTouch = false
	g.PrimaryPart = gb
	g:SetAttribute("Health", G.Health)
	g:SetAttribute("MaxHealth", G.Health)
	g:SetAttribute("Work", work ~= nil)
	g.Parent = b.model
	CollectionService:AddTag(g, "AlienGrunt")
	table.insert(b.grunts, g)
	if work then
		gruntMove(g, Vector3.new(work.X, work.Y + 2.4, work.Z), 0.1)
	end
	return g
end

local function clearGrunts(b: Boss)
	for _, g in b.grunts do
		g:Destroy()
	end
	table.clear(b.grunts)
end

-- the sleeping lab: one alien at each work spot
local function workGrunts(b: Boss)
	clearGrunts(b)
	local G = b.def.Grunts
	if not G then
		return
	end
	for i = 1, math.min(G.Count, #b.workSpots) do
		spawnGrunt(b, b.workSpots[i], b.workSpots[i])
	end
end

function hurtGrunt(b: Boss, g: Model, amount: number, by: Player?)
	local hp = math.max(0, (g:GetAttribute("Health") or 0) - amount)
	g:SetAttribute("Health", hp)
	g:SetAttribute("HitAt", now())
	if hp > 0 then
		return
	end
	local i = table.find(b.grunts, g)
	if i then
		table.remove(b.grunts, i)
	end
	g:SetAttribute("Down", true)
	if by then
		InventoryService.Add(by, "Coins", b.def.Grunts.Coins)
	end
	b.nextGrunt = math.max(b.nextGrunt, os.clock() + b.def.Grunts.Respawn)
	task.delay(1.6, function()
		g:Destroy()
	end)
end

-- one grunt's turn (every fight-loop step): walk toward a crew player, shoot when ready
local function stepGrunt(b: Boss, g: Model, list: { Player }, t: number)
	local G = b.def.Grunts
	local gb = g.PrimaryPart :: BasePart?
	if not gb or (g:GetAttribute("Health") or 0) <= 0 then
		return
	end
	local moveAt = (g:GetAttribute("MoveAt") or 0) :: number
	if t >= moveAt then
		g:SetAttribute("MoveAt", t + 1)
		local best: BasePart?, bestD = nil, math.huge
		for _, p in list do
			local r = aliveRoot(p)
			if r and nearFloor(b, r) then
				local d = (flat(r.Position) - flat(gb.Position)).Magnitude
				if d < bestD then
					best, bestD = r, d
				end
			end
		end
		if best then
			local away = flat(gb.Position - (best :: BasePart).Position)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			local want = clampArena(b, (best :: BasePart).Position + away * G.Keep)
			local step = flat(want - gb.Position)
			if step.Magnitude > G.Speed then
				step = step.Unit * G.Speed
			end
			gruntMove(g, Vector3.new(gb.Position.X + step.X, b.floorY + 2.4, gb.Position.Z + step.Z), 1)
		end
	end
	local shootAt = (g:GetAttribute("ShootAt") or (t + math.random() * G.ShootEvery)) :: number
	if g:GetAttribute("ShootAt") == nil then
		g:SetAttribute("ShootAt", shootAt)
	end
	if t < shootAt then
		return
	end
	g:SetAttribute("ShootAt", t + G.ShootEvery * (0.8 + math.random() * 0.4))
	local who = pickTarget(list)
	local r = who and aliveRoot(who)
	if not (who and r) or (flat(r.Position) - flat(gb.Position)).Magnitude > G.Range then
		return
	end
	local at = clampArena(b, r.Position)
	g:SetAttribute("Shoot", at)
	g:SetAttribute("ShootTell", now())
	local tell = tellCircle(b, at, G.Radius, G.Tell, true)
	task.delay(tell, function()
		if b.state ~= "Fight" or not g.Parent or (g:GetAttribute("Health") or 0) <= 0 then
			return
		end
		g:SetAttribute("Zap", now())
		for _, p in fighters(b) do
			local pr, hum = aliveRoot(p)
			if pr and hum and nearFloor(b, pr) and (flat(pr.Position) - flat(at)).Magnitude <= G.Radius then
				hurt(b, p, hum, G.Damage)
			end
		end
	end)
end

local function stepGrunts(b: Boss, list: { Player }, t: number)
	local G = b.def.Grunts
	if not G then
		return
	end
	if #b.grunts < G.Count and t >= b.nextGrunt and b.saucer then
		b.nextGrunt = t + G.Respawn
		local s = b.saucer :: Vector3
		local g = spawnGrunt(b, s, nil)
		g:SetAttribute("MoveAt", t + 0.5)
	end
	for _, g in table.clone(b.grunts) do
		g:SetAttribute("Work", false)
		stepGrunt(b, g, list, t)
	end
end

-- a swing that is not on the open weak spot: the nearest alien in reach takes it
local function hitGrunt(b: Boss, player: Player, r: BasePart): boolean
	if not b.def.Grunts then
		return false
	end
	local best: Model?, bestD = nil, b.def.HitRange * 0.6
	for _, g in b.grunts do
		local gb = g.PrimaryPart
		if gb and (g:GetAttribute("Health") or 0) > 0 then
			local d = (gb.Position - r.Position).Magnitude
			if d < bestD then
				best, bestD = g, d
			end
		end
	end
	if not best then
		return false
	end
	local damage = GearService.Damage(player, b.def.HitDamage, "Boss")
	hurtGrunt(b, best, damage, player)
	HitMarkerService.Show(player, (best.PrimaryPart :: BasePart).Position, damage, nil, false)
	remote:FireClient(player, "Hit", true, "alien")
	return true
end

-- The switch: the move in flight stops, it crashes / flops, the weak spot stays open.
local function stun(b: Boss, by: Player)
	local S = b.def.Switch
	b.token += 1
	local token = b.token
	b.busy = true
	clearTells(b)
	b.switchAt = os.clock() + S.Cooldown
	b.model:SetAttribute("SwitchReady", false)
	b.model:SetAttribute("Flash", now())
	-- the runway lights / the gas valve light flare
	for _, l in b.lights do
		l.Color = Color3.fromRGB(255, 250, 220)
		l.Material = Enum.Material.Neon
		local g = l:FindFirstChildOfClass("PointLight")
		if g then
			g.Brightness = 6
			g.Range = 26
		end
	end
	task.delay(1.6, function()
		for _, l in b.lights do
			l.Color = Color3.fromRGB(120, 110, 70)
			l.Material = Enum.Material.Glass
			local g = l:FindFirstChildOfClass("PointLight")
			if g then
				g.Brightness = 0.4
				g.Range = 10
			end
		end
	end)
	say(b, "Stun")
	local pos = b.body.Position
	local ground = clampArena(b, pos)
	local look = flat(b.body.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local downAt = Vector3.new(ground.X, b.home.Position.Y, ground.Z)
	moveBody(b, CFrame.lookAt(downAt, downAt + look), if b.up then 0.6 else 0.2, Enum.EasingStyle.Bounce)
	setUp(b, false)
	setMove(b, "Down", S.Stun)
	BossKit.Mood(b.model, "Stagger")
	setWeak(b, true)
	ShipsLogService.AddEntry(by, b.def.StunLog or (if b.key == "Scorchbill" then "Runway lights! Scorchbill crashed: hit her chest!" else "Gas off! Big Mardi chokes: hit its head!"))
	task.wait(S.Stun)
	if not live(b, token) then
		return
	end
	setWeak(b, false)
	moveBody(b, b.home, 1.2)
	setMove(b, "Idle")
	b.nextAttack = os.clock() + b.def.Gap * speed(b) + 0.6
	b.busy = false
end

local function onSwitch(b: Boss, player: Player)
	if b.state ~= "Fight" or RaftService.GetPlayRaft(player) ~= b.raft then
		return
	end
	local r = aliveRoot(player)
	if not r then
		return
	end
	if os.clock() < b.switchAt then
		remote:FireClient(player, "Note", "Not ready yet...")
		return
	end
	if b.def.Switch.NeedsUp and not b.up then
		remote:FireClient(player, "Note", "Wait till she flies!")
		return
	end
	task.spawn(stun, b, player)
end

local function reset(b: Boss)
	b.token += 1
	b.busy = false
	clearTells(b)
	setWeak(b, false)
	setUp(b, false)
	for _, h in b.hazards do
		h.part:Destroy()
	end
	table.clear(b.hazards)
	b.health = b.maxHealth
	b.phase = 1
	b.saidLow = false
	b.emptySince = nil
	b.model:SetAttribute("Phase", 1)
	moveBody(b, b.sleep, 1.5)
	setMove(b, "Idle")
	setState(b, "Sleep")
	b.retryAt = os.clock() + b.def.RetrySeconds
	workGrunts(b)
end

local function win(b: Boss)
	local players = fighters(b)
	b.token += 1
	b.busy = false
	clearTells(b)
	setWeak(b, false)
	for _, h in b.hazards do
		h.part:Destroy()
	end
	table.clear(b.hazards)
	setMove(b, "Idle")
	setState(b, "Won")
	b.model:SetAttribute("Phase", nil)
	b.raft:SetAttribute("Beat_" .. b.key, true) -- run goal + trophy (Config.RUN_GOAL_BOSSES, BOSS_TROPHY)
	-- Specimen X: the aliens run back to their saucer and are gone
	for _, g in b.grunts do
		g:SetAttribute("Flee", true)
		if b.saucer then
			gruntMove(g, (b.saucer :: Vector3) + Vector3.new(0, 2.4, 0), 1.5)
		end
		task.delay(1.6, function()
			g:Destroy()
		end)
	end
	table.clear(b.grunts)
	say(b, "Beaten")
	local burst = b.body.Position + Vector3.new(0, 3, 0)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") ~= true and RaftService.GetPlayRaft(p) == b.raft then
			GearService.GrantPostBossShield(p)
		end
	end
	for _, p in players do
		for item, n in b.def.Reward do
			InventoryService.Add(p, item, n)
		end
		ShipsLogService.AddEntry(p, b.def.LogEntry)
		remote:FireClient(p, "Loot", burst, b.def.Reward)
		remote:FireClient(p, "Won", b.def.WinLine)
	end
	-- it leaves: Big Mardi crawls out of the doors into the bay, Scorchbill flies off over the sea
	task.delay(3, function()
		if not b.model.Parent then
			return
		end
		local out = b.arena * CFrame.new(0, 0, -b.half.Y - 40)
		if b.key == "Scorchbill" then
			setUp(b, true)
			moveBody(b, CFrame.new(out.Position + Vector3.new(0, 60, 0)), 5)
		else
			moveBody(b, CFrame.lookAt(out.Position + Vector3.new(0, -6, 0), out.Position + out.LookVector * 10 + Vector3.new(0, -6, 0)), 6)
		end
	end)
end

local function phaseUp(b: Boss, phase: number)
	b.phase = phase
	b.token += 1
	b.busy = false
	clearTells(b)
	setWeak(b, false)
	setUp(b, false)
	moveBody(b, b.home, 0.8)
	b.model:SetAttribute("Phase", phase)
	setMove(b, "Idle")
	BossKit.Mood(b.model, "Roar")
	say(b, "Angry")
	b.nextAttack = os.clock() + b.def.PhasePause
	b.nextHazard = os.clock() + 1
end

local function stepHazards(b: Boss)
	if #b.hazards == 0 then
		return
	end
	local H = b.def.Hazard
	local t = os.clock()
	for i = #b.hazards, 1, -1 do
		local h = b.hazards[i]
		if t >= h.untilT or h.part:GetAttribute("Out") == true then -- Out: hosed down by a Deck Pump Hose (DeckDefenseService)
			h.part:Destroy()
			table.remove(b.hazards, i)
		elseif t >= h.nextTick then
			h.nextTick = t + H.Tick
			for _, p in fighters(b) do
				local pr, hum = aliveRoot(p)
				if pr and hum and nearFloor(b, pr) and (flat(pr.Position) - flat(h.part.Position)).Magnitude <= H.Radius then
					hurt(b, p, hum, H.Damage)
				end
			end
		end
	end
end

local function fightLoop(b: Boss)
	while b.state == "Fight" and b.model.Parent do
		local list = fighters(b)
		syncFighters(b)
		local t = os.clock()
		if #list == 0 then
			b.emptySince = b.emptySince or t
			if t - (b.emptySince :: number) >= b.def.LeaveGrace then
				reset(b)
				return
			end
		else
			b.emptySince = nil
			if not b.busy and t >= b.nextAttack then
				task.spawn(attack, b, list)
			end
			-- the last phase: burning patches (Big Mardi's leaking tank, Scorchbill's burning fuel tank)
			if (b.def.Phases[b.phase] or {}).Hazard == true and t >= b.nextHazard then
				b.nextHazard = t + b.def.Hazard.Every
				local who = list[math.random(1, #list)]
				local r = aliveRoot(who)
				if r then
					local jitter = Vector3.new(math.random() * 8 - 4, 0, math.random() * 8 - 4)
					addHazard(b, clampArena(b, r.Position + jitter))
				end
			end
		end
		b.model:SetAttribute("SwitchReady", t >= b.switchAt and (not b.def.Switch.NeedsUp or b.up))
		stepHazards(b)
		if #list > 0 then
			stepGrunts(b, list, t)
		end
		task.wait(0.15)
	end
end

local function wake(b: Boss, by: Player)
	if b.state ~= "Sleep" or b.waking or os.clock() < b.retryAt then
		return
	end
	b.waking = true
	local crew = fighters(b)
	b.maxHealth = b.def.HpPerPlayer * math.clamp(#crew, 1, Config.CREW_SIZE)
	b.health = b.maxHealth
	b.phase = 1
	b.saidLow = false
	b.model:SetAttribute("Phase", 1)
	CutsceneService.PlayForCrew(by, b.def.IntroCutscene, b.arena)
	task.delay(b.def.NoticeDelay, function()
		b.waking = false
		if not b.model.Parent or b.state ~= "Sleep" then
			return
		end
		b.token += 1
		b.busy = false
		b.switchAt = 0
		b.nextHazard = 0
		b.nextAttack = os.clock() + b.def.FirstAttackDelay
		moveBody(b, b.home, 1.2) -- Scorchbill jumps down off the tank; Big Mardi gets up; Specimen X breaks out
		b.nextGrunt = os.clock() + 2
		setState(b, "Fight")
		BossKit.Mood(b.model, "Roar")
		say(b, "Wake")
		task.spawn(fightLoop, b)
	end)
end

-- Build / drop ---------------------------------------------------------------------------------------------------------

local function build(raft: Model, key: string): Boss?
	local def = (F :: any)[key]
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	local town = Places.TownOf(raft) or Vector3.new(x, 0, z)
	local middle = Vector3.new(town.X, Config.LANDMARK_BASE_Y, town.Z)
	local base: CFrame
	if def.Arena == "FuelPad" then
		local at = town + Places.Offset(def.AirstripBearing, def.AirstripDistance)
		local strip = CFrame.lookAt(Vector3.new(at.X, Config.LANDMARK_BASE_Y, at.Z), middle)
		base = strip * CFrame.new(def.PadOffset)
	else
		local at = town + Places.Offset(def.Bearing, def.Distance * Config.MAP_SPREAD)
		base = CFrame.lookAt(Vector3.new(at.X, Config.LANDMARK_BASE_Y, at.Z), middle)
	end
	local folder = Instance.new("Folder")
	folder.Name = key
	local arenaModel = Instance.new("Model")
	arenaModel.Name = "Arena"
	arenaModel:SetAttribute("RaftName", raft.Name)
	arenaModel:SetAttribute("BossFightRaft", raft.Name)
	arenaModel.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local b = {
		key = key,
		def = def,
		raft = raft,
		folder = folder,
		state = "Sleep",
		health = def.HpPerPlayer,
		maxHealth = def.HpPerPlayer,
		phase = 1,
		busy = false,
		nextAttack = 0,
		emptySince = nil,
		retryAt = 0,
		waking = false,
		saidLow = false,
		token = 0,
		tells = {},
		up = false,
		switchAt = 0,
		nextHazard = 0,
		hazards = {},
		lights = {},
		tower = nil,
		grunts = {},
		nextGrunt = 0,
		saucer = nil,
		workSpots = {},
	} :: any
	local switch: BasePart, half: Vector2
	local floorY = base.Position.Y + 2
	local home: CFrame, sleep: CFrame
	local bodyY = floorY + def.BodySize.Y / 2
	if def.Arena == "FuelPad" then
		local nest: Vector3
		switch, half, nest = buildPad(arenaModel, base, b)
		home = base * CFrame.new(0, bodyY - base.Position.Y, 4) -- middle of the pad, facing the entrance (-Z)
		sleep = CFrame.new(nest + Vector3.new(0, def.BodySize.Y / 2, 0)) * (base - base.Position)
		local airstripBase = base * CFrame.new(-def.PadOffset)
		b.tower = (airstripBase * CFrame.new(22, 35, -6)).Position -- OuterRingService's tower beacon spot
	elseif def.Arena == "Hatchery" then
		local tank: Vector3, saucer: Vector3, spots: { Vector3 }
		switch, half, tank, saucer, spots = buildHatchery(arenaModel, base)
		table.insert(b.lights, switch)
		home = base * CFrame.new(0, bodyY - base.Position.Y, 2)
		sleep = CFrame.new(Vector3.new(tank.X, floorY + 3 + def.BodySize.Y / 2, tank.Z)) * (base - base.Position) -- curled in the tank
		b.saucer = saucer
		b.workSpots = spots
	else
		switch, half = buildBarn(arenaModel, base)
		table.insert(b.lights, switch)
		home = base * CFrame.new(0, bodyY - base.Position.Y, 8)
		sleep = home
	end
	-- Organic Terrain island foundation + underwater reef topography down to seabed (no rectangular slabs!)
	local seaY = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	BiomeWorld.SculptIsland(base, half, seaY, floorY, Enum.Material.Concrete, Enum.Material.Rock, 10, 10, string.byte(key, 1) * 61)
	BiomeWorld.PopulateSeabed(arenaModel, base, math.max(half.X, half.Y) + 10, seaY, string.byte(key, 1) * 67)
	arenaModel.Parent = folder
	local model = Instance.new("Model")
	model.Name = key
	local body = part(model, "Body", def.BodySize, sleep, Color3.fromRGB(90, 90, 70))
	body.Transparency = 1
	body.CanTouch = false
	local weak = part(model, "Weak", def.WeakSize, body.CFrame * CFrame.new(def.WeakOffset), WEAK_OFF, Enum.Material.Neon, Enum.PartType.Ball)
	weak.Anchored = false
	weak.CanCollide = false
	weak.CanTouch = false
	weak.Massless = true
	weak.Transparency = 1
	local w = Instance.new("WeldConstraint")
	w.Part0 = body
	w.Part1 = weak
	w.Parent = weak
	CollectionService:AddTag(weak, "BossWeakSpot")
	local light = Instance.new("PointLight")
	light.Color = WEAK_ON
	light.Range = 14
	light.Brightness = 3
	light.Enabled = false
	light.Parent = weak
	model.PrimaryPart = body
	model:SetAttribute("Key", key)
	model:SetAttribute("BossName", def.Name)
	model:SetAttribute("Difficulty", def.Difficulty)
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("BossFightRaft", raft.Name)
	model:SetAttribute("Home", home)
	model:SetAttribute("Arena", base)
	model:SetAttribute("Phase", 1)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = folder
	CollectionService:AddTag(model, "BossBar")
	CollectionService:AddTag(model, "FireBoss")
	b.model = model
	b.body = body
	b.weak = weak
	b.home = home
	b.sleep = sleep
	b.arena = base * CFrame.new(0, 2, 0)
	b.floorY = floorY
	b.half = half
	local S = def.Switch
	local pp = prompt(switch, S.Icon .. " " .. S.Text, S.Hold, S.Range)
	pp.Triggered:Connect(function(player: Player)
		onSwitch(b, player)
	end)
	setWeak(b, false)
	setMove(b, "Idle")
	setState(b, "Sleep")
	workGrunts(b)
	return b
end

local function drop(raft: Model, key: string?)
	local list = bosses[raft]
	if not list then
		return
	end
	for k, b in list do
		if key == nil or k == key then
			b.token += 1
			clearFighters(b)
			b.state = "Gone"
			b.folder:Destroy()
			list[k] = nil
		end
	end
	if next(list) == nil then
		bosses[raft] = nil
		local f = root:FindFirstChild(raft.Name)
		if f then
			f:Destroy()
		end
	end
end

local function ensure(raft: Model, key: string)
	local def = (F :: any)[key]
	if not def or not raft.Parent then
		return
	end
	local list = bosses[raft]
	if list and list[key] then
		return
	end
	local flag = def.AfterFlag
	if typeof(flag) == "string" and raft:GetAttribute(flag) ~= true then
		return -- not happened yet for this crew
	end
	local ok, b = pcall(build, raft, key)
	if not ok then
		warn("[FireBossService] build failed", key, b)
		return
	end
	if not b then
		return
	end
	bosses[raft] = bosses[raft] or {}
	bosses[raft][key] = b
	local rf = root:FindFirstChild(raft.Name)
	if not rf then
		rf = Instance.new("Folder")
		rf.Name = raft.Name
		rf.Parent = root
	end
	b.folder.Parent = rf
	-- Scorchbill: the bolt on the tower the moment it happens (crew on the raft sees it far off)
	if key == "Scorchbill" and b.tower then
		for _, p in Players:GetPlayers() do
			if RaftService.GetPlayRaft(p) == raft then
				remote:FireClient(p, "Strike", b.tower)
			end
		end
	end
end

local function findBoss(player: Player, key: any): Boss?
	if typeof(key) ~= "string" then
		return nil
	end
	local raft = RaftService.GetPlayRaft(player)
	local list = raft and bosses[raft]
	return list and list[key]
end

local function onHit(player: Player, b: Boss, gun: boolean)
	if b.state ~= "Fight" or RaftService.GetPlayRaft(player) ~= b.raft then
		return
	end
	local t = os.clock()
	if not gun and t - (lastHit[player] or 0) < b.def.HitCooldown then
		return
	end
	if not gun then
		lastHit[player] = t
	end
	local r = aliveRoot(player)
	if not r then
		return
	end
	local open = b.weak:GetAttribute("Open") == true
	if gun and not open then
		return
	end
	if open and (gun or (r.Position - b.weak.Position).Magnitude <= b.def.HitRange) then
		local damage = GearService.Damage(player, b.def.HitDamage, "Boss")
		b.health = math.max(0, b.health - damage)
		b.model:SetAttribute("Health", b.health)
		HitMarkerService.Show(player, b.weak.Position, damage, nil, true)
		remote:FireClient(player, "Hit", true, "hit")
		if b.health <= 0 then
			win(b)
			return
		end
		local share = b.health / math.max(1, b.maxHealth)
		local want = b.phase
		for i, ph in b.def.Phases do
			if i > b.phase and share <= ph.At then
				want = i
			end
		end
		if want > b.phase then
			phaseUp(b, want)
		elseif not b.saidLow and share <= BossVoices.LowShare then
			b.saidLow = true
			say(b, "Low")
		else
			say(b, "Hurt")
		end
	elseif not gun and hitGrunt(b, player, r) then
		return
	elseif (r.Position - b.body.Position).Magnitude <= b.def.BonkRange then
		local rel = b.body.CFrame:PointToObjectSpace(r.Position)
		local half = b.body.Size / 2
		local at = b.body.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z)))
		for _, p in fighters(b) do
			remote:FireClient(p, "Bonk", at)
		end
		remote:FireClient(player, "Hit", false, if open then "too far" else "closed")
	end
end

-- Server API -----------------------------------------------------------------------------------------------------------

-- Tests / Studio: make the boss's place appear now for a raft (sets its AfterFlag).
function FireBossService.Appear(raft: Model, key: string)
	local def = (F :: any)[key]
	if def and typeof(def.AfterFlag) == "string" then
		raft:SetAttribute(def.AfterFlag, true)
	end
	ensure(raft, key)
end

function FireBossService.Get(raft: Model, key: string): Model?
	local list = bosses[raft]
	local b = list and list[key]
	return b and b.model
end

function FireBossService.Init()
	if not F.Enabled then
		return
	end
	root = Instance.new("Folder")
	root.Name = "FireBosses"
	root.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "FireBoss"
	remote.Parent = remotes
	-- Shooters (GunService): a shot on an open weak spot lands like a swing (your own crew's boss only).
	ShotNow.Register("FireBoss", function(inst: Instance): Instance?
		for _, list in bosses do
			for _, b in list do
				if b.weak == inst then
					return inst
				end
				for _, g in b.grunts do
					if inst:IsDescendantOf(g) then
						return g
					end
				end
			end
		end
		return nil
	end, function(player: Player, target: Instance, _at: Vector3)
		local raft = RaftService.GetPlayRaft(player)
		local list = raft and bosses[raft]
		if list then
			for _, b in list do
				if b.weak == target then
					onHit(player, b, true)
				elseif b.state == "Fight" and target:IsA("Model") and table.find(b.grunts, target) then
					local damage = GearService.Damage(player, b.def.HitDamage, "Boss")
					hurtGrunt(b, target, damage, player)
				end
			end
		end
	end)
end

function FireBossService.Start()
	if not F.Enabled then
		return
	end
	remote.OnServerEvent:Connect(function(player: Player, action: any, key: any)
		if action ~= "Hit" then
			return
		end
		local b = findBoss(player, key)
		if b then
			onHit(player, b, false)
		end
	end)
	local rafts = workspace:WaitForChild("Rafts")
	local function watch(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		for _, key in F.Order do
			task.defer(ensure, raft, key)
			local flag = (F :: any)[key].AfterFlag
			if typeof(flag) == "string" then
				raft:GetAttributeChangedSignal(flag):Connect(function()
					ensure(raft, key)
				end)
			end
		end
		for _, attr in { "OriginZ", "TownZ" } do
			raft:GetAttributeChangedSignal(attr):Connect(function()
				drop(raft)
				for _, key in F.Order do
					ensure(raft, key)
				end
			end)
		end
	end
	for _, r in rafts:GetChildren() do
		watch(r)
	end
	rafts.ChildAdded:Connect(watch)
	rafts.ChildRemoved:Connect(function(r)
		if r:IsA("Model") then
			drop(r)
		end
	end)
	-- Coming near wakes it.
	task.spawn(function()
		while true do
			task.wait(0.4)
			for raft, list in bosses do
				for _, b in list do
					if b.state == "Sleep" and not b.waking and os.clock() >= b.retryAt then
						for _, p in Players:GetPlayers() do
							if RaftService.GetPlayRaft(p) == raft then
								local r = aliveRoot(p)
								if r and (flat(r.Position) - flat(b.home.Position)).Magnitude <= b.def.WakeRange and math.abs(r.Position.Y - b.floorY) < 14 then
									wake(b, p)
									break
								end
							end
						end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
		for _, set in activeFighters do
			set[p] = nil
		end
	end)
end

return FireBossService
