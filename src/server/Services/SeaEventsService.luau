--!strict
-- The newer random events (2026-12-11, brother A "way more events"; story.md "Things the sea does"). RandomEventService
-- decides when and which (Config.EVENTS: a small one every 2-3 crew days, a big one about every 10, shuffled bags) and
-- sends the warning; this service builds and runs these kinds and cleans them up. Everything the player gets is
-- decided here on the server; clients only draw (SeaEvents.client.luau).
--
--   LowTide    (small) the sea pulls back for a while: a car roof, a house roof and a bus stop rise out of the water
--              round the raft, each with a loot sack on top ("Grab"; the first one there gets it). They sink after.
--   ColdSnap   (small) a chilly blue morning (client tint, breath puffs). Iguanas near the raft go stiff
--              (IguanaService.SetCold): slow, they don't hiss or chase, easy to bonk; each one knocked down = coins.
--              A small iced-over roof drifts close with two stiff iguanas on it, so there is always one to catch.
--   DriftHouse (big) a whole house floats in from up-current, stops beside the raft (a ramp and a ladder go up onto
--              its porch), and you can search its three rooms (fridge, toy box, dresser). Then it sinks and is gone.
--   RadioCall  (small) the raft radio crackles: a stranded helper calls from out at sea (CampService.Strand), trapped as
--              usual (guards or a net). Free them and they join the raft. Only when this sea still has a helper left.
--   JellyBloom (small, at dusk) glowing jellyfish drift round the raft (DebrisService item "Jelly"). A swimmer who
--              touches one is stung a little; hook or net one for coins.
--   Gulls      (small) a flock of gulls circles one spot (client); under the water there sits a crate ("Open").
--              Everyone on the raft gets its loot.
--   OilSlick   (small) a dark slick drifts at the raft and spreads (tag "OilSlick": BoatSim slows boats in it). Light it
--              from its buoy ("Light", needs a Torch or Lantern in your bag): far from the raft it goes up in a big
--              safe flash and the crew gets coins; too close and the flash scorches the raft's nearby floors.
--
-- Models live in workspace.RandomEvents (RandomEventService's folder). A located event has a part "EventSpot"
-- (attributes RaftName, Kind) the client points its cue at. Remotes.RandomEvent (server -> client, sent here):
--   ("Reward", items, at) | ("Sting", at) | ("Flash", at, radius, safe) | ("Need", item) | ("Sink", at)
--
-- API for RandomEventService: Has(kind), CanRun(kind, raft), Seconds(kind), LogText(kind),
--   WaitForStart(kind, alive), Run(ctx), Cleanup(ctx). More kinds live in SeaEventsMoreService, which registers them
--   with Extend(kinds, module) and builds with the same helpers (SeaEventsService.Kit). ctx = { raft, kind, folder, seconds, parts, alive(), tell(...),
--   tellOne(player, ...), members(), done() }.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CreatureParts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rigs"):WaitForChild("CreatureParts")) :: any
local CampService = require(script.Parent:WaitForChild("CampService")) :: any
local DebrisService = require(script.Parent:WaitForChild("DebrisService")) :: any
local GearService = require(script.Parent:WaitForChild("GearService")) :: any
local IguanaService = require(script.Parent:WaitForChild("IguanaService")) :: any
local InventoryService = require(script.Parent:WaitForChild("InventoryService")) :: any
local RaftService = require(script.Parent:WaitForChild("RaftService")) :: any

local E = Config.EVENTS :: any -- mixed tables (loot lists): read loosely
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local SeaEventsService = {}

type Ctx = {
	raft: Model,
	kind: string,
	folder: Folder,
	seconds: number,
	parts: { Instance },
	alive: () -> boolean,
	tell: (...any) -> (),
	tellOne: (Player, ...any) -> (),
	members: () -> { Player },
	done: () -> (),
}

local KINDS: { [string]: { seconds: number, log: string } } = {
	LowTide = { seconds = E.LowTide.Seconds, log = "Low tide. Old roofs and cars came up out of the water." },
	ColdSnap = { seconds = E.ColdSnap.Seconds, log = "A cold snap. The iguanas went stiff with cold." },
	DriftHouse = { seconds = E.DriftHouse.Seconds, log = "A whole house floated past us, then it sank." },
	RadioCall = { seconds = E.RadioCall.Seconds, log = "The radio crackled. Someone is stranded out at sea." },
	JellyBloom = { seconds = E.JellyBloom.Seconds, log = "Glowing jellyfish came up at dusk. They sting!" },
	Gulls = { seconds = E.Gulls.Seconds, log = "Gulls circled one spot. Something was under the water." },
	OilSlick = { seconds = E.OilSlick.Seconds, log = "Oil from a sunk tank spread on the water." },
}

local rng = Random.new()
local coldRafts: { [Model]: boolean } = {}
local jellyRafts: { [Model]: Ctx } = {}
local partCount = 0

-- Helpers ------------------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function currentDirection(): Vector3
	local d = flat(Config.DEBRIS_CURRENT_DIRECTION)
	return if d.Magnitude > 1e-3 then d.Unit else Vector3.new(1, 0, 0)
end

local function coreOf(raft: Model): Vector3
	return Vector3.new(
		(raft:GetAttribute("OriginX") :: number?) or 0,
		SURFACE,
		(raft:GetAttribute("OriginZ") :: number?) or 0
	)
end

local function traderSpot(raft: Model): Vector3
	return coreOf(raft) + flat(Config.TRADER_BOAT_OFFSET)
end

-- How far the raft's deck reaches from its core, in any direction (a grown raft is up to ~70 studs across each way):
-- event spots are measured from here, so nothing rises, drifts or stops inside the raft.
local function raftReach(raft: Model): number
	local core = coreOf(raft)
	local reach = 0
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and typeof(child:GetAttribute("GridX")) == "number" then
			reach = math.max(reach, flat(child.Position - core).Magnitude)
		end
	end
	return reach + Config.RAFT_CELL_SIZE * 0.75
end

-- A random spot on the water round the raft (ring = studs out from the raft's edge), clear of the trader's boat and
-- of `taken` spots.
local function ringSpot(raft: Model, ring: { number }, taken: { Vector3 }?, clear: number?): Vector3
	local core = coreOf(raft)
	local trader = traderSpot(raft)
	local edge = raftReach(raft)
	local best = core + Vector3.new(edge + ring[2], 0, 0)
	for _ = 1, 16 do
		local a = rng:NextNumber(0, math.pi * 2)
		local at = core + Vector3.new(math.cos(a), 0, math.sin(a)) * (edge + rng:NextNumber(ring[1], ring[2]))
		local ok = (at - trader).Magnitude > 28
		for _, other in taken or {} do
			if (at - other).Magnitude < (clear or 20) then
				ok = false
			end
		end
		best = at
		if ok then
			break
		end
	end
	return best
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function marker(ctx: Ctx, at: Vector3): Part
	local m = Instance.new("Part")
	m.Name = "EventSpot"
	m.Anchored = true
	m.CanCollide = false
	m.CanQuery = false
	m.CanTouch = false
	m.Transparency = 1
	m.Size = Vector3.new(1, 1, 1)
	m.Position = Vector3.new(at.X, SURFACE + 2, at.Z)
	m:SetAttribute("RaftName", ctx.raft.Name)
	m:SetAttribute("Kind", ctx.kind)
	m.Parent = ctx.folder
	table.insert(ctx.parts, m)
	return m
end

local function sparkles(p: BasePart, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new(0.5, 0)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = rate
	e.Parent = p
end

local function prompt(p: BasePart, action: string, hold: number, reach: number): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = ""
	pr.HoldDuration = hold
	pr.MaxActivationDistance = reach
	pr.RequiresLineOfSight = false
	pr.Parent = p
	return pr
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and hum and hum.Health > 0 then
		return root, hum
	end
	return nil, nil
end

-- The player plays on this event's raft, is alive and within reach of `at`.
local function canTake(ctx: Ctx, player: Player, at: Vector3, reach: number): boolean
	if not ctx.alive() or RaftService.GetPlayRaft(player) ~= ctx.raft then
		return false
	end
	local root = rootOf(player)
	return root ~= nil and (root.Position - at).Magnitude <= reach
end

local function give(ctx: Ctx, player: Player, items: { [string]: number }, at: Vector3)
	local got: { [string]: number } = {}
	for item, amount in items do
		local added = InventoryService.Add(player, item, amount)
		if added > 0 then
			got[item] = added
		end
	end
	ctx.tellOne(player, "Reward", got, at)
end

-- Everyone on the raft who is not far away gets the items.
local function giveCrew(ctx: Ctx, items: { [string]: number }, at: Vector3)
	local core = coreOf(ctx.raft)
	for _, player in ctx.members() do
		local root = rootOf(player)
		if root and flat(root.Position - core).Magnitude <= E.RewardRaftReach then
			give(ctx, player, items, at)
		end
	end
end

-- Moves a model from one pivot to another over `seconds` (server, 10 times a second), while the event runs.
local function glide(model: Model, from: CFrame, to: CFrame, seconds: number, alive: () -> boolean)
	local t0 = os.clock()
	while model.Parent and alive() do
		local t = math.clamp((os.clock() - t0) / seconds, 0, 1)
		local e = t * t * (3 - 2 * t)
		model:PivotTo(from:Lerp(to, e))
		if t >= 1 then
			break
		end
		task.wait(0.1)
	end
end

-- Low tide -----------------------------------------------------------------------------------------------------------

local PAINT = {
	Color3.fromRGB(255, 205, 80), Color3.fromRGB(80, 200, 220), Color3.fromRGB(255, 120, 110), Color3.fromRGB(150, 220, 120),
}
local STAIN = Color3.fromRGB(70, 110, 96) -- the old waterline (like WaterLevel.client)

-- One drowned thing; its local origin is the waterline. Returns the model and where its loot sack sits (local).
local function tideThing(kind: string): (Model, CFrame)
	local m = Instance.new("Model")
	m.Name = "Tide" .. kind
	local paint = PAINT[rng:NextInteger(1, #PAINT)]
	local root = part(m, "Root", Vector3.new(1, 1, 1), CFrame.new(), paint, Enum.Material.SmoothPlastic)
	root.Transparency = 1
	m.PrimaryPart = root
	if kind == "Car" then
		part(m, "Body", Vector3.new(6.5, 2.6, 13), CFrame.new(0, -1.8, 0), paint, Enum.Material.SmoothPlastic, true)
		part(m, "Cabin", Vector3.new(5.8, 2.2, 7), CFrame.new(0, 0.6, 0.5), paint, Enum.Material.SmoothPlastic, true)
		part(m, "Windshield", Vector3.new(5.4, 1.7, 0.3), CFrame.new(0, 0.5, -3.1) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(140, 200, 230), Enum.Material.Glass)
		part(m, "Stain", Vector3.new(6.6, 0.35, 13.1), CFrame.new(0, -0.6, 0), STAIN, Enum.Material.SmoothPlastic)
		return m, CFrame.new(0, 2.4, 0.5)
	elseif kind == "Roof" then
		local roof = Color3.fromRGB(230, 110, 80)
		part(m, "SlopeA", Vector3.new(12, 0.7, 7.5), CFrame.new(0, 0.6, -2.8) * CFrame.Angles(math.rad(-28), 0, 0), roof, Enum.Material.Slate, true)
		part(m, "SlopeB", Vector3.new(12, 0.7, 7.5), CFrame.new(0, 0.6, 2.8) * CFrame.Angles(math.rad(28), 0, 0), roof, Enum.Material.Slate, true)
		part(m, "Chimney", Vector3.new(2.4, 4, 2.4), CFrame.new(3.5, 1.6, 1.4), Color3.fromRGB(200, 120, 90), Enum.Material.Brick, true)
		part(m, "Stain", Vector3.new(12.2, 0.35, 0.4), CFrame.new(0, -1.4, 0), STAIN, Enum.Material.SmoothPlastic)
		return m, CFrame.new(3.5, 4.3, 1.4)
	else -- BusStop
		part(m, "Post", Vector3.new(0.5, 6, 0.5), CFrame.new(-3.5, 0, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Metal, true)
		part(m, "PostB", Vector3.new(0.5, 6, 0.5), CFrame.new(3.5, 0, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Metal, true)
		part(m, "Shelter", Vector3.new(8.5, 0.5, 4), CFrame.new(0, 3, 0), paint, Enum.Material.SmoothPlastic, true)
		part(m, "Bench", Vector3.new(6.5, 0.5, 1.8), CFrame.new(0, 0.6, 0.4), Color3.fromRGB(70, 130, 200), Enum.Material.SmoothPlastic, true)
		part(m, "Sign", Vector3.new(2.4, 2.4, 0.2), CFrame.new(-3.5, 4.4, 0.4), Color3.fromRGB(40, 120, 210), Enum.Material.SmoothPlastic)
		part(m, "Stain", Vector3.new(8.6, 0.35, 0.6), CFrame.new(0, -0.9, 0), STAIN, Enum.Material.SmoothPlastic)
		return m, CFrame.new(0, 3.9, 0)
	end
end

local function lootSack(parent: Model, cf: CFrame): Part
	local sack = part(parent, "Sack", Vector3.new(1.8, 1.6, 1.8), cf, Color3.fromRGB(200, 150, 80), Enum.Material.Fabric)
	sack.Shape = Enum.PartType.Ball
	sparkles(sack, Color3.fromRGB(255, 236, 140), 6)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 140)
	glow.Range = 8
	glow.Brightness = 1
	glow.Parent = sack
	return sack
end

local function runLowTide(ctx: Ctx)
	local T = E.LowTide
	local kinds = { "Car", "Roof", "BusStop" }
	local taken = {}
	for i = 1, T.Spots do
		local at = ringSpot(ctx.raft, T.Ring, taken, 22)
		table.insert(taken, at)
		local model, sackAt = tideThing(kinds[(i - 1) % #kinds + 1])
		local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		local up = CFrame.new(at.X, SURFACE, at.Z) * yaw
		local down = up * CFrame.new(0, -T.Rise, 0)
		model:PivotTo(down)
		local sack = lootSack(model, down * sackAt)
		local pr = prompt(sack, "Grab", 0.3, 10)
		pr.Enabled = false
		model.Parent = ctx.folder
		table.insert(ctx.parts, model)
		if i == 1 then
			marker(ctx, at)
		end
		local loot = T.Loot[(i - 1) % #T.Loot + 1]
		local used = false
		pr.Triggered:Connect(function(player: Player)
			if used or not canTake(ctx, player, sack.Position, 14) then
				return
			end
			used = true
			give(ctx, player, loot, sack.Position)
			sack:Destroy()
		end)
		task.spawn(function()
			glide(model, down, up, T.RiseSeconds, ctx.alive)
			if sack.Parent then
				pr.Enabled = true
			end
		end)
		task.wait(0.6)
	end
end

-- Cold snap ----------------------------------------------------------------------------------------------------------

local function isColdAt(pos: Vector3): boolean
	for raft in coldRafts do
		if raft.Parent and flat(pos - coreOf(raft)).Magnitude <= E.ColdSnap.Radius then
			return true
		end
	end
	return false
end

local function onColdCatch(player: Player, at: Vector3)
	local raft = RaftService.GetPlayRaft(player)
	if not raft or not coldRafts[raft] or flat(at - coreOf(raft)).Magnitude > E.ColdSnap.Radius then
		return
	end
	local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = Remotes and Remotes:FindFirstChild("RandomEvent")
	local added = InventoryService.Add(player, "Coins", E.ColdSnap.CatchCoins)
	if remote and remote:IsA("RemoteEvent") and added > 0 then
		remote:FireClient(player, "Reward", { Coins = added }, at)
	end
end

local function runColdSnap(ctx: Ctx)
	coldRafts[ctx.raft] = true
	IguanaService.SetCold(isColdAt, onColdCatch)
	-- an iced-over bit of roof drifts close with two stiff iguanas on it
	partCount += 1
	local at = ringSpot(ctx.raft, { 12, 24 })
	local float = Instance.new("Model")
	float.Name = "IceRoof_" .. partCount
	local deck = part(float, "Deck", Vector3.new(12, 1, 9), CFrame.new(at.X, SURFACE + 0.3, at.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Color3.fromRGB(150, 110, 90), Enum.Material.WoodPlanks, true)
	part(float, "Frost", Vector3.new(11.6, 0.1, 8.6), deck.CFrame * CFrame.new(0, 0.47, 0), Color3.fromRGB(225, 245, 255), Enum.Material.Ice)
	float.PrimaryPart = deck
	float.Parent = ctx.folder
	table.insert(ctx.parts, float)
	marker(ctx, at)
	for _ = 1, 2 do
		pcall(IguanaService.SpawnOn, deck)
	end
end

local function endColdSnap(ctx: Ctx)
	coldRafts[ctx.raft] = nil
	if next(coldRafts) == nil then
		IguanaService.SetCold(nil, nil)
	end
end

-- Drifting house -----------------------------------------------------------------------------------------------------

local WALLS = { Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 190, 200), Color3.fromRGB(170, 230, 200) }

-- A two-bedroom beach cottage on its concrete slab, front (porch) at +Z. Its pivot is the slab top centre.
local function buildHouse(): (Model, { [string]: BasePart })
	local m = Instance.new("Model")
	m.Name = "DriftHouse"
	local wall = WALLS[rng:NextInteger(1, #WALLS)]
	local trim = Color3.fromRGB(250, 250, 245)
	local roof = Color3.fromRGB(60, 170, 190)
	local W, D, H = 28, 20, 9
	local slab = part(m, "Slab", Vector3.new(W + 2, 2, D + 2), CFrame.new(0, -1, 0), Color3.fromRGB(205, 200, 190), Enum.Material.Concrete, true)
	slab.PivotOffset = CFrame.new(0, 1, 0) -- the model's pivot is the slab's top
	m.PrimaryPart = slab
	part(m, "Stain", Vector3.new(W + 2.1, 0.5, D + 2.1), CFrame.new(0, -1.6, 0), STAIN, Enum.Material.SmoothPlastic)
	part(m, "Floor", Vector3.new(W, 0.3, D), CFrame.new(0, 0.15, 0), Color3.fromRGB(200, 150, 100), Enum.Material.WoodPlanks, true)
	local y = H / 2 + 0.3
	part(m, "Back", Vector3.new(W, H, 0.8), CFrame.new(0, y, -D / 2), wall, Enum.Material.SmoothPlastic, true)
	part(m, "FrontL", Vector3.new(11, H, 0.8), CFrame.new(-8.5, y, D / 2), wall, Enum.Material.SmoothPlastic, true)
	part(m, "FrontR", Vector3.new(11, H, 0.8), CFrame.new(8.5, y, D / 2), wall, Enum.Material.SmoothPlastic, true)
	part(m, "Lintel", Vector3.new(6, 2, 0.8), CFrame.new(0, H - 0.7, D / 2), wall, Enum.Material.SmoothPlastic, true)
	part(m, "SideL", Vector3.new(0.8, H, D), CFrame.new(-W / 2, y, 0), wall, Enum.Material.SmoothPlastic, true)
	part(m, "SideR", Vector3.new(0.8, H, D), CFrame.new(W / 2, y, 0), wall, Enum.Material.SmoothPlastic, true)
	for i, x in { -8.5, 8.5 } do
		part(m, "Window" .. i, Vector3.new(4, 3, 0.9), CFrame.new(x, 5, D / 2), Color3.fromRGB(150, 210, 240), Enum.Material.Glass)
	end
	-- two inside walls make three rooms; each has a doorway at the front
	for i, x in { -W / 6, W / 6 } do
		part(m, "Inner" .. i .. "A", Vector3.new(0.5, H, 12), CFrame.new(x, y, -4), trim, Enum.Material.SmoothPlastic, true)
		part(m, "Inner" .. i .. "B", Vector3.new(0.5, H, 3), CFrame.new(x, y, D / 2 - 1.5), trim, Enum.Material.SmoothPlastic, true)
	end
	-- gable roof (ridge along X) and its two end wedges
	local rise, half = 4.5, D / 2 + 1.5
	local slope = math.sqrt(rise * rise + half * half)
	local ang = math.atan2(rise, half)
	part(m, "RoofF", Vector3.new(W + 2, 0.7, slope), CFrame.new(0, H + 0.3 + rise / 2, half / 2) * CFrame.Angles(ang, 0, 0), roof, Enum.Material.Slate, true)
	part(m, "RoofB", Vector3.new(W + 2, 0.7, slope), CFrame.new(0, H + 0.3 + rise / 2, -half / 2) * CFrame.Angles(-ang, 0, 0), roof, Enum.Material.Slate, true)
	for i, x in { -W / 2, W / 2 } do
		for j, side in { 1, -1 } do
			local w = Instance.new("WedgePart")
			w.Name = "Gable" .. i .. j
			w.Size = Vector3.new(0.8, rise, D / 2)
			w.CFrame = CFrame.new(x, H + 0.3 + rise / 2, side * D / 4) * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
			w.Color = wall
			w.Material = Enum.Material.SmoothPlastic
			w.Anchored = true
			w.CanTouch = false
			w.Parent = m
		end
	end
	-- the porch, a ramp down into the water and a ladder
	part(m, "Porch", Vector3.new(10, 0.6, 5), CFrame.new(0, -0.2, D / 2 + 3.5), Color3.fromRGB(190, 140, 95), Enum.Material.WoodPlanks, true)
	part(m, "Ramp", Vector3.new(6, 0.5, 9), CFrame.new(0, -1.75, D / 2 + 10.15) * CFrame.Angles(math.rad(22), 0, 0), Color3.fromRGB(190, 140, 95), Enum.Material.WoodPlanks, true)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Size = Vector3.new(2, 8, 2)
	ladder.CFrame = CFrame.new(6, -3.5, D / 2 + 4) -- beside the porch: climb up, step onto it
	ladder.Color = trim
	ladder.Anchored = true
	ladder.CanTouch = false
	ladder.Parent = m
	-- rooms: kitchen (left), living room (middle), bedroom (right); a warm lamp in each
	for i, x in { -W / 3, 0, W / 3 } do
		local lamp = part(m, "Lamp" .. i, Vector3.new(1.4, 0.4, 1.4), CFrame.new(x, H - 0.2, -2), Color3.fromRGB(255, 240, 190), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.2
		light.Color = Color3.fromRGB(255, 220, 160)
		light.Parent = lamp
	end
	local spots: { [string]: BasePart } = {}
	spots.Fridge = part(m, "Fridge", Vector3.new(3, 6, 2.6), CFrame.new(-W / 3 - 2.4, 3.3, -D / 2 + 1.8), Color3.fromRGB(245, 245, 250), Enum.Material.SmoothPlastic, true)
	part(m, "Counter", Vector3.new(5, 3, 2.4), CFrame.new(-W / 3 + 1.6, 1.8, -D / 2 + 1.7), Color3.fromRGB(120, 190, 230), Enum.Material.SmoothPlastic, true)
	part(m, "Couch", Vector3.new(7, 2.2, 2.8), CFrame.new(0, 1.4, -D / 2 + 2), Color3.fromRGB(255, 140, 60), Enum.Material.Fabric, true)
	part(m, "Rug", Vector3.new(7, 0.1, 5), CFrame.new(0, 0.35, -2), Color3.fromRGB(240, 90, 120), Enum.Material.Fabric)
	spots.ToyBox = part(m, "ToyBox", Vector3.new(3, 2, 2), CFrame.new(2.5, 1.3, 3), Color3.fromRGB(230, 60, 60), Enum.Material.SmoothPlastic, true)
	part(m, "ToyLid", Vector3.new(3.2, 0.4, 2.2), CFrame.new(2.5, 2.5, 3), Color3.fromRGB(255, 210, 60), Enum.Material.SmoothPlastic)
	part(m, "Bed", Vector3.new(5, 1.6, 7), CFrame.new(W / 3, 1.1, -D / 2 + 4), Color3.fromRGB(240, 240, 240), Enum.Material.Fabric, true)
	part(m, "Blanket", Vector3.new(5.1, 0.3, 4.8), CFrame.new(W / 3, 2, -D / 2 + 5.1), Color3.fromRGB(80, 140, 230), Enum.Material.Fabric)
	spots.Dresser = part(m, "Dresser", Vector3.new(4, 4, 2), CFrame.new(W / 3 + 1.5, 2.3, 3), Color3.fromRGB(170, 110, 70), Enum.Material.Wood, true)
	return m, spots
end

local function runDriftHouse(ctx: Ctx)
	local H = E.DriftHouse
	local core = coreOf(ctx.raft)
	local dir = currentDirection()
	local side = Vector3.new(-dir.Z, 0, dir.X)
	if (core + side * H.Stop - traderSpot(ctx.raft)).Magnitude < (core - side * H.Stop - traderSpot(ctx.raft)).Magnitude then
		side = -side -- stop on the side away from the trader's boat
	end
	local deckY = SURFACE + 1.3
	-- Stop = studs from the raft's edge to the house's centre (the porch and ramp reach ~24 studs toward the raft)
	local stopAt = Vector3.new(core.X, deckY, core.Z) + side * (raftReach(ctx.raft) + H.Stop)
	local from = stopAt - dir * H.From
	local function face(p: Vector3): CFrame
		return CFrame.lookAt(p, p + side) -- -Z away from the raft, so the porch (+Z) faces it
	end
	local house, spots = buildHouse()
	house:PivotTo(face(from))
	house.Parent = ctx.folder
	table.insert(ctx.parts, house)
	local spot = marker(ctx, from)
	local prompts: { ProximityPrompt } = {}
	for _, room in H.Rooms do
		local p = spots[room.Name]
		if p then
			sparkles(p, Color3.fromRGB(255, 236, 140), 4)
			local pr = prompt(p, "Search", H.SearchSeconds, 9)
			pr.Enabled = false
			table.insert(prompts, pr)
			local searched: { [Player]: boolean } = {}
			pr.Triggered:Connect(function(player: Player)
				if searched[player] or not canTake(ctx, player, p.Position, 14) then
					return
				end
				searched[player] = true -- each crewmate can search each room once
				give(ctx, player, room.Loot, p.Position)
			end)
		end
	end
	-- drift in (the house is far off while it moves; you climb on once it stops)
	local t0 = os.clock()
	while ctx.alive() do
		local t = math.clamp((os.clock() - t0) / H.InSeconds, 0, 1)
		local e = 1 - (1 - t) * (1 - t)
		local p = from:Lerp(stopAt, e)
		house:PivotTo(face(p))
		spot.Position = p + Vector3.new(0, 12, 0)
		if t >= 1 then
			break
		end
		task.wait(0.1)
	end
	for _, pr in prompts do
		pr.Enabled = true
	end
	-- stay, then sink
	local stay = math.max(0, ctx.seconds - H.InSeconds - H.SinkSeconds)
	local t1 = os.clock()
	while ctx.alive() and os.clock() - t1 < stay do
		task.wait(0.5)
	end
	if not ctx.alive() then
		return
	end
	ctx.tell("Sink", stopAt)
	local bubbles = house.PrimaryPart
	if bubbles then
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
		e.Size = NumberSequence.new(0.6, 0.2)
		e.Lifetime = NumberRange.new(1, 2)
		e.Speed = NumberRange.new(3, 6)
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = 25
		e.Parent = bubbles
	end
	local t2 = os.clock()
	while ctx.alive() and house.Parent do
		local t = math.clamp((os.clock() - t2) / H.SinkSeconds, 0, 1)
		house:PivotTo(face(stopAt - Vector3.new(0, H.SinkDepth * t * t, 0)) * CFrame.Angles(math.rad(6 * t), 0, math.rad(4 * t)))
		if t > 0.5 then
			for _, pr in prompts do
				pr.Enabled = false
			end
		end
		if t >= 1 then
			break
		end
		task.wait(0.1)
	end
	ctx.done()
end

-- Radio call ---------------------------------------------------------------------------------------------------------

local function runRadioCall(ctx: Ctx)
	local at = ringSpot(ctx.raft, E.RadioCall.Ring)
	local ok, camp = pcall(CampService.Strand, ctx.raft, at)
	if not ok or typeof(camp) ~= "Instance" then
		ctx.done()
		return
	end
	marker(ctx, at)
	while ctx.alive() do
		if not camp.Parent or camp:GetAttribute("Freed") == true then
			task.wait(2) -- the rescue scene plays first
			ctx.done()
			return
		end
		task.wait(1)
	end
end

-- Jelly bloom --------------------------------------------------------------------------------------------------------

local function spawnJelly(ctx: Ctx, edge: number): BasePart?
	local J = E.JellyBloom
	local a = rng:NextNumber(0, math.pi * 2)
	local out = edge + rng:NextNumber(J.Ring[1], J.Ring[2]) -- out from the raft's edge (never under the deck)
	local ok, jelly = pcall(DebrisService.Spawn, ctx.raft, "Jelly", Vector3.new(math.cos(a), 0, math.sin(a)) * out)
	if not ok or typeof(jelly) ~= "Instance" or not jelly:IsA("BasePart") then
		return nil
	end
	local body = CreatureParts.Neon
	local k = J.Size / body.Parts[1].Size.X
	local glow = if rng:NextNumber() < 0.5 then Color3.fromRGB(255, 120, 220) else Color3.fromRGB(110, 230, 255)
	local bell = body.Parts[1]
	jelly.Size = bell.Size * k
	jelly.Color = glow
	jelly.Transparency = 0
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = bell.Mesh
	mesh.TextureId = bell.Tex
	mesh.Scale = Vector3.one * k
	mesh.VertexColor = Vector3.new(glow.R, glow.G, glow.B) * 1.4
	mesh.Parent = jelly
	-- two tentacles hang under the bell (welded: they follow the drifting bell)
	for _, i in { 2, 5 } do
		local piece = body.Parts[i]
		if piece then
			local t = Instance.new("Part")
			t.Name = "Tentacle"
			t.Size = piece.Size * k
			t.Transparency = 0.15
			t.CanCollide, t.CanQuery, t.CanTouch, t.Massless = false, false, false, true
			t.CFrame = jelly.CFrame * CFrame.new((piece.At - bell.At) * k)
			local tm = Instance.new("SpecialMesh")
			tm.MeshType = Enum.MeshType.FileMesh
			tm.MeshId = piece.Mesh
			tm.TextureId = piece.Tex
			tm.Scale = Vector3.one * k
			tm.Parent = t
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = jelly
			weld.Part1 = t
			weld.Parent = t
			t.Parent = jelly
		end
	end
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 9
	light.Brightness = 1.6
	light.Parent = jelly
	jelly:SetAttribute("RaftName", ctx.raft.Name)
	table.insert(ctx.parts, jelly)
	return jelly
end

local function runJellyBloom(ctx: Ctx)
	local J = E.JellyBloom
	jellyRafts[ctx.raft] = ctx
	local jellies: { BasePart } = {}
	local lastSting: { [Player]: number } = {}
	marker(ctx, coreOf(ctx.raft))
	local edge = raftReach(ctx.raft)
	local spawned = 0 -- capped (MaxSpawns): caught jellies come back, but not forever (no coin farm)
	local nextFill = 0
	while ctx.alive() do
		local now = os.clock()
		if now >= nextFill then
			nextFill = now + 1
			for i = #jellies, 1, -1 do
				if not jellies[i].Parent then
					table.remove(jellies, i)
				end
			end
			if #jellies < J.Count and spawned < J.MaxSpawns then
				local j = spawnJelly(ctx, edge)
				if j then
					spawned += 1
					table.insert(jellies, j)
				end
			end
		end
		-- stings: a swimmer (not on the deck) touching a jelly
		for _, player in ctx.members() do
			local root, hum = rootOf(player)
			if root and hum and hum.SeatPart == nil and root.Position.Y < SURFACE + 2.2 and player:GetAttribute("Dodging") ~= true
				and now - (lastSting[player] or 0) >= J.StingCooldown then
				for _, j in jellies do
					if j.Parent and j:GetAttribute("HookedBy") == nil and (j.Position - root.Position).Magnitude <= J.StingRange then
						lastSting[player] = now
						GearService.Hurt(hum, J.StingDamage)
						ctx.tellOne(player, "Sting", j.Position)
						break
					end
				end
			end
		end
		task.wait(0.25)
	end
end

local function onJellyCaught(player: Player, _amount: number, jellyPart: BasePart): number
	local added = InventoryService.Add(player, "Coins", E.JellyBloom.CatchCoins)
	local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = Remotes and Remotes:FindFirstChild("RandomEvent")
	if remote and remote:IsA("RemoteEvent") and added > 0 then
		remote:FireClient(player, "Reward", { Coins = added }, jellyPart.Position)
	end
	return 1
end

-- Gulls circling -----------------------------------------------------------------------------------------------------

local function runGulls(ctx: Ctx)
	local G = E.Gulls
	local at = ringSpot(ctx.raft, G.Ring)
	marker(ctx, at)
	local m = Instance.new("Model")
	m.Name = "GullCrate"
	local crate = part(m, "Crate", Vector3.new(3.4, 2.6, 2.6), CFrame.new(at.X, SURFACE - G.Depth, at.Z) * CFrame.Angles(0.2, rng:NextNumber(0, 6), 0.15), Color3.fromRGB(205, 150, 80), Enum.Material.WoodPlanks)
	part(m, "Band", Vector3.new(3.5, 0.4, 2.7), crate.CFrame, Color3.fromRGB(255, 205, 60), Enum.Material.Metal)
	sparkles(crate, Color3.fromRGB(255, 240, 160), 5)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 120)
	glow.Range = 12
	glow.Brightness = 2
	glow.Parent = crate
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	bubbles.Size = NumberSequence.new(0.4, 0.1)
	bubbles.Lifetime = NumberRange.new(0.8, 1.2)
	bubbles.Speed = NumberRange.new(3, 4)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Rate = 4
	bubbles.Parent = crate
	m.Parent = ctx.folder
	table.insert(ctx.parts, m)
	local pr = prompt(crate, "Open", 0.5, 12)
	local opened = false
	pr.Triggered:Connect(function(player: Player)
		if opened or not canTake(ctx, player, crate.Position, 16) then
			return
		end
		opened = true
		giveCrew(ctx, G.Loot, crate.Position)
		ctx.done()
	end)
	while ctx.alive() do
		task.wait(1)
	end
end

-- Oil slick ----------------------------------------------------------------------------------------------------------

local function runOilSlick(ctx: Ctx)
	local O = E.OilSlick
	local core = coreOf(ctx.raft)
	local dir = currentDirection()
	local edge = raftReach(ctx.raft) -- Start / Closest / SafeGap are measured from the raft's edge
	local wobble = Vector3.new(-dir.Z, 0, dir.X) * rng:NextNumber(-30, 30)
	local start = core - dir * (edge + O.Start) + wobble
	local toward = flat(core - start)
	toward = if toward.Magnitude > 1e-3 then toward.Unit else dir
	local stop = core - toward * (edge + O.Closest)
	local m = Instance.new("Model")
	m.Name = "OilSlick"
	local flatDisc = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies with its round face up
	local main = part(m, "Slick", Vector3.new(0.2, 2, 2), CFrame.new(start), Color3.fromRGB(28, 24, 38), Enum.Material.SmoothPlastic)
	main.Reflectance = 0.25
	main:SetAttribute("Mult", O.Mult)
	main:SetAttribute("RaftName", ctx.raft.Name)
	main.Shape = Enum.PartType.Cylinder
	main:AddTag("OilSlick")
	local sheen = part(m, "Sheen", Vector3.new(0.2, 2, 2), CFrame.new(start), Color3.fromRGB(150, 90, 230), Enum.Material.Foil)
	sheen.Shape = Enum.PartType.Cylinder
	sheen.Transparency = 0.75
	local blobs: { { p: Part, off: Vector3, s: number } } = {}
	for i = 1, 3 do
		local a = (i / 3) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local b = part(m, "Blob" .. i, Vector3.new(0.2, 2, 2), CFrame.new(start), Color3.fromRGB(28, 24, 38), Enum.Material.SmoothPlastic)
		b.Shape = Enum.PartType.Cylinder
		b.Reflectance = 0.25
		table.insert(blobs, { p = b, off = Vector3.new(math.cos(a), 0, math.sin(a)), s = rng:NextNumber(0.45, 0.6) })
	end
	local buoy = part(m, "Buoy", Vector3.new(1.6, 2.2, 1.6), CFrame.new(start), Color3.fromRGB(240, 60, 50), Enum.Material.SmoothPlastic)
	local band = part(m, "BuoyBand", Vector3.new(1.7, 0.5, 1.7), CFrame.new(start), Color3.fromRGB(250, 250, 250), Enum.Material.SmoothPlastic)
	m.Parent = ctx.folder
	table.insert(ctx.parts, m)
	local spot = marker(ctx, start)
	local pr = prompt(buoy, "Light", 0.8, 12)
	local lit = false
	local radius = O.Radius[1]
	local center = start
	pr.Triggered:Connect(function(player: Player)
		if lit or not canTake(ctx, player, buoy.Position, 16) then
			return
		end
		if InventoryService.Get(player, O.Needs) <= 0 and InventoryService.Get(player, "Lantern") <= 0 then
			ctx.tellOne(player, "Need", O.Needs)
			return
		end
		lit = true
		local gapToRaft = flat(center - core).Magnitude - radius - edge
		local safe = gapToRaft >= O.SafeGap
		ctx.tell("Flash", center, radius, safe)
		if safe then
			giveCrew(ctx, { Coins = O.Coins }, center)
		else
			-- too close: the flash scorches the raft floors it reaches (never the core)
			for _, piece in ctx.raft:GetChildren() do
				local gx, gz = piece:GetAttribute("GridX"), piece:GetAttribute("GridZ")
				if piece:IsA("BasePart") and typeof(gx) == "number" and typeof(gz) == "number"
					and piece:GetAttribute("PieceType") ~= "Core" and flat(piece.Position - center).Magnitude <= radius + 12 then
					RaftService.Damage(ctx.raft, gx, gz, O.FlareDamage)
				end
			end
		end
		ctx.done()
	end)
	local t0 = os.clock()
	local travel = ctx.seconds * 0.7
	while ctx.alive() do
		local t = math.clamp((os.clock() - t0) / travel, 0, 1)
		center = start:Lerp(stop, t)
		radius = O.Radius[1] + (O.Radius[2] - O.Radius[1]) * math.clamp((os.clock() - t0) / ctx.seconds, 0, 1)
		local y = SURFACE + 0.12
		main.Size = Vector3.new(0.2, radius * 2, radius * 2)
		main.CFrame = CFrame.new(center.X, y, center.Z) * flatDisc
		main:SetAttribute("Radius", radius)
		sheen.Size = Vector3.new(0.2, radius * 1.4, radius * 1.4)
		sheen.CFrame = CFrame.new(center.X, y + 0.05, center.Z) * flatDisc
		for _, b in blobs do
			local r = radius * b.s
			b.p.Size = Vector3.new(0.2, r * 2, r * 2)
			b.p.CFrame = CFrame.new(Vector3.new(center.X, y - 0.02, center.Z) + b.off * radius * 0.75) * flatDisc
		end
		-- the buoy floats at the far edge (away from the raft): light it from out there
		local away = center - toward * (radius + 1.5)
		local bob = math.sin(os.clock() * 2) * 0.2
		buoy.CFrame = CFrame.new(away.X, SURFACE + 0.6 + bob, away.Z)
		band.CFrame = buoy.CFrame
		spot.Position = Vector3.new(away.X, SURFACE + 2, away.Z)
		task.wait(0.25)
	end
end

-- API ----------------------------------------------------------------------------------------------------------------

-- More kinds run in other modules (SeaEventsMoreService): they register here, and every call below is handed on to
-- the module that owns the kind. They build with the same helpers (Kit), so every event looks and behaves alike.
local extra: { [string]: any } = {}

function SeaEventsService.Extend(kinds: { string }, owner: any)
	for _, kind in kinds do
		extra[kind] = owner
	end
end

SeaEventsService.Kit = {
	SURFACE = SURFACE,
	rng = rng,
	flat = flat,
	currentDirection = currentDirection,
	coreOf = coreOf,
	traderSpot = traderSpot,
	raftReach = raftReach,
	ringSpot = ringSpot,
	part = part,
	marker = marker,
	sparkles = sparkles,
	prompt = prompt,
	rootOf = rootOf,
	canTake = canTake,
	give = give,
	giveCrew = giveCrew,
	glide = glide,
	lootSack = lootSack,
	tideThing = tideThing,
}

function SeaEventsService.Has(kind: string): boolean
	return KINDS[kind] ~= nil or extra[kind] ~= nil
end

function SeaEventsService.CanRun(kind: string, raft: Model): boolean
	local owner = extra[kind]
	if owner then
		local ok, yes = pcall(owner.CanRun, kind, raft)
		return ok and yes == true
	end
	if kind == "RadioCall" then
		local ok, spare = pcall(CampService.HasSpare, raft)
		return ok and spare == true and Config.CAMP.Enabled == true
	end
	return KINDS[kind] ~= nil
end

function SeaEventsService.Seconds(kind: string): number
	if extra[kind] then
		return extra[kind].Seconds(kind)
	end
	local k = KINDS[kind]
	return if k then k.seconds else 60
end

function SeaEventsService.LogText(kind: string): string?
	if extra[kind] then
		return extra[kind].LogText(kind)
	end
	local k = KINDS[kind]
	return k and k.log
end

-- Waits until the event's hour (only the jelly bloom has one: dusk), while alive() stays true. Never longer than a
-- day (a place without the day cycle, e.g. a test place, still gets its bloom instead of blocking every event).
function SeaEventsService.WaitForStart(kind: string, alive: () -> boolean)
	if extra[kind] then
		extra[kind].WaitForStart(kind, alive)
		return
	end
	if kind ~= "JellyBloom" then
		return
	end
	local giveUp = os.clock() + Config.DAY_SECONDS
	while alive() and os.clock() < giveUp and workspace:GetAttribute("IsNight") ~= true
		and Lighting.ClockTime < E.JellyBloom.DuskClock do
		task.wait(1)
	end
end

function SeaEventsService.Run(ctx: Ctx)
	local kind = ctx.kind
	if extra[kind] then
		extra[kind].Run(ctx)
	elseif kind == "LowTide" then
		runLowTide(ctx)
	elseif kind == "ColdSnap" then
		runColdSnap(ctx)
	elseif kind == "DriftHouse" then
		runDriftHouse(ctx)
	elseif kind == "RadioCall" then
		runRadioCall(ctx)
	elseif kind == "JellyBloom" then
		runJellyBloom(ctx)
	elseif kind == "Gulls" then
		runGulls(ctx)
	elseif kind == "OilSlick" then
		runOilSlick(ctx)
	end
end

-- Called once when the event ends (time up, done early, or nobody left on the raft).
function SeaEventsService.Cleanup(ctx: Ctx)
	if extra[ctx.kind] then
		pcall(extra[ctx.kind].Cleanup, ctx)
	end
	if ctx.kind == "ColdSnap" then
		endColdSnap(ctx)
	elseif ctx.kind == "JellyBloom" and jellyRafts[ctx.raft] == ctx then
		jellyRafts[ctx.raft] = nil
	end
	local list = ctx.parts
	ctx.parts = {}
	for _, inst in list do
		if inst.Parent and inst:IsA("Model") and ctx.kind == "LowTide" and ctx.raft.Parent then
			-- the tide comes back: the things sink again, then go
			task.spawn(function()
				local from = inst:GetPivot()
				glide(inst, from, from * CFrame.new(0, -E.LowTide.Rise - 2, 0), 4, function(): boolean
					return true
				end)
				inst:Destroy()
			end)
		else
			inst:Destroy()
		end
	end
end

function SeaEventsService.Init() end

function SeaEventsService.Start()
	DebrisService.SetCatchHandler("Jelly", onJellyCaught)
end

return SeaEventsService
