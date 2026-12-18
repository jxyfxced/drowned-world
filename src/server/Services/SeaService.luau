--!strict
-- All water is swimmable (brother A 2026-12-09: "in game all water should be swimmable").
-- Roblox only lets characters swim in Terrain water, so the server fills real terrain water (it replicates to everyone):
--   1. the open sea: every raft slot and every place around it (Config.SEA_*), surface = RAFT_DECK_Y + WATER_SURFACE_OFFSET,
--   2. the Dock's harbour around Config.LOBBY.Origin,
--   3. any flat part named like water ("Water", "Sea", "Pool", "Ocean", "Pond") in the map or the Dock: the box under
--      its top becomes terrain water and the part hides (it was only a picture of water).
-- Only Air is replaced (Terrain:ReplaceMaterial), so land, sand islands and terrain the map builders made stay as they
-- are. A sandy sea floor goes under the water (also only where there was air). Look.client sets the water's colour.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RaftSpots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaftSpots"))
local BiomeWorld = require((script.Parent.Parent :: Instance):WaitForChild("BiomeWorld")) :: any

local SeaService = {}

local RES = 4
-- Studs per terrain call along X and Z. Small calls + a time budget per frame (FPS segment 2b, docs/perf.md): the
-- whole build used to run in big unyielding calls (half a CPU core and ~1 s frames while the first crew stood on the
-- Dock; in Studio the city-floor swap even hit the 10 s script timeout, so the Dock harbour and place water after it
-- were never made). Now it works SEA_BUILD_BUDGET_MS per frame and then lets the server breathe.
local CHUNK = Config.SEA_BUILD_CHUNK
local sliceStart = os.clock()
local function breathe()
	if os.clock() - sliceStart > Config.SEA_BUILD_BUDGET_MS / 1000 then
		task.wait()
		sliceStart = os.clock()
	end
end
local WATER_WORDS = { "water", "sea", "pool", "ocean", "pond" }

local function snap(v: number, up: boolean): number
	return if up then math.ceil(v / RES) * RES else math.floor(v / RES) * RES
end

-- Replaces Air with `material` in a box (world, axis aligned), in chunks so no call is too big.
local function fillAir(minV: Vector3, maxV: Vector3, material: Enum.Material)
	local terrain = Workspace.Terrain
	local x0, x1 = snap(minV.X, false), snap(maxV.X, true)
	local y0, y1 = snap(minV.Y, false), snap(maxV.Y, true)
	local z0, z1 = snap(minV.Z, false), snap(maxV.Z, true)
	if x1 <= x0 or y1 <= y0 or z1 <= z0 then
		return
	end
	local x = x0
	while x < x1 do
		local xe = math.min(x + CHUNK, x1)
		local z = z0
		while z < z1 do
			local ze = math.min(z + CHUNK, z1)
			terrain:ReplaceMaterial(Region3.new(Vector3.new(x, y0, z), Vector3.new(xe, y1, ze)), RES, Enum.Material.Air, material)
			z = ze
			breathe()
		end
		x = xe
	end
end

-- Replaces `from` with `to` in a box (like fillAir).
local function swap(minV: Vector3, maxV: Vector3, from: Enum.Material, to: Enum.Material)
	local terrain = Workspace.Terrain
	local x0, x1 = snap(minV.X, false), snap(maxV.X, true)
	local y0, y1 = snap(minV.Y, false), snap(maxV.Y, true)
	local z0, z1 = snap(minV.Z, false), snap(maxV.Z, true)
	local x = x0
	while x < x1 do
		local xe = math.min(x + CHUNK * 2, x1)
		local z = z0
		while z < z1 do
			local ze = math.min(z + CHUNK * 2, z1)
			terrain:ReplaceMaterial(Region3.new(Vector3.new(x, y0, z), Vector3.new(xe, y1, ze)), RES, from, to)
			z = ze
			breathe()
		end
		x = xe
	end
end

-- The drowned town's streets on the sea floor (Config.SEA_CITY): yards everywhere, then sidewalk+road strips both
-- ways, then the roads, then some blocks become parking lots. Only the sand floor layer is touched.
local function cityFloor(minXZ: Vector2, maxXZ: Vector2, floorTop: number)
	local C = Config.SEA_CITY
	-- Street colours that still read through the blue-green water: dark roads, light sidewalks, warm lots.
	Workspace.Terrain:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(52, 54, 62))
	Workspace.Terrain:SetMaterialColor(Enum.Material.Concrete, Color3.fromRGB(205, 205, 195))
	Workspace.Terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(190, 150, 120))
	local y0, y1 = floorTop - Config.LOOK_SEABED_THICK, floorTop
	local lo3 = Vector3.new(minXZ.X, y0, minXZ.Y)
	local hi3 = Vector3.new(maxXZ.X, y1, maxXZ.Y)
	swap(lo3, hi3, Enum.Material.Sand, Enum.Material.Ground)
	local B, half, walk = C.Block, C.Road / 2, C.Road / 2 + C.Walk
	local kx0, kx1 = math.floor(minXZ.X / B), math.ceil(maxXZ.X / B)
	local kz0, kz1 = math.floor(minXZ.Y / B), math.ceil(maxXZ.Y / B)
	for pass = 1, 2 do
		local from = if pass == 1 then Enum.Material.Ground else Enum.Material.Concrete
		local to = if pass == 1 then Enum.Material.Concrete else Enum.Material.Asphalt
		local w = if pass == 1 then walk else half
		for k = kx0, kx1 do
			swap(Vector3.new(k * B - w, y0, minXZ.Y), Vector3.new(k * B + w, y1, maxXZ.Y), from, to)
			task.wait()
		end
		for k = kz0, kz1 do
			swap(Vector3.new(minXZ.X, y0, k * B - w), Vector3.new(maxXZ.X, y1, k * B + w), from, to)
			task.wait()
		end
	end
	-- Parking lots: the same blocks on every server (hash of the block numbers).
	for i = kx0, kx1 - 1 do
		for j = kz0, kz1 - 1 do
			if Random.new(i * 7919 + j * 104729):NextNumber() < C.LotShare then
				swap(Vector3.new(i * B + walk, y0, j * B + walk), Vector3.new((i + 1) * B - walk, y1, (j + 1) * B - walk), Enum.Material.Ground, Enum.Material.Pavement)
			end
		end
		task.wait()
	end
end

-- Water from `surface` down `depth` studs, with a sand floor under it.
local function sea(minXZ: Vector2, maxXZ: Vector2, surface: number, depth: number)
	local floorTop = surface - depth
	fillAir(Vector3.new(minXZ.X, floorTop - Config.LOOK_SEABED_THICK, minXZ.Y), Vector3.new(maxXZ.X, floorTop, maxXZ.Y), Enum.Material.Sand)
	fillAir(Vector3.new(minXZ.X, floorTop, minXZ.Y), Vector3.new(maxXZ.X, surface, maxXZ.Y), Enum.Material.Water)
end

local function looksLikeWater(part: BasePart): boolean
	if part.Size.Y > 8 or math.min(part.Size.X, part.Size.Z) < 4 then
		return false -- flat and wide only
	end
	if part:GetAttribute("NotWater") then
		return false
	end
	local name = string.lower(part.Name)
	for _, word in WATER_WORDS do
		if string.find(name, word, 1, true) then
			return true
		end
	end
	return part.Material == Enum.Material.Water
end

-- A flat water part becomes real water: its top is the surface, SEA_PART_DEPTH studs deep (inside its footprint).
local function convertPart(part: BasePart)
	if not looksLikeWater(part) or part:GetAttribute("Swimmable") then
		return
	end
	part:SetAttribute("Swimmable", true)
	local cf, size = part.CFrame, part.Size
	local top = cf.Position.Y + size.Y / 2
	local half = Vector3.new(size.X / 2, 0, size.Z / 2)
	-- footprint corners in world space (parts may be turned)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = cf:PointToWorldSpace(Vector3.new(sx * half.X, 0, sz * half.Z))
			minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
			minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
		end
	end
	fillAir(Vector3.new(minX, top - Config.SEA_PART_DEPTH, minZ), Vector3.new(maxX, top, maxZ), Enum.Material.Water)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

local function convertUnder(root: Instance?)
	if not root then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			convertPart(d)
		end
	end
	root.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			task.defer(convertPart, d)
		end
	end)
end

local LOCAL_HALF_SPAN = 400 -- 800x800 stud local seabed + water envelope around active rafts before the global sweep

-- Fill seabed + water for a local envelope around (cx, cz) so active rafts have open water in all 4 directions immediately.
local function localSea(cx: number, cz: number, surface: number, depth: number)
	local minXZ = Vector2.new(cx - LOCAL_HALF_SPAN, cz - LOCAL_HALF_SPAN)
	local maxXZ = Vector2.new(cx + LOCAL_HALF_SPAN, cz + LOCAL_HALF_SPAN)
	sea(minXZ, maxXZ, surface, depth)
end

function SeaService.Init() end

function SeaService.Start()
	task.spawn(function()
		local buildStart = os.clock()
		local surface = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
		local depth = Config.LOOK_WATER_DEPTH
		-- Priority per-raft local seabed + water + underwater world so every raft has real water on all 4 sides from second 0.
		local builtRafts: { [Instance]: boolean } = {}
		local queuedRafts: { [string]: boolean } = {}
		local function ensureRaftWater(raft: Instance)
			local function tryBuild()
				local tx = raft:GetAttribute("TownX") or raft:GetAttribute("OriginX")
				local tz = raft:GetAttribute("TownZ") or raft:GetAttribute("OriginZ")
				if typeof(tx) == "number" and typeof(tz) == "number" and not builtRafts[raft] then
					builtRafts[raft] = true
					local key = `{math.floor(tx)},{math.floor(tz)}`
					if not queuedRafts[key] then
						queuedRafts[key] = true
						localSea(tx, tz, surface, depth)
						BiomeWorld.BuildUnderwaterWorld(Vector3.new(tx, 0, tz), surface)
					end
				end
			end
			tryBuild()
			raft:GetAttributeChangedSignal("OriginX"):Connect(tryBuild)
			raft:GetAttributeChangedSignal("TownX"):Connect(tryBuild)
		end
		local raftsFolder = Workspace:FindFirstChild("Rafts")
		if raftsFolder then
			for _, r in raftsFolder:GetChildren() do
				task.spawn(ensureRaftWater, r)
			end
			raftsFolder.ChildAdded:Connect(function(r)
				task.spawn(ensureRaftWater, r)
			end)
		end
		-- 0. The Dock's harbour first: everyone starts there (the open sea is built while they play the lobby).
		if Config.LOBBY.Enabled then
			local o = Config.LOBBY.Origin
			local h = Config.SEA_LOBBY_HALF
			sea(Vector2.new(o.X - h.X, o.Z - h.Y), Vector2.new(o.X + h.X, o.Z + h.Y), surface, depth)
		end
		-- 1. Open sea: every raft slot (X = slot * spacing, z = 0) plus every place around it, with a margin.
		local reach = 0
		for _, entry in Config.ACT1_PLACES :: { any } do
			reach = math.max(reach, entry.Distance)
		end
		reach += Config.SEA_MARGIN
		local lo, hi = RaftSpots.Bounds()
		sea(lo - Vector2.new(reach, reach), hi + Vector2.new(reach, reach), surface, depth)
		if Config.SEA_CITY.Enabled then
			cityFloor(lo - Vector2.new(reach, reach), hi + Vector2.new(reach, reach), surface - depth)
		end
		Workspace:SetAttribute("SeaBuildSeconds", math.floor(os.clock() - buildStart))
		Workspace:SetAttribute("LookWaterReady", true)
		-- 3. Water parts in the map, the Dock and the places (now and later).
		convertUnder(Workspace:FindFirstChild("Map"))
		convertUnder(Workspace:FindFirstChild("Lobby"))
		convertUnder(Workspace:FindFirstChild("SetPieces")) -- MapService's places around each raft
		Workspace.ChildAdded:Connect(function(child)
			if child.Name == "Lobby" or child.Name == "SetPieces" or child.Name == "Map" then
				convertUnder(child)
			end
		end)
	end)
end

return SeaService
