--!strict
-- The outer ring (a/map-wide part 2, A-AI 2026-12-11; brother A: "adding also more main locations too without
-- everything being so cluttered"). Four main places out in the open-sea ring past the far places, each something a
-- Gulf beach town really has, where it would be (docs/map.md §9, story.md "The outer ring"):
--   DriveIn       Starlite Drive-In, on the highway north of town: press ▶ on the projector and the big screen shows
--                 the last thing it showed (the March 14 flood alert, then a Deepwell ad).
--   RadioStation  WAVE 98.1 on the hill: turn on the generator; the mast's red lights blink (a light to steer by) and
--                 the DJ's last tape plays.
--   CoastGuard    Pelican Point Coast Guard station on the Gulf point: lower the lifeboat that never launched; its kit
--                 (a Gold Safe) comes out on the dock.
--   Airstrip      the little airstrip west of town: spin Benny's seaplane propeller; the Fun Day banner rises out of
--                 the water behind it.
-- Built here from Studio AI meshes (CreatureParts keys BannerPlane, SnackBar, DriveInCar, RadioShack, Lifeboat; SpecialMesh
-- FileMesh on Parts) and plain anchored parts, one set per crew town, at town centre + Places.Offset(Bearing, Distance)
-- (Config.OUTER_RING, Distance already x MAP_SPREAD). Nothing in the shared place. Each place is a Model in
-- workspace.OuterRing (tag "OuterPlace", attributes RaftName, Place, Title), drawn light when far (PlaceLod.client,
-- folder OuterRing), and streamed to its own crew (PersistentPerPlayer). Other crews never see it (OuterRing.client).
-- Chests are ChestService chests (CHEST_TIERS). Discovery = DiscoveryService (Places.MapList()).
-- Model attributes the client reads (OuterRing.client): ShowAt (server time a show began), Power (radio on),
-- Spinning (propeller), Lowered (lifeboat down). Part attributes: Blink (radio lights), Spin (rad/s, beacons).
-- The server decides everything: crew, distance (the prompt's), cooldown, once-only lowering.
-- Public: OuterRingService.PlacesFor(raft): { Model }

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ChestService = require(script.Parent:WaitForChild("ChestService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService"))

local OuterRingService = {}

local C = Config.OUTER_RING
local V = Vector3.new
local folder: Folder
local built: { [Model]: { Model } } = {}
local lastShow: { [Model]: number } = {}
local logged: { [Model]: { [string]: boolean } } = {} -- raft -> places whose story line the crew already got

local WHITE = Color3.fromRGB(245, 244, 238)
local CONCRETE = Color3.fromRGB(196, 192, 182)
local WOOD = Color3.fromRGB(168, 116, 70)
local RED = Color3.fromRGB(222, 64, 52)
local ORANGE = Color3.fromRGB(255, 132, 40)
local YELLOW = Color3.fromRGB(255, 210, 60)
local TEAL = Color3.fromRGB(40, 190, 190)
local ROCK = Color3.fromRGB(128, 122, 112)
local GRASS = Color3.fromRGB(112, 194, 88)
local STEEL = Color3.fromRGB(120, 140, 156)

---------------------------------------------------------------- helpers

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A part you can't stand on or bump (signs, beams, small props).
local function deco(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, name, size, cf, color, material)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- A ramp up out of the water: its high end is at +Z of cf (the WedgePart's tall side).
local function ramp(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local w = Instance.new("WedgePart")
	w.Name = "Ramp"
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.Parent = parent
end

local function ladder(parent: Instance, height: number, cf: CFrame)
	local t = Instance.new("TrussPart")
	t.Name = "Ladder"
	t.Anchored = true
	t.Size = V(2, height, 2)
	t.CFrame = cf
	t.Color = Color3.fromRGB(96, 100, 108)
	t.Material = Enum.Material.Metal
	t.Parent = parent
end

local function light(p: BasePart, range: number, brightness: number, color: Color3): PointLight
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = p
	return l
end

-- Big painted words on a face (signs, the screen, the banner). Returns the label so a show can change it.
local function paint(p: BasePart, face: Enum.NormalId, text: string, color: Color3, bg: Color3?): TextLabel
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 16
	g.LightInfluence = 0.6
	g.Parent = p
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = if bg then 0 else 1
	l.BackgroundColor3 = bg or Color3.new(0, 0, 0)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.6
	l.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.06, 0)
	pad.PaddingBottom = UDim.new(0.06, 0)
	pad.Parent = l
	return l
end

-- A Studio AI look (CreatureParts key) at `scale` x its generation size, its middle at cf. Looks only: no collision.
local function look(parent: Instance, key: string, scale: number, cf: CFrame): { [string]: Part }
	local out: { [string]: Part } = {}
	local body = CreatureParts[key]
	if not body then
		warn("[OuterRing] no look", key)
		return out
	end
	for _, piece in body.Parts do
		local p = deco(parent, key .. "_" .. string.gsub(piece.Name, " ", ""), (piece.Size * scale):Max(V(0.1, 0.1, 0.1)), cf * CFrame.new(piece.At * scale), WHITE)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = piece.Mesh
		mesh.TextureId = piece.Tex
		mesh.Scale = V(scale, scale, scale)
		mesh.Parent = p
		out[piece.Name] = p
	end
	return out
end

-- An invisible box you bump into (round a mesh that has no collision of its own).
local function collider(parent: Instance, size: Vector3, cf: CFrame)
	local p = part(parent, "Collider", size, cf, WHITE)
	p.Transparency = 1
	p.CanQuery = false
	p.CanTouch = false
end

local function crewOf(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			table.insert(list, p)
		end
	end
	return list
end

-- A prompt only the place's own crew can use, from close by (the server checks both). Review fix: the crew is the raft
-- itself, not its name (a raft is renamed when its leader leaves and an heir takes it over).
local function prompt(p: BasePart, raft: Model, action: string, object: string, hold: number, onUse: (Player) -> ()): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = object
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.HoldDuration = hold
	pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false
	pr.Parent = p
	pr.Triggered:Connect(function(player: Player)
		if RaftService.GetPlayRaft(player) ~= raft or not p:IsDescendantOf(workspace) then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) or (root.Position - p.Position).Magnitude > pr.MaxActivationDistance + 6 then
			return
		end
		onUse(player)
	end)
	return pr
end

-- Start a show at a place (cooldown per place). Every crewmate gets the place's story line in the Ship's Log once.
local function startShow(m: Model, raft: Model, logText: string): boolean
	local now = os.clock()
	if now - (lastShow[m] or -math.huge) < C.ThingCooldown then
		return false
	end
	lastShow[m] = now
	m:SetAttribute("ShowAt", workspace:GetServerTimeNow())
	local set = logged[raft]
	if not set then
		set = {}
		logged[raft] = set
	end
	local name = tostring(m:GetAttribute("Place"))
	if not set[name] then
		set[name] = true
		for _, mate in crewOf(raft) do
			ShipsLogService.AddEntry(mate, logText)
		end
	end
	return true
end

local function chest(m: Model, raft: Model, at: Vector3, tier: string, id: string)
	local c = ChestService.Add(raft, at, tier, `Outer_{m:GetAttribute("Place")}_{id}`, tostring(m:GetAttribute("Place")), m)
	local bubbles = c:FindFirstChild("Bubbles", true) -- dry deck: no sea-floor bubbles
	if bubbles then
		bubbles:Destroy()
	end
end

---------------------------------------------------------------- the four places
-- Each builder gets the place Model, base (its middle at the sea line; -Z looks at the town middle) and the raft.

local function buildDriveIn(m: Model, base: CFrame, raft: Model)
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	-- the snack bar island (the projection booth is in the snack bar, like a real drive-in), deck top at 4
	part(m, "Pad", V(40, 6, 30), L(0, 1, -18), CONCRETE, Enum.Material.Concrete)
	ramp(m, V(8, 5, 10), L(0, 1.5, -38), CONCRETE, Enum.Material.Concrete)
	look(m, "SnackBar", 1.5, L(0, 13, -20) * CFrame.Angles(0, math.pi, 0))
	collider(m, V(11, 18, 11), L(0, 13, -20))
	local projector = part(m, "Projector", V(3, 3, 4), L(0, 5.5, -8), Color3.fromRGB(60, 64, 76), Enum.Material.Metal)
	local lens = deco(m, "Lens", V(1.6, 1.6, 0.6), L(0, 6, -5.8), Color3.fromRGB(255, 240, 190), Enum.Material.Neon)
	light(lens, 10, 1, Color3.fromRGB(255, 240, 190))
	-- the projector beam to the screen (shows only during a show)
	local from, to = L(0, 6, -5.6).Position, L(0, 24, 29.5).Position
	local beam = deco(m, "Beam", V(2, 2, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
	beam.Transparency = 1
	-- plank walk out to the stage under the screen
	part(m, "Walk", V(6, 1, 25), L(0, 3.5, 9.5), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -2.5, 2.5 } do
		deco(m, "Post", V(1, 6, 1), L(x, 0.5, 9.5), WOOD, Enum.Material.Wood)
	end
	part(m, "Stage", V(64, 1, 8), L(0, 3.5, 26), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -28, -10, 10, 28 } do
		deco(m, "Post", V(1, 6, 1), L(x, 0.5, 26), WOOD, Enum.Material.Wood)
	end
	-- the big screen: the far-off shape; its Front faces the lot and the town
	local screen = part(m, "Screen", V(60, 30, 1.5), L(0, 24, 30.5), WHITE)
	local words = paint(screen, Enum.NormalId.Front, "★ STARLITE ★", Color3.fromRGB(255, 214, 90), Color3.fromRGB(30, 34, 60))
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Front
	glow.Range = 40
	glow.Angle = 80
	glow.Brightness = 2
	glow.Color = Color3.fromRGB(200, 220, 255)
	glow.Enabled = false
	glow.Parent = screen
	part(m, "ScreenTop", V(62, 2, 2.5), L(0, 40, 31), RED)
	part(m, "ScreenBottom", V(62, 2, 2.5), L(0, 8, 31), RED)
	for _, x in { -26, -10, 10, 26 } do
		part(m, "Leg", V(2, 38, 2), L(x, 18, 33), WHITE, Enum.Material.Metal)
	end
	-- the STARLITE sign tower by the highway, with its big bulb (a light you see from home at night)
	part(m, "SignPole", V(2, 46, 2), L(-38, 21, -10), WHITE, Enum.Material.Metal)
	local sign = deco(m, "Sign", V(16, 7, 1.2), L(-38, 36, -10), Color3.fromRGB(30, 34, 60))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		paint(sign, face, "★ STARLITE ★", Color3.fromRGB(255, 214, 90))
	end
	local marquee = deco(m, "Marquee", V(16, 5, 1), L(-38, 29, -10), WHITE)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		paint(marquee, face, "FREE MOVIE · MARCH 14", Color3.fromRGB(200, 40, 40))
	end
	local bulb = deco(m, "Bulb", V(8, 8, 8), L(-38, 45, -10), YELLOW, Enum.Material.Neon)
	bulb.Shape = Enum.PartType.Ball
	light(bulb, 45, 3, Color3.fromRGB(255, 220, 120))
	-- cars still parked facing the screen, half under; each with its speaker post
	for _, c in { { -16, 2, 0.08 }, { 16, -2, -0.1 }, { -30, -40, 0.05 }, { 28, -44, -0.06 } } do
		look(m, "DriveInCar", 1.3, L(c[1], 0.6, c[2]) * CFrame.Angles(0, math.pi + c[3], c[3] * 0.6))
		deco(m, "SpeakerPost", V(0.6, 5, 0.6), L(c[1] + 6, 1, c[2]), STEEL, Enum.Material.Metal)
		deco(m, "Speaker", V(1.4, 1.2, 0.8), L(c[1] + 6, 3.8, c[2]), Color3.fromRGB(70, 70, 80), Enum.Material.Metal)
	end
	chest(m, raft, L(-14, 5, -30).Position, "Lockbox", "Pad")
	chest(m, raft, L(24, 5, 25).Position, "Crate", "Stage")

	prompt(projector, raft, "Play", "🎬 Movie", 0.5, function(player)
		if not startShow(m, raft, "The drive-in's last movie was a flood alert. Then a Deepwell ad.") then
			return
		end
		task.spawn(function()
			beam.Transparency = 0.75
			glow.Enabled = true
			local slides: { string } = C.DriveInSlides
			for _, text in slides do
				if not m.Parent then
					return
				end
				words.Text = text
				task.wait(C.ShowSeconds / #slides)
			end
			words.Text = "★ STARLITE ★"
			beam.Transparency = 1
			glow.Enabled = false
		end)
	end)
end

local function buildRadio(m: Model, base: CFrame, raft: Model)
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	-- the top of the hill, just above the water: grass on rock, deck top at 4
	part(m, "Hill", V(52, 8, 46), L(0, 0, 0), GRASS, Enum.Material.Grass)
	part(m, "Rocks", V(58, 5, 52), L(0, -2.5, 0), ROCK, Enum.Material.Rock)
	deco(m, "Boulder", V(8, 6, 7), L(-24, 3, 20), ROCK, Enum.Material.Rock)
	deco(m, "Boulder", V(7, 5, 8), L(25, 2.5, 18), ROCK, Enum.Material.Rock)
	ramp(m, V(8, 5, 10), L(0, 1.5, -28), ROCK, Enum.Material.Rock)
	-- the studio
	look(m, "RadioShack", 2.2, L(8, 17.2, 8) * CFrame.Angles(0, math.pi, 0))
	collider(m, V(24, 26, 14), L(8, 17.2, 8))
	local sign = deco(m, "Sign", V(14, 4, 0.8), L(10, 8, -14), TEAL)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		paint(sign, face, "📻 WAVE 98.1", WHITE)
	end
	for _, x in { 4, 16 } do
		deco(m, "SignPost", V(0.6, 4, 0.6), L(x, 5, -14), WHITE, Enum.Material.Metal)
	end
	-- the mast: red and white, 70 studs, a ladder up the town side to a little deck with the top light
	for i = 0, 6 do
		part(m, "Mast", V(4, 10, 4), L(-14, 9 + 10 * i, -4), if i % 2 == 0 then RED else WHITE, Enum.Material.Metal)
	end
	ladder(m, 73, L(-14, 40.5, -10)) -- outside the top deck, up past it
	part(m, "TopDeck", V(10, 1, 10), L(-14, 74.5, -4), STEEL, Enum.Material.DiamondPlate)
	part(m, "Rail", V(10, 2.5, 0.4), L(-14, 76.25, 0.8), WHITE, Enum.Material.Metal)
	part(m, "Rail", V(0.4, 2.5, 10), L(-18.8, 76.25, -4), WHITE, Enum.Material.Metal)
	part(m, "Rail", V(0.4, 2.5, 10), L(-9.2, 76.25, -4), WHITE, Enum.Material.Metal)
	deco(m, "Spire", V(1.2, 6, 1.2), L(-10.5, 78, -0.5), RED, Enum.Material.Metal)
	local top = deco(m, "TopLight", V(8, 8, 8), L(-10.5, 84, -0.5), RED, Enum.Material.Neon)
	top.Shape = Enum.PartType.Ball
	top:SetAttribute("Blink", true)
	light(top, 70, 1, Color3.fromRGB(255, 60, 50))
	local mid = deco(m, "MidLight", V(3, 3, 3), L(-11.5, 44, -4), RED, Enum.Material.Neon)
	mid.Shape = Enum.PartType.Ball
	mid:SetAttribute("Blink", true)
	-- the backup generator at the mast foot
	local gen = part(m, "Generator", V(5, 3, 3.5), L(-2, 5.5, -16), YELLOW, Enum.Material.Metal)
	paint(gen, Enum.NormalId.Front, "⚡", Color3.fromRGB(40, 40, 40))
	deco(m, "Exhaust", V(0.6, 2, 0.6), L(-3.5, 8, -16), Color3.fromRGB(70, 70, 70), Enum.Material.Metal)
	local genLight = light(gen, 10, 0, Color3.fromRGB(120, 255, 120))
	-- the DJ's tape, said over the studio while it plays
	local board = Instance.new("BillboardGui")
	board.Name = "Tape"
	board.Size = UDim2.new(24, 0, 4, 0)
	board.StudsOffset = V(0, 13, 0)
	board.MaxDistance = 140
	board.Enabled = false
	board.Adornee = gen
	board.Parent = gen
	local line = Instance.new("TextLabel")
	line.Size = UDim2.fromScale(1, 1)
	line.BackgroundTransparency = 1
	line.TextScaled = true
	line.Font = Enum.Font.FredokaOne
	line.TextColor3 = Color3.fromRGB(255, 240, 160)
	line.TextStrokeTransparency = 0
	line.Parent = board
	chest(m, raft, L(20, 5, -16).Position, "Crate", "Hill")
	chest(m, raft, L(-16, 76, -3).Position, "Lockbox", "Mast") -- a prize for the climb

	local pr: ProximityPrompt
	pr = prompt(gen, raft, "Turn on", "⚡ Power", 1, function(player)
		if not startShow(m, raft, "WAVE 98.1's last tape: Deepwell told the DJ not to say \"flood\". He said it.") then
			return
		end
		m:SetAttribute("Power", true) -- the mast lights blink from now on (OuterRing.client)
		genLight.Brightness = 1.5
		pr.ActionText = "Play tape"
		pr.ObjectText = "📻 Radio"
		task.spawn(function()
			board.Enabled = true
			local lines: { string } = C.RadioLines
			for _, text in lines do
				if not m.Parent then
					return
				end
				line.Text = text
				task.wait(C.ShowSeconds / #lines)
			end
			board.Enabled = false
		end)
	end)
end

local function buildCoastGuard(m: Model, base: CFrame, raft: Model)
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	-- the low rocky point, top at 2; the Gulf is at +Z
	part(m, "Point", V(60, 6, 50), L(0, -1, 0), ROCK, Enum.Material.Rock)
	ramp(m, V(10, 4, 10), L(-6, 0, -30), ROCK, Enum.Material.Rock)
	-- the station: white walls, orange band, red roof you can walk on (top 15)
	local hall = part(m, "Station", V(30, 16, 20), L(-6, 6, -6), WHITE)
	paint(hall, Enum.NormalId.Front, "🛟 COAST GUARD", Color3.fromRGB(30, 60, 140))
	deco(m, "Band", V(30.3, 1.5, 20.3), L(-6, 11, -6), ORANGE)
	part(m, "Roof", V(32, 1, 22), L(-6, 14.5, -6), RED, Enum.Material.Slate)
	ladder(m, 15, L(-18, 9.5, -18.5)) -- rocks to roof, clear of the roof's edge
	-- the duty board by the door: why no boats came to town
	local duty = deco(m, "DutyBoard", V(8, 4, 0.4), L(4, 5, -16.4), Color3.fromRGB(40, 50, 60))
	paint(duty, Enum.NormalId.Front, "MARCH 14 · RIG 7 MAYDAY\nALL BOATS → RIG 7", WHITE)
	-- the lookout tower on the roof, open cab with the turning beacon
	part(m, "Tower", V(7, 22, 7), L(4, 26, -11), WHITE)
	ladder(m, 24, L(4, 27, -17.5)) -- outside the cab floor, up past it
	part(m, "Cab", V(11, 1, 11), L(4, 37.5, -11), STEEL, Enum.Material.DiamondPlate)
	for _, c in { V(-5, 0, -5), V(5, 0, -5), V(-5, 0, 5), V(5, 0, 5) } do
		deco(m, "CabPost", V(0.8, 6, 0.8), L(4 + c.X, 41, -11 + c.Z), WHITE, Enum.Material.Metal)
	end
	part(m, "CabRail", V(11, 2.5, 0.4), L(4, 39.25, -5.7), RED, Enum.Material.Metal)
	part(m, "CabRail", V(0.4, 2.5, 11), L(-1.3, 39.25, -11), RED, Enum.Material.Metal)
	part(m, "CabRail", V(0.4, 2.5, 11), L(9.3, 39.25, -11), RED, Enum.Material.Metal)
	deco(m, "CabRoof", V(12, 1, 12), L(4, 44.5, -11), RED, Enum.Material.Slate)
	local beacon = deco(m, "Beacon", V(8, 1.6, 1.6), L(4, 46, -11), Color3.fromRGB(255, 244, 200), Enum.Material.Neon)
	beacon:SetAttribute("Spin", 1.6)
	light(beacon, 50, 2, Color3.fromRGB(255, 240, 200))
	local flagPole = deco(m, "FlagPole", V(0.5, 20, 0.5), L(-19, 12, 8), WHITE, Enum.Material.Metal)
	deco(m, "Flag", V(0.2, 3, 5), flagPole.CFrame * CFrame.new(0, 8.4, 2.6), ORANGE, Enum.Material.Fabric)
	-- the dock on the Gulf side with the lifeboat still up on its davit
	part(m, "Dock", V(36, 1, 16), L(0, 2.5, 33), WOOD, Enum.Material.WoodPlanks)
	for _, c in { V(-16, 0, 26), V(16, 0, 26), V(-16, 0, 40), V(16, 0, 40) } do
		deco(m, "Piling", V(1.2, 7, 1.2), L(c.X, 0, c.Z), WOOD, Enum.Material.Wood)
	end
	part(m, "Davit", V(2, 20, 2), L(14, 12, 40), STEEL, Enum.Material.Metal)
	part(m, "DavitArm", V(2, 2, 14), L(14, 22, 46), STEEL, Enum.Material.Metal)
	local up = L(14, 15.8, 52) * CFrame.Angles(0, math.pi / 2, 0)
	local down = L(14, 3, 52) * CFrame.Angles(0, math.pi / 2, 0)
	local boat = look(m, "Lifeboat", 1.4, up)
	local boatParts: { BasePart } = {}
	for _, p in boat do
		table.insert(boatParts, p)
	end
	local rope = deco(m, "Rope", V(0.3, 1, 0.3), L(14, 20.5, 52), Color3.fromRGB(230, 220, 190), Enum.Material.Fabric)
	local lever = part(m, "Lever", V(1, 3, 1), L(10, 4.5, 36), Color3.fromRGB(60, 64, 76), Enum.Material.Metal)
	local knob = deco(m, "Knob", V(0.8, 0.8, 0.8), L(10, 6.4, 36), RED, Enum.Material.Neon)
	knob.Shape = Enum.PartType.Ball
	light(knob, 8, 1, RED)
	chest(m, raft, L(-14, 16, -2).Position, "Crate", "Roof")
	chest(m, raft, L(4, 39, -8).Position, "Lockbox", "Cab")

	local pr: ProximityPrompt
	pr = prompt(lever, raft, "Lower", "🛟 Lifeboat", 1, function(player)
		if m:GetAttribute("Lowered") == true then
			return
		end
		if not startShow(m, raft, "The Coast Guard boats all went to Rig 7's mayday. Not one came to town.") then
			return
		end
		m:SetAttribute("Lowered", true)
		pr.Enabled = false
		knob.Color = Color3.fromRGB(80, 220, 90)
		local info = TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local drop = down.Position - up.Position
		for _, p in boatParts do
			TweenService:Create(p, info, { CFrame = p.CFrame + drop }):Play()
		end
		local armY, boatTop = 21, 3 + 4.2 -- local heights: under the arm, the lowered boat's top
		TweenService:Create(rope, info, { Size = V(0.3, armY - boatTop, 0.3), CFrame = L(14, (armY + boatTop) / 2, 52) }):Play()
		task.delay(3.2, function()
			if m.Parent then
				chest(m, raft, L(2, 3 + 1.3, 37).Position, C.CoastGuardTier, "Kit") -- on the dock, clear of its edge and the davit
			end
		end)
	end)
end

local function buildAirstrip(m: Model, base: CFrame, raft: Model)
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	-- the end of the old runway, just above the water (top 2)
	part(m, "Apron", V(60, 6, 36), L(0, -1, -10), CONCRETE, Enum.Material.Concrete)
	ramp(m, V(10, 4, 10), L(0, 0, -33), CONCRETE, Enum.Material.Concrete)
	-- the hangar with its pitched roof
	local hangar = part(m, "Hangar", V(34, 14, 22), L(-6, 9, -14), Color3.fromRGB(150, 190, 220), Enum.Material.Metal)
	paint(hangar, Enum.NormalId.Front, "HANGAR 1 · SUNNY BAY", WHITE)
	for _, s in { 1, -1 } do
		local w = Instance.new("WedgePart")
		w.Name = "Roof"
		w.Anchored = true
		w.Size = V(34, 4, 11)
		w.CFrame = L(-6, 18, -14 - 5.5 * s) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0)
		w.Color = RED
		w.Material = Enum.Material.Metal
		w.Parent = m
	end
	-- the flight board: where the aid planes really went
	local board = deco(m, "FlightBoard", V(8, 4, 0.4), L(18, 6, -24), Color3.fromRGB(40, 50, 60))
	paint(board, Enum.NormalId.Front, "MARCH 14 · AID FLIGHTS\n→ DEEPWELL SITE B", Color3.fromRGB(255, 220, 90))
	for _, x in { 15, 21 } do
		deco(m, "BoardPost", V(0.5, 4, 0.5), L(x, 3, -24), WHITE, Enum.Material.Metal)
	end
	-- the little tower with the turning airport beacon (green and white, a light to steer by)
	part(m, "Tower", V(6, 24, 6), L(22, 14, -6), WHITE)
	ladder(m, 26, L(22, 15, -12)) -- outside the cab floor, up past it
	part(m, "Cab", V(10, 1, 10), L(22, 26.5, -6), STEEL, Enum.Material.DiamondPlate)
	for _, c in { V(-4.5, 0, -4.5), V(4.5, 0, -4.5), V(-4.5, 0, 4.5), V(4.5, 0, 4.5) } do
		deco(m, "CabPost", V(0.8, 6, 0.8), L(22 + c.X, 30, -6 + c.Z), WHITE, Enum.Material.Metal)
	end
	part(m, "CabRail", V(10, 2.5, 0.4), L(22, 28.25, -1.2), TEAL, Enum.Material.Metal)
	part(m, "CabRail", V(0.4, 2.5, 10), L(26.8, 28.25, -6), TEAL, Enum.Material.Metal)
	deco(m, "CabRoof", V(11, 1, 11), L(22, 33.5, -6), TEAL)
	local beacon = deco(m, "Beacon", V(8, 1.6, 1.6), L(22, 35, -6), Color3.fromRGB(120, 255, 140), Enum.Material.Neon)
	beacon:SetAttribute("Spin", 2.2)
	light(beacon, 50, 2, Color3.fromRGB(150, 255, 170))
	local sockPole = deco(m, "SockPole", V(0.5, 10, 0.5), L(-26, 7, -26), WHITE, Enum.Material.Metal)
	deco(m, "WindSock", V(1.5, 1.5, 4), sockPole.CFrame * CFrame.new(0, 4.6, 2), ORANGE, Enum.Material.Fabric)
	-- the floating dock and Benny's seaplane tied up beside it (nose at -X, floats on the water)
	part(m, "Dock", V(6, 1, 20), L(-14, 2.5, 18), WOOD, Enum.Material.WoodPlanks)
	for _, z in { 12, 24 } do
		deco(m, "Piling", V(1, 6, 1), L(-17.5, 0.5, z), WOOD, Enum.Material.Wood)
	end
	look(m, "BannerPlane", 2.2, L(-2, 3.9, 22) * CFrame.Angles(0, math.pi / 2, 0))
	local post = part(m, "CrankPost", V(1, 3, 1), L(-11.5, 4.5, 16), YELLOW, Enum.Material.Metal)
	local tip = deco(m, "CrankTip", V(0.8, 0.8, 0.8), L(-11.5, 6.4, 16), YELLOW, Enum.Material.Neon)
	tip.Shape = Enum.PartType.Ball
	light(tip, 8, 1, YELLOW)
	-- the Fun Day banner, rolled up under the water behind the tail; it rises while the engine runs
	deco(m, "TowRope", V(4, 0.2, 0.2), L(7, 2, 22), Color3.fromRGB(230, 220, 190), Enum.Material.Fabric)
	local hidden = L(27, -4, 22)
	local shown = L(27, 4.5, 22)
	local banner = deco(m, "Banner", V(36, 6, 0.3), hidden, WHITE)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		paint(banner, face, C.Banner, RED)
	end
	chest(m, raft, L(-14, 4, 23).Position, "Crate", "Dock")
	chest(m, raft, L(23, 28, -4).Position, "Lockbox", "Cab")

	prompt(post, raft, "Spin", "✈️ Propeller", 0.5, function(player)
		if not startShow(m, raft, "Benny's plane was to fly the Deepwell Fun Day banner. The aid flights went to Deepwell Site B.") then
			return
		end
		m:SetAttribute("Spinning", true) -- OuterRing.client turns the propeller
		TweenService:Create(banner, TweenInfo.new(2.5, Enum.EasingStyle.Back), { CFrame = shown }):Play()
		task.delay(C.ShowSeconds, function()
			if m.Parent then
				m:SetAttribute("Spinning", false)
				TweenService:Create(banner, TweenInfo.new(3, Enum.EasingStyle.Sine), { CFrame = hidden }):Play()
			end
		end)
	end)
end

local BUILDERS: { [string]: (Model, CFrame, Model) -> () } = {
	DriveIn = buildDriveIn,
	RadioStation = buildRadio,
	CoastGuard = buildCoastGuard,
	Airstrip = buildAirstrip,
}

---------------------------------------------------------------- per crew

-- Stream each place to its own crew from any distance (it is a far landmark); others get normal streaming.
local function share(m: Model, raft: Model)
	local crew = crewOf(raft)
	local isCrew: { [Player]: boolean } = {}
	for _, p in crew do
		isCrew[p] = true
		pcall(function()
			m:AddPersistentPlayer(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		if not isCrew[p] then
			pcall(function()
				m:RemovePersistentPlayer(p)
			end)
		end
	end
end

local function clear(raft: Model)
	for _, m in built[raft] or {} do
		lastShow[m] = nil
		m:Destroy()
	end
	built[raft] = nil
end

local function build(raft: Model)
	if built[raft] or not raft.Parent or not C.Enabled then
		return
	end
	local town = Places.TownOf(raft)
	if not town then
		return
	end
	local list: { Model } = {}
	built[raft] = list
	local middle = Vector3.new(town.X, 0, town.Z)
	for _, entry in C.Places do
		local make = BUILDERS[entry.Name]
		if make then
			local at = town + Places.Offset(entry.Bearing, entry.Distance)
			local base = CFrame.lookAt(Vector3.new(at.X, Config.LANDMARK_BASE_Y, at.Z), middle + Vector3.new(0, Config.LANDMARK_BASE_Y, 0))
			local m = Instance.new("Model")
			m.Name = `{raft.Name}_{entry.Name}`
			m:SetAttribute("RaftName", raft.Name)
			m:SetAttribute("Place", entry.Name)
			m:SetAttribute("Title", entry.Title)
			m:SetAttribute("Centre", base.Position) -- OuterRing.client: the place's middle even before every part streams in
			m.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
			CollectionService:AddTag(m, "OuterPlace")
			local ok, err = pcall(make, m, base, raft)
			if not ok then
				warn("[OuterRing] could not build", entry.Name, err)
			end
			m.Parent = folder
			share(m, raft)
			table.insert(list, m)
			task.wait() -- one place per frame
			if built[raft] ~= list then
				return -- rebuilt or gone meanwhile
			end
		end
	end
end

function OuterRingService.PlacesFor(raft: Model): { Model }
	return built[raft] or {}
end

function OuterRingService.Init()
	folder = Instance.new("Folder")
	folder.Name = "OuterRing" -- PlaceLod.client draws these light when far (Config.PLACE_LOD.Folders.OuterRing)
	folder.Parent = workspace
end

function OuterRingService.Start()
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(1.5, build, raft)
		raft:GetPropertyChangedSignal("Name"):Connect(function() -- an heir took the raft over: OuterRing.client matches by name
			for _, m in built[raft] or {} do
				m:SetAttribute("RaftName", raft.Name)
			end
		end)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			clear(raft)
			task.delay(0.5, build, raft)
		end)
		raft.AncestryChanged:Connect(function()
			if not raft.Parent then
				clear(raft)
				logged[raft] = nil
			end
		end)
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
	-- crews change (join, leave): keep each place streamed to its own crew
	task.spawn(function()
		while true do
			task.wait(5)
			for raft, list in built do
				for _, m in list do
					if m.Parent then
						share(m, raft)
					end
				end
			end
		end
	end)
end

return OuterRingService
