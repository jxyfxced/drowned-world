--!strict
-- Loose loot on the sea floor (brother A 2026-12-10: "add more loose loot in underwater locations and increase
-- everything in water, more scarce the further from raft, others only in certain locations"). Config.SEA_LOOT.
-- Round every crew raft: rings of small things lying on the sand (planks, plastic bottles, rope, scrap, a few
-- coins), many close to the raft and fewer far out. At each drowned place (Config.ACT1_PLACES) a handful of better
-- finds (scrap, coin piles, rope, now and then an air tank) that only lie there. Each thing glows a little and
-- sparkles so you can spot it from above. Swim over it (PickupDistance) and it goes in your bag: no button.
-- An empty spot gets something new after Respawn seconds. Models: workspace.SeaLoot (parts "SeaLoot", attributes
-- Item, Amount, RaftName). The server checks the distance; the client only gets a toast (DebrisRequest "Caught").
-- Floating on top (SEA_LOOT.Float, brother A 2026-12-11): over each drowned place a small cluster bobs on the surface
-- and shows what's below (food cans over the food court, metal parts over the bus garage...). Swim or boat into one
-- (FloatPickup). Food goes into your hand (FoodService.ToHand); everything else into your bag.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Places = require(Shared:WaitForChild("Places"))
local ItemInfo = require(Shared:WaitForChild("ItemInfo"))
local SunkenTown = require(Shared:WaitForChild("SunkenTown"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local FoodService = require(script.Parent:WaitForChild("FoodService"))
local DebrisService = require(script.Parent:WaitForChild("DebrisService"))

local SeaLootService = {}

local C = Config.SEA_LOOT
local folder: Folder
local rng = Random.new()
type Spot = { raft: Model, at: Vector3, items: { any }, part: BasePart?, ready: number, float: boolean? }
local spots: { Spot } = {}
local done: { [Model]: boolean } = {}

local LOOK: { [string]: { size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType? } } = {
	Plank = { size = Vector3.new(4, 0.5, 1), color = Color3.fromRGB(150, 110, 70), material = Enum.Material.WoodPlanks },
	Plastic = { size = Vector3.new(0.9, 1.8, 0.9), color = Color3.fromRGB(90, 190, 240), material = Enum.Material.Glass, shape = Enum.PartType.Cylinder },
	Rope = { size = Vector3.new(0.8, 2, 2), color = Color3.fromRGB(200, 170, 110), material = Enum.Material.Fabric, shape = Enum.PartType.Cylinder },
	Scrap = { size = Vector3.new(1.8, 0.8, 1.4), color = Color3.fromRGB(150, 155, 165), material = Enum.Material.CorrodedMetal },
	Coins = { size = Vector3.new(0.5, 1.6, 1.6), color = Color3.fromRGB(255, 205, 60), material = Enum.Material.Metal, shape = Enum.PartType.Cylinder },
	AirTank = { size = Vector3.new(2.4, 0.9, 0.9), color = Color3.fromRGB(240, 120, 40), material = Enum.Material.Metal, shape = Enum.PartType.Cylinder },
	FoodCan = { size = Vector3.new(1.3, 1, 1), color = Color3.fromRGB(225, 60, 50), material = Enum.Material.Metal, shape = Enum.PartType.Cylinder },
	Coconut = { size = Vector3.new(1.3, 1.3, 1.3), color = Color3.fromRGB(120, 80, 45), material = Enum.Material.Wood, shape = Enum.PartType.Ball },
}

local function pick(items: { any }): any
	local total = 0
	for _, it in items do
		total += it.Weight
	end
	local r = rng:NextNumber(0, total)
	for _, it in items do
		r -= it.Weight
		if r <= 0 then
			return it
		end
	end
	return items[1]
end

local function place(spot: Spot)
	local it = pick(spot.items)
	local look = LOOK[it.Item] or LOOK.Scrap
	-- The item's Studio AI look when it has one (Scrap was a plain grey block here).
	local mesh = DebrisService.MeshFor(it.Item)
	local meshLook = (Config.DEBRIS_MESHES or {})[it.Item]
	local p: BasePart = mesh or Instance.new("Part")
	p.Name = "SeaLoot"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	local size = if mesh and meshLook and meshLook.Size then meshLook.Size else look.size
	p.Size = if spot.float then size * 1.6 else size
	if mesh then
		p.Material = Enum.Material.Plastic -- the texture is the look
	else
		p.Color = look.color
		p.Material = look.material
		if look.shape and p:IsA("Part") then
			p.Shape = look.shape
		end
	end
	p:SetAttribute("Item", it.Item)
	p:SetAttribute("Amount", rng:NextInteger(it.Amount[1], it.Amount[2]))
	p:SetAttribute("RaftName", spot.raft.Name)
	if spot.float then -- riding on the water, tipped a little, with its picture over it so you know what's below
		p.CFrame = CFrame.new(spot.at + Vector3.new(0, p.Size.Y * 0.3, 0))
			* CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6.28), rng:NextNumber(-0.25, 0.25))
		local tag = Instance.new("BillboardGui")
		tag.Size = UDim2.fromOffset(34, 34)
		tag.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
		tag.MaxDistance = 90
		tag.LightInfluence = 0
		tag.Parent = p
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Text = ItemInfo.Get(it.Item).Icon
		l.TextScaled = true
		l.Parent = tag
		p.Parent = folder
		spot.part = p
		return
	else
		p.CFrame = CFrame.new(spot.at + Vector3.new(0, size.Y / 2 + 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	end
	-- A soft glow and a slow sparkle: you see it from the surface, and in the dark.
	local glow = if it.Item == "Coins" or it.Item == "AirTank" then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(170, 240, 255)
	if it.Item == "Coins" or it.Item == "AirTank" then -- lights only on the good finds (phones: few lights)
		local light = Instance.new("PointLight")
		light.Color = glow
		light.Range = 8
		light.Brightness = 1
		light.Parent = p
	end
	-- a soft mist, not sparkles (brother A 2026-12-10: sparkles only on rare things)
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mist")).Add(p, glow, false, 0.7)
	p.Parent = folder
	spot.part = p
end

-- The sand under a spot (the floor is flat; a raycast finds rubble / roads on it when there are some).
local function floorAt(x: number, z: number): Vector3
	local top = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET - 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -Config.LOOK_WATER_DEPTH - 20, 0), params)
	return if hit then hit.Position else Vector3.new(x, SunkenTown.Floor(), z)
end

local function addSpots(raft: Model)
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return
	end
	done[raft] = true
	local origin = Vector3.new(ox, 0, oz)
	for _, ring in C.Rings do
		for _ = 1, ring.Count do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = math.sqrt(rng:NextNumber(ring.Inner ^ 2, ring.Outer ^ 2)) -- even spread over the ring
			local p = origin + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			table.insert(spots, { raft = raft, at = floorAt(p.X, p.Z), items = C.Items, part = nil, ready = 0 })
		end
	end
	for _, entry in Places.List() do
		local centre = (Places.TownOf(raft) or origin) + Places.Offset(entry.Bearing, entry.Distance)
		local r = math.min(Places.Radius(entry) * 0.6, 40)
		for _ = 1, C.PlaceCount do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = rng:NextNumber(4, math.max(6, r))
			local p = centre + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			table.insert(spots, { raft = raft, at = floorAt(p.X, p.Z), items = C.PlaceItems, part = nil, ready = 0 })
		end
		local float = C.Float and C.Float[entry.Name]
		if float then
			local sea = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
			for _ = 1, float.Count do
				local a = rng:NextNumber(0, math.pi * 2)
				local d = rng:NextNumber(3, math.max(8, r * 0.8))
				local p = centre + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
				table.insert(spots, { raft = raft, at = Vector3.new(p.X, sea - 0.1, p.Z), items = float.Items, part = nil, ready = 0, float = true })
			end
		end
	end
end

local function dropRaft(raft: Model)
	for i = #spots, 1, -1 do
		local s = spots[i]
		if s.raft == raft then
			if s.part then
				s.part:Destroy()
			end
			table.remove(spots, i)
		end
	end
	done[raft] = nil
end

local function collect(player: Player, spot: Spot)
	local p = spot.part :: BasePart
	local item = p:GetAttribute("Item") :: string
	local n = p:GetAttribute("Amount") :: number
	if Config.FOODS[item] then -- a food can or a coconut: into your hand (full hand: it stays floating)
		if not FoodService.ToHand(player, item, 15) then
			return
		end
		p:Destroy()
		spot.part = nil
		spot.ready = os.clock() + C.Respawn
		return
	end
	if item ~= "Coins" and not InventoryService.HasRoom(player, item) then
		return
	end
	if item == "AirTank" and InventoryService.Get(player, "AirTank") >= Config.AIR_TANK_MAX then
		item, n = "Coins", 3 -- tanks full: a few coins instead
	end
	local got = InventoryService.Add(player, item, n)
	if got <= 0 then
		return
	end
	p:Destroy()
	spot.part = nil
	spot.ready = os.clock() + C.Respawn
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("DebrisRequest") :: RemoteEvent?
	if ev then
		ev:FireClient(player, "Caught", item, got)
	end
end

function SeaLootService.Init()
	folder = Instance.new("Folder")
	folder.Name = "SeaLoot"
	folder.Parent = workspace
end

function SeaLootService.Start()
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(0.4)
			tick += 1
			-- Rafts come and go.
			if tick % 5 == 0 then
				local rafts = workspace:FindFirstChild("Rafts")
				for raft in done do
					if not raft.Parent then
						dropRaft(raft)
					end
				end
				for _, raft in if rafts then rafts:GetChildren() else {} do
					if raft:IsA("Model") and not done[raft] and raft:GetAttribute("OriginX") ~= nil then
						addSpots(raft)
					end
				end
				local now = os.clock()
				for _, s in spots do
					if not s.part and now >= s.ready then
						place(s)
					end
				end
			end
			-- Pick-ups: anyone swimming over a thing.
			for _, player in Players:GetPlayers() do
				local char = player.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and hum and hum.Health > 0 then
					local under = root.Position.Y < Config.RAFT_DECK_Y - 3
					for _, s in spots do
						if s.part then
							local reach = if s.float then C.FloatPickup else C.PickupDistance
							if (s.float or under) and (s.part.Position - root.Position).Magnitude <= reach then
								collect(player, s)
							end
						end
					end
				end
			end
		end
	end)
end

return SeaLootService
