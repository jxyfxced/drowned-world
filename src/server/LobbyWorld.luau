--!strict
-- The Dock v2, "Sunny Bay Marina" (A-AI 2026-12-09; design.md §4c). Built by code at Config.LOBBY.Origin so it lives
-- in git (no map template needed). -Z = the sea. LobbyService puts its two big Play domes on the quay.
--
--   z < 0      the harbour: a ferry moored behind each dome
--   z 0..46    the quay (boardwalk): the two domes (Config.LOBBY.PadX, PadZ), lamp posts and bunting
--   z 50       the marina arch
--   z 46..170  the sand plaza: spawn (Config.LOBBY.SpawnZ) with glowing arrows to the domes;
--              ahead of the spawn, outside the boardwalks and facing it (Config.LOBBY.Front): a leaderboard each
--              side (tag LobbyBoard, Stat = BestDay left / Wins right), the Classes ring (walk in, tag LobbyJobs)
--              and the news wall (the story so far).
-- Clients fill the boards that differ per player (LobbyHud). Props: Studio AI meshes (Config.LOBBY_MESHES).
-- Display only, nothing here decides anything.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local TreeLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TreeLook"))

local C = Config.LOBBY
local V = Vector3.new
local RGB = Color3.fromRGB

local LobbyWorld = {}

export type Built = { spawns: { BasePart }, deckY: number }

local SAND = RGB(240, 214, 160)
local PLANK = RGB(188, 134, 86)
local WEATHERED = RGB(142, 102, 68)
local ROPE = RGB(214, 188, 138)
local WHITE = RGB(250, 250, 245)
local NAVY = RGB(22, 52, 82)
local GOLD = RGB(255, 210, 90)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function deco(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- A SurfaceGui on the Front face of `board`, `ppS` pixels per stud.
local function surface(board: BasePart, ppS: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "SignFront"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppS or 30
	g.LightInfluence = 0
	g.Parent = board
	return g
end

local function label(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3?, font: Enum.Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.Text = text
	t.TextScaled = true
	t.TextWrapped = true
	t.Font = font or Enum.Font.FredokaOne
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.6
	t.Parent = parent
	return t
end

-- Rich coastal timber & riveted metal stand (zero plain white/smooth surfaces).
-- `facing` = direction the sign faces. `backingMat` defaults to WoodPlanks; `accentColor` tints the coastal roof.
local function stand(parent: Instance, name: string, at: Vector3, facing: Vector3, w: number, h: number, color: Color3, backingMat: Enum.Material?, roofColor: Color3?): Part
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	local look = CFrame.lookAt(at, at + facing)
	local DARK_TIMBER = RGB(72, 46, 28)
	local IRON = RGB(56, 62, 70)
	local BOLT = RGB(148, 154, 162)

	-- Weathered timber posts with rope lashings and iron base shoes
	for _, x in { -w / 2 - 0.75, w / 2 + 0.75 } do
		part(m, "Post", V(1.4, h + 4.4, 1.4), look * CFrame.new(x, (h + 4.4) / 2, 0.55), RGB(104, 70, 44), Enum.Material.Wood)
		part(m, "PostShoe", V(1.65, 0.7, 1.65), look * CFrame.new(x, 0.35, 0.55), IRON, Enum.Material.DiamondPlate)
		for _, ry in { 2.4, h + 2.8 } do
			deco(part(m, "RopeWrap", V(1.58, 0.45, 1.58), look * CFrame.new(x, ry, 0.55), ROPE, Enum.Material.Fabric))
		end
	end

	-- Textured plank/metal sign backing + dark wood framing beams + corner iron bolts
	local board = part(m, "Board", V(w, h, 0.8), look * CFrame.new(0, 3 + h / 2, 0), color, backingMat or Enum.Material.WoodPlanks)
	part(m, "BackPlanks", V(w + 0.6, h + 0.6, 0.45), look * CFrame.new(0, 3 + h / 2, 0.52), DARK_TIMBER, Enum.Material.WoodPlanks)
	-- Four dark timber border beams framing the sign face
	part(m, "BeamTop", V(w + 1.5, 0.75, 1.1), look * CFrame.new(0, 3 + h + 0.32, 0.08), DARK_TIMBER, Enum.Material.Wood)
	part(m, "BeamBot", V(w + 1.5, 0.75, 1.1), look * CFrame.new(0, 3 - 0.32, 0.08), DARK_TIMBER, Enum.Material.Wood)
	for _, sx in { -w / 2 - 0.38, w / 2 + 0.38 } do
		part(m, "BeamSide", V(0.75, h + 0.6, 1.1), look * CFrame.new(sx, 3 + h / 2, 0.08), DARK_TIMBER, Enum.Material.Wood)
	end
	-- Riveted corner iron plates & bolts
	for _, cx in { -w / 2 - 0.3, w / 2 + 0.3 } do
		for _, cy in { 3 - 0.25, 3 + h + 0.25 } do
			deco(part(m, "CornerBracket", V(1.1, 1.1, 1.18), look * CFrame.new(cx, cy, 0.08), IRON, Enum.Material.Metal))
			deco(part(m, "Bolt", V(0.32, 0.32, 1.26), look * CFrame.new(cx, cy, 0.08), BOLT, Enum.Material.Metal, Enum.PartType.Ball))
		end
	end

	-- Pitched weathered-plank roof + timber ridge beam
	part(m, "Roof", V(w + 3.4, 0.75, 4.4), look * CFrame.new(0, 4.1 + h, 0.2) * CFrame.Angles(math.rad(-14), 0, 0), roofColor or RGB(68, 124, 102), Enum.Material.WoodPlanks)
	part(m, "RoofTrim", V(w + 3.6, 0.45, 0.55), look * CFrame.new(0, 3.65 + h, -1.9), DARK_TIMBER, Enum.Material.Wood)

	-- Warm overhead sign lighting mounted under the front roof eave
	for _, lx in { -w * 0.28, w * 0.28 } do
		deco(part(m, "LightHood", V(1.1, 0.45, 1.1), look * CFrame.new(lx, 3.35 + h, -1.35), IRON, Enum.Material.Metal))
		local bulb = deco(part(m, "SignLight", V(0.65, 0.65, 0.65), look * CFrame.new(lx, 3.05 + h, -1.35), RGB(255, 224, 148), Enum.Material.Neon, Enum.PartType.Ball))
		local pl = Instance.new("PointLight")
		pl.Color = RGB(255, 214, 140)
		pl.Range = 18
		pl.Brightness = 1.25
		pl.Shadows = false
		pl.Parent = bulb
	end

	m.PrimaryPart = board
	return board
end

-- Studio AI mesh props (Config.LOBBY_MESHES[name] = { mesh, texture, size }); loaded in the background.
local meshCache: { [string]: MeshPart | false } = {}
local function prop(parent: Instance, name: string, cf: CFrame, scale: number?)
	local def = Config.LOBBY_MESHES[name]
	if not def then
		return
	end
	task.spawn(function()
		if name == "Palm" and (Config :: any).TREE_USE.Lobby then
			-- the Blender palm with real fronds (TreeLook); the old toy palm mesh below if it can't load
			if TreeLook.Place("Palm", cf, (def[3] :: Vector3).Y * (scale or 1) * 1.15, parent) then
				return
			end
		end
		for _ = 1, 4 do -- a failed load is tried again 30 s later (a new asset can still be processing)
			if meshCache[name] == nil then
				local ok, m = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. def[1]), { CollisionFidelity = Enum.CollisionFidelity.Box })
				end)
				if ok and m then
					m.TextureContent = Content.fromUri("rbxassetid://" .. def[2])
					m.Anchored = true
					meshCache[name] = m
				else
					warn(`[LobbyWorld] {name} mesh didn't load`)
					meshCache[name] = false
					LookRetry.Later("Lobby" .. name, function() -- try again later (a new asset can still be processing)
						if meshCache[name] == false then
							meshCache[name] = nil
						end
					end)
				end
			end
			if meshCache[name] then
				break
			end
			task.wait(31)
		end
		local base = meshCache[name]
		if not base then
			return
		end
		local m = base:Clone()
		m.Name = name
		m.Size = (def[3] :: Vector3) * (scale or 1)
		m.CFrame = cf * CFrame.new(0, m.Size.Y / 2, 0)
		m.Parent = parent
	end)
end

local function lamp(parent: Instance, at: Vector3): BasePart
	part(parent, "LampPost", V(0.8, 12, 0.8), CFrame.new(at + V(0, 6, 0)), RGB(40, 60, 80), Enum.Material.Metal)
	local bulb = deco(part(parent, "Lamp", V(1.8, 1.8, 1.8), CFrame.new(at + V(0, 12.6, 0)), RGB(255, 235, 170), Enum.Material.Neon, Enum.PartType.Ball))
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1.2
	light.Color = RGB(255, 220, 150)
	light.Shadows = false
	light.Parent = bulb
	CollectionService:AddTag(bulb, "LobbyLamp") -- LobbySky.client: light on only after dark
	return bulb
end

-- A tiki torch (brother A 2026-12-11: "add light to lobby like torches"): a bamboo pole with two bands, a wrapped
-- head and a real flame (Fire) with a warm light. LobbySky.client makes each flame and light flicker and glow brighter
-- after dark (tag LobbyTorch on the flame). No shadows: cheap on phones.
local function torch(parent: Instance, at: Vector3): BasePart
	part(parent, "TorchPole", V(0.6, 7.4, 0.6), CFrame.new(at + V(0, 3.7, 0)), RGB(176, 128, 74), Enum.Material.Wood)
	for _, y in { 2.2, 5 } do
		deco(part(parent, "TorchBand", V(0.75, 0.3, 0.75), CFrame.new(at + V(0, y, 0)), RGB(95, 62, 36), Enum.Material.Fabric))
	end
	deco(part(parent, "TorchHead", V(1.3, 1.5, 1.3), CFrame.new(at + V(0, 8, 0)), RGB(125, 84, 46), Enum.Material.WoodPlanks))
	local flame = deco(part(parent, "TorchFlame", V(1.3, 1.3, 1.3), CFrame.new(at + V(0, 9.2, 0)), RGB(255, 165, 55), Enum.Material.Neon, Enum.PartType.Ball))
	flame.Transparency = 0.2
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 8
	fire.Color = RGB(255, 140, 40)
	fire.SecondaryColor = RGB(255, 225, 100)
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Name = "TorchLight"
	light.Range = 22
	light.Brightness = 1.4
	light.Color = RGB(255, 160, 70)
	light.Shadows = false
	light.Parent = flame
	-- Fake light that costs almost nothing (brother A 2026-12-11: "give torches a better light it gives off but doesn't
	-- cause lag"): a soft halo round the flame, a few see-through rings stacked from faint to bright (unlit UI, no extra
	-- real lights). LobbySky.client shows it and the real light only after dark. (A ground glow on an invisible part was
	-- tried and dropped: an invisible part over the sand let the sea under the Dock show through in daylight.)
	local function rings(gui: Instance, color: Color3, steps: { { number } })
		for _, st in steps do -- { size 0..1, transparency }
			local r = Instance.new("Frame")
			r.AnchorPoint = Vector2.new(0.5, 0.5)
			r.Position = UDim2.fromScale(0.5, 0.5)
			r.Size = UDim2.fromScale(st[1], st[1])
			r.BackgroundColor3 = color
			r.BackgroundTransparency = st[2]
			r.BorderSizePixel = 0
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = r
			r.Parent = gui
		end
	end
	local halo = Instance.new("BillboardGui")
	halo.Name = "Glow"
	halo.Size = UDim2.new(7, 0, 7, 0) -- studs
	halo.LightInfluence = 0
	halo.MaxDistance = 260
	halo.Enabled = false
	halo.Parent = flame
	rings(halo, RGB(255, 165, 60), { { 1, 0.93 }, { 0.72, 0.88 }, { 0.46, 0.8 }, { 0.24, 0.7 } })
	CollectionService:AddTag(flame, "LobbyTorch")
	return flame
end

-- Little flags on a rope between two points (bunting).
local FLAGS = { RGB(255, 90, 90), RGB(255, 200, 60), RGB(80, 200, 255), RGB(120, 220, 120), RGB(190, 120, 255) }
local function bunting(parent: Instance, a: Vector3, b: Vector3)
	local d = b - a
	local n = math.floor(d.Magnitude / 3)
	deco(part(parent, "Rope", V(0.15, 0.15, d.Magnitude), CFrame.lookAt(a, b) * CFrame.new(0, 0, -d.Magnitude / 2), RGB(240, 240, 240)))
	for i = 1, n - 1 do
		local t = i / n
		local sag = math.sin(t * math.pi) * 1.5
		local at = a:Lerp(b, t) - V(0, sag + 0.9, 0)
		local f = deco(part(parent, "Flag", V(1.4, 1.4, 0.1), CFrame.lookAt(at, at + d:Cross(V(0, 1, 0))) * CFrame.Angles(0, 0, math.rad(45)), FLAGS[i % #FLAGS + 1]))
		f.Material = Enum.Material.Neon -- lit the same from both sides (plain flags look black against the sun)
		f.Transparency = 0.1
	end
end

local function umbrella(parent: Instance, at: Vector3, color: Color3)
	part(parent, "UmbrellaPole", V(0.4, 8, 0.4), CFrame.new(at + V(0, 4, 0)), WHITE)
	local top = deco(part(parent, "Umbrella", V(1.6, 9, 9), CFrame.new(at + V(0, 8.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.Fabric, Enum.PartType.Cylinder))
	top.Size = V(1.2, 9, 9)
	part(parent, "Towel", V(4, 0.15, 7), CFrame.new(at + V(3, 0.08, 1)) * CFrame.Angles(0, math.rad(15), 0), color, Enum.Material.Fabric).CanCollide = false
end

local function bench(parent: Instance, cf: CFrame)
	part(parent, "BenchSeat", V(6, 0.5, 1.8), cf * CFrame.new(0, 1.6, 0), PLANK, Enum.Material.Wood)
	part(parent, "BenchBack", V(6, 1.6, 0.4), cf * CFrame.new(0, 2.6, 0.8), PLANK, Enum.Material.Wood)
	for _, x in { -2.5, 2.5 } do
		part(parent, "BenchLeg", V(0.4, 1.4, 1.6), cf * CFrame.new(x, 0.7, 0), RGB(60, 60, 70), Enum.Material.Metal)
	end
end

-- The story so far: 4 dated clippings (story.md: the opening; "based on a true story" walls in the hits).
local NEWS = {
	{ Icon = "📰", Head = "SUNNY BAY TIMES · MARCH 14", Text = "Deepwell drills the deepest hole ever!" },
	{ Icon = "🚨", Head = "EMERGENCY ALERT · 2:15 PM", Text = "The sea came up. Get to a roof!" },
	{ Icon = "📻", Head = "CHANNEL 6 · FLOOD DAY 90", Text = "Driftwood that moves? Stay in the light!" },
	{ Icon = "📡", Head = "LAST CITY RADIO · TODAY", Text = "Mom is safe here. Last boats: day 100!" },
}

function LobbyWorld.Build(root: Instance, origin: Vector3): Built
	local world = Instance.new("Model")
	world.Name = "Marina"
	world.Parent = root
	local O = origin
	local top = O.Y + 1 -- deck height
	local function at(x: number, z: number, y: number?): Vector3
		return V(O.X + x, top + (y or 0), O.Z + z)
	end

	-- Ground: the quay boardwalk by the sea, the sand plaza behind it, a low sea wall at the water.
	part(world, "Quay", V(250, 3, 48), CFrame.new(at(0, 23, -1.5)), PLANK, Enum.Material.WoodPlanks)
	part(world, "Plaza", V(250, 3, 126), CFrame.new(at(0, 109, -1.5)), SAND, Enum.Material.Sand)
	part(world, "Kerb", V(250, 0.4, 2), CFrame.new(at(0, 47, 0.2)), WHITE, Enum.Material.Concrete)
	part(world, "SeaWall", V(250, 6, 2), CFrame.new(at(0, -1, -3.5)), RGB(200, 200, 205), Enum.Material.Concrete)
	for _, side in { -1, 1 } do
		part(world, "SideWall", V(2, 6, 172), CFrame.new(at(side * 126, 86, -3.5)), RGB(200, 200, 205), Enum.Material.Concrete)
	end
	-- Warm coastal dock lantern on a weathered timber post (illuminates boardwalks & marina promenade).
	local function dockLantern(atPos: Vector3)
		part(world, "LanternPost", V(0.75, 8.6, 0.75), CFrame.new(atPos + V(0, 4.3, 0)), WEATHERED, Enum.Material.Wood)
		deco(part(world, "LanternCap", V(1.6, 0.35, 1.6), CFrame.new(atPos + V(0, 9.5, 0)), RGB(46, 56, 68), Enum.Material.Metal))
		local glass = deco(part(world, "LanternGlow", V(1.1, 1.3, 1.1), CFrame.new(atPos + V(0, 8.75, 0)), RGB(255, 224, 150), Enum.Material.Neon))
		glass.Transparency = 0.1
		local pl = Instance.new("PointLight")
		pl.Color = RGB(255, 210, 135)
		pl.Range = 20
		pl.Brightness = 1.1
		pl.Shadows = false
		pl.Parent = glass
		CollectionService:AddTag(glass, "LobbyLamp")
	end

	-- Closed in (brother A 2026-12-09: "make lobby closed space too, can't go off land"): weathered coastal timber
	-- posts with double nautical rope railings along the water and plaza perimeter, plus tall invisible safety walls.
	local EDGE_X, FRONT_Z, BACK_Z = 124.5, -0.5, 171.5
	local function rail(name: string, from: Vector3, to: Vector3)
		local mid, len = (from + to) / 2, (to - from).Magnitude
		local look = CFrame.lookAt(mid, to)
		local seg = 10
		local count = math.max(1, math.floor(len / seg))
		for i = 0, count do
			local z = -len / 2 + (i / count) * len
			part(world, name .. "Post", V(0.85, 4.1, 0.85), look * CFrame.new(0, 2.05, z), WEATHERED, Enum.Material.Wood)
			deco(part(world, name .. "Cap", V(1.05, 0.25, 1.05), look * CFrame.new(0, 4.15, z), RGB(115, 82, 54), Enum.Material.Wood))
		end
		for _, h in { 3.35, 2.05 } do
			local ropeBar = deco(part(world, name .. "Rope", V(0.24, 0.24, len), look * CFrame.new(0, h, 0), ROPE, Enum.Material.Fabric))
			ropeBar.CanCollide = false
		end
		local block = part(world, name .. "Block", V(1, 60, len), look * CFrame.new(0, 30, 0), WHITE, Enum.Material.SmoothPlastic)
		block.Transparency = 1
		block.CastShadow = false
	end
	rail("SeaRail", at(-EDGE_X, FRONT_Z), at(EDGE_X, FRONT_Z))
	rail("LeftFence", at(-EDGE_X, FRONT_Z), at(-EDGE_X, BACK_Z))
	rail("RightFence", at(EDGE_X, FRONT_Z), at(EDGE_X, BACK_Z))
	rail("BackFence", at(-EDGE_X, BACK_Z), at(EDGE_X, BACK_Z))
	for _, p in { { -34, 48 }, { 34, 48 }, { -22, 114 }, { 22, 114 } } do
		dockLantern(at(p[1], p[2]))
	end

	-- pilings under the quay edge
	for x = -120, 120, 12 do
		part(world, "Piling", V(10, 1.6, 1.6), CFrame.new(at(x, -1.2, -6)) * CFrame.Angles(0, 0, math.rad(90)), RGB(110, 80, 55), Enum.Material.Wood, Enum.PartType.Cylinder)
	end

	-- Cohesive weathered-timber Harbor Gateway ("100 DAYS IN SUNNY BAY") bridging the plaza boardwalk and quay.
	local DARK_TIMBER = RGB(74, 48, 28)
	local IRON_METAL = RGB(54, 60, 68)
	local GATE_Z = 56
	do
		local gateM = Instance.new("Model")
		gateM.Name = "HarborGateway"
		gateM.Parent = world
		-- Twin heavy weathered timber pilings + knee braces + rope lashings + iron shoes
		for _, gx in { -15, 15 } do
			part(gateM, "GatePiling", V(2.4, 17, 2.4), CFrame.new(at(gx, GATE_Z, 8.5)), RGB(108, 72, 44), Enum.Material.Wood)
			part(gateM, "GateBase", V(3.0, 1.2, 3.0), CFrame.new(at(gx, GATE_Z, 0.6)), IRON_METAL, Enum.Material.DiamondPlate)
			part(gateM, "GateCap", V(3.0, 0.7, 3.0), CFrame.new(at(gx, GATE_Z, 17.2)), DARK_TIMBER, Enum.Material.Wood)
			for _, ry in { 4.2, 12.6 } do
				deco(part(gateM, "GateRope", V(2.65, 0.6, 2.65), CFrame.new(at(gx, GATE_Z, ry)), ROPE, Enum.Material.Fabric))
			end
			-- Diagonal timber knee brace supporting the crossbeam
			local dir = if gx < 0 then 1 else -1
			part(gateM, "KneeBrace", V(1.1, 5.2, 1.1), CFrame.new(at(gx + dir * 2.1, GATE_Z, 13.8)) * CFrame.Angles(0, 0, math.rad(dir * -42)), DARK_TIMBER, Enum.Material.Wood)
			-- Hanging warm harbor lantern suspended from iron arm
			deco(part(gateM, "LanternArm", V(2.2, 0.35, 0.35), CFrame.new(at(gx + dir * 2.0, GATE_Z, 13.2)), IRON_METAL, Enum.Material.Metal))
			deco(part(gateM, "LanternChain", V(0.22, 1.5, 0.22), CFrame.new(at(gx + dir * 2.9, GATE_Z, 12.3)), IRON_METAL, Enum.Material.Metal))
			deco(part(gateM, "LanternHood", V(1.4, 0.45, 1.4), CFrame.new(at(gx + dir * 2.9, GATE_Z, 11.4)), IRON_METAL, Enum.Material.Metal))
			local lGlow = deco(part(gateM, "GateLantern", V(1.15, 1.4, 1.15), CFrame.new(at(gx + dir * 2.9, GATE_Z, 10.6)), RGB(255, 222, 142), Enum.Material.Neon))
			local lLight = Instance.new("PointLight")
			lLight.Color = RGB(255, 210, 130)
			lLight.Range = 26
			lLight.Brightness = 1.65
			lLight.Shadows = false
			lLight.Parent = lGlow
			CollectionService:AddTag(lGlow, "LobbyLamp")
		end
		-- Heavy horizontal timber crossbeams + weathered wood plank sign board + riveted iron corner plates
		part(gateM, "TopCrossbeam", V(35, 1.4, 2.8), CFrame.new(at(0, GATE_Z, 20.6)), DARK_TIMBER, Enum.Material.Wood)
		part(gateM, "BotCrossbeam", V(34, 1.1, 2.2), CFrame.new(at(0, GATE_Z, 14.8)), DARK_TIMBER, Enum.Material.Wood)
		local arch = part(gateM, "ArchSign", V(30.5, 4.8, 1.1), CFrame.lookAt(at(0, GATE_Z, 17.7), at(0, GATE_Z + 10, 17.7)), RGB(88, 56, 34), Enum.Material.WoodPlanks)
		for _, cx in { -14.8, 14.8 } do
			for _, cy in { 15.3, 20.1 } do
				deco(part(gateM, "IronPlate", V(1.4, 1.2, 1.5), CFrame.new(at(cx, GATE_Z, cy)), IRON_METAL, Enum.Material.DiamondPlate))
			end
		end
		-- Front & back warm sign lights + rich outlined timber text
		local frontGui = surface(arch, 24)
		local frontLbl = label(frontGui, "Text", "⚓ 100 DAYS IN SUNNY BAY", UDim2.fromScale(0.03, 0.1), UDim2.fromScale(0.94, 0.8), GOLD, Enum.Font.FredokaOne)
		frontLbl.TextStrokeColor3 = RGB(32, 18, 8)
		frontLbl.TextStrokeTransparency = 0
		local backGui = surface(arch, 24)
		backGui.Face = Enum.NormalId.Back
		local backLbl = label(backGui, "Text", "⚓ SUNNY BAY HARBOR", UDim2.fromScale(0.03, 0.1), UDim2.fromScale(0.94, 0.8), GOLD, Enum.Font.FredokaOne)
		backLbl.TextStrokeColor3 = RGB(32, 18, 8)
		backLbl.TextStrokeTransparency = 0
	end

	-- Helper to lay a clean non-overlapping weathered wood boardwalk plank strip with dark timber edge curbs.
	-- Uses a crisp raised deckY so parallel/adjacent paths NEVER z-fight with the sand or each other.
	local function boardwalkStrip(name: string, from: Vector3, to: Vector3, width: number, topY: number?)
		local d = to - from
		local len = d.Magnitude
		if len < 1 then
			return
		end
		local y = topY or 0.14
		local thick = 0.24
		local mid = (from + to) * 0.5
		local cf = CFrame.lookAt(mid, to)
		local deck = deco(part(world, name, V(width, thick, len), cf * CFrame.new(0, y - thick * 0.5, 0), PLANK, Enum.Material.WoodPlanks))
		deck.CanCollide = false
		for _, sx in { -width / 2 - 0.35, width / 2 + 0.35 } do
			deco(part(world, name .. "Curb", V(0.7, thick + 0.08, len), cf * CFrame.new(sx, y - thick * 0.5 + 0.04, 0), DARK_TIMBER, Enum.Material.Wood))
		end
	end
	local spawnAt = at(0, C.SpawnZ)
	local function facingSpawn(p: Vector3): Vector3
		local d = spawnAt - p
		return V(d.X, 0, d.Z).Unit
	end
	-- Shared straight terrace centers so paired signs sit STRICTLY side-by-side on one plane (zero overlap / front-back stagger!)
	local leftCenter = at(-88, 74)
	local leftFace = facingSpawn(leftCenter)
	local leftRight = leftFace:Cross(V(0, 1, 0)).Unit
	local rightCenter = at(88, 74)
	local rightFace = facingSpawn(rightCenter)
	local rightRight = rightFace:Cross(V(0, 1, 0)).Unit

	-- Central Harbor Promenade starts cleanly NORTH of SpawnRim (radius 16.5) straight to Harbor Gateway — ZERO crossing over spawn deck!
	boardwalkStrip("CenterPromenade", at(0, C.SpawnZ - 17), at(0, 46), 12, 0.16)

	-- Clean coplanar timber decks strictly underneath each side-by-side terrace (topY = 0.12, flush & non-overlapping)
	local leftDeck = deco(part(world, "LeftBoardDeck", V(52, 0.24, 18), CFrame.lookAt(leftCenter, leftCenter + leftFace) * CFrame.new(0, 0.0, 0), PLANK, Enum.Material.WoodPlanks))
	leftDeck.CastShadow = false
	local rightDeck = deco(part(world, "RightBoardDeck", V(52, 0.24, 18), CFrame.lookAt(rightCenter, rightCenter + rightFace) * CFrame.new(0, 0.0, 0), PLANK, Enum.Material.WoodPlanks))
	rightDeck.CastShadow = false
	local storyShopCenter = at(62, 118)
	local storyShopFace = facingSpawn(storyShopCenter)
	local storyShopDeck = deco(part(world, "StoryShopDeck", V(62, 0.24, 20), CFrame.lookAt(storyShopCenter, storyShopCenter + storyShopFace) * CFrame.new(0, 0.0, 0), PLANK, Enum.Material.WoodPlanks))
	storyShopDeck.CastShadow = false
	-- Side walkway connecting spawn's far east rim straight onto the Story/Shop terrace (never crossing the dome boardwalks)
	boardwalkStrip("StoryShopWalk", at(18, C.SpawnZ + 2), at(42, 114), 8, 0.10)

	-- Lamp posts along the quay with bunting between them; lights come on at night (PointLight always on: soft).
	local lamps: { Vector3 } = {}
	for _, x in { -118, -86, -18, 18, 86, 118 } do
		lamp(world, at(x, 2))
		table.insert(lamps, at(x, 2, 12.6))
	end
	for i = 1, #lamps - 1 do
		if math.abs(lamps[i].X - lamps[i + 1].X) < 40 then
			bunting(world, lamps[i] + V(0, 0.5, 0), lamps[i + 1] + V(0, 0.5, 0))
		end
	end
	-- bunting over the gateway too
	bunting(world, at(-15, GATE_Z, 16.5), at(-60, 72, 9))
	bunting(world, at(15, GATE_Z, 16.5), at(60, 72, 9))
	for _, x in { -60, 60 } do
		part(world, "FlagPole", V(0.7, 18, 0.7), CFrame.new(at(x, 72, 9)), DARK_TIMBER, Enum.Material.Wood)
	end

	-- Tiki torches (brother A 2026-12-11: "add light to lobby like torches", then "only do 10 in important places"):
	-- both sides of the arch, the spawn deck, the Classes pavilion entrance, and a pair at each dome's door. 10 torches + 6 quay lamps.
	for _, p in { { -19, 53 }, { 19, 53 }, { -21, 102 }, { 21, 102 }, { -36, 134 }, { 36, 134 } } do
		torch(world, at(p[1], p[2]))
	end
	for _, x in C.PadX do -- the paths run from the spawn deck (x / 4, SpawnZ - 10) to the dome door (x, PadZ + PadRadius + 4)
		local from = Vector3.new(x * 0.25, 0, C.SpawnZ - 10)
		local to = Vector3.new(x, 0, C.PadZ + C.PadRadius + 4)
		local dir = (to - from).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X) * 5.5
		for _, k in { 0.75 } do -- by the dome door
			local mid = from + (to - from) * k
			for _, s in { -1, 1 } do
				local q = mid + side * s
				torch(world, at(q.X, q.Z))
			end
		end
	end

	-- Ferries moored behind the domes (they take you out to sea).
	for _, x in C.PadX do
		prop(world, "Ferry", CFrame.new(at(x, -24, -6)) * CFrame.Angles(0, math.rad(90), 0), 1.9)
	end

	-- Spawn: a row of spawn spots facing the domes, glowing arrows to each dome door.
	local spawns: { BasePart } = {}
	for i = -3, 3 do
		local s = deco(part(world, "LobbySpawn", V(4, 0.2, 4), CFrame.new(at(i * 6, C.SpawnZ, 0.1)), RGB(255, 230, 150), Enum.Material.SmoothPlastic))
		s.Transparency = 1
		table.insert(spawns, s)
	end
	-- The spawn deck (A-AI 2026-12-10, brother A: "improve clean artwork of entire game / lobby like the trending
	-- hits"): a round wooden deck with a bright rim and a compass star (was a flat cream disc on the sand), and a
	-- boardwalk from it to each dome under the arrows, so the way to play is a path you can see.
	-- Spawn deck sits cleanly above all surrounding walkways (ZERO Z-fighting!)
	local flat = CFrame.Angles(0, 0, math.rad(90))
	local rim = deco(part(world, "SpawnRim", V(0.24, 33, 33), CFrame.new(at(0, C.SpawnZ, 0.14)) * flat, RGB(60, 190, 215), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
	rim.CastShadow = false
	local mat = deco(part(world, "SpawnMat", V(0.30, 30, 30), CFrame.new(at(0, C.SpawnZ, 0.22)) * flat, RGB(214, 160, 104), Enum.Material.WoodPlanks, Enum.PartType.Cylinder))
	mat.CastShadow = false
	local sun = deco(part(world, "SpawnSun", V(0.34, 9, 9), CFrame.new(at(0, C.SpawnZ, 0.26)) * flat, RGB(255, 205, 70), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
	sun.CastShadow = false
	for k = 0, 3 do -- the compass star's four points (N points out to sea, where you sail)
		local point = deco(part(world, "SpawnStar", V(2.6, 0.32, 11), CFrame.new(at(0, C.SpawnZ, 0.28)) * CFrame.Angles(0, math.rad(45 + k * 90), 0) * CFrame.new(0, 0, -6), if k % 2 == 0 then WHITE else RGB(255, 120, 90), Enum.Material.SmoothPlastic))
		point.CastShadow = false
	end
	for k, x in C.PadX do
		local rawFrom = at(0, C.SpawnZ, 0.14)
		local to = at(x, C.PadZ + C.PadRadius + 4, 0.14)
		local dir = (to - rawFrom).Unit
		-- Start cleanly OUTSIDE SpawnRim (radius 16.5) so paths NEVER slice through the spawn deck!
		local from = rawFrom + dir * 16.8
		local d = to - from
		local len = math.max(2, d.Magnitude)
		local walkCF = CFrame.lookAt((from + to) * 0.5, to)
		local walk = deco(part(world, "Boardwalk", V(7, 0.24, len), walkCF, PLANK, Enum.Material.WoodPlanks))
		walk.CastShadow = false
		for _, side in { -1, 1 } do -- painted edges, the dome's own colour
			local edge = deco(part(world, "BoardwalkEdge", V(0.6, 0.28, len), walkCF * CFrame.new(side * 3.5, 0.02, 0), if k == 1 then RGB(255, 190, 70) else RGB(80, 200, 255), Enum.Material.SmoothPlastic))
			edge.CastShadow = false
		end
		local n = math.max(1, math.floor(len / 6))
		local col = if k == 1 then RGB(255, 190, 70) else RGB(80, 200, 255)
		for i = 0, n do
			local p = from:Lerp(to, i / n) + V(0, 0.16, 0)
			local arrow = deco(part(world, "Arrow", V(3, 0.10, 1), CFrame.lookAt(p, p + d) * CFrame.Angles(0, math.rad(45), 0), col, Enum.Material.Neon))
			arrow.Transparency = 0.15
		end
	end

	-- Lobby clean-up (brother A 2026-12-11: "give lobby clean up based on how popular games lobby is"): the hits keep
	-- the lobby small with few things to read (docs/research/study-lobbies-classes.md). Two leaderboards, one each side
	-- of the spawn facing it; the Your Stats, Daily Quests and Badges boards are gone (the Quests and Badges buttons
	-- show the same, with a red dot).
	-- Everything a new player needs is in front of the spawn view, no turning round (brother A 2026-12-12): the boards,
	-- the Jobs booth and the news wall stand ahead of the spawn, outside the two boardwalks, turned to face it.
	-- Stat & Quest signs placed STRICTLY side-by-side on one shared straight plane per terrace (zero behind/in front overlap!):
	--   Left Terrace  (leftCenter,  leftFace):  DAILY QUESTS | TOP DAYS   (4-stud gap, identical plane & facing!)
	--   Right Terrace (rightCenter, rightFace): TOP WINS     | YOUR STATS (4-stud gap, identical plane & facing!)
	local F = C.Front
	local boards = {
		{ Stat = "BestDay", Title = "🏆 TOP DAYS", pos = leftCenter + leftRight * 12.5, face = leftFace },
		{ Stat = "Wins",    Title = "👑 TOP WINS", pos = rightCenter - rightRight * 12.0, face = rightFace },
	}
	for _, b in boards do
		local where = b.pos
		local face = b.face
		local board = stand(world, "Leaderboard", where, face, 20, 15, RGB(34, 62, 54), Enum.Material.WoodPlanks, RGB(54, 112, 92))
		local g = surface(board, 30)
		local list = Instance.new("UIListLayout")
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = g
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.04, 0)
		pad.PaddingRight = UDim.new(0.04, 0)
		pad.PaddingTop = UDim.new(0.03, 0)
		pad.Parent = g
		for i, name in { "Title", "Line1", "Line2", "Line3", "Line4", "Line5", "Line6" } do
			local t = label(g, name, if i == 1 then b.Title else "", UDim2.new(), UDim2.fromScale(1, if i == 1 then 0.19 else 0.13), if i == 1 then GOLD else WHITE)
			t.LayoutOrder = i
			t.TextXAlignment = if i == 1 then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		end
		CollectionService:AddTag(board, "LobbyBoard")
		board:SetAttribute("Stat", b.Stat)
		local seat = where + face * 10
		bench(world, CFrame.lookAt(seat, where))
	end

	do
		local qPos = leftCenter - leftRight * 12.5
		local qFace = leftFace
		local qBoard = stand(world, "DailyQuestsBoard", qPos, qFace, 20, 15, RGB(104, 68, 40), Enum.Material.WoodPlanks, RGB(148, 86, 46))
		dockLantern(leftCenter - leftRight * 24.5)
		local qg = surface(qBoard, 30)
		local ql = Instance.new("UIListLayout")
		ql.SortOrder = Enum.SortOrder.LayoutOrder
		ql.Padding = UDim.new(0.03, 0)
		ql.Parent = qg
		local qp = Instance.new("UIPadding")
		qp.PaddingLeft, qp.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
		qp.PaddingTop, qp.PaddingBottom = UDim.new(0.04, 0), UDim.new(0.04, 0)
		qp.Parent = qg
		local qHead = label(qg, "Title", "📜 DAILY QUESTS", UDim2.new(), UDim2.fromScale(1, 0.2), GOLD, Enum.Font.GothamBlack)
		qHead.LayoutOrder = 1
		for i = 1, 3 do
			local row = Instance.new("Frame")
			row.Name = "Q" .. i
			row.LayoutOrder = i + 1
			row.Size = UDim2.fromScale(1, 0.23)
			row.BackgroundColor3 = RGB(236, 222, 192)
			row.BorderSizePixel = 0
			row.Parent = qg
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)
			local t = label(row, "Line" .. i, "Loading quest...", UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.52), RGB(42, 30, 20), Enum.Font.GothamBlack)
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.TextStrokeTransparency = 1
			local track = Instance.new("Frame")
			track.Name = "Track" .. i
			track.Position = UDim2.fromScale(0.04, 0.64)
			track.Size = UDim2.fromScale(0.92, 0.26)
			track.BackgroundColor3 = RGB(74, 52, 36)
			track.BorderSizePixel = 0
			track.Parent = row
			Instance.new("UICorner", track).CornerRadius = UDim.new(0, 6)
			local fill = Instance.new("Frame")
			fill.Name = "Fill" .. i
			fill.Size = UDim2.fromScale(0, 1)
			fill.BackgroundColor3 = RGB(56, 192, 114)
			fill.BorderSizePixel = 0
			fill.Parent = track
			Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 6)
		end
		CollectionService:AddTag(qBoard, "LobbyQuests")
		local qPrompt = Instance.new("ProximityPrompt")
		qPrompt.ActionText = "Open Quests"
		qPrompt.ObjectText = "📜 Daily Quests"
		qPrompt.HoldDuration = 0
		qPrompt.MaxActivationDistance = 14
		qPrompt.RequiresLineOfSight = false
		qPrompt.Parent = qBoard
		CollectionService:AddTag(qPrompt, "LobbyQuestsPrompt")

		local sPos = rightCenter + rightRight * 12.0
		local sFace = rightFace
		local sBoard = stand(world, "YourStatsBoard", sPos, sFace, 18, 15, RGB(34, 56, 78), Enum.Material.DiamondPlate, RGB(46, 98, 134))
		dockLantern(rightCenter + rightRight * 24.0)
		local sg = surface(sBoard, 30)
		local sl = Instance.new("UIListLayout")
		sl.SortOrder = Enum.SortOrder.LayoutOrder
		sl.Parent = sg
		local sp = Instance.new("UIPadding")
		sp.PaddingLeft, sp.PaddingRight, sp.PaddingTop = UDim.new(0.05, 0), UDim.new(0.05, 0), UDim.new(0.04, 0)
		sp.Parent = sg
		for i, name in { "Title", "Line1", "Line2", "Line3", "Line4", "Line5", "Line6" } do
			local t = label(sg, name, if i == 1 then "⭐ YOUR STATS" else "", UDim2.new(), UDim2.fromScale(1, if i == 1 then 0.2 else 0.13), if i == 1 then GOLD else WHITE)
			t.LayoutOrder = i
			t.TextXAlignment = if i == 1 then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		end
		CollectionService:AddTag(sBoard, "LobbyMyStats")
	end

	-- Companion Shop Stand placed cleanly SIDE-BY-SIDE with "WHAT HAPPENED TO SUNNY BAY" on the shared Story/Shop boardwalk
	-- (never in front of each other), with weathered coastal timber, riveted iron marquee frame, warm post lights & 4 live 3D pets.
	do
		local stallM = Instance.new("Model")
		stallM.Name = "CompanionStall"
		stallM.Parent = world
		local sBase = at(66, 134)
		local sCF = CFrame.lookAt(sBase, sBase + facingSpawn(sBase))
		local counter = part(stallM, "Counter", V(13.5, 3.6, 4.6), sCF * CFrame.new(0, 1.8, 0), PLANK, Enum.Material.WoodPlanks)
		part(stallM, "CounterTop", V(14.2, 0.55, 5.2), sCF * CFrame.new(0, 3.75, 0), DARK_TIMBER, Enum.Material.Wood)
		part(stallM, "CounterIron", V(14.3, 0.3, 0.28), sCF * CFrame.new(0, 3.85, -2.55), GOLD, Enum.Material.Neon)
		for _, sx in { -6.2, 6.2 } do
			for _, sz in { -2.0, 2.0 } do
				part(stallM, "Post", V(0.9, 9.4, 0.9), sCF * CFrame.new(sx, 4.7, sz), DARK_TIMBER, Enum.Material.Wood)
				deco(part(stallM, "PostRope", V(1.06, 0.4, 1.06), sCF * CFrame.new(sx, 2.2, sz), ROPE, Enum.Material.Fabric))
			end
		end
		-- Striped coastal fabric awning + warm hanging shop lanterns
		for i = 0, 6 do
			local ax = -6.0 + i * 2.0
			local col = if i % 2 == 0 then RGB(204, 68, 62) else RGB(236, 224, 198)
			part(stallM, "Awning", V(2.0, 0.45, 6.8), sCF * CFrame.new(ax, 9.4, -0.2) * CFrame.Angles(math.rad(-14), 0, 0), col, Enum.Material.Fabric)
		end
		for _, lx in { -4.2, 0, 4.2 } do
			local bulb = deco(part(stallM, "ShopLight", V(0.7, 0.7, 0.7), sCF * CFrame.new(lx, 8.2, -2.4), RGB(255, 228, 155), Enum.Material.Neon, Enum.PartType.Ball))
			local pl = Instance.new("PointLight")
			pl.Color = RGB(255, 220, 145)
			pl.Range = 20
			pl.Brightness = 1.6
			pl.Shadows = false
			pl.Parent = bulb
		end
		-- Weathered-timber & riveted-metal COMPANION SHOP marquee (zero smooth plastic)
		local sign = part(stallM, "Sign", V(12.2, 2.7, 0.6), sCF * CFrame.new(0, 11.4, -2.2), RGB(68, 44, 30), Enum.Material.WoodPlanks)
		part(stallM, "SignFrame", V(12.9, 3.25, 0.42), sCF * CFrame.new(0, 11.4, -2.35), IRON_METAL, Enum.Material.DiamondPlate)
		for _, cx in { -6.1, 6.1 } do
			for _, cy in { 10.1, 12.7 } do
				deco(part(stallM, "SignBolt", V(0.32, 0.32, 0.72), sCF * CFrame.new(cx, cy, -2.2), GOLD, Enum.Material.Metal, Enum.PartType.Ball))
			end
		end
		label(surface(sign, 26), "Title", "🐾 COMPANION SHOP", UDim2.fromScale(0.03, 0.08), UDim2.fromScale(0.94, 0.84), GOLD, Enum.Font.GothamBlack)
		-- 4 glowing display pedestals for live animated 3D companion models (rendered & animated by CompanionFollower.client)
		local displayPets = { "SunnyCrab", "ReefTurtle", "MiniShark", "BabyBlorp" }
		for idx, petId in displayPets do
			local cx = -4.5 + (idx - 1) * 3.0
			local ped = deco(part(stallM, "PetPedestal_" .. petId, V(0.45, 2.0, 2.0), sCF * CFrame.new(cx, 4.15, -0.4) * CFrame.Angles(0, 0, math.rad(90)), RGB(145, 225, 255), Enum.Material.Neon, Enum.PartType.Cylinder))
			ped:SetAttribute("PetId", petId)
			ped:SetAttribute("DisplayCF", sCF * CFrame.new(cx, 5.4, -0.4))
			CollectionService:AddTag(ped, "ShopDisplayPet")
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CompanionPrompt"
		prompt.ActionText = "Open Companion Shop"
		prompt.ObjectText = "🐾 Companion Shop"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Parent = counter
		CollectionService:AddTag(prompt, "CompanionStall")
		dockLantern(at(74, 144))
	end

	umbrella(world, at(96, 148), RGB(255, 120, 150))
	umbrella(world, at(-78, 132), RGB(90, 200, 230))

	-- Centered inside the 8-Class Showcase Pavilion (JobsShop): the Classes ring (brother A 2026-12-14: "delete the whole sign ... a circle base plate with a
	-- circle like aura ... like a force field ... fades at the top"): a round stone plate with a glowing rim and a
	-- see-through shield wall rising from it (an open ring, no dome, no cap) that fades out upward. Walk in: the Classes
	-- panel opens; walk out (or X / B / the close button): it shuts (LobbyHud). The floating Diamonds inside are
	-- client-side (LobbyHud). No sign, no writing. Tagged LobbyJobs so JobsService builds the pavilion around it.
	local jobsShopCfg = Config.JOBS_SHOP
	local jobsAt = at(jobsShopCfg.Offset.X, C.SpawnZ + jobsShopCfg.Offset.Z + 4)
	local shackFace = facingSpawn(jobsAt)
	local jobs = deco(part(world, "JobsRing", V(14, 8, 4), CFrame.lookAt(jobsAt + V(0, 4, 0), jobsAt + V(0, 4, 0) + shackFace), WHITE))
	jobs.Transparency = 1
	jobs:SetAttribute("RingRadius", C.JobRing.Radius)
	CollectionService:AddTag(jobs, "LobbyJobs")
	do
		local R = C.JobRing.Radius
		local ringM = Instance.new("Model")
		ringM.Name = "ClassRing"
		ringM.Parent = world
		local flat = CFrame.new(jobsAt) * CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's round faces point along X
		local glow = C.JobRing.Color
		part(ringM, "Plate", V(0.7, R * 2, R * 2), flat * CFrame.new(0.35, 0, 0), RGB(214, 220, 228), Enum.Material.Marble, Enum.PartType.Cylinder)
		deco(part(ringM, "Rim", V(0.5, R * 2 + 1.2, R * 2 + 1.2), flat * CFrame.new(0.35, 0, 0), glow, Enum.Material.Neon, Enum.PartType.Cylinder))
		part(ringM, "Inlay", V(0.74, R * 1.1, R * 1.1), flat * CFrame.new(0.36, 0, 0), RGB(150, 170, 190), Enum.Material.Slate, Enum.PartType.Cylinder)
		local light = Instance.new("PointLight")
		light.Color = glow
		light.Range = R * 2
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = ringM:FindFirstChild("Plate")
		-- the shield wall: SEG facets round the rim, in bands that get fainter toward the top (the fade, no hard edge)
		local SEG = 20
		local fades = C.JobRing.WallFade
		local bandH = C.JobRing.WallHeight / #fades
		local w = 2 * math.pi * R / SEG * 1.04
		for b, tr in fades do
			local y = 0.7 + bandH * (b - 0.5)
			for i = 1, SEG do
				local a = (i - 0.5) / SEG * 2 * math.pi
				local cf = CFrame.new(jobsAt) * CFrame.Angles(0, a, 0) * CFrame.new(0, y, -R)
				local wall = deco(part(ringM, "Shield", V(w, bandH + 0.02, 0.2), cf, glow, Enum.Material.ForceField))
				wall.Transparency = tr
			end
		end
	end

	-- "WHAT HAPPENED TO SUNNY BAY" weathered coastal timber bulletin board placed SIDE-BY-SIDE with Companion Shop.
	local wallM = Instance.new("Model")
	wallM.Name = "NewsWall"
	wallM.Parent = world
	local wallBase = at(56, 106)
	local wallCF = CFrame.lookAt(wallBase, wallBase + facingSpawn(wallBase))
	local wallPart = part(wallM, "Wall", V(34, 14.5, 1.4), wallCF * CFrame.new(0, 8.2, 0), RGB(114, 76, 46), Enum.Material.WoodPlanks)
	-- Heavy dark timber framing beams, side pilings, rope lashings, corner iron plates & warm overhead sign lights
	for _, sx in { -17.6, 17.6 } do
		part(wallM, "WallPost", V(1.6, 19.5, 1.8), wallCF * CFrame.new(sx, 9.75, 0.2), DARK_TIMBER, Enum.Material.Wood)
		deco(part(wallM, "WallRope", V(1.8, 0.5, 2.0), wallCF * CFrame.new(sx, 3.0, 0.2), ROPE, Enum.Material.Fabric))
	end
	part(wallM, "BeamBot", V(36.2, 0.9, 1.8), wallCF * CFrame.new(0, 1.0, 0), DARK_TIMBER, Enum.Material.Wood)
	part(wallM, "BeamMid", V(36.2, 0.9, 1.8), wallCF * CFrame.new(0, 15.6, 0), DARK_TIMBER, Enum.Material.Wood)
	part(wallM, "Roof", V(38, 0.85, 4.6), wallCF * CFrame.new(0, 19.6, 0.2) * CFrame.Angles(math.rad(-14), 0, 0), RGB(76, 118, 96), Enum.Material.WoodPlanks)
	for _, cx in { -16.8, 16.8 } do
		for _, cy in { 1.1, 15.6 } do
			deco(part(wallM, "IronCorner", V(1.3, 1.3, 1.9), wallCF * CFrame.new(cx, cy, 0), IRON_METAL, Enum.Material.DiamondPlate))
		end
	end
	for _, lx in { -11, 0, 11 } do
		deco(part(wallM, "LightHood", V(1.1, 0.45, 1.1), wallCF * CFrame.new(lx, 18.8, -1.5), IRON_METAL, Enum.Material.Metal))
		local bulb = deco(part(wallM, "WallLight", V(0.7, 0.7, 0.7), wallCF * CFrame.new(lx, 18.4, -1.5), RGB(255, 224, 148), Enum.Material.Neon, Enum.PartType.Ball))
		local pl = Instance.new("PointLight")
		pl.Color = RGB(255, 212, 138)
		pl.Range = 20
		pl.Brightness = 1.35
		pl.Shadows = false
		pl.Parent = bulb
	end
	dockLantern(at(52, 88))
	-- Its back (seen from the back of the plaza) is a painted beach mural, not bare brick.
	do
		local mural = surface(wallPart, 16)
		mural.Name = "Mural"
		mural.Face = Enum.NormalId.Back
		local function paint(name: string, pos: UDim2, size: UDim2, color: Color3, round: number?): Frame
			local f = Instance.new("Frame")
			f.Name = name
			f.Position = pos
			f.Size = size
			f.BackgroundColor3 = color
			f.BorderSizePixel = 0
			f.Parent = mural
			if round then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(round, 0)
				c.Parent = f
			end
			return f
		end
		local sky = paint("Sky", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), RGB(120, 210, 245))
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(RGB(90, 190, 240), RGB(200, 240, 255))
		g.Parent = sky
		paint("Sun", UDim2.fromScale(0.72, 0.1), UDim2.fromScale(0.13, 0.36), RGB(255, 214, 80), 0.5)
		paint("SeaFar", UDim2.fromScale(0, 0.52), UDim2.fromScale(1, 0.2), RGB(40, 160, 210))
		paint("SeaNear", UDim2.fromScale(0, 0.7), UDim2.fromScale(1, 0.3), RGB(20, 120, 190))
		for i = 0, 6 do -- foam crests
			paint("Wave", UDim2.fromScale(0.015 + i * 0.142, 0.66), UDim2.fromScale(0.12, 0.1), RGB(245, 252, 255), 0.5)
		end
		paint("Boat", UDim2.fromScale(0.2, 0.44), UDim2.fromScale(0.14, 0.12), RGB(235, 90, 70), 0.3)
		paint("Sail", UDim2.fromScale(0.25, 0.18), UDim2.fromScale(0.05, 0.27), RGB(255, 255, 255), 0.2)
	end
	local head = part(wallM, "Header", V(34.5, 2.8, 1.6), wallCF * CFrame.new(0, 17.3, -0.05), RGB(148, 38, 38), Enum.Material.WoodPlanks)
	local headLbl = label(surface(head, 24), "Text", "WHAT HAPPENED TO SUNNY BAY", UDim2.fromScale(0.02, 0.1), UDim2.fromScale(0.96, 0.8), GOLD, Enum.Font.GothamBlack)
	headLbl.TextStrokeColor3 = RGB(30, 14, 8)
	headLbl.TextStrokeTransparency = 0
	-- Walk up and tap "Read": the Case File Corkboard pop-up opens.
	local read = Instance.new("ProximityPrompt")
	read.Name = "ReadStory"
	read.ActionText = "Read"
	read.ObjectText = "What happened?"
	read.HoldDuration = 0
	read.MaxActivationDistance = 22
	read.RequiresLineOfSight = false
	read.Parent = head
	for i, n in NEWS do
		local dx = -12.3 + (i - 1) * 8.2
		local clip = part(wallM, "Clipping", V(7.5, 11.4, 0.28), wallCF * CFrame.new(dx, 8.2, -0.82), RGB(236, 224, 198), Enum.Material.Fabric)
		clip.CFrame *= CFrame.Angles(0, 0, math.rad((i % 2 == 0) and 2 or -2))
		-- Red thumbtack pin on top of each clipping
		deco(part(wallM, "ClipPin", V(0.55, 0.55, 0.4), wallCF * CFrame.new(dx, 13.5, -0.95), RGB(215, 42, 42), Enum.Material.Metal, Enum.PartType.Ball))
		local g = surface(clip, 30)
		local comic = (Config.STORY_BOARD.Panels :: { { Image: string } })[i]
		if comic and comic.Image ~= "" then
			-- the press photo (the same picture as the pop-up), like a newspaper clipping
			local pic = Instance.new("ImageLabel")
			pic.Name = "Pic"
			pic.BackgroundTransparency = 1
			pic.Position = UDim2.fromScale(0.06, 0.03)
			pic.Size = UDim2.fromScale(0.88, 0.44)
			pic.ScaleType = Enum.ScaleType.Crop
			pic.Image = comic.Image
			pic.Parent = g
		else
			label(g, "Pic", n.Icon, UDim2.fromScale(0.1, 0.04), UDim2.fromScale(0.8, 0.42), WHITE)
		end
		label(g, "Head", n.Head, UDim2.fromScale(0.05, 0.48), UDim2.fromScale(0.9, 0.12), RGB(168, 32, 36), Enum.Font.GothamBlack).TextStrokeTransparency = 1
		label(g, "Text", n.Text, UDim2.fromScale(0.06, 0.62), UDim2.fromScale(0.88, 0.34), RGB(34, 26, 20), Enum.Font.GothamBold).TextStrokeTransparency = 1
	end

	-- Beach life: lush tropical palms framing the sunlit marina & open class pavilion, lifeguard tower out back.
	for _, p in { { -116, 60 }, { -116, 150 }, { 116, 60 }, { 116, 150 }, { -62, 160 }, { 62, 160 }, { -78, 54 }, { 78, 54 }, { -40, 146 }, { 40, 146 } } do
		prop(world, "Palm", CFrame.new(at(p[1], p[2])) * CFrame.Angles(0, math.rad((p[1] * 7 + p[2]) % 360), 0), 1.7)
	end
	prop(world, "Lifeguard", CFrame.lookAt(at(88, 162), at(0, 120)), 1.3)

	-- Snow Event / Christmas Dock Props: decorated Christmas trees, snow patches & wrapped presents so spawn feels festive.
	do
		local xmas = Instance.new("Model")
		xmas.Name = "ChristmasDockDecor"
		xmas.Parent = world

		local SNOW_COL = RGB(242, 248, 255)
		local PINE_COL = RGB(26, 92, 46)
		local TRUNK_COL = RGB(84, 52, 32)
		local ORNAMENTS = {
			RGB(235, 52, 52),
			RGB(255, 212, 68),
			RGB(70, 220, 255),
			RGB(115, 255, 110),
		}

		local function wrappedPresent(cf: CFrame, sz: Vector3, boxCol: Color3, ribCol: Color3)
			local box = part(xmas, "PresentBox", sz, cf * CFrame.new(0, sz.Y * 0.5, 0), boxCol, Enum.Material.SmoothPlastic)
			box.CastShadow = true
			deco(part(xmas, "RibbonX", V(sz.X + 0.14, sz.Y + 0.14, sz.Z * 0.2), box.CFrame, ribCol, Enum.Material.Neon))
			deco(part(xmas, "RibbonZ", V(sz.X * 0.2, sz.Y + 0.14, sz.Z + 0.14), box.CFrame, ribCol, Enum.Material.Neon))
			deco(part(xmas, "Bow", V(sz.X * 0.38, 0.35, sz.Z * 0.38), box.CFrame * CFrame.new(0, sz.Y * 0.5 + 0.16, 0), ribCol, Enum.Material.Neon))
		end

		local function christmasTree(pos: Vector3, scale: number)
			local baseCF = CFrame.new(pos)
			deco(part(xmas, "TreeSnow", V(0.35, 18 * scale, 18 * scale), baseCF * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), SNOW_COL, Enum.Material.Snow, Enum.PartType.Cylinder))
			part(xmas, "TreeTrunk", V(2.0 * scale, 4.5 * scale, 2.0 * scale), baseCF * CFrame.new(0, 2.25 * scale, 0), TRUNK_COL, Enum.Material.Wood)
			for tier = 1, 4 do
				local w = (12.5 - tier * 2.2) * scale
				local y = (4.0 + tier * 2.6) * scale
				part(xmas, "TreeBough", V(w, 2.3 * scale, w), baseCF * CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(tier * 22), 0), PINE_COL, Enum.Material.Grass)
				deco(part(xmas, "TreeSnowCap", V(w * 0.9, 0.55 * scale, w * 0.9), baseCF * CFrame.new(0, y + 1.15 * scale, 0) * CFrame.Angles(0, math.rad(tier * 22), 0), SNOW_COL, Enum.Material.Snow))
				for k = 1, 4 do
					local ang = math.rad(tier * 35 + k * 90)
					local orbPos = baseCF * CFrame.new(math.cos(ang) * w * 0.48, y - 0.1 * scale, math.sin(ang) * w * 0.48)
					deco(part(xmas, "Ornament", V(0.85, 0.85, 0.85) * scale, orbPos, ORNAMENTS[(tier + k) % #ORNAMENTS + 1], Enum.Material.Neon, Enum.PartType.Ball))
				end
			end
			local starY = 17.2 * scale
			local star = deco(part(xmas, "TreeStar", V(1.8, 1.8, 1.8) * scale, baseCF * CFrame.new(0, starY, 0) * CFrame.Angles(0, 0, math.rad(45)), GOLD, Enum.Material.Neon))
			local sl = Instance.new("PointLight")
			sl.Color = GOLD
			sl.Range = 28 * scale
			sl.Brightness = 1.6
			sl.Shadows = false
			sl.Parent = star

			-- Ring of wrapped presents under the tree
			local giftPalette = {
				{ RGB(212, 42, 48), GOLD },
				{ RGB(44, 165, 86), RGB(255, 72, 72) },
				{ RGB(58, 148, 224), WHITE },
				{ RGB(242, 192, 60), RGB(212, 42, 48) },
			}
			for g = 1, 4 do
				local ang = math.rad(g * 88 + 18)
				local dist = 5.4 * scale
				local gcf = baseCF * CFrame.new(math.cos(ang) * dist, 0, math.sin(ang) * dist) * CFrame.Angles(0, ang, 0)
				local s = (1.6 + (g % 2) * 0.5) * scale
				local pal = giftPalette[g]
				wrappedPresent(gcf, V(s, s * 0.85, s), pal[1], pal[2])
			end
		end

		-- Two festive Christmas trees flanking the Marina Plaza ahead of spawn (clear of boardwalks & boards)
		christmasTree(at(-30, 66), 1.15)
		christmasTree(at(30, 66), 1.15)

		-- Snow patches scattered across the sand plaza & quay
		for _, sp in {
			{ -18, C.SpawnZ + 8, 16 },
			{ 20, C.SpawnZ + 6, 14 },
			{ -46, 86, 20 },
			{ 46, 86, 18 },
			{ -22, 44, 15 },
			{ 22, 44, 15 },
			{ 0, 26, 22 },
		} do
			local patch = deco(part(xmas, "SnowPatch", V(0.24, sp[3], sp[3] * 0.82), CFrame.new(at(sp[1], sp[2], 0.08)) * CFrame.Angles(0, 0, math.rad(90)), SNOW_COL, Enum.Material.Snow, Enum.PartType.Cylinder))
			patch.CastShadow = false
		end

		-- Extra wrapped presents by the spawn deck & gateway posts
		wrappedPresent(CFrame.new(at(-17, C.SpawnZ - 7)) * CFrame.Angles(0, math.rad(20), 0), V(2.2, 1.8, 2.2), RGB(212, 42, 48), GOLD)
		wrappedPresent(CFrame.new(at(-19.5, C.SpawnZ - 5.5)) * CFrame.Angles(0, math.rad(-15), 0), V(1.6, 1.4, 1.6), RGB(44, 165, 86), WHITE)
		wrappedPresent(CFrame.new(at(17, C.SpawnZ - 7)) * CFrame.Angles(0, math.rad(-25), 0), V(2.2, 1.8, 2.2), RGB(58, 148, 224), GOLD)
		wrappedPresent(CFrame.new(at(-20, 47)) * CFrame.Angles(0, math.rad(12), 0), V(2.4, 2.0, 2.4), RGB(212, 42, 48), WHITE)
		wrappedPresent(CFrame.new(at(20, 47)) * CFrame.Angles(0, math.rad(-18), 0), V(2.4, 2.0, 2.4), RGB(44, 165, 86), GOLD)
	end

	return { spawns = spawns, deckY = top }
end

return LobbyWorld
