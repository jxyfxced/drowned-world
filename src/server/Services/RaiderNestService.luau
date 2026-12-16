--!strict
-- Raider Nest (A-AI 2026-12-11; story.md "The raider nests"; tunables Config.RAIDER_NEST).
-- Brother A: "everything you missed like this relay": places that APPEAR because something happened.
--
-- The morning after a crew's raider night (MimicService sets Player attribute "RaidNight"; win or lose), a nest
-- appears in the emptiest stretch of sea round that crew's raft: a half-sunk fishing boat, a plank deck the raiders
-- lashed to it, their boats tied all round, a burning drum with a tall smoke column and a red flag (seen from far),
-- a map pin (tag MapPin, Minimap.client) and a chest. Guards = MimicService.SpawnGuard raiders (no new enemy kind).
-- The chest holds what the raiders got away with that night (MimicService.LootStolen) plus a fair stash. Beat every
-- guard, hold the chest prompt: the crew near it gets the stash, the opener gets the stolen things back, and the nest
-- sinks with a big splash. The next nest is harder (more, tougher guards). One nest per crew: an unvisited one stays
-- until the next raider night replaces it (its stolen things move to the new chest). Every BigEvery-th nest is BIG:
-- four decks round an empty middle, the "NestHeart", left for a boss (Old Toot) that a later step adds.
--
-- The evening before a raider night (WarnBefore seconds before dusk) the crew gets Remotes.RaiderNest
-- ("Warn", point): a far horn, an edge icon and a short camera glance at raider lights flickering at `point` on the
-- horizon. The raider boats then come from that side (raft attribute "RaidAngle", read by MimicService): toward the
-- nest the crew already has, else toward the spot where the next nest will appear.
--
-- World: workspace.RaiderNests, one Model "RaiderNest" per crew, tag "RaiderNest", attributes RaftName, Big, Level,
-- Guards (alive), Opened, Held, SinkAt (server time; clients sink it), OriginX/Y/Z (= its centre; guards' home).
-- Parts the client moves: attribute Bob (boats, buoys, ropes: phase), Wave + Pivot (flag strips). Part "Marker" (tag
-- MapPin, attributes Icon, RaftName) sits over the flag. Model "Chest" (part "Base" has the prompt, "Lid").
-- Remotes.RaiderNest server -> client: ("Warn", point) | ("Loot", { {item, amount} }, at) | ("Sink", at)
--
-- Boss hook (big nests): Model "NestHeart" in the nest, tag "NestHeart", attributes Boss = "OldToot", RaftName;
-- PrimaryPart "Spot" = the empty middle at the sea line. Server API:
--   RaiderNestService.NestAppeared  -- signal (raft, nest: Model, heart: Model?)  heart only on a big nest
--   RaiderNestService.NestCleared   -- signal (raft, nest: Model)  the chest was opened (it sinks next)
--   RaiderNestService.HeartOf(raft): Model?        -- the NestHeart of the crew's nest, if it is a big one
--   RaiderNestService.NestOf(raft): Model?
--   RaiderNestService.HoldChest(raft, hold)        -- a boss lives: the chest stays locked until hold = false
--   RaiderNestService.Spawn(raft, big?): Model?    -- a nest now (tests, Studio debug hook)

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LookRetry = require(Shared:WaitForChild("LookRetry"))
local Places = require(Shared:WaitForChild("Places"))
local RaidDays = require(Shared:WaitForChild("RaidDays"))
local WaterLook = require(Shared:WaitForChild("WaterLook"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local MimicService = require(script.Parent:WaitForChild("MimicService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService"))

local C = Config.RAIDER_NEST

type Loot = { item: string, amount: number }
type Nest = {
	raft: Model,
	model: Model,
	center: Vector3,
	big: boolean,
	guards: { Model },
	stolen: { Loot },
	chestBase: BasePart,
	lid: BasePart,
	prompt: ProximityPrompt,
	heart: Model?,
	opened: boolean,
	held: boolean,
	gone: boolean,
}

local RaiderNestService = {}

local appearedEvent = Instance.new("BindableEvent")
RaiderNestService.NestAppeared = appearedEvent.Event
local clearedEvent = Instance.new("BindableEvent")
RaiderNestService.NestCleared = clearedEvent.Event

local folder: Folder
local remote: RemoteEvent
local nests: { [Model]: Nest } = {} -- by crew raft
local stolenBy: { [Model]: { Loot } } = {} -- taken on this raft since its last nest
local made: { [Model]: number } = {}
-- Nests made this run, also kept as the saved raft attribute "NestsMade" (ResumeService keeps raft attributes), so
-- "Old Toot in every 3rd nest" (BigEvery) still counts right after a rejoin.
local function madeCount(raft: Model): number
	local saved = raft:GetAttribute("NestsMade")
	return math.max(made[raft] or 0, if typeof(saved) == "number" then saved else 0)
end
local cleared: { [Model]: number } = {}
local raidRafts: { [Model]: boolean } = {} -- had a raider night that is not over yet
local planned: { [Model]: Vector3 } = {} -- where the next nest goes (picked at the evening warning)
local rng = Random.new()

local SEA = Config.RAFT_DECK_Y
local DECK_TOP = Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2
local NEST_RADIUS = 34 -- rough size of a small nest; a big one is ~50

local WOOD = Color3.fromRGB(150, 108, 66)
local WOOD_DARK = Color3.fromRGB(112, 78, 48)
local RAIDER_RED = Color3.fromRGB(200, 40, 40)
local ROPE = Color3.fromRGB(205, 180, 120)
local GOLD = Color3.fromRGB(255, 200, 60)

-- Helpers ----------------------------------------------------------------------------------------------------------

local function coreOf(raft: Model): Vector3?
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) == "number" and typeof(z) == "number" then
		return Vector3.new(x, 0, z)
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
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

-- The crew's own day (same rule as MimicService: the highest RunDay aboard).
local function crewDay(raft: Model): number
	local best = 0
	for _, p in crewOf(raft) do
		local d = p:GetAttribute("RunDay")
		if typeof(d) == "number" and d > best then
			best = d
		end
	end
	return if best > 0 then best else (workspace:GetAttribute("ServerDay") :: number?) or 1
end

local function actOf(raft: Model): number
	local userId = raft:GetAttribute("OwnerUserId")
	local owner = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	local act = owner and owner:GetAttribute("Act")
	if typeof(act) == "number" and act == act and act >= 1 then
		return math.floor(act)
	end
	return 1
end

local function log(raft: Model, text: string)
	for _, p in crewOf(raft) do
		ShipsLogService.AddEntry(p, text)
	end
end

-- Studio AI meshes already in the game (docs/assets.md), loaded once; false = failed (part fallback).
local meshCache: { [string]: MeshPart | false } = {}
local function mesh(id: string, texture: string?): MeshPart?
	local key = id .. "|" .. (texture or "")
	local hit = meshCache[key]
	if hit == nil then
		local ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(id), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and result then
			local m = result :: MeshPart
			if texture then
				m.TextureID = texture
			end
			meshCache[key] = m
			hit = m
		else
			meshCache[key] = false
			hit = false
			LookRetry.Later("Nest" .. key, function() -- try again later (a new asset can still be processing)
				if meshCache[key] == false then
					meshCache[key] = nil
				end
			end)
		end
	end
	if hit then
		return (hit :: MeshPart):Clone()
	end
	return nil
end

-- Builder ----------------------------------------------------------------------------------------------------------

type Builder = { model: Model, cf: CFrame }

local function part(b: Builder, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = b.cf * at
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	p.CastShadow = collide == true or size.Magnitude > 12
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = b.model
	return p
end

-- A mesh scaled so its longest side is `long`, or nil when it didn't load.
local function meshAt(b: Builder, name: string, id: string, texture: string?, long: number, at: CFrame): MeshPart?
	local m = mesh(id, texture)
	if not m then
		return nil
	end
	local s = m.Size
	m.Size = s * (long / math.max(s.X, s.Y, s.Z, 0.01))
	m.Name = name
	m.Anchored = true
	m.CanCollide = false
	m.CanTouch = false
	m.CanQuery = false
	m.CFrame = b.cf * at
	m.Parent = b.model
	return m
end

-- A rope between two local points (it bobs with the boat it holds: phase `bob`).
local function rope(b: Builder, a: Vector3, z: Vector3, bob: number?)
	local mid = (a + z) / 2
	local len = (z - a).Magnitude
	if len < 0.1 then
		return
	end
	local p = part(b, "Rope", Vector3.new(0.25, 0.25, len), CFrame.lookAt(mid, z), ROPE, Enum.Material.Fabric)
	if bob then
		p:SetAttribute("Bob", bob)
		p:SetAttribute("BobAmp", 0.5)
	end
end

-- A plank deck the raiders lashed together: strips of two woods, a few barrel floats under the edges.
local function deck(b: Builder, at: Vector3, w: number, d: number)
	local strips = math.max(2, math.floor(d / 2.6))
	local sw = d / strips
	for i = 0, strips - 1 do
		local z = at.Z - d / 2 + sw * (i + 0.5)
		local jig = rng:NextNumber(-0.6, 0.6)
		part(
			b,
			"Deck",
			Vector3.new(w + jig, Config.RAFT_PIECE_THICKNESS, sw - 0.12),
			CFrame.new(at.X + jig / 2, SEA, z) * CFrame.Angles(0, math.rad(rng:NextNumber(-1.5, 1.5)), 0),
			if i % 2 == 0 then WOOD else WOOD_DARK,
			Enum.Material.WoodPlanks,
			true
		)
	end
	for _, c in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		local p = Vector3.new(at.X + c.X * (w / 2 - 1.2), SEA - 0.9, at.Z + c.Z * (d / 2 - 1.2))
		local barrel = meshAt(b, "Float", "rbxassetid://122071241721029", "rbxassetid://99560809295538", 3.4, CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)))
		if not barrel then
			local f = part(b, "Float", Vector3.new(3.2, 2.4, 2.4), CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 110, 210), Enum.Material.SmoothPlastic)
			f.Shape = Enum.PartType.Cylinder
		end
	end
end

local function post(b: Builder, at: Vector3, h: number): Vector3
	part(b, "Post", Vector3.new(0.8, h, 0.8), CFrame.new(at.X, SEA + h / 2, at.Z), WOOD_DARK, Enum.Material.Wood)
	return Vector3.new(at.X, SEA + h - 0.6, at.Z)
end

-- A raider boat tied to `tie` (a post top), floating at `at` facing `yaw` degrees.
local function boat(b: Builder, at: Vector3, yaw: number, tie: Vector3)
	local phase = rng:NextNumber(0, 6.28)
	local cf = CFrame.new(at.X, SEA + 0.3, at.Z) * CFrame.Angles(0, math.rad(yaw), 0)
	local look = Config.BOAT_LOOK
	local hull: BasePart? = meshAt(b, "Boat", look.Mesh, look.Texture, 10, cf)
	if not hull then
		hull = part(b, "Boat", Vector3.new(4.6, 1.6, 10), cf, Color3.fromRGB(58, 48, 44), Enum.Material.WoodPlanks)
		local rim = part(b, "Boat", Vector3.new(5, 0.5, 10.4), cf * CFrame.new(0, 0.9, 0), RAIDER_RED, Enum.Material.Wood)
		rim:SetAttribute("Bob", phase)
	end
	if hull then
		hull:SetAttribute("Bob", phase)
	end
	-- every raider boat flies a little red rag on a stick: you know whose boat it is
	local stick = part(b, "Boat", Vector3.new(0.2, 3.2, 0.2), cf * CFrame.new(0, 2, 3.4), WOOD_DARK, Enum.Material.Wood)
	stick:SetAttribute("Bob", phase)
	local rag = part(b, "Boat", Vector3.new(0.1, 1.1, 1.6), cf * CFrame.new(0, 3, 4.2), RAIDER_RED, Enum.Material.Fabric)
	rag:SetAttribute("Bob", phase)
	-- tied by the bow
	local bow = (cf * CFrame.new(0, 0.6, -4.6)).Position
	rope(b, bow, tie, phase)
end

-- The raiders' flag: a tall pole and a red flag with a white toothy grin (the mimic mouth), in strips that wave.
local function flag(b: Builder, base: Vector3, h: number): Vector3
	part(b, "Mast", Vector3.new(0.9, h, 0.9), CFrame.new(base.X, base.Y + h / 2, base.Z), Color3.fromRGB(90, 64, 40), Enum.Material.Wood)
	local top = Vector3.new(base.X, base.Y + h, base.Z)
	local pivot = (b.cf * CFrame.new(top)).Position
	local strips = 4
	local fw, fh = 9, 5.6
	for i = 1, strips do
		local k = i / strips
		local x = base.X + 0.4 + fw * (i - 0.5) / strips
		local s = part(b, "Flag", Vector3.new(fw / strips + 0.05, fh, 0.15), CFrame.new(x, top.Y - fh / 2 - 0.4, base.Z), RAIDER_RED, Enum.Material.Fabric)
		s:SetAttribute("Wave", k)
		s:SetAttribute("Pivot", pivot)
		-- the grin: a white tooth on each strip, and two eyes on the middle ones
		local tooth = part(b, "Flag", Vector3.new(0.9, 1.1, 0.2), CFrame.new(x, top.Y - fh / 2 - 1.4, base.Z) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(250, 248, 235), Enum.Material.SmoothPlastic)
		tooth:SetAttribute("Wave", k)
		tooth:SetAttribute("Pivot", pivot)
		if i == 2 or i == 3 then
			local eye = part(b, "Flag", Vector3.new(0.9, 0.9, 0.2), CFrame.new(x, top.Y - 1.9, base.Z), Color3.fromRGB(255, 230, 80), Enum.Material.Neon)
			eye:SetAttribute("Wave", k)
			eye:SetAttribute("Pivot", pivot)
		end
	end
	return top
end

-- A burning oil drum: the fire, the light and the tall dark smoke column you see from far away.
local function smokeDrum(b: Builder, at: Vector3)
	local drum = part(b, "Drum", Vector3.new(2.8, 2.2, 2.2), CFrame.new(at.X, DECK_TOP + 1.4, at.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 70, 76), Enum.Material.CorrodedMetal)
	drum.Shape = Enum.PartType.Cylinder
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 9
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = drum
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 60)
	light.Range = 22
	light.Brightness = 2
	light.Parent = drum
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 66, 64), Color3.fromRGB(140, 136, 132))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 22) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(10, 13)
	smoke.Speed = NumberRange.new(7, 9)
	smoke.Acceleration = Vector3.new(1.2, 0.4, 0)
	smoke.SpreadAngle = Vector2.new(6, 6)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-12, 12)
	smoke.LightInfluence = 0.6
	smoke.Rate = 5
	smoke.EmissionDirection = Enum.NormalId.Top
	local from = part(b, "SmokeFrom", Vector3.new(1, 1, 1), CFrame.new(at.X, DECK_TOP + 3, at.Z), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic)
	from.Transparency = 1
	smoke.Parent = from
end

-- The chest: wood with gold bands, a lid that lifts, a hold prompt (enabled once the guards are beaten).
local function chest(b: Builder, at: Vector3, yaw: number): (Model, BasePart, BasePart, ProximityPrompt)
	local cm = Instance.new("Model")
	cm.Name = "Chest"
	cm.Parent = b.model
	local cb: Builder = { model = cm, cf = b.cf * CFrame.new(at.X, DECK_TOP, at.Z) * CFrame.Angles(0, math.rad(yaw), 0) }
	local base = part(cb, "Base", Vector3.new(4.4, 2.4, 3), CFrame.new(0, 1.2, 0), Color3.fromRGB(150, 90, 45), Enum.Material.WoodPlanks, true)
	for _, x in { -1.5, 1.5 } do
		part(cb, "Band", Vector3.new(0.4, 2.5, 3.1), CFrame.new(x, 1.2, 0), GOLD, Enum.Material.Metal)
	end
	local lid = part(cb, "Lid", Vector3.new(4.5, 1, 3.1), CFrame.new(0, 2.9, 0), Color3.fromRGB(165, 100, 50), Enum.Material.WoodPlanks)
	part(cb, "Lock", Vector3.new(0.8, 1, 0.3), CFrame.new(0, 2.3, -1.6), GOLD, Enum.Material.Metal)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = ""
	prompt.HoldDuration = C.OpenHold
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Enabled = false
	prompt.Parent = base
	return cm, base, lid, prompt
end

-- The heap of stolen stuff by the chest (look only).
local function heap(b: Builder, at: Vector3)
	local crate = meshAt(b, "Heap", "rbxassetid://91416495125237", "rbxassetid://136060734039313", 3, CFrame.new(at.X, DECK_TOP + 1.2, at.Z) * CFrame.Angles(0, math.rad(20), 0))
	if not crate then
		part(b, "Heap", Vector3.new(2.6, 2.4, 2.6), CFrame.new(at.X, DECK_TOP + 1.2, at.Z), Color3.fromRGB(196, 140, 80), Enum.Material.WoodPlanks)
	end
	local barrel = meshAt(b, "Heap", "rbxassetid://122071241721029", "rbxassetid://99560809295538", 3, CFrame.new(at.X + 2.6, DECK_TOP + 1.5, at.Z + 1))
	if not barrel then
		local f = part(b, "Heap", Vector3.new(2.6, 2, 2), CFrame.new(at.X + 2.6, DECK_TOP + 1.3, at.Z + 1) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 110, 210), Enum.Material.SmoothPlastic)
		f.Shape = Enum.PartType.Cylinder
	end
	part(b, "Heap", Vector3.new(3.4, 0.4, 0.8), CFrame.new(at.X - 1, DECK_TOP + 0.2, at.Z + 2) * CFrame.Angles(0, math.rad(35), 0), WOOD, Enum.Material.WoodPlanks)
end

-- The half-sunk fishing boat the raiders took over (Studio AI KitBoat mesh; parts if it doesn't load).
local function wreck(b: Builder, at: Vector3, yaw: number)
	local cf = CFrame.new(at.X, SEA + 4, at.Z) * CFrame.Angles(0, math.rad(yaw), 0)
	local m = meshAt(b, "Wreck", "rbxassetid://122560026834133", "rbxassetid://103047826687415", 30, cf)
	if m then
		m.CFrame = b.cf * CFrame.new(at.X, SEA + m.Size.Y * 0.18, at.Z) * CFrame.Angles(0, math.rad(yaw), 0)
		m.CastShadow = true
		return
	end
	local tilt = cf * CFrame.Angles(math.rad(14), 0, math.rad(-10))
	part(b, "Wreck", Vector3.new(9, 6, 24), tilt * CFrame.new(0, -1, 0), Color3.fromRGB(240, 240, 236), Enum.Material.SmoothPlastic)
	part(b, "Wreck", Vector3.new(9.2, 1, 24.2), tilt * CFrame.new(0, 1.6, 0), Color3.fromRGB(210, 50, 50), Enum.Material.SmoothPlastic)
	part(b, "Wreck", Vector3.new(6, 5, 7), tilt * CFrame.new(0, 4.5, 3), Color3.fromRGB(60, 120, 210), Enum.Material.SmoothPlastic)
end

-- The empty middle of a big nest, kept for a boss (Old Toot): a ring of red buoys on a floating rope.
local function heartRing(b: Builder, raft: Model): Model
	local hm = Instance.new("Model")
	hm.Name = "NestHeart"
	hm:SetAttribute("Boss", "OldToot")
	hm:SetAttribute("RaftName", raft.Name)
	hm.Parent = b.model
	local hb: Builder = { model = hm, cf = b.cf }
	local spot = part(hb, "Spot", Vector3.new(4, 1, 4), CFrame.new(0, SEA, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	spot.Transparency = 1
	hm.PrimaryPart = spot
	CollectionService:AddTag(hm, "NestHeart")
	local n, r = 10, 15
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local a2 = (i + 1) / n * math.pi * 2
		local p = Vector3.new(math.cos(a) * r, SEA + 0.4, math.sin(a) * r)
		local q = Vector3.new(math.cos(a2) * r, SEA + 0.4, math.sin(a2) * r)
		local buoy = part(hb, "Buoy", Vector3.new(1.6, 1.6, 1.6), CFrame.new(p), if i % 2 == 0 then RAIDER_RED else Color3.fromRGB(250, 248, 235), Enum.Material.SmoothPlastic)
		buoy.Shape = Enum.PartType.Ball
		buoy:SetAttribute("Bob", i * 0.7)
		rope(hb, p, q, i * 0.7)
	end
	return hm
end

-- One nest, built round `center`, its front (the chest side) facing the crew raft.
local function build(raft: Model, center: Vector3, big: boolean, level: number): (Model, { Vector3 }, BasePart, BasePart, ProximityPrompt, Model?)
	local model = Instance.new("Model")
	model.Name = "RaiderNest"
	local core = coreOf(raft) or center
	-- local Y = world Y (heights below are given from the world sea line)
	local here = Vector3.new(center.X, 0, center.Z)
	local toward = Vector3.new(core.X, 0, core.Z)
	local cf = if (flat(toward) - flat(here)).Magnitude > 1 then CFrame.lookAt(here, toward) else CFrame.new(here)
	local b: Builder = { model = model, cf = cf }
	local posts: { Vector3 } = {} -- for guards (local)
	local chestAt: Vector3
	local heart: Model? = nil
	local markerTop: Vector3
	if not big then
		-- the deck in front (toward the raft), the wreck behind it, boats round the sides
		deck(b, Vector3.new(0, 0, -6), 22, 18)
		wreck(b, Vector3.new(2, 0, 13), 80)
		local p1 = post(b, Vector3.new(-10.5, 0, -14.5), 4.5)
		local p2 = post(b, Vector3.new(10.5, 0, -14.5), 4.5)
		local p3 = post(b, Vector3.new(-10.5, 0, 2.5), 4.5)
		local p4 = post(b, Vector3.new(10.5, 0, 2.5), 4.5)
		rope(b, p1, p3)
		rope(b, p2, p4)
		boat(b, Vector3.new(-17, 0, -8), 12, p1)
		boat(b, Vector3.new(17, 0, -4), -15, p2)
		boat(b, Vector3.new(-15, 0, 8), 160, p3)
		markerTop = flag(b, Vector3.new(-7, DECK_TOP, 0), 26)
		smokeDrum(b, Vector3.new(7, 0, -1))
		chestAt = Vector3.new(0, 0, -9)
		heap(b, Vector3.new(4.5, 0, -10))
		posts = { Vector3.new(-6, 0, -12), Vector3.new(6, 0, -4), Vector3.new(-4, 0, -3), Vector3.new(7, 0, -13), Vector3.new(-8, 0, -7), Vector3.new(2, 0, -2), Vector3.new(0, 0, -14) }
	else
		-- four decks round the empty heart, joined by plank walks; the wreck behind, more boats
		heart = heartRing(b, raft)
		local d = 25
		local spots = { Vector3.new(0, 0, -d), Vector3.new(d, 0, 0), Vector3.new(0, 0, d), Vector3.new(-d, 0, 0) }
		for i, s in spots do
			deck(b, s, if i % 2 == 1 then 18 else 13, if i % 2 == 1 then 13 else 18)
		end
		for i = 1, 4 do
			local a, z = spots[i], spots[i % 4 + 1]
			local mid = (a + z) / 2 * 1.08
			local len = (z - a).Magnitude - 14
			part(b, "Walk", Vector3.new(3.2, Config.RAFT_PIECE_THICKNESS, len), CFrame.lookAt(Vector3.new(mid.X, SEA, mid.Z), Vector3.new(z.X, SEA, z.Z)), WOOD, Enum.Material.WoodPlanks, true)
		end
		wreck(b, Vector3.new(4, 0, 48), 75)
		local ties = {
			post(b, Vector3.new(-8, 0, -32), 4.5),
			post(b, Vector3.new(32, 0, -5), 4.5),
			post(b, Vector3.new(8, 0, 32), 4.5),
			post(b, Vector3.new(-32, 0, 5), 4.5),
			post(b, Vector3.new(8, 0, -32), 4.5),
		}
		boat(b, Vector3.new(-16, 0, -38), 20, ties[1])
		boat(b, Vector3.new(40, 0, -10), -10, ties[2])
		boat(b, Vector3.new(16, 0, 39), 200, ties[3])
		boat(b, Vector3.new(-40, 0, 10), 170, ties[4])
		boat(b, Vector3.new(16, 0, -39), -25, ties[5])
		markerTop = flag(b, Vector3.new(-26, DECK_TOP, -3), 30)
		flag(b, Vector3.new(26, DECK_TOP, 3), 22)
		smokeDrum(b, Vector3.new(4, 0, 25))
		smokeDrum(b, Vector3.new(-5, 0, -24))
		chestAt = Vector3.new(4, 0, -27)
		heap(b, Vector3.new(-6, 0, -28))
		posts = {
			Vector3.new(-4, 0, -22), Vector3.new(22, 0, -3), Vector3.new(-22, 0, 3), Vector3.new(3, 0, 22),
			Vector3.new(6, 0, -30), Vector3.new(-25, 0, -2), Vector3.new(24, 0, -5), Vector3.new(-3, 0, 28), Vector3.new(0, 0, -26),
		}
	end
	local _, base, lid, prompt = chest(b, chestAt, 0)
	-- the pin over the flag: the far-off marker (RaiderNest.client floats an icon here) and the map pin
	local marker = part(b, "Marker", Vector3.new(1, 1, 1), CFrame.new(markerTop + Vector3.new(4, 5, 0)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	marker.Transparency = 1
	marker:SetAttribute("Icon", "🏴‍☠️")
	marker:SetAttribute("RaftName", raft.Name)
	CollectionService:AddTag(marker, "MapPin")
	-- splash spot for the sinking
	local splash = part(b, "Splash", Vector3.new(1, 1, 1), CFrame.new(0, SEA, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	splash.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	WaterLook.Spray(e)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0.3) })
	e.Lifetime = NumberRange.new(0.9, 1.4)
	e.Speed = NumberRange.new(26, 44)
	e.SpreadAngle = Vector2.new(55, 55)
	e.Acceleration = Vector3.new(0, -50, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = splash

	model.PrimaryPart = splash
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("Big", big)
	model:SetAttribute("Level", level)
	model:SetAttribute("OriginX", center.X)
	model:SetAttribute("OriginY", SEA)
	model:SetAttribute("OriginZ", center.Z)
	model:SetAttribute("Opened", false)
	model:SetAttribute("Held", false)
	local world = {}
	for _, p in posts do
		table.insert(world, (cf * CFrame.new(p)).Position)
	end
	return model, world, base, lid, prompt, heart
end

-- Where -------------------------------------------------------------------------------------------------------------

type Spot = { at: Vector3, r: number }
local placeRadius: { [string]: number } = {}

local function obstacles(raft: Model): { Spot }
	local list: { Spot } = {}
	local town = Places.TownOf(raft) or coreOf(raft) or Vector3.zero
	for _, entry in Places.List() do
		local r = placeRadius[entry.Name]
		if r == nil then
			local ok, got = pcall(Places.Radius, entry)
			r = if ok and typeof(got) == "number" and got > 0 then got else C.PlaceRadius
			placeRadius[entry.Name] = r
		end
		table.insert(list, { at = town + Places.Offset(entry.Bearing, entry.Distance), r = r :: number })
	end
	for _, l in (Config.LANDMARKS :: any) do
		if typeof(l.Bearing) == "number" and typeof(l.Distance) == "number" then
			-- landmark Distance is spread at use (ExploreService), unlike ACT1_PLACES which Config spreads once
			table.insert(list, { at = town + Places.Offset(l.Bearing, l.Distance * Config.MAP_SPREAD), r = 40 })
		end
	end
	local rafts = workspace:FindFirstChild("Rafts")
	if rafts then
		for _, r in rafts:GetChildren() do
			local c = if r:IsA("Model") then coreOf(r) else nil
			if c then
				table.insert(list, { at = c, r = 60 })
			end
		end
	end
	-- map pieces placed in the world (docs/map.md §4), wherever they are on this map
	for _, tag in { "MapAnchor", "Landmark", "Harbor", "TreasureWreck", "Place", "SafeZone", "NestHeart", "CrashSite", "AftermathRoom", "RaiderNest" } do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsDescendantOf(workspace) then
				if inst:IsA("BasePart") then
					table.insert(list, { at = flat(inst.Position), r = math.min(200, math.max(inst.Size.X, inst.Size.Z) / 2) })
				elseif inst:IsA("Model") then
					local cf, size = inst:GetBoundingBox()
					table.insert(list, { at = flat(cf.Position), r = math.min(200, math.max(size.X, size.Z) / 2) })
				end
			end
		end
	end
	for other, n in nests do
		if other ~= raft and not n.gone then
			table.insert(list, { at = flat(n.center), r = NEST_RADIUS + 16 })
		end
	end
	return list
end

-- Land or a built thing under a spot (terrain islands, ChopIslets, Map pieces in the shared place): nests sit on open
-- sea only. Checks the middle and four points round the edge.
local function onLand(at: Vector3, size: number): boolean
	local include: { Instance } = { workspace.Terrain }
	for _, name in { "Map", "ChopIslets" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(include, f)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	params.IgnoreWater = true
	for i = 0, 4 do
		local off = if i == 0 then Vector3.zero else Vector3.new(math.cos(i * math.pi / 2), 0, math.sin(i * math.pi / 2)) * size * 0.8
		local from = Vector3.new(at.X + off.X, SEA + 250, at.Z + off.Z)
		local hit = workspace:Raycast(from, Vector3.new(0, -300, 0), params)
		if hit and hit.Position.Y > SEA - 4 then
			return true
		end
	end
	return false
end

-- The emptiest stretch of sea round the crew raft, MinDistance out or more: every spot is scored by how far it is
-- from the nearest thing (place, landmark, raft, tagged map piece, another crew's nest); a near one with Clear studs
-- of open sea wins (a little random among those, so it is not always the same gap).
local function openSea(raft: Model, size: number, minD: number, maxD0: number): Vector3?
	local core = coreOf(raft)
	if not core then
		return nil
	end
	local list = obstacles(raft)
	local far = 0
	for _, entry in Places.List() do
		far = math.max(far, entry.Distance)
	end
	local maxD = math.max(minD + 120, math.min(maxD0, if far > 0 then far * 0.95 else maxD0))
	type Cand = { at: Vector3, d: number, clear: number }
	local cands: { Cand } = {}
	local jitter = rng:NextNumber(0, 10)
	for ring = 0, 7 do -- rings 6 and 7 reach past MaxDistance, used only when nothing nearer fits
		local d = minD + (maxD - minD) * ring / 5
		for bearing = 0, 350, 10 do
			local at = core + Places.Offset(bearing + jitter, d)
			local clear = math.huge
			for _, o in list do
				clear = math.min(clear, (flat(at) - flat(o.at)).Magnitude - o.r - size)
			end
			table.insert(cands, { at = at, d = d, clear = clear })
		end
	end
	local ok: { Cand } = {}
	local nearest = math.huge
	for _, c in cands do
		if c.clear >= C.Clear and not onLand(c.at, size) then
			table.insert(ok, c)
			nearest = math.min(nearest, c.d)
		end
	end
	if #ok > 0 then
		local pick: { Cand } = {}
		for _, c in ok do
			if c.d <= nearest + 160 then
				table.insert(pick, c)
			end
		end
		return pick[rng:NextInteger(1, #pick)].at
	end
	local best: Cand? = nil
	for _, c in cands do
		if (not best or c.clear > best.clear) and not onLand(c.at, size) then
			best = c
		end
	end
	return if best then best.at else nil
end

local function pickSpot(raft: Model, big: boolean): Vector3?
	return openSea(raft, if big then NEST_RADIUS + 16 else NEST_RADIUS, C.MinDistance, C.MaxDistance)
end

-- Life of a nest ----------------------------------------------------------------------------------------------------

local function aliveGuards(n: Nest): number
	local alive = 0
	for _, g in n.guards do
		local h = g:GetAttribute("Health")
		if g.Parent and (typeof(h) ~= "number" or h > 0) then
			alive += 1
		end
	end
	return alive
end

local function refreshPrompt(n: Nest)
	local open = not n.opened and not n.held and not n.gone and aliveGuards(n) == 0
	n.prompt.Enabled = open
	n.model:SetAttribute("Held", n.held)
end

local function removeNest(n: Nest, sink: boolean)
	if n.gone then
		return
	end
	n.gone = true
	n.prompt.Enabled = false
	if nests[n.raft] == n then
		nests[n.raft] = nil
	end
	for _, g in n.guards do
		if g.Parent then
			MimicService.Remove(g)
		end
	end
	local model = n.model
	if not sink then
		model:Destroy()
		return
	end
	model:SetAttribute("SinkAt", workspace:GetServerTimeNow())
	local splash = model.PrimaryPart
	local e = splash and splash:FindFirstChildOfClass("ParticleEmitter")
	if e then
		e:Emit(140)
		task.delay(C.SinkSeconds * 0.6, function()
			if e.Parent then
				e:Emit(90)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		remote:FireClient(p, "Sink", n.center)
	end
	task.delay(C.SinkSeconds + 0.6, function()
		model:Destroy()
	end)
end

local function give(player: Player, item: string, amount: number, at: Vector3, got: { Loot }, raft: Model)
	if amount <= 0 then
		return
	end
	local added = InventoryService.Add(player, item, amount)
	if added > 0 then
		table.insert(got, { item = item, amount = added })
	end
	if added < amount then
		-- no room: it lies by the chest to pick up
		CarryService.Spawn(raft, item, amount - added, at + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)))
	end
end

local function openChest(player: Player, n: Nest)
	if n.opened or n.gone or n.held or aliveGuards(n) > 0 then
		return
	end
	if RaftService.GetPlayRaft(player) ~= n.raft then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	if (root.Position - n.chestBase.Position).Magnitude > 14 then
		return
	end
	n.opened = true
	n.prompt.Enabled = false
	n.model:SetAttribute("Opened", true)
	local raft = n.raft
	local at = n.chestBase.Position + Vector3.new(0, 2, 0)
	local done = cleared[raft] or 0
	-- the stash for everyone of the crew near the chest; the opener also gets back what was stolen
	local mult = (1 + C.StashPer * done) * (if n.big then 2 else 1)
	for _, p in crewOf(raft) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") and (r.Position - at).Magnitude <= C.ShareRange then
			local got: { Loot } = {}
			for item, amount in C.Stash do
				give(p, item, math.max(1, math.floor(amount * mult + 0.5)), at, got, raft)
			end
			if n.big then
				for item, amount in C.BigStash do
					give(p, item, amount, at, got, raft)
				end
			end
			local coins = rng:NextInteger(C.Coins[1], C.Coins[2]) * (if n.big then 2 else 1)
			give(p, "Coins", coins, at, got, raft)
			if p == player then
				for _, l in n.stolen do
					give(p, l.item, l.amount, at, got, raft)
				end
			end
			remote:FireClient(p, "Loot", got, at)
		end
	end
	table.clear(n.stolen)
	cleared[raft] = done + 1
	-- the lid flies open
	local hinge = n.lid.CFrame * CFrame.new(0, -0.5, 1.55) -- the back edge (the lock is at the front, -Z)
	local open = hinge * CFrame.Angles(math.rad(105), 0, 0) * hinge:ToObjectSpace(n.lid.CFrame)
	TweenService:Create(n.lid, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = open }):Play()
	log(raft, if n.big then "We beat the big raider nest and took our stuff back. It sank." else "We beat the raider nest and took our stuff back. It sank.")
	if n.big then
		RaftService.GrantSubPart(raft, "SubSonarRig", player)
	end
	clearedEvent:Fire(raft, n.model)
	task.delay(2.5, function()
		removeNest(n, true)
	end)
end

local spawning: { [Model]: boolean } = {} -- building yields (mesh loads): one build per crew at a time
local function spawnNest(raft: Model, forceBig: boolean?): Model?
	if not raft.Parent or spawning[raft] then
		return nil
	end
	local count = madeCount(raft) + 1
	local big = forceBig == true or (C.BigEvery > 0 and count % C.BigEvery == 0)
	local center = planned[raft] or pickSpot(raft, big)
	planned[raft] = nil
	if not center then
		return nil
	end
	-- the old nest nobody cleared goes; its stolen things move to the new chest
	local carried: { Loot } = {}
	local old = nests[raft]
	if old then
		for _, l in old.stolen do
			table.insert(carried, l)
		end
		removeNest(old, false)
	end
	for _, l in stolenBy[raft] or {} do
		table.insert(carried, l)
	end
	stolenBy[raft] = nil
	while #carried > C.StolenMax do
		table.remove(carried, 1)
	end
	made[raft] = count
	raft:SetAttribute("NestsMade", count)
	local done = cleared[raft] or 0
	spawning[raft] = true
	local built = table.pack(pcall(build, raft, center, big, count))
	spawning[raft] = nil
	if not built[1] then
		warn("[RaiderNestService] nest build failed:", built[2])
		return nil
	end
	local model: Model, posts: { Vector3 }, base: BasePart, lid: BasePart, prompt: ProximityPrompt, heart: Model? =
		built[2], built[3], built[4], built[5], built[6], built[7]
	if not raft.Parent then
		model:Destroy()
		return nil
	end
	model.Parent = folder
	CollectionService:AddTag(model, "RaiderNest")
	local n: Nest = {
		raft = raft,
		model = model,
		center = Vector3.new(center.X, SEA, center.Z),
		big = big,
		guards = {},
		stolen = carried,
		chestBase = base,
		lid = lid,
		prompt = prompt,
		heart = heart,
		opened = false,
		held = false,
		gone = false,
	}
	nests[raft] = n
	prompt.Triggered:Connect(function(player)
		openChest(player, n)
	end)
	-- guards: more and tougher each nest the crew has cleared
	local count2 = math.min(C.GuardsMax, C.Guards + C.GuardsPer * done) + (if big then C.BigGuards else 0)
	local scale = (1 + (actOf(raft) - 1) * Config.MIMIC_ACT_SCALE) * (1 + C.Tough * done)
	for i = 1, count2 do
		local p = posts[(i - 1) % #posts + 1] + (if i > #posts then Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)) else Vector3.zero)
		local g = MimicService.SpawnGuard(model, p, scale, C.GuardLeash, C.GuardWindup)
		if g then
			table.insert(n.guards, g)
		end
	end
	model:SetAttribute("Guards", aliveGuards(n))
	refreshPrompt(n)
	log(raft, if big then "Raider smoke out at sea: a BIG nest. Our stuff is there." else "Raider smoke out at sea: their nest. Our stuff is there.")
	appearedEvent:Fire(raft, model, heart)
	return model
end

-- The evening warning ----------------------------------------------------------------------------------------------

local function warnCrew(raft: Model)
	local core = coreOf(raft)
	if not core then
		return
	end
	-- they row out of their nest: toward the one there is, else toward where the next one will be
	local n = nests[raft]
	local toward: Vector3? = if n and not n.gone then n.center else nil
	if not toward then
		local big = C.BigEvery > 0 and (madeCount(raft) + 1) % C.BigEvery == 0
		toward = pickSpot(raft, big)
		planned[raft] = toward
	end
	local dir = if toward then flat(toward) - flat(core) else Vector3.zero
	if dir.Magnitude < 1 then
		local a = rng:NextNumber(0, math.pi * 2)
		dir = Vector3.new(math.cos(a), 0, math.sin(a))
	end
	dir = dir.Unit
	raft:SetAttribute("RaidAngle", math.atan2(dir.Z, dir.X))
	local point = Vector3.new(core.X, SEA, core.Z) + dir * C.WarnLights
	for _, p in crewOf(raft) do
		if p:GetAttribute("InLobby") ~= true then
			remote:FireClient(p, "Warn", point)
		end
	end
end

-- Public API -------------------------------------------------------------------------------------------------------

function RaiderNestService.NestOf(raft: Model): Model?
	local n = nests[raft]
	return if n and not n.gone then n.model else nil
end

function RaiderNestService.HeartOf(raft: Model): Model?
	local n = nests[raft]
	return if n and not n.gone then n.heart else nil
end

function RaiderNestService.HoldChest(raft: Model, hold: boolean)
	local n = nests[raft]
	if n and not n.gone then
		n.held = hold
		refreshPrompt(n)
	end
end

function RaiderNestService.Spawn(raft: Model, big: boolean?): Model?
	return spawnNest(raft, big)
end

-- The emptiest open sea round a crew raft (same rules as a nest: Clear studs from every place, landmark, raft,
-- tagged map piece and nest, never on land), between minDistance and maxDistance studs out; nil if none.
-- Used by AftermathService for crash sites.
function RaiderNestService.FindOpenSea(raft: Model, size: number, minDistance: number, maxDistance: number): Vector3?
	return openSea(raft, size, minDistance, maxDistance)
end

-- Setup ------------------------------------------------------------------------------------------------------------

function RaiderNestService.Init()
	folder = Instance.new("Folder")
	folder.Name = "RaiderNests"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "RaiderNest"
	remote.Parent = remotes
end

local function watchPlayer(p: Player)
	p:GetAttributeChangedSignal("RaidNight"):Connect(function()
		if p:GetAttribute("RaidNight") == true then
			local raft = RaftService.GetPlayRaft(p)
			if raft then
				raidRafts[raft] = true
			end
		end
	end)
end

function RaiderNestService.Start()
	if not C.Enabled then
		return
	end
	MimicService.LootStolen:Connect(function(raft: Model, item: string, amount: number)
		local list = stolenBy[raft]
		if not list then
			list = {}
			stolenBy[raft] = list
		end
		table.insert(list, { item = item, amount = amount })
		while #list > C.StolenMax do
			table.remove(list, 1)
		end
	end)
	MimicService.MimicKilled:Connect(function()
		for _, n in nests do
			if not n.gone then
				n.model:SetAttribute("Guards", aliveGuards(n))
				refreshPrompt(n)
			end
		end
	end)
	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	-- dawn: every raft that had a raider night gets its nest; the warned side is forgotten
	workspace:GetAttributeChangedSignal("IsNight"):Connect(function()
		if workspace:GetAttribute("IsNight") == true then
			return
		end
		local rafts = {}
		for raft in raidRafts do
			table.insert(rafts, raft)
		end
		table.clear(raidRafts)
		local list = workspace:FindFirstChild("Rafts")
		if list then
			for _, r in list:GetChildren() do
				r:SetAttribute("RaidAngle", nil)
			end
		end
		task.delay(C.AppearDelay, function()
			for _, raft in rafts do
				if raft.Parent then
					spawnNest(raft)
				end
			end
		end)
	end)

	-- a slow check (twice a second): guards left, the evening warning, rafts that are gone
	local dayShare = Config.DAY_SECONDS / (Config.DAY_SECONDS + Config.NIGHT_SECONDS)
	local warnAt = math.max(0, Config.DAY_SECONDS - C.WarnBefore) / (Config.DAY_SECONDS + Config.NIGHT_SECONDS)
	local warnedToday = false
	task.spawn(function()
		while true do
			task.wait(0.5)
			for raft, n in nests do
				if not raft.Parent then
					removeNest(n, false)
				elseif not n.gone then
					local alive = aliveGuards(n)
					if n.model:GetAttribute("Guards") ~= alive then
						n.model:SetAttribute("Guards", alive)
					end
					refreshPrompt(n)
				end
			end
			for _, map in (({ stolenBy, made, cleared, planned, raidRafts, spawning } :: any) :: { { [Model]: any } }) do
				for raft in map do
					if not raft.Parent then
						map[raft] = nil
					end
				end
			end
			local progress = workspace:GetAttribute("CycleProgress")
			if typeof(progress) == "number" and workspace:GetAttribute("IsNight") ~= true then
				if progress < warnAt then
					warnedToday = false
				elseif progress < dayShare and not warnedToday then
					warnedToday = true
					local seen: { [Model]: boolean } = {}
					for _, p in Players:GetPlayers() do
						local raft = RaftService.GetPlayRaft(p)
						if raft and raft.Parent and not seen[raft] then
							seen[raft] = true
							if RaidDays.Night(crewDay(raft)) == "Raiders" then
								warnCrew(raft)
							end
						end
					end
				end
			end
		end
	end)

	-- Studio-only test hook: ServerStorage.RaiderNestDebug:Invoke("Spawn" | "Big" | "Warn" | "Clear")
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "RaiderNestDebug"
		hook.OnInvoke = function(command: string): any
			local seen: { [Model]: boolean } = {}
			local n = 0
			for _, p in Players:GetPlayers() do
				local raft = RaftService.GetPlayRaft(p)
				if raft and not seen[raft] then
					seen[raft] = true
					if command == "Spawn" or command == "Big" then
						if spawnNest(raft, command == "Big") then
							n += 1
						end
					elseif command == "Warn" then
						warnCrew(raft)
						n += 1
					elseif command == "Clear" then
						local nest = nests[raft]
						if nest then
							for _, g in nest.guards do
								MimicService.Remove(g)
							end
							n += 1
						end
					end
				end
			end
			return n
		end
		hook.Parent = ServerStorage
	end
end

return RaiderNestService
