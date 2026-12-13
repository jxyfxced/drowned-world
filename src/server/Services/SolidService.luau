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
-- opts: { ignore: {Instance}?, knee: number?, radius: number?, climb: number?, stepUp: number?, maxDrop: number?,
--         swimY: number? }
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
}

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
	return if hit then hit.Position.Y else nil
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
