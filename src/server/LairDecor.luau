--!strict
-- LairDecor: Environmental storytelling, themed monumental entrance portals, grounded perimeter
-- interior vignettes, catenary garlands, warm-vs-cool lighting contrast & leading-line approach props
-- for every boss lair in Drowned World.
-- Rules honored:
--   * All surfaces Smooth (zero studs).
--   * Every grounded prop raycasts onto Terrain/deck (or anchors to seabed anchorY <= -46) so ZERO parts float.
--   * Arena centers stay 100% clear for boss telegraphs & dodge footwork.
--   * Small decorative clutter/garlands/banners are CanCollide=false, CanQuery=false, CanTouch=false, CastShadow=false.

local Terrain = workspace.Terrain

local LairDecor = {}

type Theme = {
	title: string,
	signBg: Color3,
	signFg: Color3,
	accent: Color3,
	accent2: Color3,
	pillarCol: Color3,
	pillarMat: Enum.Material,
	trimCol: Color3,
	trimMat: Enum.Material,
	warmLight: Color3,
	coolLight: Color3,
	bannerCols: { Color3 },
	ropeCol: Color3,
	ropeMat: Enum.Material,
}

local THEMES: { [string]: Theme } = {
	Cartzilla = {
		title = "SUPERMART · AISLE 1",
		signBg = Color3.fromRGB(204, 52, 42),
		signFg = Color3.fromRGB(255, 232, 92),
		accent = Color3.fromRGB(255, 168, 36),
		accent2 = Color3.fromRGB(42, 44, 48),
		pillarCol = Color3.fromRGB(122, 118, 112),
		pillarMat = Enum.Material.Concrete,
		trimCol = Color3.fromRGB(146, 82, 48),
		trimMat = Enum.Material.CorrodedMetal,
		warmLight = Color3.fromRGB(255, 164, 58),
		coolLight = Color3.fromRGB(110, 214, 255),
		bannerCols = { Color3.fromRGB(238, 188, 42), Color3.fromRGB(214, 56, 46), Color3.fromRGB(42, 44, 48) },
		ropeCol = Color3.fromRGB(72, 74, 78),
		ropeMat = Enum.Material.CorrodedMetal,
	},
	PuttPutt = {
		title = "HOLE 9 · ENTER",
		signBg = Color3.fromRGB(36, 98, 56),
		signFg = Color3.fromRGB(255, 238, 178),
		accent = Color3.fromRGB(224, 58, 48),
		accent2 = Color3.fromRGB(244, 240, 228),
		pillarCol = Color3.fromRGB(156, 82, 64),
		pillarMat = Enum.Material.Brick,
		trimCol = Color3.fromRGB(238, 232, 218),
		trimMat = Enum.Material.SmoothPlastic,
		warmLight = Color3.fromRGB(255, 214, 116),
		coolLight = Color3.fromRGB(118, 232, 152),
		bannerCols = { Color3.fromRGB(224, 58, 48), Color3.fromRGB(248, 244, 232), Color3.fromRGB(52, 156, 78) },
		ropeCol = Color3.fromRGB(196, 168, 118),
		ropeMat = Enum.Material.Fabric,
	},
	Gulp = {
		title = "GATOR LAGOON",
		signBg = Color3.fromRGB(48, 72, 50),
		signFg = Color3.fromRGB(248, 224, 128),
		accent = Color3.fromRGB(78, 216, 178),
		accent2 = Color3.fromRGB(114, 146, 78),
		pillarCol = Color3.fromRGB(88, 66, 46),
		pillarMat = Enum.Material.Wood,
		trimCol = Color3.fromRGB(78, 112, 66),
		trimMat = Enum.Material.Grass,
		warmLight = Color3.fromRGB(255, 184, 78),
		coolLight = Color3.fromRGB(74, 234, 186),
		bannerCols = { Color3.fromRGB(234, 142, 52), Color3.fromRGB(56, 176, 164), Color3.fromRGB(168, 198, 92) },
		ropeCol = Color3.fromRGB(132, 108, 72),
		ropeMat = Enum.Material.Fabric,
	},
	BigRed = {
		title = "STATION 7 · TRENCH",
		signBg = Color3.fromRGB(156, 38, 34),
		signFg = Color3.fromRGB(255, 232, 168),
		accent = Color3.fromRGB(255, 86, 48),
		accent2 = Color3.fromRGB(152, 76, 224),
		pillarCol = Color3.fromRGB(128, 52, 46),
		pillarMat = Enum.Material.Brick,
		trimCol = Color3.fromRGB(132, 92, 58),
		trimMat = Enum.Material.Wood,
		warmLight = Color3.fromRGB(255, 118, 64),
		coolLight = Color3.fromRGB(132, 98, 255),
		bannerCols = { Color3.fromRGB(228, 58, 48), Color3.fromRGB(154, 78, 228), Color3.fromRGB(56, 212, 224) },
		ropeCol = Color3.fromRGB(68, 66, 72),
		ropeMat = Enum.Material.CorrodedMetal,
	},
	Pelly = {
		title = "PIER 4 · ROOST",
		signBg = Color3.fromRGB(36, 74, 102),
		signFg = Color3.fromRGB(252, 238, 206),
		accent = Color3.fromRGB(238, 128, 42),
		accent2 = Color3.fromRGB(242, 236, 224),
		pillarCol = Color3.fromRGB(118, 88, 58),
		pillarMat = Enum.Material.Wood,
		trimCol = Color3.fromRGB(154, 132, 104),
		trimMat = Enum.Material.WoodPlanks,
		warmLight = Color3.fromRGB(255, 202, 108),
		coolLight = Color3.fromRGB(116, 208, 242),
		bannerCols = { Color3.fromRGB(238, 122, 38), Color3.fromRGB(244, 240, 230), Color3.fromRGB(48, 128, 178) },
		ropeCol = Color3.fromRGB(192, 162, 112),
		ropeMat = Enum.Material.Fabric,
	},
	Keeper = {
		title = "LIGHTHOUSE COVE",
		signBg = Color3.fromRGB(28, 46, 72),
		signFg = Color3.fromRGB(238, 244, 252),
		accent = Color3.fromRGB(116, 232, 255),
		accent2 = Color3.fromRGB(186, 146, 68),
		pillarCol = Color3.fromRGB(78, 68, 56),
		pillarMat = Enum.Material.Wood,
		trimCol = Color3.fromRGB(92, 100, 108),
		trimMat = Enum.Material.Cobblestone,
		warmLight = Color3.fromRGB(255, 198, 92),
		coolLight = Color3.fromRGB(108, 232, 255),
		bannerCols = { Color3.fromRGB(28, 58, 108), Color3.fromRGB(236, 228, 208), Color3.fromRGB(188, 58, 48) },
		ropeCol = Color3.fromRGB(168, 144, 102),
		ropeMat = Enum.Material.Fabric,
	},
	Snow = {
		title = "NORTH COVE",
		signBg = Color3.fromRGB(156, 36, 44),
		signFg = Color3.fromRGB(255, 242, 196),
		accent = Color3.fromRGB(124, 228, 255),
		accent2 = Color3.fromRGB(224, 48, 56),
		pillarCol = Color3.fromRGB(128, 212, 248),
		pillarMat = Enum.Material.Ice,
		trimCol = Color3.fromRGB(236, 246, 255),
		trimMat = Enum.Material.Snow,
		warmLight = Color3.fromRGB(255, 208, 98),
		coolLight = Color3.fromRGB(116, 232, 255),
		bannerCols = { Color3.fromRGB(224, 48, 56), Color3.fromRGB(48, 168, 88), Color3.fromRGB(255, 212, 82) },
		ropeCol = Color3.fromRGB(232, 196, 98),
		ropeMat = Enum.Material.Fabric,
	},
	Shellback = {
		title = "TIDAL LAIR",
		signBg = Color3.fromRGB(32, 86, 92),
		signFg = Color3.fromRGB(246, 236, 206),
		accent = Color3.fromRGB(78, 232, 214),
		accent2 = Color3.fromRGB(218, 96, 62),
		pillarCol = Color3.fromRGB(78, 84, 86),
		pillarMat = Enum.Material.Slate,
		trimCol = Color3.fromRGB(148, 118, 84),
		trimMat = Enum.Material.Wood,
		warmLight = Color3.fromRGB(255, 192, 92),
		coolLight = Color3.fromRGB(78, 236, 222),
		bannerCols = { Color3.fromRGB(228, 96, 62), Color3.fromRGB(72, 208, 192), Color3.fromRGB(242, 232, 208) },
		ropeCol = Color3.fromRGB(184, 156, 108),
		ropeMat = Enum.Material.Fabric,
	},
	IggyRex = {
		title = "HAZARD ZONE",
		signBg = Color3.fromRGB(228, 134, 28),
		signFg = Color3.fromRGB(28, 28, 30),
		accent = Color3.fromRGB(118, 242, 74),
		accent2 = Color3.fromRGB(255, 122, 28),
		pillarCol = Color3.fromRGB(96, 98, 94),
		pillarMat = Enum.Material.Concrete,
		trimCol = Color3.fromRGB(132, 74, 42),
		trimMat = Enum.Material.CorrodedMetal,
		warmLight = Color3.fromRGB(255, 148, 42),
		coolLight = Color3.fromRGB(124, 244, 78),
		bannerCols = { Color3.fromRGB(248, 148, 28), Color3.fromRGB(32, 32, 34), Color3.fromRGB(124, 238, 82) },
		ropeCol = Color3.fromRGB(238, 184, 42),
		ropeMat = Enum.Material.Fabric,
	},
	Scorchbill = {
		title = "ASHEN PAD",
		signBg = Color3.fromRGB(64, 34, 28),
		signFg = Color3.fromRGB(255, 192, 82),
		accent = Color3.fromRGB(255, 108, 36),
		accent2 = Color3.fromRGB(48, 44, 42),
		pillarCol = Color3.fromRGB(58, 52, 48),
		pillarMat = Enum.Material.CorrodedMetal,
		trimCol = Color3.fromRGB(118, 62, 42),
		trimMat = Enum.Material.Slate,
		warmLight = Color3.fromRGB(255, 124, 42),
		coolLight = Color3.fromRGB(255, 206, 86),
		bannerCols = { Color3.fromRGB(218, 68, 32), Color3.fromRGB(48, 42, 38), Color3.fromRGB(255, 178, 48) },
		ropeCol = Color3.fromRGB(56, 52, 50),
		ropeMat = Enum.Material.CorrodedMetal,
	},
	BigMardi = {
		title = "KREWE BARN",
		signBg = Color3.fromRGB(92, 36, 138),
		signFg = Color3.fromRGB(255, 214, 68),
		accent = Color3.fromRGB(255, 204, 56),
		accent2 = Color3.fromRGB(56, 182, 92),
		pillarCol = Color3.fromRGB(112, 74, 48),
		pillarMat = Enum.Material.Wood,
		trimCol = Color3.fromRGB(132, 48, 168),
		trimMat = Enum.Material.WoodPlanks,
		warmLight = Color3.fromRGB(255, 208, 72),
		coolLight = Color3.fromRGB(156, 88, 248),
		bannerCols = { Color3.fromRGB(142, 56, 208), Color3.fromRGB(255, 206, 56), Color3.fromRGB(48, 182, 92) },
		ropeCol = Color3.fromRGB(255, 208, 78),
		ropeMat = Enum.Material.Fabric,
	},
	BigSal = {
		title = "HARBOR YARD",
		signBg = Color3.fromRGB(72, 62, 52),
		signFg = Color3.fromRGB(255, 216, 112),
		accent = Color3.fromRGB(238, 152, 42),
		accent2 = Color3.fromRGB(82, 92, 98),
		pillarCol = Color3.fromRGB(98, 68, 48),
		pillarMat = Enum.Material.CorrodedMetal,
		trimCol = Color3.fromRGB(198, 148, 42),
		trimMat = Enum.Material.Metal,
		warmLight = Color3.fromRGB(255, 192, 78),
		coolLight = Color3.fromRGB(108, 204, 232),
		bannerCols = { Color3.fromRGB(218, 148, 38), Color3.fromRGB(48, 52, 58), Color3.fromRGB(168, 72, 44) },
		ropeCol = Color3.fromRGB(76, 72, 68),
		ropeMat = Enum.Material.CorrodedMetal,
	},
}

local function getTheme(id: string): Theme
	return THEMES[id] or THEMES.Keeper
end

local terrainRP: RaycastParams? = nil
local function getTerrainRP(): RaycastParams
	if not terrainRP then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { Terrain }
		rp.IgnoreWater = true
		terrainRP = rp
	end
	return terrainRP :: RaycastParams
end

local function groundY(x: number, z: number, fallbackY: number, seaY: number, allowUnderWater: boolean?, clampMinToFallback: boolean?): number
	-- Start raycast strictly BELOW cave dome ceiling (+10 above floor) so we never snap props onto overhead walls/roof!
	local hit = workspace:Raycast(Vector3.new(x, fallbackY + 10, z), Vector3.new(0, -100, 0), getTerrainRP())
	if hit and hit.Material ~= Enum.Material.Water then
		if allowUnderWater or hit.Position.Y >= seaY - 1.5 then
			if clampMinToFallback then
				if hit.Position.Y < fallbackY - 0.4 or hit.Position.Y > fallbackY + 5 then
					return fallbackY
				end
			end
			return hit.Position.Y
		end
	end
	return fallbackY
end

-- Exact floor height strictly for interior cave/plaza props (never snaps onto mountain dome ceiling!)
local function interiorFloorY(x: number, z: number, floorY: number, seaY: number): number
	local hit = workspace:Raycast(Vector3.new(x, floorY + 3.0, z), Vector3.new(0, -6.0, 0), getTerrainRP())
	if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y >= floorY - 0.5 and hit.Position.Y <= floorY + 2.0 then
		return math.max(floorY, hit.Position.Y)
	end
	return floorY
end

local function mkPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	collide: boolean?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	local c = collide == true
	p.CanCollide = c
	p.CanQuery = c
	p.CanTouch = false
	p.CastShadow = c and size.Magnitude > 5
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Adds a deep stone/timber foundation column directly under a prop so nothing EVER floats on sloped shore edges.
local function anchorFooting(parent: Instance, x: number, z: number, topY: number, seaY: number, width: number, col: Color3, mat: Enum.Material)
	local hit = workspace:Raycast(Vector3.new(x, topY + 2, z), Vector3.new(0, -90, 0), getTerrainRP())
	local botY = if hit and hit.Material ~= Enum.Material.Water then math.min(hit.Position.Y - 1.5, topY - 1.0) else math.min(seaY - 46, topY - 8.0)
	local h = math.max(2.0, topY - botY)
	mkPart(parent, "PropFooting", Vector3.new(width, h, width), CFrame.new(x, botY + h * 0.5, z), col, mat, false)
end

local function mkWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	collide: boolean?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = mat
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	local c = collide == true
	w.CanCollide = c
	w.CanQuery = c
	w.CanTouch = false
	w.CastShadow = c and size.Magnitude > 5
	w.Parent = parent
	return w
end

local function addLight(parent: BasePart, color: Color3, range: number, brightness: number)
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = range
	pl.Brightness = brightness
	pl.Shadows = false
	pl.Parent = parent
end

local function addBoardText(board: BasePart, text: string, fg: Color3, bg: Color3)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 32
		sg.LightInfluence = 0.05
		sg.MaxDistance = 420
		sg.Parent = board
		local bgFrame = Instance.new("Frame")
		bgFrame.Size = UDim2.fromScale(1, 1)
		bgFrame.BackgroundColor3 = bg
		bgFrame.BorderSizePixel = 0
		bgFrame.Parent = sg
		local stroke = Instance.new("UIStroke")
		stroke.Color = fg
		stroke.Thickness = 6
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bgFrame
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(0.92, 0.84)
		lbl.Position = UDim2.fromScale(0.04, 0.08)
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.TextColor3 = fg
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.Parent = bgFrame
	end
end

-- Helper: Catenary rope/chain garland with optional hanging pennants or warm bulbs
local function buildGarland(
	parent: Instance,
	p0: Vector3,
	p1: Vector3,
	sag: number,
	segs: number,
	ropeCol: Color3,
	ropeMat: Enum.Material,
	lampCol: Color3?,
	pennantCols: { Color3 }?,
	lightOn: boolean?
)
	local prev = p0
	for i = 1, segs do
		local t = i / segs
		local nxt = p0:Lerp(p1, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		local len = (nxt - prev).Magnitude
		if len > 0.2 then
			local segCF = CFrame.lookAt((prev + nxt) * 0.5, nxt)
			mkPart(parent, "GarlandCord", Vector3.new(0.32, 0.32, len + 0.15), segCF, ropeCol, ropeMat, false)
		end
		if i < segs then
			local mid = nxt
			if pennantCols and #pennantCols > 0 then
				local pCol = pennantCols[((i - 1) % #pennantCols) + 1]
				local dir = (p1 - p0).Unit
				local penCF = CFrame.lookAt(mid - Vector3.new(0, 1.35, 0), mid - Vector3.new(0, 1.35, 0) + dir)
				mkWedge(parent, "GarlandPennant", Vector3.new(0.22, 2.5, 2.0), penCF * CFrame.Angles(math.pi, math.pi * 0.5, 0), pCol, Enum.Material.Fabric, false)
			end
			if lampCol and (i % 2 == 1) then
				local bulb = mkPart(parent, "GarlandBulb", Vector3.new(1.05, 1.05, 1.05), CFrame.new(mid - Vector3.new(0, 0.85, 0)), lampCol, Enum.Material.Neon, false, Enum.PartType.Ball)
				if lightOn and (i == math.floor(segs * 0.5)) then
					addLight(bulb, lampCol, 34, 1.7)
				end
			end
		end
		prev = nxt
	end
end

-- Grounded iron brazier / lantern bowl with warm glowing embers
local function buildBrazier(parent: Instance, cf: CFrame, height: number, flameCol: Color3, baseCol: Color3, withLight: boolean?)
	mkPart(parent, "BrazierPedestal", Vector3.new(2.8, height, 2.8), cf * CFrame.new(0, height * 0.5 - 0.18, 0), baseCol, Enum.Material.Cobblestone, true)
	mkPart(parent, "BrazierBowl", Vector3.new(1.6, 4.2, 4.2), cf * CFrame.new(0, height + 0.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(48, 46, 44), Enum.Material.CorrodedMetal, false, Enum.PartType.Cylinder)
	local flame = mkPart(parent, "BrazierFlame", Vector3.new(2.3, 2.7, 2.3), cf * CFrame.new(0, height + 1.8, 0), flameCol, Enum.Material.Neon, false, Enum.PartType.Ball)
	if withLight then
		addLight(flame, flameCol, 42, 2.1)
	end
end

-- Grounded wooden crate + tilted lid + optional accent strap
local function buildCrate(parent: Instance, cf: CFrame, s: number, col: Color3, strapCol: Color3?, solid: boolean?)
	mkPart(parent, "DecorCrate", Vector3.new(3.8 * s, 3.0 * s, 3.6 * s), cf * CFrame.new(0, 1.5 * s - 0.12, 0), col, Enum.Material.WoodPlanks, solid)
	if strapCol then
		mkPart(parent, "CrateRibbonX", Vector3.new(4.0 * s, 3.1 * s, 0.55 * s), cf * CFrame.new(0, 1.5 * s - 0.12, 0), strapCol, Enum.Material.Fabric, false)
		mkPart(parent, "CrateRibbonZ", Vector3.new(0.55 * s, 3.1 * s, 3.8 * s), cf * CFrame.new(0, 1.5 * s - 0.12, 0), strapCol, Enum.Material.Fabric, false)
	end
end

-- Grounded ribbed oil drum / barrel (upright or tipped)
local function buildDrum(parent: Instance, cf: CFrame, col: Color3, tipped: boolean?)
	if tipped then
		mkPart(parent, "DecorDrum", Vector3.new(4.4, 2.8, 2.8), cf * CFrame.new(0, 1.32, 0), col, Enum.Material.CorrodedMetal, false, Enum.PartType.Cylinder)
	else
		mkPart(parent, "DecorDrum", Vector3.new(4.4, 2.8, 2.8), cf * CFrame.new(0, 2.08, 0) * CFrame.Angles(0, 0, math.pi * 0.5), col, Enum.Material.CorrodedMetal, true, Enum.PartType.Cylinder)
	end
end

-- Concrete Jersey barrier with yellow/black caution chevron
local function buildJerseyBarrier(parent: Instance, cf: CFrame, col: Color3, stripeCol: Color3)
	mkPart(parent, "JerseyBase", Vector3.new(8.2, 1.4, 2.6), cf * CFrame.new(0, 0.62, 0), col, Enum.Material.Concrete, true)
	mkPart(parent, "JerseyTop", Vector3.new(8.0, 2.2, 1.4), cf * CFrame.new(0, 2.2, 0), col, Enum.Material.Concrete, true)
	for si = -1, 1 do
		mkPart(parent, "HazardStripe", Vector3.new(1.5, 0.85, 1.55), cf * CFrame.new(si * 2.4, 2.55, 0), stripeCol, Enum.Material.SmoothPlastic, false)
	end
end

-- Rusted shopping cart prop (Cartzilla signature!)
local function buildShoppingCart(parent: Instance, cf: CFrame, s: number, tipped: boolean?)
	local rot = if tipped then CFrame.Angles(math.rad(72), 0, math.rad(14)) * CFrame.new(0, 1.4 * s, 0) else CFrame.new()
	local base = cf * rot
	local metal = Color3.fromRGB(152, 158, 162)
	local rust = Color3.fromRGB(142, 76, 48)
	mkPart(parent, "CartBasket", Vector3.new(3.0 * s, 2.0 * s, 4.2 * s), base * CFrame.new(0, 2.4 * s, 0), metal, Enum.Material.DiamondPlate, false)
	mkPart(parent, "CartFrame", Vector3.new(2.8 * s, 0.45 * s, 4.0 * s), base * CFrame.new(0, 0.8 * s, 0), rust, Enum.Material.CorrodedMetal, false)
	mkPart(parent, "CartHandle", Vector3.new(3.2 * s, 0.45 * s, 0.45 * s), base * CFrame.new(0, 3.6 * s, 2.2 * s), Color3.fromRGB(214, 58, 48), Enum.Material.SmoothPlastic, false)
	for _, wx in { -1.2, 1.2 } do
		for _, wz in { -1.6, 1.6 } do
			mkPart(parent, "CartWheel", Vector3.new(0.45 * s, 0.9 * s, 0.9 * s), base * CFrame.new(wx * s, 0.42 * s, wz * s), Color3.fromRGB(36, 38, 40), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		end
	end
end

-- Rusted ship anchor prop (Keeper / Shellback signature!)
local function buildShipAnchor(parent: Instance, cf: CFrame, s: number)
	local iron = Color3.fromRGB(68, 72, 76)
	local rust = Color3.fromRGB(122, 68, 46)
	mkPart(parent, "AnchorShaft", Vector3.new(1.3 * s, 11.5 * s, 1.3 * s), cf * CFrame.new(0, 5.4 * s, 0), iron, Enum.Material.CorrodedMetal, true)
	mkPart(parent, "AnchorStock", Vector3.new(7.4 * s, 1.1 * s, 1.1 * s), cf * CFrame.new(0, 9.6 * s, 0), rust, Enum.Material.CorrodedMetal, false)
	mkPart(parent, "AnchorRing", Vector3.new(0.6 * s, 2.6 * s, 2.6 * s), cf * CFrame.new(0, 11.6 * s, 0) * CFrame.Angles(0, math.pi * 0.5, 0), rust, Enum.Material.CorrodedMetal, false, Enum.PartType.Cylinder)
	mkPart(parent, "AnchorCrown", Vector3.new(7.2 * s, 1.4 * s, 1.4 * s), cf * CFrame.new(0, 1.1 * s, 0), iron, Enum.Material.CorrodedMetal, false)
	for _, sx in { -1, 1 } do
		mkWedge(parent, "AnchorFluke", Vector3.new(1.4 * s, 4.2 * s, 2.4 * s), cf * CFrame.new(sx * 3.8 * s, 2.7 * s, 0) * CFrame.Angles(0, sx * math.pi * 0.5, math.rad(sx * -26)), iron, Enum.Material.CorrodedMetal, false)
	end
end

-- Small weathered rowboat hull (Gulp / Pelly signature!)
local function buildRowboat(parent: Instance, cf: CFrame, hullCol: Color3, s: number)
	mkPart(parent, "RowboatHull", Vector3.new(5.6 * s, 1.8 * s, 11.5 * s), cf * CFrame.new(0, 0.72 * s, 0), hullCol, Enum.Material.WoodPlanks, true)
	mkPart(parent, "RowboatSeat1", Vector3.new(5.0 * s, 0.45 * s, 1.6 * s), cf * CFrame.new(0, 1.4 * s, -2.0 * s), Color3.fromRGB(118, 86, 54), Enum.Material.WoodPlanks, false)
	mkPart(parent, "RowboatSeat2", Vector3.new(5.0 * s, 0.45 * s, 1.6 * s), cf * CFrame.new(0, 1.4 * s, 2.0 * s), Color3.fromRGB(118, 86, 54), Enum.Material.WoodPlanks, false)
	mkWedge(parent, "RowboatBow", Vector3.new(5.6 * s, 2.0 * s, 3.6 * s), cf * CFrame.new(0, 0.85 * s, -7.5 * s) * CFrame.Angles(0, math.pi, 0), hullCol, Enum.Material.WoodPlanks, false)
end

-- Striped candy-cane barrier stake (Snow / Frostbite signature!)
local function buildCandyStake(parent: Instance, cf: CFrame, h: number)
	local segs = 4
	local segH = h / segs
	for i = 1, segs do
		local col = if i % 2 == 1 then Color3.fromRGB(224, 46, 54) else Color3.fromRGB(246, 248, 252)
		mkPart(parent, "CandyStake", Vector3.new(segH + 0.08, 1.35, 1.35), cf * CFrame.new(0, (i - 0.5) * segH - 0.15, 0) * CFrame.Angles(0, 0, math.pi * 0.5), col, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	end
	mkPart(parent, "CandyStakeCap", Vector3.new(1.5, 1.5, 1.5), cf * CFrame.new(0, h, 0), Color3.fromRGB(255, 212, 82), Enum.Material.Neon, false, Enum.PartType.Ball)
end

-- Tall tattered banner pole (adds strong vertical silhouette rhythm!)
local function buildBannerPole(parent: Instance, cf: CFrame, height: number, col1: Color3, col2: Color3)
	mkPart(parent, "BannerPole", Vector3.new(height, 0.75, 0.75), cf * CFrame.new(0, height * 0.5 - 0.2, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(76, 62, 48), Enum.Material.Wood, false, Enum.PartType.Cylinder)
	mkPart(parent, "BannerArm", Vector3.new(5.2, 0.45, 0.45), cf * CFrame.new(2.4, height - 1.2, 0), Color3.fromRGB(76, 62, 48), Enum.Material.Wood, false)
	mkPart(parent, "BannerCloth", Vector3.new(4.2, height * 0.42, 0.18), cf * CFrame.new(2.4, height - 1.2 - height * 0.21, 0), col1, Enum.Material.Fabric, false)
	mkWedge(parent, "BannerTail", Vector3.new(0.18, 2.2, 4.2), cf * CFrame.new(2.4, height - 1.2 - height * 0.42 - 1.0, 0) * CFrame.Angles(math.pi, math.pi * 0.5, 0), col2, Enum.Material.Fabric, false)
end

-- Golf flag + sandtrap cup + giant dimpled ball vignette (PuttPutt!)
local function buildGolfCluster(parent: Instance, cf: CFrame, s: number)
	mkPart(parent, "SandBunker", Vector3.new(0.55, 11 * s, 9 * s), cf * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(236, 218, 168), Enum.Material.Sand, false, Enum.PartType.Cylinder)
	mkPart(parent, "GolfFlagPole", Vector3.new(14 * s, 0.48, 0.48), cf * CFrame.new(0, 7 * s - 0.15, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(246, 244, 236), Enum.Material.Metal, false, Enum.PartType.Cylinder)
	mkWedge(parent, "GolfFlag", Vector3.new(0.24, 3.6 * s, 5.4 * s), cf * CFrame.new(2.6 * s, 12.2 * s, 0) * CFrame.Angles(0, -math.pi * 0.5, 0), Color3.fromRGB(228, 52, 44), Enum.Material.Fabric, false)
	mkPart(parent, "OversizedGolfBall", Vector3.new(3.2 * s, 3.2 * s, 3.2 * s), cf * CFrame.new(-3.4 * s, 1.45 * s, 1.8 * s), Color3.fromRGB(248, 248, 250), Enum.Material.SmoothPlastic, true, Enum.PartType.Ball)
end

-- Glowing reed / lily-pad / coral-spore accent (low-mid non-blocking life!)
local function buildGlowingReeds(parent: Instance, cf: CFrame, col: Color3, count: number, seed: number)
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + seed * 0.8
		local rad = 1.4 + (i % 2) * 1.1
		local h = 4.2 + ((i + seed) % 3) * 1.8
		local rx, rz = math.cos(a) * rad, math.sin(a) * rad
		mkPart(parent, "SwampReed", Vector3.new(0.42, h, 0.42), cf * CFrame.new(rx, h * 0.45 - 0.15, rz) * CFrame.Angles((i % 3 - 1) * 0.12, a, ((i + 1) % 3 - 1) * 0.1), Color3.fromRGB(58, 108, 62), Enum.Material.Grass, false)
		if i % 2 == 0 then
			mkPart(parent, "ReedGlowTip", Vector3.new(0.85, 1.1, 0.85), cf * CFrame.new(rx, h * 0.9 - 0.1, rz), col, Enum.Material.Neon, false, Enum.PartType.Ball)
		end
	end
end

-- Grounded cluster helper for theme-specific props (used both outside entrance & along cave perimeter!)
local function placeThemeCluster(parent: Instance, id: string, cf: CFrame, th: Theme, scale: number, seed: number, sideSign: number)
	if id == "Cartzilla" then
		buildShoppingCart(parent, cf * CFrame.new(0, 0, 0) * CFrame.Angles(0, seed * 0.7, 0), 1.05 * scale, seed % 2 == 0)
		buildShoppingCart(parent, cf * CFrame.new(sideSign * 4.2, 0, 2.2) * CFrame.Angles(0, seed * 1.3 + 0.8, 0), 0.95 * scale, seed % 2 == 1)
		buildJerseyBarrier(parent, cf * CFrame.new(-sideSign * 3.8, 0, -3.2) * CFrame.Angles(0, math.rad(sideSign * 22), 0), Color3.fromRGB(168, 166, 160), Color3.fromRGB(246, 184, 34))
		buildDrum(parent, cf * CFrame.new(sideSign * 2.2, 0, -4.6), Color3.fromRGB(184, 72, 42), seed % 3 == 0)
		buildCrate(parent, cf * CFrame.new(-sideSign * 1.5, 0, 4.4) * CFrame.Angles(0, 0.35, 0), 1.0 * scale, Color3.fromRGB(132, 96, 62), Color3.fromRGB(68, 128, 198), true)
	elseif id == "PuttPutt" then
		buildGolfCluster(parent, cf, 1.05 * scale)
		buildCrate(parent, cf * CFrame.new(sideSign * 5.2, 0, 3.0) * CFrame.Angles(0, -0.4, 0), 0.9 * scale, Color3.fromRGB(148, 108, 68), nil, true)
		mkPart(parent, "SandbagCurb", Vector3.new(4.2, 1.25, 1.9), cf * CFrame.new(-sideSign * 4.8, 0.52, -2.5) * CFrame.Angles(0, math.rad(sideSign * 18), 0), Color3.fromRGB(186, 168, 132), Enum.Material.Fabric, false)
	elseif id == "Gulp" then
		buildGlowingReeds(parent, cf * CFrame.new(sideSign * 3.6, 0, -2.8), th.coolLight, 5, seed)
		if seed % 2 == 0 then
			buildRowboat(parent, cf * CFrame.new(-sideSign * 2.0, 0, 2.0) * CFrame.Angles(0, math.rad(sideSign * 34), math.rad(sideSign * 8)), Color3.fromRGB(98, 124, 92), 0.85 * scale)
		else
			-- Weathered mossy bones / giant rib arch leaning out of bank
			for ri = 1, 3 do
				mkPart(parent, "MossyRib", Vector3.new(0.85, 7.5 * scale, 0.85), cf * CFrame.new((ri - 2) * 2.6, 3.2 * scale, 0) * CFrame.Angles(0, 0, math.rad(sideSign * (18 + ri * 5))), Color3.fromRGB(224, 218, 196), Enum.Material.Concrete, false)
			end
		end
		buildCrate(parent, cf * CFrame.new(sideSign * 5.5, 0, 2.5) * CFrame.Angles(0, 0.4, 0), 0.95 * scale, Color3.fromRGB(118, 86, 54), nil, true)
	elseif id == "BigRed" then
		mkPart(parent, "ClusterHydrant", Vector3.new(4.8, 2.4, 2.4), cf * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(214, 48, 38), Enum.Material.Metal, true, Enum.PartType.Cylinder)
		mkPart(parent, "HydrantCap", Vector3.new(1.5, 1.5, 1.5), cf * CFrame.new(0, 5.0, 0), Color3.fromRGB(255, 86, 48), Enum.Material.Neon, false, Enum.PartType.Ball)
		for ci = 1, 3 do
			local sp = mkPart(parent, "BiolumSpore", Vector3.new(1.6 + ci * 0.4, 1.6 + ci * 0.4, 1.6 + ci * 0.4), cf * CFrame.new(sideSign * (2.6 + ci * 1.4), 0.9 + ci * 0.6, (ci - 2) * 1.8), if ci % 2 == 0 then th.coolLight else Color3.fromRGB(68, 224, 214), Enum.Material.Neon, false, Enum.PartType.Ball)
			sp.Transparency = 0.08
		end
		buildDrum(parent, cf * CFrame.new(-sideSign * 3.8, 0, 2.8), Color3.fromRGB(168, 56, 42), seed % 2 == 0)
		buildCrate(parent, cf * CFrame.new(sideSign * 2.2, 0, 4.0) * CFrame.Angles(0, -0.3, 0), 1.0 * scale, Color3.fromRGB(122, 82, 52), Color3.fromRGB(224, 182, 72), true)
	elseif id == "Pelly" then
		buildCrate(parent, cf * CFrame.new(0, 0, 0) * CFrame.Angles(0, 0.25, 0), 1.15 * scale, Color3.fromRGB(146, 106, 66), nil, true)
		buildDrum(parent, cf * CFrame.new(sideSign * 4.4, 0, -1.6), Color3.fromRGB(218, 108, 38), false)
		buildDrum(parent, cf * CFrame.new(sideSign * 3.2, 0, 2.8), Color3.fromRGB(58, 118, 158), true)
		-- Colorful harbor buoys piled cleanly at base
		for bi = 1, 3 do
			mkPart(parent, "BuoyPile", Vector3.new(2.2, 2.2, 2.2), cf * CFrame.new(-sideSign * (2.6 + bi * 1.0), 0.98, -1.8 + bi * 1.1), if bi % 2 == 0 then Color3.fromRGB(242, 114, 38) else Color3.fromRGB(246, 242, 232), Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)
		end
		-- Driftwood nest sticks
		mkPart(parent, "DriftwoodRib", Vector3.new(8.5 * scale, 1.3, 1.4), cf * CFrame.new(-sideSign * 1.2, 0.55, 3.8) * CFrame.Angles(0, 0.55, 0.08), Color3.fromRGB(168, 146, 118), Enum.Material.Wood, false)
	elseif id == "Keeper" then
		buildShipAnchor(parent, cf * CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(sideSign * -28), math.rad(sideSign * 10)), 0.88 * scale)
		buildDrum(parent, cf * CFrame.new(sideSign * 4.8, 0, 2.2), Color3.fromRGB(56, 72, 92), false)
		buildCrate(parent, cf * CFrame.new(-sideSign * 4.2, 0, 2.8) * CFrame.Angles(0, 0.4, 0), 1.0 * scale, Color3.fromRGB(118, 86, 56), Color3.fromRGB(186, 146, 68), true)
		-- Glowing sea-glass lantern cluster on dock crate
		mkPart(parent, "SeaGlassOrb", Vector3.new(1.8, 2.1, 1.8), cf * CFrame.new(-sideSign * 4.2, 3.85 * scale, 2.8), th.coolLight, Enum.Material.Neon, false, Enum.PartType.Ball)
	elseif id == "Snow" then
		buildCandyStake(parent, cf * CFrame.new(sideSign * 4.2, 0, -2.5), 7.5 * scale)
		buildCrate(parent, cf * CFrame.new(-sideSign * 1.2, 0, 1.0) * CFrame.Angles(0, math.rad(18 * sideSign), 0), 1.15 * scale, Color3.fromRGB(218, 48, 56), Color3.fromRGB(255, 214, 78), true)
		buildCrate(parent, cf * CFrame.new(sideSign * 2.2, 0, 3.4) * CFrame.Angles(0, math.rad(-26 * sideSign), 0), 0.88 * scale, Color3.fromRGB(48, 168, 88), Color3.fromRGB(255, 214, 78), true)
		mkWedge(parent, "IceShardAccent", Vector3.new(2.2 * scale, 8.2 * scale, 2.2 * scale), cf * CFrame.new(-sideSign * 4.8, 3.8 * scale, 2.2) * CFrame.Angles(0.12, seed, math.rad(sideSign * -14)), Color3.fromRGB(116, 224, 255), Enum.Material.Ice, false)
	else
		buildCrate(parent, cf, 1.05 * scale, Color3.fromRGB(136, 98, 62), th.accent, true)
		buildDrum(parent, cf * CFrame.new(sideSign * 4.2, 0, 1.5), th.accent2, false)
	end
end

-- 1. MONUMENTAL THEMED CAVE ENTRANCE PORTAL (reads from 150-400 studs out!)
function LairDecor.DecorateCaveEntrance(
	parent: Instance,
	id: string,
	centre: CFrame,
	half: Vector2,
	seaY: number,
	anchorY: number,
	isIce: boolean?
)
	local th = getTheme(if isIce then "Snow" else id)
	local m = Instance.new("Model")
	m.Name = "LairEntrancePortal_" .. id
	local hx, hz = half.X, half.Y
	local floorY = centre.Position.Y
	local mouthZ = -hz * 0.88
	local archHalfW = math.clamp(hx * 0.16, 17, 23)
	local archH = 26

	-- Twin deep-grounded entrance monolith pillars (replacing boring thin grey rectangles!)
	local leftTop = (centre * CFrame.new(-archHalfW, archH, mouthZ)).Position
	local rightTop = (centre * CFrame.new(archHalfW, archH, mouthZ)).Position
	for _, sx in { -1, 1 } do
		local baseCF = centre * CFrame.new(sx * archHalfW, 0, mouthZ)
		local wp = baseCF.Position
		local botY = math.min(anchorY - 1, groundY(wp.X, wp.Z, floorY - 6, seaY, true) - 2)
		local topY = floorY + archH + 4
		local pilH = math.max(archH + 6, topY - botY)
		local pilPos = Vector3.new(wp.X, botY + pilH * 0.5, wp.Z)
		local pilCF = CFrame.new(pilPos) * baseCF.Rotation

		mkPart(m, "PortalPillar", Vector3.new(5.6, pilH, 5.6), pilCF, th.pillarCol, th.pillarMat, true)
		-- Base plinth cuff + mid collar band + upper capital for rich silhouette (no plain box!)
		mkPart(m, "PortalPlinth", Vector3.new(7.4, 3.6, 7.4), baseCF * CFrame.new(0, 1.6, 0), th.trimCol, th.trimMat, true)
		mkPart(m, "PortalBandMid", Vector3.new(6.4, 1.8, 6.4), baseCF * CFrame.new(0, archH * 0.45, 0), th.accent, Enum.Material.SmoothPlastic, false)
		mkPart(m, "PortalCap", Vector3.new(7.8, 2.6, 7.8), baseCF * CFrame.new(0, archH + 1.2, 0), th.trimCol, th.trimMat, false)
		-- Hero beacon globe perched atop each pillar (warm vs cool signature contrast!)
		local beaconCol = if sx < 0 then th.warmLight else th.coolLight
		local orb = mkPart(m, "PortalBeacon", Vector3.new(3.4, 3.4, 3.4), baseCF * CFrame.new(0, archH + 5.2, 0), beaconCol, Enum.Material.Neon, false, Enum.PartType.Ball)
		addLight(orb, beaconCol, 68, 2.4)

		-- Tall flanking banner poles angled slightly outward for iconic silhouette (with grounded shore footing!)
		local banCF = centre * CFrame.new(sx * (archHalfW + 8.5), 0, mouthZ - 3.5)
		local bGY = math.max(groundY(banCF.Position.X, banCF.Position.Z, floorY, seaY, true, false), floorY - 0.1)
		anchorFooting(m, banCF.Position.X, banCF.Position.Z, bGY + 0.1, seaY, 2.2, th.trimCol, Enum.Material.Cobblestone)
		buildBannerPole(m, CFrame.new(banCF.Position.X, bGY, banCF.Position.Z) * baseCF.Rotation * CFrame.Angles(0, if sx < 0 then 0 else math.pi, 0), 22, th.bannerCols[1], th.bannerCols[2])

		-- Flanking warm amber braziers right at the mouth threshold (with grounded stone footing down into shore/deck!)
		local brazCF = centre * CFrame.new(sx * (archHalfW - 4.2), 0, mouthZ - 8.5)
		local brGY = math.max(groundY(brazCF.Position.X, brazCF.Position.Z, floorY, seaY, true, false), floorY - 0.1)
		anchorFooting(m, brazCF.Position.X, brazCF.Position.Z, brGY + 0.1, seaY, 3.6, Color3.fromRGB(72, 74, 72), Enum.Material.Cobblestone)
		buildBrazier(m, CFrame.new(brazCF.Position.X, brGY, brazCF.Position.Z) * baseCF.Rotation, 4.4, th.warmLight, Color3.fromRGB(72, 74, 72), true)

		-- Rich themed storytelling cluster seated on a grounded timber/stone apron pad at each entrance flank
		local clCF = centre * CFrame.new(sx * (archHalfW + 14.5), 0, mouthZ + 4.0)
		local clGY = math.max(groundY(clCF.Position.X, clCF.Position.Z, floorY, seaY, true, false), floorY - 0.1)
		anchorFooting(m, clCF.Position.X, clCF.Position.Z, clGY + 0.05, seaY, 15.5, Color3.fromRGB(78, 82, 80), Enum.Material.Cobblestone)
		placeThemeCluster(m, if isIce then "Snow" else id, CFrame.new(clCF.Position.X, clGY, clCF.Position.Z) * baseCF.Rotation, th, 1.15, if sx < 0 then 2 else 3, sx)
	end

	-- Monumental overhead spanning archway truss / ribs / ice shards (theme-shaped!)
	local spanW = archHalfW * 2 + 6
	local beamCF = centre * CFrame.new(0, archH + 1.2, mouthZ)
	if isIce or id == "Snow" then
		-- Carved translucent ice-shard cathedral arch!
		for i = -5, 5 do
			local t = i / 5
			local ax = t * archHalfW
			local ay = archH - 1.5 + (1 - t * t) * 7.5
			local shard = mkWedge(m, "IceArchShard", Vector3.new(3.6, 10.5 + (1 - math.abs(t)) * 5.0, 4.2), centre * CFrame.new(ax, ay, mouthZ) * CFrame.Angles(0, 0, -t * 0.48), Color3.fromRGB(118, 224, 255), Enum.Material.Ice, false)
			shard.Transparency = 0.14
		end
	elseif id == "Gulp" or id == "Pelly" or id == "BigRed" then
		-- Sweeping curved timber/driftwood/pipe arch ribs!
		for i = -4, 4 do
			local t = i / 4
			local ax = t * archHalfW
			local ay = archH - 0.5 + (1 - t * t) * 6.5
			mkPart(m, "ArchRib", Vector3.new(6.8, 2.8, 4.2), centre * CFrame.new(ax, ay, mouthZ) * CFrame.Angles(0, 0, -t * 0.42), th.trimCol, th.trimMat, false)
			if i % 2 == 0 then
				mkWedge(m, "ArchCrestAccent", Vector3.new(1.8, 5.2, 2.0), centre * CFrame.new(ax, ay + 3.2, mouthZ) * CFrame.Angles(0, 0, -t * 0.55), th.accent, if id == "BigRed" then Enum.Material.Neon else Enum.Material.Wood, false)
			end
		end
	else
		-- Heavy horizontal steel/brick/concrete gantry beam with angled corner braces!
		mkPart(m, "PortalLintel", Vector3.new(spanW, 3.6, 4.8), beamCF, th.pillarCol, th.pillarMat, false)
		mkPart(m, "PortalLintelTrim", Vector3.new(spanW + 2, 1.2, 5.6), beamCF * CFrame.new(0, 2.1, 0), th.accent, Enum.Material.SmoothPlastic, false)
		for _, sx in { -1, 1 } do
			mkPart(m, "PortalBrace", Vector3.new(11.0, 2.0, 2.4), centre * CFrame.new(sx * (archHalfW - 4.0), archH - 3.6, mouthZ) * CFrame.Angles(0, 0, sx * math.rad(38)), th.trimCol, th.trimMat, false)
		end
	end

	-- Bold readable weathered overhead entrance sign mounted cleanly IN FRONT of lintel trim (zero Z-fighting!)
	local signW = math.min(spanW - 10, 26)
	local signZ = mouthZ - 3.9
	local signBoard = mkPart(m, "PortalSign", Vector3.new(signW, 6.2, 1.3), centre * CFrame.new(0, archH + 3.6, signZ), th.signBg, Enum.Material.WoodPlanks, false)
	addBoardText(signBoard, th.title, th.signFg, th.signBg)
	for _, bx in { -signW * 0.34, signW * 0.34 } do
		mkPart(m, "PortalSignBracket", Vector3.new(0.8, 0.8, 2.8), centre * CFrame.new(bx, archH + 3.6, signZ + 1.4), th.trimCol, th.trimMat, false)
	end

	-- Iconic swaying catenary rope/chain garland with pennants & glowing bulbs across the mouth!
	buildGarland(
		m,
		leftTop + Vector3.new(0, -1.8, 0),
		rightTop + Vector3.new(0, -1.8, 0),
		4.6,
		10,
		th.ropeCol,
		th.ropeMat,
		th.warmLight,
		th.bannerCols,
		true
	)

	-- Subtle ground threshold trim (low flush stepping curb, CanCollide=false so zero snagging!)
	for ti = -2, 2 do
		local curbCol = if ti % 2 == 0 then th.accent else th.trimCol
		mkPart(m, "MouthThresholdBar", Vector3.new(5.6, 0.25, 2.4), centre * CFrame.new(ti * 6.4, 0.08, mouthZ), curbCol, Enum.Material.SmoothPlastic, false)
	end

	m.Parent = parent
end

-- 2. GROUNDED PERIMETER INTERIOR RICHNESS (keeps center combat arena 100% open & readable!)
function LairDecor.DecorateCaveInterior(
	parent: Instance,
	id: string,
	centre: CFrame,
	half: Vector2,
	seaY: number,
	isIce: boolean?
)
	local th = getTheme(if isIce then "Snow" else id)
	local m = Instance.new("Model")
	m.Name = "LairInteriorDecor_" .. id
	local hx, hz = half.X, half.Y
	local floorY = centre.Position.Y

	-- Grounded perimeter storytelling clusters around the curved interior rim (-10° to 190°, strictly inside OrganicPlazaDisc!)
	local clusterAngles = { -8, 22, 54, 88, 122, 154, 186 }
	local prevLanternTop: Vector3? = nil
	for ci, deg in clusterAngles do
		local ang = math.rad(deg)
		local rX = hx * 0.60
		local rZ = hz * 0.60
		local lx = math.cos(ang) * rX
		local lz = math.sin(ang) * rZ
		local rawCF = centre * CFrame.new(lx, 0, lz)
		local gy = interiorFloorY(rawCF.Position.X, rawCF.Position.Z, floorY, seaY)
		local facingCenter = CFrame.lookAt(Vector3.new(rawCF.Position.X, gy, rawCF.Position.Z), Vector3.new(centre.Position.X, gy, centre.Position.Z))
		local sideSign = if lx < 0 then -1 else 1

		-- Grounded perimeter apron pad under cluster (guarantees 0 floating even near uneven cave rims!)
		anchorFooting(m, rawCF.Position.X, rawCF.Position.Z, gy + 0.04, seaY, 15.0, th.trimCol, th.pillarMat)
		-- Mid/Low perimeter vignette cluster
		placeThemeCluster(m, if isIce then "Snow" else id, facingCenter, th, 0.92 + (ci % 2) * 0.14, ci + 1, sideSign)

		-- Warm vs Cool alternating perimeter braziers & tall banner/lantern poles (rich depth + silhouette!)
		if ci % 2 == 1 then
			local lCF = facingCenter * CFrame.new(0, 0, -2.5)
			local postH = 16
			anchorFooting(m, lCF.Position.X, lCF.Position.Z, gy + 0.05, seaY, 2.2, th.trimCol, th.trimMat)
			mkPart(m, "InteriorLightPole", Vector3.new(postH, 1.0, 1.0), lCF * CFrame.new(0, postH * 0.5 - 0.15, 0) * CFrame.Angles(0, 0, math.pi * 0.5), th.trimCol, th.trimMat, false, Enum.PartType.Cylinder)
			local bulbCol = if (ci % 4 == 1) then th.warmLight else th.coolLight
			local bulb = mkPart(m, "InteriorLanternOrb", Vector3.new(2.2, 2.2, 2.2), lCF * CFrame.new(0, postH + 0.6, 0), bulbCol, Enum.Material.Neon, false, Enum.PartType.Ball)
			addLight(bulb, bulbCol, 52, 1.8)
			local thisTop = (lCF * CFrame.new(0, postH, 0)).Position
			if prevLanternTop then
				buildGarland(m, prevLanternTop, thisTop, 3.8, 7, th.ropeCol, th.ropeMat, th.warmLight, th.bannerCols, false)
			end
			prevLanternTop = thisTop
		else
			local brCF = facingCenter * CFrame.new(0, 0, -3.5)
			anchorFooting(m, brCF.Position.X, brCF.Position.Z, gy + 0.05, seaY, 3.4, Color3.fromRGB(68, 70, 68), Enum.Material.Cobblestone)
			buildBrazier(m, brCF, 3.6, th.warmLight, Color3.fromRGB(68, 70, 68), false)
		end
	end

	-- Extra heroic back-throne framing banner poles behind the boss shrine (+Z * 0.68)
	for _, sx in { -1, 1 } do
		local tCF = centre * CFrame.new(sx * 16, 0, hz * 0.68)
		local ty = interiorFloorY(tCF.Position.X, tCF.Position.Z, floorY, seaY)
		anchorFooting(m, tCF.Position.X, tCF.Position.Z, ty + 0.05, seaY, 2.2, th.trimCol, Enum.Material.Cobblestone)
		buildBannerPole(m, CFrame.new(tCF.Position.X, ty, tCF.Position.Z) * centre.Rotation * CFrame.Angles(0, if sx < 0 then 0 else math.pi, 0), 20, th.bannerCols[1], th.bannerCols[3] or th.bannerCols[2])
		anchorFooting(m, tCF.Position.X - sx * 3.5, tCF.Position.Z - 4.0, ty + 0.05, seaY, 3.4, Color3.fromRGB(64, 62, 60), Enum.Material.Cobblestone)
		buildBrazier(m, CFrame.new(tCF.Position.X - sx * 3.5, ty, tCF.Position.Z - 4.0) * centre.Rotation, 4.2, th.warmLight, Color3.fromRGB(64, 62, 60), true)
	end

	m.Parent = parent
end

-- 3. APPROACH BREADCRUMBS, CHANNEL BUOYS & LANDING DOCK FRAME (leading lines from sea to lair!)
function LairDecor.DecorateApproach(
	parent: Instance,
	id: string,
	centre: CFrame,
	half: Vector2,
	seaY: number,
	anchorY: number,
	waypoints: { Vector3 },
	dockZ: number
)
	local th = getTheme(id)
	local m = Instance.new("Model")
	m.Name = "LairApproachDecor_" .. id
	local botY = anchorY - 1

	-- Twin open-water channel warning buoys leading toward the landing dock (anchored deeply to seabed!)
	for step, distOff in { 56, 26 } do
		for _, sx in { -1, 1 } do
			local bx = sx * (18 + step * 5)
			local bz = dockZ - distOff
			local bCF = centre * CFrame.new(bx, 0, bz)
			local wx, wz = bCF.Position.X, bCF.Position.Z
			local col = if sx < 0 then Color3.fromRGB(224, 62, 52) else Color3.fromRGB(52, 182, 102)
			local pilH = math.max(10, seaY - botY)
			mkPart(m, "ApproachBuoyPiling", Vector3.new(pilH, 2.2, 2.2), CFrame.new(wx, botY + pilH * 0.5, wz) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(64, 70, 74), Enum.Material.CorrodedMetal, false, Enum.PartType.Cylinder)
			mkPart(m, "ApproachBuoyFloat", Vector3.new(3.8, 5.4, 5.4), CFrame.new(wx, seaY + 1.2, wz) * CFrame.Angles(0, 0, math.pi * 0.5), col, Enum.Material.Metal, false, Enum.PartType.Cylinder)
			mkPart(m, "ApproachBuoyTower", Vector3.new(1.8, 7.2, 1.8), CFrame.new(wx, seaY + 6.4, wz), col, Enum.Material.Metal, false)
			local lightCol = if step == 1 then th.warmLight else th.coolLight
			mkPart(m, "ApproachBuoyLamp", Vector3.new(1.7, 1.7, 1.7), CFrame.new(wx, seaY + 10.6, wz), lightCol, Enum.Material.Neon, false, Enum.PartType.Ball)
		end
	end

	-- Landing dock welcome archway framing the start of the boardwalk gauntlet!
	local dCF = centre * CFrame.new(0, 0, dockZ - 4.5)
	for _, sx in { -1, 1 } do
		local pCF = dCF * CFrame.new(sx * 9.8, 0, 0)
		local pTopY = pCF.Position.Y + 13
		local pH = math.max(18, pTopY - botY)
		mkPart(m, "DockArchPost", Vector3.new(pH, 1.9, 1.9), CFrame.new(pCF.Position.X, botY + pH * 0.5, pCF.Position.Z) * CFrame.Angles(0, 0, math.pi * 0.5), th.pillarCol, th.pillarMat, true, Enum.PartType.Cylinder)
		local lamp = mkPart(m, "DockArchLamp", Vector3.new(1.9, 1.9, 1.9), pCF * CFrame.new(0, 13.8, 0), th.warmLight, Enum.Material.Neon, false, Enum.PartType.Ball)
		addLight(lamp, th.warmLight, 38, 1.7)
	end
	local pL = (dCF * CFrame.new(-9.8, 12.2, 0)).Position
	local pR = (dCF * CFrame.new(9.8, 12.2, 0)).Position
	buildGarland(m, pL, pR, 2.8, 6, th.ropeCol, th.ropeMat, th.warmLight, th.bannerCols, false)

	-- Grounded theme breadcrumb props along the outer sides of the causeway (never blocking player walkway!)
	for wi, pt in waypoints do
		local sideSign = if wi % 2 == 0 then 1 else -1
		local edgeCF = centre * CFrame.new(pt.X + sideSign * 4.4, pt.Y, pt.Z)
		if id == "Cartzilla" then
			mkWedge(m, "TrafficCone", Vector3.new(1.4, 2.6, 1.4), edgeCF * CFrame.new(0, 1.15, 0), Color3.fromRGB(255, 118, 28), Enum.Material.SmoothPlastic, false)
		elseif id == "PuttPutt" then
			mkPart(m, "MiniFlagPole", Vector3.new(6.8, 0.3, 0.3), edgeCF * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(244, 244, 244), Enum.Material.Metal, false, Enum.PartType.Cylinder)
			mkWedge(m, "MiniFlag", Vector3.new(0.18, 1.6, 2.6), edgeCF * CFrame.new(1.3, 5.8, 0) * CFrame.Angles(0, -math.pi * 0.5, 0), th.accent, Enum.Material.Fabric, false)
		elseif id == "Gulp" then
			buildGlowingReeds(m, edgeCF * CFrame.new(sideSign * 1.4, -0.4, 0), th.coolLight, 3, wi)
		elseif id == "BigRed" then
			mkPart(m, "WalkBeacon", Vector3.new(1.3, 2.4, 1.3), edgeCF * CFrame.new(0, 1.0, 0), Color3.fromRGB(224, 48, 38), Enum.Material.Metal, false)
			mkPart(m, "WalkBeaconTop", Vector3.new(1.1, 1.1, 1.1), edgeCF * CFrame.new(0, 2.5, 0), th.warmLight, Enum.Material.Neon, false, Enum.PartType.Ball)
		elseif id == "Pelly" then
			mkPart(m, "DockBuoyProp", Vector3.new(1.9, 1.9, 1.9), edgeCF * CFrame.new(0, 0.85, 0), Color3.fromRGB(238, 122, 38), Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)
		elseif id == "Keeper" then
			mkPart(m, "SeaGlassPost", Vector3.new(0.9, 2.6, 0.9), edgeCF * CFrame.new(0, 1.1, 0), Color3.fromRGB(78, 82, 86), Enum.Material.Metal, false)
			mkPart(m, "SeaGlassBulb", Vector3.new(1.2, 1.2, 1.2), edgeCF * CFrame.new(0, 2.8, 0), th.coolLight, Enum.Material.Neon, false, Enum.PartType.Ball)
		end
	end

	-- Connect small decorative flanking rope bollards along the dock apron
	local hx = half.X
	for _, sx in { -1, 1 } do
		local moorCF = centre * CFrame.new(sx * (hx * 0.25), 0, dockZ + 12)
		local mBot = botY
		local mH = math.max(12, (seaY + 5.5) - mBot)
		mkPart(m, "MooringPiling", Vector3.new(mH, 2.0, 2.0), CFrame.new(moorCF.Position.X, mBot + mH * 0.5, moorCF.Position.Z) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(78, 62, 46), Enum.Material.Wood, false, Enum.PartType.Cylinder)
		mkPart(m, "MooringLantern", Vector3.new(1.6, 1.6, 1.6), CFrame.new(moorCF.Position.X, seaY + 6.2, moorCF.Position.Z), th.warmLight, Enum.Material.Neon, false, Enum.PartType.Ball)
	end

	m.Parent = parent
end

-- 4. FROSTBITE PROMENADE & FESTIVE-GONE-FERAL UPGRADE (warm cozy vs icy chill!)
function LairDecor.DecorateFrostbitePromenade(
	parent: Instance,
	centre: CFrame,
	seaY: number,
	topY: number,
	anchorY: number
)
	local th = getTheme("Snow")
	local m = Instance.new("Model")
	m.Name = "FrostbitePromenadeDecor"

	-- Overhead string-light garlands spanning the existing CandyCaneArchPosts (-125 .. -25)
	for zi = -125, -25, 25 do
		local pL = (centre * CFrame.new(-22, 14.5, zi)).Position
		local pR = (centre * CFrame.new(22, 14.5, zi)).Position
		buildGarland(m, pL, pR, 3.2, 8, th.ropeCol, th.ropeMat, th.warmLight, th.bannerCols, zi % 50 == 0)

		-- Candy-cane barrier stakes + warm frost braziers flanking outer edges of the promenade
		for _, sx in { -1, 1 } do
			local stakeCF = centre * CFrame.new(sx * 29.5, 0, zi + 12)
			local sGY = interiorFloorY(stakeCF.Position.X, stakeCF.Position.Z, topY, seaY)
			buildCandyStake(m, CFrame.new(stakeCF.Position.X, sGY, stakeCF.Position.Z) * centre.Rotation, 6.2)
			if zi == -100 or zi == -50 then
				local brCF = centre * CFrame.new(sx * 16.5, 0, zi + 10)
				local brGY = interiorFloorY(brCF.Position.X, brCF.Position.Z, topY, seaY)
				buildBrazier(m, CFrame.new(brCF.Position.X, brGY, brCF.Position.Z) * centre.Rotation, 3.8, th.warmLight, Color3.fromRGB(82, 92, 102), true)
			end
		end
	end

	-- Twin open-water candy-striped channel beacon buoys at the harbor entry (-178 Z)
	local botY = anchorY - 1
	for _, sx in { -1, 1 } do
		local bCF = centre * CFrame.new(sx * 32, 0, -178)
		local pilH = math.max(12, seaY - botY)
		mkPart(m, "FrostBuoyPiling", Vector3.new(pilH, 2.4, 2.4), CFrame.new(bCF.Position.X, botY + pilH * 0.5, bCF.Position.Z) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(72, 88, 104), Enum.Material.Metal, false, Enum.PartType.Cylinder)
		mkPart(m, "FrostBuoyFloat", Vector3.new(4.0, 5.8, 5.8), CFrame.new(bCF.Position.X, seaY + 1.4, bCF.Position.Z) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(224, 48, 56), Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		local lamp = mkPart(m, "FrostBuoyLamp", Vector3.new(2.2, 2.2, 2.2), CFrame.new(bCF.Position.X, seaY + 5.2, bCF.Position.Z), th.warmLight, Enum.Material.Neon, false, Enum.PartType.Ball)
		addLight(lamp, th.warmLight, 44, 1.8)
	end

	m.Parent = parent
end

return LairDecor
