--!strict
-- Iguanas: small land pests on dry roofs (story.md "Iguanas"; Config "-- Iguanas"). The server runs them all.
-- Each iguana lives on one "perch": a flat roof top. By day it wanders there; a player close by and level with the
-- roof makes it hiss (State "Hiss", the tell), then it runs at them (State "Chase") and nips for low damage. It never
-- leaves its perch, so you can always step off the roof. One hit flops it into the water (State "Flop").
-- Where they live (groups):
--   * places in Config.IGUANA_PLACES around each raft: template parts tagged IguanaSpot, else the flat roof parts of
--     the place's Loot buildings (the server has no place geometry: places are drawn by clients, so the perch is
--     worked out from the template in ReplicatedStorage.MapTemplates). Woken when a player comes near.
--   * any workspace part tagged IguanaSpot (e.g. drifter decks; attribute Count = how many, default 1).
--   * by day, now and then, one on an edge piece of a raft in play.
-- Iguanas are Models in workspace.Iguanas, attributes State, Group; PrimaryPart "Body".
-- Client request: ReplicatedStorage.Remotes.IguanaRequest:FireServer("Hit", iguanaModel)
--   The server checks a live iguana, cooldown (IGUANA_HIT_COOLDOWN), range (IGUANA_HIT_RANGE), the player alive.
--   It answers IguanaRequest:FireClient(player, "Hit", ok, reason)  -- reason: "flopped" | why not.
-- Server API: IguanaService.SpawnOn(part: BasePart): Model?   -- one iguana on the top of any part (tests, events)
--             IguanaService.Count(): number
--             IguanaService.Knock(model: Model): boolean   -- flop it into the water (a tame dog's bite, DogService)
--             IguanaService.SetCold(check?, onCatch?)  -- cold snap (RandomEventService / SeaEventsService): an iguana
--               whose perch check(position) says true is stiff (model attribute "Cold"): slow, never hisses or chases,
--               easier to reach (Config.EVENTS.ColdSnap.HitRangeMult); bonking one calls onCatch(player, position).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LookRetry = require(Shared:WaitForChild("LookRetry"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Places = require(Shared:WaitForChild("Places"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local WaterReaction = require(script.Parent.Parent:WaitForChild("WaterReaction"))
local MutationService = require(script.Parent:WaitForChild("MutationService"))
local SolidService = require(script.Parent:WaitForChild("SolidService")) :: any
local GearService = require(script.Parent:WaitForChild("GearService"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))

local IguanaService = {}

export type Perch = { cf: CFrame, half: Vector2, part: BasePart? } -- cf = top centre (level), half = half size along X/Z
type Group = {
	key: string,
	centre: Vector3?, -- woken by players near this (nil = always awake, e.g. tagged workspace parts)
	perches: { Perch },
	slots: number,
	iguanas: { [Model]: boolean },
	nextSpawn: number,
	lastNear: number,
	raft: Model?, -- the raft deck group
}
type Iguana = {
	model: Model,
	body: BasePart,
	group: Group,
	perch: Perch,
	pos: Vector2, -- position on the perch (local X/Z)
	yaw: number,
	state: string,
	stateUntil: number,
	wanderTo: Vector2?,
	target: Player?,
	lastNip: number,
	chaseNips: number?, -- nips this chase (Config.IGUANA_NIPS_PER_CHASE)
	restUntil: number?, -- after a chase it ignores players until then
	dead: boolean,
	moving: boolean, -- walked this tick (waddle)
}

local folder: Folder
local requestEvent: RemoteEvent
local iguanas: { [Model]: Iguana } = {}
local groups: { [string]: Group } = {}
local lastHit: { [Player]: number } = {}
local rng = Random.new()
local nextKey = 0 -- unique keys for tagged-part groups
local coldCheck: ((Vector3) -> boolean)? = nil -- cold snap: true = iguanas there are stiff
local coldCatch: ((Player, Vector3) -> ())? = nil

local function isCold(ig: Iguana): boolean
	local check = coldCheck
	local cold = check ~= nil and check(ig.perch.cf.Position)
	if (ig.model:GetAttribute("Cold") == true) ~= cold then
		ig.model:SetAttribute("Cold", if cold then true else nil) -- clients put a frost mark on it
	end
	return cold
end

local meshTemplate: MeshPart? = nil -- Config.IGUANA_MESH, loaded once in Start (nil = blocks only)

local GREEN = Color3.fromRGB(96, 168, 74)
local DARK = Color3.fromRGB(60, 120, 52)

local function count(): number
	local n = 0
	for _ in iguanas do
		n += 1
	end
	return n
end

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
end

-- Look -----------------------------------------------------------------------------------------------------------

local function block(model: Model, name: string, size: Vector3, offset: CFrame, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = name == "Body"
	p.CastShadow = false
	p.CFrame = offset
	p.Parent = model
	return p
end

-- A chunky cartoon iguana, pivot at its feet, facing -Z. The blocks are the fallback look; once the Studio AI mesh
-- (Config.IGUANA_MESH) is loaded they turn invisible and Body stays as the hit box.
local function buildModel(): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "Iguana"
	local body = block(model, "Body", Vector3.new(1.3, 0.8, 2.4), CFrame.new(0, 0.9, 0), GREEN)
	block(model, "Head", Vector3.new(0.9, 0.75, 1.1), CFrame.new(0, 1.15, -1.6), GREEN)
	block(model, "Snout", Vector3.new(0.7, 0.45, 0.5), CFrame.new(0, 1.05, -2.35), GREEN)
	block(model, "Dewlap", Vector3.new(0.25, 0.55, 0.6), CFrame.new(0, 0.6, -1.6), Color3.fromRGB(240, 150, 60))
	for _, x in { -0.3, 0.3 } do
		block(model, "Eye", Vector3.new(0.18, 0.22, 0.22), CFrame.new(x * 1.45, 1.35, -1.9), Color3.fromRGB(30, 30, 30))
	end
	block(model, "Tail1", Vector3.new(0.7, 0.5, 1.6), CFrame.new(0, 0.8, 1.9), DARK)
	block(model, "Tail2", Vector3.new(0.4, 0.35, 1.8), CFrame.new(0, 0.7, 3.5), GREEN)
	block(model, "Tail3", Vector3.new(0.25, 0.25, 1.4), CFrame.new(0, 0.65, 5), DARK)
	for i, z in { -0.9, -0.3, 0.3, 0.9 } do
		block(model, "Spike", Vector3.new(0.12, 0.35 - i * 0.04, 0.3), CFrame.new(0, 1.45 - i * 0.02, z), DARK)
	end
	for _, leg in { { -0.8, -0.8 }, { 0.8, -0.8 }, { -0.8, 0.8 }, { 0.8, 0.8 } } do
		block(model, "Leg", Vector3.new(0.4, 0.6, 0.45), CFrame.new(leg[1], 0.3, leg[2]), DARK)
	end
	model.PrimaryPart = body
	body.PivotOffset = CFrame.new(0, -0.9, 0) -- the pivot is at its feet: it stands on the perch top
	local template = meshTemplate
	if template then
		local look = Config.IGUANA_MESH
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				part.Transparency = 1
			end
		end
		local mesh = template:Clone()
		mesh.Name = "Look"
		mesh.CFrame = CFrame.new(0, look.Size.Y / 2 + look.Lift, 0) * CFrame.Angles(0, math.rad(look.Yaw), 0)
		mesh.Parent = model
	end
	return model, body
end

-- Perches ----------------------------------------------------------------------------------------------------------

local function perchOfPart(part: BasePart, toWorld: (CFrame) -> CFrame): Perch?
	local cf = toWorld(part.CFrame)
	if cf.UpVector.Y < 0.95 then
		return nil -- slanted or turned on its side
	end
	local top = cf * CFrame.new(0, part.Size.Y / 2, 0)
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if look.Magnitude < 1e-3 then
		look = Vector3.new(0, 0, -1)
	end
	local level = CFrame.lookAt(top.Position, top.Position + look.Unit)
	local half = Vector2.new(math.max(part.Size.X / 2 - 1, 0.5), math.max(part.Size.Z / 2 - 1, 0.5))
	return { cf = level, half = half, part = nil }
end

-- Flat roof perches among the parts under `root`: tagged IguanaSpot parts if any, else the highest flat block parts.
local function perchesIn(root: Instance, toWorld: (CFrame) -> CFrame): { Perch }
	local tagged, flat = {}, {}
	local maxTop = -math.huge
	local list = root:GetDescendants()
	if root:IsA("BasePart") then
		table.insert(list, root)
	end
	for _, d in list do
		if d:IsA("BasePart") then
			if CollectionService:HasTag(d, "IguanaSpot") then
				table.insert(tagged, d)
			elseif d:IsA("Part") and d.Shape == Enum.PartType.Block and d.Transparency < 1
				and d.Size.X * d.Size.Z >= Config.IGUANA_PERCH_MIN_AREA and d.CFrame.UpVector.Y > 0.95 then
				local top = d.Position.Y + d.Size.Y / 2
				table.insert(flat, d)
				maxTop = math.max(maxTop, top)
			end
		end
	end
	local out = {}
	for _, p in (if #tagged > 0 then tagged else flat) do
		if #tagged > 0 or p.Position.Y + p.Size.Y / 2 >= maxTop - 4 then
			local perch = perchOfPart(p, toWorld)
			if perch and perch.cf.Y > Config.RAFT_DECK_Y + 1 then
				table.insert(out, perch)
			end
		end
	end
	return out
end

local function templateFor(name: string): Instance?
	local root = ReplicatedStorage:FindFirstChild("MapTemplates")
	local act = root and root:FindFirstChild("Act1")
	return act and act:FindFirstChild(name)
end

local function bboxCentre(inst: Instance): Vector3
	if inst:IsA("Model") then
		return (inst:GetBoundingBox()).Position
	end
	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			minV = minV:Min(d.Position - d.Size / 2)
			maxV = maxV:Max(d.Position + d.Size / 2)
		end
	end
	return if minV.X <= maxV.X then (minV + maxV) / 2 else Vector3.zero
end

-- A perch checked against the roof as drawn (SolidService.Feet; boss 2026-12-14 "some npcs were in air if on top of
-- roof"): the block it came from can be walk-through decor, sit under a mesh roof, or stick out past the roof edge.
-- Feet go on the real surface; something over the middle (a sign, an AC box, a higher roof) = not a perch; a perch
-- whose corners aren't on the same surface shrinks to its middle.
local function groundPerch(p: Perch, town: Vector3): Perch?
	local opts = { town = town, search = false }
	local mid = SolidService.Feet(p.cf.Position, opts)
	if not mid or mid.Y > p.cf.Y + 1.5 then
		return nil
	end
	local function same(x: number, z: number): boolean
		local f = SolidService.Feet((p.cf * CFrame.new(x, 0, z)).Position, opts)
		return f ~= nil and math.abs(f.Y - mid.Y) <= 0.6
	end
	local h = p.half
	local half = h
	if not (same(h.X, h.Y) and same(-h.X, h.Y) and same(h.X, -h.Y) and same(-h.X, -h.Y)) then
		half = Vector2.new(math.min(h.X, 1.5), math.min(h.Y, 1.5))
	end
	return { cf = p.cf + Vector3.new(0, mid.Y - p.cf.Y, 0), half = half, part = p.part }
end

-- Perches of one place around a raft origin (same placement as Places.LootSpots / PlacesView).
local function rawPerches(entry: Places.Entry, origin: Vector3): { Perch }
	local centre = origin + Places.Offset(entry.Bearing, entry.Distance)
	local out: { Perch } = {}
	if entry.Built then
		for _, piece in Places.Pieces(entry) do
			if piece.lootId then
				local t = piece.template
				local pivot = if t:IsA("PVInstance") then (t :: PVInstance):GetPivot() else CFrame.new(bboxCentre(t))
				local function toWorld(cf: CFrame): CFrame
					return CFrame.new(centre) * piece.cframe * pivot:ToObjectSpace(cf)
				end
				for _, p in perchesIn(t, toWorld) do
					table.insert(out, p)
				end
			end
		end
		return out
	end
	local t = templateFor(entry.Name)
	if not t then
		return out
	end
	local c = bboxCentre(t)
	-- The place is drawn Places.Sink(entry) studs lower than its template (Places.Pieces, PlacesView), so the roofs
	-- are too. Without it iguanas and dogs stood that many studs up in the air over the roof (boss 2026-12-11:
	-- "lizards and dogs in air"). Roofs that end up under the water are dropped by perchesIn. Not tested.
	local sink = Places.Sink(entry)
	local function toWorld(cf: CFrame): CFrame
		return cf + Vector3.new(centre.X - c.X, -sink, centre.Z - c.Z)
	end
	local tagged = false
	for _, d in t:GetDescendants() do
		if CollectionService:HasTag(d, "IguanaSpot") then
			tagged = true
			break
		end
	end
	if tagged then
		return perchesIn(t, toWorld)
	end
	for _, childName in entry.Loot or {} do
		local child = t:FindFirstChild(childName, true)
		if child then
			for _, p in perchesIn(child, toWorld) do
				table.insert(out, p)
			end
		end
	end
	return out
end

local function placePerches(entry: Places.Entry, origin: Vector3): { Perch }
	local out: { Perch } = {}
	for _, p in rawPerches(entry, origin) do
		local ok, g = pcall(groundPerch, p, origin)
		if not ok then
			table.insert(out, p) -- the check failed: keep the old perch
		elseif g then
			table.insert(out, g)
		end
	end
	return out
end

-- Iguanas ----------------------------------------------------------------------------------------------------------

local function worldOf(ig: Iguana): CFrame
	local at = ig.perch.cf * CFrame.new(ig.pos.X, 0, ig.pos.Y)
	return CFrame.new(at.Position) * CFrame.Angles(0, ig.yaw, 0)
end

local function setState(ig: Iguana, state: string, untilTime: number?)
	ig.state = state
	ig.stateUntil = untilTime or 0
	ig.model:SetAttribute("State", state)
end

local function removeIguana(ig: Iguana)
	if ig.dead then
		return
	end
	ig.dead = true
	iguanas[ig.model] = nil
	ig.group.iguanas[ig.model] = nil
	ig.model:Destroy()
end

local function spawnOn(group: Group, perch: Perch): Model?
	if count() >= Config.IGUANA_MAX_TOTAL then
		return nil
	end
	local model, body = buildModel()
	local ig: Iguana = {
		model = model,
		body = body,
		group = group,
		perch = perch,
		pos = Vector2.new(rng:NextNumber(-perch.half.X, perch.half.X), rng:NextNumber(-perch.half.Y, perch.half.Y)),
		yaw = rng:NextNumber(0, math.pi * 2),
		state = "Idle",
		stateUntil = 0,
		wanderTo = nil,
		target = nil,
		lastNip = 0,
		dead = false,
		moving = false,
	}
	model:SetAttribute("Group", group.key)
	model:SetAttribute("State", "Idle")
	model:PivotTo(worldOf(ig))
	MutationService.Apply(model, "Iguana", model:GetPivot().Position) -- a mutated one (Config.MUTATIONS): its Move + Drop
	model.Parent = folder
	iguanas[model] = ig
	group.iguanas[model] = true
	return model
end

-- One hit: it jumps off its perch and drops into the sea, then goes.
local function flop(ig: Iguana)
	if ig.dead or ig.state == "Flop" then
		return
	end
	setState(ig, "Flop")
	ig.group.nextSpawn = os.clock() + Config.IGUANA_RESPAWN_SECONDS
	local start = worldOf(ig)
	local out = Vector3.new(ig.pos.X, 0, ig.pos.Y)
	local dir = if out.Magnitude > 0.1 then ig.perch.cf:VectorToWorldSpace(out.Unit) else -start.LookVector
	local sea = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET - 0.6
	task.spawn(function()
		local t0 = os.clock()
		local duration = 0.9
		while os.clock() - t0 < duration and not ig.dead do
			local a = (os.clock() - t0) / duration
			local p = start.Position + dir * (8 * a)
			local y = start.Y + (sea - start.Y) * a * a + 4 * a * (1 - a)
			ig.model:PivotTo(CFrame.new(p.X, y, p.Z) * CFrame.Angles(math.pi * a, ig.yaw, 0))
			task.wait()
		end
		-- in the water it swims off, away from where it was knocked (brother A 2026-12-11: "unless caught in water
		-- and swim"): never back up onto a roof or a raft; out of sight it's gone
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
		local at = start.Position + dir * 8
		local yaw = math.atan2(-away.X, -away.Z)
		local s0 = os.clock()
		while os.clock() - s0 < Config.IGUANA_SWIM_SECONDS and not ig.dead and ig.model.Parent do
			local t = os.clock() - s0
			local wobble = math.sin(t * 9) * 0.25
			local p = at + away * (Config.IGUANA_SWIM_SPEED * t)
			ig.model:PivotTo(CFrame.new(p.X, sea + 0.15 + math.sin(t * 4) * 0.08, p.Z) * CFrame.Angles(0, yaw + wobble, 0))
			task.wait()
		end
		removeIguana(ig)
	end)
end

local function playerRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

-- Nearest live player level with the perch within `range` (flat studs from the iguana).
-- On its own roof / deck? (Config.MONSTER_PERIMETER_MARGIN)
local function onPerch(perch: Perch, at: Vector3): boolean
	local p = perch.cf:PointToObjectSpace(at)
	local edge = Config.MONSTER_PERIMETER_MARGIN
	return math.abs(p.X) <= perch.half.X + edge and math.abs(p.Z) <= perch.half.Y + edge
end
IguanaService.OnPerch = onPerch

local function nearestPlayer(ig: Iguana, range: number): (Player?, BasePart?, Humanoid?)
	local here = worldOf(ig).Position
	local best, bestRoot, bestHum, bestD = nil, nil, nil, range
	for _, player in Players:GetPlayers() do
		local root, hum = playerRoot(player)
		if root and hum and not GearService.IsSafe(player) then -- leaves players in the intro / a movie alone
			local dy = root.Position.Y - 3 - ig.perch.cf.Y
			local d = Vector3.new(root.Position.X - here.X, 0, root.Position.Z - here.Z).Magnitude
			if math.abs(dy) <= Config.IGUANA_VERTICAL_RANGE and d <= bestD and onPerch(ig.perch, root.Position) then
				best, bestRoot, bestHum, bestD = player, root, hum, d
			end
		end
	end
	return best, bestRoot, bestHum
end

local function clampToPerch(ig: Iguana, v: Vector2): Vector2
	local h = ig.perch.half
	return Vector2.new(math.clamp(v.X, -h.X, h.X), math.clamp(v.Y, -h.Y, h.Y))
end

local function moveToward(ig: Iguana, goal: Vector2, speed: number, dt: number): number
	local delta = goal - ig.pos
	local dist = delta.Magnitude
	if dist > 0.05 then
		local stepLen = math.min(dist, speed * dt)
		ig.pos += delta.Unit * stepLen
		ig.moving = true
		-- Face the way it walks (perch space -> world yaw).
		local worldDir = ig.perch.cf:VectorToWorldSpace(Vector3.new(delta.X, 0, delta.Y))
		ig.yaw = math.atan2(-worldDir.X, -worldDir.Z)
	end
	return dist
end

-- Moves without a rig: a side-to-side waddle while walking, rearing up on its back legs while it hisses.
local function pose(ig: Iguana, now: number): CFrame
	if ig.state == "Hiss" then
		local back = CFrame.new(0, 0, Config.IGUANA_HISS_PIVOT_BACK)
		return back * CFrame.Angles(math.rad(Config.IGUANA_HISS_REAR_DEGREES), 0, 0) * back:Inverse()
	elseif ig.moving then
		local rate = if ig.state == "Chase" then Config.IGUANA_WADDLE_RATE_RUN else Config.IGUANA_WADDLE_RATE_WALK
		local swing = math.sin(now * rate)
		return CFrame.new(0, math.abs(swing) * Config.IGUANA_WADDLE_BOB, 0)
			* CFrame.Angles(0, swing * math.rad(Config.IGUANA_WADDLE_DEGREES), 0)
	end
	return CFrame.identity
end

local function step(ig: Iguana, dt: number, now: number)
	if ig.state == "Flop" then
		return
	end
	ig.moving = false
	local perchPart = ig.perch.part
	if perchPart and not perchPart.Parent then
		flop(ig) -- its raft piece broke
		return
	end
	local cold = isCold(ig)
	if cold and ig.state ~= "Idle" then
		ig.target = nil -- too stiff to hiss or chase
		setState(ig, "Idle", now + 1)
	end
	if ig.state == "Hiss" then
		if now >= ig.stateUntil then
			setState(ig, "Chase")
		end
	elseif ig.state == "Chase" then
		local target = ig.target
		local root, hum = nil, nil
		if target and target.Parent then
			root, hum = playerRoot(target)
		end
		local here = worldOf(ig).Position
		local flatD = if root then Vector3.new(root.Position.X - here.X, 0, root.Position.Z - here.Z).Magnitude else math.huge
		local dy = if root then root.Position.Y - 3 - ig.perch.cf.Y else math.huge
		if not (root and hum) or flatD > Config.IGUANA_GIVE_UP_RANGE or math.abs(dy) > Config.IGUANA_VERTICAL_RANGE or isNight()
			or not onPerch(ig.perch, (root :: BasePart).Position) then
			ig.target = nil
			setState(ig, "Idle", now + 2)
		else
			local localP = ig.perch.cf:PointToObjectSpace((root :: BasePart).Position)
			moveToward(ig, clampToPerch(ig, Vector2.new(localP.X, localP.Z)), Config.IGUANA_RUN_SPEED, dt)
			here = worldOf(ig).Position
			flatD = Vector3.new(root.Position.X - here.X, 0, root.Position.Z - here.Z).Magnitude
			if flatD <= Config.IGUANA_NIP_RANGE and now - ig.lastNip >= Config.IGUANA_NIP_COOLDOWN then
				ig.lastNip = now
				if (hum :: Humanoid).Health - Config.IGUANA_NIP_DAMAGE >= Config.IGUANA_MIN_HEALTH then
					GearService.Hurt(hum :: Humanoid, Config.IGUANA_NIP_DAMAGE)
				end
				ig.model:SetAttribute("Nips", ((ig.model:GetAttribute("Nips") :: number?) or 0) + 1) -- clients can flash
				ig.chaseNips = (ig.chaseNips or 0) + 1
				if ig.chaseNips >= Config.IGUANA_NIPS_PER_CHASE then
					ig.chaseNips = 0
					ig.target = nil
					ig.restUntil = now + Config.IGUANA_REST_SECONDS
					setState(ig, "Idle", now + 2)
				end
			end
		end
	else -- Idle: wander slowly, notice players by day (not while resting after a chase)
		if not cold and not isNight() and now >= (ig.restUntil or 0) then
			local player = nearestPlayer(ig, Config.IGUANA_NOTICE_RANGE)
			if player then
				ig.target = player
				local root = playerRoot(player)
				if root then
					local localP = ig.perch.cf:PointToObjectSpace(root.Position)
					local d = Vector2.new(localP.X, localP.Z) - ig.pos
					local worldDir = ig.perch.cf:VectorToWorldSpace(Vector3.new(d.X, 0, d.Y))
					ig.yaw = math.atan2(-worldDir.X, -worldDir.Z)
				end
				setState(ig, "Hiss", now + Config.IGUANA_HISS_SECONDS)
				ig.model:PivotTo(worldOf(ig))
				return
			end
		end
		if now >= ig.stateUntil then
			if ig.wanderTo == nil then
				local h = ig.perch.half
				ig.wanderTo = Vector2.new(rng:NextNumber(-h.X, h.X), rng:NextNumber(-h.Y, h.Y))
			end
			local speed = Config.IGUANA_WALK_SPEED * (if cold then Config.EVENTS.ColdSnap.IguanaSpeedMult else 1)
			if moveToward(ig, ig.wanderTo :: Vector2, speed, dt) <= 0.1 then
				ig.wanderTo = nil
				ig.stateUntil = now + rng:NextNumber(1.5, 4) -- sun-bathe a bit
			end
		end
	end
	ig.model:PivotTo(worldOf(ig) * pose(ig, now))
end

-- Groups -----------------------------------------------------------------------------------------------------------

local function anyPlayerNear(centre: Vector3, range: number): boolean
	for _, player in Players:GetPlayers() do
		local root = playerRoot(player)
		if root and Vector3.new(root.Position.X - centre.X, 0, root.Position.Z - centre.Z).Magnitude <= range then
			return true
		end
	end
	return false
end

local function groupCount(group: Group): number
	local n = 0
	for _ in group.iguanas do
		n += 1
	end
	return n
end

local function clearGroup(group: Group)
	for model in group.iguanas do
		local ig = iguanas[model]
		if ig then
			removeIguana(ig)
		end
	end
end

local function tickGroup(group: Group, now: number)
	if #group.perches == 0 then
		return
	end
	local centre = group.centre
	local awake = true
	if centre then
		if anyPlayerNear(centre, Config.IGUANA_WAKE_RANGE) then
			group.lastNear = now
		elseif now - group.lastNear > Config.IGUANA_SLEEP_SECONDS and not anyPlayerNear(centre, Config.IGUANA_SLEEP_RANGE) then
			if next(group.iguanas) then
				clearGroup(group)
				group.nextSpawn = 0
			end
			awake = false
		else
			awake = next(group.iguanas) ~= nil -- in between: keep what is there, add nothing
		end
	end
	if awake and not isNight() and now >= group.nextSpawn and groupCount(group) < group.slots then
		spawnOn(group, group.perches[rng:NextInteger(1, #group.perches)])
	end
end

local function makePlaceGroups(raft: Model)
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return
	end
	local origin = Places.TownOf(raft) or Vector3.new(x, 0, z) -- places sit round the town centre
	for _, entry in Places.List() do
		local slots = Config.IGUANA_PLACES[entry.Name]
		local key = `{raft.Name}:{entry.Name}`
		if slots and not groups[key] then
			local perches = placePerches(entry, origin)
			if #perches > 0 then
				groups[key] = {
					key = key,
					centre = origin + Places.Offset(entry.Bearing, entry.Distance),
					perches = perches,
					slots = slots,
					iguanas = {},
					nextSpawn = 0,
					lastNear = -math.huge,
					raft = raft,
				}
			end
		end
	end
end

local function dropRaftGroups(raft: Model)
	for key, group in groups do
		if group.raft == raft then
			clearGroup(group)
			groups[key] = nil
		end
	end
end

-- An edge foundation piece of a raft (not the core), or nil.
local function edgePiece(raft: Model): BasePart?
	local cells: { [string]: BasePart } = {}
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and typeof(child:GetAttribute("GridX")) == "number" then
			cells[child.Name] = child
		end
	end
	local edges = {}
	for name, part in cells do
		local gx, gz = part:GetAttribute("GridX") :: number, part:GetAttribute("GridZ") :: number
		if not (gx == 0 and gz == 0) and part:GetAttribute("PieceType") == "Foundation" then
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				if not cells[`{gx + d[1]},{gz + d[2]}`] then
					table.insert(edges, part)
					break
				end
			end
		end
	end
	return if #edges > 0 then edges[rng:NextInteger(1, #edges)] else nil
end

local function raftVisit(raft: Model)
	local key = `{raft.Name}:Deck`
	local group = groups[key]
	if group and next(group.iguanas) then
		return -- one at a time
	end
	local hasPlayer = false
	for _, player in Players:GetPlayers() do
		local root = playerRoot(player)
		if root and (root.Position - raft:GetPivot().Position).Magnitude < 120 then
			hasPlayer = true
			break
		end
	end
	if not hasPlayer or rng:NextNumber() > Config.IGUANA_RAFT_CHANCE then
		return
	end
	local piece = edgePiece(raft)
	if not piece then
		return
	end
	local perch = perchOfPart(piece, function(cf)
		return cf
	end)
	if not perch then
		return
	end
	perch.part = piece
	if not group then
		-- slots 0: tickGroup never refills the deck; only raftVisit puts one there
		group = { key = key, centre = nil, perches = {}, slots = 0, iguanas = {}, nextSpawn = 0, lastNear = 0, raft = raft }
		groups[key] = group
	end
	spawnOn(group :: Group, perch)
end

-- Tagged workspace parts (drifter decks etc.).
local function onTagged(inst: Instance)
	task.defer(function()
		if not (inst:IsA("BasePart") and inst:IsDescendantOf(workspace)) then
			return
		end
		local map = workspace:FindFirstChild("Map")
		if map and inst:IsDescendantOf(map) then
			return -- a template still in the shared place's Map folder
		end
		local perch = perchOfPart(inst, function(cf)
			return cf
		end)
		if not perch then
			return
		end
		perch.part = inst
		nextKey += 1
		local key = `Spot:{inst.Name}:{nextKey}`
		local n = inst:GetAttribute("Count")
		groups[key] = {
			key = key,
			centre = inst.Position,
			perches = { perch },
			slots = if typeof(n) == "number" then n else 1,
			iguanas = {},
			nextSpawn = 0,
			lastNear = -math.huge,
			raft = nil,
		}
		inst.AncestryChanged:Connect(function()
			if not inst:IsDescendantOf(workspace) and groups[key] then
				clearGroup(groups[key])
				groups[key] = nil
			end
		end)
	end)
end

-- Hits -------------------------------------------------------------------------------------------------------------

local function reply(player: Player, ok: boolean, reason: string)
	requestEvent:FireClient(player, "Hit", ok, reason)
end

local function onRequest(player: Player, action: unknown, target: unknown)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action ~= "Hit" then
		return
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	if not gun and now - (lastHit[player] or 0) < Config.IGUANA_HIT_COOLDOWN then
		return
	end
	if not gun then
		lastHit[player] = now
	end
	local root = playerRoot(player)
	if not root then
		reply(player, false, "dead")
		return
	end
	if typeof(target) ~= "Instance" then
		reply(player, false, "no iguana")
		return
	end
	local model: Instance = target
	if model:IsA("BasePart") and model.Parent then
		model = model.Parent
	end
	local ig = if model:IsA("Model") then iguanas[model] else nil
	if not ig or ig.dead or ig.state == "Flop" then
		reply(player, false, "no iguana")
		return
	end
	local cold = ig.model:GetAttribute("Cold") == true
	local range = Config.IGUANA_HIT_RANGE * (if cold then Config.EVENTS.ColdSnap.HitRangeMult else 1)
	if not gun and (root.Position - ig.body.Position).Magnitude > range then
		reply(player, false, "too far")
		return
	end
	HitMarkerService.Show(player, (HitMarkerService.Contact(player, ig.model)), HitMarkerService.WeaponHit(player, 10)) -- where the swing met it
	local at = ig.body.Position
	flop(ig)
	MutationService.Beaten(ig.model, player) -- a mutated one's extra loot
	local catch = coldCatch
	if cold and catch then
		task.spawn(catch, player, at)
	end
	reply(player, true, "flopped")
end

-- Studio-only test hook: ServerStorage.IguanaServiceDebug:Invoke("List" | "Groups" | "Clear" | "SpawnOn", part)
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "IguanaServiceDebug"
	hook.OnInvoke = function(command: string, arg: any): any
		if command == "List" then
			local out = {}
			for _, ig in iguanas do
				table.insert(out, { group = ig.group.key, state = ig.state, pos = ig.body.Position })
			end
			return out
		elseif command == "Groups" then
			local out = {}
			for key, g in groups do
				out[key] = { perches = #g.perches, slots = g.slots, alive = groupCount(g), y = g.perches[1] and g.perches[1].cf.Y }
			end
			return out
		elseif command == "Clear" then
			for _, g in groups do
				clearGroup(g)
			end
			return true
		elseif command == "SpawnOn" then
			return IguanaService.SpawnOn(arg)
		end
		return nil
	end
	hook.Parent = ServerStorage
end

-- Public API -------------------------------------------------------------------------------------------------------

function IguanaService.SpawnOn(part: BasePart): Model?
	local perch = perchOfPart(part, function(cf)
		return cf
	end)
	if not perch then
		return nil
	end
	perch.part = part
	local key = `Manual:{part:GetFullName()}`
	local group = groups[key]
	if not group then
		group = { key = key, centre = nil, perches = { perch }, slots = 0, iguanas = {}, nextSpawn = 0, lastNear = 0, raft = nil }
		groups[key] = group
	end
	return spawnOn(group :: Group, perch)
end

-- Knock one iguana off its perch (a tame dog's bite, DogService Attack). false if it isn't a live iguana.
function IguanaService.Knock(model: Model): boolean
	local ig = iguanas[model]
	if not ig or ig.dead or ig.state == "Flop" then
		return false
	end
	flop(ig)
	return true
end

function IguanaService.SetCold(check: ((Vector3) -> boolean)?, onCatch: ((Player, Vector3) -> ())?)
	coldCheck = check
	coldCatch = onCatch
	if not check then
		for model in iguanas do
			model:SetAttribute("Cold", nil)
		end
	end
end

function IguanaService.Count(): number
	return count()
end

-- Flat roof perches of one place around a raft origin (DogService uses the same roofs).
function IguanaService.PlacePerches(entry: Places.Entry, origin: Vector3): { Perch }
	return placePerches(entry, origin)
end

function IguanaService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Iguanas"
	folder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "IguanaRequest"
	requestEvent.Parent = remotes
	-- Shooters (GunService): a shot that hits an iguana flops it like a swing.
	ShotNow.Register("Iguana", function(inst: Instance): Instance?
		return if inst:IsA("Model") and iguanas[inst] then inst else nil
	end, function(player: Player, target: Instance, _at: Vector3)
		onRequest(player, "Hit", target)
	end)
end

-- Loads the Studio AI iguana mesh once; until (or if never) loaded, new iguanas use the block look.
local function loadMesh()
	local look = Config.IGUANA_MESH
	if look.Mesh == "" then
		return
	end
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok or not result then
		warn("[Iguana] mesh did not load, using blocks:", result)
		LookRetry.Later("Iguana", loadMesh) -- try again later (a new asset can still be processing)
		return
	end
	local mesh = result :: MeshPart
	mesh.TextureID = look.Texture
	mesh.Size = look.Size
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanTouch = false
	mesh.CanQuery = false
	mesh.Massless = true
	meshTemplate = mesh
end

function IguanaService.Start()
	task.spawn(loadMesh)
	requestEvent.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
	end)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end

	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if raft:IsA("Model") then
			task.defer(makePlaceGroups, raft)
			raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
				makePlaceGroups(raft)
			end)
			raft.AncestryChanged:Connect(function()
				if not raft.Parent then
					dropRaftGroups(raft)
				end
			end)
		end
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, raft in rafts:GetChildren() do
		onRaft(raft)
	end

	CollectionService:GetInstanceAddedSignal("IguanaSpot"):Connect(onTagged)
	for _, inst in CollectionService:GetTagged("IguanaSpot") do
		onTagged(inst)
	end

	-- Raft visits by day.
	task.spawn(function()
		while true do
			task.wait(Config.IGUANA_RAFT_CHECK_SECONDS)
			if not isNight() then
				for _, raft in rafts:GetChildren() do
					if raft:IsA("Model") then
						raftVisit(raft)
					end
				end
			end
		end
	end)

	local accumulated, groupClock = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulated += dt
		groupClock += dt
		if accumulated < Config.IGUANA_TICK_SECONDS then
			return
		end
		local stepDt = math.min(accumulated, 0.5)
		accumulated = 0
		local now = os.clock()
		if groupClock >= 1 then
			groupClock = 0
			for _, group in groups do
				tickGroup(group, now)
			end
		end
		local list = {}
		for _, ig in iguanas do
			table.insert(list, ig)
		end
		for _, ig in list do
			if not ig.dead then
				local primary = ig.model.PrimaryPart
				local wMult = if primary then WaterReaction.Step(ig.model, primary, stepDt, "Swim") else 1.0
				step(ig, stepDt * wMult, now)
			end
		end
	end)
end

return IguanaService
