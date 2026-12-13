--!strict
-- NpcBaseService: NPC bases built from the player build pieces (Config.NPC_BASES; brother A 2026-12-13: "NPCs are able
-- to have like complete bases made out of the same things that we are able to make ... they basically made the biome
-- change in that location").
--
-- First base: the traders' floating market beside the Mall in every crew's town. Small rafts tied with rope, built with
-- RaftService.BuildPieceOn (the same floors, upper deck, chair, planter, palm as a player's raft) and the Rain Catcher's
-- machine look. The area round it changes: lanterns and string lights at night, soft music, two rowboats drifting round
-- it. The market grows over a run (each raft's Day). Pearl stands at her stall (GoalTalkService asks SpotFor).
--
--   NpcBaseService.SpotFor(raft, personName) -> Vector3?   -- deck top where that person stands, or nil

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
local M = B and B.Market
local CELL = Config.RAFT_CELL_SIZE
local ROPE = Color3.fromRGB(214, 190, 140)

local NpcBaseService = {}

local folder: Folder
type Market = { model: Model, built: { [string]: Model }, lamps: { BasePart }, lights: { Light }, bulbs: { BasePart }, boats: { Model }, alive: boolean }
local markets: { [Model]: Market } = {}
local radiusCache: { [string]: number } = {}

local function placeRadius(name: string): number
	local r = radiusCache[name]
	if r then
		return r
	end
	local entry = Places.Get(name)
	local ok, got = pcall(function()
		return if entry then Places.Radius(entry) else 0
	end)
	r = if ok and typeof(got) == "number" and got > 1 then got else M.FallbackRadius
	radiusCache[name] = r
	return r
end

-- The market's middle in a crew's town: beside its place, on the town-facing side, turned a little round it.
local function centreOf(raft: Model): Vector3?
	local town = Places.TownOf(raft)
	local entry = Places.Get(M.Place)
	if not (town and entry) then
		return nil
	end
	local place = town + Places.Offset(entry.Bearing, entry.Distance)
	local out = Places.Offset((entry.Bearing + 180 + M.Turn) % 360, placeRadius(M.Place) + M.Gap)
	local c = place + out
	return Vector3.new(math.floor(c.X + 0.5), Config.RAFT_DECK_Y, math.floor(c.Z + 0.5))
end

local function sign(n: number): number
	return if n > 0 then 1 elseif n < 0 then -1 else 0
end

local function originOf(centre: Vector3, at: { number }): Vector3
	return centre + Vector3.new(at[1] * CELL + sign(at[1]) * M.RaftGap, 0, at[2] * CELL + sign(at[2]) * M.RaftGap)
end

local function raftDef(name: string): any
	for _, r in M.Rafts do
		if r.Name == name then
			return r
		end
	end
	return nil
end

function NpcBaseService.SpotFor(raft: Model, personName: string): Vector3?
	if not (B and B.Enabled and M) then
		return nil
	end
	local who = M.People[personName]
	local def = who and raftDef(who.Raft)
	local centre = centreOf(raft)
	if not (def and centre) then
		return nil
	end
	local o = originOf(centre, def.At)
	return o + Vector3.new(who.Cell[1] * CELL, Config.RAFT_PIECE_THICKNESS / 2, who.Cell[2] * CELL)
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

-- The player's lantern look (LightView makeTorch "Lantern"): a dark pole, a glowing lamp, a cap.
local function addLantern(m: Market, piece: BasePart)
	local top = piece.Position + Vector3.new(0, piece.Size.Y / 2, 0)
	local base = top + Vector3.new(-(piece.Size.X / 2 - 1.6), 0, -(piece.Size.Z / 2 - 1.6))
	local f = Instance.new("Model")
	f.Name = "Lantern"
	part(f, "Pole", Vector3.new(0.5, 6, 0.5), CFrame.new(base + Vector3.new(0, 3, 0)), Color3.fromRGB(70, 70, 76), Enum.Material.Metal)
	local lamp = part(f, "Lamp", Vector3.new(1.4, 1.8, 1.4), CFrame.new(base + Vector3.new(0, 6.6, 0)), M.Lantern.Light, Enum.Material.Neon)
	lamp.Transparency = 0.15
	part(f, "Cap", Vector3.new(1.8, 0.35, 1.8), CFrame.new(base + Vector3.new(0, 7.6, 0)), Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = M.Lantern.Light
	light.Range = M.Lantern.Range
	light.Brightness = M.Lantern.Brightness
	light.Shadows = false
	light.Parent = lamp
	f.Parent = piece
	table.insert(m.lamps, lamp)
	table.insert(m.lights, light)
end

local function setNight(m: Market, night: boolean)
	for _, lamp in m.lamps do
		lamp.Material = if night then Enum.Material.Neon else Enum.Material.Glass
		lamp.Transparency = if night then 0.15 else 0.35
	end
	for _, l in m.lights do
		l.Enabled = night
	end
	for _, b in m.bulbs do
		b.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
		b.Transparency = if night then 0 else 0.25
	end
end

local function buildRaft(m: Market, def: any, centre: Vector3)
	local raftModel = Instance.new("Model")
	raftModel.Name = def.Name
	local o = originOf(centre, def.At)
	raftModel:SetAttribute("OriginX", o.X)
	raftModel:SetAttribute("OriginY", o.Y)
	raftModel:SetAttribute("OriginZ", o.Z)
	raftModel:SetAttribute("NpcBase", "Market")
	local machines = {}
	local lanterns = {}
	for _, p in def.Pieces do
		local kind = p[3]
		local info = if kind ~= "" then (Config.FLOOR_ADDONS :: any)[kind] else nil
		local piece = RaftService.BuildPieceOn(raftModel, p[1], p[2], "Foundation", if info then kind else nil)
		if info and info.Machine then
			table.insert(machines, { piece, info.Machine })
		elseif kind == "Lantern" then
			table.insert(lanterns, piece)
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
	end
	for _, piece in lanterns do
		addLantern(m, piece)
	end
	raftModel.Parent = m.model
	m.built[def.Name] = raftModel
end

-- Rope ties across the gaps between rafts, and string lights from lantern to lantern.
local function rebuildTies(m: Market)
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
	local y = Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2 + 0.15
	for i, a in cells do
		for j = i + 1, #cells do
			local b = cells[j]
			local d = b.pos - a.pos
			if a.raft ~= b.raft and math.abs(d.Magnitude - (CELL + M.RaftGap)) < 0.6 then
				local mid = (a.pos + b.pos) / 2
				local dir = d.Unit
				local side = Vector3.new(-dir.Z, 0, dir.X)
				for _, s in { -3.5, 3.5 } do
					local at = Vector3.new(mid.X, y, mid.Z) + side * s
					part(ties, "Rope", Vector3.new(0.35, 0.35, M.RaftGap + 2.4), CFrame.lookAt(at, at + dir), ROPE, Enum.Material.Fabric)
				end
			end
		end
	end
	-- string lights: each lantern to the next one
	local tops: { Vector3 } = {}
	for _, lamp in m.lamps do
		if lamp.Parent then
			table.insert(tops, lamp.Position + Vector3.new(0, 0.7, 0))
		end
	end
	local n = M.Bulbs.PerString
	local colors = M.Bulbs.Colors
	for i = 1, #tops - 1 do
		local a, b = tops[i], tops[i + 1]
		if (b - a).Magnitude < 45 then
			local prev = a
			for k = 1, n + 1 do
				local t = k / (n + 1)
				local pt = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * M.Bulbs.Sag, 0)
				local len = (pt - prev).Magnitude
				part(ties, "Wire", Vector3.new(0.12, 0.12, len), CFrame.lookAt((prev + pt) / 2, pt), Color3.fromRGB(50, 50, 55))
				if k <= n then
					local bulb = part(ties, "Bulb", Vector3.one * (M.Bulbs.Size or 0.6), CFrame.new(pt - Vector3.new(0, 0.3, 0)), colors[(k - 1) % #colors + 1], Enum.Material.Neon)
					bulb.Shape = Enum.PartType.Ball
					table.insert(m.bulbs, bulb)
				end
				prev = pt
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

local function drift(m: Market, boat: Model, centre: Vector3, radius: number, phase: number, dirSign: number)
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
			local tw = TweenService:Create(value, TweenInfo.new(M.Boats.Lap / steps, Enum.EasingStyle.Linear), { Value = CFrame.lookAt(a, b) })
			tw:Play()
			tw.Completed:Wait()
			k += 1
		end
	end)
end

local function dayOf(raft: Model): number
	local owner = Players:GetPlayerByUserId(tonumber(raft:GetAttribute("OwnerUserId")) or 0)
	local d = owner and owner:GetAttribute("RunDay")
	return if typeof(d) == "number" then d else 1
end

local function grow(raft: Model)
	local m = markets[raft]
	local centre = centreOf(raft)
	if not (m and centre) then
		return
	end
	local day = dayOf(raft)
	local added = false
	for _, def in M.Rafts do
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

local function clear(raft: Instance)
	local m = markets[raft :: Model]
	if m then
		m.alive = false
		m.model:Destroy()
		markets[raft :: Model] = nil
	end
end

local function build(raft: Model)
	clear(raft)
	local centre = centreOf(raft)
	if not centre or not raft.Parent then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Market_" .. raft.Name
	model:SetAttribute("RaftName", raft.Name)
	local m: Market = { model = model, built = {}, lamps = {}, lights = {}, bulbs = {}, boats = {}, alive = true }
	markets[raft] = m
	model.Parent = folder
	grow(raft)
	-- soft music from the stall
	local speaker = part(model, "Speaker", Vector3.new(1, 1, 1), CFrame.new(centre + Vector3.new(CELL / 2, 4, CELL / 2)), Color3.new(1, 1, 1))
	speaker.Transparency = 1
	local s = Instance.new("Sound")
	s.Name = "MarketMusic"
	s.SoundId = M.Music.Id
	s.Volume = M.Music.Volume
	s.Looped = true
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = M.Music.Range
	s.Parent = speaker
	s:Play()
	-- small boat traffic
	local mid = centre + Vector3.new(CELL / 2, 0, CELL / 2)
	for i = 1, M.Boats.Count do
		local boat = makeBoat(M.Boats.Colors[(i - 1) % #M.Boats.Colors + 1])
		drift(m, boat, mid, M.Boats.Radius + (i - 1) * 8, i * 2.4, if i % 2 == 0 then -1 else 1)
	end
end

function NpcBaseService.Init()
	folder = Instance.new("Folder")
	folder.Name = "NpcBases"
	folder.Parent = workspace
end

function NpcBaseService.Start()
	if not (B and B.Enabled and M) then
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
		for _, m in markets do
			setNight(m, night)
		end
	end)
	task.spawn(function() -- the market grows over a run
		while true do
			task.wait(10)
			for raft in markets do
				grow(raft)
			end
		end
	end)
end

return NpcBaseService
