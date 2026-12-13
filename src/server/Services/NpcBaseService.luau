--!strict
-- NpcBaseService: NPC bases built from the player build pieces (Config.NPC_BASES; brother A 2026-12-13: "NPCs are able
-- to have like complete bases made out of the same things that we are able to make ... they basically made the biome
-- change in that location").
--
-- One of each base kind (NPC_BASES.Kinds) in every crew's town, beside its place: small rafts tied with rope, built
-- with RaftService.BuildPieceOn (the same floors, upper decks, walls, chairs, planters as a player's raft) and the
-- machines' looks (MachineService.DressLook). No signs: you tell whose it is by how it looks and sounds.
--   Market (traders, by the Mall): lanterns and string lights, soft music, rowboats drifting round it.
--   Helpers (rescued people, by Seashell Apartments): homes, gardens, rain catcher, grill; green plants, clean water
--     barrels, butterflies, gulls.
--   Fishers (Tasha, by the Pier): dock, crab traps, a smoking grill, drying fish; jumping fish, diving birds, buoys,
--     and a FishingSpot (FishingService: sooner bites, bigger fish).
--   Chapel (Sister Grace, by the Seabreeze Hotel): altar deck, chairs, candle torches; calm pale water, floating
--     candles at night, a soft calm tune.
--   Raiders (by the Shrimp Docks): spiked log walls, lookout, burning drum, stolen boats; oily water, junk, smoke, a
--     ring of floating barricades, Raider Nest guards (MimicService.SpawnGuard) that come back at dawn.
-- Each base grows over a run (each raft's Day). Animated life (birds, butterflies, fish) is drawn on clients
-- (NpcBaseLook.client) from parts tagged "NpcBaseAmbient" (attributes Kind, Count, Radius, Height).
--
--   NpcBaseService.SpotFor(raft, personName) -> Vector3?   -- deck top where that person stands, or nil

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService")) :: any
local MachineService = require(Services:WaitForChild("MachineService")) :: any

local B = (Config :: any).NPC_BASES
local CELL = Config.RAFT_CELL_SIZE
local ROPE = Color3.fromRGB(214, 190, 140)
local SEA = Config.RAFT_DECK_Y

local NpcBaseService = {}

local folder: Folder
type Base = {
	kind: string,
	cfg: any,
	raft: Model,
	model: Model,
	built: { [string]: Model },
	lamps: { BasePart },
	lights: { Light },
	bulbs: { BasePart },
	fires: { Fire },
	guards: { Model },
	alive: boolean,
}
local bases: { [Model]: { [string]: Base } } = {}
local radiusCache: { [string]: number } = {}

local function kinds(): { string }
	return if B and B.Kinds then B.Kinds else { "Market" }
end

local function placeRadius(cfg: any): number
	local name = cfg.Place
	local r = radiusCache[name]
	if r then
		return r
	end
	local entry = Places.Get(name)
	local ok, got = pcall(function()
		return if entry then Places.Radius(entry) else 0
	end)
	r = if ok and typeof(got) == "number" and got > 1 then got else cfg.FallbackRadius
	radiusCache[name] = r
	return r
end

-- The base's middle in a crew's town: beside its place, on the town-facing side, turned a little round it.
local function centreOf(raft: Model, cfg: any): Vector3?
	local town = Places.TownOf(raft)
	local entry = Places.Get(cfg.Place)
	if not (town and entry) then
		return nil
	end
	local place = town + Places.Offset(entry.Bearing, entry.Distance)
	local out = Places.Offset((entry.Bearing + 180 + cfg.Turn) % 360, placeRadius(cfg) + cfg.Gap)
	local c = place + out
	return Vector3.new(math.floor(c.X + 0.5), SEA, math.floor(c.Z + 0.5))
end

local function sign(n: number): number
	return if n > 0 then 1 elseif n < 0 then -1 else 0
end

local function originOf(cfg: any, centre: Vector3, at: { number }): Vector3
	return centre + Vector3.new(at[1] * CELL + sign(at[1]) * cfg.RaftGap, 0, at[2] * CELL + sign(at[2]) * cfg.RaftGap)
end

local function raftDef(cfg: any, name: string): any
	for _, r in cfg.Rafts do
		if r.Name == name then
			return r
		end
	end
	return nil
end

function NpcBaseService.SpotFor(raft: Model, personName: string): Vector3?
	if not (B and B.Enabled) then
		return nil
	end
	for _, kind in kinds() do
		local cfg = B[kind]
		local who = cfg and cfg.People and cfg.People[personName]
		if who then
			local def = raftDef(cfg, who.Raft)
			local centre = centreOf(raft, cfg)
			if not (def and centre) then
				return nil
			end
			local o = originOf(cfg, centre, def.At)
			return o + Vector3.new(who.Cell[1] * CELL, Config.RAFT_PIECE_THICKNESS / 2, who.Cell[2] * CELL)
		end
	end
	return nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addLight(m: Base, lamp: BasePart)
	local L = m.cfg.Lantern
	local light = Instance.new("PointLight")
	light.Color = L.Light
	light.Range = L.Range
	light.Brightness = L.Brightness
	light.Shadows = false
	light.Parent = lamp
	table.insert(m.lamps, lamp)
	table.insert(m.lights, light)
end

-- The player's lantern look (LightView makeTorch "Lantern"): a dark pole, a glowing lamp, a cap.
local function addLantern(m: Base, piece: BasePart)
	local top = piece.Position + Vector3.new(0, piece.Size.Y / 2, 0)
	local base = top + Vector3.new(-(piece.Size.X / 2 - 1.6), 0, -(piece.Size.Z / 2 - 1.6))
	local f = Instance.new("Model")
	f.Name = "Lantern"
	part(f, "Pole", Vector3.new(0.5, 6, 0.5), CFrame.new(base + Vector3.new(0, 3, 0)), Color3.fromRGB(70, 70, 76), Enum.Material.Metal)
	local lamp = part(f, "Lamp", Vector3.new(1.4, 1.8, 1.4), CFrame.new(base + Vector3.new(0, 6.6, 0)), m.cfg.Lantern.Light, Enum.Material.Neon)
	lamp.Transparency = 0.15
	part(f, "Cap", Vector3.new(1.8, 0.35, 1.8), CFrame.new(base + Vector3.new(0, 7.6, 0)), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
	addLight(m, lamp)
	f.Parent = piece
end

-- The player's torch look (LightView makeTorch "Torch"): a stick, a cloth wrap, a flame. Lit at night (candles).
local function addTorch(m: Base, piece: BasePart)
	local top = piece.Position + Vector3.new(0, piece.Size.Y / 2, 0)
	local base = top + Vector3.new(piece.Size.X / 2 - 1.6, 0, -(piece.Size.Z / 2 - 1.6))
	local f = Instance.new("Model")
	f.Name = "Torch"
	part(f, "Stick", Vector3.new(0.6, 5, 0.6), CFrame.new(base + Vector3.new(0, 2.5, 0)), Color3.fromRGB(120, 82, 50), Enum.Material.Wood)
	part(f, "Wrap", Vector3.new(0.9, 0.9, 0.9), CFrame.new(base + Vector3.new(0, 5.1, 0)), Color3.fromRGB(150, 120, 80), Enum.Material.Fabric)
	local flame = part(f, "Lamp", Vector3.new(0.8, 1.3, 0.8), CFrame.new(base + Vector3.new(0, 6, 0)), m.cfg.Lantern.Light, Enum.Material.Neon)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 6
	fire.Parent = flame
	table.insert(m.fires, fire)
	addLight(m, flame)
	f.Parent = piece
end

local function setNight(m: Base, night: boolean)
	for _, lamp in m.lamps do
		lamp.Material = if night then Enum.Material.Neon else Enum.Material.Glass
		lamp.Transparency = if night then 0.15 else 0.35
	end
	for _, l in m.lights do
		l.Enabled = night
	end
	for _, f in m.fires do
		f.Enabled = night
	end
	for _, b in m.bulbs do
		b.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
		b.Transparency = if night then 0 else 0.25
	end
	local area = m.model:FindFirstChild("Area")
	if area then
		for _, d in area:GetChildren() do
			if d.Name == "FloatCandle" then
				local flame = d:FindFirstChild("Flame") :: BasePart?
				if flame then
					flame.Transparency = if night then 0 else 1
					local l = flame:FindFirstChildOfClass("PointLight")
					if l then
						l.Enabled = night
					end
				end
			end
		end
	end
end

local function buildRaft(m: Base, def: any, centre: Vector3)
	local cfg = m.cfg
	local raftModel = Instance.new("Model")
	raftModel.Name = def.Name
	local o = originOf(cfg, centre, def.At)
	raftModel:SetAttribute("OriginX", o.X)
	raftModel:SetAttribute("OriginY", o.Y)
	raftModel:SetAttribute("OriginZ", o.Z)
	raftModel:SetAttribute("NpcBase", m.kind)
	local machines = {}
	local lights = {}
	for _, p in def.Pieces do
		local kind = p[3]
		local info = if kind ~= "" then (Config.FLOOR_ADDONS :: any)[kind] else nil
		local piece = RaftService.BuildPieceOn(raftModel, p[1], p[2], "Foundation", if info then kind else nil)
		if info and info.Machine then
			table.insert(machines, { piece, info.Machine })
		elseif kind ~= "" and (Config.MACHINES :: any)[kind] then
			table.insert(machines, { piece, kind })
		elseif kind == "Lantern" or kind == "Torch" then
			table.insert(lights, { piece, kind })
		end
	end
	RaftService.RebuildLooks(raftModel)
	-- the white awning poles glowed under the lanterns at night (fixes-10): plain wood here
	for _, d in raftModel:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "AwningPole" then
			d.Color = Color3.fromRGB(150, 100, 62)
			d.Material = Enum.Material.Wood
		end
	end
	for _, mc in machines do
		pcall(MachineService.DressLook, mc[1], mc[2])
		if mc[2] == "Grill" and cfg.Area and cfg.Area.Smoke then
			-- the raiders' burning drum: always alight, a tall dark smoke column seen from far
			local top = mc[1].Position + Vector3.new(0, mc[1].Size.Y / 2 + 3.3, 0)
			local emitter = part(raftModel, "DrumFire", Vector3.new(1, 1, 1), CFrame.new(top), Color3.new(0, 0, 0))
			emitter.Transparency = 1
			local fire = Instance.new("Fire")
			fire.Size = 5
			fire.Heat = 9
			fire.Parent = emitter
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromRGB(60, 60, 64)
			smoke.Opacity = 0.35
			smoke.RiseVelocity = 9
			smoke.Size = 6
			smoke.Parent = emitter
		end
	end
	for _, l in lights do
		if l[2] == "Lantern" then
			addLantern(m, l[1])
		else
			addTorch(m, l[1])
		end
	end
	raftModel.Parent = m.model
	m.built[def.Name] = raftModel
end

-- A hanging fish on a drying line: a body and a tail fin.
local function hangFish(parent: Instance, at: Vector3, color: Color3)
	part(parent, "DryFish", Vector3.new(0.35, 1.3, 0.6), CFrame.new(at - Vector3.new(0, 0.75, 0)), color)
	part(parent, "DryFin", Vector3.new(0.2, 0.4, 0.8), CFrame.new(at - Vector3.new(0, 1.55, 0)), color:Lerp(Color3.new(0, 0, 0), 0.25))
end

-- Rope ties across the gaps between rafts, and string lights (or a drying line) from lamp to lamp.
local function rebuildTies(m: Base)
	local cfg = m.cfg
	local old = m.model:FindFirstChild("Ties")
	if old then
		old:Destroy()
	end
	table.clear(m.bulbs)
	local ties = Instance.new("Folder")
	ties.Name = "Ties"
	local cells: { { pos: Vector3, raft: string } } = {}
	for name, r in m.built do
		for _, p in r:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("GridX") ~= nil then
				table.insert(cells, { pos = p.Position, raft = name })
			end
		end
	end
	local ropeColor = cfg.Rope or ROPE
	local y = SEA + Config.RAFT_PIECE_THICKNESS / 2 + 0.15
	for i, a in cells do
		for j = i + 1, #cells do
			local b = cells[j]
			local d = b.pos - a.pos
			if a.raft ~= b.raft and math.abs(d.Magnitude - (CELL + cfg.RaftGap)) < 0.6 then
				local mid = (a.pos + b.pos) / 2
				local dir = d.Unit
				local side = Vector3.new(-dir.Z, 0, dir.X)
				for _, s in { -3.5, 3.5 } do
					local at = Vector3.new(mid.X, y, mid.Z) + side * s
					part(ties, "Rope", Vector3.new(0.35, 0.35, cfg.RaftGap + 2.4), CFrame.lookAt(at, at + dir), ropeColor, Enum.Material.Fabric)
				end
			end
		end
	end
	local line = cfg.Bulbs or cfg.Line
	if line then
		local tops: { Vector3 } = {}
		for _, lamp in m.lamps do
			if lamp.Parent and lamp.Parent.Name == "Lantern" then
				table.insert(tops, lamp.Position + Vector3.new(0, 0.7, 0))
			end
		end
		local n = line.PerString
		local colors = line.Colors
		for i = 1, #tops - 1 do
			local a, b = tops[i], tops[i + 1]
			if (b - a).Magnitude < 45 then
				local prev = a
				for k = 1, n + 1 do
					local t = k / (n + 1)
					local pt = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * line.Sag, 0)
					local len = (pt - prev).Magnitude
					if cfg.Line then
						part(ties, "Line", Vector3.new(0.12, 0.12, len), CFrame.lookAt((prev + pt) / 2, pt), ropeColor, Enum.Material.Fabric)
						if k <= n then
							hangFish(ties, pt, colors[(k - 1) % #colors + 1])
						end
					else
						part(ties, "Wire", Vector3.new(0.12, 0.12, len), CFrame.lookAt((prev + pt) / 2, pt), Color3.fromRGB(50, 50, 55))
						if k <= n then
							local bulb = part(ties, "Bulb", Vector3.one * (line.Size or 0.6), CFrame.new(pt - Vector3.new(0, 0.3, 0)), colors[(k - 1) % #colors + 1], Enum.Material.Neon)
							bulb.Shape = Enum.PartType.Ball
							table.insert(m.bulbs, bulb)
						end
					end
					prev = pt
				end
			end
		end
	end
	ties.Parent = m.model
end

-- A small painted rowboat (look only): hull, bow, bench, a pair of oars.
local function makeBoat(color: Color3): Model
	local boat = Instance.new("Model")
	boat.Name = "Rowboat"
	local root = part(boat, "Hull", Vector3.new(3.4, 1.3, 6), CFrame.new(), color)
	local function weld(p: BasePart, cf: CFrame) -- all anchored: the whole model moves by PivotTo (drift)
		p.CFrame = cf
		p.Anchored = true
	end
	local bow = Instance.new("WedgePart")
	bow.Name = "Bow"
	bow.Size = Vector3.new(3.4, 1.3, 2)
	bow.Color = color
	bow.Material = Enum.Material.SmoothPlastic
	bow.CanCollide = false
	bow.CanQuery = false
	bow.CanTouch = false
	bow.Parent = boat
	weld(bow, CFrame.new(0, 0, -4) * CFrame.Angles(0, math.pi, 0))
	weld(part(boat, "Inside", Vector3.new(2.8, 0.2, 5.4), CFrame.new(), Color3.fromRGB(150, 100, 62), Enum.Material.WoodPlanks), CFrame.new(0, 0.6, 0))
	weld(part(boat, "Rim", Vector3.new(3.6, 0.3, 6.2), CFrame.new(), Color3.fromRGB(250, 246, 236)), CFrame.new(0, 0.65, 0))
	weld(part(boat, "Bench", Vector3.new(2.8, 0.3, 0.9), CFrame.new(), Color3.fromRGB(196, 136, 82), Enum.Material.Wood), CFrame.new(0, 0.95, 0.6))
	for _, s in { -1, 1 } do
		weld(part(boat, "Oar", Vector3.new(4, 0.2, 0.4), CFrame.new(), Color3.fromRGB(196, 136, 82), Enum.Material.Wood), CFrame.new(s * 2.6, 0.5, 0.6) * CFrame.Angles(0, 0, s * math.rad(-18)))
	end
	boat.PrimaryPart = root
	return boat
end

local function drift(m: Base, boat: Model, centre: Vector3, radius: number, phase: number, dirSign: number)
	local steps = 16
	local function at(k: number): Vector3
		local a = phase + dirSign * k * (2 * math.pi / steps)
		return centre + Vector3.new(math.cos(a) * radius, -0.25, math.sin(a) * radius)
	end
	local k = 0
	local value = Instance.new("CFrameValue")
	value.Value = CFrame.lookAt(at(0), at(1))
	boat:PivotTo(value.Value)
	value.Changed:Connect(function(cf)
		boat:PivotTo(cf)
	end)
	value.Parent = boat
	boat.Parent = m.model
	task.spawn(function()
		while m.alive and boat.Parent do
			local a, b = at(k + 1), at(k + 2)
			local tw = TweenService:Create(value, TweenInfo.new(m.cfg.Boats.Lap / steps, Enum.EasingStyle.Linear), { Value = CFrame.lookAt(a, b) })
			tw:Play()
			tw.Completed:Wait()
			k += 1
		end
	end)
end

-- Spots round the base's middle, out past its rafts (fixed per base so every server builds the same).
local function ring(mid: Vector3, count: number, radius: number, seed: number): { Vector3 }
	local rng = Random.new(seed)
	local out = {}
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local r = radius * rng:NextNumber(0.8, 1.1)
		table.insert(out, mid + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	return out
end

local function disc(parent: Instance, name: string, mid: Vector3, radius: number, color: Color3, transparency: number, material: Enum.Material)
	local d = part(parent, name, Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(mid + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, material)
	d.Shape = Enum.PartType.Cylinder
	d.Transparency = transparency
	d.CastShadow = false
end

-- How the area round the base changes (cfg.Area). Static parts here; animated life on clients (NpcBaseAmbient).
local function buildArea(m: Base, mid: Vector3)
	local A = m.cfg.Area
	if not A then
		return
	end
	local area = Instance.new("Folder")
	area.Name = "Area"
	local seed = #m.kind * 977 + string.byte(m.kind, 1)
	for _, kind in { "Gulls", "Divers", "Butterflies", "Fish" } do
		local a = A[kind]
		if a then
			local p = part(area, "Ambient_" .. kind, Vector3.one, CFrame.new(mid), Color3.new(1, 1, 1))
			p.Transparency = 1
			p:SetAttribute("Kind", kind)
			p:SetAttribute("Count", a.Count)
			p:SetAttribute("Radius", a.Radius)
			p:SetAttribute("Height", a.Height or 0)
			CollectionService:AddTag(p, "NpcBaseAmbient")
		end
	end
	if A.FishingSpot then
		local p = part(area, "FishingSpot", Vector3.one, CFrame.new(mid), Color3.new(1, 1, 1))
		p.Transparency = 1
		p:SetAttribute("Radius", A.FishingSpot.Radius)
		p:SetAttribute("BiteMult", A.FishingSpot.BiteMult)
		p:SetAttribute("Big", A.FishingSpot.Big)
		CollectionService:AddTag(p, "FishingSpot")
	end
	if A.Calm then
		disc(area, "CalmWater", mid, A.Calm.Radius, A.Calm.Color, 0.55, Enum.Material.Glass)
	end
	if A.Oil then
		disc(area, "OilWater", mid, A.Oil.Radius, A.Oil.Color, 0.45, Enum.Material.Foil)
	end
	if A.Buoys then
		for i, at in ring(mid, A.Buoys.Count, A.Buoys.Radius, seed + 1) do
			local c = A.Buoys.Colors[(i - 1) % #A.Buoys.Colors + 1]
			local b = part(area, "Buoy", Vector3.new(1.6, 1.6, 1.6), CFrame.new(at + Vector3.new(0, 0.3, 0)), c)
			b.Shape = Enum.PartType.Ball
			part(area, "BuoyTop", Vector3.new(0.3, 1.4, 0.3), CFrame.new(at + Vector3.new(0, 1.6, 0)), Color3.fromRGB(250, 250, 245))
		end
	end
	if A.Barrels then
		for _, at in ring(mid, A.Barrels.Count, A.Barrels.Radius, seed + 2) do
			local b = part(area, "WaterBarrel", Vector3.new(2.4, 2.2, 2.2), CFrame.new(at + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(40, 120, 200), Enum.Material.Plastic)
			b.Shape = Enum.PartType.Cylinder
			part(area, "BarrelBand", Vector3.new(0.3, 2.3, 2.3), CFrame.new(at + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(250, 250, 245)).Shape = Enum.PartType.Cylinder
		end
	end
	if A.Greens then
		local rng = Random.new(seed + 3)
		for _, at in ring(mid, A.Greens.Count, A.Greens.Radius, seed + 3) do
			local size = rng:NextNumber(2.5, 4.5)
			local pad = part(area, "LilyPad", Vector3.new(0.2, size, size), CFrame.new(at + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(90, 190, 80), Enum.Material.Grass)
			pad.Shape = Enum.PartType.Cylinder
			if rng:NextNumber() < 0.5 then
				local fl = part(area, "LilyFlower", Vector3.new(0.8, 0.8, 0.8), CFrame.new(at + Vector3.new(size * 0.15, 0.5, 0)), Color3.fromRGB(255, 160, 200))
				fl.Shape = Enum.PartType.Ball
			end
		end
	end
	if A.FloatCandles then
		for _, at in ring(mid, A.FloatCandles.Count, A.FloatCandles.Radius, seed + 4) do
			local c = Instance.new("Model")
			c.Name = "FloatCandle"
			local base = part(c, "Wax", Vector3.new(0.7, 1.4, 1.4), CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(250, 244, 225))
			base.Shape = Enum.PartType.Cylinder
			local flame = part(c, "Flame", Vector3.new(0.35, 0.6, 0.35), CFrame.new(at + Vector3.new(0, 1, 0)), Color3.fromRGB(255, 200, 110), Enum.Material.Neon)
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 190, 110)
			l.Range = 9
			l.Brightness = 1.4
			l.Shadows = false
			l.Parent = flame
			c.Parent = area
		end
	end
	if A.Wreck then
		local rng = Random.new(seed + 5)
		local colors = { Color3.fromRGB(90, 70, 52), Color3.fromRGB(70, 66, 60), Color3.fromRGB(120, 60, 40) }
		for i, at in ring(mid, A.Wreck.Count, A.Wreck.Radius, seed + 5) do
			local yaw = rng:NextNumber(0, math.pi * 2)
			local cf = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), yaw, rng:NextNumber(-0.15, 0.15))
			if i % 3 == 0 then
				part(area, "Crate", Vector3.new(2.6, 2, 2.6), cf, Color3.fromRGB(110, 80, 50), Enum.Material.WoodPlanks)
			elseif i % 3 == 1 then
				part(area, "Plank", Vector3.new(1.4, 0.4, rng:NextNumber(4, 7)), cf, colors[(i - 1) % #colors + 1], Enum.Material.WoodPlanks)
			else
				local t = part(area, "Tire", Vector3.new(0.8, 2.4, 2.4), cf * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(30, 30, 32))
				t.Shape = Enum.PartType.Cylinder
			end
		end
	end
	if A.Barricades then
		local P = Config.PALISADE
		for _, at in ring(mid, A.Barricades.Count, A.Barricades.Radius, seed + 6) do
			-- a short floating log wall, sharpened tips out, on two barrels: the same logs as a player's Palisade
			local face = CFrame.lookAt(at, Vector3.new(mid.X, at.Y, mid.Z))
			for k = -2, 2 do
				local h = 4.5 + (k % 2) * 0.6
				part(area, "Log", Vector3.new(P.LogWidth, h, P.LogWidth), face * CFrame.new(k * P.LogWidth, h / 2 + 0.4, 0), if k % 2 == 0 then P.Log else P.LogDark, Enum.Material.Wood)
			end
			part(area, "Beam", Vector3.new(P.LogWidth * 5.4, 0.6, 0.5), face * CFrame.new(0, 2.6, -0.8), P.Beam, Enum.Material.Wood)
			local drum = part(area, "Float", Vector3.new(P.LogWidth * 5.6, 1.4, 1.4), face * CFrame.new(0, 0.1, 0), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
			drum.Shape = Enum.PartType.Cylinder
		end
	end
	area.Parent = m.model
end

local function dayOf(raft: Model): number
	local owner = Players:GetPlayerByUserId(tonumber(raft:GetAttribute("OwnerUserId")) or 0)
	local d = owner and owner:GetAttribute("RunDay")
	return if typeof(d) == "number" then d else 1
end

-- Raider guards: the Raider Nest's own guards (MimicService.SpawnGuard); a dead one comes back at dawn.
local function fillGuards(m: Base)
	local G = m.cfg.Area and m.cfg.Area.Guards
	if not (G and m.alive) then
		return
	end
	local MimicService = require(Services:WaitForChild("MimicService")) :: any
	local alive = {}
	for _, g in m.guards do
		if g.Parent then
			table.insert(alive, g)
		end
	end
	m.guards = alive
	local mid = m.model:GetAttribute("Mid") :: Vector3?
	if not mid then
		return
	end
	for i = #alive + 1, G.Count do
		local a = i * 2.3
		local at = mid + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9)
		local ok, g = pcall(MimicService.SpawnGuard, m.model, at, 1, G.Leash, G.Windup)
		if ok and g then
			table.insert(m.guards, g)
		end
	end
end

local function grow(m: Base)
	local centre = centreOf(m.raft, m.cfg)
	if not centre then
		return
	end
	local day = dayOf(m.raft)
	local added = false
	for _, def in m.cfg.Rafts do
		if not m.built[def.Name] and day >= (def.Day or 1) then
			buildRaft(m, def, centre)
			added = true
		end
	end
	if added then
		rebuildTies(m)
		setNight(m, workspace:GetAttribute("IsNight") == true)
	end
end

local function clearOne(m: Base)
	m.alive = false
	if #m.guards > 0 then
		local MimicService = require(Services:WaitForChild("MimicService")) :: any
		for _, g in m.guards do
			pcall(MimicService.Remove, g)
		end
	end
	m.model:Destroy()
end

local function clear(raft: Instance)
	local set = bases[raft :: Model]
	if set then
		for _, m in set do
			clearOne(m)
		end
		bases[raft :: Model] = nil
	end
end

local function buildOne(raft: Model, kind: string): Base?
	local cfg = B[kind]
	local centre = cfg and centreOf(raft, cfg)
	if not centre then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = kind .. "_" .. raft.Name
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("NpcBase", kind)
	local mid = centre + Vector3.new(CELL / 2, 0, CELL / 2)
	model:SetAttribute("Mid", mid)
	-- the guards' home (MimicService reads OriginX/Y/Z and the owner's Act)
	model:SetAttribute("OriginX", mid.X)
	model:SetAttribute("OriginY", mid.Y)
	model:SetAttribute("OriginZ", mid.Z)
	model:SetAttribute("OwnerUserId", raft:GetAttribute("OwnerUserId"))
	local m: Base = { kind = kind, cfg = cfg, raft = raft, model = model, built = {}, lamps = {}, lights = {}, bulbs = {}, fires = {}, guards = {}, alive = true }
	model.Parent = folder
	buildArea(m, mid)
	grow(m)
	local snd = cfg.Music or cfg.Sound
	if snd then
		local speaker = part(model, "Speaker", Vector3.new(1, 1, 1), CFrame.new(mid + Vector3.new(0, 4, 0)), Color3.new(1, 1, 1))
		speaker.Transparency = 1
		local s = Instance.new("Sound")
		s.Name = kind .. "Sound"
		s.SoundId = snd.Id
		s.Volume = snd.Volume
		s.Looped = true
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = snd.Range
		s.Parent = speaker
		s:Play()
	end
	if cfg.Boats then
		for i = 1, cfg.Boats.Count do
			local boat = makeBoat(cfg.Boats.Colors[(i - 1) % #cfg.Boats.Colors + 1])
			drift(m, boat, mid, cfg.Boats.Radius + (i - 1) * 8, i * 2.4, if i % 2 == 0 then -1 else 1)
		end
	end
	if cfg.Moored then
		-- stolen boats tied to the base: still, a rope to the nearest raft corner
		for _, b in cfg.Moored do
			local boat = makeBoat(b[4])
			local at = mid + Vector3.new(b[1], -0.25, b[2])
			boat:PivotTo(CFrame.new(at) * CFrame.Angles(0, math.rad(b[3]), 0))
			boat.Parent = model
			local toward = Vector3.new(mid.X, SEA + 0.6, mid.Z)
			local from = at + Vector3.new(0, 0.6, 0)
			local tip = from + (toward - from).Unit * math.min(8, (toward - from).Magnitude)
			part(model, "BoatRope", Vector3.new(0.3, 0.3, (tip - from).Magnitude), CFrame.lookAt((from + tip) / 2, tip), cfg.Rope or ROPE, Enum.Material.Fabric)
		end
	end
	fillGuards(m)
	return m
end

local function build(raft: Model)
	clear(raft)
	if not raft.Parent then
		return
	end
	local set = {}
	bases[raft] = set
	for _, kind in kinds() do
		local ok, m = pcall(buildOne, raft, kind)
		if ok and m then
			set[kind] = m
		elseif not ok then
			warn("[NpcBase]", kind, m)
		end
	end
end

function NpcBaseService.Init()
	folder = Instance.new("Folder")
	folder.Name = "NpcBases"
	folder.Parent = workspace
end

function NpcBaseService.Start()
	if not (B and B.Enabled) then
		return
	end
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(2, function()
			if raft.Parent then
				build(raft)
			end
		end)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			task.delay(1, function()
				if raft.Parent then
					build(raft)
				end
			end)
		end)
	end
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
	rafts.ChildAdded:Connect(onRaft)
	rafts.ChildRemoved:Connect(clear)
	workspace:GetAttributeChangedSignal("IsNight"):Connect(function()
		local night = workspace:GetAttribute("IsNight") == true
		for _, set in bases do
			for _, m in set do
				setNight(m, night)
				if not night then
					fillGuards(m)
				end
			end
		end
	end)
	task.spawn(function() -- the bases grow over a run
		while true do
			task.wait(10)
			for _, set in bases do
				for _, m in set do
					grow(m)
				end
			end
		end
	end)
end

return NpcBaseService
