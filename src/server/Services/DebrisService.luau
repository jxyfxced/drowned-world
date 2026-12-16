--!strict
-- Floating debris and the hook that pulls it in. Server decides everything.
--
-- Debris appears up-current of every raft, drifts past it and is removed down-current.
-- Each piece is an anchored Part in workspace.FloatingDebris named "Debris", with attributes
-- Item (e.g. "Plank"), Amount, and HookedBy (UserId, only while being pulled).
--
-- Client request: ReplicatedStorage.Remotes.DebrisRequest:FireServer("Hook", debrisPart)
-- Server checks: real debris, not already hooked, player alive, within HOOK_RANGE, not already
-- pulling something, cooldown. Replies DebrisRequest:FireClient(player, "Hook", ok, reason).
-- The hooked piece is dragged along the water to the raft's edge (or to you, in the water), then pops up into the air
-- (NET_LIFT_SECONDS) and lands in your hands (brother A 2026-12-10: "nothing you catch with net comes all the way under
-- raft and auto into inventory, it should drag in water until it gets to edge of raft base and it then lifts up into
-- air quickly which makes you auto grab"). Items in Config.HAND_CATCH go to the default catch handler (CarryService:
-- in your hands); the rest still go to InventoryService.Add. Then DebrisRequest:FireClient(player, "Caught", item, n).
--
-- Server API: DebrisService.Spawn(raft, item?, offset?): BasePart  -- for tests / events
--   SpawnShiny(raft): BasePart?  -- a shiny bundle now (Config.RAFT_LIFE; attribute Shiny); nil if that raft has one
--   SetCatchHandler(item, fn(player, amount, part) -> number): a caught piece of that item calls fn instead of
--     InventoryService.Add (e.g. PetService's "Seagull", BottleService's "Bottle"; part is still in the workspace). Items with Weight 0 in DEBRIS_TYPES only appear via Spawn.
--   FindNearest(position, range): BasePart?  -- nearest free piece (not hooked, no catch handler)
--   Take(part): (string?, number)  -- removes a free piece and returns its item and amount (e.g. a pet fetching it)
--   MeshFor(item): MeshPart?  -- a fresh copy of the item's Studio AI look (Config.DEBRIS_MESHES), nil if it has none
--     or it did not load. CarryService and SeaLootService use it, so a caught/carried/dropped thing keeps its look.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local HeldPbr = require(script.Parent.Parent:WaitForChild("HeldPbr"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow")) -- the Harpoon Gun pulls debris in (GunService)
local RareFindService = require(script.Parent:WaitForChild("RareFindService"))

type DebrisInfo = {
	raft: Model,
	item: string,
	amount: number,
	bobPhase: number,
	heading: number,
	turn: number,
	hookedBy: Player?,
	hookStart: number,
	beam: Beam?,
	handAttachment: Attachment?,
	liftStart: number?, -- os.clock() when it started popping up out of the water
	liftFrom: CFrame?,
	netPull: boolean?, -- pulled by the throw net: comes in with the haul's yank (NET_YANK_*), not at the hook's steady speed
	shinyUntil: number?, -- shiny loot (Config.RAFT_LIFE): holds still and goes at this os.clock()
}

local DebrisService = {}
-- (player, centre: Vector3) each checked net throw, when it lands (FinService tangles Fin with it).
local netLanded = Instance.new("BindableEvent")
DebrisService.NetLanded = netLanded.Event

local folder: Folder
local requestEvent: RemoteEvent
local debris: { [BasePart]: DebrisInfo } = {}
local pulling: { [Player]: BasePart } = {}
local lastHook: { [Player]: number } = {}
local rng = Random.new()
local catchHandlers: { [string]: (Player, number, BasePart) -> number } = {}
local defaultCatch: ((Player, string, number, BasePart) -> number)? = nil
local meshTemplates: { [string]: MeshPart } = {} -- item -> loaded AI mesh (Config.DEBRIS_MESHES), cloned per piece
local meshesReady = false -- true once every DEBRIS_MESHES look has loaded (or failed)

local COLORS: { [string]: Color3 } = {
	Plank = Color3.fromRGB(150, 105, 60),
	Plastic = Color3.fromRGB(70, 160, 210),
	Scrap = Color3.fromRGB(130, 130, 135),
	Rope = Color3.fromRGB(205, 170, 95),
	Seagull = Color3.fromRGB(120, 95, 70), -- a broken crate; PetService puts the gull on top
	Bottle = Color3.fromRGB(110, 190, 140), -- green glass; BottleService
	Junk = Color3.fromRGB(214, 84, 54), -- a rusty red barrel on its side (shredder food)
	GasSmall = Color3.fromRGB(230, 50, 40), -- red jerry cans: bigger = more fire (FIRE_ITEMS)
	GasMedium = Color3.fromRGB(230, 50, 40),
	GasBig = Color3.fromRGB(240, 190, 30), -- the big one is yellow: rare, spot it
	WaterBottle = Color3.fromRGB(150, 215, 255), -- clear blue plastic
	MegaCup = Color3.fromRGB(255, 140, 190), -- a bright pink steel cup: rare, spot it
	Coconut = Color3.fromRGB(120, 78, 45), -- brown and hairy
	FoodCan = Color3.fromRGB(225, 60, 50), -- a red can floating on its side
}
local SIZES: { [string]: Vector3 } = {
	Plank = Vector3.new(3.4, 0.7, 2.5), -- the plank bundle mesh's shape (PlankLook)
	Junk = Vector3.new(2.6, 2, 2), -- cylinder: X is its length
	Plastic = Vector3.new(1.6, 1.6, 1.6),
	Scrap = Vector3.new(2, 0.8, 2),
	Rope = Vector3.new(1.8, 0.7, 1.8),
	Seagull = Vector3.new(2.4, 1, 2.4),
	Bottle = Vector3.new(0.8, 0.8, 2),
	GasSmall = Vector3.new(1.2, 1.5, 0.7),
	GasMedium = Vector3.new(1.7, 2.1, 0.9),
	GasBig = Vector3.new(2.3, 2.8, 1.2),
	WaterBottle = Vector3.new(0.7, 0.7, 1.8),
	MegaCup = Vector3.new(1.3, 2, 1.3),
	Coconut = Vector3.new(1.5, 1.5, 1.5),
	FoodCan = Vector3.new(1.6, 1.1, 1.1), -- cylinder: X is its length
}

-- Studs from the core to the raft's outer edge (the raft grows, so debris rings follow it).
local function raftEdge(raft: Model): number
	local cells = 0
	for _, child in raft:GetChildren() do
		local gx, gz = child:GetAttribute("GridX"), child:GetAttribute("GridZ")
		if typeof(gx) == "number" and typeof(gz) == "number" then
			cells = math.max(cells, math.abs(gx), math.abs(gz))
		end
	end
	return (cells + 0.5) * Config.RAFT_CELL_SIZE
end

-- Is there raft deck under this point? (the hooked piece stops at the edge instead of sliding under the raft)
local raftParams = RaycastParams.new()
raftParams.FilterType = Enum.RaycastFilterType.Include
local function overRaft(at: Vector3): boolean
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return false
	end
	raftParams.FilterDescendantsInstances = { rafts }
	return workspace:Raycast(at + Vector3.new(0, 8, 0), Vector3.new(0, -14, 0), raftParams) ~= nil
end

local function raftCore(raft: Model): Vector3
	return Vector3.new(
		raft:GetAttribute("OriginX") :: number,
		(raft:GetAttribute("OriginY") :: number) + Config.DEBRIS_FLOAT_OFFSET,
		raft:GetAttribute("OriginZ") :: number
	)
end

local function pickItem(): string
	local total = 0
	for _, info in Config.DEBRIS_TYPES do
		total += math.max(info.Weight, 0)
	end
	local roll = rng:NextNumber() * total
	for name, info in Config.DEBRIS_TYPES do
		if info.Weight <= 0 then
			continue -- only spawned on purpose (DebrisService.Spawn with the item name)
		end
		roll -= info.Weight
		if roll <= 0 then
			return name
		end
	end
	return "Plank"
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function release(part: BasePart)
	local info = debris[part]
	if not info then
		return
	end
	if info.hookedBy and pulling[info.hookedBy] == part then
		pulling[info.hookedBy] = nil
	end
	info.hookedBy = nil
	info.liftStart = nil
	info.liftFrom = nil
	info.netPull = nil
	if info.beam then
		info.beam:Destroy()
		info.beam = nil
	end
	if info.handAttachment then
		info.handAttachment:Destroy()
		info.handAttachment = nil
	end
	part:SetAttribute("HookedBy", nil)
end

local function removeDebris(part: BasePart)
	release(part)
	debris[part] = nil
	part:Destroy()
end

function DebrisService.Spawn(raft: Model, item: string?, offset: Vector3?): BasePart
	local name = if item and Config.DEBRIS_TYPES[item] then item else pickItem()
	local typeInfo = Config.DEBRIS_TYPES[name]
	-- A random side of the raft, a little way out (no single current: brother A, the sea must not flow one way).
	local angle = rng:NextNumber(0, math.pi * 2)
	local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local radius = raftEdge(raft) + rng:NextNumber(Config.DEBRIS_RING[1], Config.DEBRIS_RING[2])
	local position = raftCore(raft) + (offset or out * radius)

	local template = meshTemplates[name]
	local part: BasePart = if template then template:Clone() else Instance.new("Part")
	part.Name = "Debris"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true -- clients aim at it with the mouse
	local look = Config.DEBRIS_MESHES[name]
	part.Size = ((template and look and look.Size) or SIZES[name] or Vector3.new(2, 1, 2)) * Config.ITEM_SCALE -- a bit bigger (brother A 2026-12-10)
	if not template then
		part.Color = COLORS[name] or Color3.fromRGB(200, 200, 200)
	end
	part.Material = if template then Enum.Material.Plastic
		elseif name == "Plank"
		then Enum.Material.Wood
		elseif name == "Scrap" then Enum.Material.CorrodedMetal
		elseif name == "Rope" then Enum.Material.Fabric
		elseif name == "Seagull" then Enum.Material.WoodPlanks
		elseif name == "Bottle" then Enum.Material.Glass
		elseif name == "Junk" then Enum.Material.Metal
		elseif name == "Coconut" then Enum.Material.Fabric
		elseif name == "FoodCan" then Enum.Material.Metal
		else Enum.Material.Plastic
	if name == "Plank" and not template then
		require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlankLook")).Apply(part)
	end
	if name == "Junk" and not template and part:IsA("Part") then
		part.Shape = Enum.PartType.Cylinder -- ribbed rusted barrel floating on its side
		part.Material = Enum.Material.CorrodedMetal
		part.Color = Color3.fromRGB(168, 72, 48)
		for _, ox in { -part.Size.X * 0.28, part.Size.X * 0.28 } do
			local hoop = Instance.new("Part")
			hoop.Name = "Hoop"
			hoop.Shape = Enum.PartType.Cylinder
			hoop.Size = Vector3.new(0.22, part.Size.Y + 0.14, part.Size.Z + 0.14)
			hoop.Color = Color3.fromRGB(54, 58, 64)
			hoop.Material = Enum.Material.Metal
			hoop.Anchored, hoop.CanCollide, hoop.CanTouch, hoop.CanQuery, hoop.Massless = false, false, false, false, true
			hoop.CFrame = part.CFrame * CFrame.new(ox, 0, 0)
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = part, hoop, CFrame.new(ox, 0, 0)
			w.Parent = hoop
			hoop.Parent = part
		end
	elseif (name == "Scrap" or name == "Plastic" or name == "Seagull") and not template and part:IsA("Part") then
		-- Dress fallback floating crates/bundles with weathered timber battens/iron bands (no bare gray/orange cubes!)
		part.Material = if name == "Scrap" then Enum.Material.DiamondPlate else Enum.Material.WoodPlanks
		local bandCol = if name == "Scrap" then Color3.fromRGB(118, 66, 44) else Color3.fromRGB(88, 60, 38)
		for _, oy in { -part.Size.Y * 0.3, part.Size.Y * 0.3 } do
			local slat = Instance.new("Part")
			slat.Name = "Trim"
			slat.Size = Vector3.new(part.Size.X + 0.14, 0.22, part.Size.Z + 0.14)
			slat.Color = bandCol
			slat.Material = if name == "Scrap" then Enum.Material.CorrodedMetal else Enum.Material.Wood
			slat.Anchored, slat.CanCollide, slat.CanTouch, slat.CanQuery, slat.Massless = false, false, false, false, true
			slat.CFrame = part.CFrame * CFrame.new(0, oy, 0)
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = part, slat, CFrame.new(0, oy, 0)
			w.Parent = slat
			slat.Parent = part
		end
	end
	if name == "FoodCan" and not template and part:IsA("Part") then
		part.Shape = Enum.PartType.Cylinder -- a red can on its side (art-needed: a Studio AI can mesh)
	end
	if name == "Coconut" and not template and part:IsA("Part") then
		part.Shape = Enum.PartType.Ball
	end
	local _, rank = RareFindService.GetRarity(name)
	if Config.RARE_DEBRIS_SPARKLE and rank >= Config.RARE_CALLOUT_MIN_RANK then
		require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mist")).Add(part, Color3.fromRGB(255, 240, 170), true) -- rare: mist + sparkles
	end
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	part:SetAttribute("Item", name)
	part:SetAttribute("Amount", rng:NextInteger(typeInfo.Min, typeInfo.Max))
	part.Parent = folder

	debris[part] = {
		raft = raft,
		item = name,
		amount = part:GetAttribute("Amount") :: number,
		bobPhase = rng:NextNumber(0, math.pi * 2),
		heading = rng:NextNumber(0, math.pi * 2), -- its own slow drift direction, turning a little over time
		turn = rng:NextNumber(-1, 1) * Config.DEBRIS_WANDER,
		hookedBy = nil,
		hookStart = 0,
		beam = nil,
		handAttachment = nil,
	}
	return part
end

-- Shiny loot (Config.RAFT_LIFE): one bundle at a time per raft, just past net range, holding still.
local shinyNext: { [Model]: number } = {}
local function hasShiny(raft: Model): boolean
	for _, info in debris do
		if info.raft == raft and info.shinyUntil then
			return true
		end
	end
	return false
end
local function pickShiny(): (string, number)
	local list = Config.RAFT_LIFE.ShinyLoot
	local total = 0
	for _, e in list do
		total += e.Weight
	end
	local roll = rng:NextNumber(0, total)
	for _, e in list do
		roll -= e.Weight
		if roll <= 0 then
			return e.Item, e.Amount
		end
	end
	return list[1].Item, list[1].Amount
end
function DebrisService.SpawnShiny(raft: Model): BasePart?
	if hasShiny(raft) then
		return nil
	end
	local L = Config.RAFT_LIFE
	local item, amount = pickShiny()
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = raftEdge(raft) + rng:NextNumber(L.ShinyDistance[1], L.ShinyDistance[2])
	local part = DebrisService.Spawn(raft, item, Vector3.new(math.cos(angle), 0, math.sin(angle)) * dist)
	part:SetAttribute("Amount", amount)
	part:SetAttribute("Shiny", true)
	local info = debris[part]
	if info then
		info.amount = amount
		info.shinyUntil = os.clock() + L.ShinyLifeSeconds
	end
	return part
end
local function shinyTick()
	local now = os.clock()
	local L = Config.RAFT_LIFE
	for _, raft in workspace:WaitForChild("Rafts"):GetChildren() do
		if raft:IsA("Model") and raft:GetAttribute("OriginX") ~= nil and not hasShiny(raft) then
			local at = shinyNext[raft]
			if not at then
				shinyNext[raft] = now + L.ShinyFirstWait
			elseif now >= at then
				DebrisService.SpawnShiny(raft)
				shinyNext[raft] = now + L.ShinyLifeSeconds + rng:NextNumber(L.ShinyEvery[1], L.ShinyEvery[2])
			end
		end
	end
	for raft in shinyNext do
		if not raft.Parent then
			shinyNext[raft] = nil
		end
	end
end

local function countFor(raft: Model): number
	local n = 0
	for _, info in debris do
		if info.raft == raft then
			n += 1
		end
	end
	return n
end

local function spawnTick()
	for _, raft in workspace:WaitForChild("Rafts"):GetChildren() do
		if raft:IsA("Model") and raft:GetAttribute("OriginX") ~= nil and countFor(raft) < Config.DEBRIS_PER_RAFT then
			DebrisService.Spawn(raft)
		end
	end
end

local function catch(part: BasePart, player: Player)
	local info = debris[part]
	if not info then
		return
	end
	local handler = catchHandlers[info.item]
	local amt = info.amount
	local fb = tonumber(player:GetAttribute("FriendBonus")) or 1
	if fb > 1 and not handler and not Config.HAND_CATCH[info.item] and math.random() < (fb - 1) then
		amt += 1
	end
	local added = if handler then handler(player, amt, part)
		elseif defaultCatch and Config.HAND_CATCH[info.item] then defaultCatch(player, info.item, amt, part)
		else InventoryService.Add(player, info.item, amt)
	requestEvent:FireClient(player, "Caught", info.item, added)
	if added > 0 then
		RareFindService.Announce(player, info.item)
	end
	removeDebris(part)
end

-- The drift loop runs every frame for every piece: a raft's edge (a scan of all its pieces) is measured at most once a
-- second per raft, and the free-floating pieces move in one BulkMoveTo (FPS segment 4: was ~23 ms/s of server time).
local edgeCache: { [Model]: { at: number, edge: number } } = {}
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}
local function cachedEdge(raft: Model, now: number): number
	local c = edgeCache[raft]
	if not c or now - c.at > 1 then
		c = { at = now, edge = raftEdge(raft) }
		edgeCache[raft] = c
	end
	return c.edge
end

local function step(dt: number)
	local now = os.clock()
	table.clear(bulkParts)
	table.clear(bulkCFs)
	for raft in edgeCache do
		if not raft.Parent then
			edgeCache[raft] = nil
		end
	end
	for part, info in debris do
		if not part.Parent then
			removeDebris(part)
			continue
		end
		local hooker = info.hookedBy
		if hooker then
			local root = if hooker.Parent then rootOf(hooker) else nil
			if not root or now - info.hookStart > Config.HOOK_MAX_PULL_SECONDS then
				release(part) -- player died, left, or took too long: it floats free
			elseif now < info.hookStart then
				continue -- a thrown net is still in the air
			elseif info.liftStart then
				-- Popping up out of the water into your hands.
				local t = math.clamp((now - info.liftStart) / Config.NET_LIFT_SECONDS, 0, 1)
				local from = info.liftFrom or part.CFrame
				local hold = root.Position + root.CFrame.LookVector * Config.CARRY_HOLD_DISTANCE + Vector3.new(0, 1, 0)
				local ease = 1 - (1 - t) * (1 - t)
				local pos = from.Position:Lerp(hold, ease) + Vector3.new(0, math.sin(t * math.pi) * 3, 0)
				part.CFrame = (from - from.Position) * CFrame.Angles(0, t * 4, 0) + pos
				if t >= 1 then
					catch(part, hooker)
				end
				continue
			else
				local target = Vector3.new(root.Position.X, part.Position.Y, root.Position.Z)
				local toTarget = target - part.Position
				local speed = Config.HOOK_PULL_SPEED
				if info.netPull then
					-- the haul's yank: fast ease-in from NET_YANK_START to NET_YANK_MAX (Hook.client moves the net the same way)
					local a = math.clamp((now - info.hookStart) / Config.NET_YANK_RAMP, 0, 1)
					speed = Config.NET_YANK_START + (Config.NET_YANK_MAX - Config.NET_YANK_START) * (1 - (1 - a) ^ 3)
				end
				local move = math.min(speed * dt, toTarget.Magnitude)
				if toTarget.Magnitude <= Config.HOOK_CATCH_DISTANCE
					or (toTarget.Magnitude > 0.01 and overRaft(part.Position + toTarget.Unit * (move + 1.5))) then
					info.liftStart = now -- at the raft's edge (or at you): up it comes
					info.liftFrom = part.CFrame
				else
					part.CFrame = part.CFrame + toTarget.Unit * move
				end
				continue
			end
		end

		if not info.raft.Parent then
			removeDebris(part) -- its raft is gone (player left)
			continue
		end
		local core = raftCore(info.raft)
		local bob = math.sin(now * 1.5 + info.bobPhase) * 0.15
		if info.shinyUntil then
			-- shiny loot stays where it is (you swim to it) and goes when its time is up
			if now > info.shinyUntil then
				removeDebris(part)
			else
				table.insert(bulkParts, part)
				table.insert(bulkCFs, (part.CFrame - part.Position) * CFrame.Angles(0, dt * 0.6, 0) + Vector3.new(part.Position.X, core.Y + bob, part.Position.Z))
			end
			continue
		end
		info.heading += info.turn * dt
		local p = part.Position + Vector3.new(math.cos(info.heading), 0, math.sin(info.heading)) * Config.DEBRIS_DRIFT_SPEED * dt
		local flat = Vector3.new(p.X - core.X, 0, p.Z - core.Z)
		local edge = cachedEdge(info.raft, now)
		if flat.Magnitude < edge + 6 then
			info.heading = math.atan2(flat.Z, flat.X) -- bumped the raft: drift away from it
		end
		if flat.Magnitude > edge + Config.DEBRIS_DESPAWN_RING then
			removeDebris(part)
		else
			table.insert(bulkParts, part)
			table.insert(bulkCFs, (part.CFrame - part.Position) * CFrame.Angles(0, info.turn * dt * 0.5, 0) + Vector3.new(p.X, core.Y + bob, p.Z))
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function attachLine(part: BasePart, root: BasePart): (Beam, Attachment)
	local hand = Instance.new("Attachment")
	hand.Name = "HookLine"
	hand.Parent = root
	local onDebris = part:FindFirstChild("HookLine") :: Attachment?
	if not onDebris then
		onDebris = Instance.new("Attachment")
		onDebris.Name = "HookLine"
		onDebris.Parent = part
	end
	local beam = Instance.new("Beam")
	beam.Attachment0 = hand
	beam.Attachment1 = onDebris
	beam.Width0 = 0.15
	beam.Width1 = 0.15
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(225, 210, 170))
	beam.Parent = part
	return beam, hand
end

-- The throw net (brother A 2026-12-10: "you don't use hook, find something like a harpoon but not that"): Rosa's
-- cast net. ("Net", Vector3) = throw it at that spot on the water; every free piece within NET_RADIUS of it (up to
-- NET_MAX) is pulled in together. Replies ("Net", n) = how many it caught (0 = missed).
local lastNet: { [Player]: number } = {}
local function onNet(player: Player, target: any)
	local now = os.clock()
	if now - (lastNet[player] or 0) < Config.NET_COOLDOWN then
		return
	end
	lastNet[player] = now
	local root = rootOf(player)
	if not root or typeof(target) ~= "Vector3" then
		return
	end
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if flat.Magnitude > Config.NET_RANGE + 2 then
		flat = flat.Unit * Config.NET_RANGE
	end
	local centre = Vector3.new(root.Position.X + flat.X, 0, root.Position.Z + flat.Z)
	local list = {}
	for part, info in debris do
		if part.Parent and not info.hookedBy then
			local d = Vector3.new(part.Position.X - centre.X, 0, part.Position.Z - centre.Z).Magnitude
			if d <= Config.NET_RADIUS then
				table.insert(list, { part = part, d = d })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local n = 0
	for _, e in list do
		if n >= Config.NET_MAX then
			break
		end
		local info = debris[e.part]
		info.hookedBy = player
		info.hookStart = now + Config.NET_FLY_SECONDS + Config.NET_HAUL_DELAY -- it waits for the net to land, then the yank
		info.netPull = true
		e.part:SetAttribute("HookedBy", player.UserId)
		n += 1
	end
	requestEvent:FireClient(player, "Net", n)
	task.delay(Config.NET_FLY_SECONDS, netLanded.Fire, netLanded, player, centre)
end

-- The throw net as you hold it: always uses the real 3D Blender PBR Net mesh (Config.HELD_PBR.Net, scaled 1.35x
-- so it reads full-sized in hand), only caching once the real mesh loads so a temporary fallback never sticks.
local netLook: BasePart? = nil
local function heldNet(): BasePart
	if netLook then
		return netLook
	end
	local pbr = HeldPbr.Mesh("Net")
	if pbr then
		local n = pbr:Clone()
		n.Name = "NetBundle"
		n.Size = pbr.Size * 1.35
		netLook = n
		return n
	end
	local p = Instance.new("Part")
	p.Name = "NetBundle"
	p.Size = Vector3.new(0.45, 2.4, 1.55)
	p.Color = Color3.fromRGB(225, 205, 160)
	p.Material = Enum.Material.Fabric
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local t = Instance.new("Texture")
		t.Texture = "rbxassetid://13537433913"
		t.Face = face
		t.StudsPerTileU, t.StudsPerTileV = 1.3, 1.3
		t.Color3 = Color3.fromRGB(90, 70, 40)
		t.Parent = p
	end
	local float = Instance.new("Part")
	float.Name = "Float"
	float.Shape = Enum.PartType.Cylinder
	float.Size = Vector3.new(0.55, 0.5, 0.5)
	float.Color = Color3.fromRGB(235, 95, 60)
	float.Material = Enum.Material.SmoothPlastic
	float.CFrame = p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)
	local w = Instance.new("Weld") -- fixed offset: a WeldConstraint left the float behind when the net moved to a hand
	w.Part0, w.Part1 = p, float
	w.C0 = CFrame.new(0, -p.Size.Y / 2, 0)
	w.Parent = float
	float.Parent = p
	return p
end

local function onRequest(player: Player, action: any, target: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action == "Net" then
		onNet(player, target)
		return
	end
	if action == "Hold" then
		if typeof(target) == "boolean" then
			local GearService = require(script.Parent:WaitForChild("GearService")) :: any
			GearService.ShowInHand(player, if target then { Name = "Net", Look = heldNet() } else nil, "Net")
		end
		return
	end
	if action ~= "Hook" then
		return -- not a real action: ignore without a reply
	end
	local function reply(ok: boolean, reason: string?)
		requestEvent:FireClient(player, "Hook", ok, reason)
	end

	local gun = ShotNow.Gun(player) -- a harpoon shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	if not gun and now - (lastHook[player] or 0) < Config.HOOK_COOLDOWN then
		reply(false, "too fast")
		return
	end
	if not gun then
		lastHook[player] = now
	end

	if typeof(target) ~= "Instance" or not target:IsA("BasePart") or not debris[target] then
		reply(false, "not debris")
		return
	end
	local part = target :: BasePart
	local info = debris[part]
	if info.hookedBy then
		reply(false, "already hooked")
		return
	end
	if pulling[player] then
		reply(false, "busy")
		return
	end
	local root = rootOf(player)
	if not root then
		reply(false, "dead")
		return
	end
	if not gun and (part.Position - root.Position).Magnitude > Config.HOOK_RANGE then
		reply(false, "too far")
		return
	end

	info.hookedBy = player
	info.hookStart = now
	pulling[player] = part
	part:SetAttribute("HookedBy", player.UserId)
	info.beam, info.handAttachment = attachLine(part, root)
	reply(true)
end

-- What happens to a caught Config.HAND_CATCH item that has no handler of its own (CarryService: into your hands).
function DebrisService.SetDefaultCatch(handler: (Player, string, number, BasePart) -> number)
	defaultCatch = handler
end

function DebrisService.SetCatchHandler(item: string, handler: (Player, number, BasePart) -> number)
	catchHandlers[item] = handler
end

-- only (optional): skip debris whose item it says no to (helpers only pull in building materials).
function DebrisService.FindNearest(position: Vector3, range: number, only: ((string) -> boolean)?): BasePart?
	local best: BasePart? = nil
	local bestDist = range
	for part, info in debris do
		if part.Parent and not info.hookedBy and not catchHandlers[info.item] and (not only or only(info.item)) then
			local d = (part.Position - position).Magnitude
			if d <= bestDist then
				best, bestDist = part, d
			end
		end
	end
	return best
end

function DebrisService.Take(part: BasePart): (string?, number)
	local info = debris[part]
	if not info or info.hookedBy or catchHandlers[info.item] or not part.Parent then
		return nil, 0
	end
	local item, amount = info.item, info.amount
	removeDebris(part)
	return item, amount
end

function DebrisService.Init()
	folder = Instance.new("Folder")
	folder.Name = "FloatingDebris"
	folder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "DebrisRequest"
	requestEvent.Parent = remotes
	-- Harpoon Gun (GunService, Config.GUNS Pull): a shot that hits floating debris drags it in like the net.
	ShotNow.Register("Debris", function(inst: Instance): Instance?
		return if inst:IsA("BasePart") and debris[inst] then inst else nil
	end, function(player: Player, target: Instance, _at: Vector3)
		local gun = ShotNow.Gun(player)
		if gun and gun.Pull then
			onRequest(player, "Hook", target)
		end
	end)
end

-- AI art pass 5: load each Config.DEBRIS_MESHES look once. A piece spawned before (or if) its mesh loads
-- keeps the plain-part look. The mesh is stretched to the part size, so hook aim and the gull's perch don't change.
-- All looks load side by side (one after another took long enough that the first pieces were plain grey blocks).
local function loadOne(item: string, look: any)
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(
			Content.fromUri(look.Mesh),
			{ CollisionFidelity = Enum.CollisionFidelity.Box }
		)
	end)
	if ok and result then
		local mesh = result :: MeshPart
		if look.Texture and look.Texture ~= "" then
			mesh.TextureID = look.Texture
		end
		meshTemplates[item] = mesh
	else
		warn("[DebrisService] mesh for " .. item .. " did not load, using the plain part:", result)
		LookRetry.Later("Debris" .. item, function() -- try again later (a new asset can still be processing)
			loadOne(item, look)
		end)
	end
end

local function loadMeshes()
	local left = 0
	for item, look in Config.DEBRIS_MESHES do
		left += 1
		task.spawn(function()
			loadOne(item, look)
			left -= 1
			if left == 0 then
				meshesReady = true
			end
		end)
	end
	if left == 0 then
		meshesReady = true
	end
end

-- A fresh copy of the item's mesh look, or nil (no mesh for it, or it did not load).
function DebrisService.MeshFor(item: string): MeshPart?
	local template = meshTemplates[item]
	return if template then template:Clone() else nil
end

function DebrisService.Start()
	loadMeshes() -- starts the loads, does not wait
	requestEvent.OnServerEvent:Connect(onRequest)
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		local part = pulling[player]
		if part then
			release(part)
		end
		lastHook[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			shinyTick()
		end
	end)
	-- The first pieces wait for their looks (at most a few seconds), so nothing floats by as a plain block.
	local waited = 0
	while not meshesReady and waited < 15 do
		waited += task.wait(0.25)
	end
	while true do
		task.wait(Config.DEBRIS_SPAWN_INTERVAL)
		spawnTick()
	end
end

return DebrisService
