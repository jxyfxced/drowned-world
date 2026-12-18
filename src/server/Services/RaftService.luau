--!strict
-- Grid raft: place, remove, damage, repair. Server checks every request.
--
-- Each player owns one raft while in the server. A crew plays on its leader's raft
-- (CrewService.GetCrewRaft): every crewmate builds, repairs and respawns there. When the leader
-- leaves the server, the raft passes to the crew's new leader (their own idle raft is removed).
-- A raft is a Model in workspace.Rafts named "Raft_<UserId>", with attributes OwnerUserId,
-- OriginX, OriginY, OriginZ. Every piece is an anchored Part named "<x>,<z>" with attributes
-- GridX, GridZ, PieceType, Health, MaxHealth. Cell (0, 0) is the core: never removed or destroyed.
-- Pieces that lose their link to the core sink (are destroyed).
--
-- Client requests: ReplicatedStorage.Remotes.RaftRequest:FireServer(action, x, z, pieceType?)
--   action = "Place" | "Remove" | "Repair" | "Addon" | "Torch"; 5th arg level (1..Config.RAFT_LEVELS.Max, nil = 1:
--   upper floors, see "Raft levels" below). The server answers with
--   RaftRequest:FireClient(player, action, ok, reason).
--   Placing takes Config.RAFT_PIECES[pieceType].Cost from the builder's inventory; removing gives it back
--   to whoever removes it. A piece with BenchTier gets a bench model on top (CraftingService uses it).
--
-- Server API for other services:
--   RaftService.GetRaftOf(player): Model?
--   RaftService.GetPlayRaft(player): Model?   -- the raft the player plays on (crew raft, else own)
--   RaftService.Damage(raft, x, z, amount): boolean   -- true if the piece broke
--   RaftService.ChangeFlag(player, piece): (boolean, string?)   -- B-AI: next crew flag design (Config.RAFT_FLAG)
--   RaftService.BuyFlag(player, piece): (boolean, string?)      -- B-AI: buy the next Pearl flag and fly it
--   RaftService.GetLayout(player): { {x, z, pieceType, health} }   -- for SaveService
--   RaftService.LoadLayout(player, layout)   -- rebuilds the raft from a saved layout
--   RaftService.ResetToStarter(player): boolean   -- the player's own raft back to the fresh starter raft (new run)
--   RaftService.HandOver(from, heir): boolean   -- from's raft becomes heir's (CrewService: a leader leaves the crew)
-- One raft per crew (2026-12-12): a player who joins a crew has their own raft folded in (built pieces back to the
-- bag, the raft removed: foldIntoCrew); a leader left without a raft gets a fresh starter raft.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local RaftSpots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaftSpots"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local DecorLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DecorLook"))
local TrophyLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrophyLook"))
local StationModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationModels"))
local CrewService = require(script.Parent:WaitForChild("CrewService")) -- requires RaftService lazily: no cycle
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))

export type PieceData = { x: number, z: number, pieceType: string, health: number, addon: string?, flag: number?, dir: number? }

local RaftService = {}

local raftsFolder: Folder
local requestEvent: RemoteEvent
local raftByUserId: { [number]: Model } = {}
local usedSlots: { [number]: boolean } = {}
local slotByUserId: { [number]: number } = {}
local lastAction: { [Player]: number } = {}

local COLORS: { [string]: Color3 } = {
	-- Warm wood against cool water (docs/art-style.md).
	-- 2026-12-10 (brother A "fix saturation compared to the popular games"): a cooler tint takes the orange glow off
	-- the golden boards, so they read as plain brown wood like the niche hits.
	Core = Color3.fromRGB(112, 106, 116), -- tints of the RaftPlanks wood texture (Config.LOOK_WOOD_VARIANT): mid tints,
	Foundation = Color3.fromRGB(128, 122, 132), -- because the colour grade makes the golden boards glow at white
	Reinforced = Color3.fromRGB(122, 150, 170), -- painted steel blue, not grey
	Workbench = Color3.fromRGB(128, 122, 132),
	Workshop = Color3.fromRGB(128, 122, 132),
}

-- Placeholder bench models (TODO(brother): art, see docs/art-needed.md).
local BENCH_LOOK: { [number]: { color: Color3, material: Enum.Material, label: string } } = {
	[1] = { color = Color3.fromRGB(95, 65, 40), material = Enum.Material.Wood, label = "Supply Bench" },
	[2] = { color = Color3.fromRGB(60, 130, 150), material = Enum.Material.DiamondPlate, label = "Bench II" }, -- teal steel, not grey
}

local function addBenchModel(piece: BasePart, tier: number)
	local look = BENCH_LOOK[tier] or BENCH_LOOK[1]
	local bench = Instance.new("Part")
	bench.Name = "Bench"
	bench.Anchored = true
	-- Quality pass: a table top on two legs (reads as a workbench); same footprint and height as the old block.
	local width, depth, height = Config.RAFT_CELL_SIZE * 0.6, Config.RAFT_CELL_SIZE * 0.35, 2.6
	local topY = piece.Position.Y + piece.Size.Y / 2 + height
	bench.Size = Vector3.new(width, 0.5, depth)
	bench.Position = Vector3.new(piece.Position.X, topY - 0.25, piece.Position.Z)
	for _, side in { -1, 1 } do
		local leg = Instance.new("Part")
		leg.Name = "BenchLeg"
		leg.Anchored = true
		leg.CanQuery = false
		leg.Size = Vector3.new(0.5, height - 0.5, depth * 0.8)
		leg.Position = Vector3.new(piece.Position.X + side * (width / 2 - 0.4), topY - 0.5 - leg.Size.Y / 2, piece.Position.Z)
		leg.Color = Color3.fromRGB(95, 65, 40)
		leg.Material = Enum.Material.Wood
		leg.TopSurface = Enum.SurfaceType.Smooth
		leg.BottomSurface = Enum.SurfaceType.Smooth
		leg.Parent = piece
	end
	bench.Color = look.color
	bench.Material = look.material
	bench.TopSurface = Enum.SurfaceType.Smooth
	bench.BottomSurface = Enum.SurfaceType.Smooth
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(110, 26)
	tag.StudsOffset = Vector3.new(0, 1.6, 0)
	tag.MaxDistance = 40
	tag.AlwaysOnTop = false
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.fromRGB(255, 235, 180)
	text.TextStrokeTransparency = 0.4
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Text = `{look.label} · C`
	tag.Size = UDim2.fromOffset(150, 30)
	text.Parent = tag
	tag.Parent = bench
	bench.Parent = piece
end

-- Checks the player has every item of a piece's cost. Returns a reason like "need 2 Plank" if not.
local function canPay(player: Player, cost: { [string]: number }?): (boolean, string?)
	for item, n in cost or {} do
		if InventoryService.Get(player, item) < n then
			return false, `need {n} {item}`
		end
	end
	return true, nil
end

local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
-- Starter floors that never move, break or come off (the Core with the bench, the campfire, the cooking pot).
local FIXED: { [string]: boolean } = { Core = true, Hearth = true, Kitchen = true }

local function cellKey(x: number, z: number): string
	return `{x},{z}`
end

local function isGridInt(v: any): boolean
	return typeof(v) == "number" and v == v and v % 1 == 0 and math.abs(v) <= Config.RAFT_MAX_RADIUS
end

local function getOrigin(raft: Model): Vector3
	return Vector3.new(
		raft:GetAttribute("OriginX") :: number,
		raft:GetAttribute("OriginY") :: number,
		raft:GetAttribute("OriginZ") :: number
	)
end

local function cellWorldPosition(raft: Model, x: number, z: number): Vector3
	return getOrigin(raft) + Vector3.new(x * Config.RAFT_CELL_SIZE, 0, z * Config.RAFT_CELL_SIZE)
end

local function getPiece(raft: Model, x: number, z: number): BasePart?
	local piece = raft:FindFirstChild(cellKey(x, z))
	if piece and piece:IsA("BasePart") then
		return piece
	end
	return nil
end

-- Raft levels (a/raft-levels, Config.RAFT_LEVELS). Upper floors live in the raft's "Levels" folder, named "x,z,L",
-- with attributes UpX, UpZ, Level, Health, MaxHealth (and Addon / StairDir like a floor). They have no GridX or
-- PieceType on purpose: every system that walks the water floors (mimics, light, machines, saves) keeps seeing only
-- level 1. Stairs = Addon "Stairs" on a floor of level L (L < Max), rising toward NEIGHBOURS[StairDir].
local LEVELS = Config.RAFT_LEVELS
-- Add-ons that stand taller than a level: nothing may be built right above them.
local TALL_ADDON: { [string]: boolean } = { Stairs = true, Lookout = true, UpperDeck = true, Flagpole = true }

local function upperKey(x: number, z: number, level: number): string
	return `{x},{z},{level}`
end

local function levelsFolder(raft: Model): Folder
	local f = raft:FindFirstChild("Levels")
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "Levels"
	nf.Parent = raft
	return nf
end

-- The floor at (x, z) on a level (1 = the water floor), or nil.
local function pieceAt(raft: Model, x: number, z: number, level: number): BasePart?
	if level <= 1 then
		return getPiece(raft, x, z)
	end
	local f = raft:FindFirstChild("Levels")
	local p = f and f:FindFirstChild(upperKey(x, z, level))
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

-- (x, z, level) of any floor piece.
local function cellOf(piece: BasePart): (number, number, number)
	local level = piece:GetAttribute("Level")
	if typeof(level) == "number" then
		return piece:GetAttribute("UpX") :: number, piece:GetAttribute("UpZ") :: number, level
	end
	return piece:GetAttribute("GridX") :: number, piece:GetAttribute("GridZ") :: number, 1
end

-- A floor right below (x, z, level) that can carry a floor (not stairs or a tower poking up).
local function heldFromBelow(raft: Model, x: number, z: number, level: number): boolean
	local below = pieceAt(raft, x, z, level - 1)
	return below ~= nil and not TALL_ADDON[below:GetAttribute("Addon") :: any]
end

-- An upper floor may stand at (x, z, level): right over a floor, or next to a floor of that level that is (one tile
-- overhang). Never over stairs or a tower, never floating.
local function canHoldUpper(raft: Model, x: number, z: number, level: number): boolean
	if level < 2 or level > LEVELS.Max then
		return false
	end
	local below = pieceAt(raft, x, z, level - 1)
	if below and TALL_ADDON[below:GetAttribute("Addon") :: any] then
		return false
	end
	if heldFromBelow(raft, x, z, level) then
		return true
	end
	for _, d in NEIGHBOURS do
		if pieceAt(raft, x + d[1], z + d[2], level) and heldFromBelow(raft, x + d[1], z + d[2], level) then
			return true
		end
	end
	return false
end

-- True if stairs one level down, beside (x, z) on side d, come up onto this cell (leave that side open).
local function stairsInto(raft: Model, x: number, z: number, level: number, d: { number }): boolean
	local n = pieceAt(raft, x + d[1], z + d[2], level - 1)
	if not n or n:GetAttribute("Addon") ~= "Stairs" then
		return false
	end
	local dir = NEIGHBOURS[(n:GetAttribute("StairDir") :: number?) or 1]
	return dir ~= nil and dir[1] == -d[1] and dir[2] == -d[2]
end

local function makePiece(raft: Model, x: number, z: number, pieceType: string, health: number?): BasePart
	local info = Config.RAFT_PIECES[pieceType]
	local part = Instance.new("Part")
	part.Name = cellKey(x, z)
	part.Anchored = true
	part.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_PIECE_THICKNESS, Config.RAFT_CELL_SIZE)
	part.Position = cellWorldPosition(raft, x, z)
	part.Material = Enum.Material.WoodPlanks
	part.MaterialVariant = if pieceType == "Reinforced" then "" else Config.LOOK_WOOD_VARIANT.Name
	part.Color = COLORS[pieceType] or COLORS.Foundation
	-- Without the texture in MaterialService (Rojo's live sync doesn't make it; it comes with a full rojo build /
	-- a brother adding it) the tints above would look grey on plain WoodPlanks: use a warm plank colour instead.
	if pieceType ~= "Reinforced" and not game:GetService("MaterialService"):FindFirstChild(Config.LOOK_WOOD_VARIANT.Name) then
		part.Color = if pieceType == "Core" then Color3.fromRGB(176, 120, 72) else Color3.fromRGB(204, 146, 92)
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("GridX", x)
	part:SetAttribute("GridZ", z)
	part:SetAttribute("PieceType", pieceType)
	part:SetAttribute("MaxHealth", info.MaxHealth)
	part:SetAttribute("Health", math.clamp(health or info.MaxHealth, 1, info.MaxHealth))
	-- An unseen skirt under the floor (playtest 2026-12-13: swimming at the surface you slid in UNDER the raft and got
	-- stuck there without air). Only bodies bump it (no rays, no touches); divers still pass deeper down.
	local keel = Instance.new("Part")
	keel.Name = "Keel"
	keel.Anchored = true
	keel.Transparency = 1
	keel.CanQuery = false
	keel.CanTouch = false
	keel.CastShadow = false
	keel.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_KEEL_DEPTH, Config.RAFT_CELL_SIZE)
	keel.CFrame = part.CFrame * CFrame.new(0, -(Config.RAFT_PIECE_THICKNESS + Config.RAFT_KEEL_DEPTH) / 2, 0)
	keel.Parent = part
	if info.BenchTier and pieceType ~= "Core" then -- the core's Workbench is SupplyBenchService's
		addBenchModel(part, info.BenchTier)
	end
	part.Parent = raft
	if pieceType == "Core" then
		raft.PrimaryPart = part
	end
	return part
end

local function hasNeighbour(raft: Model, x: number, z: number): boolean
	for _, d in NEIGHBOURS do
		if getPiece(raft, x + d[1], z + d[2]) then
			return true
		end
	end
	return false
end

-- Destroys every piece no longer linked to the core through side-by-side pieces.
-- With `player` (they removed a floor), the add-ons and torches on the sunk pieces go back to their bag (the pieces
-- themselves give nothing, as before).
local function sinkLoosePieces(raft: Model, player: Player?)
	local linked: { [string]: boolean } = { [cellKey(0, 0)] = true }
	local queue = { { 0, 0 } }
	while #queue > 0 do
		local cell = table.remove(queue) :: { number }
		for _, d in NEIGHBOURS do
			local nx, nz = cell[1] + d[1], cell[2] + d[2]
			local key = cellKey(nx, nz)
			if not linked[key] and getPiece(raft, nx, nz) then
				linked[key] = true
				table.insert(queue, { nx, nz })
			end
		end
	end
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil and not linked[child.Name] then
			if player then
				for _, name in { "Addon", "Torch" } do
					local kind = child:GetAttribute(name)
					if typeof(kind) == "string" then
						InventoryService.Add(player, kind, 1)
					end
				end
			end
			child:Destroy()
		end
	end
end

-- A random free raft spot (RaftSpots.luau): "not completely random but random raft spot down locations".
local spotRng = Random.new()
local function takeSlot(): number
	local free = {}
	for slot = 0, RaftSpots.Count() - 1 do
		if not usedSlots[slot] then
			table.insert(free, slot)
		end
	end
	local slot
	if #free > 0 then
		slot = free[spotRng:NextInteger(1, #free)]
	else
		slot = RaftSpots.Count()
		while usedSlots[slot] do
			slot += 1
		end
	end
	usedSlots[slot] = true
	return slot
end

local function spotOf(slot: number): Vector2
	local j = Config.RAFT_SPOT_JITTER
	return RaftSpots.Position(slot) + Vector2.new(spotRng:NextNumber(-j, j), spotRng:NextNumber(-j, j))
end

local function buildStarter(raft: Model)
	makePiece(raft, 0, 0, "Core")
	makePiece(raft, Config.RAFT_HEARTH_CELL[1], Config.RAFT_HEARTH_CELL[2], "Hearth")
	makePiece(raft, Config.RAFT_KITCHEN_CELL[1], Config.RAFT_KITCHEN_CELL[2], "Kitchen")
	for _, cell in Config.RAFT_START_PIECES do
		if not getPiece(raft, cell[1], cell[2]) then -- the Kitchen corner is one of the square's cells
			makePiece(raft, cell[1], cell[2], "Foundation")
		end
	end
end

-- Strict open-water validation: guarantees a raft never spawns on land, islands, landmarks (e.g. turtle windmill),
-- buildings, terrain above waterline, or boss spawn zones (full raft footprint + >= 60 stud safety clearance).
local function isOpenWaterSpot(town: Vector2, spot: Vector2): boolean
	local SAFE_CLEAR = 120 -- >= 120 stud safety clearance so neither the raft nor Captain Lou's boat overlaps any landmark slab
	local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local louOff = Config.TRADER_BOAT_OFFSET or Vector3.new(-18, 0, -62)
	local louSpot = Vector2.new(spot.X + louOff.X, spot.Y + louOff.Z)
	-- 1. Check distance from every town place, landmark, island, and boss lair in Places.MapList()
	for _, entry in Places.MapList() do
		local o = Places.Offset(entry.Bearing, entry.Distance)
		local px, pz = town.X + o.X, town.Y + o.Z
		local rad = Places.Radius(entry)
		local minClear = rad + SAFE_CLEAR
		if (Vector2.new(spot.X - px, spot.Y - pz)).Magnitude < minClear then
			return false
		end
		if (Vector2.new(louSpot.X - px, louSpot.Y - pz)).Magnitude < rad + 48 then
			return false
		end
	end
	-- 2. Check existing workspace parts (islands, buildings, windmills, boss zones) in a 130x130 stud box above waterline
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { raftsFolder }
	local boxCF = CFrame.new(spot.X, SEA_Y + 18, spot.Y)
	local hits = workspace:GetPartBoundsInBox(boxCF, Vector3.new(SAFE_CLEAR * 2, 36, SAFE_CLEAR * 2), overlap)
	for _, p in hits do
		if p.CanCollide and p.Transparency < 0.95 and not p:GetAttribute("Swimmable") then
			return false
		end
	end
	-- 3. Check Roblox Terrain voxels above waterline so the raft never overlaps solid land terrain
	local region = Region3.new(
		Vector3.new(spot.X - 36, SEA_Y + 2, spot.Y - 36),
		Vector3.new(spot.X + 36, SEA_Y + 18, spot.Y + 36)
	):ExpandToGrid(4)
	local ok, mats = pcall(function()
		return workspace.Terrain:ReadVoxels(region, 4)
	end)
	if ok and mats then
		local sz = mats.Size
		for x = 1, sz.X, 2 do
			for y = 1, sz.Y, 2 do
				for z = 1, sz.Z, 2 do
					local m = mats[x][y][z]
					if m ~= Enum.Material.Air and m ~= Enum.Material.Water then
						return false
					end
				end
			end
		end
	end
	return true
end

local function pickOpenWaterSpot(town: Vector2): Vector2
	local starts = Places.StartSpots()
	local shuffled = table.clone(starts)
	for i = #shuffled, 2, -1 do
		local j = spotRng:NextInteger(1, i)
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end
	for _, off in shuffled do
		local cand = town + off
		if isOpenWaterSpot(town, cand) then
			return cand
		end
	end
	-- Spiral outward in open deep water until a strictly clear spot is found
	for _, radius in { 90, 140, 200, 270, 340 } do
		for k = 0, 15 do
			local ang = (k / 16) * math.pi * 2
			local cand = town + Vector2.new(math.cos(ang) * radius, math.sin(ang) * radius)
			if isOpenWaterSpot(town, cand) then
				return cand
			end
		end
	end
	return town + starts[1]
end

local function createRaft(player: Player): Model
	local slot = takeSlot()
	slotByUserId[player.UserId] = slot
	local raft = Instance.new("Model")
	raft.Name = `Raft_{player.UserId}`
	raft:SetAttribute("OwnerUserId", player.UserId)
	raft:SetAttribute("RaftLevel", 1)
	-- The slot is the crew's town centre; pick a strictly validated open-water spot with >= 60 stud clearance.
	local town = spotOf(slot)
	local spot = pickOpenWaterSpot(town)
	raft:SetAttribute("TownX", math.floor(town.X + 0.5))
	raft:SetAttribute("TownZ", math.floor(town.Y + 0.5))
	raft:SetAttribute("OriginX", math.floor(spot.X + 0.5))
	raft:SetAttribute("OriginY", Config.RAFT_DECK_Y)
	raft:SetAttribute("OriginZ", math.floor(spot.Y + 0.5))
	buildStarter(raft)
	raft.Parent = raftsFolder
	raftByUserId[player.UserId] = raft
	return raft
end

-- The raft a player plays on: their crew's raft, else their own.
local function raftFor(player: Player): Model?
	local crewRaft = CrewService.GetCrewRaft(player)
	if crewRaft and crewRaft.Parent then
		return crewRaft
	end
	return raftByUserId[player.UserId]
end

-- Who may build on a raft: its owner and the owner's crewmates.
local function canEdit(player: Player, raft: Model): boolean
	local ownerId = raft:GetAttribute("OwnerUserId")
	if ownerId == player.UserId then
		return true
	end
	local owner = if typeof(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
	return owner ~= nil and CrewService.AreCrewmates(player, owner)
end

local function inReach(player: Player, raft: Model, x: number, z: number, level: number?): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local up = Vector3.new(0, ((level or 1) - 1) * LEVELS.Height, 0)
	return (root.Position - (cellWorldPosition(raft, x, z) + up)).Magnitude <= Config.RAFT_REACH
end

-- An upper floor (Config.RAFT_LEVELS): the same plank tile as the water floor, one level up per Height.
local function makeUpper(raft: Model, x: number, z: number, level: number, health: number?): BasePart
	local info = Config.RAFT_PIECES.Foundation
	local part = Instance.new("Part")
	part.Name = upperKey(x, z, level)
	part.Anchored = true
	part.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_PIECE_THICKNESS, Config.RAFT_CELL_SIZE)
	part.Position = cellWorldPosition(raft, x, z) + Vector3.new(0, (level - 1) * LEVELS.Height, 0)
	part.Material = Enum.Material.WoodPlanks
	part.MaterialVariant = Config.LOOK_WOOD_VARIANT.Name
	part.Color = COLORS.Foundation
	if not game:GetService("MaterialService"):FindFirstChild(Config.LOOK_WOOD_VARIANT.Name) then
		part.Color = Color3.fromRGB(204, 146, 92)
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("UpX", x)
	part:SetAttribute("UpZ", z)
	part:SetAttribute("Level", level)
	part:SetAttribute("MaxHealth", info.MaxHealth)
	part:SetAttribute("Health", math.clamp(health or info.MaxHealth, 1, info.MaxHealth))
	part.Parent = levelsFolder(raft)
	return part
end

-- Upper floors that lost what holds them come down. With a player (they took a floor off), each one goes back to
-- their bag if there is room (Floor + its add-on); after a break they are lost like a broken floor.
local function dropUnsupported(raft: Model, player: Player?)
	local f = raft:FindFirstChild("Levels")
	if not f then
		return
	end
	for level = 2, LEVELS.Max do
		local changed = true
		while changed do
			changed = false
			for _, p in f:GetChildren() do
				if p:IsA("BasePart") and p:GetAttribute("Level") == level then
					local x, z = p:GetAttribute("UpX") :: number, p:GetAttribute("UpZ") :: number
					if not canHoldUpper(raft, x, z, level) then
						if player then
							local a = p:GetAttribute("Addon")
							if typeof(a) == "string" and InventoryService.HasRoom(player, a) then
								InventoryService.Add(player, a, 1)
							end
							if InventoryService.HasRoom(player, "Floor") then
								InventoryService.Add(player, "Floor", 1)
							end
						end
						p:Destroy()
						changed = true
					end
				end
			end
		end
	end
end

-- Rebuilds the posts, rails and add-ons of every upper floor (they depend on their neighbours). Set below buildAddon.
local upperChanged: (Model) -> () = function() end

local function place(player: Player, raft: Model, x: number, z: number, pieceType: any, level: number?): (boolean, string?)
	if typeof(pieceType) ~= "string" or FIXED[pieceType] or Config.RAFT_PIECES[pieceType] == nil then
		return false, "bad piece"
	end
	local lv = level or 1
	if lv > 1 then -- an upper floor: the same Floor, held up by the floor below (or next to one that is)
		if pieceType ~= "Foundation" then
			return false, "only floors up here"
		end
		if pieceAt(raft, x, z, lv) then
			return false, "cell taken"
		end
		if not canHoldUpper(raft, x, z, lv) then
			return false, "needs a floor under it"
		end
		local upCost = Config.RAFT_PIECES.Foundation.Cost
		local okUp, why = canPay(player, upCost)
		if not okUp then
			return false, why
		end
		for item, n in upCost or {} do
			InventoryService.Remove(player, item, n)
		end
		makeUpper(raft, x, z, lv)
		upperChanged(raft)
		return true, nil
	end
	if getPiece(raft, x, z) then
		return false, "cell taken"
	end
	if not hasNeighbour(raft, x, z) then
		return false, "not next to the raft"
	end
	local cost = Config.RAFT_PIECES[pieceType].Cost
	local ok, reason = canPay(player, cost)
	if not ok then
		return false, reason
	end
	for item, n in cost or {} do
		InventoryService.Remove(player, item, n)
	end
	makePiece(raft, x, z, pieceType)
	return true, nil
end

-- B-AI: rebuilds the upper decks next to a cell (their rails and ladder depend on their neighbours). Set below buildAddon.
local rebuildNear: (Model, number, number) -> () = function() end

local function remove(player: Player, raft: Model, x: number, z: number, _pieceType: any, level: number?): (boolean, string?)
	local lv = level or 1
	local piece = pieceAt(raft, x, z, lv)
	if not piece then
		return false, "no piece"
	end
	local pieceType = piece:GetAttribute("PieceType")
	local addonKind = piece:GetAttribute("Addon")
	if typeof(addonKind) == "string" then -- a wall / tower comes off first, back to the bag
		if not InventoryService.HasRoom(player, addonKind) then
			return false, "bag full"
		end
		piece:SetAttribute("Addon", nil)
		piece:SetAttribute("FlagDesign", nil)
		local parts = piece:FindFirstChild("AddonParts")
		if parts then
			parts:Destroy()
		end
		InventoryService.Add(player, addonKind, 1)
		piece:SetAttribute("StairDir", nil)
		if lv == 1 then
			rebuildNear(raft, x, z)
		end
		upperChanged(raft)
		return true, nil
	end
	if pieceAt(raft, x, z, lv + 1) then
		return false, "take the top floor off first"
	end
	if lv > 1 then
		if not InventoryService.HasRoom(player, "Floor") then
			return false, "bag full"
		end
		piece:Destroy()
		InventoryService.Add(player, "Floor", 1)
		dropUnsupported(raft, player)
		upperChanged(raft)
		return true, nil
	end
	if FIXED[pieceType :: any] then
		return false, "this floor stays"
	end
	local info = if typeof(pieceType) == "string" then Config.RAFT_PIECES[pieceType] else nil
	for item in (info and info.Cost) or {} do
		if not InventoryService.HasRoom(player, item) then
			return false, "bag full" -- B-AI: the piece would be lost (Config BAG_SLOTS)
		end
	end
	local torchKind = piece:GetAttribute("Torch")
	piece:Destroy()
	-- The remover gets the piece's cost back (pieces that sink because they came loose give nothing).
	for item, n in (info and info.Cost) or {} do
		InventoryService.Add(player, item, n)
	end
	if typeof(torchKind) == "string" then
		InventoryService.Add(player, torchKind, 1) -- the torch on it comes back too
	end
	sinkLoosePieces(raft, player)
	dropUnsupported(raft, player)
	return true, nil
end

local function repair(player: Player, raft: Model, x: number, z: number, _pieceType: any, level: number?): (boolean, string?)
	local piece = pieceAt(raft, x, z, level or 1)
	if not piece then
		return false, "no piece"
	end
	local health = piece:GetAttribute("Health") :: number
	local maxHealth = piece:GetAttribute("MaxHealth") :: number
	if health >= maxHealth then
		return false, "already full"
	end
	-- Each repair costs Config.RAFT_REPAIR_COST (docs/decisions.md): from your bag first, then the crew store (caught
	-- planks go to the store now: Config.HAND_CATCH).
	local function inStore(item: string): number
		local v = raft:GetAttribute("Store_" .. item)
		return if typeof(v) == "number" then v else 0
	end
	for item, n in Config.RAFT_REPAIR_COST do
		if InventoryService.Get(player, item) + inStore(item) < n then
			return false, `need {n} {item}`
		end
	end
	for item, n in Config.RAFT_REPAIR_COST do
		local fromBag = math.min(n, InventoryService.Get(player, item))
		if fromBag > 0 then
			InventoryService.Remove(player, item, fromBag)
		end
		if n - fromBag > 0 then
			raft:SetAttribute("Store_" .. item, inStore(item) - (n - fromBag))
		end
	end
	piece:SetAttribute("Health", math.min(health + Config.RAFT_REPAIR_AMOUNT, maxHealth))
	return true, nil
end

-- Puts a torch (or lantern) item on a floor: raft piece attribute "Torch" = kind. LightService grows the safe circle.
local function torch(player: Player, raft: Model, x: number, z: number, kind: any, level: number?): (boolean, string?)
	if typeof(kind) ~= "string" or not Config.TORCH_KINDS[kind] then
		return false, "bad torch"
	end
	local piece = pieceAt(raft, x, z, level or 1)
	if not piece then
		return false, "no piece"
	end
	if piece:GetAttribute("Torch") ~= nil then
		return false, "has a torch"
	end
	-- one thing per floor (brother A 2026-12-10: "machines like cooking takes up 1 wooden floor and nothing else can
	-- be placed after something (machines like net trap etc) is placed on floor"): no torch on a machine, a tower,
	-- a decoration, a planter, the campfire or the pot. A wall on the edge may share.
	local addonKind = piece:GetAttribute("Addon")
	local addonInfo = if typeof(addonKind) == "string" then (Config.FLOOR_ADDONS :: any)[addonKind] else nil
	if (addonInfo and not addonInfo.Edge) or piece:GetAttribute("Machine") ~= nil
		or piece:GetAttribute("PieceType") == "Hearth" or piece:GetAttribute("PieceType") == "Kitchen" then
		return false, "no room here"
	end
	local count = 0
	for _, p in raft:GetChildren() do
		if p:GetAttribute("Torch") ~= nil then
			count += 1
		end
	end
	local upperFloors = raft:FindFirstChild("Levels")
	if upperFloors then
		for _, p in upperFloors:GetChildren() do
			if p:GetAttribute("Torch") ~= nil then
				count += 1
			end
		end
	end
	if count >= Config.TORCH_MAX then
		return false, "too many torches"
	end
	if InventoryService.Get(player, kind) < 1 then
		return false, `need 1 {kind}`
	end
	InventoryService.Remove(player, kind, 1)
	piece:SetAttribute("Torch", kind)
	return true, nil
end

-- Floor add-ons (Config.FLOOR_ADDONS): the shape is plain anchored parts in a "AddonParts" folder under the floor,
-- rebuilt whenever the raft's floors change (a wall only stands on sides that face the water).
local WOOD = Color3.fromRGB(196, 136, 82)
local WOOD_DARK = Color3.fromRGB(150, 100, 62)
local WOOD_MID = Color3.fromRGB(178, 122, 74)
local METAL_RUST = Color3.fromRGB(160, 92, 56) -- weathered tin roofing, like a Gulf-coast shed
local METAL_RUST_DARK = Color3.fromRGB(122, 70, 46)
local METAL_STEEL = Color3.fromRGB(86, 94, 102)
local FLAG = Color3.fromRGB(255, 92, 40)
local function addonPart(folder: Instance, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.WoodPlanks
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	p.Parent = folder
	return p
end

-- Straw hut roof over a tower's top deck (Config.LOOKOUT_ROOF). `center` = middle of the deck top, ridge along Z.
-- The straw is look only (no collision, no camera bump) so it never feels like a ceiling.
local function buildHutRoof(folder: Instance, center: CFrame, width: number, depth: number, roof: typeof(Config.LOOKOUT_ROOF))
	local postH, rise, over = roof.PostHeight, roof.Rise, roof.Overhang
	local function lookOnly(p: Part)
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = true
	end
	local px, pz = width / 2 - 0.2, depth / 2 - 0.2
	for _, s in { Vector2.new(1, 1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(-1, -1) } do
		addonPart(folder, Vector3.new(0.8, postH, 0.8), center * CFrame.new(s.X * px, postH / 2, s.Y * pz), WOOD_DARK)
	end
	local sx = width / 2 + over
	local slope = math.atan2(rise, sx)
	local len = math.sqrt(sx * sx + rise * rise)
	local long = depth + over * 2
	for _, side in { 1, -1 } do
		local slab = addonPart(folder, Vector3.new(len + 0.4, 0.6, long), center * CFrame.new(side * sx / 2, postH + rise / 2, 0) * CFrame.Angles(0, 0, -side * slope), roof.Straw)
		slab.Material = Enum.Material.Grass
		slab.Name = "HutRoof"
		lookOnly(slab)
		local fringe = addonPart(folder, Vector3.new(0.35, 0.9, long), center * CFrame.new(side * (sx - 0.1), postH - 0.35, 0), roof.StrawDark)
		fringe.Material = Enum.Material.Fabric
		lookOnly(fringe)
	end
	local ridge = addonPart(folder, Vector3.new(1, 0.9, long + 0.2), center * CFrame.new(0, postH + rise + 0.1, 0), roof.StrawDark)
	ridge.Material = Enum.Material.Fabric
	lookOnly(ridge)
	local top = postH + rise + 0.5
	local pole = addonPart(folder, Vector3.new(0.35, 4.5, 0.35), center * CFrame.new(0, top + 2.25, depth / 2 - 1), Color3.fromRGB(240, 240, 240))
	pole.Material = Enum.Material.SmoothPlastic
	lookOnly(pole)
	local flag = addonPart(folder, Vector3.new(0.15, 1.8, 3), center * CFrame.new(0, top + 3.5, depth / 2 - 2.6), FLAG)
	flag.Material = Enum.Material.Fabric
	lookOnly(flag)
end

local function buildAddon(raft: Model, piece: BasePart)
	local old = piece:FindFirstChild("AddonParts")
	if old then
		old:Destroy()
	end
	local kind = piece:GetAttribute("Addon")
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	if not info then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "AddonParts"
	local cell = Config.RAFT_CELL_SIZE
	local half = cell / 2
	local top = piece.Position.Y + piece.Size.Y / 2
	local base = CFrame.new(piece.Position.X, top, piece.Position.Z)
	local gx, gz, lvl = cellOf(piece)
	if kind == "Wall" or kind == "MetalWall" then
		-- Wood Wall / Metal Wall: single wall on the chosen open edge (WallDir), never duplicate on corners.
		local h = info.Height
		local metal = info.Metal == true
		local wallDirIdx = piece:GetAttribute("WallDir")
		local edgeList: { { number } } = {}
		if typeof(wallDirIdx) == "number" and NEIGHBOURS[wallDirIdx] then
			local d = NEIGHBOURS[wallDirIdx]
			if not pieceAt(raft, gx + d[1], gz + d[2], lvl) and not stairsInto(raft, gx, gz, lvl, d) then
				table.insert(edgeList, d)
			end
		end
		if #edgeList == 0 then
			for _, d in NEIGHBOURS do
				if not pieceAt(raft, gx + d[1], gz + d[2], lvl) and not stairsInto(raft, gx, gz, lvl, d) then
					table.insert(edgeList, d)
					break -- one wall per piece, never duplicate on corners
				end
			end
		end
		for _, d in edgeList do
			local dir = Vector3.new(d[1], 0, d[2])
				local side = base * CFrame.lookAt(Vector3.zero, dir) -- -Z of this frame points out to the water
				local edge = side * CFrame.new(0, 0, -(half - 0.5))
				local span = cell - 1.2
				if metal then
					local sheet = addonPart(folder, Vector3.new(span, h - 0.3, 0.15), edge * CFrame.new(0, h / 2, 0), METAL_RUST)
					sheet.Material = Enum.Material.CorrodedMetal
					for i = 0, 5 do -- the ribs of the corrugated sheet
						local x = -span / 2 + span / 6 * (i + 0.5)
						local rib = addonPart(folder, Vector3.new(0.5, h - 0.3, 0.32), edge * CFrame.new(x, h / 2, 0), METAL_RUST_DARK)
						rib.Material = Enum.Material.CorrodedMetal
					end
					for _, y in { h * 0.25, h * 0.8 } do -- steel rails bolted on the deck side
						local bar = addonPart(folder, Vector3.new(span, 0.35, 0.3), edge * CFrame.new(0, y, 0.32), METAL_STEEL)
						bar.Material = Enum.Material.Metal
					end
				else
					local boards = 6
					local bh = h / boards
					for b = 0, boards - 1 do
						addonPart(folder, Vector3.new(span, bh - 0.12, 0.45), edge * CFrame.new(0, bh * (b + 0.5), 0), if b % 2 == 0 then WOOD else WOOD_MID)
					end
					local diag = math.sqrt((span - 1) ^ 2 + (h - 1) ^ 2)
					local brace = addonPart(folder, Vector3.new(diag, 0.5, 0.3), edge * CFrame.new(0, h / 2, 0.38) * CFrame.Angles(0, 0, math.atan2(h - 1, span - 1)), WOOD_DARK)
					brace.CanCollide = false
				end
				for _, x in { -(half - 0.5), half - 0.5 } do
					local post = addonPart(folder, Vector3.new(0.9, h + 0.3, 0.9), edge * CFrame.new(x, (h + 0.3) / 2, 0), if metal then METAL_STEEL else WOOD_DARK)
					post.Material = if metal then Enum.Material.Metal else Enum.Material.Wood
				end
		end
	elseif info.Stairs then
		-- a/raft-levels: wooden stairs up one level (Config.RAFT_LEVELS.Height), rising toward NEIGHBOURS[StairDir]:
		-- 12 treads on two stringers, a hand rail each side. The top tread is level with the next floor's deck.
		local dir = NEIGHBOURS[(piece:GetAttribute("StairDir") :: number?) or 1] or NEIGHBOURS[1]
		local f = base * CFrame.lookAt(Vector3.zero, Vector3.new(dir[1], 0, dir[2])) -- -Z = up the stairs
		local H = LEVELS.Height
		local n = 12
		local run, rise, w = cell / n, H / n, 6
		for i = 1, n do
			addonPart(folder, Vector3.new(w, 0.35, run + 0.05), f * CFrame.new(0, i * rise - 0.175, half - (i - 0.5) * run), if i % 2 == 0 then WOOD else WOOD_MID)
		end
		local len = math.sqrt(cell ^ 2 + H ^ 2)
		local ang = math.atan2(H, cell)
		for _, sx in { -1, 1 } do
			local x = sx * (w / 2 + 0.25)
			addonPart(folder, Vector3.new(0.5, 1.4, len), f * CFrame.new(x, H / 2 - 0.5, 0) * CFrame.Angles(ang, 0, 0), WOOD_DARK)
			local rail = addonPart(folder, Vector3.new(0.3, 0.3, len), f * CFrame.new(x, H / 2 + 3, 0) * CFrame.Angles(ang, 0, 0), WOOD_DARK)
			rail.Material = Enum.Material.Wood
			local zb, zt = half - 0.4, -(half - 0.4)
			local yb = H / 2 + 3 - zb * H / cell
			local yt = H / 2 + 3 - zt * H / cell
			addonPart(folder, Vector3.new(0.4, yb, 0.4), f * CFrame.new(x, yb / 2, zb), WOOD_DARK)
			addonPart(folder, Vector3.new(0.4, yt - (H - 0.6), 0.4), f * CFrame.new(x, (yt + H - 0.6) / 2, zt), WOOD_DARK)
		end
	elseif info.Garden then
		-- B-AI: raft garden planter: a low wooden box of soil. GardenService grows the plant on "Soil" (Plants folder).
		local box = addonPart(folder, Vector3.new(cell * 0.7, 1.4, cell * 0.45), base * CFrame.new(0, 0.7, 0), WOOD_DARK)
		box.Name = "Box"
		local soil = addonPart(folder, Vector3.new(cell * 0.7 - 0.5, 0.2, cell * 0.45 - 0.5), base * CFrame.new(0, 1.45, 0), Color3.fromRGB(78, 52, 34))
		soil.Name = "Soil"
		soil.Material = Enum.Material.Ground
		soil.CanCollide = false
	elseif info.Palisade then
		-- B-AI: a log fence on every water side (Config.PALISADE); a Gate leaves a gap in the middle of each side.
		local look = Config.PALISADE
		local h = info.Height
		local gap = info.Gap or 0
		for _, d in NEIGHBOURS do
			if not getPiece(raft, gx + d[1], gz + d[2]) then
				local dir = Vector3.new(d[1], 0, d[2])
				local side = base * CFrame.lookAt(Vector3.zero, dir) -- -Z of this frame points out to the water
				local edge = side * CFrame.new(0, 0, -(half - 0.65))
				local count = math.floor(cell / look.LogWidth)
				local w = cell / count
				for i = 0, count - 1 do
					local x = -half + w * (i + 0.5)
					if math.abs(x) >= gap / 2 + w * 0.3 then
						-- fixed per spot so the ragged top doesn't change when the raft is rebuilt
						local jitter = look.HeightJitter * math.sin(gx * 12.9 + gz * 78.2 + d[1] * 3.1 + d[2] * 5.7 + i * 1.7)
						local lh = h + jitter
						local log = addonPart(folder, Vector3.new(lh, w * 0.92, w * 0.92), edge * CFrame.new(x, lh / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), if i % 2 == 0 then look.Log else look.LogDark)
						log.Shape = Enum.PartType.Cylinder
						log.Material = Enum.Material.Wood
						local s = w * 0.62
						local tip = addonPart(folder, Vector3.new(s, s, s), edge * CFrame.new(x, lh, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35.26)), look.LogDark)
						tip.Material = Enum.Material.Wood
					end
				end
				for _, y in { h * 0.3, h * 0.7 } do -- cross-beams on the deck side
					if gap > 0 then
						local seg = (cell - gap) / 2
						for _, sx in { -1, 1 } do
							addonPart(folder, Vector3.new(seg, 0.5, 0.4), edge * CFrame.new(sx * (gap / 2 + seg / 2), y, w * 0.55), look.Beam)
						end
					else
						addonPart(folder, Vector3.new(cell, 0.5, 0.4), edge * CFrame.new(0, y, w * 0.55), look.Beam)
					end
				end
				if gap > 0 then -- the gate's lintel: a beam over the gap you walk under
					addonPart(folder, Vector3.new(gap + 1.2, 0.8, 0.8), edge * CFrame.new(0, h - 0.6, 0), look.Beam)
				end
			end
		end
	elseif info.Board then
		-- The MISSING board (brother A 2026-12-11): cork on two posts with a little roof, facing the raft's core.
		-- MissingBoard.client paints the posters (tag "MissingBoard", attribute RaftName); "Look" opens the map.
		local toCore = Vector3.new(-gx, 0, -gz)
		local face = base * (if toCore.Magnitude > 0 then CFrame.lookAt(Vector3.zero, toCore) else CFrame.identity)
		local DARK = Color3.fromRGB(70, 46, 28)
		local FRAME = Color3.fromRGB(92, 58, 32)
		for _, sx in { -2.6, 2.6 } do
			local post = addonPart(folder, Vector3.new(0.4, 5.6, 0.4), face * CFrame.new(sx, 2.8, 0.15), DARK)
			post.Material = Enum.Material.Wood
		end
		local board = addonPart(folder, Vector3.new(6, 3.2, 0.25), face * CFrame.new(0, 4, 0), Color3.fromRGB(186, 138, 84))
		board.Name = "MissingBoard"
		board.Material = Enum.Material.Fabric
		board:SetAttribute("RaftName", raft.Name)
		for _, f in {
			{ Vector3.new(6.5, 0.35, 0.45), CFrame.new(0, 1.62, 0) },
			{ Vector3.new(6.5, 0.35, 0.45), CFrame.new(0, -1.62, 0) },
			{ Vector3.new(0.35, 3.6, 0.45), CFrame.new(3.08, 0, 0) },
			{ Vector3.new(0.35, 3.6, 0.45), CFrame.new(-3.08, 0, 0) },
		} do
			local bar = addonPart(folder, f[1], board.CFrame * f[2], FRAME)
			bar.Material = Enum.Material.Wood
		end
		addonPart(folder, Vector3.new(7, 0.25, 1.1), board.CFrame * CFrame.new(0, 1.95, -0.3) * CFrame.Angles(math.rad(-18), 0, 0), Color3.fromRGB(150, 50, 40))
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "MissingPrompt" -- MissingBoard.client opens the map with the posters
		prompt.ActionText = "Look"
		prompt.ObjectText = "Missing people"
		prompt.KeyboardKeyCode = Enum.KeyCode.R
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Parent = board
		game:GetService("CollectionService"):AddTag(board, "MissingBoard")
	elseif info.Flag then
		-- B-AI: the crew flag (Config.RAFT_FLAG): a white pole in the middle of the floor, the cloth flying sideways as
		-- seen from the core, in 3 zigzag columns so it looks like it flaps. "Change flag" = RaftService.ChangeFlag.
		local look = Config.RAFT_FLAG
		local designs = look.Designs
		local idx = piece:GetAttribute("FlagDesign")
		if typeof(idx) ~= "number" or idx < 1 or idx > #designs or idx % 1 ~= 0 then
			idx = 1
		end
		local design = designs[idx :: number]
		local toCore = Vector3.new(-gx, 0, -gz)
		local face = base * (if toCore.Magnitude > 0 then CFrame.lookAt(Vector3.zero, toCore) else CFrame.identity)
		local ph = look.PoleHeight
		local pole = addonPart(folder, Vector3.new(ph, 0.45, 0.45), face * CFrame.new(0, ph / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), look.Pole)
		pole.Name = "FlagPole"
		pole.Shape = Enum.PartType.Cylinder
		pole.Material = Enum.Material.SmoothPlastic
		pole.CanCollide = false
		local knob = addonPart(folder, Vector3.new(0.8, 0.8, 0.8), face * CFrame.new(0, ph + 0.3, 0), Color3.fromRGB(230, 190, 60))
		knob.Shape = Enum.PartType.Ball
		knob.Material = Enum.Material.SmoothPlastic
		knob.CanCollide = false
		knob.CanQuery = false
		local cols = 3
		local stripes = design.Stripes
		local sh = look.Height / #stripes
		local topY = ph - 0.4
		local pts = {}
		for i = 0, cols do
			local z = if i == 0 then 0 elseif i % 2 == 1 then look.Ripple else -look.Ripple
			pts[i + 1] = Vector3.new(0.25 + look.Width * i / cols, 0, z)
		end
		for c = 1, cols do
			local a, b = pts[c], pts[c + 1]
			local mid = (a + b) / 2
			local seg = CFrame.lookAt(mid, mid + (b - a)) -- -Z runs along the cloth
			local len = (b - a).Magnitude + 0.05
			for s, color in stripes do
				local cloth = addonPart(folder, Vector3.new(0.12, sh, len), face * CFrame.new(0, topY - sh * (s - 0.5), 0) * seg, color)
				cloth.Name = "FlagCloth"
				cloth.Material = Enum.Material.Fabric
				cloth.CanCollide = false
				cloth.CanQuery = false
			end
			if c == 2 and design.Dot then
				local d = math.min(look.Height * 0.55, len * 0.85)
				local dot = addonPart(folder, Vector3.new(0.2, d, d), face * CFrame.new(0, topY - look.Height / 2, 0) * seg, design.Dot)
				dot.Name = "FlagDot"
				dot.Shape = Enum.PartType.Cylinder -- the axis (X) goes through the cloth
				dot.Material = Enum.Material.Fabric
				dot.CanCollide = false
				dot.CanQuery = false
			end
		end
		local at = Instance.new("Attachment")
		at.Position = Vector3.new(-ph / 2 + 3, 0, 0) -- the pole's X is up: 3 studs over the floor
		at.Parent = pole
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "FlagPrompt"
		prompt.ActionText = "Change flag"
		prompt.ObjectText = design.Name
		prompt.MaxActivationDistance = look.ChangeDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = at
		prompt.Triggered:Connect(function(player: Player)
			RaftService.ChangeFlag(player, piece)
		end)
		-- B-AI: "Buy flag" (Pearl flags). Hold, other key, so nobody buys by accident; FlagShop.client shows each
		-- player which flag is next and its price (the server still decides in BuyFlag).
		local buy = Instance.new("ProximityPrompt")
		buy.Name = "BuyFlagPrompt"
		buy.ActionText = "Buy flag"
		buy.ObjectText = "Pearls"
		buy.KeyboardKeyCode = Enum.KeyCode.Y -- not F (sack, net) or T (ping) (boss check 2026-12-14)
		buy.GamepadKeyCode = Enum.KeyCode.ButtonY
		buy.HoldDuration = 0.6
		buy.MaxActivationDistance = look.ChangeDistance
		buy.RequiresLineOfSight = false
		buy.Parent = at
		buy.Triggered:Connect(function(player: Player)
			RaftService.BuyFlag(player, piece)
		end)
	elseif info.PrepBench then
		-- Food Table (Config.PREP_BENCH, boss 2026-12-14): three driftwood planks on two old fish crates, a cutting board
		-- and a knife at the +X end (the bowls' spots leave it free). Its top part is tagged "PrepBenchTop": the pot sets the cooked bowls on it (SupplyBenchService).
		local pb = Config.PREP_BENCH
		local toCore = Vector3.new(-gx, 0, -gz)
		local face = base * (if toCore.Magnitude > 0 then CFrame.lookAt(Vector3.zero, toCore) else CFrame.identity)
		local h, len, dep = pb.Height, pb.Length, pb.Depth
		local crateH = h - 0.35
		for _, sx in { -1, 1 } do -- a slatted crate under each end, darker corner posts
			local at = face * CFrame.new(sx * (len / 2 - 1.1), crateH / 2, 0)
			local crate = addonPart(folder, Vector3.new(1.9, crateH, dep - 0.2), at, Color3.fromRGB(150, 112, 74))
			crate.Material = Enum.Material.Wood
			for i = -1, 1 do
				local slat = addonPart(folder, Vector3.new(2.0, 0.32, dep - 0.1), at * CFrame.new(0, i * crateH * 0.3, 0), Color3.fromRGB(176, 136, 92))
				slat.CanCollide, slat.CanQuery = false, false
			end
			for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
				local post = addonPart(folder, Vector3.new(0.22, crateH, 0.22), at * CFrame.new(c[1] * 0.95, 0, c[2] * (dep / 2 - 0.08)), Color3.fromRGB(96, 70, 46))
				post.CanCollide, post.CanQuery = false, false
			end
		end
		local boardW = dep / 3
		for i = -1, 1 do -- three planks, each a little different
			local tint = ({ Color3.fromRGB(184, 158, 128), Color3.fromRGB(170, 146, 116), Color3.fromRGB(192, 166, 134) })[i + 2]
			local board = addonPart(folder, Vector3.new(len + (i * 0.25), 0.35, boardW - 0.06), face * CFrame.new(i * 0.1, h - 0.175, i * boardW) * CFrame.Angles(0, math.rad(i * 0.8), 0), tint)
			board.MaterialVariant = Config.LOOK_WOOD_VARIANT.Name
		end
		-- one invisible top over all three planks: what the bowls land on and what the pot looks for
		local shelf = addonPart(folder, Vector3.new(len, 0.1, dep), face * CFrame.new(0, h - 0.05, 0), Color3.new())
		shelf.Name = "PrepBenchTop"
		shelf.Transparency = 1
		shelf.CanCollide = true
		shelf.CanQuery = true
		CollectionService:AddTag(shelf, "PrepBenchTop")
		local cut = addonPart(folder, Vector3.new(1.5, 0.14, 1.0), face * CFrame.new(len / 2 - 0.8, h + 0.07, 0.3) * CFrame.Angles(0, math.rad(8), 0), Color3.fromRGB(214, 176, 120))
		cut.Material = Enum.Material.Wood
		cut.CanCollide, cut.CanQuery = false, false
		local blade = addonPart(folder, Vector3.new(0.9, 0.05, 0.16), face * CFrame.new(len / 2 - 0.85, h + 0.17, 0.25) * CFrame.Angles(0, math.rad(-20), 0), Color3.fromRGB(205, 210, 216))
		blade.Material = Enum.Material.Metal
		blade.CanCollide, blade.CanQuery = false, false
		local handle = addonPart(folder, Vector3.new(0.45, 0.1, 0.14), blade.CFrame * CFrame.new(0.66, 0.02, 0), Color3.fromRGB(60, 40, 28))
		handle.Material = Enum.Material.Wood
		handle.CanCollide, handle.CanQuery = false, false
	elseif info.Station and StationModels.IsStation(kind) then
		local toCore = Vector3.new(-gx, 0, -gz)
		local face = if toCore.Magnitude > 0 then CFrame.lookAt(Vector3.zero, toCore) else CFrame.identity
		local rLv = tonumber(raft:GetAttribute("RaftLevel")) or 1
		local subParts = tonumber(raft:GetAttribute("SubParts")) or 0
		local prompt = StationModels.Build(folder, kind, base * face, rLv, subParts)
		if kind == "MarinaGenerator" and raft:GetAttribute("GeneratorOnline") == nil then
			raft:SetAttribute("GeneratorOnline", true)
		end
		if info.Turret and piece:GetAttribute("TurretEnabled") == nil then
			piece:SetAttribute("TurretEnabled", true)
		end
		if prompt then
			prompt.Triggered:Connect(function(plr: Player)
				if not CanAct.Check(plr) then
					return
				end
				if RaftService.GetPlayRaft(plr) ~= raft then
					return
				end
				if kind == "BlueprintBoard" then
					local cur = tonumber(raft:GetAttribute("RaftLevel")) or 1
					if cur >= Config.RAFT_PROGRESSION.MaxLevel then
						return
					end
					local nextLv = cur + 1
					local cost = Config.RAFT_PROGRESSION.Costs[nextLv]
					if not cost then
						return
					end
					local SupplyBenchService = require(script.Parent:WaitForChild("SupplyBenchService")) :: any
					for item, need in cost do
						if InventoryService.Get(plr, item) + SupplyBenchService.Count(raft, item) < need then
							return
						end
					end
					for item, need in cost do
						local fromBag = math.min(need, InventoryService.Get(plr, item))
						if fromBag > 0 then
							InventoryService.Remove(plr, item, fromBag)
						end
						if need > fromBag then
							SupplyBenchService.Take(raft, item, need - fromBag)
						end
					end
					raft:SetAttribute("RaftLevel", nextLv)
					for _, d in raft:GetDescendants() do
						if d:IsA("TextLabel") and d.Name == "Status" and d.Parent and d.Parent.Parent and d.Parent.Parent.Name == "BlueprintGui" then
							d.Text = `📋 SUNNY BAY BARGE\nRAFT LEVEL {nextLv} / {Config.RAFT_PROGRESSION.MaxLevel}\n{if nextLv >= Config.RAFT_PROGRESSION.MaxLevel then "MAX LEVEL!" else "Interact to Upgrade!"}`
						end
					end
				elseif kind == "MarinaHelm" then
					local cur = tonumber(raft:GetAttribute("RaftLevel")) or 1
					local boost = not (raft:GetAttribute("BridgeCruise") == true)
					raft:SetAttribute("BridgeCruise", boost)
					raft:SetAttribute("RaftSpeedMult", if boost then (1 + cur * 0.08) else 1)
					local DayCycleService = require(script.Parent:WaitForChild("DayCycleService")) :: any
					local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService")) :: any
					if DayCycleService.BoostVoyage and DayCycleService.BoostVoyage(30, 2.5) then
						HitMarkerService.Show(plr, piece.Position + Vector3.new(0, 4, 0), "⛵ Full Ahead! (2.5x Day)")
					else
						HitMarkerService.Show(plr, piece.Position + Vector3.new(0, 4, 0), if boost then "⛵ Cruise Boost ON" else "⛵ Cruise Boost OFF")
					end
				elseif kind == "ScrapCompactor" then
					if InventoryService.Get(plr, "Junk") >= 2 then
						InventoryService.Remove(plr, "Junk", 2)
						InventoryService.Add(plr, "Scrap", 2)
						InventoryService.Add(plr, "Plank", 2)
						InventoryService.Add(plr, "Coins", 5)
					elseif InventoryService.Get(plr, "Plastic") >= 2 then
						InventoryService.Remove(plr, "Plastic", 2)
						InventoryService.Add(plr, "Scrap", 2)
					end
				elseif kind == "GalleyTripod" then
					local bigFish = { Tarpon = true, Tuna = true, MahiMahi = true, Grouper = true, RedSnapper = true }
					for _, ft in Config.FISH_TYPES do
						if InventoryService.Get(plr, ft.Name) >= 1 then
							InventoryService.Remove(plr, ft.Name, 1)
							InventoryService.Add(plr, "Stew", if bigFish[ft.Name] then 2 else 1)
							break
						end
					end
				elseif kind == "CargoContainer" then
					local SupplyBenchService = require(script.Parent:WaitForChild("SupplyBenchService")) :: any
					for _, mat in { "Plank", "Scrap", "Plastic", "Rope" } do
						local n = math.min(5, InventoryService.Get(plr, mat))
						if n > 0 then
							InventoryService.Remove(plr, mat, n)
							SupplyBenchService.Add(raft, mat, n)
						end
					end
				elseif kind == "CrewBunk" then
					local now = os.clock()
					local lastRest = tonumber(plr:GetAttribute("LastBunkAt")) or 0
					if now - lastRest < 75 then
						local left = math.ceil(75 - (now - lastRest))
						local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService")) :: any
						HitMarkerService.Show(plr, piece.Position + Vector3.new(0, 4, 0), `Rest in {left}s`)
						return
					end
					plr:SetAttribute("LastBunkAt", now)
					local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 then
						hum.Health = hum.MaxHealth
					end
					plr:SetAttribute("Hunger", Config.MAX_HUNGER)
					plr:SetAttribute("Stamina", 100)
					plr:SetAttribute("RespawnOnRaft", true)
				elseif kind == "VehicleSlipway" then
					local BoatService = require(script.Parent:WaitForChild("BoatService")) :: any
					local order = { "SalvageSub", "Airboat", "JetSki", "Dinghy" }
					local pickedKind: string? = nil
					for _, bk in order do
						if InventoryService.Get(plr, bk) > 0 then
							pickedKind = bk
							break
						end
					end
					if pickedKind then
						local spawnCF = piece.CFrame * CFrame.new(0, 2.5, -18)
						BoatService.OwnerSpawn(plr, pickedKind, spawnCF)
					end
				elseif kind == "RadarTower" then
					raft:SetAttribute("RadarActive", true)
					raft:SetAttribute("RadarPulseAt", os.time())
				elseif kind == "MarinaGenerator" then
					local online = raft:GetAttribute("GeneratorOnline") ~= false
					raft:SetAttribute("GeneratorOnline", not online)
				elseif kind == "BoathouseCabin" then
					local roof = folder:FindFirstChild("CabinRoof")
					if roof and roof:IsA("BasePart") then
						local pl = roof:FindFirstChildOfClass("PointLight")
						if pl then
							pl.Enabled = not pl.Enabled
						else
							local l = Instance.new("PointLight")
							l.Color = Color3.fromRGB(255, 224, 155)
							l.Range = 24
							l.Brightness = 1.6
							l.Parent = roof
						end
					end
				elseif kind == "ArmoryBench" then
					if InventoryService.Get(plr, "Scrap") >= 3 then
						InventoryService.Remove(plr, "Scrap", 3)
						local wt = tonumber(plr:GetAttribute("WeaponTier")) or 1
						plr:SetAttribute("WeaponTier", math.min(wt + 1, 5))
					end
				elseif info.Turret then
					local en = piece:GetAttribute("TurretEnabled") ~= false
					piece:SetAttribute("TurretEnabled", not en)
				end
			end)
		end
	elseif info.Decor then
		-- B-AI: a decoration (DecorLook), turned to face the raft's core so it shows off to the crew
		local toCore = Vector3.new(-gx, 0, -gz)
		local face = if toCore.Magnitude > 0 then CFrame.lookAt(Vector3.zero, toCore) else CFrame.identity
		DecorLook.Build(kind, folder, base * face)
	elseif info.Trophy then
		-- B-AI: a boss trophy (TrophyLook), faces the core like a decoration; gold stars = the best ★ win this run
		local toCore = Vector3.new(-gx, 0, -gz)
		local face = if toCore.Magnitude > 0 then CFrame.lookAt(Vector3.zero, toCore) else CFrame.identity
		local stars = 1
		for bossId, t in Config.BOSS_TROPHY.Bosses do
			if t.Item == kind then
				stars = (raft:GetAttribute("Stars_" .. bossId) :: number?) or 1
			end
		end
		TrophyLook.Build(kind, folder, base * face, stars)
	elseif info.Upper then
		-- B-AI: a raised deck over this floor (Config.UPPER_DECK). Plank top at Height with a hatch on the -X side for
		-- the ladder; decks next to each other join (no rail between them, only one ladder per group).
		local look = Config.UPPER_DECK
		local h, t, hs = look.Height, look.Thickness, look.Hatch
		local function isUpper(dx: number, dz: number): boolean
			local n = getPiece(raft, gx + dx, gz + dz)
			local k = n and n:GetAttribute("Addon")
			local ni = if typeof(k) == "string" then (Config.FLOOR_ADDONS :: any)[k] else nil
			return (ni ~= nil and ni.Upper == true) or pieceAt(raft, gx + dx, gz + dz, 2) ~= nil
		end
		local ladder = not isUpper(-1, 0) and not isUpper(0, -1)
		local y = h - t / 2
		if ladder then
			local strip = (cell - hs) / 2
			local main = addonPart(folder, Vector3.new(cell - hs, t, cell), base * CFrame.new(hs / 2, y, 0), look.Plank)
			main.Name = "UpperDeckTop"
			for _, sz in { -1, 1 } do
				addonPart(folder, Vector3.new(hs, t, strip), base * CFrame.new(-half + hs / 2, y, sz * (hs / 2 + strip / 2)), look.Plank)
			end
			local truss = Instance.new("TrussPart")
			truss.Name = "UpperDeckLadder"
			truss.Anchored = true
			truss.Size = Vector3.new(2, 10, 2)
			truss.CFrame = base * CFrame.new(-half + 1, 5, 0) -- against the edge; you climb up on its +X side
			truss.Color = look.PlankDark
			truss.Material = Enum.Material.Wood
			truss.CanTouch = false
			truss.Parent = folder
		else
			local main = addonPart(folder, Vector3.new(cell, t, cell), base * CFrame.new(0, y, 0), look.Plank)
			main.Name = "UpperDeckTop"
		end
		for _, s in { Vector2.new(1, 1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(-1, -1) } do
			addonPart(folder, Vector3.new(0.9, h - t, 0.9), base * CFrame.new(s.X * (half - 0.45), (h - t) / 2, s.Y * (half - 0.45)), look.PlankDark)
		end
		local r = look.Rail
		for _, d in NEIGHBOURS do
			if not isUpper(d[1], d[2]) then
				local side = base * CFrame.lookAt(Vector3.zero, Vector3.new(d[1], 0, d[2])) * CFrame.new(0, h, -(half - 0.25))
				addonPart(folder, Vector3.new(cell, 0.4, 0.4), side * CFrame.new(0, r - 0.2, 0), look.PlankDark)
				addonPart(folder, Vector3.new(cell, 0.3, 0.3), side * CFrame.new(0, r * 0.45, 0), look.PlankDark)
				for _, px in { -(half - 0.25), 0, half - 0.25 } do
					addonPart(folder, Vector3.new(0.4, r, 0.4), side * CFrame.new(px, r / 2, 0), look.PlankDark)
				end
			end
		end
		local aw = look.Awning
		if aw.Enabled then
			-- B-AI: striped sun awning (Config.UPPER_DECK.Awning), look only. Open sides get overhang + a valance flap;
			-- sides joined to another deck reach the cell edge so the awnings meet in one sheet.
			local function lookOnly(p: Part)
				p.CanCollide = false
				p.CanQuery = false
				p.Material = Enum.Material.SmoothPlastic -- Fabric read dark grey-green in the sun; plastic keeps the stripes bright
			end
			local ay = h + aw.PostHeight
			local openPX, openNX = not isUpper(1, 0), not isUpper(-1, 0)
			local openPZ, openNZ = not isUpper(0, 1), not isUpper(0, -1)
			local x0 = -half - (if openNX then aw.Overhang else 0)
			local x1 = half + (if openPX then aw.Overhang else 0)
			local z0 = -half - (if openNZ then aw.Overhang else 0)
			local z1 = half + (if openPZ then aw.Overhang else 0)
			-- stripes run along Z, fixed to the cell width so neighbours' stripes line up
			local n = math.max(1, aw.Stripes)
			local sw = cell / n
			for i = 0, n - 1 do
				local a = if i == 0 then x0 else -half + sw * i
				local b = if i == n - 1 then x1 else -half + sw * (i + 1)
				local stripe = addonPart(folder, Vector3.new(b - a, 0.25, z1 - z0), base * CFrame.new((a + b) / 2, ay, (z0 + z1) / 2), if (gx * n + i) % 2 == 0 then aw.Stripe else aw.Canvas)
				stripe.Name = "Awning"
				lookOnly(stripe)
			end
			local v = aw.Valance
			local flaps: { { any } } = {
				{ openPX, Vector3.new(0.15, v, z1 - z0), CFrame.new(x1, ay - v / 2, (z0 + z1) / 2) },
				{ openNX, Vector3.new(0.15, v, z1 - z0), CFrame.new(x0, ay - v / 2, (z0 + z1) / 2) },
				{ openPZ, Vector3.new(x1 - x0, v, 0.15), CFrame.new((x0 + x1) / 2, ay - v / 2, z1) },
				{ openNZ, Vector3.new(x1 - x0, v, 0.15), CFrame.new((x0 + x1) / 2, ay - v / 2, z0) },
			}
			for _, f in flaps do
				if f[1] then
					local flap = addonPart(folder, f[2], base * f[3], aw.Stripe)
					flap.Name = "AwningFlap"
					lookOnly(flap)
				end
			end
			-- a pole at a corner unless both sides there join other decks (keeps the middle of a big deck clear)
			for _, s in { Vector2.new(1, 1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(-1, -1) } do
				local sideX = if s.X > 0 then openPX else openNX
				local sideZ = if s.Y > 0 then openPZ else openNZ
				if sideX or sideZ then
					local pole = addonPart(folder, Vector3.new(0.35, aw.PostHeight, 0.35), base * CFrame.new(s.X * (half - 0.25), h + aw.PostHeight / 2, s.Y * (half - 0.25)), Color3.fromRGB(240, 240, 240))
					pole.Name = "AwningPole"
					pole.Material = Enum.Material.SmoothPlastic
					pole.CanQuery = false
				end
			end
		end
	elseif kind == "Lookout" then
		local h = info.Height
		-- Stairs along -X side going up toward +Z, a top deck over the rest (and a bit past the floor), rails, a flag.
		local steps = math.ceil(h)
		local run = cell - 2
		for k = 1, steps do
			local rise = h * k / steps
			local z0 = -run / 2 + run * (k - 1) / steps
			addonPart(folder, Vector3.new(4.5, rise, run / steps), base * CFrame.new(-half + 2.25, rise / 2, z0 + run / steps / 2), if k % 2 == 0 then WOOD else WOOD_DARK)
		end
		local deck = addonPart(folder, Vector3.new(9, 0.8, 15), base * CFrame.new(3, h - 0.4, 0), WOOD)
		deck.Name = "LookoutDeck"
		addonPart(folder, Vector3.new(4.5, 0.8, 2.5), base * CFrame.new(-half + 2.25, h - 0.4, run / 2 + 1.25), WOOD)
		for _, at in { Vector3.new(7, 0, 7), Vector3.new(7, 0, -7), Vector3.new(-1, 0, -7), Vector3.new(-1, 0, 7) } do
			addonPart(folder, Vector3.new(1, h, 1), base * CFrame.new(at.X, h / 2, at.Z), WOOD_DARK)
		end
		local rail = 3
		local function railBar(size: Vector3, at: Vector3)
			addonPart(folder, size, base * CFrame.new(at.X, h + rail - 0.2, at.Z), WOOD_DARK)
			addonPart(folder, Vector3.new(size.X, 0.3, size.Z), base * CFrame.new(at.X, h + rail * 0.45, at.Z), WOOD_DARK)
		end
		railBar(Vector3.new(0.5, 0.4, 15), Vector3.new(7.3, 0, 0))
		railBar(Vector3.new(13.5, 0.4, 0.5), Vector3.new(0.75, 0, 7.3))
		railBar(Vector3.new(9, 0.4, 0.5), Vector3.new(3, 0, -7.3))
		railBar(Vector3.new(0.5, 0.4, 11), Vector3.new(-1.3, 0, -2))
		railBar(Vector3.new(0.5, 0.4, 2.5), Vector3.new(-half + 0.2, 0, run / 2 + 1.25))
		for _, at in { Vector3.new(7.3, 0, 7.3), Vector3.new(7.3, 0, -7.3), Vector3.new(-1.3, 0, -7.3), Vector3.new(-half + 0.2, 0, 7.3) } do
			addonPart(folder, Vector3.new(0.5, rail, 0.5), base * CFrame.new(at.X, h + rail / 2, at.Z), WOOD_DARK)
		end
		local roof = Config.LOOKOUT_ROOF
		if roof.Enabled then
			buildHutRoof(folder, base * CFrame.new(3, h, 0), 9, 15, roof)
		else
			local pole = addonPart(folder, Vector3.new(0.35, 7, 0.35), base * CFrame.new(6.8, h + 3.5, 6.8), Color3.fromRGB(240, 240, 240))
			pole.Material = Enum.Material.SmoothPlastic
			local flag = addonPart(folder, Vector3.new(0.15, 1.8, 3), base * CFrame.new(6.8, h + 6, 5.2), FLAG)
			flag.Material = Enum.Material.Fabric
		end
	end
	folder.Parent = piece
end

local function rebuildAddons(raft: Model)
	for _, p in raft:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Addon") ~= nil then
			buildAddon(raft, p)
		end
	end
end

rebuildNear = function(raft: Model, x: number, z: number)
	for _, d in NEIGHBOURS do
		local n = getPiece(raft, x + d[1], z + d[2])
		local k = n and n:GetAttribute("Addon")
		local ni = if typeof(k) == "string" then (Config.FLOOR_ADDONS :: any)[k] else nil
		if n and ni and ni.Upper then
			buildAddon(raft, n)
		end
	end
end

upperChanged = function(raft: Model)
	local f = raft:FindFirstChild("Levels")
	if not f then
		return
	end
	local cell = Config.RAFT_CELL_SIZE
	local half = cell / 2
	for _, p in f:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local old = p:FindFirstChild("UpperLook")
		if old then
			old:Destroy()
		end
		local x, z, level = cellOf(p)
		local look = Instance.new("Folder")
		look.Name = "UpperLook"
		if pieceAt(raft, x, z, level - 1) then -- four posts down to the floor below
			local len = LEVELS.Height - Config.RAFT_PIECE_THICKNESS
			local i = half - LEVELS.PostInset
			for _, c in { { i, i }, { -i, i }, { i, -i }, { -i, -i } } do
				local post = addonPart(look, Vector3.new(0.8, len, 0.8), CFrame.new(p.Position.X + c[1], p.Position.Y - p.Size.Y / 2 - len / 2, p.Position.Z + c[2]), WOOD_DARK)
				post.Material = Enum.Material.Wood
			end
		end
		local addonKind = p:GetAttribute("Addon")
		local addonInfo = if typeof(addonKind) == "string" then (Config.FLOOR_ADDONS :: any)[addonKind] else nil
		if not (addonInfo and addonInfo.Edge) then -- rail only on exterior edges with no connected floor/deck
			local base = CFrame.new(p.Position.X, p.Position.Y + p.Size.Y / 2, p.Position.Z)
			for _, d in NEIGHBOURS do
				local nx, nz = x + d[1], z + d[2]
				local hasNeighbour = pieceAt(raft, nx, nz, level) ~= nil or stairsInto(raft, x, z, level, d)
				if not hasNeighbour and level == 2 then
					local belowN = pieceAt(raft, nx, nz, 1)
					local belowK = belowN and belowN:GetAttribute("Addon")
					local belowInfo = if typeof(belowK) == "string" then (Config.FLOOR_ADDONS :: any)[belowK] else nil
					if belowInfo and belowInfo.Upper then
						hasNeighbour = true
					end
				end
				if not hasNeighbour then
					local edge = base * CFrame.lookAt(Vector3.zero, Vector3.new(d[1], 0, d[2])) * CFrame.new(0, 0, -(half - 0.3))
					addonPart(look, Vector3.new(cell, 0.35, 0.35), edge * CFrame.new(0, LEVELS.Rail, 0), WOOD_DARK)
					addonPart(look, Vector3.new(cell, 0.3, 0.25), edge * CFrame.new(0, LEVELS.Rail * 0.5, 0), WOOD)
					for _, sx in { -(half - 0.3), half - 0.3 } do
						addonPart(look, Vector3.new(0.45, LEVELS.Rail, 0.45), edge * CFrame.new(sx, LEVELS.Rail / 2, 0), WOOD_DARK)
					end
				end
			end
		end
		look.Parent = p
		if addonInfo then
			buildAddon(raft, p)
		end
	end
end

-- A floor added or gone changes which sides face the water: rebuild the walls once, a moment later.
local addonDirty: { [Model]: boolean } = {}
-- Raft tiers (Config.RAFT_TIERS, brother A's kept idea 4): the more floor pieces, the fancier the edge
-- (rope -> plank rail -> painted trim). Raft attribute "RaftTier" (1..3); RaftTrim.client draws it.
local function updateTier(raft: Model)
	local n = 0
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil then
			n += 1
		end
	end
	local tier = 1
	for i, t in Config.RAFT_TIERS do
		if n >= t.Pieces then
			tier = i
		end
	end
	if raft:GetAttribute("RaftTier") ~= tier then
		raft:SetAttribute("RaftTier", tier)
	end
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	updateTier(raft)
	local function dirty()
		if addonDirty[raft] then
			return
		end
		addonDirty[raft] = true
		task.defer(function()
			addonDirty[raft] = nil
			if raft.Parent then
				rebuildAddons(raft)
				dropUnsupported(raft) -- a water floor broke or sank: what stood on it comes down
				upperChanged(raft)
				updateTier(raft)
			end
		end)
	end
	raft.ChildAdded:Connect(dirty)
	raft.ChildRemoved:Connect(dirty)
	raft.AttributeChanged:Connect(function(attrName: string)
		if attrName:sub(1, 5) == "Beat_" and raft:GetAttribute(attrName) == true then
			RaftService.GrantSubPart(raft, "SubSonarRig")
		elseif attrName == "SubParts" then
			dirty()
		end
	end)
end

-- Grants one of the 4 SalvageSub blueprint/module parts to the crew raft (SubFrame, SubDome, SubSonarRig, SubCore)
-- and updates every VehicleSlipway visually + notifies crewmates.
function RaftService.GrantSubPart(raft: Model, key: string, finder: Player?): boolean
	if not raft or not raft.Parent or typeof(key) ~= "string" then
		return false
	end
	local attr = "SubPart_" .. key
	if raft:GetAttribute(attr) == true then
		return false
	end
	raft:SetAttribute(attr, true)
	local count = 0
	local partList = (Config.SALVAGE_SUB and Config.SALVAGE_SUB.Parts) or {}
	local partTitle = key
	for _, entry in partList do
		if raft:GetAttribute("SubPart_" .. entry.Key) == true then
			count += 1
		end
		if entry.Key == key then
			partTitle = entry.Title
		end
	end
	raft:SetAttribute("SubParts", count)
	local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService")) :: any
	local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService")) :: any
	local msg = if count >= 4
		then `🤿 {partTitle}! SUB 4/4 READY TO CRAFT!`
		else `🤿 Found {partTitle}! ({count}/4 Sub Parts)`
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				HitMarkerService.Show(p, root.Position + Vector3.new(0, 4, 0), msg)
			end
			ShipsLogService.AddEntry(p, msg)
		end
	end
	return true
end

-- Puts a wall / tower item on a floor (Config.FLOOR_ADDONS): raft piece attribute "Addon" = kind.
local function addon(player: Player, raft: Model, x: number, z: number, kind: any, level: number?): (boolean, string?)
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	if not info then
		return false, "bad addon"
	end
	local lv = level or 1
	local piece = pieceAt(raft, x, z, lv)
	if not piece then
		return false, "no piece"
	end
	-- Upper floors take structural, decorative, and UpperAllowed add-ons (Turrets & Marina Helm); other powered systems stay on level 1.
	if lv > 1 and not (info.Edge or info.Stairs or info.Decor or info.Trophy or info.Height ~= nil or info.Upper or info.Flag or info.UpperAllowed) then
		return false, "goes on the bottom floor"
	end
	if TALL_ADDON[kind] and pieceAt(raft, x, z, lv + 1) then
		return false, "a floor is above"
	end
	if info.Stairs and lv >= LEVELS.Max then
		return false, "high enough!"
	end
	local pieceType = piece:GetAttribute("PieceType")
	if piece:GetAttribute("Addon") ~= nil or FIXED[pieceType :: any] or piece:GetAttribute("Machine") ~= nil then
		return false, "no room here"
	end
	if not info.Edge and piece:GetAttribute("Torch") ~= nil then -- one thing per floor (a wall on the edge may share)
		return false, "no room here"
	end
	if info.MaxPerRaft then -- B-AI: any add-on with a limit (towers, decorations)
		local count = 0
		for _, p in raft:GetChildren() do
			if p:GetAttribute("Addon") == kind then
				count += 1
			end
		end
		local ups = raft:FindFirstChild("Levels")
		for _, p in (if ups then ups:GetChildren() else {}) do
			if p:GetAttribute("Addon") == kind then
				count += 1
			end
		end
		if count >= info.MaxPerRaft then
			return false, if kind == "Lookout" then "too many towers" else "too many of those"
		end
	end
	if info.Edge then -- B-AI: walls, fences and gates
		local edge = false
		for _, d in NEIGHBOURS do
			edge = edge or pieceAt(raft, x + d[1], z + d[2], lv) == nil
		end
		if not edge then
			return false, "walls go on the edge"
		end
	end
	if InventoryService.Get(player, kind) < 1 then
		return false, `need 1 {kind}`
	end
	InventoryService.Remove(player, kind, 1)
	if info.Stairs then -- the stairs rise the way the builder faces
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local look = if root and root:IsA("BasePart") then root.CFrame.LookVector else Vector3.new(1, 0, 0)
		local dirIndex = if math.abs(look.X) >= math.abs(look.Z) then (if look.X >= 0 then 1 else 2) else (if look.Z >= 0 then 3 else 4)
		piece:SetAttribute("StairDir", dirIndex)
	elseif info.Edge then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local look = if root and root:IsA("BasePart") then Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) else Vector3.new(1, 0, 0)
		if look.Magnitude > 1e-3 then
			look = look.Unit
		else
			look = Vector3.new(1, 0, 0)
		end
		local bestIdx, bestDot = nil, -math.huge
		for idx, d in NEIGHBOURS do
			if pieceAt(raft, x + d[1], z + d[2], lv) == nil and not stairsInto(raft, x, z, lv, d) then
				local dot = look.X * d[1] + look.Z * d[2]
				if dot > bestDot then
					bestDot = dot
					bestIdx = idx
				end
			end
		end
		if bestIdx then
			piece:SetAttribute("WallDir", bestIdx)
		end
	end
	piece:SetAttribute("Addon", kind)
	buildAddon(raft, piece)
	if info.Upper then
		rebuildNear(raft, x, z) -- the deck next door drops its rail (and maybe its ladder)
	end
	upperChanged(raft) -- rails and walls up top open where stairs arrive
	return true, nil
end

local ACTIONS: { [string]: (Player, Model, number, number, any, number?) -> (boolean, string?) } = {
	Addon = addon,
	Torch = torch,
	Place = place,
	Remove = remove,
	Repair = repair,
}

local function onRequest(player: Player, action: any, x: any, z: any, pieceType: any, levelArg: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	local handler = if typeof(action) == "string" then ACTIONS[action] else nil
	if not handler then
		return -- not a real action: ignore without a reply
	end
	local function reply(ok: boolean, reason: string?)
		requestEvent:FireClient(player, action, ok, reason)
	end

	local now = os.clock()
	if now - (lastAction[player] or 0) < Config.RAFT_ACTION_COOLDOWN then
		reply(false, "too fast")
		return
	end
	lastAction[player] = now

	if not isGridInt(x) or not isGridInt(z) then
		reply(false, "bad cell")
		return
	end
	-- Level (Config.RAFT_LEVELS): 1 = the water floor; nil from an old client = 1.
	local level = if levelArg == nil then 1 else levelArg
	if typeof(level) ~= "number" or level ~= level or level % 1 ~= 0 or level < 1 or level > LEVELS.Max then
		reply(false, "too high")
		return
	end
	local raft = raftFor(player)
	if not raft or not canEdit(player, raft) then
		reply(false, "no raft")
		return
	end
	if not inReach(player, raft, x, z, level) then
		reply(false, "too far")
		return
	end
	reply(handler(player, raft, x, z, pieceType, level))
end

-- Crew spawn spots (brother A 2026-12-10: "when more than one person spawns on the raft they are in different parts,
-- and depending on how many are in the crew add more raft floors for them to spawn on"). Seat 1 (the leader, or a
-- solo player) wakes on the core as before; seat 2, 3, ... each get their own new floor outside the starter square
-- (Config.RAFT_CREW_SPAWN_CELLS), built when they arrive if it isn't there yet.
local function crewSeat(player: Player): number
	local crewId = player:GetAttribute("CrewId")
	if crewId == nil then
		return 1
	end
	local leaderId = player:GetAttribute("CrewLeaderId")
	local members = {}
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("CrewId") == crewId then
			table.insert(members, other)
		end
	end
	table.sort(members, function(a, b)
		if (a.UserId == leaderId) ~= (b.UserId == leaderId) then
			return a.UserId == leaderId
		end
		return a.UserId < b.UserId
	end)
	return table.find(members, player) or 1
end

local function spawnCFrame(player: Player, raft: Model): CFrame
	local seat = crewSeat(player)
	local cell = if seat > 1 then Config.RAFT_CREW_SPAWN_CELLS[seat - 1] else nil
	if not cell then
		if seat > 1 then -- a big Everyone crew (up to 25): spread the rest over the starter square, not all on the core
			local a = seat * 2.39996 -- golden angle: even spread
			local r = 5 + (seat % 3) * 4
			return CFrame.new(getOrigin(raft) + Vector3.new(math.cos(a) * r, 4, math.sin(a) * r))
		end
		return CFrame.new(getOrigin(raft) + Config.RAFT_CORE_SPAWN_OFFSET)
	end
	if not getPiece(raft, cell[1], cell[2]) then
		makePiece(raft, cell[1], cell[2], "Foundation")
	end
	return CFrame.new(cellWorldPosition(raft, cell[1], cell[2]) + Vector3.new(0, 4, 0))
end

local function moveOntoRaft(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root then
		return
	end
	task.wait() -- let Roblox finish placing the character at a spawn first
	if player:GetAttribute("InLobby") == true then
		return -- on the Dock: LobbyService places them
	end
	local raft = raftFor(player) -- the crew's raft for crewmates
	if raft and raft.Parent and character.Parent then
		character:PivotTo(spawnCFrame(player, raft))
	end
end

local handOver: (Player, Player, Model) -> boolean
local refundRaft: (Player, Model) -> ()
local added: { [Player]: boolean } = {} -- onPlayerAdded ran for them

-- The leaving leader's raft goes to the crew's new leader, who drops their own idle raft.
-- Runs deferred so CrewService has already picked the new leader (handler order is not fixed).
local function passRaftToNewLeader(leaver: Player, raft: Model): boolean
	local crewId = leaver:GetAttribute("CrewId")
	local heir: Player? = nil
	for _, other in Players:GetPlayers() do
		local crew = if other ~= leaver and other:GetAttribute("CrewId") == crewId
			then CrewService.GetCrewOf(other)
			else nil
		if crew and crew.Leader ~= leaver then
			heir = crew.Leader
			break
		end
	end
	if not heir or raftByUserId[heir.UserId] == raft then
		return false
	end
	return handOver(leaver, heir, raft)
end

-- The raft goes from `from` to `heir` (heir's own raft, if any, goes away). Used when a leader leaves the server and
-- when a leader presses Leave but stays (RaftService.HandOver from CrewService): the crew keeps its raft.
handOver = function(from: Player, heir: Player, raft: Model): boolean
	local oldRaft = raftByUserId[heir.UserId]
	if oldRaft and oldRaft ~= raft then
		refundRaft(heir, oldRaft) -- what the heir built on their own raft goes back to their bag
		oldRaft:Destroy()
	end
	local oldSlot = slotByUserId[heir.UserId]
	if oldSlot then
		usedSlots[oldSlot] = nil
	end
	raftByUserId[heir.UserId] = raft
	slotByUserId[heir.UserId] = slotByUserId[from.UserId]
	slotByUserId[from.UserId] = nil
	if raftByUserId[from.UserId] == raft then
		raftByUserId[from.UserId] = nil
	end
	raft.Name = `Raft_{heir.UserId}`
	raft:SetAttribute("OwnerUserId", heir.UserId)
	return true
end

-- One raft per crew (brother A 2026-12-12: "in a crew you all have same raft"). A player who joins a crew (on the Dock
-- or at sea) has their own raft folded into the crew: what they built on it goes back into their bag (floors, walls,
-- towers, torches; the starter floors were free), the old raft goes away and its spot is free again. Their boats are
-- items in their bag, so BoatService moors them at the crew raft by itself. A crew leader without a raft (after
-- leaving a crew) gets a fresh starter raft. Runs on every crew change; the state decides, not the order of events.
local STARTER_CELLS: { [string]: boolean } = { ["0,0"] = true }
for _, list in { Config.RAFT_START_PIECES, Config.RAFT_CREW_SPAWN_CELLS, { Config.RAFT_HEARTH_CELL, Config.RAFT_KITCHEN_CELL } } do
	for _, cell in list do
		STARTER_CELLS[`{cell[1]},{cell[2]}`] = true
	end
end
refundRaft = function(player: Player, raft: Model)
	local ups = raft:FindFirstChild("Levels")
	for _, piece in (if ups then ups:GetChildren() else {}) do -- upper floors: the Floor and its add-on back
		local addonKind = piece:GetAttribute("Addon")
		if typeof(addonKind) == "string" then
			InventoryService.Add(player, addonKind, 1)
		end
		InventoryService.Add(player, "Floor", 1)
	end
	for _, piece in raft:GetChildren() do
		local pieceType = piece:GetAttribute("PieceType")
		if piece:IsA("BasePart") and typeof(pieceType) == "string" then
			local addonKind = piece:GetAttribute("Addon")
			if typeof(addonKind) == "string" then
				InventoryService.Add(player, addonKind, 1)
			end
			local torchKind = piece:GetAttribute("Torch")
			if typeof(torchKind) == "string" then
				InventoryService.Add(player, torchKind, 1)
			end
			local cell = `{piece:GetAttribute("GridX")},{piece:GetAttribute("GridZ")}`
			local info = (Config.RAFT_PIECES :: any)[pieceType]
			if not FIXED[pieceType] and not STARTER_CELLS[cell] and info then
				for item, n in info.Cost or {} do
					InventoryService.Add(player, item, n)
				end
			end
		end
	end
end
local function foldIntoCrew(player: Player)
	if player.Parent ~= Players then
		return
	end
	local crew = CrewService.GetCrewOf(player)
	if not crew then
		return
	end
	local own = raftByUserId[player.UserId]
	if crew.Leader ~= player then
		local crewRaft = raftByUserId[crew.Leader.UserId]
		if own and own ~= crewRaft and crewRaft and crewRaft.Parent then
			refundRaft(player, own)
			raftByUserId[player.UserId] = nil
			local slot = slotByUserId[player.UserId]
			if slot then
				usedSlots[slot] = nil
			end
			slotByUserId[player.UserId] = nil
			own:Destroy()
		end
	elseif not own and added[player] then
		-- a leader (solo again) needs a raft to stand on; a moment later, so a leaving leader's raft can pass to them
		-- first (passRaftToNewLeader runs deferred too)
		task.delay(0.5, function()
			if raftByUserId[player.UserId] or not added[player] or player.Parent ~= Players then
				return
			end
			local now = CrewService.GetCrewOf(player)
			if not now or now.Leader ~= player then
				return
			end
			createRaft(player)
			if player:GetAttribute("InLobby") ~= true and player.Character then
				task.spawn(moveOntoRaft, player, player.Character)
			end
		end)
	end
end

local function onPlayerAdded(player: Player)
	if added[player] then
		return -- already set up (PlayerAdded and the Start() loop can both see a new player)
	end
	added[player] = true
	if not raftByUserId[player.UserId] then
		createRaft(player)
	end
	player.CharacterAdded:Connect(function(character)
		moveOntoRaft(player, character)
	end)
	if player.Character then
		task.spawn(moveOntoRaft, player, player.Character)
	end
	task.defer(foldIntoCrew, player) -- back into a held crew seat (CrewService): no raft of their own
end

local function onPlayerRemoving(player: Player)
	-- No offline raids (design.md §5): the raft leaves with its owner.
	-- A leader's raft stays with the crew instead (passRaftToNewLeader).
	-- The resume snapshot reads this raft: take it before the raft is cleared (handler order is not guaranteed).
	pcall(function()
		(require(script.Parent:WaitForChild("SaveService")) :: any).TakeResume(player)
	end)
	-- Changed 2026-12-12 (docs/decisions.md): a leader who uses "Leave" but stays hands the raft to the crew's new
	-- leader (RaftService.HandOver) and gets a fresh starter raft (foldIntoCrew).
	lastAction[player] = nil
	added[player] = nil
	local raft = raftByUserId[player.UserId]
	raftByUserId[player.UserId] = nil
	local wasLeader = player:GetAttribute("CrewLeaderId") == player.UserId
	task.defer(function()
		if raft and wasLeader and passRaftToNewLeader(player, raft) then
			return
		end
		if raft then
			raft:Destroy()
		end
		local slot = slotByUserId[player.UserId]
		if slot then
			usedSlots[slot] = nil
		end
		slotByUserId[player.UserId] = nil
	end)
end

-- Public API ---------------------------------------------------------------

-- Puts the player's character on their (crew's) raft: LobbyService calls it when a boat leaves the Dock.
-- Where this player wakes on their (crew's) raft; adds their spawn floor if needed.
function RaftService.SpawnCFrame(player: Player): CFrame?
	local raft = raftFor(player)
	return if raft and raft.Parent then spawnCFrame(player, raft) else nil
end

function RaftService.MoveOntoRaft(player: Player)
	if player.Character then
		task.spawn(moveOntoRaft, player, player.Character)
	end
end

-- CrewService: a leader pressed Leave but stays in the server: the crew keeps the raft (the new leader owns it now);
-- the leaver gets a fresh starter raft on their own crew change (foldIntoCrew).
function RaftService.HandOver(from: Player, heir: Player): boolean
	local raft = raftByUserId[from.UserId]
	if not raft or from == heir then
		return false
	end
	return handOver(from, heir, raft)
end

function RaftService.GetRaftOf(player: Player): Model?
	return raftByUserId[player.UserId]
end

-- The raft the player plays on: their crew's raft, else their own.
function RaftService.GetPlayRaft(player: Player): Model?
	return raftFor(player)
end

-- First-day grace (Config.FIRST_DAY_GRACE): the clock is server-wide, so a crew that sails just before dusk gets
-- this many seconds at sea before night threats (mimics, night hunter, raids) come for it. Counted from the crew
-- member who has been at sea longest; a player with no sail time (never went through the Dock) counts as old.
local sailedAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local function watchSail(player: Player)
	player:GetAttributeChangedSignal("InLobby"):Connect(function()
		if player:GetAttribute("InLobby") == true then
			sailedAt[player] = nil
		elseif sailedAt[player] == nil then
			sailedAt[player] = os.clock()
		end
	end)
end

-- Seconds of grace this raft's crew still has (0 = night threats may come now).
function RaftService.GraceLeft(raft: Model): number
	local oldest: number? = nil
	for _, p in Players:GetPlayers() do
		if raftFor(p) == raft and p:GetAttribute("InLobby") ~= true then
			local t = sailedAt[p]
			if t == nil then
				return 0
			end
			oldest = if oldest then math.min(oldest, t) else t
		end
	end
	if oldest == nil then
		return 0
	end
	return math.max(0, Config.FIRST_DAY_GRACE - (os.clock() - oldest))
end

-- B-AI: "Change flag" on a Flagpole (Config.RAFT_FLAG): the next design. Only the crew of that raft, close by, not
-- faster than ChangeCooldown. The prompt calls this; tests call it too. Returns ok, reason.
local lastFlagChange: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastFlagBuy: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- B-AI: Pearl flags. Can this player fly design idx? Free designs: yes; a priced one: if it is among the first
-- FlagsBought priced designs (SaveService). Required late: SaveService finds other services lazily too.
local function flagsBought(player: Player): number
	local SaveService = require(script.Parent:WaitForChild("SaveService")) :: any
	local n = SaveService.GetFlagsBought(player)
	return if typeof(n) == "number" then n else 0
end

local function canFly(player: Player, idx: number): boolean
	local designs = Config.RAFT_FLAG.Designs
	if not designs[idx].Price then
		return true
	end
	local k = 0
	for i = 1, idx do
		if designs[i].Price then
			k += 1
		end
	end
	return k <= flagsBought(player)
end

-- Same checks for Change and Buy: a real Flagpole on the player's own raft, close by. Returns raft or nil, reason.
local function flagCheck(player: Player, piece: any): (Model?, string?)
	if typeof(piece) ~= "Instance" or not piece:IsA("BasePart") or not piece:IsDescendantOf(workspace) then
		return nil, "bad piece"
	end
	local kind = piece:GetAttribute("Addon")
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	if not info or not info.Flag then
		return nil, "not a flag"
	end
	local raft = piece.Parent
	if not raft or not raft:IsA("Model") or raftFor(player) ~= raft then
		return nil, "not your raft"
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil, "too far"
	end
	local flat = Vector3.new(root.Position.X - piece.Position.X, 0, root.Position.Z - piece.Position.Z)
	if flat.Magnitude > Config.RAFT_FLAG.ChangeDistance + 4 or math.abs(root.Position.Y - piece.Position.Y) > 20 then
		return nil, "too far"
	end
	return raft, nil
end

-- B-AI: "Buy flag" on a Flagpole: spends Pearls on the cheapest Pearl flag this player doesn't own yet, saves it,
-- and flies it on this pole. Returns ok, reason ("all owned", "need N Pearls", "not loaded" or a flagCheck reason).
function RaftService.BuyFlag(player: Player, piece: any): (boolean, string?)
	local raft, why = flagCheck(player, piece)
	if not raft then
		return false, why
	end
	local look = Config.RAFT_FLAG
	local now = os.clock()
	if now - (lastFlagBuy[player] or -math.huge) < look.BuyCooldown then
		return false, "too fast"
	end
	lastFlagBuy[player] = now
	local SaveService = require(script.Parent:WaitForChild("SaveService")) :: any
	local owned = SaveService.GetFlagsBought(player)
	if typeof(owned) ~= "number" then
		return false, "not loaded"
	end
	local k, nextIdx = 0, nil
	for i, d in look.Designs do
		if d.Price then
			k += 1
			if k == owned + 1 then
				nextIdx = i
				break
			end
		end
	end
	if not nextIdx then
		return false, "all owned"
	end
	local price = look.Designs[nextIdx].Price :: number
	if not SaveService.SpendPearls(player, price) then
		return false, `need {price} Pearls`
	end
	SaveService.SetFlagsBought(player, owned + 1)
	piece:SetAttribute("FlagDesign", nextIdx)
	buildAddon(raft, piece)
	return true, nil
end

function RaftService.ChangeFlag(player: Player, piece: any): (boolean, string?)
	if typeof(piece) ~= "Instance" or not piece:IsA("BasePart") or not piece:IsDescendantOf(workspace) then
		return false, "bad piece"
	end
	local kind = piece:GetAttribute("Addon")
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	if not info or not info.Flag then
		return false, "not a flag"
	end
	local raft = piece.Parent
	if not raft or not raft:IsA("Model") or raftFor(player) ~= raft then
		return false, "not your raft"
	end
	local look = Config.RAFT_FLAG
	local now = os.clock()
	if now - (lastFlagChange[player] or -math.huge) < look.ChangeCooldown then
		return false, "too fast"
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, "too far"
	end
	local flat = Vector3.new(root.Position.X - piece.Position.X, 0, root.Position.Z - piece.Position.Z)
	if flat.Magnitude > look.ChangeDistance + 4 or math.abs(root.Position.Y - piece.Position.Y) > 20 then
		return false, "too far"
	end
	lastFlagChange[player] = now
	local idx = piece:GetAttribute("FlagDesign")
	if typeof(idx) ~= "number" or idx < 1 or idx > #look.Designs or idx % 1 ~= 0 then
		idx = 1
	end
	-- B-AI: skip Pearl flags this player hasn't bought (a crewmate's bought flag on the pole is skipped past too)
	local nextIdx = idx :: number
	for _ = 1, #look.Designs do
		nextIdx = nextIdx % #look.Designs + 1
		if canFly(player, nextIdx) then
			break
		end
	end
	piece:SetAttribute("FlagDesign", nextIdx)
	buildAddon(raft, piece)
	return true, nil
end

-- Damages one piece. The core never drops below 1 health. Returns true if the piece broke.
-- Raids, mimics and storms call this from the server only.
function RaftService.Damage(raft: Model, x: number, z: number, amount: number): boolean
	local piece = getPiece(raft, x, z)
	if not piece or typeof(amount) ~= "number" or not (amount > 0) then
		return false
	end
	local addonKind = piece:GetAttribute("Addon")
	local addonInfo = if typeof(addonKind) == "string" then (Config.FLOOR_ADDONS :: any)[addonKind] else nil
	if addonInfo and addonInfo.WallDamage then
		amount *= addonInfo.WallDamage -- the wall / fence / gate takes part of the hit
	end
	local health = (piece:GetAttribute("Health") :: number) - amount
	local kind = piece:GetAttribute("PieceType")
	if FIXED[kind :: any] then
		piece:SetAttribute("Health", math.max(health, 1))
		return false
	end
	if health <= 0 then
		-- A broken piece drops whoever stands on it into the water; no damage to them.
		-- Decided (docs/decisions.md): no damage to them; falling in is the cost.
		piece:Destroy()
		sinkLoosePieces(raft)
		return true
	end
	piece:SetAttribute("Health", health)
	return false
end

-- NPC bases (NpcBaseService): build player pieces on a Model that is NOT a player raft (it needs attributes
-- OriginX/Y/Z). Same floor and same addon look as a player's build, so a player knows every part. Call RebuildLooks
-- once all floors are down (walls and upper decks look at their neighbours).
function RaftService.BuildPieceOn(model: Model, x: number, z: number, pieceType: string, addon: string?): BasePart
	local piece = makePiece(model, x, z, pieceType)
	if addon then
		piece:SetAttribute("Addon", addon)
	end
	return piece
end

function RaftService.RebuildLooks(model: Model)
	rebuildAddons(model)
end

-- A helper fixes the most broken piece of a raft by `amount` (free). Returns the piece fixed, or nil if all are full.
-- A helper builds a plain floor on the free cell nearest the core that touches the raft (Grandpa Joe at max level).
function RaftService.AddFloor(raft: Model): BasePart?
	local best: { number }? = nil
	local bestD = math.huge
	for x = -8, 8 do
		for z = -8, 8 do
			local d = math.abs(x) + math.abs(z) + math.abs(x) * 0.01
			if d < bestD and not getPiece(raft, x, z) and hasNeighbour(raft, x, z) then
				best, bestD = { x, z }, d
			end
		end
	end
	if not best then
		return nil
	end
	return makePiece(raft, best[1], best[2], "Foundation")
end

function RaftService.Mend(raft: Model, amount: number): BasePart?
	local worst: BasePart? = nil
	local worstPart = 1
	for _, d in raft:GetDescendants() do
		local h, m = d:GetAttribute("Health"), d:GetAttribute("MaxHealth")
		if d:IsA("BasePart") and typeof(h) == "number" and typeof(m) == "number" and m > 0 and h < m and h / m < worstPart then
			worst, worstPart = d, h / m
		end
	end
	if worst then
		local h, m = worst:GetAttribute("Health") :: number, worst:GetAttribute("MaxHealth") :: number
		worst:SetAttribute("Health", math.min(h + amount, m))
	end
	return worst
end

function RaftService.GetLayout(player: Player): { PieceData }
	local layout: { PieceData } = {}
	local raft = raftByUserId[player.UserId]
	if not raft then
		return layout
	end
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil then
			table.insert(layout, {
				x = child:GetAttribute("GridX") :: number,
				z = child:GetAttribute("GridZ") :: number,
				pieceType = child:GetAttribute("PieceType") :: string,
				health = child:GetAttribute("Health") :: number,
				addon = child:GetAttribute("Addon") :: string?,
				flag = child:GetAttribute("FlagDesign") :: number?, -- B-AI: the crew flag's design (RAFT_FLAG)
				dir = child:GetAttribute("StairDir") :: number?,
			})
		end
	end
	return layout
end

-- Rebuilds the player's raft from saved data. Bad entries are skipped; the core is always there.
-- Upper floors (RAFT_LEVELS) as compact arrays for ResumeService: { x, z, level, health, addon ("" = none), stairDir }.
function RaftService.GetUpperLayout(raft: Model): { { any } }
	local out = {}
	local f = raft:FindFirstChild("Levels")
	for _, p in (if f then f:GetChildren() else {}) do
		if p:IsA("BasePart") then
			local x, z, level = cellOf(p)
			local a, d, h = p:GetAttribute("Addon"), p:GetAttribute("StairDir"), p:GetAttribute("Health")
			table.insert(out, { x, z, level, if typeof(h) == "number" then math.floor(h) else 0,
				if typeof(a) == "string" then a else "", if typeof(d) == "number" then d else 0 })
		end
	end
	return out
end

-- Puts a saved add-on back on a rebuilt floor if it still fits (same checks as building it).
local function restoreAddon(raft: Model, piece: BasePart, kind: string, flag: any, dir: any): boolean
	local info = (Config.FLOOR_ADDONS :: any)[kind]
	if not info or piece:GetAttribute("Addon") ~= nil then
		return false
	end
	local x, z, lv = cellOf(piece)
	if lv > 1 and not (info.Edge or info.Stairs or (info.Decor and not info.Garden) or info.Trophy) then
		return false
	end
	if (TALL_ADDON[kind] and pieceAt(raft, x, z, lv + 1)) or (info.Stairs and lv >= LEVELS.Max) then
		return false
	end
	if info.Edge then
		local edge = false
		for _, d in NEIGHBOURS do
			edge = edge or pieceAt(raft, x + d[1], z + d[2], lv) == nil
		end
		if not edge then
			return false
		end
	end
	if info.Stairs then
		piece:SetAttribute("StairDir", if typeof(dir) == "number" and NEIGHBOURS[dir] then dir else 1)
	end
	if typeof(flag) == "number" and flag >= 1 and flag <= #Config.RAFT_FLAG.Designs and flag % 1 == 0 then
		piece:SetAttribute("FlagDesign", flag)
	end
	piece:SetAttribute("Addon", kind)
	return true
end

-- ups (optional, ResumeService): GetUpperLayout arrays. Order: water floors, stairs, level 2, its stairs, level 3,
-- then walls and the rest, each with the build-time support checks. Old saves without ups load as before.
function RaftService.LoadLayout(player: Player, layout: { PieceData }, ups: { any }?)
	local raft = raftByUserId[player.UserId]
	if not raft or typeof(layout) ~= "table" then
		return
	end
	raft:ClearAllChildren()
	makePiece(raft, 0, 0, "Core")
	makePiece(raft, Config.RAFT_HEARTH_CELL[1], Config.RAFT_HEARTH_CELL[2], "Hearth") -- old saves had none
	makePiece(raft, Config.RAFT_KITCHEN_CELL[1], Config.RAFT_KITCHEN_CELL[2], "Kitchen") -- old saves had a plain floor there
	local oldHearth: { number }? = nil
	local pending: { { p: BasePart, a: string, f: any, d: any } } = {}
	for _, entry: any in layout do
		if typeof(entry) == "table" and isGridInt(entry.x) and isGridInt(entry.z) then
			local pieceType = entry.pieceType
			if pieceType == "Hearth" and (entry.x ~= Config.RAFT_HEARTH_CELL[1] or entry.z ~= Config.RAFT_HEARTH_CELL[2]) then
				oldHearth = { entry.x, entry.z } -- the campfire moved (2026-12-10): a plain floor where it was
			end
			if entry.x == Config.RAFT_KITCHEN_CELL[1] and entry.z == Config.RAFT_KITCHEN_CELL[2]
				and typeof(entry.addon) == "string" and (Config.FLOOR_ADDONS :: any)[entry.addon] then
				InventoryService.Add(player, entry.addon, 1) -- the pot took that floor (2026-12-10): its add-on back to the bag
			end
			if
				typeof(pieceType) == "string"
				and pieceType ~= "Core"
				and pieceType ~= "Hearth"
				and pieceType ~= "Kitchen"
				and Config.RAFT_PIECES[pieceType] ~= nil
				and not getPiece(raft, entry.x, entry.z)
			then
				local p = makePiece(raft, entry.x, entry.z, pieceType, if typeof(entry.health) == "number" and entry.health == entry.health then entry.health else nil)
				if typeof(entry.addon) == "string" and (Config.FLOOR_ADDONS :: any)[entry.addon] then
					table.insert(pending, { p = p, a = entry.addon, f = entry.flag, d = entry.dir })
				end
			end
		end
	end
	if oldHearth and not getPiece(raft, oldHearth[1], oldHearth[2]) then
		makePiece(raft, oldHearth[1], oldHearth[2], "Foundation")
	end
	sinkLoosePieces(raft)
	local function stairsOn(level: number)
		for _, e in pending do
			if e.a == "Stairs" and e.p.Parent and select(3, cellOf(e.p)) == level then
				restoreAddon(raft, e.p, e.a, e.f, e.d)
			end
		end
	end
	stairsOn(1)
	for level = 2, LEVELS.Max do
		local todo = {}
		for _, u: any in (if typeof(ups) == "table" then ups else {}) do
			if typeof(u) == "table" and isGridInt(u[1]) and isGridInt(u[2]) and u[3] == level then
				table.insert(todo, u)
			end
		end
		local progress = true
		while progress and #todo > 0 do -- overhangs need their neighbour first
			progress = false
			for i = #todo, 1, -1 do
				local u = todo[i]
				if not pieceAt(raft, u[1], u[2], level) and canHoldUpper(raft, u[1], u[2], level) then
					local h = u[4]
					local p = makeUpper(raft, u[1], u[2], level, if typeof(h) == "number" and h > 0 then h else nil)
					if typeof(u[5]) == "string" and u[5] ~= "" then
						table.insert(pending, { p = p, a = u[5], d = u[6] })
					end
					table.remove(todo, i)
					progress = true
				elseif pieceAt(raft, u[1], u[2], level) then
					table.remove(todo, i)
				end
			end
		end
		stairsOn(level)
	end
	for _, e in pending do
		if e.a ~= "Stairs" and e.p.Parent then
			restoreAddon(raft, e.p, e.a, e.f, e.d)
		end
	end
	for _, e in pending do -- an add-on that no longer fits (or whose floor sank) goes back to the bag, not lost
		if not (e.p.Parent and e.p:GetAttribute("Addon") == e.a) and (Config.FLOOR_ADDONS :: any)[e.a] then
			InventoryService.Add(player, e.a, 1)
		end
	end
	local f = raft:FindFirstChild("Levels")
	for _, p in (if f then f:GetChildren() else {}) do
		if p:IsA("BasePart") and p:GetAttribute("Addon") ~= nil then
			buildAddon(raft, p)
		end
	end
	upperChanged(raft)
end

-- A new run (SaveService: BACK TO DOCK, Last City, wipe-out): the player's own raft becomes the starter raft again.
function RaftService.ResetToStarter(player: Player): boolean
	local raft = raftByUserId[player.UserId]
	if not raft then
		return false
	end
	raft:ClearAllChildren()
	buildStarter(raft)
	return true
end

function RaftService.Init()
	raftsFolder = Instance.new("Folder")
	raftsFolder.Name = "Rafts"
	raftsFolder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "RaftRequest"
	requestEvent.Parent = remotes

	-- B-AI, Studio tests only: ServerStorage.RaftFlagDebug ("Sail", player) takes the player from the lobby to their
	-- raft; ("Change", player, piece) -> ok, reason (the same checks as the "Change flag" prompt).
	if game:GetService("RunService"):IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "RaftFlagDebug"
		debug.OnInvoke = function(command: string, player: Player?, piece: any): (boolean, string?)
			if command == "Sail" and player then
				player:SetAttribute("InLobby", false)
				RaftService.MoveOntoRaft(player)
				return true
			elseif command == "Change" and player then
				return RaftService.ChangeFlag(player, piece)
			elseif command == "Buy" and player then
				return RaftService.BuyFlag(player, piece)
			elseif command == "Pearls" and player and typeof(piece) == "number" then
				-- ("Pearls", player, n): n > 0 adds, n < 0 spends (tests of "Buy flag")
				local SaveService = require(script.Parent:WaitForChild("SaveService")) :: any
				if piece > 0 then
					SaveService.AddPearls(player, piece)
					return true
				end
				return SaveService.SpendPearls(player, -piece)
			elseif command == "Flagpole" and player then
				return InventoryService.Add(player, "Flagpole", 1) > 0
			end
			return false, "command"
		end
		debug.Parent = game:GetService("ServerStorage")
	end
end

function RaftService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
	raftsFolder.ChildAdded:Connect(watchRaft)
	for _, r in raftsFolder:GetChildren() do
		watchRaft(r)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerAdded:Connect(watchSail)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
		watchSail(player)
	end
	CrewService.CrewChanged:Connect(function(player: Player)
		task.defer(function()
			-- everyone in that crew (a leader change touches them all), after this event's other handlers
			for _, member in CrewService.GetMembers(player) do
				foldIntoCrew(member)
			end
		end)
	end)
	-- Server-authoritative Auto-Turret targeting/firing loop (HarpoonTurret & PlasmaTurret) + spinning station parts
	task.spawn(function()
		local lastFire: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
		local THREAT_FOLDERS = { "Mutants", "Mimics", "NightHunters", "Iguanas", "Gators", "HoodBosses", "UpdateBosses", "Dogs" }
		local function pickShooter(raft: Model): Player?
			local fallback: Player? = nil
			for _, p in Players:GetPlayers() do
				if RaftService.GetPlayRaft(p) == raft then
					fallback = fallback or p
					if CanAct.Check(p) then
						local char = p.Character
						local root = char and char:FindFirstChild("HumanoidRootPart")
						local hum = char and char:FindFirstChildOfClass("Humanoid")
						if root and hum and hum.Health > 0 then
							return p
						end
					end
				end
			end
			return fallback
		end
		local function findNearestHostile(origin: Vector3, maxRange: number): (Instance?, Vector3?, any?, Instance?)
			local bestInst: Instance? = nil
			local bestPos: Vector3? = nil
			local bestHandler: any = nil
			local bestTarget: Instance? = nil
			local bestDist = maxRange
			for _, fname in THREAT_FOLDERS do
				local folder = workspace:FindFirstChild(fname)
				if not folder then
					continue
				end
				for _, inst in folder:GetChildren() do
					if fname == "Dogs" and inst:GetAttribute("OwnerUserId") ~= nil then
						continue -- never shoot tamed crew dogs!
					end
					if inst:GetAttribute("State") == "Beaten" or inst:GetAttribute("Dead") == true then
						continue
					end
					local hp = inst:GetAttribute("Health")
					if typeof(hp) == "number" and hp <= 0 then
						continue
					end
					local pos: Vector3? = nil
					if inst:IsA("Model") then
						local p = inst.PrimaryPart or inst:FindFirstChild("Body") or inst:FindFirstChild("HumanoidRootPart") or inst:FindFirstChildWhichIsA("BasePart")
						if p and p:IsA("BasePart") then
							pos = p.Position
						else
							pos = inst:GetPivot().Position
						end
					elseif inst:IsA("BasePart") then
						pos = inst.Position
					end
					if not pos then
						continue
					end
					local d = (pos - origin).Magnitude
					if d < bestDist then
						local handler, target = ShotNow.Find(inst)
						local hum = inst:FindFirstChildOfClass("Humanoid")
						if handler and target then
							bestDist, bestInst, bestPos, bestHandler, bestTarget = d, inst, pos, handler, target
						elseif hum and hum.Health > 0 then
							bestDist, bestInst, bestPos, bestHandler, bestTarget = d, inst, pos, nil, nil
						end
					end
				end
			end
			return bestInst, bestPos, bestHandler, bestTarget
		end
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, r in raftsFolder:GetChildren() do
				if not r:IsA("Model") then
					continue
				end
				if r:GetAttribute("RaftLevel") == nil then
					r:SetAttribute("RaftLevel", 1)
				end
				-- Spin RadarDish & CrusherRoller parts smoothly
				for _, d in r:GetDescendants() do
					if d:IsA("BasePart") then
						local ax = d:GetAttribute("SpinAxis")
						if ax == "Y" then
							d.CFrame = d.CFrame * CFrame.Angles(0, 0.35, 0)
						elseif ax == "X" then
							d.CFrame = d.CFrame * CFrame.Angles(0.55, 0, 0)
						end
					end
				end
				-- Auto-Turrets (HarpoonTurret & PlasmaTurret) always target & fire automatically when placed
				local shooter = pickShooter(r)
				-- Check all placed Auto-Turrets on 1st and upper decks
				local pieces: { Instance } = r:GetChildren()
				local ups = r:FindFirstChild("Levels")
				if ups then
					for _, u in ups:GetChildren() do
						table.insert(pieces, u)
					end
				end
				for _, p in pieces do
					if not p:IsA("BasePart") then
						continue
					end
					local kind = p:GetAttribute("Addon")
					local stat = if typeof(kind) == "string" then (Config.TURRET_STATS :: any)[kind] else nil
					if not stat or p:GetAttribute("TurretEnabled") == false then
						continue
					end
					local folder = p:FindFirstChild("AddonParts")
					local head = folder and folder:FindFirstChild("TurretHead")
					local barrel = folder and folder:FindFirstChild("Barrel")
					if not (head and head:IsA("BasePart")) then
						continue
					end
					local pivot = head:GetAttribute("TurretPivot")
					local origin = if typeof(pivot) == "CFrame" then pivot.Position else head.Position
					local targetInst, targetPos, handler, targetNode = findNearestHostile(origin, stat.Range)
					if targetInst and targetPos then
						local toTarget = targetPos - origin
						local dist = toTarget.Magnitude
						local aimCF = if dist > 0.1 then CFrame.lookAt(origin, targetPos) else head.CFrame
						if dist > 0.1 then
							head.CFrame = aimCF
							for _, sub in folder:GetChildren() do
								if sub:IsA("BasePart") then
									local rel = sub:GetAttribute("HeadOffset")
									if typeof(rel) == "CFrame" then
										sub.CFrame = aimCF * rel
									end
								end
							end
						end
						if now - (lastFire[p] or 0) >= stat.Cooldown then
							lastFire[p] = now
							if handler and targetNode and shooter then
								local turretGun = {
									Name = tostring(kind),
									Title = tostring(kind),
									Icon = if kind == "PlasmaTurret" then "⚡" else "🔱",
									Power = stat.Damage / 12,
									Push = 6,
								}
								ShotNow.Run(shooter, turretGun, targetPos, function()
									handler.hit(shooter, targetNode, targetPos)
								end)
							else
								local hum = targetInst:FindFirstChildOfClass("Humanoid")
								if hum and hum.Health > 0 then
									hum:TakeDamage(stat.Damage)
								end
							end
							-- Brief recoil kick along barrel axis + glowing tracer beam VFX
							if dist > 0.1 then
								local recoilCF = aimCF * CFrame.new(0, 0, 0.55)
								for _, sub in folder:GetChildren() do
									if sub:IsA("BasePart") and (sub:GetAttribute("RecoilPart") == true or sub == barrel) then
										local rel = sub:GetAttribute("HeadOffset")
										if typeof(rel) == "CFrame" then
											sub.CFrame = recoilCF * rel
										elseif sub == barrel then
											sub.CFrame = head.CFrame * CFrame.new(0, 0.1, -2.0)
										end
									end
								end
								local beam = Instance.new("Part")
								beam.Name = "TurretTracer"
								beam.Anchored = true
								beam.CanCollide = false
								beam.CanQuery = false
								beam.CanTouch = false
								beam.Material = Enum.Material.Neon
								beam.Color = stat.BeamColor
								beam.Size = Vector3.new(0.24, 0.24, dist)
								beam.CFrame = CFrame.lookAt(origin, targetPos) * CFrame.new(0, 0, -dist / 2)
								beam.Parent = workspace
								Debris:AddItem(beam, 0.14)
							end
						end
					end
				end
			end
		end
	end)
	-- B-AI: decoration meshes load in the background; decorations placed before that are redrawn with the mesh.
	task.spawn(function()
		local function redraw()
			for _, r in raftsFolder:GetChildren() do
				if r:IsA("Model") then
					rebuildAddons(r)
				end
			end
		end
		DecorLook.Load(redraw) -- redraw again if a failed mesh loads on a later try
		redraw()
	end)
end

return RaftService
