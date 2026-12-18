--!strict
-- Big Sal's roof (story.md "Sal's roof"; Config.HOOD_BOSS.Lair; a/bigsal-lair 2026-12-14, brother A: "make big sal
-- like not under water he needs like a scene / base"). Code-built so it lives in the repo; HoodBossService builds one
-- per crew raft round Sal's spot. No words on it: his tank, throne, keys, garden, junk and lights tell whose it is.
--
-- Space: origin = Sal's spot on the deck top (Y 0 = the walkable top), -Z = toward the raft (where you come up the
-- ramps). The top floor of his block: x -23..23, z -9..21. The survivor deck in front: x -20..20, z -31..-9. Ramps at
-- x = +-14 run from the deck's front edge down into the water. The middle is kept clear for the fight.
--
-- SalLair.Build(home: CFrame, deckY: number): (Model, Bounds) -- home = his spot (any Y); the model is not parented.
-- Bounds = walkable box in that space (minX, maxX, minZ, maxZ) for moves that must stay on the roof.

local SalLair = {}

export type Bounds = { minX: number, maxX: number, minZ: number, maxZ: number }

local STUCCO = Color3.fromRGB(232, 196, 150) -- faded peach, like the Courts' blocks
local STAIN = Color3.fromRGB(120, 110, 88) -- the mud line
local ROOF = Color3.fromRGB(156, 152, 144)
local TRIM = Color3.fromRGB(236, 232, 220)
local GLASS = Color3.fromRGB(34, 54, 70)
local PLANK = Color3.fromRGB(148, 116, 82)
local PLANK_DARK = Color3.fromRGB(104, 80, 58)
local STEEL = Color3.fromRGB(96, 100, 104)
local RUST = Color3.fromRGB(140, 84, 52)
local CRATE = Color3.fromRGB(176, 140, 92)
local AID = Color3.fromRGB(236, 128, 40)
local WARM = Color3.fromRGB(255, 214, 150)
local HOLLOW = Color3.fromRGB(110, 255, 210) -- the same blue-green as his valve and backpack tank

type B = { model: Model, origin: CFrame }

local function put(b: B, p: BasePart, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, collide: boolean?)
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = b.origin * at
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	if not collide then
		p.CastShadow = size.Magnitude > 6 -- small bits cast no shadow (phones)
	end
	p.Parent = b.model
end

local function part(b: B, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	put(b, p, name, size, at, color, material, collide)
	return p
end

local function cyl(b: B, name: string, d: number, h: number, at: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	put(b, p, name, Vector3.new(h, d, d), at * CFrame.Angles(0, 0, math.pi / 2), color, material, collide) -- upright
	return p
end

local function wedge(b: B, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): WedgePart
	local p = Instance.new("WedgePart")
	put(b, p, name, size, at, color, material, true)
	return p
end

local function light(p: BasePart, range: number, brightness: number, color: Color3?)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color or WARM
	l.Shadows = false
	l.Parent = p
end

-- A wooden crate: a box with two darker slats (an aid crate is orange with a white band).
local function crate(b: B, at: CFrame, s: number, aid: boolean?)
	part(b, "Crate", Vector3.new(s, s, s), at, if aid then AID else CRATE, if aid then Enum.Material.Plastic else Enum.Material.WoodPlanks, true)
	if aid then
		part(b, "CrateBand", Vector3.new(s + 0.06, s * 0.22, s + 0.06), at, TRIM, Enum.Material.Plastic)
	else
		for _, y in { -0.3, 0.3 } do
			part(b, "CrateSlat", Vector3.new(s + 0.08, 0.25, s + 0.08), at * CFrame.new(0, y * s, 0), PLANK_DARK, Enum.Material.Wood)
		end
	end
end

-- The top floor of his block, scaled up to a massive weathered coastal apartment rooftop (mud/algae line + timber/iron trim).
local function block(b: B, deckY: number)
	local w, d, z0 = 74, 46, 10
	local bottom = -deckY - 46
	local h = -bottom
	local mid = bottom + h / 2
	part(b, "RoofSlab", Vector3.new(w, 1.2, d), CFrame.new(0, -0.6, z0), ROOF, Enum.Material.Concrete, true)
	local walls = {
		{ Vector3.new(w, h, 1.2), CFrame.new(0, mid - 1, z0 - d / 2 + 0.6) },
		{ Vector3.new(w, h, 1.2), CFrame.new(0, mid - 1, z0 + d / 2 - 0.6) },
		{ Vector3.new(1.2, h, d - 2), CFrame.new(-w / 2 + 0.6, mid - 1, z0) },
		{ Vector3.new(1.2, h, d - 2), CFrame.new(w / 2 - 0.6, mid - 1, z0) },
	}
	for _, wl in walls do
		local p = part(b, "Wall", wl[1], wl[2], STUCCO, Enum.Material.Plaster, true)
		p.MaterialVariant = "BD_WhiteStucco"
	end
	-- Heavy corner pilasters & iron brackets matching Sunny Bay Harbor craftsmanship
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(b, "CornerPilaster", Vector3.new(1.8, h + 1.6, 1.8), CFrame.new(sx * (w / 2), mid - 0.2, z0 + sz * (d / 2)), TRIM, Enum.Material.Concrete, false)
			part(b, "CornerIron", Vector3.new(2.0, 1.8, 2.0), CFrame.new(sx * (w / 2), 0.6, z0 + sz * (d / 2)), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, false)
		end
	end
	-- Long-flooded algae & mud stain band + barnacle waterline
	local sea = -deckY
	part(b, "MudLine", Vector3.new(w + 0.6, 3.6, d + 0.6), CFrame.new(0, sea + 0.7, z0), Color3.fromRGB(64, 80, 52), Enum.Material.Grass)
	part(b, "Cornice", Vector3.new(w + 1.0, 0.9, d + 1.0), CFrame.new(0, -1.4, z0), TRIM, Enum.Material.Concrete)
	-- parapet on the back and the sides (the front is open onto his deck)
	part(b, "Parapet", Vector3.new(w, 2.0, 1.0), CFrame.new(0, 1.0, z0 + d / 2 - 0.5), TRIM, Enum.Material.Concrete, true)
	for _, sx in { -1, 1 } do
		part(b, "Parapet", Vector3.new(1.0, 2.0, d), CFrame.new(sx * (w / 2 - 0.5), 1.0, z0), TRIM, Enum.Material.Concrete, true)
		part(b, "Parapet", Vector3.new(4, 2.0, 1.0), CFrame.new(sx * (w / 2 - 2.0), 1.0, z0 - d / 2 + 0.5), TRIM, Enum.Material.Concrete, true)
	end
	-- top-floor windows above the water: dark glass, some boarded up by Sal
	local wy = (sea + 0) / 2 - 0.6
	local n = 0
	for _, side in { -1, 1 } do
		for x = -w / 2 + 5, w / 2 - 5, 7 do
			n += 1
			local at = CFrame.new(x, wy, z0 + side * (d / 2 + 0.05))
			part(b, "Window", Vector3.new(3.2, 2.6, 0.2), at, GLASS, Enum.Material.Glass)
			part(b, "Sill", Vector3.new(3.8, 0.3, 0.5), at * CFrame.new(0, -1.45, 0), TRIM, Enum.Material.Concrete)
			if n % 3 == 0 then
				for i, tilt in { 0.12, -0.18 } do
					part(b, "Board", Vector3.new(3.8, 0.7, 0.2), at * CFrame.new(0, (i - 1.5) * 1.1, side * 0.2) * CFrame.Angles(0, 0, tilt), PLANK, Enum.Material.WoodPlanks)
				end
			end
		end
		for z = z0 - d / 2 + 5, z0 + d / 2 - 5, 7 do
			local at = CFrame.new(side * (w / 2 + 0.05), wy, z)
			part(b, "Window", Vector3.new(0.2, 2.6, 3.2), at, GLASS, Enum.Material.Glass)
		end
	end
	-- a roof hatch and a vent pipe (it was a real roof)
	part(b, "Hatch", Vector3.new(3, 0.8, 3), CFrame.new(-17, 0.4, 0), STEEL, Enum.Material.DiamondPlate, true)
	cyl(b, "Vent", 0.8, 2.4, CFrame.new(19, 1.2, 18), STEEL, Enum.Material.Metal)
end

-- Massive fortified survivor pier deck nailed onto the front: wide combat arena, twin 10-stud ramps,
-- Harbor-crafted barricade sign, corrugated cover plates, wrench-slam scars & multi-part wrecked utility van.
local function deck(b: B, deckY: number)
	local w, d, zc = 64, 34, -29
	part(b, "Deck", Vector3.new(w, 0.8, d), CFrame.new(0, -0.4, zc), PLANK, Enum.Material.WoodPlanks, true)
	for i = -4, 4 do -- varied weathered boards
		part(b, "DeckBoard", Vector3.new(w - 0.4, 0.82, 1.3), CFrame.new(0, -0.4, zc + i * 3.6 + 0.8), if i % 2 == 0 then PLANK_DARK else Color3.fromRGB(166, 132, 96), Enum.Material.WoodPlanks)
	end
	for _, x in { -26, 0, 26 } do
		part(b, "Joist", Vector3.new(1.3, 1.5, d), CFrame.new(x, -1.35, zc), PLANK_DARK, Enum.Material.Wood)
	end
	for _, x in { -30, -10, 10, 30 } do
		for _, z in { zc - d / 2 + 1.2, zc + 1.2 } do
			cyl(b, "Piling", 1.9, deckY + 46, CFrame.new(x, -(deckY + 46) / 2, z), PLANK_DARK, Enum.Material.Wood)
		end
	end
	for _, x in { -14, 14 } do -- ribbed rusted marine steel pontoon drums floating under the pier
		local dcf = CFrame.new(x, -deckY + 0.3, zc - 4) * CFrame.Angles(0, math.rad(90), 0)
		local dr = Instance.new("Part")
		dr.Shape = Enum.PartType.Cylinder
		put(b, dr, "Drum", Vector3.new(6.6, 3.2, 3.2), dcf, Color3.fromRGB(58, 92, 128), Enum.Material.CorrodedMetal)
		for _, ox in { -2.2, 0, 2.2 } do
			local hoop = Instance.new("Part")
			hoop.Shape = Enum.PartType.Cylinder
			put(b, hoop, "DrumHoop", Vector3.new(0.28, 3.42, 3.42), dcf * CFrame.new(ox, 0, 0), Color3.fromRGB(48, 52, 58), Enum.Material.Metal)
		end
	end
	-- pallet rails on the sides and the front between the ramps
	local function rail(from: Vector3, to: Vector3)
		local len = (to - from).Magnitude
		local cf = CFrame.lookAt((from + to) / 2, to)
		for _, y in { 1.3, 2.6 } do
			part(b, "Rail", Vector3.new(0.35, 0.5, len), cf * CFrame.new(0, y, 0), PLANK, Enum.Material.WoodPlanks, true)
		end
		for i = 0, math.floor(len / 4.5) do
			part(b, "RailPost", Vector3.new(0.55, 3.4, 0.55), cf * CFrame.new(0, 1.7, -len / 2 + i * len / math.max(1, math.floor(len / 4.5))), PLANK_DARK, Enum.Material.Wood, true)
		end
	end
	rail(Vector3.new(-w / 2 + 0.4, 0, zc + d / 2), Vector3.new(-w / 2 + 0.4, 0, zc - d / 2 + 0.4))
	rail(Vector3.new(w / 2 - 0.4, 0, zc + d / 2), Vector3.new(w / 2 - 0.4, 0, zc - d / 2 + 0.4))
	rail(Vector3.new(-15, 0, zc - d / 2 + 0.4), Vector3.new(15, 0, zc - d / 2 + 0.4))
	-- Corrugated rusted barricade shields nailed along the side railings
	for _, sx in { -1, 1 } do
		part(b, "ScrapShield", Vector3.new(0.4, 3.6, 10), CFrame.new(sx * (w / 2 - 0.8), 1.8, zc - 4), RUST, Enum.Material.CorrodedMetal, true)
	end
	-- Twin wide 10-stud ramps down to the water for crew combat
	local rise = deckY + 2.6
	local run = rise * 2.2
	for _, x in { -22, 22 } do
		wedge(b, "Ramp", Vector3.new(10, rise, run), CFrame.new(x, -rise / 2, zc - d / 2 - run / 2), PLANK, Enum.Material.WoodPlanks)
		local slope = math.atan2(rise, run)
		for i = 1, math.floor(run / 2.5) - 1 do
			local zz = zc - d / 2 - run + i * 2.5
			local yy = -rise + (zz - (zc - d / 2 - run)) * rise / run
			part(b, "Cleat", Vector3.new(10, 0.35, 0.45), CFrame.new(x, yy + 0.16, zz) * CFrame.Angles(-slope, 0, 0), PLANK_DARK, Enum.Material.Wood)
		end
	end
	-- Environmental storytelling: deep wrench-slam gouge scars & glowing Hollow leak puddles
	for i = 1, 7 do
		part(b, "WrenchGouge", Vector3.new(0.55, 0.1, 5.4), CFrame.new(-12 + i * 3.8, 0.06, -18 + (i % 2) * 6) * CFrame.Angles(0, math.rad(i * 23 - 40), 0), Color3.fromRGB(42, 32, 24), Enum.Material.Wood)
	end
	local puddle = cyl(b, "HollowLeak", 6.5, 0.12, CFrame.new(-9, 0.06, -14), HOLLOW, Enum.Material.Neon)
	puddle.Transparency = 0.4
	-- Sunny Bay Harbor-crafted weathered-wood & iron-bolted warning barricade sign at front railing
	local signCF = CFrame.new(0, 4.2, zc - d / 2 + 0.2) * CFrame.Angles(0, 0, math.rad(-2))
	part(b, "WarnFrame", Vector3.new(13.6, 3.8, 0.55), signCF, PLANK_DARK, Enum.Material.Wood, false)
	local warnSign = part(b, "WarnSign", Vector3.new(12.6, 3.0, 0.65), signCF, Color3.fromRGB(232, 184, 38), Enum.Material.WoodPlanks, false)
	for _, sx in { -6.1, 6.1 } do
		part(b, "WarnBolt", Vector3.new(0.7, 0.7, 0.75), signCF * CFrame.new(sx, 1.4, 0), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, false)
		part(b, "WarnBolt", Vector3.new(0.7, 0.7, 0.75), signCF * CFrame.new(sx, -1.4, 0), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, false)
		local lamp = part(b, "WarnLantern", Vector3.new(0.85, 1.2, 0.85), signCF * CFrame.new(sx, 2.3, -0.4), WARM, Enum.Material.Neon, false)
		light(lamp, 18, 1.2, WARM)
	end
	local wg = Instance.new("SurfaceGui")
	wg.Face = Enum.NormalId.Front
	wg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	wg.PixelsPerStud = 36
	wg.Parent = warnSign
	local wt = Instance.new("TextLabel")
	wt.Size = UDim2.fromScale(1, 1)
	wt.BackgroundTransparency = 1
	wt.Font = Enum.Font.GothamBlack
	wt.TextScaled = true
	wt.TextColor3 = Color3.fromRGB(28, 22, 18)
	wt.Text = "KEEP OUT · SAL'S ROOF"
	wt.Parent = wg
	-- Detailed multi-part half-sunk rusted delivery van wedged into the east apartment wall
	local vanCF = CFrame.new(43, -deckY - 0.8, 6) * CFrame.Angles(math.rad(14), math.rad(28), math.rad(-18))
	part(b, "VanCargo", Vector3.new(8.2, 6.4, 12.2), vanCF, RUST, Enum.Material.CorrodedMetal, true)
	part(b, "VanCab", Vector3.new(7.8, 5.0, 5.2), vanCF * CFrame.new(0, -0.6, -8.4), Color3.fromRGB(162, 118, 86), Enum.Material.CorrodedMetal, true)
	part(b, "VanWindshield", Vector3.new(6.8, 2.2, 0.35), vanCF * CFrame.new(0, 0.6, -10.8) * CFrame.Angles(math.rad(-18), 0, 0), GLASS, Enum.Material.Glass, false)
	part(b, "VanBumper", Vector3.new(8.4, 0.9, 0.8), vanCF * CFrame.new(0, -2.5, -11.1), STEEL, Enum.Material.Metal, false)
	for _, sx in { -4.1, 4.1 } do
		for _, sz in { -7.5, 3.8 } do
			local wh = Instance.new("Part")
			wh.Shape = Enum.PartType.Cylinder
			put(b, wh, "VanWheel", Vector3.new(1.3, 3.0, 3.0), vanCF * CFrame.new(sx, -2.6, sz), Color3.fromRGB(30, 32, 36), Enum.Material.Rubber, false)
		end
	end
	-- Organic underwater Terrain rubble bank & reef knolls descending to seabed beneath Sal's flooded apartments
	part(b, "SunkenRubble", Vector3.new(13, 4.5, 11), CFrame.new(0, -deckY - 42, zc - d / 2 - 14) * CFrame.Angles(0, math.rad(22), math.rad(8)), Color3.fromRGB(118, 120, 110), Enum.Material.Concrete, true)
	local worldOrigin = b.origin.Position
	local floorAbsY = worldOrigin.Y - deckY - 44
	workspace.Terrain:FillCylinder(CFrame.new(worldOrigin.X, floorAbsY + 14, worldOrigin.Z - 4), 28, 56, Enum.Material.Slate)
	for i = 1, 14 do
		local a = (i / 14) * math.pi * 2
		local rx, rz = math.cos(a) * 48, math.sin(a) * 46 - 6
		if i % 2 == 0 then
			workspace.Terrain:FillBall(Vector3.new(worldOrigin.X + rx, floorAbsY + 4, worldOrigin.Z + rz), 11, Enum.Material.Rock)
		end
		for k = 1, 2 do
			part(b, "UnderwaterKelp", Vector3.new(1.3, 15 + (i % 4) * 3, 0.25), CFrame.new(rx + k * 2, -deckY - 36, rz) * CFrame.Angles(0.08 * k, a, 0.08), Color3.fromRGB(34, 128, 76), Enum.Material.Grass, false)
		end
	end
end

-- His old water tank on steel legs at the back, with the Hollow glow at its seams and a hose to his reel.
local function tank(b: B)
	local at = Vector3.new(-15, 0, 15)
	for _, o in { Vector3.new(-3, 0, -3), Vector3.new(3, 0, -3), Vector3.new(-3, 0, 3), Vector3.new(3, 0, 3) } do
		part(b, "TankLeg", Vector3.new(0.6, 9, 0.6), CFrame.new(at + o + Vector3.new(0, 4.5, 0)), STEEL, Enum.Material.Metal, true)
	end
	part(b, "TankBrace", Vector3.new(6.6, 0.4, 0.4), CFrame.new(at + Vector3.new(0, 4, -3)), STEEL, Enum.Material.Metal)
	part(b, "TankBrace", Vector3.new(6.6, 0.4, 0.4), CFrame.new(at + Vector3.new(0, 4, 3)), STEEL, Enum.Material.Metal)
	part(b, "TankFloor", Vector3.new(8, 0.5, 8), CFrame.new(at + Vector3.new(0, 9.25, 0)), STEEL, Enum.Material.DiamondPlate)
	cyl(b, "Tank", 7.6, 7, CFrame.new(at + Vector3.new(0, 13, 0)), Color3.fromRGB(80, 132, 134), Enum.Material.CorrodedMetal)
	cyl(b, "TankCap", 6, 1.2, CFrame.new(at + Vector3.new(0, 17.1, 0)), Color3.fromRGB(70, 110, 112), Enum.Material.CorrodedMetal)
	for _, y in { 10.6, 15.4 } do
		local seam = cyl(b, "TankSeam", 7.8, 0.25, CFrame.new(at + Vector3.new(0, y, 0)), HOLLOW, Enum.Material.Neon)
		seam.Transparency = 0.35
	end
	light(part(b, "TankGlow", Vector3.new(0.2, 0.2, 0.2), CFrame.new(at + Vector3.new(0, 12, -4.2)), HOLLOW, Enum.Material.Neon), 12, 1.2, HOLLOW)
	-- ladder up the front leg
	for i = 1, 7 do
		part(b, "Rung", Vector3.new(1.6, 0.2, 0.2), CFrame.new(at + Vector3.new(0, i * 1.2, -4)), STEEL, Enum.Material.Metal)
	end
	part(b, "LadderSide", Vector3.new(0.2, 9, 0.2), CFrame.new(at + Vector3.new(-0.8, 4.5, -4)), STEEL, Enum.Material.Metal)
	part(b, "LadderSide", Vector3.new(0.2, 9, 0.2), CFrame.new(at + Vector3.new(0.8, 4.5, -4)), STEEL, Enum.Material.Metal)
	-- the down pipe and the hose snaking to his reel by the hatch
	part(b, "Pipe", Vector3.new(0.5, 9, 0.5), CFrame.new(at + Vector3.new(3.6, 4.7, -3.6)), RUST, Enum.Material.Metal)
	local pts = { at + Vector3.new(3.6, 0.25, -3.6), Vector3.new(-9, 0.25, 5), Vector3.new(-12, 0.25, 1), Vector3.new(-12, 0.25, -3) }
	for i = 1, #pts - 1 do
		local a, c = pts[i], pts[i + 1]
		part(b, "Hose", Vector3.new(0.45, 0.45, (c - a).Magnitude), CFrame.lookAt((a + c) / 2, c), Color3.fromRGB(60, 120, 70), Enum.Material.Rubber)
	end
	cyl(b, "HoseReel", 2.2, 0.8, CFrame.new(-12, 1.3, -3.6) * CFrame.Angles(math.pi / 2, 0, 0), Color3.fromRGB(200, 60, 40), Enum.Material.Metal, true)
end

-- His throne: an old armchair on a pallet under a faded beach umbrella, walled in by stacked crates, his key board.
local function throne(b: B)
	local o = CFrame.new(7, 0, 15) * CFrame.Angles(0, math.rad(-12), 0)
	part(b, "Pallet", Vector3.new(8, 0.8, 6), o * CFrame.new(0, 0.4, 0), PLANK, Enum.Material.WoodPlanks, true)
	local chair = Color3.fromRGB(150, 60, 50)
	part(b, "ChairSeat", Vector3.new(4.6, 1.6, 3.8), o * CFrame.new(0, 1.6, 0.2), chair, Enum.Material.Fabric, true)
	part(b, "ChairBack", Vector3.new(4.6, 4.6, 1.2), o * CFrame.new(0, 3.5, 1.8) * CFrame.Angles(math.rad(-8), 0, 0), chair, Enum.Material.Fabric, true)
	for _, sx in { -1, 1 } do
		part(b, "ChairArm", Vector3.new(0.9, 1.4, 3.8), o * CFrame.new(sx * 2.6, 2.6, 0.2), chair, Enum.Material.Fabric, true)
	end
	part(b, "Cushion", Vector3.new(3.6, 0.5, 3), o * CFrame.new(0.2, 2.6, 0), Color3.fromRGB(230, 200, 90), Enum.Material.Fabric)
	-- crates stacked round it (a few orange aid crates: the ones he keeps for "his people")
	local stack = {
		{ Vector3.new(-5, 1.6, 0.5), 3.2, false }, { Vector3.new(-5, 4.8, 0.8), 3.2, true },
		{ Vector3.new(5.2, 1.6, 0.4), 3.2, true }, { Vector3.new(5, 4.8, 0.2), 3.2, false },
		{ Vector3.new(-2.6, 1.6, 4.2), 3.2, false }, { Vector3.new(1, 1.6, 4.4), 3.2, true },
		{ Vector3.new(4.4, 1.6, 4), 3.2, false }, { Vector3.new(-0.6, 4.8, 4.4), 3.2, false },
		{ Vector3.new(3, 4.8, 4.1), 3.2, true }, { Vector3.new(1.2, 7.9, 4.3), 3, false },
	}
	for i, c in stack do
		crate(b, o * CFrame.new(c[1] :: Vector3) * CFrame.Angles(0, math.rad((i * 37) % 14 - 7), 0), c[2] :: number, c[3] :: boolean)
	end
	-- beach umbrella, faded red and cream
	part(b, "UmbrellaPole", Vector3.new(0.3, 9, 0.3), o * CFrame.new(-3.6, 4.5, -1.2), TRIM, Enum.Material.Metal)
	local canopy = cyl(b, "Umbrella", 9, 0.3, o * CFrame.new(-1.6, 9, 0.4) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(214, 92, 76), Enum.Material.Fabric)
	canopy.CastShadow = true
	cyl(b, "UmbrellaTop", 4.5, 0.32, o * CFrame.new(-1.6, 9.12, 0.4) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(240, 226, 196), Enum.Material.Fabric)
	-- the key board on the back parapet: every apartment's keys on hooks
	local board = CFrame.new(0, 2.6, 20.4)
	part(b, "KeyBoard", Vector3.new(4.4, 3, 0.3), board, Color3.fromRGB(196, 170, 120), Enum.Material.WoodPlanks)
	for r = 0, 2 do
		for c = 0, 4 do
			local k = part(b, "Key", Vector3.new(0.22, 0.5, 0.06), board * CFrame.new(-1.6 + c * 0.8, 0.9 - r * 0.85, -0.2), if (r + c) % 3 == 0 then Color3.fromRGB(230, 190, 60) else Color3.fromRGB(190, 192, 196), Enum.Material.Metal)
			k.CastShadow = false
		end
	end
	-- a radio and a mug on a crate by the chair
	part(b, "Radio", Vector3.new(1.4, 0.9, 0.6), o * CFrame.new(-5, 3.65, -0.6), Color3.fromRGB(50, 50, 54), Enum.Material.SmoothPlastic)
	cyl(b, "Mug", 0.45, 0.55, o * CFrame.new(5, 3.5, -0.4), Color3.fromRGB(240, 240, 236), Enum.Material.SmoothPlastic)
end

-- His life on the roof: tarp lean-to with his cot, the bucket garden he waters, tires, drums, plywood, an AC box.
local function junk(b: B)
	-- blue tarp lean-to over a cot in the back-right corner
	local t = CFrame.new(18, 0, 13)
	for _, z in { -4, 4 } do
		part(b, "TarpPole", Vector3.new(0.35, 6, 0.35), t * CFrame.new(-3.5, 3, z), PLANK_DARK, Enum.Material.Wood, true)
	end
	part(b, "Tarp", Vector3.new(8.4, 0.15, 9), t * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, math.rad(-24)), Color3.fromRGB(40, 100, 190), Enum.Material.Fabric)
	part(b, "Cot", Vector3.new(2.8, 1, 6.5), t * CFrame.new(0.5, 0.5, 0), Color3.fromRGB(110, 120, 80), Enum.Material.Fabric, true)
	part(b, "Blanket", Vector3.new(2.6, 0.3, 3.2), t * CFrame.new(0.5, 1.1, 1.4), Color3.fromRGB(180, 70, 60), Enum.Material.Fabric)
	-- the bucket garden along the back (he waters it while he's busy)
	for i, x in { -8, -5.5, -3, -0.5 } do
		local at = CFrame.new(x, 0, 18.6)
		cyl(b, "Bucket", 1.8, 1.8, at * CFrame.new(0, 0.9, 0), if i % 2 == 0 then Color3.fromRGB(230, 150, 40) else Color3.fromRGB(240, 240, 232), Enum.Material.Plastic, true)
		local leaf = Instance.new("Part")
		leaf.Shape = Enum.PartType.Ball
		put(b, leaf, "Plant", Vector3.new(2.2, 1.8, 2.2), at * CFrame.new(0, 2.4, 0), Color3.fromRGB(70 + i * 8, 150, 60), Enum.Material.Grass)
		if i % 2 == 1 then
			local tom = Instance.new("Part")
			tom.Shape = Enum.PartType.Ball
			put(b, tom, "Tomato", Vector3.new(0.5, 0.5, 0.5), at * CFrame.new(0.7, 2.6, -0.7), Color3.fromRGB(220, 50, 40), Enum.Material.SmoothPlastic)
		end
	end
	part(b, "WateringCan", Vector3.new(1.4, 1.2, 0.8), CFrame.new(1.6, 0.6, 17.6), Color3.fromRGB(80, 150, 90), Enum.Material.Metal)
	-- tire stack, drums, plywood and an AC box on the sides
	for i = 0, 2 do
		local tire = Instance.new("Part")
		tire.Shape = Enum.PartType.Cylinder
		put(b, tire, "Tire", Vector3.new(1, 3, 3), CFrame.new(-19.5, 0.5 + i * 1, -4 + (i % 2) * 0.3) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(30, 30, 32), Enum.Material.Rubber, true)
	end
	for _, o in { Vector3.new(20, 0, -2), Vector3.new(19.4, 0, 1.6) } do
		cyl(b, "Barrel", 2.6, 3.6, CFrame.new(o + Vector3.new(0, 1.8, 0)), Color3.fromRGB(56, 88, 124), Enum.Material.CorrodedMetal, true)
		for _, hy in { 0.8, 1.8, 2.8 } do
			cyl(b, "BarrelHoop", 2.78, 0.22, CFrame.new(o + Vector3.new(0, hy, 0)), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, false)
		end
	end
	part(b, "Plywood", Vector3.new(5, 7, 0.4), CFrame.new(-21, 3.2, 8) * CFrame.Angles(0, math.rad(90), math.rad(-12)), Color3.fromRGB(196, 168, 118), Enum.Material.Wood)
	part(b, "Plywood", Vector3.new(4.4, 6.4, 0.4), CFrame.new(-20.6, 3, 11) * CFrame.Angles(0, math.rad(90), math.rad(-15)), Color3.fromRGB(176, 150, 104), Enum.Material.Wood)
	part(b, "ACBox", Vector3.new(4, 3, 3.4), CFrame.new(13, 1.5, 19), Color3.fromRGB(206, 206, 198), Enum.Material.Metal, true)
	cyl(b, "ACFan", 2.2, 0.2, CFrame.new(13, 3.05, 19), Color3.fromRGB(70, 70, 74), Enum.Material.DiamondPlate)
	-- a cooler and loose bits on the deck by the ramps (lived-in, but the middle stays clear)
	part(b, "Cooler", Vector3.new(3, 1.8, 2), CFrame.new(-17, 0.9, -14), Color3.fromRGB(220, 60, 50), Enum.Material.Plastic, true)
	part(b, "CoolerLid", Vector3.new(3.1, 0.3, 2.1), CFrame.new(-17, 1.95, -14), TRIM, Enum.Material.Plastic)
	cyl(b, "Bucket", 1.6, 1.6, CFrame.new(17, 0.8, -26), Color3.fromRGB(240, 240, 232), Enum.Material.Plastic, true)
	part(b, "Rope", Vector3.new(2.2, 0.4, 2.2), CFrame.new(-17.5, 0.2, -27), Color3.fromRGB(200, 170, 110), Enum.Material.Fabric)
end

-- Warm string lights on four poles round the roof, and a work lamp clamped over his spot.
local function lights(b: B)
	local poles = { Vector3.new(-21.5, 0, -7.5), Vector3.new(21.5, 0, -7.5), Vector3.new(21.5, 0, 19.5), Vector3.new(-21.5, 0, 19.5) }
	local tops = {}
	for _, p in poles do
		part(b, "LightPole", Vector3.new(0.4, 9, 0.4), CFrame.new(p + Vector3.new(0, 4.5, 0)), PLANK_DARK, Enum.Material.Wood, true)
		table.insert(tops, p + Vector3.new(0, 8.6, 0))
	end
	for i = 1, 4 do
		local a, c = tops[i], tops[i % 4 + 1]
		local n = 6
		local prev = a
		for k = 1, n do
			local t = k / n
			local sag = math.sin(t * math.pi) * 1.4
			local pt = a:Lerp(c, t) - Vector3.new(0, sag, 0)
			part(b, "Wire", Vector3.new(0.08, 0.08, (pt - prev).Magnitude), CFrame.lookAt((pt + prev) / 2, pt), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
			if k < n then
				local bulb = Instance.new("Part")
				bulb.Shape = Enum.PartType.Ball
				put(b, bulb, "Bulb", Vector3.new(0.45, 0.45, 0.45), CFrame.new(pt - Vector3.new(0, 0.3, 0)), if k % 3 == 0 then Color3.fromRGB(255, 170, 110) else WARM, Enum.Material.Neon)
				bulb.CastShadow = false
				if k == 3 and i % 2 == 1 then -- two real lights on the long runs only (phones)
					light(bulb, 26, 1.1)
				end
			end
			prev = pt
		end
	end
	-- work lamp clamped to the tank's front leg, shining on his spot
	local head = part(b, "WorkLamp", Vector3.new(1.4, 1, 1.4), CFrame.lookAt(Vector3.new(-12, 8.5, 11.3), Vector3.new(0, 0, -2)), Color3.fromRGB(240, 200, 60), Enum.Material.Metal)
	local face = part(b, "LampFace", Vector3.new(1.1, 0.8, 0.1), CFrame.new(), WARM, Enum.Material.Neon)
	face.CFrame = head.CFrame * CFrame.new(0, 0, -0.72)
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Front
	s.Angle = 70
	s.Range = 30
	s.Brightness = 1.6
	s.Color = WARM
	s.Shadows = false
	s.Parent = head
end

function SalLair.Build(home: CFrame, deckY: number): (Model, Bounds)
	local model = Instance.new("Model")
	model.Name = "SalLair"
	local origin = CFrame.new(home.Position.X, deckY, home.Position.Z) * (home - home.Position)
	local b: B = { model = model, origin = origin }
	block(b, deckY)
	deck(b, deckY)
	tank(b)
	throne(b)
	junk(b)
	lights(b)
	model:SetAttribute("Lair", "BigSal")
	return model, { minX = -24, maxX = 24, minZ = -40, maxZ = 15 } -- massive arena bounds for scaled-up Big Sal
end

return SalLair
