--!strict
-- The sea floor is not one flat plane any more (A-AI 2026-12-13, boss "i want map not be like flat you know?").
-- Around every place of a raft's town (server terrain, built once per town after SeaService's flat sea):
--   * a sandy shoal you can wade in round the place (Shallow studs under the surface),
--   * a slope from it down to the deep floor, gentle on most sides, a sudden drop-off on some,
--   * a rolling floor further out (rises and dips, Relief), never closer than MinDeep to the surface.
-- Nothing changes within StartClear studs of a raft start spot (rafts, air vents and the deep water round the
-- raft stay as they were), and only Air/Water/the old floor are touched, so map parts and places keep their spot.
-- Config.TERRAIN_SHAPE. Smooth slopes come from partial voxel occupancy (water fills the rest).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))

local T = Config.TERRAIN_SHAPE :: any
local TerrainShapeService = {}

local RES = 4
local done: { [string]: boolean } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function floorTopAt(x: number, z: number, surface: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, surface + 2, z), Vector3.new(0, -Config.LOOK_WATER_DEPTH - 30, 0), params)
	return if hit then hit.Position.Y else surface - Config.LOOK_WATER_DEPTH
end

local SOLID = {
	[Enum.Material.Sand] = true, [Enum.Material.Ground] = true, [Enum.Material.Concrete] = true,
	[Enum.Material.Asphalt] = true, [Enum.Material.Pavement] = true, [Enum.Material.Mud] = true,
}

-- one place: the shoal, its slopes and the rolling floor round it
local function shapePlace(town: Vector3, entry: any, spots: { Vector2 }, surface: number)
	local o = Places.Offset(entry.Bearing, entry.Distance)
	local cx, cz = town.X + o.X, town.Z + o.Z
	local ok, rr = pcall(Places.Radius, entry)
	local r = math.clamp(if ok and typeof(rr) == "number" then rr else 0, T.MinPlaceRadius, T.MaxPlaceRadius)
	local reach = r + T.ShoalRing + T.SlopeMax + T.ReliefRing
	local floorY = floorTopAt(cx + reach, cz, surface)
	local shallow = surface - T.Shallow
	local ceiling = surface - T.MinDeep
	local yMin = math.floor((floorY - T.Relief - RES * 2) / RES) * RES
	local yMax = math.ceil((surface) / RES) * RES
	local x0, z0 = math.floor((cx - reach) / RES) * RES, math.floor((cz - reach) / RES) * RES
	local x1, z1 = math.ceil((cx + reach) / RES) * RES, math.ceil((cz + reach) / RES) * RES
	local region = Region3.new(Vector3.new(x0, yMin, z0), Vector3.new(x1, yMax, z1))
	local terrain = Workspace.Terrain
	local mats, occs = terrain:ReadVoxels(region, RES)
	local nx, ny, nz = #mats, #mats[1], #mats[1][1]
	local seed = (entry.Bearing or 0) * 0.1
	local changed = false
	for ix = 1, nx do
		local x = x0 + (ix - 0.5) * RES
		local matsX, occsX = mats[ix], occs[ix]
		for iz = 1, nz do
			local z = z0 + (iz - 0.5) * RES
			local dx, dz = x - cx, z - cz
			local d = math.sqrt(dx * dx + dz * dz)
			if d > reach then
				continue
			end
			-- keep raft start spots (and the vents round them) deep and as they were
			local near = false
			for _, s in spots do
				local sx, sz = town.X + s.X - x, town.Z + s.Y - z
				if sx * sx + sz * sz < T.StartClear * T.StartClear then
					near = true
					break
				end
			end
			if near then
				continue
			end
			local a = math.atan2(dz, dx)
			-- the rolling floor: rises and dips, deeper the further out it fades away
			local fade = 1 - smooth((d - (reach - T.ReliefRing * 0.4)) / (T.ReliefRing * 0.4))
			local roll = math.noise(x / T.ReliefScale, z / T.ReliefScale, seed) * T.Relief * fade
			local h = math.min(floorY + roll, ceiling)
			-- the shoal and its slope: a drop-off on the sides where the noise says so
			local drop = math.noise(math.cos(a) * 1.7 + seed, math.sin(a) * 1.7, 4.2) > T.DropOffAt
			local slope = if drop then T.SlopeMin else T.SlopeMin + (T.SlopeMax - T.SlopeMin) * (0.5 + 0.5 * math.sin(a * 3 + seed))
			local edge = r + T.ShoalRing
			if d < edge + slope then
				local k = smooth((d - edge) / slope)
				local shoal = shallow + (floorY - shallow) * k + math.noise(x / 37, z / 37, 9.1) * 1.5 * (1 - k)
				h = math.max(h, shoal)
			end
			for iy = 1, ny do
				local yb = yMin + (iy - 1) * RES
				local m = matsX[iy][iz]
				if yb + RES <= h then
					if m == Enum.Material.Water or m == Enum.Material.Air and yb >= h - RES * 3 then
						matsX[iy][iz], occsX[iy][iz] = Enum.Material.Sand, 1
						changed = true
					end
				elseif yb < h then
					if m == Enum.Material.Water or m == Enum.Material.Air or SOLID[m] then
						matsX[iy][iz], occsX[iy][iz] = Enum.Material.Sand, math.clamp((h - yb) / RES, 0.05, 1)
						changed = true
					end
				elseif SOLID[m] and yb + RES <= surface then
					-- dug out (a dip in the floor): water now, with sand under it
					matsX[iy][iz], occsX[iy][iz] = Enum.Material.Water, 1
					changed = true
				end
			end
		end
		if ix % 16 == 0 then
			task.wait()
		end
	end
	if changed then
		terrain:WriteVoxels(region, RES, mats, occs)
	end
end

local function shapeTown(raft: Instance)
	if not T.Enabled then
		return
	end
	local town = Places.TownOf(raft)
	if not town then
		return
	end
	local key = `{math.floor(town.X)},{math.floor(town.Z)}`
	if done[key] then
		return
	end
	done[key] = true
	while Workspace:GetAttribute("LookWaterReady") ~= true do
		task.wait(0.5)
	end
	local surface = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local spots = Places.StartSpots()
	local t0 = os.clock()
	for _, entry in Config.ACT1_PLACES :: { any } do
		if not (T.Skip and T.Skip[entry.Name]) then
			local ok, err = pcall(shapePlace, town, entry, spots, surface)
			if not ok then
				warn("[TerrainShape]", entry.Name, err)
			end
			task.wait()
		end
	end
	Workspace:SetAttribute("TerrainShapeSeconds", math.floor((os.clock() - t0) * 10) / 10)
end

function TerrainShapeService.Init() end

function TerrainShapeService.Start()
	local rafts = Workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.defer(shapeTown, raft)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			task.defer(shapeTown, raft)
		end)
		raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
			task.defer(shapeTown, raft)
		end)
	end
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
	rafts.ChildAdded:Connect(onRaft)
	local _ = Players
end

return TerrainShapeService
