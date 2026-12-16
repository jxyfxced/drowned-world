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
	if typeof(place) == "string" then
		for item, chances in Config.LOOT_PLACE_DROPS do
			local chance = chances[place]
			if chance and InventoryService.Get(player, item) == 0 and rng:NextNumber() <= chance then
				if InventoryService.Add(player, item, 1) > 0 then
					got[item] = 1
				end
			end
		end
	end
	-- Ready cooked food where someone was cooking when the water came (Config.MEAL_PLACES; brother A 2026-12-11): it
	-- goes straight into your hand (FoodService), like any cooked food.
	local meal = if typeof(place) == "string" then Config.MEAL_PLACES[place] else nil
	if meal and rng:NextNumber() <= meal.Chance then
		local FoodService = require(script.Parent:WaitForChild("FoodService")) :: any
		if FoodService.ToHand(player, meal.Item, meal.Hunger) then
			got[meal.Item] = 1
		end
	end
	-- A wallet left behind (Config.WALLET, boss 2026-12-14): opened on the spot, the coins go straight in (Coins take
	-- no bag slot). got.Wallet = the coins, so the pop-up can say "Found a wallet: +N coins" (PlacesView).
	if rng:NextNumber() <= Config.WALLET.Chance then
		local coins = rng:NextInteger(Config.WALLET.Coins[1], Config.WALLET.Coins[2])
		if InventoryService.Add(player, "Coins", coins) > 0 then
			got.Wallet = coins
		end
	end
	local entry = if typeof(place) == "string" then Places.Get(place) else nil
	local mult = if entry then Places.Ring(entry).LootMult else 1 -- B-AI: far rings pay more (Config.PLACE_RINGS)
	for item, roll in Config.LOOT_DROPS do
		if rng:NextNumber() <= roll[3] then
			local n = rng:NextInteger(roll[1], roll[2])
			if roll[2] > 1 then -- materials only; single gear stays one copy
				n = math.max(n, math.round(n * mult))
			end
			local added = InventoryService.Add(player, item, n)
			if added > 0 then
				got[item] = added
			end
		end
	end
	return got
end

local function hitSound(spot: BasePart, name: string)
	local info = Config.AUDIO_SFX[name]
	if not info then
		return
	end
	local s = Instance.new("Sound")
	local ids = (info :: any).Ids
	s.SoundId = if ids then ids[math.random(#ids)] else info.Id -- a random take (Config.AUDIO_SFX Ids)
	s.Volume = info.Volume
	s.RollOffMaxDistance = 120
	s.Parent = spot
	s:Play()
	game:GetService("Debris"):AddItem(s, 4)
end

-- mult: the axe hits harder (ChopService: Config.CHOP.BreakMult); the prompt's hand hit is 1.
local function hit(player: Player, spot: BasePart, mult: number?)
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
	local health = ((spot:GetAttribute("Health") :: number?) or Config.LOOT_MAX_HEALTH)
		- GearService.LootDamage(player, Config.LOOT_HIT_DAMAGE) * (mult or 1)
	spot:SetAttribute("Health", math.max(0, health))
	spot:SetAttribute("HitCount", ((spot:GetAttribute("HitCount") :: number?) or 0) + 1) -- clients shake on change
	if health > 0 then
		hitSound(spot, "WoodBreak")
		return
	end
	hitSound(spot, "GlassBreak") -- the window gives way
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
		local centre = (Places.TownOf(raft) or origin) + Places.Offset(entry.Bearing, entry.Distance)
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
			spot:SetAttribute("Ring", Places.Ring(entry).Name)
			spot:SetAttribute("LootId", id)
			spot:SetAttribute("MaxHealth", Config.LOOT_MAX_HEALTH)
			spot:SetAttribute("Health", Config.LOOT_MAX_HEALTH)
			spot:SetAttribute("Looted", false)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Break in"
			prompt.ObjectText = `{entry.Title} · {Places.Ring(entry).Label}`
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
	-- Server-backed supply chests inside each of the 14 large enterable coastal houses & shops (Config.COASTAL_TOWN.Houses)
	local town = Places.TownOf(raft) or origin
	local TOWN = (Config :: any).COASTAL_TOWN
	if TOWN and TOWN.Houses then
		local base = CFrame.fromMatrix(Vector3.new(town.X, 0, town.Z), Places.EAST, Vector3.yAxis)
		local sea = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
		for _, h in TOWN.Houses do
			local cf = base * CFrame.new(h.E, sea + 2.8, -h.N) * CFrame.Angles(0, math.rad(h.Yaw or 0), 0) * CFrame.new(0, 0, -h.D * 0.08)
			local chest = Instance.new("Part")
			chest.Name = "LootSpot"
			chest.Anchored = true
			chest.CanCollide = true
			chest.Size = Vector3.new(4.4, 2.4, 2.8)
			chest.CFrame = cf
			chest.Color = Color3.fromRGB(146, 102, 58)
			chest.Material = Enum.Material.WoodPlanks
			-- Detailed coastal supply crate trim: dark timber lid, iron corner straps & brass latch
			local function trim(name: string, sz: Vector3, off: CFrame, col: Color3, mat: Enum.Material)
				local p = Instance.new("Part")
				p.Name = name
				p.Anchored = true
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.Size = sz
				p.CFrame = cf * off
				p.Color = col
				p.Material = mat
				p.Parent = chest
			end
			trim("Lid", Vector3.new(4.65, 0.5, 3.05), CFrame.new(0, 1.35, 0), Color3.fromRGB(108, 72, 42), Enum.Material.WoodPlanks)
			for _, sx in { -1.75, 1.75 } do
				trim("Strap", Vector3.new(0.32, 2.75, 3.12), CFrame.new(sx, 0.12, 0), Color3.fromRGB(54, 58, 64), Enum.Material.CorrodedMetal)
			end
			trim("Latch", Vector3.new(0.65, 0.55, 0.25), CFrame.new(0, 1.0, -1.52), Color3.fromRGB(224, 178, 56), Enum.Material.Metal)
			chest:SetAttribute("RaftName", raft.Name)
			chest:SetAttribute("Place", h.Id)
			chest:SetAttribute("Ring", h.District)
			chest:SetAttribute("LootId", h.Id .. "_Chest")
			chest:SetAttribute("MaxHealth", Config.LOOT_MAX_HEALTH)
			chest:SetAttribute("Health", Config.LOOT_MAX_HEALTH)
			chest:SetAttribute("Looted", false)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Search Supplies"
			prompt.ObjectText = h.Name
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = Config.LOOT_HIT_HOLD
			prompt.MaxActivationDistance = Config.LOOT_PROMPT_DISTANCE
			prompt.RequiresLineOfSight = false
			prompt.Parent = chest
			prompt.Triggered:Connect(function(player)
				hit(player, chest)
			end)
			chest.Parent = folder
			table.insert(list, chest)
		end
	end
	spotsByRaft[raft] = list
end

-- The MISSING board, found in the world (brother A 2026-12-10): torn off the gas station's wall, floating on a pallet
-- on the near side of the station, the closest place to the raft. "Take" -> the item MissingBoard in your backpack and
-- raft "BoardFound" = true (saved with the run); you place it on a floor of your base (RaftService, FLOOR_ADDONS).
-- At most Config.MISSING_BOARD_PER_SERVER boards float at once in a server (brother A 2026-12-10: "one-2 ... each
-- person can only get it once per base"); a base that took it never gets another. When one is taken, the next base
-- still without it gets one.
local boardFinds: { [Model]: Model } = {}
local function boardCount(): number
	local n = 0
	for _ in boardFinds do
		n += 1
	end
	return n
end
local function makeBoardFind(raft: Model)
	local origin = originOf(raft)
	if not origin or boardFinds[raft] or raft:GetAttribute("BoardFound") == true or not raft.Parent then
		return
	end
	if boardCount() >= Config.MISSING_BOARD_PER_SERVER then
		return
	end
	local B = Config.MISSING_BOARD_FIND
	local at = origin + Places.Offset(B.Bearing, B.Distance)
	local seaY = Config.RAFT_DECK_Y + 0.4 -- the pallet's top sits level with your raft deck, above the waves
	local face = CFrame.lookAt(Vector3.new(at.X, seaY, at.Z), Vector3.new(origin.X, seaY, origin.Z)) -- faces your raft
	local model = Instance.new("Model")
	model.Name = "MissingBoardFind"
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = collide
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	for i = -2, 2 do -- the pallet: five boards on two runners, just above the water, you can stand on it
		piece("Slat", Vector3.new(1.3, 0.35, 8), face * CFrame.new(i * 1.65, 0.55, 0), Color3.fromRGB(176, 140, 96), Enum.Material.WoodPlanks, true)
	end
	for _, z in { -3, 3 } do
		piece("Runner", Vector3.new(8.4, 0.6, 1), face * CFrame.new(0, 0.1, z), Color3.fromRGB(120, 88, 56), Enum.Material.Wood, true)
	end
	for _, sx in { -2.6, 2.6 } do
		piece("MissingPost", Vector3.new(0.4, 5.4, 0.4), face * CFrame.new(sx, 3.4, 1.5), Color3.fromRGB(70, 46, 28), Enum.Material.Wood, false)
	end
	local board = piece("MissingBoard", Vector3.new(6, 3.2, 0.25), face * CFrame.new(0, 4.6, 1.35) * CFrame.Angles(math.rad(8), 0, 0), Color3.fromRGB(110, 72, 42), Enum.Material.WoodPlanks, false)
	board:SetAttribute("RaftName", raft.Name)
	board:SetAttribute("Find", true)
	game:GetService("CollectionService"):AddTag(board, "MissingBoard")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MissingPrompt" -- MissingBoard.client shows the posters big when you take it
	prompt.ActionText = "Take"
	prompt.ObjectText = "Missing people"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	local mark = Instance.new("BillboardGui") -- a big "!" you see from the raft
	mark.Name = "FindMark"
	mark.Size = UDim2.fromOffset(46, 46)
	mark.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
	mark.MaxDistance = 400
	mark.AlwaysOnTop = true
	mark:SetAttribute("KeepBox", true) -- UiStyle leaves the red circle as it is
	mark.Parent = board
	local bang = Instance.new("TextLabel")
	bang.Size = UDim2.fromScale(1, 1)
	bang.BackgroundColor3 = Color3.fromRGB(215, 30, 30)
	bang.Text = "!"
	bang.TextScaled = true
	bang.Font = Enum.Font.GothamBlack
	bang.TextColor3 = Color3.new(1, 1, 1)
	bang.Parent = mark
	Instance.new("UICorner", bang).CornerRadius = UDim.new(0.5, 0)
	local ring = Instance.new("UIStroke")
	ring.Thickness = 3
	ring.Color = Color3.new(1, 1, 1)
	ring.Parent = bang
	prompt.Triggered:Connect(function(player)
		local mine = RaftService.GetPlayRaft(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if mine ~= raft or not (root and root:IsA("BasePart")) or (root.Position - board.Position).Magnitude > 22 then
			return
		end
		if boardFinds[raft] ~= model or raft:GetAttribute("BoardFound") == true then
			return -- already taken (two crewmates pressing at once): one board only
		end
		-- Into your backpack (brother A 2026-12-11): take it home and place it on a floor (build slot "Board").
		if InventoryService.Add(player, "MissingBoard", 1) < 1 then
			return -- backpack full: the bag shows "Bag full!"
		end
		raft:SetAttribute("BoardFound", true)
		boardFinds[raft] = nil
		model:Destroy()
		PlaceService.NextBoard()
	end)
	model.Parent = folder
	boardFinds[raft] = model
end

-- A run saved before the board became an item (2026-12-11) has "BoardFound" but no board on a floor: the raft's owner
-- gets the item back to place it.
local function boardBack(raft: Model)
	if raft:GetAttribute("BoardFound") ~= true or not raft.Parent then
		return
	end
	for _, p in raft:GetChildren() do
		if p:GetAttribute("Addon") == "MissingBoard" then
			return
		end
	end
	local id = tonumber(string.match(raft.Name, "^Raft_(%d+)$") or "")
	local owner = if id then Players:GetPlayerByUserId(id) else nil
	if owner and InventoryService.Get(owner, "MissingBoard") < 1 then
		InventoryService.Add(owner, "MissingBoard", 1)
	end
end

-- A board slot is free: give one to the next base that has none yet.
function PlaceService.NextBoard()
	local rafts = workspace:FindFirstChild("Rafts")
	for _, r in if rafts then rafts:GetChildren() else {} do
		if r:IsA("Model") and not boardFinds[r] and r:GetAttribute("BoardFound") ~= true then
			makeBoardFind(r)
		end
	end
end

-- A break-in hit from somewhere else (the axe, ChopService); same checks as the prompt.
function PlaceService.Hit(player: Player, spot: BasePart, mult: number?)
	if spot.Parent == folder then
		hit(player, spot, mult)
	end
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
			task.delay(1, makeBoardFind, raft) -- after a resumed run has put back "BoardFound"
			task.delay(8, boardBack, raft) -- after the resumed floors and bag are back
			-- The raft may get its origin a moment after it appears: make the spots then (once).
			raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
				makeSpots(raft)
				task.delay(1, makeBoardFind, raft)
			end)
			raft:GetAttributeChangedSignal("BoardFound"):Connect(function()
				if raft:GetAttribute("BoardFound") == true and boardFinds[raft] then
					boardFinds[raft]:Destroy()
					boardFinds[raft] = nil
					PlaceService.NextBoard()
				end
			end)
			raft.AncestryChanged:Connect(function()
				if not raft.Parent then
					for _, spot in spotsByRaft[raft] or {} do
						spot:Destroy()
					end
					if boardFinds[raft] then
						boardFinds[raft]:Destroy()
						boardFinds[raft] = nil
						task.defer(PlaceService.NextBoard)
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
