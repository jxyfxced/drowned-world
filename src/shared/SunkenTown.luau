--!strict
-- The sunken street under the town (brother A 2026-12-09: "a lot more drowned, an underwater town"). Around each place
-- (Config.ACT1_PLACES) a few drowned houses stand on the sea floor, plus chests to dive for. The layout is worked out
-- the same way on server (ChestService: chests) and client (SunkenTownView: the houses), from the place name only,
-- so both agree without sending anything. Offsets are from the crew raft's origin (OriginX/OriginZ).
--
-- SunkenTown.Floor(): world Y of the sea floor.
-- SunkenTown.Houses(): { { place, cframe (floor centre, facing the door), size, color } }
-- SunkenTown.Chests(): { { id, place, offset (Vector3 from the raft origin, Y = world), tier } }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))

local SunkenTown = {}

export type House = { place: string, cframe: CFrame, size: Vector3, color: Color3 }
export type Chest = { id: string, place: string, offset: Vector3, tier: string }

function SunkenTown.Floor(): number
	return Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET - Config.LOOK_WATER_DEPTH
end

local function seedOf(name: string): number
	local h = 7
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 2147483647
	end
	return h
end

-- Is this flat point clear of the raft and of every place (so houses don't stand inside another place)?
local function clear(p: Vector3, radii: { [string]: number }, own: string): boolean
	if Vector3.new(p.X, 0, p.Z).Magnitude < 90 then
		return false
	end
	for _, entry in Places.List() do
		local c = Places.Offset(entry.Bearing, entry.Distance)
		local r = radii[entry.Name] or 60
		if (Vector3.new(p.X - c.X, 0, p.Z - c.Z)).Magnitude < r + Config.SUNKEN_KEEP_CLEAR then
			return false
		end
	end
	return true
end

local cachedHouses: { House }? = nil
local cachedChests: { Chest }? = nil

local function build(): ({ House }, { Chest })
	local houses: { House } = {}
	local chests: { Chest } = {}
	local radii: { [string]: number } = {}
	for _, entry in Places.List() do
		local r = Places.Radius(entry)
		radii[entry.Name] = if r > 0 then r else 70
	end
	local floorY = SunkenTown.Floor()
	for _, entry in Places.List() do
		local rng = Random.new(seedOf(entry.Name))
		local centre = Places.Offset(entry.Bearing, entry.Distance)
		local r = radii[entry.Name]
		local placed = 0
		local tries = 0
		local deepest: House? = nil
		while placed < Config.SUNKEN_HOUSES and tries < 40 do
			tries += 1
			local a = rng:NextNumber(0, math.pi * 2)
			local d = r + rng:NextNumber(Config.SUNKEN_RING[1], Config.SUNKEN_RING[2])
			local at = centre + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			local ok = clear(at, radii, entry.Name)
			for _, h in houses do
				if (h.cframe.Position - Vector3.new(at.X, h.cframe.Y, at.Z)).Magnitude < 34 then
					ok = false
				end
			end
			if ok then
				local size = Vector3.new(rng:NextInteger(20, 26), rng:NextInteger(13, 17), rng:NextInteger(18, 22))
				-- The door faces the place (the street), with a little twist.
				local look = CFrame.lookAt(Vector3.new(at.X, floorY, at.Z), Vector3.new(centre.X, floorY, centre.Z))
				local cf = look * CFrame.Angles(0, math.rad(rng:NextNumber(-20, 20)), 0)
				local colors = Config.SUNKEN_COLORS
				local house: House = { place = entry.Name, cframe = cf, size = size, color = colors[rng:NextInteger(1, #colors)] }
				table.insert(houses, house)
				placed += 1
				-- A crate inside every house; the first house of each place holds a lockbox instead.
				table.insert(chests, {
					id = `{entry.Name}:H{placed}`,
					place = entry.Name,
					offset = Vector3.new(at.X, floorY + 1.2, at.Z) + cf.RightVector * (size.X * 0.2),
					tier = if placed == 1 then "Lockbox" elseif placed == 2 and table.find(Config.DIVE_LOCKER_PLACES, entry.Name) then "Locker" else "Crate",
				})
				deepest = deepest or house
			end
		end
		-- Crates lying on the sea floor near the place.
		for i = 1, Config.CHEST_FLOOR_CRATES do
			for _ = 1, 12 do
				local a = rng:NextNumber(0, math.pi * 2)
				local d = r + rng:NextNumber(6, 20)
				local at = centre + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
				if clear(at, radii, entry.Name) or (Vector3.new(at.X - centre.X, 0, at.Z - centre.Z)).Magnitude > r + 4 then
					table.insert(chests, { id = `{entry.Name}:F{i}`, place = entry.Name, offset = Vector3.new(at.X, floorY + 1.2, at.Z), tier = "Crate" })
					break
				end
			end
		end
		-- One gold safe per place, at the back of its first house (deep and a little hidden).
		if deepest then
			local h = deepest :: House
			table.insert(chests, {
				id = `{entry.Name}:Safe`,
				place = entry.Name,
				offset = h.cframe.Position + Vector3.new(0, 1.4, 0) - h.cframe.LookVector * (h.size.Z * 0.3),
				tier = "Safe",
			})
		end
	end
	-- Cache only once the map templates are here (place sizes come from them), so server and client agree.
	if ReplicatedStorage:FindFirstChild("MapTemplates") then
		cachedHouses, cachedChests = houses, chests
	end
	return houses, chests
end

function SunkenTown.Houses(): { House }
	if cachedHouses then
		return cachedHouses
	end
	local houses = build()
	return houses
end

function SunkenTown.Chests(): { Chest }
	if cachedChests then
		return cachedChests
	end
	local _, chests = build()
	return chests
end

return SunkenTown
