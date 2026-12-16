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
	[Enum.Material.Rock] = true, [Enum.Material.Basalt] = true, [Enum.Material.LeafyGrass] = true,
}

-- Authentic coastal ground material above and below water by height, slope & noise:
-- above-water grassy hummocks, jagged coastal rock outcrops & wet tidal sand/mud -> shallow sandbars -> deep silt.
local function coastalMaterial(x: number, z: number, h: number, surface: number, isDrop: boolean): Enum.Material
	local depth = surface - h
	local nRock = math.noise(x / 52, z / 52, 13.7)
	local nMoss = math.noise(x / 28, z / 28, 31.4)
	if depth <= -2.2 then
		return if nRock > 0.22 then Enum.Material.Rock elseif nMoss > -0.1 then Enum.Material.LeafyGrass else Enum.Material.Ground
	elseif depth <= 0.8 then
		return if nRock > 0.26 then Enum.Material.Rock elseif nMoss < -0.2 then Enum.Material.Mud else Enum.Material.Sand
	elseif depth < 5.5 then
		return if nRock > 0.36 then Enum.Material.Rock else Enum.Material.Sand
	elseif isDrop or nRock > 0.28 then
		return if nRock > 0.45 then Enum.Material.Basalt else Enum.Material.Rock
	elseif depth > 22 then
		return if nRock < -0.1 then Enum.Material.Mud else Enum.Material.Ground
	elseif nRock < -0.22 then
		return Enum.Material.Mud
	end
	return Enum.Material.Sand
end

-- The place's own parts (templates, drawn on clients) as 4-stud columns: the lowest bottom over each column, so
-- the sand never comes up into a sunk building, a loot spot or a dive interior. Key "ix,iz" (world cells).
local function placeCaps(cx: number, cz: number, entry: any): { [string]: number }
	local caps: { [string]: number } = {}
	local ok, pieces = pcall(Places.Pieces, entry)
	if not ok then
		return caps
	end
	for _, piece in pieces :: { any } do
		local t = piece.template
		if not t:IsA("PVInstance") then
			continue
		end
		local base = CFrame.new(cx, 0, cz) * piece.cframe * (t :: PVInstance):GetPivot():Inverse()
		for _, d in t:GetDescendants() do
			if not d:IsA("BasePart") or d.Transparency >= 1 and not d.CanCollide then
				continue
			end
			local cf = base * d.CFrame
			local sx, sy, sz = d.Size.X / 2, d.Size.Y / 2, d.Size.Z / 2
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local ex = math.abs(r.X) * sx + math.abs(u.X) * sy + math.abs(l.X) * sz
			local ey = math.abs(r.Y) * sx + math.abs(u.Y) * sy + math.abs(l.Y) * sz
			local ez = math.abs(r.Z) * sx + math.abs(u.Z) * sy + math.abs(l.Z) * sz
			local bottom = cf.Y - ey - T.UnderPlace
			local p = cf.Position
			for ix = math.floor((p.X - ex) / RES) - 1, math.floor((p.X + ex) / RES) + 1 do
				for iz = math.floor((p.Z - ez) / RES) - 1, math.floor((p.Z + ez) / RES) + 1 do
					local k = `{ix},{iz}`
					local c = caps[k]
					if not c or bottom < c then
						caps[k] = bottom
					end
				end
			end
		end
	end
	return caps
end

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
	local yMax = math.ceil((surface + 14) / RES) * RES
	local x0, z0 = math.floor((cx - reach) / RES) * RES, math.floor((cz - reach) / RES) * RES
	local x1, z1 = math.ceil((cx + reach) / RES) * RES, math.ceil((cz + reach) / RES) * RES
	local region = Region3.new(Vector3.new(x0, yMin, z0), Vector3.new(x1, yMax, z1))
	local terrain = Workspace.Terrain
	local mats, occs = terrain:ReadVoxels(region, RES)
	if #mats == 0 or not mats[1] or not mats[1][1] then
		return
	end
	local nx, ny, nz = #mats, #mats[1], #mats[1][1]
	local seed = (entry.Bearing or 0) * 0.1
	local caps = placeCaps(cx, cz, entry)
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
			-- Multi-octave coastal seafloor topography: broad ridges + rocky ledges + sunken valleys
			local fade = 1 - smooth((d - (reach - T.ReliefRing * 0.4)) / math.max(1, T.ReliefRing * 0.4))
			local roll1 = math.noise(x / T.ReliefScale, z / T.ReliefScale, seed) * T.Relief * 1.35
			local roll2 = math.noise(x / 34, z / 34, seed + 17.3) * 3.8 -- natural rocky undulations & reef ledges
			local h = math.min(floorY + (roll1 + roll2) * fade, ceiling)
			-- the shoal and its slope: a rocky drop-off on the sides where the noise says so
			local drop = math.noise(math.cos(a) * 1.7 + seed, math.sin(a) * 1.7, 4.2) > T.DropOffAt
			local slope = math.max(1, if drop then T.SlopeMin else T.SlopeMin + (T.SlopeMax - T.SlopeMin) * (0.5 + 0.5 * math.sin(a * 3 + seed)))
			local edge = r + T.ShoalRing
			if d < edge + slope then
				local k = smooth((d - edge) / slope)
				local shoal = shallow + (floorY - shallow) * k + math.noise(x / 37, z / 37, 9.1) * 2.2 * (1 - k)
				h = math.max(h, shoal)
			end
			-- Natural above-water uneven coastal banks, mossy rock outcrops & grassy sandbar hummocks
			-- along the outer rim of places (strictly clear of buildings via `cap` and raft lanes via `StartClear`)
			local cap = caps[`{math.floor(x / RES)},{math.floor(z / RES)}`]
			if not cap and d > r + 4 and d < edge + 28 then
				local bankNoise = math.noise(x / 46, z / 46, seed + 29.5)
				local detail = math.noise(x / 18, z / 18, seed + 61.2)
				if bankNoise > 0.24 then
					local ringFade = 1 - smooth(math.abs(d - (edge + 6)) / 22)
					local rise = ((bankNoise - 0.24) * 14.5 + detail * 2.8) * ringFade
					if rise > 0.4 then
						h = math.max(h, surface + math.min(rise, 10.5))
					end
				end
			end
			if cap and h > cap then
				h = math.max(cap, floorY) -- under a place's own parts: never higher than their bottom
			end
			-- Authentic submerged coastal ground textures (wet sand, mossy rock ledges, dark deep silt/mud)
			local fill = coastalMaterial(x, z, h, surface, drop)
			if d >= edge + slope then
				for iy = ny, 1, -1 do
					local existing = matsX[iy][iz]
					if existing == Enum.Material.Asphalt or existing == Enum.Material.Concrete or existing == Enum.Material.Pavement then
						fill = existing -- preserve submerged asphalt roadbeds & concrete pads
						break
					end
				end
			end
			for iy = 1, ny do
				local yb = yMin + (iy - 1) * RES
				local m = matsX[iy][iz]
				if yb + RES <= h then
					if m == Enum.Material.Water or m == Enum.Material.Air and yb >= h - RES * 3 then
						matsX[iy][iz], occsX[iy][iz] = if yb + RES * 2 > h then fill else Enum.Material.Sand, 1
						changed = true
					end
				elseif yb < h then
					if m == Enum.Material.Water or m == Enum.Material.Air or SOLID[m] then
						matsX[iy][iz], occsX[iy][iz] = fill, math.clamp((h - yb) / RES, 0.05, 1)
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

-- Sculpt sloping underwater sandbars, rocky shelves & sunken roadbed troughs under the 14 coastal houses
-- so submerged foundations anchor naturally onto real sculpted seafloor terrain (zero floating houses!).
local function shapeCoastalHouses(town: Vector3, spots: { Vector2 }, surface: number)
	local TOWN = (Config :: any).COASTAL_TOWN
	if not TOWN or not TOWN.Houses then
		return
	end
	local base = CFrame.fromMatrix(Vector3.new(town.X, 0, town.Z), Places.EAST, Vector3.yAxis)
	local terrain = Workspace.Terrain
	local floorBase = surface - Config.LOOK_WATER_DEPTH
	for _, house in TOWN.Houses do
		local wp = (base * CFrame.new(house.E, 0, -house.N)).Position
		local cx, cz = wp.X, wp.Z
		local nearStart = false
		for _, s in spots do
			local sx, sz = town.X + s.X - cx, town.Z + s.Y - cz
			if sx * sx + sz * sz < (T.StartClear + 48) ^ 2 then
				nearStart = true
				break
			end
		end
		if nearStart then
			continue
		end
		local shelfR = math.max(house.W, house.D) * 0.85
		local reach = shelfR + 44
		local yMin = math.floor((floorBase - 12) / RES) * RES
		local yMax = math.ceil((surface - 2) / RES) * RES
		local x0, z0 = math.floor((cx - reach) / RES) * RES, math.floor((cz - reach) / RES) * RES
		local x1, z1 = math.ceil((cx + reach) / RES) * RES, math.ceil((cz + reach) / RES) * RES
		local region = Region3.new(Vector3.new(x0, yMin, z0), Vector3.new(x1, yMax, z1))
		local mats, occs = terrain:ReadVoxels(region, RES)
		if #mats == 0 or not mats[1] or not mats[1][1] then
			continue
		end
		local nx, ny, nz = #mats, #mats[1], #mats[1][1]
		local changed = false
		local shelfTop = surface - 11.5 -- sloped submerged lot bed where the house's flooded lower walls anchor
		for ix = 1, nx do
			local x = x0 + (ix - 0.5) * RES
			local matsX, occsX = mats[ix], occs[ix]
			for iz = 1, nz do
				local z = z0 + (iz - 0.5) * RES
				local d = math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
				if d > reach then
					continue
				end
				local k = smooth((d - shelfR * 0.65) / (reach - shelfR * 0.65))
				local undul = math.noise(x / 32, z / 32, 21.4) * 3.2
				local h = shelfTop + (floorBase - shelfTop) * k + undul
				local fill = coastalMaterial(x, z, h, surface, k > 0.45 and k < 0.8)
				for iy = 1, ny do
					local yb = yMin + (iy - 1) * RES
					local m = matsX[iy][iz]
					if yb + RES <= h then
						if m == Enum.Material.Water or m == Enum.Material.Air then
							matsX[iy][iz], occsX[iy][iz] = if yb + RES * 2 > h then fill else Enum.Material.Sand, 1
							changed = true
						end
					elseif yb < h then
						if m == Enum.Material.Water or m == Enum.Material.Air or SOLID[m] then
							matsX[iy][iz], occsX[iy][iz] = fill, math.clamp((h - yb) / RES, 0.05, 1)
							changed = true
						end
					end
				end
			end
		end
		if changed then
			terrain:WriteVoxels(region, RES, mats, occs)
		end
		task.wait()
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
	local okH, errH = pcall(shapeCoastalHouses, town, spots, surface)
	if not okH then
		warn("[TerrainShape] CoastalHouses", errH)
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
		raft:GetAttributeChangedSignal("TownZ"):Connect(function()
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
