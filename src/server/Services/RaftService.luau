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
--   action = "Place" | "Remove" | "Repair". The server answers with
--   RaftRequest:FireClient(player, action, ok, reason).
--
-- Server API for other services:
--   RaftService.GetRaftOf(player): Model?
--   RaftService.Damage(raft, x, z, amount): boolean   -- true if the piece broke
--   RaftService.GetLayout(player): { {x, z, pieceType, health} }   -- for SaveService
--   RaftService.LoadLayout(player, layout)   -- rebuilds the raft from a saved layout

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CrewService = require(script.Parent:WaitForChild("CrewService")) -- requires RaftService lazily: no cycle

export type PieceData = { x: number, z: number, pieceType: string, health: number }

local RaftService = {}

local raftsFolder: Folder
local requestEvent: RemoteEvent
local raftByUserId: { [number]: Model } = {}
local usedSlots: { [number]: boolean } = {}
local slotByUserId: { [number]: number } = {}
local lastAction: { [Player]: number } = {}

local COLORS: { [string]: Color3 } = {
	Core = Color3.fromRGB(120, 80, 45),
	Foundation = Color3.fromRGB(165, 120, 75),
}

local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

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

local function makePiece(raft: Model, x: number, z: number, pieceType: string, health: number?): BasePart
	local info = Config.RAFT_PIECES[pieceType]
	local part = Instance.new("Part")
	part.Name = cellKey(x, z)
	part.Anchored = true
	part.Size = Vector3.new(Config.RAFT_CELL_SIZE, Config.RAFT_PIECE_THICKNESS, Config.RAFT_CELL_SIZE)
	part.Position = cellWorldPosition(raft, x, z)
	part.Material = Enum.Material.WoodPlanks
	part.Color = COLORS[pieceType] or COLORS.Foundation
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("GridX", x)
	part:SetAttribute("GridZ", z)
	part:SetAttribute("PieceType", pieceType)
	part:SetAttribute("MaxHealth", info.MaxHealth)
	part:SetAttribute("Health", math.clamp(health or info.MaxHealth, 1, info.MaxHealth))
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
local function sinkLoosePieces(raft: Model)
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
			child:Destroy()
		end
	end
end

local function takeSlot(): number
	local slot = 0
	while usedSlots[slot] do
		slot += 1
	end
	usedSlots[slot] = true
	return slot
end

local function buildStarter(raft: Model)
	makePiece(raft, 0, 0, "Core")
	local r = Config.RAFT_START_RADIUS
	for x = -r, r do
		for z = -r, r do
			if x ~= 0 or z ~= 0 then
				makePiece(raft, x, z, "Foundation")
			end
		end
	end
end

local function createRaft(player: Player): Model
	local slot = takeSlot()
	slotByUserId[player.UserId] = slot
	local raft = Instance.new("Model")
	raft.Name = `Raft_{player.UserId}`
	raft:SetAttribute("OwnerUserId", player.UserId)
	raft:SetAttribute("OriginX", slot * Config.RAFT_SLOT_SPACING)
	raft:SetAttribute("OriginY", Config.RAFT_DECK_Y)
	raft:SetAttribute("OriginZ", 0)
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

local function inReach(player: Player, raft: Model, x: number, z: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - cellWorldPosition(raft, x, z)).Magnitude <= Config.RAFT_REACH
end

local function place(raft: Model, x: number, z: number, pieceType: any): (boolean, string?)
	if typeof(pieceType) ~= "string" or pieceType == "Core" or Config.RAFT_PIECES[pieceType] == nil then
		return false, "bad piece"
	end
	if getPiece(raft, x, z) then
		return false, "cell taken"
	end
	if not hasNeighbour(raft, x, z) then
		return false, "not next to the raft"
	end
	-- TODO(crafting): take the piece's cost from the inventory once crafting exists. Free for now.
	makePiece(raft, x, z, pieceType)
	return true, nil
end

local function remove(raft: Model, x: number, z: number, _pieceType: any): (boolean, string?)
	local piece = getPiece(raft, x, z)
	if not piece then
		return false, "no piece"
	end
	if piece:GetAttribute("PieceType") == "Core" then
		return false, "core can't be removed"
	end
	piece:Destroy()
	sinkLoosePieces(raft)
	return true, nil
end

local function repair(raft: Model, x: number, z: number, _pieceType: any): (boolean, string?)
	local piece = getPiece(raft, x, z)
	if not piece then
		return false, "no piece"
	end
	local health = piece:GetAttribute("Health") :: number
	local maxHealth = piece:GetAttribute("MaxHealth") :: number
	if health >= maxHealth then
		return false, "already full"
	end
	piece:SetAttribute("Health", math.min(health + Config.RAFT_REPAIR_AMOUNT, maxHealth))
	return true, nil
end

local ACTIONS: { [string]: (Model, number, number, any) -> (boolean, string?) } = {
	Place = place,
	Remove = remove,
	Repair = repair,
}

local function onRequest(player: Player, action: any, x: any, z: any, pieceType: any)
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
	local raft = raftFor(player)
	if not raft or not canEdit(player, raft) then
		reply(false, "no raft")
		return
	end
	if not inReach(player, raft, x, z) then
		reply(false, "too far")
		return
	end
	reply(handler(raft, x, z, pieceType))
end

local function moveOntoRaft(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root then
		return
	end
	task.wait() -- let Roblox finish placing the character at a spawn first
	local raft = raftFor(player) -- the crew's raft for crewmates
	if raft and raft.Parent and character.Parent then
		character:PivotTo(CFrame.new(getOrigin(raft) + Vector3.new(0, 4, 0)))
	end
end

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
	local oldRaft = raftByUserId[heir.UserId]
	if oldRaft then
		oldRaft:Destroy()
	end
	local oldSlot = slotByUserId[heir.UserId]
	if oldSlot then
		usedSlots[oldSlot] = nil
	end
	raftByUserId[heir.UserId] = raft
	slotByUserId[heir.UserId] = slotByUserId[leaver.UserId]
	slotByUserId[leaver.UserId] = nil
	raft.Name = `Raft_{heir.UserId}`
	raft:SetAttribute("OwnerUserId", heir.UserId)
	return true
end

local function onPlayerAdded(player: Player)
	if raftByUserId[player.UserId] then
		return -- already set up (PlayerAdded and the Start() loop can both see a new player)
	end
	createRaft(player)
	player.CharacterAdded:Connect(function(character)
		moveOntoRaft(player, character)
	end)
	if player.Character then
		task.spawn(moveOntoRaft, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	-- No offline raids (design.md §5): the raft leaves with its owner.
	-- A leader's raft stays with the crew instead (passRaftToNewLeader).
	-- TODO(saves): SaveService should call RaftService.GetLayout(player) before this runs.
	-- TODO(brother): if a leader uses "Leave" but stays in the server, they keep their raft and the
	-- crew moves to the new leader's own raft on its next respawn. Should the raft stay with the crew?
	lastAction[player] = nil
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

function RaftService.GetRaftOf(player: Player): Model?
	return raftByUserId[player.UserId]
end

-- Damages one piece. The core never drops below 1 health. Returns true if the piece broke.
-- Raids, mimics and storms call this from the server only.
function RaftService.Damage(raft: Model, x: number, z: number, amount: number): boolean
	local piece = getPiece(raft, x, z)
	if not piece or typeof(amount) ~= "number" or not (amount > 0) then
		return false
	end
	local health = (piece:GetAttribute("Health") :: number) - amount
	if piece:GetAttribute("PieceType") == "Core" then
		piece:SetAttribute("Health", math.max(health, 1))
		return false
	end
	if health <= 0 then
		-- A broken piece drops whoever stands on it into the water; no damage to them.
		-- TODO(brother): should a breaking piece also hurt the player on it?
		piece:Destroy()
		sinkLoosePieces(raft)
		return true
	end
	piece:SetAttribute("Health", health)
	return false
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
			})
		end
	end
	return layout
end

-- Rebuilds the player's raft from saved data. Bad entries are skipped; the core is always there.
function RaftService.LoadLayout(player: Player, layout: { PieceData })
	local raft = raftByUserId[player.UserId]
	if not raft or typeof(layout) ~= "table" then
		return
	end
	raft:ClearAllChildren()
	makePiece(raft, 0, 0, "Core")
	for _, entry: any in layout do
		if typeof(entry) == "table" and isGridInt(entry.x) and isGridInt(entry.z) then
			local pieceType = entry.pieceType
			if
				typeof(pieceType) == "string"
				and pieceType ~= "Core"
				and Config.RAFT_PIECES[pieceType] ~= nil
				and not getPiece(raft, entry.x, entry.z)
			then
				makePiece(raft, entry.x, entry.z, pieceType, if typeof(entry.health) == "number" and entry.health == entry.health then entry.health else nil)
			end
		end
	end
	sinkLoosePieces(raft)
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
end

function RaftService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return RaftService
