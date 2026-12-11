--!strict
-- Scenery spawner (docs/map.md §2 "Scenery (client)"), display only. Every SCENERY_EVERY s this clones a random
-- MapScenery template of the raft's Act (from ReplicatedStorage.MapTemplates, weighted by its "Weight" attribute),
-- puts it up-current of the crew raft on one side of the lane ("Side": Near / Far / Any) and drifts it past along
-- the current, then removes it as far down-current. Local to this player (workspace.SceneryView); nothing collides,
-- nothing can be hit or hooked. No spawns while a placed Landmark / Harbor is near the raft.
-- Fill the world (art-style.md rule 10): code-built kit pieces (SceneryKit.luau: floating clutter, buoys, lighthouse,
-- wreck, bridge pylon, billboard; Act 0 = any Act) mix with the place's templates; pieces often come in clusters
-- with open water between; "Lamp"/"Blink" lights glow at night; gulls circle over the scenery by day.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SceneryKit = require(script.Parent:WaitForChild("SceneryKit"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local BirdRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BirdRig"))

if not Config.SCENERY_ENABLED then
	return
end

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local MAX_ACT = math.max(1, math.ceil(Config.TOTAL_DAYS / Config.ACT_LENGTH_DAYS))
local DIR = (Vector3.new(Config.DEBRIS_CURRENT_DIRECTION.X, 0, Config.DEBRIS_CURRENT_DIRECTION.Z)).Unit
local SIDE = Vector3.new(-DIR.Z, 0, DIR.X) -- perpendicular to the current, flat
local PATH = Config.SCENERY_SPAWN_DISTANCE * 2 -- studs a piece travels before it is removed

local view = Instance.new("Folder")
view.Name = "SceneryView"
view.Parent = workspace

type Piece = {
	model: Model,
	parts: { BasePart },
	base: { CFrame }, -- each part's CFrame at traveled = 0
	start: Vector3, -- pivot position at traveled = 0
	radius: number,
	traveled: number,
	lamps: { BasePart }, -- parts named "Lamp" / "Blink" with a PointLight: glow at night
}

local pieces: { Piece } = {}
local rng = Random.new()

-- The crew's raft (its leader's), else our own; same rule as RaftBuild.client.luau.
local town: Vector3? = nil -- the crew's town centre (Places.TownOf): place footprints sit round it
local function raftOrigin(): Vector3?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	if not raft then
		return nil
	end
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	town = Places.TownOf(raft)
	return Vector3.new(x, SEA_Y, z)
end

local function actNow(): number
	local s = player:GetAttribute("WaterStage")
	if typeof(s) == "number" and s == s then
		return math.clamp(math.floor(s), 1, MAX_ACT)
	end
	return 1
end

local kit: { Model } = if Config.SCENERY_KIT then SceneryKit.build() else {}
if Config.SCENERY_KIT_ONLY then
	local keep = {}
	for _, name in Config.SCENERY_KIT_ONLY do
		keep[name] = true
	end
	local only = {}
	for _, m in kit do
		if keep[m.Name] then
			table.insert(only, m)
		else
			m:Destroy()
		end
	end
	kit = only
end

-- Footprints of the town's places (Places.luau) around a raft: drifting pieces never pass through them.
local footprintCache: { [string]: { centre: Vector3, radius: number } } = {}
local function footprints(origin: Vector3): { { centre: Vector3, radius: number } }
	local list = {}
	for _, entry in Places.List() do
		local fp = footprintCache[entry.Name]
		if not fp then
			local r = Places.Radius(entry)
			if r <= 0 then
				continue
			end
			fp = { centre = Places.Offset(entry.Bearing, entry.Distance), radius = r }
			footprintCache[entry.Name] = fp
		end
		local t = town
		local at = if t then Vector3.new(t.X, origin.Y, t.Z) else origin
		table.insert(list, { centre = at + fp.centre, radius = fp.radius })
	end
	return list
end

-- Shortest flat distance from point p to the segment a..b.
local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local t = if ab.Magnitude > 0 then math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return (ap - ab * t).Magnitude
end
task.spawn(SceneryKit.dressMeshes, kit) -- Studio AI meshes replace some kit parts once they load

local function templatesFor(act: number): { Model }
	local root = ReplicatedStorage:FindFirstChild("MapTemplates")
	local list = table.clone(kit)
	if not root then
		return list
	end
	if not Config.SCENERY_PLACE_TEMPLATES then
		return list
	end
	for _, inst in CollectionService:GetTagged("MapScenery") do
		if inst:IsA("Model") and inst:IsDescendantOf(root) and inst:GetAttribute("Act") == act then
			table.insert(list, inst)
		end
	end
	return list
end

local function weightOf(m: Model): number
	local w = m:GetAttribute("Weight")
	return if typeof(w) == "number" and w > 0 then w else 1
end

local function pick(list: { Model }): Model?
	local total = 0
	for _, m in list do
		total += weightOf(m)
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	for _, m in list do
		roll -= weightOf(m)
		if roll <= 0 then
			return m
		end
	end
	return list[#list]
end

-- A placed boss landmark or harbor near the raft: pause new scenery so it never clips through the set piece.
local function setPieceNear(origin: Vector3): boolean
	local map = workspace:FindFirstChild("Map")
	for _, tag in { "Landmark", "Harbor" } do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsA("Model") and inst:IsDescendantOf(workspace) and not (map and inst:IsDescendantOf(map)) then
				local p = inst:GetPivot().Position
				if (Vector3.new(p.X, 0, p.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude < Config.SCENERY_SET_PIECE_PAUSE then
					return true
				end
			end
		end
	end
	return false
end

local function positionOf(piece: Piece): Vector3
	return piece.start + DIR * piece.traveled
end

local function remove(index: number)
	local piece = table.remove(pieces, index)
	if piece then
		piece.model:Destroy()
	end
end

local function clearAll()
	for i = #pieces, 1, -1 do
		remove(i)
	end
end

-- Clone a template and put it `traveled` studs along its path. Returns false if no free spot was found.
-- `near` (cluster): put it on that side, about that far from the lane, instead of a random spot.
type Spot = { sign: number, offset: number }
local function spawnPiece(template: Model, origin: Vector3, traveled: number, near: Spot?): Spot?
	local _, size = template:GetBoundingBox()
	local radius = math.max(size.X, size.Z) / 2
	local side = template:GetAttribute("Side")
	local yaw = rng:NextNumber(0, math.pi * 2)

	for _ = 1, 5 do
		local offset: number
		if side == "Edge" then
			-- Small floating clutter: just outside the debris lane, never on it.
			offset = rng:NextNumber(Config.SCENERY_EDGE_MIN, Config.SCENERY_EDGE_MAX) + radius
		elseif near then
			offset = math.max(near.offset + rng:NextNumber(-25, 35), Config.SCENERY_LANE_CLEAR) + radius
		else
			local far = if side == "Far" then true elseif side == "Near" then false else rng:NextNumber() < 0.5
			local edge = if far
				then rng:NextNumber(Config.SCENERY_FAR_MIN, Config.SCENERY_FAR_MAX)
				else rng:NextNumber(Config.SCENERY_NEAR_MIN, Config.SCENERY_NEAR_MAX)
			offset = math.max(edge, Config.SCENERY_LANE_CLEAR) + radius
		end
		local sign = if near then near.sign elseif rng:NextNumber() < 0.5 then -1 else 1
		local start = origin - DIR * Config.SCENERY_SPAWN_DISTANCE + SIDE * (sign * offset)
		local at = start + DIR * traveled

		local free = true
		for _, fp in footprints(origin) do
			if segmentDistance(fp.centre, start + DIR * traveled, start + DIR * PATH) < fp.radius + radius + Config.SCENERY_PLACE_GAP then
				free = false
				break
			end
		end
		for _, other in (if free then pieces else {}) do
			local d = positionOf(other) - at
			if Vector3.new(d.X, 0, d.Z).Magnitude < radius + other.radius + 8 then
				free = false
				break
			end
		end
		if free then
			local model = template:Clone()
			CollectionService:RemoveTag(model, "MapScenery") -- clones are not templates
			for _, d in model:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					d:Destroy()
				end
			end
			local pivot = template:GetPivot()
			-- Templates are built with their Root at Y 0 = sea level (map.md §8): keep that height above our sea.
			model:PivotTo(CFrame.new(at.X, SEA_Y + pivot.Position.Y, at.Z) * CFrame.Angles(0, yaw, 0))
			local parts, base, lamps = {}, {}, {}
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and (d.Name == "Lamp" or d.Name == "Blink") and d:FindFirstChildOfClass("PointLight") then
					table.insert(lamps, d)
				end
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
					table.insert(parts, d)
					table.insert(base, d.CFrame - DIR * traveled)
				end
			end
			local piece: Piece = {
				model = model,
				parts = parts,
				base = base,
				start = start,
				radius = radius,
				traveled = traveled,
				lamps = lamps,
			}
			model.Parent = view
			table.insert(pieces, piece)
			return { sign = sign, offset = offset - radius }
		end
	end
	return nil
end

-- One piece, and sometimes a cluster: a few more on the same side close behind it (a "town" seen from the boat),
-- so the sea has dense spots with open water between them.
local function spawnGroup(list: { Model }, origin: Vector3, traveled: number)
	local template = pick(list)
	if not template then
		return
	end
	local spot = spawnPiece(template, origin, traveled)
	if not spot or template:GetAttribute("Side") == "Edge" or rng:NextNumber() >= Config.SCENERY_CLUSTER_CHANCE then
		return
	end
	local behind = traveled
	for _ = 1, Config.SCENERY_CLUSTER_EXTRA do
		if #pieces >= Config.SCENERY_MAX then
			return
		end
		local extra = pick(list)
		if extra and extra:GetAttribute("Side") ~= "Far" and extra:GetAttribute("Side") ~= "Edge" then
			behind -= rng:NextNumber(25, 50)
			spawnPiece(extra, origin, behind, spot)
		end
	end
end

local lastOrigin: Vector3? = nil
local nextSpawn = 0

local function prewarm(origin: Vector3, act: number)
	local list = templatesFor(act)
	if #list == 0 then
		return
	end
	local n = math.min(Config.SCENERY_PREWARM, Config.SCENERY_MAX)
	for i = 1, n do
		if #pieces >= Config.SCENERY_MAX then
			break
		end
		-- Spread along the path so they don't arrive together.
		spawnGroup(list, origin, PATH * (i - rng:NextNumber()) / (n + 1))
	end
end

local warmed = false

-- Spawner: one check per second.
task.spawn(function()
	while true do
		task.wait(1)
		local origin = raftOrigin()
		local act = actNow()
		view:SetAttribute("Act", act)
		view:SetAttribute("Templates", #templatesFor(act))
		view:SetAttribute("Count", #pieces)
		if not origin then
			continue
		end
		-- The raft moved (joined a crew, new slot): start over around the new raft.
		if lastOrigin and (origin - lastOrigin).Magnitude > 20 then
			clearAll()
			warmed = false
		end
		lastOrigin = origin

		local paused = setPieceNear(origin)
		view:SetAttribute("Paused", paused)
		if paused then
			continue
		end
		if not warmed then
			if #templatesFor(act) > 0 then
				warmed = true
				prewarm(origin, act)
				nextSpawn = os.clock() + Config.SCENERY_EVERY * rng:NextNumber(0.7, 1.3)
			end
			continue
		end
		if os.clock() >= nextSpawn and #pieces < Config.SCENERY_MAX then
			nextSpawn = os.clock() + Config.SCENERY_EVERY * rng:NextNumber(0.7, 1.3)
			spawnGroup(templatesFor(act), origin, 0)
		end
	end
end)

-- Drift: move every piece's parts in one BulkMoveTo per frame.
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
RunService.Heartbeat:Connect(function(dt: number)
	if #pieces == 0 then
		return
	end
	table.clear(moveParts)
	table.clear(moveFrames)
	local step = Config.SCENERY_DRIFT_SPEED * dt
	for i = #pieces, 1, -1 do
		local piece = pieces[i]
		piece.traveled += step
		if piece.traveled >= PATH or not piece.model.Parent then
			remove(i)
		else
			local shift = DIR * piece.traveled
			for j, p in piece.parts do
				table.insert(moveParts, p)
				table.insert(moveFrames, piece.base[j] + shift)
			end
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- Night lights: "Lamp" parts glow from dusk to dawn, "Blink" parts flash (buoys, lighthouse).
local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= Config.SCENERY_NIGHT_START or t < Config.SCENERY_NIGHT_END
end

-- Gulls: a few birds circling over the nearest scenery by day (moved by code; none at night). Since 2026-12-11
-- (brother A: "Switch those gulls too"; scenery is off right now, SCENERY_ENABLED) each is the same white gull as the sky birds and the pet (BirdRig "Gull",
-- wings that really flap); the 3 plain blocks below stay only until it loads, or if it can't.
type Gull = { body: Part, wings: { Part }, phase: number, radius: number, height: number, speed: number, center: Vector3, rig: BirdRig.Rig? }
local gulls: { Gull } = {}
local gullFolder = Instance.new("Folder")
gullFolder.Name = "Gulls"
gullFolder.Parent = view

local function gullPart(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = gullFolder
	return p
end

for i = 1, Config.SCENERY_GULLS do
	table.insert(gulls, {
		body = gullPart("GullBody", Vector3.new(0.7, 0.6, 1.8), Color3.fromRGB(245, 245, 240)),
		wings = {
			gullPart("GullWing", Vector3.new(3, 0.15, 0.9), Color3.fromRGB(220, 224, 228)),
			gullPart("GullWing", Vector3.new(3, 0.15, 0.9), Color3.fromRGB(220, 224, 228)),
		},
		phase = rng:NextNumber(0, math.pi * 2),
		radius = rng:NextNumber(14, 34),
		height = rng:NextNumber(18, 34),
		speed = rng:NextNumber(0.35, 0.6) * (if i % 2 == 0 then -1 else 1),
		center = Vector3.zero,
	})
end

task.spawn(function()
	for _, g in gulls do
		local rig = BirdRig.Build("Gull") -- the first one loads the mesh (yields), the rest are clones
		if not rig then
			return -- keep the blocks
		end
		rig.model.Parent = gullFolder
		g.rig = rig
		g.body.Transparency = 1
		for _, w in g.wings do
			w.Transparency = 1
		end
	end
end)

-- Where gulls circle: the nearest non-clutter piece in front of the raft, else over the raft itself.
local function gullTarget(origin: Vector3, index: number): Vector3
	local best, bestD = nil, math.huge
	for _, piece in pieces do
		if piece.model:GetAttribute("Side") ~= "Edge" then
			local p = positionOf(piece)
			local d = (p - origin).Magnitude + index * 40 -- later gulls prefer pieces a bit farther away
			if d < bestD and d < 420 then
				best, bestD = p, d
			end
		end
	end
	return best or origin
end

local gullsShown = true
local lampOn: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- last state written per lamp
task.spawn(function()
	while true do
		task.wait(0.5)
		local night = isNight()
		local blinkOn = (os.clock() % 2) < 1
		-- Only lamps whose state changes are touched, and at dusk and dawn only a few per frame
		-- (Config.NIGHT_LAMPS_PER_FRAME): switching every lamp's light and material in one frame hitched phones
		-- right as night started (brother A 2026-12-11: "fix lag when day change").
		local changed = 0
		for _, piece in pieces do
			for _, lampPart in piece.lamps do
				local on = night and (lampPart.Name ~= "Blink" or blinkOn)
				if lampOn[lampPart] ~= on and lampPart.Parent then
					lampOn[lampPart] = on
					local light = lampPart:FindFirstChildOfClass("PointLight")
					if light then
						light.Enabled = on
					end
					lampPart.Material = if on then Enum.Material.Neon else Enum.Material.Glass
					lampPart.Transparency = if on then 0 else 0.3
					changed += 1
					if changed % Config.NIGHT_LAMPS_PER_FRAME == 0 then
						task.wait()
					end
				end
			end
		end
		gullsShown = not night
		gullFolder.Parent = if gullsShown then view else nil
		local origin = raftOrigin()
		if origin then
			for i, g in gulls do
				g.center = gullTarget(origin, (i - 1) // 2)
			end
		end
		-- How many things of interest the camera sees right now (art-style rule 10 wants >= 3). Test aid.
		local camera = workspace.CurrentCamera
		if camera then
			local seen = 0
			for _, piece in pieces do
				local at = positionOf(piece) + Vector3.new(0, 4, 0)
				local screen, onScreen = camera:WorldToViewportPoint(at)
				if onScreen and screen.Z > 0 and screen.Z < Config.SCENERY_VIEW_RANGE then
					seen += 1
				end
			end
			view:SetAttribute("InView", seen)
		end
	end
end)

local smoothCenters: { Vector3 } = {}
RunService.RenderStepped:Connect(function(dt: number)
	if not gullsShown then
		return
	end
	local t = os.clock()
	for i, g in gulls do
		local c = smoothCenters[i] or g.center
		c = if (c - g.center).Magnitude > 300 then g.center else c:Lerp(g.center, math.min(1, dt * 0.25))
		smoothCenters[i] = c
		local a = g.phase + t * g.speed
		local pos = c + Vector3.new(math.cos(a) * g.radius, g.height + math.sin(t * 0.7 + g.phase) * 2, math.sin(a) * g.radius)
		local ahead = c + Vector3.new(math.cos(a + 0.1 * math.sign(g.speed)) * g.radius, g.height, math.sin(a + 0.1 * math.sign(g.speed)) * g.radius)
		local look = CFrame.lookAt(pos, Vector3.new(ahead.X, pos.Y, ahead.Z)) * CFrame.Angles(0, 0, -0.35 * math.sign(g.speed))
		local rig = g.rig
		if rig then
			rig.model:PivotTo(look)
			BirdRig.Pose(rig, math.sin(t * 6 + g.phase) * 0.8)
			continue
		end
		g.body.CFrame = look
		local flap = math.sin(t * 6 + g.phase) * 0.5
		g.wings[1].CFrame = look * CFrame.new(0.3, 0.1, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(1.5, 0, 0)
		g.wings[2].CFrame = look * CFrame.new(-0.3, 0.1, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(-1.5, 0, 0)
	end
end)
