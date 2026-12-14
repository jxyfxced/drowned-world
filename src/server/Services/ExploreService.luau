--!strict
-- Landmarks worth exploring (brother A 2026-12-10: "make locations a lot more explorable, not item wise but locations
-- that make avatars want to look around"). Research (docs/research/study-objectives-look-2026-12-10.md): the hits'
-- places pull you in with a big shape you see from far, a climb with a view at the top, and dated evidence that says
-- what happened. Each crew town gets three tall landmarks (Config.LANDMARKS, at sensible spots of the town plan,
-- docs/map.md §9), built here from plain parts so the shared map stays untouched:
--   WaterTower  inland on the hill: a ladder up a leg to the catwalk; binoculars there spot the nearest places you have
--               not found yet (raft attribute "Spotted_<Place>", the compass then shows their ❓).
--   Lighthouse  on the rocks at the south-west point: steps spiral up the outside to the lamp; its beam sweeps at night;
--               the keeper's log is up top.
--   Church      a little white church with SOS painted on the roof; a ladder up the steeple to the bell (Ring).
-- Every top has a dated note ("Read"), part of the story (docs/story.md "Landmarks").
-- Remotes.Explore  server -> client: ("Note", title, text) | ("Spotted", { titles }) | ("Scope", eye, lookDir, bino) = look; client -> server ("ScopeEnd")
--                  through the water tower binoculars (Binoculars.client)
-- Public: none.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local ExploreService = {}


local remote: RemoteEvent
local folder: Folder
local built: { [Model]: Model } = {}
local lamps: { BasePart } = {}
-- Who is looking through binoculars right now (their character gets attribute "Binoculars" = true, so every other
-- client lifts their arms and shows the lens glint; Binoculars.client). Ends on "ScopeEnd", death, or walking away.
local scoping: { [Player]: BasePart } = {}

local function endScope(player: Player)
	scoping[player] = nil
	local c = player.Character
	if c and c:GetAttribute("Binoculars") ~= nil then
		c:SetAttribute("Binoculars", nil)
	end
end

-- Call a boss (story.md §4-up idea 1): noise wakes Hollow creatures. BossService is loaded late (it needs a lot).
local CALL_WORDS: { [string]: { string } } = {
	Coming = { "Something big is coming!", "Get ready on your raft!" },
	Busy = { "A boss is already here!", "Fight it first!" },
	Beaten = { "It's beaten already!", "The town is quiet now." },
	Wait = { "Nothing answers...", "Try again soon, from your raft's town." },
}
local function callBoss(player: Player, bossId: string)
	local ok, Boss = pcall(require, script.Parent:WaitForChild("BossService") :: ModuleScript)
	if not ok or not Boss.Call then
		return
	end
	local said = CALL_WORDS[Boss.Call(player, bossId)] or CALL_WORDS.Wait
	remote:FireClient(player, "Note", said[1], said[2])
end

local WHITE = Color3.fromRGB(240, 238, 230)
local RED = Color3.fromRGB(205, 60, 50)
local STEEL = Color3.fromRGB(120, 150, 170)
local ROCK = Color3.fromRGB(110, 112, 118)
local WOOD = Color3.fromRGB(150, 104, 62)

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

local function cylinder(parent: Instance, name: string, height: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(parent, name, Vector3.new(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ladder(parent: Instance, from: Vector3, height: number, face: CFrame)
	local t = Instance.new("TrussPart")
	t.Name = "Ladder"
	t.Anchored = true
	t.Size = Vector3.new(2, height, 2)
	t.CFrame = CFrame.new(from + Vector3.new(0, height / 2, 0)) * (face - face.Position)
	t.Color = Color3.fromRGB(90, 90, 96)
	t.Material = Enum.Material.Metal
	t.Parent = parent
end

-- A big painted word on a face (SOS, SUNNY BAY).
local function paint(p: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 1
	g.Parent = p
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = color
	l.Parent = g
end

-- A note you read at the top: a small sign with a "Read" prompt.
local function note(parent: Instance, cf: CFrame, title: string, text: string)
	local board = part(parent, "Note", Vector3.new(2.4, 1.6, 0.2), cf, Color3.fromRGB(245, 235, 200), Enum.Material.SmoothPlastic)
	board.CanCollide = false
	paint(board, Enum.NormalId.Front, "📜", Color3.fromRGB(90, 60, 30))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Read"
	prompt.ObjectText = title
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	prompt.Triggered:Connect(function(player)
		remote:FireClient(player, "Note", title, text)
	end)
end

local function placeCf(town: Vector3, info: any): CFrame
	local at = town + Places.Offset(info.Bearing, info.Distance * Config.MAP_SPREAD)
	return CFrame.lookAt(at, Vector3.new(town.X, 0, town.Z)) -- faces the town middle (the raft side)
end

local function buildWaterTower(m: Model, base: CFrame, raft: Model)
	local L = Config.LANDMARKS.WaterTower
	local top = L.Height
	part(m, "Pad", Vector3.new(26, 3, 26), base * CFrame.new(0, -0.6, 0), Color3.fromRGB(150, 150, 140), Enum.Material.Concrete)
	for _, s in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		part(m, "Leg", Vector3.new(1.4, top + 2, 1.4), base * CFrame.new(s.X * 8, top / 2, s.Y * 8), STEEL, Enum.Material.Metal)
	end
	for y = 10, top - 8, 12 do -- cross braces
		part(m, "Brace", Vector3.new(16, 0.5, 0.5), base * CFrame.new(0, y, -8), STEEL, Enum.Material.Metal)
		part(m, "Brace", Vector3.new(16, 0.5, 0.5), base * CFrame.new(0, y, 8), STEEL, Enum.Material.Metal)
		part(m, "Brace", Vector3.new(0.5, 0.5, 16), base * CFrame.new(-8, y, 0), STEEL, Enum.Material.Metal)
		part(m, "Brace", Vector3.new(0.5, 0.5, 16), base * CFrame.new(8, y, 0), STEEL, Enum.Material.Metal)
	end
	-- the catwalk round the tank, with a rail
	local walk = cylinder(m, "Catwalk", 1, 26, base * CFrame.new(0, top, 0), Color3.fromRGB(100, 104, 110), Enum.Material.DiamondPlate)
	walk.CanCollide = true
	-- A lookout deck out on the town side for the binoculars (brother A 2026-12-11: "add more room where the binocular
	-- is at so people can actually walk around"; the ring between tank and rail is only ~2.6 studs, and the stand stood
	-- in it). 13 wide, 10 out past the ring, open to the ring (no rail posts across its mouth), railed round the rest.
	local DW, DOUT = 13, 21.5 -- deck width; how far out (from the tank middle) its outer edge is
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local x, z = math.cos(a) * 12.6, math.sin(a) * 12.6
		if not (z < 0 and math.abs(x) < DW / 2) then -- leave the way onto the deck open
			part(m, "Rail", Vector3.new(0.3, 3, 0.3), base * CFrame.new(x, top + 2, z), STEEL, Enum.Material.Metal)
		end
	end
	local deck = part(m, "LookoutDeck", Vector3.new(DW, 1, DOUT - 11), base * CFrame.new(0, top, -(11 + DOUT) / 2), Color3.fromRGB(100, 104, 110), Enum.Material.DiamondPlate)
	deck.CanCollide = true
	for _, x in { -DW / 2, DW / 2 } do -- side rails: posts and a top bar
		for z = -13, -DOUT, -2.8 do
			part(m, "Rail", Vector3.new(0.3, 3, 0.3), base * CFrame.new(x, top + 2, z), STEEL, Enum.Material.Metal)
		end
		part(m, "RailBar", Vector3.new(0.3, 0.3, DOUT - 12.4), base * CFrame.new(x, top + 3.4, -(12.4 + DOUT) / 2), STEEL, Enum.Material.Metal)
	end
	for x = -DW / 2, DW / 2, DW / 4 do -- front rail
		part(m, "Rail", Vector3.new(0.3, 3, 0.3), base * CFrame.new(x, top + 2, -DOUT), STEEL, Enum.Material.Metal)
	end
	part(m, "RailBar", Vector3.new(DW, 0.3, 0.3), base * CFrame.new(0, top + 3.4, -DOUT), STEEL, Enum.Material.Metal)
	-- two struts under the deck down to the top cross brace (inside the legs, clear of the ladder at x = 8)
	local braceY = 10 + 12 * math.floor((top - 18) / 12)
	for _, x in { -4, 4 } do
		local from = (base * CFrame.new(x, top - 0.5, -(DOUT - 0.8))).Position
		local to = (base * CFrame.new(x, braceY, -8)).Position
		part(m, "Strut", Vector3.new(0.6, 0.6, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), STEEL, Enum.Material.Metal)
	end
	local tank = cylinder(m, "Tank", 14, 20, base * CFrame.new(0, top + 7.5, 0), Color3.fromRGB(150, 205, 230), Enum.Material.Metal)
	paint(tank, Enum.NormalId.Top, "SUNNY BAY", WHITE) -- the cylinder is turned: its Top face looks sideways
	cylinder(m, "Roof", 3, 21, base * CFrame.new(0, top + 15.5, 0), Color3.fromRGB(110, 170, 200), Enum.Material.Metal)
	local cap = part(m, "Cap", Vector3.new(4, 3, 4), base * CFrame.new(0, top + 18, 0), Color3.fromRGB(110, 170, 200), Enum.Material.Metal)
	cap.Shape = Enum.PartType.Ball
	-- the way up: a ladder on the town side of the front-right leg, from the pad to the catwalk
	ladder(m, (base * CFrame.new(8, 0.6, -9.6)).Position, top - 0.4, base)
	-- binoculars at the outer end of the lookout deck, with open floor all round them to stand and walk
	local stand = part(m, "BinocularStand", Vector3.new(0.4, 3, 0.4), base * CFrame.new(0, top + 2, -(DOUT - 1.6)), STEEL, Enum.Material.Metal)
	local bino = part(m, "Binoculars", Vector3.new(2, 1, 1.4), stand.CFrame * CFrame.new(0, 1.8, 0), Color3.fromRGB(40, 40, 46), Enum.Material.Metal)
	bino:SetAttribute("Look", base.LookVector) -- the way they point (toward the town middle; PeekService puts Old Gus there)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Look"
	prompt.ObjectText = "🔭 Binoculars"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = bino
	prompt.Triggered:Connect(function(player)
		local mine = RaftService.GetPlayRaft(player)
		if mine ~= raft then
			return
		end
		local town = Places.TownOf(raft)
		if not town then
			return
		end
		local here = bino.Position
		local list = {}
		for _, entry in Places.List() do
			if raft:GetAttribute("Found_" .. entry.Name) ~= true and raft:GetAttribute("Spotted_" .. entry.Name) ~= true then
				local c = town + Places.Offset(entry.Bearing, entry.Distance)
				table.insert(list, { entry = entry, d = (Vector3.new(c.X, 0, c.Z) - Vector3.new(here.X, 0, here.Z)).Magnitude })
			end
		end
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
		local titles = {}
		for i = 1, math.min(L.Spots, #list) do
			raft:SetAttribute("Spotted_" .. list[i].entry.Name, true)
			table.insert(titles, `{list[i].entry.Icon} {list[i].entry.Title}`)
		end
		remote:FireClient(player, "Spotted", titles)
		-- and a real look through them: a zoomed view toward the town (Binoculars.client; Old Gus lives that way)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and hum and hum.Health > 0 then
			scoping[player] = bino
			char:SetAttribute("Binoculars", true)
		end
		remote:FireClient(player, "Scope", bino.Position + base.LookVector * 2.6 + Vector3.new(0, 0.6, 0), base.LookVector, bino) -- past the rail
	end)
	note(m, base * CFrame.new(0, top + 2.6, 10.2), "Water log", L.Note) -- the far side of the catwalk from the binoculars
	-- The town's flood siren on the catwalk (§4-up idea 1): sound it and Iggy Rex wakes, any day.
	local post = part(m, "SirenPost", Vector3.new(0.4, 3, 0.4), base * CFrame.new(-11, top + 2, 0), STEEL, Enum.Material.Metal)
	local horn = cylinder(m, "Siren", 2.4, 2.2, post.CFrame * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.rad(90)), RED, Enum.Material.Metal)
	horn.CanCollide = false
	local light = part(m, "SirenLight", Vector3.new(0.9, 0.9, 0.9), post.CFrame * CFrame.new(0, 3.7, 0), Color3.fromRGB(255, 80, 60), Enum.Material.Neon)
	light.Shape = Enum.PartType.Ball
	local wail = Instance.new("Sound")
	wail.SoundId = "rbxassetid://9114024787" -- Damage Zone Alarm 2 (ProSoundEffects), already our "Alert"
	wail.Volume = 0.8
	wail.RollOffMinDistance = 40
	wail.RollOffMaxDistance = 900
	wail.Parent = horn
	local siren = Instance.new("ProximityPrompt")
	siren.ActionText = "Sound it"
	siren.ObjectText = "🚨 Siren"
	siren.KeyboardKeyCode = Enum.KeyCode.E
	siren.HoldDuration = 0.6
	siren.MaxActivationDistance = 10
	siren.RequiresLineOfSight = false
	siren.Parent = horn
	local lastWail = 0
	siren.Triggered:Connect(function(player: Player)
		if os.clock() - lastWail < 4 or RaftService.GetPlayRaft(player) ~= raft then
			return
		end
		lastWail = os.clock()
		wail:Play()
		task.spawn(function() -- the light flashes while it wails
			for i = 1, 8 do
				light.Color = if i % 2 == 1 then Color3.fromRGB(255, 230, 80) else Color3.fromRGB(255, 80, 60)
				task.wait(0.3)
			end
		end)
		task.delay(1.5, callBoss, player, Config.BOSS_DAY100)
	end)
end

local function buildLighthouse(m: Model, base: CFrame)
	local L = Config.LANDMARKS.Lighthouse
	local top = L.Height
	for i = 1, 7 do -- rocks round the foot
		local a = i / 7 * math.pi * 2
		local r = part(m, "Rock", Vector3.new(9, 6 + (i % 3) * 2, 8), base * CFrame.new(math.cos(a) * 11, -1, math.sin(a) * 11) * CFrame.Angles(0.2 * (i % 2), a, 0.15), ROCK, Enum.Material.Slate)
		r.CanCollide = true
	end
	part(m, "Base", Vector3.new(22, 3, 22), base * CFrame.new(0, -0.4, 0), Color3.fromRGB(130, 130, 126), Enum.Material.Cobblestone)
	-- the tower: white with red bands, a little narrower as it goes up
	local bands = 6
	for i = 0, bands - 1 do
		local h = top / bands
		local d = 11 - i * 0.6
		cylinder(m, "Tower", h, d, base * CFrame.new(0, h * i + h / 2 + 1, 0), if i % 2 == 1 then RED else WHITE, Enum.Material.SmoothPlastic)
	end
	-- steps spiral up round the outside (walk up, no jumping needed)
	local steps = math.floor(top / L.StepRise)
	for i = 0, steps - 1 do
		local a = i * L.StepTurn
		local y = 1.6 + i * L.StepRise
		local d = 11 - (y / top) * (bands - 1) * 0.6 -- tower width at that height
		local r = d / 2 + 1.6
		part(m, "Step", Vector3.new(3.2, 0.6, 2.6), base * CFrame.new(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(0, -a, 0), WOOD, Enum.Material.WoodPlanks)
	end
	-- the gallery and lamp room
	cylinder(m, "Gallery", 1, 14, base * CFrame.new(0, top + 1.5, 0), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		part(m, "Rail", Vector3.new(0.3, 3, 0.3), base * CFrame.new(math.cos(a) * 6.7, top + 3.5, math.sin(a) * 6.7), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
	end
	local glass = cylinder(m, "LampGlass", 5, 6, base * CFrame.new(0, top + 4.5, 0), Color3.fromRGB(200, 235, 255), Enum.Material.Glass)
	glass.Transparency = 0.5
	glass.CanCollide = false
	local roof = part(m, "LampRoof", Vector3.new(7, 4, 7), base * CFrame.new(0, top + 8.5, 0), RED, Enum.Material.SmoothPlastic)
	roof.Shape = Enum.PartType.Ball
	local lamp = part(m, "Lamp", Vector3.new(1.6, 1.6, 1.6), base * CFrame.new(0, top + 4.5, 0), Color3.fromRGB(255, 240, 180), Enum.Material.Neon)
	lamp.CanCollide = false
	local beam = Instance.new("SpotLight")
	beam.Name = "Beam"
	beam.Range = 60
	beam.Angle = 25
	beam.Brightness = 6
	beam.Color = Color3.fromRGB(255, 240, 190)
	beam.Face = Enum.NormalId.Front
	beam.Parent = lamp
	local glow = Instance.new("PointLight")
	glow.Range = 18
	glow.Brightness = 2
	glow.Color = Color3.fromRGB(255, 230, 170)
	glow.Parent = lamp
	table.insert(lamps, lamp)
	note(m, base * CFrame.new(0, top + 3.2, -6.4) * CFrame.Angles(0, math.rad(180), 0), "Keeper's log", L.Note)
end

local function buildChurch(m: Model, base: CFrame, raft: Model)
	local L = Config.LANDMARKS.Church
	-- the hall, half under water, with a pitched roof you can walk on
	part(m, "Hall", Vector3.new(16, 14, 26), base * CFrame.new(0, 2, 0), WHITE, Enum.Material.SmoothPlastic)
	for _, s in { -1, 1 } do
		local w = Instance.new("WedgePart")
		w.Name = "Roof"
		w.Anchored = true
		w.Size = Vector3.new(26, 6, 8.6)
		w.CFrame = base * CFrame.new(s * 4.3, 12, 0) * CFrame.Angles(0, math.rad(if s < 0 then 90 else -90), 0)
		w.Color = Color3.fromRGB(150, 60, 50)
		w.Material = Enum.Material.Slate
		w.Parent = m
	end
	-- SOS painted across the roof (flat sign on the slope facing the sky)
	local sos = part(m, "SOS", Vector3.new(7.6, 0.2, 18), base * CFrame.new(-4.2, 12.4, 0) * CFrame.Angles(0, 0, math.rad(35)), Color3.fromRGB(150, 60, 50), Enum.Material.Slate)
	sos.CanCollide = false
	paint(sos, Enum.NormalId.Top, "SOS", WHITE)
	for i = -1, 1 do -- warm windows that glow at night
		local win = part(m, "Window", Vector3.new(0.2, 3, 2), base * CFrame.new(8.05, 6, i * 7), Color3.fromRGB(255, 200, 120), Enum.Material.Neon)
		win.CanCollide = false
	end
	-- the steeple at the front, with the bell up top
	local h = L.Height
	part(m, "Steeple", Vector3.new(7, h, 7), base * CFrame.new(0, h / 2 - 4, -16), WHITE, Enum.Material.SmoothPlastic)
	part(m, "Belfry", Vector3.new(8, 1, 8), base * CFrame.new(0, h - 4, -16), Color3.fromRGB(110, 80, 60), Enum.Material.WoodPlanks)
	for _, c in { Vector2.new(-3.5, -3.5), Vector2.new(3.5, -3.5), Vector2.new(-3.5, 3.5), Vector2.new(3.5, 3.5) } do
		part(m, "Post", Vector3.new(0.8, 6, 0.8), base * CFrame.new(c.X, h - 0.5, -16 + c.Y), WHITE, Enum.Material.SmoothPlastic)
	end
	local spire = Instance.new("WedgePart")
	spire.Name = "Spire"
	spire.Anchored = true
	spire.Size = Vector3.new(8, 8, 8)
	spire.CFrame = base * CFrame.new(0, h + 6.5, -16)
	spire.Color = Color3.fromRGB(150, 60, 50)
	spire.Material = Enum.Material.Slate
	spire.Parent = m
	local bell = part(m, "Bell", Vector3.new(2.6, 2.6, 2.6), base * CFrame.new(0, h + 1.4, -16), Color3.fromRGB(210, 170, 60), Enum.Material.Metal)
	bell.Shape = Enum.PartType.Ball
	bell.CanCollide = false
	local ring = Instance.new("ProximityPrompt")
	ring.ActionText = "Ring"
	ring.ObjectText = "🔔 Bell"
	ring.KeyboardKeyCode = Enum.KeyCode.E
	ring.MaxActivationDistance = 10
	ring.RequiresLineOfSight = false
	ring.Parent = bell
	-- A real church bell (Pro Sound Effects "Church Bells 3", Roblox's licensed library). It used to be a metal clank
	-- slowed to a third: on a phone it sounded like nothing, and the bell didn't move (brother A 2026-12-10, "bell
	-- didn't ring"). Now it swings, booms, and "DONG!" pops up over it so you see it ring too.
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://9113803661"
	sound.Volume = 1
	sound.RollOffMinDistance = 30
	sound.RollOffMaxDistance = 700
	sound.Parent = bell
	local home = bell.CFrame
	local pop = Instance.new("BillboardGui")
	pop.Size = UDim2.fromOffset(160, 60)
	pop.StudsOffset = Vector3.new(0, 3.5, 0)
	pop.AlwaysOnTop = true
	pop.Enabled = false
	pop.Parent = bell
	local word = Instance.new("TextLabel")
	word.BackgroundTransparency = 1
	word.Size = UDim2.fromScale(1, 1)
	word.Font = Enum.Font.FredokaOne
	word.TextScaled = true
	word.TextColor3 = Color3.fromRGB(255, 220, 90)
	word.TextStrokeTransparency = 0
	word.Text = "🔔 DONG!"
	word.Parent = pop
	local lastRing = 0
	local rings, firstRing = 0, 0
	local CALL = Config.BOSS_CALL
	ring.Triggered:Connect(function(player: Player)
		if os.clock() - lastRing < 2 then
			return
		end
		lastRing = os.clock()
		sound:Play()
		-- Ring it BellRings times (within BellWindow s) and the Scoreboard wakes up (§4-up idea 1).
		if RaftService.GetPlayRaft(player) == raft and CALL then
			if os.clock() - firstRing > CALL.BellWindow then
				rings, firstRing = 0, os.clock()
			end
			rings += 1
			word.Text = `🔔 DONG! {rings}/{CALL.BellRings}`
			if rings >= CALL.BellRings then
				rings = 0
				task.delay(1, callBoss, player, Config.BOSS_MIDGAME.Id)
			end
		else
			word.Text = "🔔 DONG!"
		end
		pop.Enabled = true
		task.spawn(function()
			for i = 1, 6 do -- swing out and back, smaller each time
				local a = math.rad(28 * (1 - (i - 1) / 6)) * (if i % 2 == 1 then 1 else -1)
				local tw = TweenService:Create(bell, TweenInfo.new(0.22, Enum.EasingStyle.Sine), { CFrame = home * CFrame.Angles(a, 0, 0) })
				tw:Play()
				tw.Completed:Wait()
			end
			bell.CFrame = home
			pop.Enabled = false
		end)
	end)
	-- the way up: a ladder on the steeple's town side, from the water to the bell
	ladder(m, (base * CFrame.new(0, -1, -19.6)).Position, h - 2, base)
	-- a small landing at the ladder foot, at the water line
	part(m, "Landing", Vector3.new(8, 1, 5), base * CFrame.new(0, 0.2, -22), WOOD, Enum.Material.WoodPlanks)
	-- the notice is nailed by the ladder foot, facing the boats (it used to hang in the belfry; only one prompt shows
	-- at a time, so "Read" and "Ring" kept swapping up there and the bell seemed dead: brother A 2026-12-10)
	note(m, base * CFrame.new(2.8, 3.6, -19.62), "Notice", L.Note)
end

local BUILDERS = { WaterTower = buildWaterTower, Lighthouse = buildLighthouse, Church = buildChurch }

local function build(raft: Model)
	if built[raft] or not raft.Parent then
		return
	end
	local town = Places.TownOf(raft)
	if not town then
		return
	end
	local m = Instance.new("Model")
	m.Name = "Landmarks"
	m:SetAttribute("RaftName", raft.Name)
	for name, info in Config.LANDMARKS do
		local sub = Instance.new("Model")
		sub.Name = name
		local base = placeCf(town, info) + Vector3.new(0, Config.LANDMARK_BASE_Y, 0)
		local make = (BUILDERS :: any)[name]
		if make then
			make(sub, base, raft)
		end
		sub.Parent = m
	end
	m.Parent = folder
	built[raft] = m
end

function ExploreService.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = Instance.new("RemoteEvent")
	remote.Name = "Explore"
	remote.Parent = remotes
	-- the only thing a client says here: "I put the binoculars down" (it can only clear its own mark)
	remote.OnServerEvent:Connect(function(player: Player, kind: any)
		if kind == "ScopeEnd" then
			endScope(player)
		end
	end)
	folder = Instance.new("Folder")
	folder.Name = "Landmarks"
	folder.Parent = workspace
end

function ExploreService.Start()
	-- a look ends when they die, respawn, leave or walk off from the stand, whatever their client says
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		scoping[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for p, bino in scoping do
				local c = p.Character
				local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = c and c:FindFirstChildOfClass("Humanoid")
				if not root or not hum or hum.Health <= 0 or not bino.Parent
					or (root.Position - bino.Position).Magnitude > Config.BINO.ScopeLeave then
					endScope(p)
				end
			end
		end
	end)
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(1, build, raft)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			if built[raft] then
				built[raft]:Destroy()
				built[raft] = nil
			end
			task.delay(0.5, build, raft)
		end)
		raft.AncestryChanged:Connect(function()
			if not raft.Parent and built[raft] then
				built[raft]:Destroy()
				built[raft] = nil
			end
		end)
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
	-- The lighthouse beams sweep round at night (a few CFrame writes a second, one part per town).
	task.spawn(function()
		while true do
			task.wait(0.1)
			local night = workspace:GetAttribute("IsNight") == true
			local turn = CFrame.Angles(0, os.clock() * Config.LANDMARKS.Lighthouse.BeamSpeed, 0)
			for i = #lamps, 1, -1 do
				local lamp = lamps[i]
				if not lamp.Parent then
					table.remove(lamps, i)
				else
					lamp.CFrame = CFrame.new(lamp.Position) * turn * CFrame.Angles(math.rad(-8), 0, 0)
					local beam = lamp:FindFirstChild("Beam") :: SpotLight?
					if beam then
						beam.Enabled = night
					end
				end
			end
		end
	end)
end

return ExploreService
