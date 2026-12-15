--!strict
-- Crews of up to Config.CREW_SIZE players who share one raft (design.md §1, §2).
--
-- Every player is always in a crew: on join they get a solo crew and lead it. Inviting and accepting
-- moves a player into another crew. The crew's raft is its leader's raft (RaftService.GetRaftOf).
--
-- Replicated state (read it on clients, never send it back):
--   Player attributes "CrewId" (string), "CrewLeaderId" (number, a UserId), "CrewMax" (number, only on a big crew).
--   Crewmates are the players with the same CrewId.
--
-- Client requests: ReplicatedStorage.Remotes.CrewRequest:FireServer(action, targetUserId?)
--   action = "Invite" | "Accept" | "Decline" | "Leave" | "Kick" | "InviteFriends"
--   Invite/Kick: targetUserId = the player to invite/kick. Accept/Decline: targetUserId = the inviter.
--   InviteFriends: no target; invites every Roblox friend standing in your dome (the server finds them).
-- Server to client: CrewRequest:FireClient(player, action, ok, reason) answers a request;
--   CrewRequest:FireClient(player, "Invited", inviterUserId) and (player, "Declined", userId) notify;
--   CrewRequest:FireAllClients("Crewed", inviterUserId, joinerUserId) when both accepted (CrewCheer.client).
--
-- Crews only by invite + accept (brother A 2026-12-12): nothing groups players on its own. Invites work when both are
-- on the Dock, or both at sea before Config.CREW_INVITES.InviteBeforeDay; the invited player must be solo; one open
-- invite per pair, PairCooldown between repeats, MaxPending open per inviter, expiry Config.CREW_INVITE_SECONDS.
--
-- Server API for other services:
--   CrewService.GetCrewOf(player): Crew?           -- { Id, Leader, Members } (read only)
--   CrewService.GetMembers(player): { Player }
--   CrewService.AreCrewmates(a, b): boolean
--   CrewService.GetCrewRaft(player): Model?        -- the leader's raft
--   CrewService.Join(player, leader): (boolean, string?)   -- server-side join, no invite needed
--   CrewService.Leave(player)                       -- back to a solo crew
--   CrewService.SetMax(player, max)                 -- this player's crew may grow to max (Everyone runs: 25)
--   CrewService.CrewChanged: RBXScriptSignal       -- (player, crewId) after a player's crew changes
--   CrewService.Rejoined: RBXScriptSignal          -- (player, leader) a dropped crewmate came back into their seat
--   CrewService.GetSeat(userId): (string?, number?) -- held seat of a player who left: crewId, seconds left
--   CrewService.AreFriends(a, b): boolean?          -- Roblox friends (cached; nil while the first ask runs)
--
-- Held seats (rejoin after a disconnect): a player who leaves a crew of 2+ keeps their place for
-- Config.REJOIN_SEAT_SECONDS. Nobody else can take it (invites count it as full), and if they come back to this
-- server in time they go straight back into that crew and onto its raft. RejoinService adds the rest.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Crew = { Id: string, Leader: Player, Members: { Player }, Max: number? } -- Max: a big Everyone crew

local CrewService = {}

local changedEvent = Instance.new("BindableEvent")
CrewService.CrewChanged = changedEvent.Event
local rejoinedEvent = Instance.new("BindableEvent")
CrewService.Rejoined = rejoinedEvent.Event

type Seat = { Crew: Crew, Until: number } -- Until = os.clock() time

local requestEvent: RemoteEvent
local crewOf: { [Player]: Crew } = {}
local invites: { [Player]: { [Player]: number } } = {} -- invitee -> inviter -> expires at (os.clock)
local lastRequest: { [Player]: number } = {}
local lastPairInvite: { [Player]: { [Player]: number } } = {} -- inviter -> invitee -> os.clock() of the last invite
local friendCache: { [string]: boolean } = {}
local friendAsking: { [string]: boolean } = {}
local nextCrewNumber = 0
local seats: { [number]: Seat } = {} -- UserId of a player who left -> their held seat

local function newCrewId(): string
	nextCrewNumber += 1
	return `C{nextCrewNumber}`
end

local function syncAttributes(crew: Crew)
	for _, member in crew.Members do
		member:SetAttribute("CrewId", crew.Id)
		member:SetAttribute("CrewLeaderId", crew.Leader.UserId)
		member:SetAttribute("CrewMax", crew.Max) -- nil = the normal Config.CREW_SIZE; 25 = a big Everyone crew
	end
end

-- The one call into brother B's raft. Required late so the two services never require each other at load.
local function getRaftOf(player: Player): Model?
	local module = script.Parent:FindFirstChild("RaftService")
	if not module or not module:IsA("ModuleScript") then
		return nil
	end
	local RaftService = require(module) :: any
	if typeof(RaftService.GetRaftOf) ~= "function" then
		return nil
	end
	return RaftService.GetRaftOf(player)
end

local function moveOntoCrewRaft(player: Player)
	local crew = crewOf[player]
	local character = player.Character
	if not crew or not character or not character:FindFirstChild("HumanoidRootPart") then
		return
	end
	local raft = getRaftOf(crew.Leader)
	if raft and raft.Parent then
		-- each crewmate gets their own spot (and floor) on the raft: RaftService.SpawnCFrame
		local module = script.Parent:FindFirstChild("RaftService")
		local RaftService = if module and module:IsA("ModuleScript") then require(module) :: any else nil
		local at = if RaftService and RaftService.SpawnCFrame then RaftService.SpawnCFrame(player) else nil
		character:PivotTo(at or CFrame.new(raft:GetPivot().Position + Vector3.new(0, 4, 0)))
	end
end

local function removeFromCrew(player: Player)
	local crew = crewOf[player]
	if not crew then
		return
	end
	crewOf[player] = nil
	local index = table.find(crew.Members, player)
	if index then
		table.remove(crew.Members, index)
	end
	if #crew.Members > 0 then
		if crew.Leader == player then
			crew.Leader = crew.Members[1] -- longest-serving member leads next
		end
		syncAttributes(crew)
		for _, member in crew.Members do
			changedEvent:Fire(member, crew.Id)
		end
	end
end

-- Seats held for crewmates who dropped, not counting `except` (expired seats are cleared here).
-- Most players in one crew: the whole server (brother A 2026-12-09), or Config.CREW_SIZE.
-- A crew that sailed from the 🌊 Everyone pad holds up to Config.EVERYONE_CREW_SIZE (crew.Max, CrewService.SetMax).
local function crewSize(crew: Crew?): number
	if crew and crew.Max then
		return crew.Max
	end
	return if Config.CREW_SIZE_SERVER_MAX then math.max(1, Players.MaxPlayers) else Config.CREW_SIZE
end

local function heldSeats(crew: Crew, except: number?): number
	local count, now = 0, os.clock()
	for userId, seat in seats do
		if seat.Until < now then
			seats[userId] = nil
		elseif seat.Crew == crew and userId ~= except then
			count += 1
		end
	end
	return count
end

local function isFull(crew: Crew, joiningUserId: number?): boolean
	return #crew.Members + heldSeats(crew, joiningUserId) >= crewSize(crew)
end

local function makeSoloCrew(player: Player)
	local crew: Crew = { Id = newCrewId(), Leader = player, Members = { player } }
	crewOf[player] = crew
	syncAttributes(crew)
	changedEvent:Fire(player, crew.Id)
end

local function clearInvitesOf(player: Player)
	invites[player] = nil
	for _, fromInviter in invites do
		fromInviter[player] = nil
	end
end

-- Public API ---------------------------------------------------------------

function CrewService.GetCrewOf(player: Player): Crew?
	return crewOf[player]
end

function CrewService.GetMembers(player: Player): { Player }
	local crew = crewOf[player]
	return if crew then table.clone(crew.Members) else {}
end

function CrewService.AreCrewmates(a: Player, b: Player): boolean
	local crew = crewOf[a]
	return crew ~= nil and crew == crewOf[b]
end

function CrewService.GetCrewRaft(player: Player): Model?
	local crew = crewOf[player]
	return if crew then getRaftOf(crew.Leader) else nil
end

-- Lets the player's crew grow to `max` players (LobbyService: a 🌊 Everyone run is one big crew).
function CrewService.SetMax(player: Player, max: number)
	local crew = crewOf[player]
	if crew then
		crew.Max = math.max(1, math.floor(max))
		syncAttributes(crew)
	end
end

-- Moves player into leader's crew. Server only: the caller decides it's allowed (invites do in accept()).
function CrewService.Join(player: Player, leader: Player): (boolean, string?)
	local crew = crewOf[leader]
	if not crew or not crewOf[player] then
		return false, "no crew"
	end
	if crew == crewOf[player] then
		return false, "already in crew"
	end
	if isFull(crew, player.UserId) then
		return false, "crew full"
	end
	seats[player.UserId] = nil
	removeFromCrew(player)
	table.insert(crew.Members, player)
	crewOf[player] = crew
	invites[player] = nil
	syncAttributes(crew)
	changedEvent:Fire(player, crew.Id)
	moveOntoCrewRaft(player)
	return true, nil
end

function CrewService.GetSeat(userId: number): (string?, number?)
	local seat = seats[userId]
	local left = if seat then seat.Until - os.clock() else 0
	if not seat or left <= 0 or #seat.Crew.Members == 0 then
		return nil, nil
	end
	return seat.Crew.Id, left
end

-- Roblox friends? Asked once per pair in the background (pcall); nil while waiting.
function CrewService.AreFriends(a: Player, b: Player): boolean?
	local lo, hi = math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId)
	local key = `{lo}:{hi}`
	local known = friendCache[key]
	if known ~= nil then
		return known
	end
	if not friendAsking[key] then
		friendAsking[key] = true
		task.spawn(function()
			local ok, yes = pcall(a.IsFriendsWith, a, b.UserId)
			friendCache[key] = ok and yes == true
			friendAsking[key] = nil
		end)
	end
	return nil
end

function CrewService.Leave(player: Player)
	local crew = crewOf[player]
	if not crew then
		return
	end
	local wasLeader = crew.Leader == player
	removeFromCrew(player)
	if wasLeader and #crew.Members > 0 then
		-- one raft per crew (2026-12-12): the crew keeps its raft; the leaver gets a fresh one (RaftService)
		local module = script.Parent:FindFirstChild("RaftService")
		local RaftService = if module and module:IsA("ModuleScript") then require(module) :: any else nil
		if RaftService and typeof(RaftService.HandOver) == "function" then
			RaftService.HandOver(player, crew.Leader)
		end
	end
	makeSoloCrew(player)
end

-- Client requests -----------------------------------------------------------

local function targetFrom(userId: any): Player?
	if typeof(userId) ~= "number" or userId ~= userId or userId % 1 ~= 0 then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

local function onDock(p: Player): boolean
	return p:GetAttribute("InLobby") == true
end

-- Both on the Dock, or both at sea in this run before InviteBeforeDay (brother A 2026-12-12: a solo player can crew
-- up with someone they meet before day 100). New people still can't join a run that already started: everyone at
-- sea here sailed in this server's run.
local function canCrewHere(a: Player, b: Player): (boolean, string?)
	if onDock(a) ~= onDock(b) then
		return false, "not together"
	end
	if not onDock(a) then
		local before = Config.CREW_INVITES.InviteBeforeDay
		local dayA, dayB = a:GetAttribute("RunDay"), b:GetAttribute("RunDay")
		if typeof(dayA) ~= "number" or typeof(dayB) ~= "number" or dayA >= before or dayB >= before then
			return false, "too late"
		end
		if a:GetAttribute("Downed") ~= nil or b:GetAttribute("Downed") ~= nil then
			return false, "not now"
		end
	end
	return true, nil
end

local function isSolo(p: Player): boolean
	local crew = crewOf[p]
	return crew ~= nil and #crew.Members <= 1
end

local function openInvitesFrom(player: Player): number
	local n, now = 0, os.clock()
	for _, fromInviter in invites do
		local expires = fromInviter[player]
		if expires and expires >= now then
			n += 1
		end
	end
	return n
end

local function invite(player: Player, target: Player?): (boolean, string?)
	if not target or target == player or target.Parent ~= Players then
		return false, "bad player"
	end
	local here, why = canCrewHere(player, target)
	if not here then
		return false, why
	end
	if CrewService.AreCrewmates(player, target) then
		return false, "already in crew"
	end
	if not isSolo(target) then
		return false, "has a crew"
	end
	local crew = crewOf[player]
	if not crew or isFull(crew) then
		return false, "crew full"
	end
	local now = os.clock()
	local pending = invites[target]
	local open = if pending then pending[player] else nil
	if open and open >= now then
		return false, "already invited" -- one open invite per pair
	end
	local sent = lastPairInvite[player]
	if sent and sent[target] and now - sent[target] < Config.CREW_INVITES.PairCooldown then
		return false, "too fast"
	end
	if openInvitesFrom(player) >= Config.CREW_INVITES.MaxPending then
		return false, "too many"
	end
	if not pending then
		pending = {}
		invites[target] = pending
	end
	pending[player] = now + Config.CREW_INVITE_SECONDS
	if not sent then
		sent = {}
		lastPairInvite[player] = sent
	end
	sent[target] = now
	requestEvent:FireClient(target, "Invited", player.UserId)
	return true, nil
end

-- Every Roblox friend in your dome right now, not yet in your crew (the dome prompt's "Invite all").
local function inviteFriends(player: Player, _target: Player?): (boolean, string?)
	local boat = player:GetAttribute("LobbyBoat")
	if boat == nil or not onDock(player) then
		return false, "not in a dome"
	end
	local sentAny = false
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("LobbyBoat") == boat and CrewService.AreFriends(player, other) == true then
			if invite(player, other) then
				sentAny = true
			end
		end
	end
	return sentAny, if sentAny then nil else "no friends here"
end

local function accept(player: Player, inviter: Player?): (boolean, string?)
	local pending = invites[player]
	local expires = if inviter and pending then pending[inviter] else nil
	if not inviter or not pending or not expires then
		return false, "no invite"
	end
	pending[inviter] = nil
	if os.clock() > expires then
		return false, "invite expired"
	end
	if inviter.Parent ~= Players then
		return false, "bad player"
	end
	local here, why = canCrewHere(player, inviter)
	if not here then
		return false, why
	end
	if not isSolo(player) then
		return false, "has a crew" -- leave your crew first
	end
	local ok, reason = CrewService.Join(player, inviter)
	if ok then
		clearInvitesOf(player) -- one crew at a time: other open invites to you are gone
		-- Both said yes: everyone sees the cheer on both of them (CrewCheer.client), on the Dock or at sea.
		requestEvent:FireAllClients("Crewed", inviter.UserId, player.UserId)
		if not onDock(player) then
			local module = script.Parent:FindFirstChild("ShipsLogService")
			local ShipsLog = if module and module:IsA("ModuleScript") then require(module) :: any else nil
			if ShipsLog and typeof(ShipsLog.AddEntry) == "function" then
				for _, member in CrewService.GetMembers(player) do
					ShipsLog.AddEntry(member, `{player.DisplayName} joined the crew.`)
				end
			end
		end
	end
	return ok, reason
end

local function decline(player: Player, inviter: Player?): (boolean, string?)
	local pending = invites[player]
	if not inviter or not pending or not pending[inviter] then
		return false, "no invite"
	end
	pending[inviter] = nil
	requestEvent:FireClient(inviter, "Declined", player.UserId)
	return true, nil
end

local function leave(player: Player, _target: Player?): (boolean, string?)
	local crew = crewOf[player]
	if not crew or #crew.Members <= 1 then
		return false, "not in a crew"
	end
	CrewService.Leave(player)
	return true, nil
end

local function kick(player: Player, target: Player?): (boolean, string?)
	local crew = crewOf[player]
	if not crew or crew.Leader ~= player then
		return false, "not the leader"
	end
	if not target or target == player or crewOf[target] ~= crew then
		return false, "bad player"
	end
	CrewService.Leave(target)
	return true, nil
end

local ACTIONS: { [string]: (Player, Player?) -> (boolean, string?) } = {
	Invite = invite,
	Accept = accept,
	Decline = decline,
	Leave = leave,
	Kick = kick,
	InviteFriends = inviteFriends,
}

local function onRequest(player: Player, action: any, targetUserId: any)
	local handler = if typeof(action) == "string" then ACTIONS[action] else nil
	if not handler then
		return -- not a real action: ignore without a reply
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Config.CREW_REQUEST_COOLDOWN then
		requestEvent:FireClient(player, action, false, "too fast")
		return
	end
	lastRequest[player] = now
	requestEvent:FireClient(player, action, handler(player, targetFrom(targetUserId)))
end

local function onPlayerAdded(player: Player)
	if crewOf[player] then
		return -- PlayerAdded and the Start() loop can both see a new player
	end
	makeSoloCrew(player)
	local seat = seats[player.UserId]
	if seat then
		local crew = seat.Crew
		-- Still a living crew (someone left in it, its leader still leads it) and still in time.
		if seat.Until >= os.clock() and #crew.Members > 0 and crewOf[crew.Leader] == crew then
			if CrewService.Join(player, crew.Leader) then
				rejoinedEvent:Fire(player, crew.Leader)
			end
		end
		seats[player.UserId] = nil
	end
	player.CharacterAdded:Connect(function()
		-- Respawn on the crew's raft. Waits so RaftService's own move to the player's raft runs first.
		task.wait(Config.CREW_RESPAWN_MOVE_DELAY)
		local crew = crewOf[player]
		if crew and crew.Leader ~= player then
			moveOntoCrewRaft(player)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	-- The resume snapshot checks the crew: take it before this player leaves the crew (handler order is not guaranteed).
	pcall(function()
		(require(script.Parent:WaitForChild("SaveService")) :: any).TakeResume(player)
	end)
	local crew = crewOf[player]
	if crew and #crew.Members > 1 and Config.REJOIN_SEAT_SECONDS > 0 then
		seats[player.UserId] = { Crew = crew, Until = os.clock() + Config.REJOIN_SEAT_SECONDS }
	end
	removeFromCrew(player)
	clearInvitesOf(player)
	lastRequest[player] = nil
	lastPairInvite[player] = nil
	for _, sent in lastPairInvite do
		sent[player] = nil
	end
end

function CrewService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "CrewRequest"
	requestEvent.Parent = remotes
end

function CrewService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return CrewService
