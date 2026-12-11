--!strict
-- Holdouts (cloud Claude 2026-12-11; user: "locations with a structure above water ... things that would be built if
-- the story actually happened and based on what built it will have enemies or whatever there").
-- story.md "What really happens after a flood like this": the people who stayed climbed and built. Beside some places
-- (Config.HOLDOUTS.Places) they left a stilt deck: legs in the water, a plank ramp and a ladder, a tarp roof, a painted
-- sign, their crates. They went east (the lookout notes); whoever fits the builders moved in:
--   Clinic    first-aid deck   -> Soggies (the sick who stayed and drank the flood water)
--   WaterPark snack deck       -> raccoons after the snacks
--   Mall      roof club deck   -> crabs
--   School    shelter deck     -> stray dogs (pets were allowed in the shelter; feed one and it's yours)
--   MiniGolf  golf crew's deck -> iguanas sunning on the dry boards
-- Built from plain parts per crew town (like LookoutService), so the shared map stays untouched. The stash (Loot)
-- lies on the deck once the mutants are beaten (from the start for dogs and iguanas).
-- NOT TESTED in Studio when written. Public: none.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local MutantService = require(script.Parent:WaitForChild("MutantService"))

local HoldoutService = {}

local H = Config.HOLDOUTS
local folder: Folder
local built: { [Model]: Model } = {}

local WOOD = Color3.fromRGB(205, 160, 106)
local DARK = Color3.fromRGB(168, 122, 78)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.WoodPlanks
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function dropStash(raft: Model, deck: BasePart, loot: { [string]: number })
	local Carry = require(script.Parent:WaitForChild("CarryService")) :: any
	local i = 0
	for item, amount in loot do
		local at = (deck.CFrame * CFrame.new(-4 + i * 4, deck.Size.Y / 2 + 1.5, deck.Size.Z / 2 - 5)).Position
		pcall(Carry.Spawn, raft, item, amount, at)
		i += 1
	end
end

local function buildOne(raft: Model, town: Vector3, entry: Places.Entry, info: any, into: Model)
	local okR, r = pcall(Places.Radius, entry)
	local radius = if okR and typeof(r) == "number" then r else 40
	local centre = town + Places.Offset(entry.Bearing, entry.Distance)
	local at = centre + Places.Offset(entry.Bearing + H.Side, radius + H.Gap + H.DeckSize.Z / 2)
	local sea = Config.LANDMARK_BASE_Y
	-- -Z (LookVector) faces away from the place: the ramp and ladder are on the open-water side
	local base = CFrame.lookAt(Vector3.new(at.X, sea, at.Z), Vector3.new(2 * at.X - centre.X, sea, 2 * at.Z - centre.Z))
	local size = H.DeckSize
	local hx, hz = size.X / 2, size.Z / 2
	local top = H.DeckHeight

	local sub = Instance.new("Model")
	sub.Name = entry.Name
	sub:SetAttribute("Place", entry.Name)
	sub:SetAttribute("Kind", info.Kind)

	local deck = part(sub, "Deck", size, base * CFrame.new(0, top - size.Y / 2, 0), WOOD)
	sub.PrimaryPart = deck
	-- legs: from under the sea to the deck; the back two go on up to hold the tarp
	for _, s in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		local up = if s.Y > 0 then 9 else 0
		part(sub, "Leg", Vector3.new(1.4, top + 12 + up, 1.4), base * CFrame.new(s.X * (hx - 1), (top + up - 12) / 2, s.Y * (hz - 1)), DARK)
	end
	-- tarp roof over the back half (the place side), sloping down to the back
	local tarp = part(sub, "Tarp", Vector3.new(size.X + 2, 0.3, hz + 3), base * CFrame.new(0, top + 8.2, hz / 2) * CFrame.Angles(math.rad(-10), 0, 0), info.Tarp, Enum.Material.Fabric)
	tarp.CanCollide = false
	for _, x in { -(hx - 1), hx - 1 } do
		part(sub, "Post", Vector3.new(0.8, 7.2, 0.8), base * CFrame.new(x, top + 3.6, 1), DARK)
	end
	-- rails on the sides and the back (the front stays open: ramp and ladder)
	part(sub, "Rail", Vector3.new(size.X, 0.4, 0.4), base * CFrame.new(0, top + 3, hz - 0.3), DARK)
	part(sub, "Rail", Vector3.new(0.4, 0.4, size.Z), base * CFrame.new(-(hx - 0.3), top + 3, 0), DARK)
	part(sub, "Rail", Vector3.new(0.4, 0.4, size.Z), base * CFrame.new(hx - 0.3, top + 3, 0), DARK)
	-- a plank ramp from the water up to the front edge (walk or swim onto it), and a ladder beside it
	local run = 16
	local angle = math.atan2(top + 2, run)
	part(sub, "Ramp", Vector3.new(6, 0.6, math.sqrt(run * run + (top + 2) ^ 2)), base * CFrame.new(-6, (top - 2) / 2 - 0.3, -(hz + run / 2)) * CFrame.Angles(-angle, 0, 0), WOOD)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, top + 6, 2)
	ladder.CFrame = base * CFrame.new(7, (top + 6) / 2 - 5, -(hz + 1))
	ladder.Color = DARK
	ladder.Material = Enum.Material.Wood
	ladder.Parent = sub
	-- what they left: crates and a barrel under the tarp (painted in the place's colour)
	part(sub, "Crate", Vector3.new(3, 3, 3), base * CFrame.new(-(hx - 3.5), top + 1.5, hz - 3.5), info.Trim, Enum.Material.Wood)
	part(sub, "Crate", Vector3.new(2.4, 2.4, 2.4), base * CFrame.new(-(hx - 6.6), top + 1.2, hz - 3.2) * CFrame.Angles(0, math.rad(20), 0), WOOD, Enum.Material.Wood)
	local barrel = part(sub, "Barrel", Vector3.new(3.2, 2.6, 2.6), base * CFrame.new(hx - 3.5, top + 1.6, hz - 3.5) * CFrame.Angles(0, 0, math.rad(90)), info.Trim, Enum.Material.Metal)
	barrel.Shape = Enum.PartType.Cylinder
	-- the painted sign on the tarp's front edge, readable from the water
	local sign = part(sub, "Sign", Vector3.new(14, 3, 0.3), base * CFrame.new(0, top + 8.6, -0.4), Color3.fromRGB(250, 245, 230), Enum.Material.SmoothPlastic)
	sign.CanCollide = false
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.Parent = sign
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.Text = info.Sign
	l.TextColor3 = info.Trim
	l.TextScaled = true
	l.Parent = g
	-- a flag, seen from far
	part(sub, "Pole", Vector3.new(0.4, 8, 0.4), base * CFrame.new(-(hx - 1), top + 16, hz - 1), DARK)
	local flag = part(sub, "Flag", Vector3.new(3.4, 2.2, 0.15), base * CFrame.new(-(hx - 3), top + 18.6, hz - 1), info.Trim, Enum.Material.Fabric)
	flag.CanCollide = false
	sub.Parent = into

	-- who moved in
	local group = `Holdout_{raft.Name}_{entry.Name}`
	sub:SetAttribute("Group", group)
	local kind: string = info.Kind
	local count: number = info.Count
	if kind == "Iguana" or kind == "Dog" then
		local svc = require(script.Parent:WaitForChild(if kind == "Dog" then "DogService" else "IguanaService")) :: any
		for _ = 1, count do
			pcall(svc.SpawnOn, deck)
		end
		dropStash(raft, deck, info.Loot)
	else
		local stages = if entry.Distance >= H.StageFar[2] then { 1, 2, 3 } elseif entry.Distance >= H.StageFar[1] then { 1, 1, 2 } else { 1, 1, 1 }
		local area = { cf = CFrame.new(deck.Position.X, sea + top, deck.Position.Z) * base.Rotation, half = Vector2.new(hx - 2, hz - 2) }
		for i = 1, count do
			local x = -(hx - 5) + (i - 1) * ((2 * hx - 10) / math.max(1, count - 1))
			MutantService.Spawn(kind, stages[(i - 1) % #stages + 1], area, group, Vector2.new(x, 2))
		end
		local conn: RBXScriptConnection
		conn = MutantService.Beaten:Connect(function(g2: string?)
			if not sub.Parent then
				conn:Disconnect()
			elseif g2 == group and MutantService.Alive(group) == 0 then
				conn:Disconnect()
				sub:SetAttribute("Cleared", true)
				dropStash(raft, deck, info.Loot)
			end
		end)
	end
end

local function build(raft: Model)
	if built[raft] or not raft.Parent then
		return
	end
	local town = Places.TownOf(raft)
	if not town then
		return
	end
	local m = Instance.new("Model")
	m.Name = "Holdouts"
	m:SetAttribute("RaftName", raft.Name)
	m.Parent = folder
	built[raft] = m
	for _, entry in Places.List() do
		local info = H.Places[entry.Name]
		if info then
			local ok, err = pcall(buildOne, raft, town, entry, info, m)
			if not ok then
				warn("[HoldoutService]", entry.Name, err)
			end
		end
	end
end

local function clear(raft: Model)
	local m = built[raft]
	if m then
		for _, sub in m:GetChildren() do
			local group = sub:GetAttribute("Group")
			if typeof(group) == "string" then
				MutantService.Clear(group)
			end
		end
		m:Destroy()
		built[raft] = nil
	end
end

function HoldoutService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Holdouts"
	folder.Parent = workspace
end

function HoldoutService.Start()
	if not H.Enabled then
		return
	end
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(2, build, raft)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			clear(raft)
			task.delay(1, build, raft)
		end)
		raft.AncestryChanged:Connect(function()
			if not raft.Parent then
				clear(raft)
			end
		end)
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
end

return HoldoutService
