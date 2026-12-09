--!strict
-- Scenery spawner (docs/map.md §2 "Scenery (client)"), display only. Every SCENERY_EVERY s this clones a random
-- MapScenery template of the raft's Act (from ReplicatedStorage.MapTemplates, weighted by its "Weight" attribute),
-- puts it up-current of the crew raft on one side of the lane ("Side": Near / Far / Any) and drifts it past along
-- the current, then removes it as far down-current. Local to this player (workspace.SceneryView); nothing collides,
-- nothing can be hit or hooked. No spawns while a placed Landmark / Harbor is near the raft.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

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
}

local pieces: { Piece } = {}
local rng = Random.new()

-- The crew's raft (its leader's), else our own; same rule as RaftBuild.client.luau.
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
	return Vector3.new(x, SEA_Y, z)
end

local function actNow(): number
	local s = player:GetAttribute("WaterStage")
	if typeof(s) == "number" and s == s then
		return math.clamp(math.floor(s), 1, MAX_ACT)
	end
	return 1
end

local function templatesFor(act: number): { Model }
	local root = ReplicatedStorage:FindFirstChild("MapTemplates")
	local list = {}
	if not root then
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
local function spawnPiece(template: Model, origin: Vector3, traveled: number): boolean
	local _, size = template:GetBoundingBox()
	local radius = math.max(size.X, size.Z) / 2
	local side = template:GetAttribute("Side")
	local yaw = rng:NextNumber(0, math.pi * 2)

	for _ = 1, 5 do
		local far = if side == "Far" then true elseif side == "Near" then false else rng:NextNumber() < 0.5
		local edge = if far
			then rng:NextNumber(Config.SCENERY_FAR_MIN, Config.SCENERY_FAR_MAX)
			else rng:NextNumber(Config.SCENERY_NEAR_MIN, Config.SCENERY_NEAR_MAX)
		local offset = math.max(edge, Config.SCENERY_LANE_CLEAR) + radius
		local sign = if rng:NextNumber() < 0.5 then -1 else 1
		local start = origin - DIR * Config.SCENERY_SPAWN_DISTANCE + SIDE * (sign * offset)
		local at = start + DIR * traveled

		local free = true
		for _, other in pieces do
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
			local parts, base = {}, {}
			for _, d in model:GetDescendants() do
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
			}
			model.Parent = view
			table.insert(pieces, piece)
			return true
		end
	end
	return false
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
		local template = pick(list)
		if template then
			-- Spread along the path so they don't arrive together.
			spawnPiece(template, origin, PATH * (i - rng:NextNumber()) / (n + 1))
		end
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
			local template = pick(templatesFor(act))
			if template then
				spawnPiece(template, origin, 0)
			end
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
