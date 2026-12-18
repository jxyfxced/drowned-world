--!strict
-- Roads between the places around your crew's raft (Config.ACT1_ROUTES; docs/map.md §9 "Between places"), so the
-- sea between two places isn't empty: half-sunk street lights along Coastal Highway and Main Street, and old
-- Beach Road boardwalk sections on pilings you can climb onto and rest on between swims. Lamps light up at night.
-- Display only (no server part, no RemoteEvent: nothing to decide). Built locally like PlacesView, around the
-- same raft origin, with a fixed seed so everyone sees the same lean, broken lamps and missing planks.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local view = Instance.new("Folder")
view.Name = "RoadsView"
view.Parent = workspace

local POLE = Color3.fromRGB(88, 96, 104)
local LAMP_OFF = Color3.fromRGB(170, 170, 160)
local LAMP_ON = Color3.fromRGB(255, 214, 140)
local PLANK = Color3.fromRGB(150, 112, 74)
local PILE = Color3.fromRGB(96, 72, 50)

local builtFor: string? = nil
local heads: { BasePart } = {}
local lights: { Light } = {}

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?, collide: boolean): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide
	p.CanTouch = false
	p.CanQuery = collide
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- turns a cylinder's X axis up

-- One lamp post: base at the sea floor, pole sticks out of the water, arm reaches over the old road.
-- `base` = the water-line point, its LookVector along the road; `side` = +1 / -1 (which side of the road).
local function lamp(parent: Instance, base: CFrame, side: number, rng: Random, withLight: boolean): boolean
	local m = Instance.new("Model")
	m.Name = "StreetLight"
	local sea = Config.RAFT_DECK_Y
	-- Lean a little (the flood pushed them), turned so the arm hangs over the road.
	local tilt = CFrame.Angles(math.rad(rng:NextNumber(-7, 7)), 0, math.rad(rng:NextNumber(-7, 7)))
	local face = base * CFrame.Angles(0, if side > 0 then math.rad(90) else math.rad(-90), 0) -- LookVector -> road middle
	local root = CFrame.new(base.Position.X, sea, base.Position.Z) * (face - face.Position) * tilt
	local broken = rng:NextNumber() < Config.ROUTE_LAMP_BROKEN_CHANCE
	local height = if broken then rng:NextNumber(5, 8) else 12
	local depth = (Config.LOOK_WATER_DEPTH or 40) + 10 -- extends solidly into the -46 seabed, never floating
	part(m, "Pole", Vector3.new(height + depth, 0.8, 0.8), root * CFrame.new(0, (height - depth) / 2, 0) * UPRIGHT, POLE, Enum.Material.Metal, Enum.PartType.Cylinder, true)
	local working = false
	if not broken then
		part(m, "Arm", Vector3.new(0.4, 0.4, 4.4), root * CFrame.new(0, height - 0.4, -2), POLE, Enum.Material.Metal, nil, false)
		local head = part(m, "Head", Vector3.new(1.4, 0.6, 2), root * CFrame.new(0, height - 0.9, -4), LAMP_OFF, Enum.Material.SmoothPlastic, nil, false)
		table.insert(heads, head)
		if withLight then
			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Bottom
			light.Angle = 100
			light.Range = 22
			light.Brightness = 3
			light.Color = LAMP_ON
			light.Enabled = false
			light.Parent = head
			table.insert(lights, light)
		end
		working = true
	end
	m.Parent = parent
	return working
end

-- One boardwalk section: thick grounded pilings extending all the way to the seabed + cross-brace + plank deck on top.
local function boardwalk(parent: Instance, base: CFrame, length: number, rng: Random)
	local m = Instance.new("Model")
	m.Name = "Boardwalk"
	local sea = Config.RAFT_DECK_Y
	local root = CFrame.new(base.Position.X, sea, base.Position.Z) * (base - base.Position)
	local gone = rng:NextNumber() < Config.ROUTE_BOARDWALK_GAP_CHANCE
	local top = if gone then rng:NextNumber(0.5, 1.5) else 2.4
	local depth = (Config.LOOK_WATER_DEPTH or 40) + 10 -- reaches solidly into seabed (-46), never floating!
	for _, x in { -3.2, 3.2 } do
		for _, z in { -length / 2 + 1, length / 2 - 1 } do
			part(m, "Piling", Vector3.new(top + depth, 2.2, 2.2), root * CFrame.new(x, (top - depth) / 2, z) * UPRIGHT, PILE, Enum.Material.Wood, Enum.PartType.Cylinder, true)
			if not gone then
				part(m, "RailPost", Vector3.new(0.6, 3.2, 0.6), root * CFrame.new(x, top + 2.0, z), PILE, Enum.Material.Wood, nil, false)
			end
		end
		-- Diagonal timber brace tying front & back pilings near waterline + side handrails
		if not gone then
			part(m, "TimberBrace", Vector3.new(0.65, 0.7, length - 2), root * CFrame.new(x, 0.4, 0), PILE, Enum.Material.WoodPlanks, nil, false)
			part(m, "HandRail", Vector3.new(0.45, 0.45, length - 1.2), root * CFrame.new(x, top + 3.4, 0), PLANK, Enum.Material.WoodPlanks, nil, false)
		end
	end
	if not gone then
		-- A little sag and twist so it reads as old and flooded, still flat enough to stand on.
		local twist = CFrame.Angles(math.rad(rng:NextNumber(-1.5, 1.5)), math.rad(rng:NextNumber(-2, 2)), math.rad(rng:NextNumber(-2, 2)))
		part(m, "Deck", Vector3.new(7.6, 0.7, length), root * CFrame.new(0, top + 0.3, 0) * twist, PLANK, Enum.Material.WoodPlanks, nil, true)
		-- Warm dockside lantern + crate/rope prop so boardwalk feels lived-in
		local lSide = if rng:NextNumber() < 0.5 then -3.2 else 3.2
		part(m, "LanternPost", Vector3.new(0.55, 5.4, 0.55), root * CFrame.new(lSide, top + 3.1, 0), PILE, Enum.Material.Wood, nil, false)
		local lHead = part(m, "DockLantern", Vector3.new(1.1, 1.3, 1.1), root * CFrame.new(lSide, top + 6.0, 0), Color3.fromRGB(255, 214, 132), Enum.Material.Neon, nil, false)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Shadows = Color3.fromRGB(255, 210, 128), 32, 1.2, false
		pl.Parent = lHead
		if rng:NextNumber() < 0.55 then
			part(m, "DockCrate", Vector3.new(2.2, 1.9, 2.2), root * CFrame.new(-lSide * 0.62, top + 1.55, rng:NextNumber(-2, 2)) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), Color3.fromRGB(168, 126, 78), Enum.Material.WoodPlanks, nil, true)
		end
	else
		-- Intentional storm-broken plank stub at piling edge so gaps read as broken bridge, not missing geometry
		part(m, "BrokenDeckStub", Vector3.new(7.4, 0.65, 3.2), root * CFrame.new(0, top + 0.25, -length / 2 + 1.8) * CFrame.Angles(math.rad(-14), 0, math.rad(4)), PLANK, Enum.Material.WoodPlanks, nil, true)
	end
	m.Parent = parent
end

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= Config.SCENERY_NIGHT_START or t < Config.SCENERY_NIGHT_END
end

local litNow: boolean? = nil
local lampToken = 0
local function refreshLamps()
	local night = isNight()
	if night == litNow then
		return
	end
	litNow = night
	-- A few lamps per frame (Config.NIGHT_LAMPS_PER_FRAME), not every head and light in one frame: that was a
	-- hitch on phones right as night started (brother A 2026-12-11: "fix lag when day change").
	lampToken += 1
	local token = lampToken
	task.spawn(function()
		local done = 0
		local function step(): boolean
			done += 1
			if done % Config.NIGHT_LAMPS_PER_FRAME == 0 then
				task.wait()
			end
			return token == lampToken -- a newer switch (or a rebuild) took over
		end
		for _, head in table.clone(heads) do
			head.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
			head.Color = if night then LAMP_ON else LAMP_OFF
			if not step() then
				return
			end
		end
		for _, light in table.clone(lights) do
			light.Enabled = night
			if not step() then
				return
			end
		end
	end)
end

local function build()
	local raft = myRaft()
	if not raft then
		return
	end
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return
	end
	if builtFor == raft.Name then
		return
	end
	builtFor = raft.Name
	view:ClearAllChildren()
	table.clear(heads)
	table.clear(lights)
	litNow = nil
	lampToken += 1 -- stops a lamp switch still running on the old lamps
	local origin = Vector3.new(x, 0, z)

	-- Where each place sits and how much room it takes (no lamp inside a place).
	local centres: { [string]: Vector3 } = {}
	local keepOut: { { at: Vector3, r: number } } = { { at = origin, r = Config.ROUTE_DECK_CLEAR } }
	for _, entry in Places.List() do
		local c = (Places.TownOf(raft) or origin) + Places.Offset(entry.Bearing, entry.Distance)
		centres[entry.Name] = c
		local r = Places.Radius(entry)
		if r > 0 then
			table.insert(keepOut, { at = c, r = r + Config.ROUTE_PLACE_GAP })
		end
	end
	local function clear(p: Vector3): boolean
		for _, k in keepOut do
			if Vector3.new(p.X - k.at.X, 0, p.Z - k.at.Z).Magnitude < k.r then
				return false
			end
		end
		return true
	end

	local lampCount, sectionCount, lit = 0, 0, 0
	for i, route in Config.ACT1_ROUTES do
		local a, b = centres[route.From], centres[route.To]
		if not a or not b then
			continue
		end
		local rng = Random.new(Config.ROUTE_SEED + i)
		local folder = Instance.new("Model")
		folder.Name = `{route.From}_{route.To}`
		local dir = b - a
		local len = dir.Magnitude
		if len < 1 then
			continue
		end
		local step = if route.Kind == "Boardwalk" then Config.ROUTE_BOARDWALK_EVERY else Config.ROUTE_STREETLIGHT_EVERY
		local d = step / 2
		local n = 0
		while d < len do
			local p = a + dir.Unit * d
			if clear(p) then
				local base = CFrame.lookAt(p, p + dir.Unit)
				if route.Kind == "Boardwalk" then
					boardwalk(folder, base, step, rng)
					sectionCount += 1
				else
					n += 1
					local side = if n % 2 == 0 then 1 else -1
					local wantLight = (lit % Config.ROUTE_LAMP_LIGHT_EVERY) == 0
					local working = lamp(folder, base * CFrame.new(side * 7, 0, 0), side, rng, wantLight)
					if working then
						lit += 1
					end
					lampCount += 1
				end
			end
			d += step
		end
		folder.Parent = view
		task.wait() -- spread over frames (phones)
	end
	view:SetAttribute("Lamps", lampCount)
	view:SetAttribute("Sections", sectionCount)
	view:SetAttribute("Lights", #lights)
	litNow = nil -- the clock may have switched the lamps while only some were built: do them all now
	refreshLamps()
end

Lighting:GetPropertyChangedSignal("ClockTime"):Connect(refreshLamps)

local function tryBuild()
	task.spawn(function()
		ReplicatedStorage:WaitForChild("MapTemplates", 30)
		build()
	end)
end
player:GetAttributeChangedSignal("CrewLeaderId"):Connect(tryBuild)
rafts.ChildAdded:Connect(tryBuild)
tryBuild()
