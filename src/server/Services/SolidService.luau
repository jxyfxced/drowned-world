--!strict
-- Nothing alive goes through things (boss 2026-12-13: "make restrictions from going thru things for all living
-- things too"). Tunables: Config.SOLID. The creatures are anchored models moved by their own service with PivotTo,
-- so physics never stops them: this module is the check they call before each step.
--
-- Server API (pure helpers, cheap: 1-3 rays a step):
--   SolidService.Slide(from, to, opts?): Vector3  -- feet `from` -> wanted feet `to`; a wall on the way stops the move
--       or slides it along the wall (Y of `to` kept). A ledge lower than opts.climb (Config.SOLID.Climb) is not a wall.
--   SolidService.GroundY(at, opts?): number?      -- the top of the solid ground under `at` (StepUp above .. MaxDrop below)
--   SolidService.Step(from, to, opts?): Vector3   -- Slide + snap the feet to the ground; no ground under the new spot
--       = it stays at `from` (won't walk off a roof), unless opts.swimY is given (then it swims there).
--   SolidService.Clear(from, to, opts?): Vector3  -- the farthest point toward `to` with no wall (no sliding)
--   SolidService.Fly(from, to, opts?): Vector3    -- for fliers that should still not pass through roofs: blocked =
--       it rises over instead.
--   SolidService.Watch(model, reset?)             -- the safety net looks after this model; reset(cf) moves the
--       service's own state (models in Config.SOLID.Folders are watched without calling this).
--   SolidService.Feet(at, feetOpts?): Vector3?    -- where feet go for a body meant to be at `at`: the real surface under
--       it (server parts, terrain, and the client-drawn town's buildings), on top of any roof over it; nothing solid =
--       the nearest solid spot nearby, else nil. Config.SOLID.Spawn.
--   SolidService.StandOn(model, at, feetOpts?): boolean -- put the model's feet there (false = nothing to stand on: skip)
--   SolidService.BottomOf(model): Vector3        -- where its feet are now (a Humanoid's from its root)
--   SolidService.KeepStanding(model, feetOpts?)   -- re-check an idle anchored person's feet every few seconds
-- feetOpts: { raft: Instance?, town: Vector3?, ignore: {Instance}?, onto: Instance?, up: number?, down: number?, search: boolean? }
-- opts: { ignore: {Instance}?, knee: number?, radius: number?, climb: number?, stepUp: number?, maxDrop: number?,
--         swimY: number?, town: boolean?, raft: Instance? }
--   town = true: GroundY/Step also stand on the client-drawn town's roofs and decks (the server's ghost copy, like
--   Feet); raft = only that crew's town (nil = every crew's). Dogs use it (Config.SOLID.TownGround).
--
-- Safety net (one loop every Config.SOLID.NetSeconds): any watched creature under FloorY or past WorldLimit goes back
-- to its last good spot (saved every GoodEvery seconds while it was fine). Parts in watched folders get collision
-- group "Creatures", which doesn't collide with itself (bodies don't jam into each other) but does with the world.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local S = Config.SOLID

local SolidService = {}

export type Opts = {
	ignore: { Instance }?,
	knee: number?,
	radius: number?,
	climb: number?,
	stepUp: number?,
	maxDrop: number?,
	swimY: number?,
	town: boolean?, -- also the client-drawn town's ground (ghost copy; see Feet)
	raft: Instance?, -- with town: only this crew's town
}

-- set below, once the ghost town helpers exist: the drawn town's top straight down from `top`, or nil
local townGround: ((top: Vector3, dist: number, raft: Instance?) -> number?)? = nil

local GROUP = "Creatures"
local UP = Vector3.new(0, 1, 0)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.RespectCanCollide = true -- decoration that you can walk through doesn't stop them either

local baseFilter: { Instance } = {}
local filterAt = 0

-- Players, every creature folder, loose things on decks, and break-in debris: never walls.
local function refreshFilter()
	local now = os.clock()
	if now - filterAt < 0.5 then
		return
	end
	filterAt = now
	table.clear(baseFilter)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(baseFilter, p.Character)
		end
	end
	for _, name in S.Folders do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(baseFilter, f)
		end
	end
	for _, name in { "Loose", "Camps", "BreakDebris" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(baseFilter, f)
		end
	end
end

local function cast(origin: Vector3, dir: Vector3, ignore: { Instance }?): RaycastResult?
	refreshFilter()
	if ignore and #ignore > 0 then
		local list = table.clone(baseFilter)
		for _, i in ignore do
			table.insert(list, i)
		end
		params.FilterDescendantsInstances = list
	else
		params.FilterDescendantsInstances = baseFilter
	end
	return workspace:Raycast(origin, dir, params)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Is this hit a wall for feet at `feetY` (not a ledge it can step onto)?
local function isWall(hit: RaycastResult, feetY: number, climb: number): boolean
	if hit.Normal.Y > 0.7 then
		return false -- a floor or gentle slope
	end
	local inst = hit.Instance
	if inst:IsA("BasePart") and not inst:IsA("Terrain") then
		local c, z = inst.CFrame, inst.Size
		local top = c.Y + (math.abs(c.RightVector.Y) * z.X + math.abs(c.UpVector.Y) * z.Y + math.abs(c.LookVector.Y) * z.Z) / 2
		if top <= feetY + climb then
			return false
		end
	end
	return true
end

-- One horizontal sweep: how far (0..1) along `delta` before a wall, and its normal.
local function sweep(from: Vector3, delta: Vector3, o: Opts?): (number, Vector3?)
	local dist = delta.Magnitude
	if dist < 1e-4 then
		return 1, nil
	end
	local knee = (o and o.knee) or S.Knee
	local radius = (o and o.radius) or S.Radius
	local climb = (o and o.climb) or S.Climb
	local dir = delta / dist
	local hit = cast(from + UP * knee, dir * (dist + radius), o and o.ignore)
	if hit and isWall(hit, from.Y, climb) then
		local free = math.max(0, hit.Distance - radius)
		return math.min(1, free / dist), flat(hit.Normal)
	end
	return 1, nil
end

function SolidService.Clear(from: Vector3, to: Vector3, opts: Opts?): Vector3
	local delta = flat(to - from)
	local a = sweep(from, delta, opts)
	return Vector3.new(from.X + delta.X * a, to.Y, from.Z + delta.Z * a)
end

function SolidService.Slide(from: Vector3, to: Vector3, opts: Opts?): Vector3
	local delta = flat(to - from)
	local a, normal = sweep(from, delta, opts)
	if a >= 1 or not normal or normal.Magnitude < 1e-3 then
		return Vector3.new(from.X + delta.X * a, to.Y, from.Z + delta.Z * a)
	end
	local moved = delta * a
	local n = normal.Unit
	local rest = delta - moved
	local along = rest - n * rest:Dot(n) -- what's left of the move, along the wall
	local start = from + moved
	local b = sweep(start, along, opts)
	local p = start + along * b
	return Vector3.new(p.X, to.Y, p.Z)
end

function SolidService.GroundY(at: Vector3, opts: Opts?): number?
	local stepUp = (opts and opts.stepUp) or S.StepUp
	local maxDrop = (opts and opts.maxDrop) or S.MaxDrop
	local hit = cast(at + UP * stepUp, UP * -(stepUp + maxDrop), opts and opts.ignore)
	local y = if hit then hit.Position.Y else nil
	local tg = townGround
	if opts and opts.town and tg then
		local t = tg(at + UP * stepUp, stepUp + maxDrop, opts.raft)
		if t and (not y or t > y) then
			y = t
		end
	end
	return y
end

function SolidService.Step(from: Vector3, to: Vector3, opts: Opts?): Vector3
	local p = SolidService.Slide(from, to, opts)
	local y = SolidService.GroundY(Vector3.new(p.X, math.max(from.Y, math.min(to.Y, from.Y + S.StepUp)), p.Z), opts)
	local swimY = opts and opts.swimY
	if swimY and (not y or y < swimY) then
		return Vector3.new(p.X, swimY, p.Z) -- over water: swim at the top
	end
	if not y then
		return from -- the edge of a roof or deck: don't walk off into the air
	end
	return Vector3.new(p.X, y, p.Z)
end

function SolidService.Fly(from: Vector3, to: Vector3, opts: Opts?): Vector3
	local delta = to - from
	if delta.Magnitude < 1e-4 then
		return to
	end
	local radius = (opts and opts.radius) or 0.8
	local hit = cast(from, delta.Unit * (delta.Magnitude + radius), opts and opts.ignore)
	if not hit then
		return to
	end
	-- something solid in the way (a roof, a wall): go up and over it instead of through
	local up = math.max(delta.Magnitude, 1)
	if not cast(from, UP * (up + radius), opts and opts.ignore) then
		return from + UP * up
	end
	return from -- boxed in: wait
end

-- Feet on the ground -----------------------------------------------------------------------------------------------
-- Every spawner of people and creatures puts them here (Config.SOLID.Spawn). The town's places are drawn on clients
-- (PlacesView), so the server has no roofs to cast against: it keeps one invisible copy of each place (only the parts
-- you can stand on) in a WorldModel in ServerStorage, place i at slot i, and casts there in the place's own frame.

local ServerStorage = game:GetService("ServerStorage")
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))

local SP = S.Spawn
local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local SLOT = 5000

local ghost: WorldModel? = nil
type GhostPlace = { entry: any, slot: Vector3, radius: number, abs: boolean }
local ghostPlaces: { GhostPlace } = {}

local function foliage(inst: Instance): boolean
	local a = string.lower(inst.Name)
	local b = if inst.Parent then string.lower(inst.Parent.Name) else ""
	for _, w in SP.Foliage do
		if string.find(a, w, 1, true) or string.find(b, w, 1, true) then
			return true
		end
	end
	return false
end

-- Could you stand on this part? (not water, not see-through, not walk-through, not leaves)
local function standable(p: BasePart): boolean
	return p.CanCollide and p.Transparency < SP.SeeThrough and not foliage(p)
end

local function buildGhost(): WorldModel
	local w = ghost
	if w then
		return w
	end
	local wm = Instance.new("WorldModel")
	wm.Name = "TownGround"
	wm.Parent = ServerStorage
	if not ReplicatedStorage:FindFirstChild("MapTemplates") then
		wm:Destroy() -- MapService hasn't moved the map yet: try again next time
		local empty = Instance.new("WorldModel")
		return empty
	end
	ghost = wm
	for i, entry in Places.List() do
		local slot = Vector3.new(i * SLOT, 0, 0)
		local ok, err = pcall(function()
			local any = false
			local abs = false
			for _, piece in Places.Pieces(entry) do
				local t = piece.template
				local pivot = if t:IsA("PVInstance") then (t :: PVInstance):GetPivot() else nil
				local list = t:GetDescendants()
				if t:IsA("BasePart") then
					table.insert(list, t)
				end
				for _, d in list do
					if d:IsA("BasePart") and standable(d) and d.Archivable then
						local c = d:Clone()
						c:ClearAllChildren()
						c.Anchored = true
						c.CanQuery = true
						-- same spot as PlacesView: the pivot goes to centre * piece.cframe (a Folder template stays put)
						c.CFrame = if pivot then CFrame.new(slot) * piece.cframe * pivot:ToObjectSpace(d.CFrame) else d.CFrame
						c.Parent = wm
						any = true
						abs = abs or pivot == nil
					end
				end
			end
			if any then
				table.insert(ghostPlaces, { entry = entry, slot = slot, radius = Places.Radius(entry) + 8, abs = abs })
			end
		end)
		if not ok then
			warn("[SolidService] town ground: " .. entry.Name .. ": " .. tostring(err))
		end
	end
	return wm
end

local ghostParams = RaycastParams.new()
ghostParams.FilterType = Enum.RaycastFilterType.Exclude
ghostParams.IgnoreWater = true

-- Highest drawn-town surface hit by a ray straight down from `top` (world), for the towns in `towns`.
local function townDown(top: Vector3, dist: number, towns: { Vector3 }): number?
	local wm = buildGhost()
	local best: number? = nil
	for _, town in towns do
		for _, g in ghostPlaces do
			local centre = town + Places.Offset(g.entry.Bearing, g.entry.Distance)
			if flat(top - centre).Magnitude <= g.radius then
				local from = if g.abs then top else top - centre + g.slot
				local hit = wm:Raycast(from, Vector3.new(0, -dist, 0), ghostParams)
				if hit and (not best or hit.Position.Y > best) then
					best = hit.Position.Y
				end
			end
		end
	end
	return best
end

local feetParams = RaycastParams.new()
feetParams.FilterType = Enum.RaycastFilterType.Exclude
feetParams.IgnoreWater = true
feetParams.RespectCanCollide = true

local function hasHumanoid(inst: Instance): boolean
	local m = inst:FindFirstAncestorOfClass("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			return true
		end
		m = m:FindFirstAncestorOfClass("Model")
	end
	return false
end

-- Highest real (server) surface straight down from `top`: skips people, creatures, leaves, see-through parts.
local function worldDown(top: Vector3, dist: number, ignore: { Instance }?): number?
	-- like the wall filter, but helpers' camp floats ARE ground here (the wall filter skips workspace.Camps)
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, name in S.Folders do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	for _, name in { "Loose", "BreakDebris" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	if ignore then
		for _, i in ignore do
			table.insert(skip, i)
		end
	end
	for _ = 1, 8 do
		feetParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(top, Vector3.new(0, -dist, 0), feetParams)
		if not hit then
			return nil
		end
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst:IsA("BasePart") and standable(inst) and not hasHumanoid(inst)) then
			return hit.Position.Y
		end
		table.insert(skip, if hasHumanoid(inst) then (inst:FindFirstAncestorOfClass("Model") :: Instance) else inst)
	end
	return nil
end

-- Look-only models (a boat mesh with CanQuery off): their visible top, cast against them alone.
local function ontoDown(top: Vector3, dist: number, onto: Instance): number?
	local parts, was = {}, {}
	for _, d in onto:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < SP.SeeThrough and not foliage(d) and not hasHumanoid(d) then
			table.insert(parts, d)
			was[d] = d.CanQuery
			d.CanQuery = true
		end
	end
	if #parts == 0 then
		return nil
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.FilterDescendantsInstances = parts
	p.RespectCanCollide = false
	local hit = workspace:Raycast(top, Vector3.new(0, -dist, 0), p)
	for part, q in was do
		part.CanQuery = q
	end
	return if hit then hit.Position.Y else nil
end

local function townsOf(raft: Instance?): { Vector3 }
	local out: { Vector3 } = {}
	local seen: { [string]: boolean } = {}
	local function add(r: Instance)
		local t = Places.TownOf(r)
		if t then
			local key = `{math.floor(t.X)},{math.floor(t.Z)}`
			if not seen[key] then
				seen[key] = true
				table.insert(out, t)
			end
		end
	end
	if raft then
		add(raft)
	else
		local rafts = workspace:FindFirstChild("Rafts")
		for _, r in if rafts then rafts:GetChildren() else {} do
			add(r)
		end
	end
	return out
end

townGround = function(top: Vector3, dist: number, raft: Instance?): number?
	return townDown(top, dist, townsOf(raft))
end

export type FeetOpts = {
	raft: Instance?, -- whose town's drawn buildings count (nil = every crew's town)
	town: Vector3?, -- or this town centre (Places.TownOf)
	ignore: { Instance }?, -- never ground (the body itself)
	onto: Instance?, -- stand on this model's visible top only (look-only boats); no search
	up: number?, -- look this high above the spot (Config.SOLID.Spawn.Up); small = keep under a deck that's over it
	down: number?,
	search: boolean?, -- false = this spot or nothing
}

-- The surface under one spot, or nil.
local function surfaceAt(at: Vector3, o: FeetOpts?): number?
	local up = (o and o.up) or SP.Up
	local down = up + ((o and o.down) or SP.Down)
	local top = at + UP * up
	local onto = o and o.onto
	if onto then
		return ontoDown(top, down, onto)
	end
	local y = worldDown(top, down, o and o.ignore)
	local t = townDown(top, down, if o and o.town then { o.town } else townsOf(o and o.raft))
	if t and (not y or t > y) then
		y = t
	end
	if y and y < SEA_Y - 0.3 then
		return nil -- only the sea floor down there: nothing to stand on
	end
	return y
end

-- Where feet go for a body meant to be at `at`: the top of the real surface under it (a roof over the spot = on the
-- roof). Nothing solid under it: the nearest solid spot within Config.SOLID.Spawn.Search, else nil (skip the spawn).
function SolidService.Feet(at: Vector3, opts: FeetOpts?): Vector3?
	local y = surfaceAt(at, opts)
	if y then
		return Vector3.new(at.X, y, at.Z)
	end
	if (opts and opts.search == false) or (opts and opts.onto) then
		return nil
	end
	for _, r in SP.Search do
		for k = 0, SP.Ways - 1 do
			local a = k * 2 * math.pi / SP.Ways
			local p = at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local yy = surfaceAt(p, opts)
			if yy then
				return Vector3.new(p.X, yy, p.Z)
			end
		end
	end
	return nil
end

-- The bottom of a body: a Humanoid's from its root (poses that swing the legs don't change it), else the box bottom.
local function bottomOf(model: Model): Vector3
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if hum and root and root:IsA("BasePart") then
		local legs = if hum.RigType == Enum.HumanoidRigType.R6 then 2 else hum.HipHeight
		return root.Position - Vector3.new(0, root.Size.Y / 2 + legs, 0)
	end
	local box, size = model:GetBoundingBox()
	return box.Position - Vector3.new(0, size.Y / 2, 0)
end

SolidService.BottomOf = bottomOf

-- Move a model (kept turned the same way) so the bottom of its body is on `feet`.
local function putFeet(model: Model, feet: Vector3)
	model:PivotTo(model:GetPivot() + (feet - bottomOf(model)))
end

-- Stand `model` on the surface at `at` (feet there, body above). Returns false if there is nothing to stand on (the
-- caller skips the spawn). The model's own parts never count as ground.
function SolidService.StandOn(model: Model, at: Vector3, opts: FeetOpts?): boolean
	local o: FeetOpts = table.clone(opts or {}) :: any
	local ignore = table.clone(o.ignore or {})
	table.insert(ignore, model)
	o.ignore = ignore
	local feet = SolidService.Feet(at, o)
	if not feet then
		return false
	end
	putFeet(model, feet :: Vector3)
	return true
end

-- Keep an anchored person standing: every RecheckSeconds, while it hasn't moved, its feet go back onto the surface
-- just under/over them (a roof drawn later, a deck built or broken under it, a boat it rides). Never jumps it up onto
-- something over its head, never drops it into the sea.
type Kept = { opts: FeetOpts?, last: CFrame? }
local kept: { [Model]: Kept } = setmetatable({}, { __mode = "k" }) :: any

function SolidService.KeepStanding(model: Model, opts: FeetOpts?)
	kept[model] = { opts = opts, last = nil }
end

local function keepTick()
	for model, k in kept do
		if not model.Parent then
			kept[model] = nil
			continue
		end
		local pivot = model:GetPivot()
		local still = k.last and (k.last.Position - pivot.Position).Magnitude < 0.05
		k.last = pivot
		if not still then
			continue -- walking, being moved by its service: leave it
		end
		local bottom = bottomOf(model)
		local o: FeetOpts = table.clone(k.opts or {}) :: any
		local ignore = table.clone(o.ignore or {})
		table.insert(ignore, model)
		o.ignore, o.up, o.down, o.search = ignore, S.StepUp, S.MaxDrop, false
		local feet = SolidService.Feet(bottom, o)
		if feet and math.abs(feet.Y - bottom.Y) > SP.RecheckGap then
			model:PivotTo(pivot + Vector3.new(0, feet.Y - bottom.Y, 0))
			k.last = model:GetPivot()
			model:SetAttribute("FeetFixes", ((model:GetAttribute("FeetFixes") :: number?) or 0) + 1)
		end
	end
end

-- Safety net -------------------------------------------------------------------------------------------------------

type Watched = { good: CFrame?, goodAt: number, reset: ((CFrame) -> ())? }
local watched: { [Model]: Watched } = setmetatable({}, { __mode = "k" }) :: any

function SolidService.Watch(model: Model, reset: ((CFrame) -> ())?)
	local w = watched[model]
	if w then
		w.reset = reset or w.reset
	else
		watched[model] = { good = nil, goodAt = 0, reset = reset }
	end
end

local function okSpot(p: Vector3): boolean
	return p.Y > S.FloorY and flat(p).Magnitude < S.WorldLimit and p.X == p.X -- (NaN check)
end

local function netTick()
	local now = os.clock()
	local seen: { [Model]: boolean } = {}
	local function visit(model: Model)
		seen[model] = true
		local w = watched[model]
		if not w then
			w = { good = nil, goodAt = 0, reset = nil }
			watched[model] = w
		end
		local ok, cf = pcall(model.GetPivot, model)
		if not ok then
			return
		end
		if okSpot(cf.Position) then
			if now - w.goodAt >= S.GoodEvery then
				w.good, w.goodAt = cf, now
			end
			return
		end
		local back = w.good
		if not back then -- never seen fine: lift it to the sea top where it is (or the centre if it ran off the world)
			local p = cf.Position
			local x, z = p.X, p.Z
			if not (x == x) or flat(p).Magnitude >= S.WorldLimit then
				x, z = 0, 0
			end
			back = CFrame.new(x, Config.RAFT_DECK_Y + 1, z)
		end
		local reset = w.reset
		if reset then
			pcall(reset, back :: CFrame)
		end
		model:PivotTo(back :: CFrame)
		model:SetAttribute("SolidRescues", ((model:GetAttribute("SolidRescues") :: number?) or 0) + 1)
	end
	for _, name in S.Folders do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, c in f:GetChildren() do
				if c:IsA("Model") then
					visit(c)
				elseif c:IsA("Folder") then -- per-raft sub folders (BigLids, FireBosses)
					for _, cc in c:GetChildren() do
						if cc:IsA("Model") then
							visit(cc)
						end
					end
				end
			end
		end
	end
	for model in watched do
		if not seen[model] and model:IsDescendantOf(workspace) then
			visit(model)
		end
	end
end

local function groupParts(folder: Instance)
	local function set(d: Instance)
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
		end
	end
	for _, d in folder:GetDescendants() do
		set(d)
	end
	folder.DescendantAdded:Connect(set)
end

function SolidService.Init()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
	end)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)
	CollectionService:GetInstanceAddedSignal("SolidCreature"):Connect(function(m)
		if m:IsA("Model") then
			SolidService.Watch(m)
		end
	end)
end

function SolidService.Start()
	local hooked: { [string]: boolean } = {}
	local function hook(child: Instance)
		if child:IsA("Folder") and table.find(S.Folders, child.Name) and not hooked[child.Name] then
			hooked[child.Name] = true
			groupParts(child)
		end
	end
	for _, c in workspace:GetChildren() do
		hook(c)
	end
	workspace.ChildAdded:Connect(hook)
	task.delay(2, buildGhost) -- the town copy ready before the first people appear (built on first use otherwise)
	task.spawn(function()
		while true do
			task.wait(SP.RecheckSeconds)
			local ok, err = pcall(keepTick)
			if not ok then
				warn("[SolidService] keep standing: " .. tostring(err))
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(S.NetSeconds)
			debug.profilebegin("SolidNet")
			local ok, err = pcall(netTick)
			debug.profileend()
			if not ok then
				warn("[SolidService] net: " .. tostring(err))
			end
		end
	end)
end

return SolidService
