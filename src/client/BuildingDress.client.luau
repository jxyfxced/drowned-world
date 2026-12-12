--!strict
-- Dresses the buildings near the camera with small details (BuildingDressKit.luau; brother A 2026-12-12 "can we make
-- buildings look less plain"). Finds buildings in the town view (workspace.TownView, PlacesView) by name, by their
-- place's Loot list or by being a big box part, plus anything tagged "Building" (attribute Style) by other code.
-- Every Config.BUILDING_DRESS.Every seconds: dress the nearest undressed buildings in Range (NewPerCheck at a time,
-- within PerBuilding / Total pieces), take the pieces back past Range + Hysteresis, and at night light warm windows on
-- the nearest few. LiteMode halves Range, PerBuilding and Total. Display only; nothing here collides or can be hit.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local Kit = require(script.Parent:WaitForChild("BuildingDressKit"))

local D = Config.BUILDING_DRESS
if not D or not D.Enabled then
	return
end

local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local view = Instance.new("Folder")
view.Name = "BuildingDressView"
view.Parent = workspace

Kit.Setup(D, SEA_Y, view)

type Building = Kit.Building
local buildings: { [Instance]: Building } = {}
local lines: { [Building]: Building } = {} -- owner -> the neighbour its laundry line goes to
local total = 0 -- pieces drawn now
local dirty = true

local function lite(): boolean
	return workspace:GetAttribute("LiteMode") == true
end

local function lootNames(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, entry in Places.List() do
		for _, n in entry.Loot or {} do
			set[n] = true
		end
	end
	return set
end
local LOOT = lootNames()

local NATURAL: { [Enum.Material]: boolean } = {
	[Enum.Material.Grass] = true, [Enum.Material.Sand] = true, [Enum.Material.Rock] = true, [Enum.Material.Ground] = true,
	[Enum.Material.Mud] = true, [Enum.Material.Slate] = true, [Enum.Material.Basalt] = true, [Enum.Material.Sandstone] = true,
	[Enum.Material.LeafyGrass] = true, [Enum.Material.Limestone] = true, [Enum.Material.Water] = true, [Enum.Material.Glass] = true,
}

-- A single part that looks like a whole building: a solid upright block, not land, a rock, a slab or a deck.
local function boxBuilding(p: BasePart): boolean
	if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block or p.Transparency >= 0.3 or NATURAL[p.Material] then
		return false
	end
	local s = p.Size
	return s.X >= 12 and s.Z >= 12 and s.Y >= 8 and math.max(s.X, s.Z) <= 90 and s.Y >= 0.3 * math.min(s.X, s.Z)
		and p.Position.Y + s.Y / 2 > SEA_Y + 4
end

local function release(b: Building)
	if b.dressed then
		total -= #b.pieces
		Kit.Undress(b)
	end
	lines[b] = nil -- a line b strung to a neighbour stays with b; one to b stays with its owner
end

-- Find the buildings of one place in the town view.
local function scanPlace(place: Instance, found: { [Instance]: Building })
	local centre: Vector3? = nil
	if place:IsA("Model") then
		centre = place:GetBoundingBox().Position
	end
	local suburbs = place.Name == "Suburbs"
	local function add(inst: Instance, style: string)
		if buildings[inst] then
			found[inst] = buildings[inst]
			return
		end
		local street: Vector3? = nil
		if centre then
			local pos = if inst:IsA("Model") then inst:GetBoundingBox().Position elseif inst:IsA("BasePart") then inst.Position else centre
			local d = centre - pos
			local flat = Vector3.new(d.X, 0, d.Z)
			street = if flat.Magnitude > 1 then flat.Unit else nil
		end
		local b = Kit.Make(inst, style, LOOT[inst.Name] == true or (suburbs and string.find(inst.Name, "Roof", 1, true) ~= nil), street)
		if b then
			found[inst] = b
		end
	end
	local function visit(inst: Instance, depth: number)
		if inst.Name == place.Name then
			-- the place's own template (e.g. "FireStation", "Mall"): the whole place, not one building; look inside
			for _, child in inst:GetChildren() do
				visit(child, depth + 1)
			end
			return
		end
		local style, skip = Kit.StyleOfName(inst.Name)
		if skip then
			return
		end
		if LOOT[inst.Name] then
			add(inst, style or "Shop")
			return
		end
		if style and inst:IsA("Model") then
			add(inst, style)
			return
		end
		-- a loose part counts only when it is a building-shaped block (a "Roof" wedge or a rock is not a building)
		if inst:IsA("BasePart") and boxBuilding(inst) then
			add(inst, style or "Shop")
			return
		end
		if depth < 4 then
			for _, child in inst:GetChildren() do
				visit(child, depth + 1)
			end
		end
	end
	for _, child in place:GetChildren() do
		visit(child, 1)
	end
end

local function rescan()
	dirty = false
	local found: { [Instance]: Building } = {}
	local town = workspace:FindFirstChild("TownView")
	if town then
		for _, place in town:GetChildren() do
			if place:IsA("Model") and place.Name ~= "BreakHole" then
				scanPlace(place, found)
			end
		end
	end
	for _, inst in CollectionService:GetTagged("Building") do
		if inst:IsDescendantOf(workspace) and not found[inst] then
			local style = inst:GetAttribute("Style")
			local b = buildings[inst] or Kit.Make(inst, if typeof(style) == "string" then style else "Shop", false, nil)
			if b then
				found[inst] = b
			end
		end
	end
	for inst, b in buildings do
		if not found[inst] then
			release(b)
		end
	end
	buildings = found
end

local function markDirty()
	dirty = true
end

-- Only places count: PlacesView also puts break-in holes and loot pop-ups in TownView (no rescan for those).
local function onTownChild(c: Instance)
	if c:IsA("Model") and c.Name ~= "BreakHole" then
		dirty = true
	end
end
local function watchTown(town: Instance)
	town.ChildAdded:Connect(onTownChild)
	town.ChildRemoved:Connect(onTownChild)
end
local townNow = workspace:FindFirstChild("TownView")
if townNow then
	watchTown(townNow)
end
workspace.ChildAdded:Connect(function(c)
	if c.Name == "TownView" then
		watchTown(c)
		markDirty()
	end
end)
CollectionService:GetInstanceAddedSignal("Building"):Connect(markDirty)
CollectionService:GetInstanceRemovedSignal("Building"):Connect(markDirty)

-- Loot spots and prompts near a building: nothing is drawn on them.
local function keepOutNear(b: Building): { Vector3 }
	local list: { Vector3 } = {}
	local reach = math.max(b.size.X, b.size.Z) / 2 + D.PromptClear
	local spots = workspace:FindFirstChild("LootSpots")
	if spots then
		for _, d in spots:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				local parent = d.Parent
				local at = if parent and parent:IsA("BasePart") then parent.Position elseif parent and parent:IsA("Attachment") then parent.WorldPosition else nil
				if at and Kit.Distance(b, at) < reach then
					table.insert(list, at)
				end
			end
		end
	end
	for _, d in b.inst:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			local parent = d.Parent
			if parent and parent:IsA("BasePart") then
				table.insert(list, parent.Position)
			elseif parent and parent:IsA("Attachment") then
				table.insert(list, parent.WorldPosition)
			end
		end
	end
	return list
end

-- A laundry line from b to its nearest dressed neighbour 5-22 studs away (sometimes; at most LaundryMax).
local function tryLine(b: Building, budget: number)
	local count = 0
	for _ in lines do
		count += 1
	end
	if count >= D.LaundryMax or Random.new(b.seed + 3):NextNumber() > D.LaundryChance then
		return
	end
	local best: Building? = nil
	local bestGap = 22
	for _, o in buildings do
		if o ~= b then -- any neighbour, dressed or not: the same line for everyone, whatever was dressed first
			local gap = Kit.Distance(o, b.cf.Position) - math.max(b.size.X, b.size.Z) / 2
			if gap >= 5 and gap < bestGap then
				best, bestGap = o, gap
			end
		end
	end
	if not best then
		return
	end
	local other: Building = best
	local y = math.min(b.cf.Y + b.size.Y / 2, other.cf.Y + other.size.Y / 2) - 2.5
	if y < SEA_Y + 3.5 then
		return
	end
	local from = Vector3.new(b.cf.X, y, b.cf.Z)
	local to = Vector3.new(other.cf.X, y, other.cf.Z)
	local pa = RaycastParams.new()
	pa.FilterType = Enum.RaycastFilterType.Include
	pa.FilterDescendantsInstances = { other.inst }
	local hitOther = workspace:Raycast(from, to - from, pa)
	pa.FilterDescendantsInstances = { b.inst }
	local hitMine = workspace:Raycast(to, from - to, pa)
	if not hitOther or not hitMine then
		return
	end
	local len = (hitOther.Position - hitMine.Position).Magnitude
	if len < 4 or len > 26 then
		return
	end
	local before = #b.pieces
	Kit.Line(b, hitMine.Position, hitOther.Position, budget)
	total += #b.pieces - before
	lines[b] = other
end

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= D.Night.From or t < D.Night.To
end

local function step()
	if dirty then
		rescan()
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local at = cam.CFrame.Position
	local half = lite()
	local range = if half then D.Range / 2 else D.Range
	local cap = if half then math.floor(D.Total / 2) else D.Total
	local per = if half then math.floor(D.PerBuilding / 2) else D.PerBuilding
	local near: { { b: Building, d: number } } = {}
	for inst, b in buildings do
		if not inst.Parent then
			dirty = true
			continue
		end
		local d = Kit.Distance(b, at)
		if b.dressed and d > range + D.Hysteresis then
			release(b)
		elseif d <= range then
			table.insert(near, { b = b, d = d })
		elseif b.dressed then
			table.insert(near, { b = b, d = d })
		end
	end
	table.sort(near, function(x, y)
		return x.d < y.d
	end)
	-- Over the cap (LiteMode just turned on): drop the farthest.
	local i = #near
	while total > cap and i > 0 do
		if near[i].b.dressed then
			release(near[i].b)
		end
		i -= 1
	end
	Kit.SetMeshCap(if half then math.floor(D.MeshTotal / 2) else D.MeshTotal)
	local made = 0
	for _, n in near do
		if made >= D.NewPerCheck then
			break
		end
		local b = n.b
		if not b.dressed and n.d <= range then
			-- Out of pieces: take them back from the farthest dressed building that is farther than this one
			-- (else walking on leaves the old buildings dressed and the new ones near you plain).
			local j = #near
			while cap - total < per and j > 0 and near[j].d > n.d do
				if near[j].b.dressed then
					release(near[j].b)
				end
				j -= 1
			end
			local budget = math.min(per, cap - total)
			if budget < 6 then
				break
			end
			Kit.Dress(b, budget, keepOutNear(b))
			total += #b.pieces
			if #b.pieces + 4 <= budget then -- room for the whole line (rope + 3 bits of washing)
				tryLine(b, budget)
			end
			made += 1
		end
	end
	-- Night: warm windows on the nearest dressed buildings, a real light on the nearest few panes.
	local night = isNight()
	local litB, lights = 0, 0
	local maxB = if half then math.ceil(D.LitBuildings / 2) else D.LitBuildings
	local maxL = if half then math.ceil(D.LitLights / 2) else D.LitLights
	for _, n in near do
		local b = n.b
		if b.dressed then
			local level = 0
			if night and #b.panes > 0 and litB < maxB then
				litB += 1
				level = 1
				if lights < maxL then
					lights += 1
					level = 2
				end
			end
			Kit.SetLit(b, level)
		end
	end
end

task.spawn(function()
	while true do
		task.wait(D.Every)
		local ok, err = pcall(step)
		if not ok then
			warn("BuildingDress:", err)
			task.wait(5)
		end
	end
end)
