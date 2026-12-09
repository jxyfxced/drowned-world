--!strict
-- Loot spots of the town around each crew raft (Places.luau, Config.ACT1_PLACES; brother A 2026-12-09: "add damage
-- to houses letting you loot"). Clients draw the places themselves (PlacesView.client); the server keeps one
-- invisible spot per lootable building per raft in workspace.LootSpots, with a ProximityPrompt "Break in".
-- Each hit (hold E) takes LOOT_HIT_DAMAGE; at 0 the hitter gets one roll of LOOT_DROPS and the spot is "Looted"
-- until LOOT_RESPAWN_SECONDS later. The server checks the raft, the distance and the cooldown.
-- Spot attributes (clients read them for the look): RaftName, Place, LootId, Health, MaxHealth, Looted.
--
-- Server API: PlaceService.SpotsFor(raft): { BasePart }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local Places = require(Shared:WaitForChild("Places"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local PlaceService = {}

local folder: Folder
local spotsByRaft: { [Model]: { BasePart } } = {}
local lastHit: { [Player]: number } = {}
local rng = Random.new()

local function originOf(raft: Model): Vector3?
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) == "number" and typeof(z) == "number" then
		return Vector3.new(x, 0, z)
	end
	return nil
end

-- B-AI: backpacks (Config.BAG_PACKS) are found only inside places: one roll per break-in, best pack first, only
-- a pack better than the one you hold. Rolled before the other loot so a full bag never blocks it (packs take no slot).
local function rollPack(player: Player, place: any, got: { [string]: number })
	if typeof(place) ~= "string" then
		return
	end
	local have = InventoryService.BestPack(player)
	for i = #Config.BAG_PACKS, have + 1, -1 do
		local pack = Config.BAG_PACKS[i]
		local chance = pack.Places[place]
		if chance and rng:NextNumber() <= chance then
			if InventoryService.Add(player, pack.Item, 1) > 0 then
				got[pack.Item] = 1
			end
			return
		end
	end
end

local function rollLoot(player: Player, place: any): { [string]: number }
	local got = {}
	rollPack(player, place, got)
	for item, roll in Config.LOOT_DROPS do
		if rng:NextNumber() <= roll[3] then
			local n = rng:NextInteger(roll[1], roll[2])
			local added = InventoryService.Add(player, item, n)
			if added > 0 then
				got[item] = added
			end
		end
	end
	return got
end

local function hit(player: Player, spot: BasePart)
	local now = os.clock()
	if now - (lastHit[player] or 0) < Config.LOOT_HIT_COOLDOWN then
		return
	end
	if spot:GetAttribute("Looted") == true then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	if not raft or raft.Name ~= spot:GetAttribute("RaftName") then
		return -- another crew's town
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	-- Near the building's box (big buildings: measure to its surface, not its centre).
	local localPos = spot.CFrame:PointToObjectSpace(root.Position)
	local half = spot.Size / 2
	local outside = Vector3.new(
		math.max(math.abs(localPos.X) - half.X, 0),
		math.max(math.abs(localPos.Y) - half.Y, 0),
		math.max(math.abs(localPos.Z) - half.Z, 0)
	)
	if outside.Magnitude > Config.LOOT_PROMPT_DISTANCE + 6 then
		return
	end
	lastHit[player] = now
	local health = ((spot:GetAttribute("Health") :: number?) or Config.LOOT_MAX_HEALTH) - GearService.LootDamage(player, Config.LOOT_HIT_DAMAGE)
	spot:SetAttribute("Health", math.max(0, health))
	spot:SetAttribute("HitCount", ((spot:GetAttribute("HitCount") :: number?) or 0) + 1) -- clients shake on change
	if health > 0 then
		return
	end
	spot:SetAttribute("Looted", true)
	local prompt = spot:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = false
	end
	local got = rollLoot(player, spot:GetAttribute("Place"))
	local parts = {}
	for item, n in got do
		table.insert(parts, `{item}={n}`)
	end
	table.sort(parts)
	spot:SetAttribute("LastLoot", table.concat(parts, ",")) -- the client shows it as a pop-up
	task.delay(Config.LOOT_RESPAWN_SECONDS, function()
		if spot.Parent then
			spot:SetAttribute("Looted", false)
			spot:SetAttribute("Health", Config.LOOT_MAX_HEALTH)
			if prompt then
				prompt.Enabled = true
			end
		end
	end)
end

local function makeSpots(raft: Model)
	local origin = originOf(raft)
	if not origin or spotsByRaft[raft] then
		return
	end
	local list = {}
	for _, entry in Places.List() do
		local centre = origin + Places.Offset(entry.Bearing, entry.Distance)
		for id, spotInfo in Places.LootSpots(entry) do
			local spot = Instance.new("Part")
			spot.Name = "LootSpot"
			spot.Anchored = true
			spot.CanCollide = false
			spot.CanTouch = false
			spot.CanQuery = false
			spot.Transparency = 1
			spot.Size = Vector3.new(math.max(spotInfo.size.X, 4), math.max(spotInfo.size.Y, 4), math.max(spotInfo.size.Z, 4))
			spot.CFrame = CFrame.new(centre + spotInfo.offset)
			spot:SetAttribute("RaftName", raft.Name)
			spot:SetAttribute("Place", entry.Name)
			spot:SetAttribute("LootId", id)
			spot:SetAttribute("MaxHealth", Config.LOOT_MAX_HEALTH)
			spot:SetAttribute("Health", Config.LOOT_MAX_HEALTH)
			spot:SetAttribute("Looted", false)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Break in"
			prompt.ObjectText = entry.Title
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = Config.LOOT_HIT_HOLD
			prompt.MaxActivationDistance = Config.LOOT_PROMPT_DISTANCE
			prompt.RequiresLineOfSight = false
			prompt.Parent = spot
			prompt.Triggered:Connect(function(player)
				hit(player, spot)
			end)
			spot.Parent = folder
			table.insert(list, spot)
		end
	end
	spotsByRaft[raft] = list
end

function PlaceService.SpotsFor(raft: Model): { BasePart }
	return spotsByRaft[raft] or {}
end

function PlaceService.Init()
	folder = Instance.new("Folder")
	folder.Name = "LootSpots"
	folder.Parent = workspace
end

function PlaceService.Start()
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if raft:IsA("Model") then
			task.defer(makeSpots, raft)
			-- The raft may get its origin a moment after it appears: make the spots then (once).
			raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
				makeSpots(raft)
			end)
			raft.AncestryChanged:Connect(function()
				if not raft.Parent then
					for _, spot in spotsByRaft[raft] or {} do
						spot:Destroy()
					end
					spotsByRaft[raft] = nil
				end
			end)
		end
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, raft in rafts:GetChildren() do
		onRaft(raft)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
	end)
end

return PlaceService
