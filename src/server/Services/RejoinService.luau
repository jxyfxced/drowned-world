--!strict
-- Rejoin your run after a disconnect (docs/tasks.md, brother A asked).
--
-- Same server: CrewService holds a dropped crewmate's seat for Config.REJOIN_SEAT_SECONDS and puts them straight
-- back into their crew when they come back (CrewService.Rejoined). This service adds:
--   * hunger and thirst come back as they were when the player dropped (a respawn would fill them);
--   * pocket items come back too (every server is a fresh run, so items are not in the save any more);
--   * a "Welcome back" message to the player and a green feed line for the crew;
--   * other servers: the held seat is written to a MemoryStore sorted map ("u_<UserId>" -> the crew's server
--     JobId), so when Roblox puts the player in a different server, that server offers "Rejoin your crew?" and
--     teleports them to the crew's server on Yes. The save (SaveService/ProfileStore) follows them there.
-- The day and raft come back with the crew (CrewService/SaveService follow the leader); treasures come from
-- the save. A cross-server rejoin brings back the crew, day and raft, but not pocket items or meters.
--
-- Remotes.Rejoin (RemoteEvent):
--   server -> client: ("Back", leaderName)  you are back on your crew's raft
--                     ("Offer", secondsLeft) your crew is still sailing in another server: rejoin?
--                     ("Failed", reason)      the teleport could not start (crew's server closed, etc.)
--                     ("CrewBack", name)      to crewmates: name is back
--   client -> server: ("Accept") or ("Decline") an offer. The server only acts on an offer it made itself and
--                     that has not run out; anything else is ignored.
--
-- Server API: none needed by other services.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CrewService = require(script.Parent:WaitForChild("CrewService")) :: any
local InventoryService = require(script.Parent:WaitForChild("InventoryService")) :: any

type Meters = { Hunger: number, Thirst: number, Items: { [string]: number }, Until: number }
type Offer = { JobId: string, Until: number }

local RejoinService = {}

local remote: RemoteEvent
local meters: { [number]: Meters } = {} -- UserId -> hunger/thirst when they dropped
local offers: { [Player]: Offer } = {}
local lastRequest: { [Player]: number } = {}
local published: { [number]: boolean } = {} -- seats this server wrote to the MemoryStore
local seatMap: any = nil

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- Cross-server needs a real server (JobId) and MemoryStore; Studio playtests skip it.
local function crossServerOn(): boolean
	return Config.REJOIN_CROSS_SERVER and game.JobId ~= "" and not RunService:IsStudio() and seatMap ~= nil
end

local function publishSeat(userId: number)
	local crewId, secondsLeft = CrewService.GetSeat(userId)
	if not crewId or not secondsLeft or not crossServerOn() then
		return
	end
	local ok, err = pcall(function()
		seatMap:SetAsync(keyOf(userId), { JobId = game.JobId, CrewId = crewId }, math.max(1, math.floor(secondsLeft)))
	end)
	if ok then
		published[userId] = true
	else
		warn("[RejoinService] could not save seat:", err)
	end
end

local function forgetSeat(userId: number)
	if not published[userId] then
		return
	end
	published[userId] = nil
	task.spawn(function()
		pcall(function()
			seatMap:RemoveAsync(keyOf(userId))
		end)
	end)
end

local function restoreMeters(player: Player)
	local saved = meters[player.UserId]
	meters[player.UserId] = nil
	if not saved or saved.Until < os.clock() then
		return
	end
	-- SurvivalService fills the meters when the character spawns; put the old values back after that.
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	task.wait(Config.REJOIN_RESTORE_DELAY)
	if player.Parent then
		player:SetAttribute("Hunger", math.clamp(saved.Hunger, 0, Config.MAX_HUNGER))
		player:SetAttribute("Thirst", math.clamp(saved.Thirst, 0, Config.MAX_THIRST))
		InventoryService.SetAll(player, saved.Items) -- SetAll checks every name and amount
	end
end

local function onRejoined(player: Player, leader: Player)
	forgetSeat(player.UserId)
	remote:FireClient(player, "Back", leader.DisplayName)
	for _, member in CrewService.GetMembers(player) do
		if member ~= player then
			remote:FireClient(member, "CrewBack", player.DisplayName)
		end
	end
	restoreMeters(player)
end

-- A player who joins this server while their crew still sails in another one gets an offer.
local function checkOtherServer(player: Player)
	if not crossServerOn() or player:GetAttribute("CrewId") == nil then
		return
	end
	local ok, record = pcall(function()
		return seatMap:GetAsync(keyOf(player.UserId))
	end)
	if not ok or typeof(record) ~= "table" or typeof(record.JobId) ~= "string" or record.JobId == game.JobId then
		return
	end
	if not player.Parent then
		return
	end
	offers[player] = { JobId = record.JobId, Until = os.clock() + Config.REJOIN_SEAT_SECONDS }
	remote:FireClient(player, "Offer", Config.REJOIN_SEAT_SECONDS)
end

local function onRequest(player: Player, action: any)
	if action ~= "Accept" and action ~= "Decline" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Config.REJOIN_REQUEST_COOLDOWN then
		return
	end
	lastRequest[player] = now
	local offer = offers[player]
	offers[player] = nil
	if not offer or offer.Until < now then
		return -- no offer from this server (or it ran out): nothing to do
	end
	if action == "Decline" then
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = offer.JobId
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn("[RejoinService] teleport failed:", err)
		remote:FireClient(player, "Failed", "Your crew's server could not be reached.")
	end
end

local function onPlayerAdded(player: Player)
	-- CrewService (earlier in Main's order) has already put a same-server rejoiner back in their crew.
	if player:GetAttribute("CrewId") == nil then
		player:GetAttributeChangedSignal("CrewId"):Wait()
	end
	local crew = CrewService.GetCrewOf(player)
	if crew and #crew.Members == 1 then
		checkOtherServer(player)
	end
end

local function onPlayerRemoving(player: Player)
	offers[player] = nil
	lastRequest[player] = nil
	local hunger, thirst = player:GetAttribute("Hunger"), player:GetAttribute("Thirst")
	if typeof(hunger) == "number" and typeof(thirst) == "number" then
		local ok, items = pcall(InventoryService.GetAll, player)
		meters[player.UserId] = {
			Hunger = hunger,
			Thirst = thirst,
			Items = if ok and typeof(items) == "table" then items else {},
			Until = os.clock() + Config.REJOIN_SEAT_SECONDS,
		}
	end
	-- CrewService decides the seat in its own PlayerRemoving; read it after.
	task.defer(function()
		if CrewService.GetSeat(player.UserId) == nil then
			meters[player.UserId] = nil
			return
		end
		publishSeat(player.UserId)
	end)
end

function RejoinService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Rejoin"
	remote.Parent = remotes
end

function RejoinService.Start()
	if Config.REJOIN_CROSS_SERVER and not RunService:IsStudio() then
		local ok, map = pcall(function()
			return MemoryStoreService:GetSortedMap(Config.REJOIN_MAP_NAME)
		end)
		seatMap = if ok then map else nil
	end
	remote.OnServerEvent:Connect(onRequest)
	CrewService.Rejoined:Connect(onRejoined)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	-- The crew's server is closing: its seats can't be rejoined any more.
	game:BindToClose(function()
		for userId in published do
			pcall(function()
				seatMap:RemoveAsync(keyOf(userId))
			end)
		end
	end)
end

return RejoinService
