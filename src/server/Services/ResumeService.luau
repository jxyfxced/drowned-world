--!strict
-- Come back to your run (brother A 2026-12-09: "raft don't save" -> "only if you come back in time, which activates the
-- rejoin pop-up"). Every server is still a fresh run, but when you leave a run and nobody of your crew stays in that
-- server (so it closes with you), a snapshot of the run goes into your save (SaveService asks for it as you leave):
-- the day, the raft pieces, the raft's state (fire level, stores, found places, which missing people were met and
-- where the others wait), your pocket items, your sack, hunger and thirst.
-- Join again within Config.RESUME_SECONDS and the Dock shows "Your raft is waiting! Day N" with Rejoin / New run.
--   Rejoin: your raft is rebuilt here, the day and items come back and you go straight onto it (no opening movie).
--   New run, or too late: the snapshot is thrown away.
-- A crew still sailing in another server is RejoinService's own offer ("Your crew is still sailing!"); this one only
-- shows when there is no crew seat to go back to.
--
-- Remotes.Resume (RemoteEvent):
--   server -> client: ("Offer", day, secondsLeft) | ("Done", day)
--   client -> server: ("Yes") | ("No"). Acted on only while this server's own offer is open, once, with a cooldown.
-- Server API: ResumeService.Snapshot(player): Snapshot? (SaveService, while the player leaves).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

type Piece = { x: number, z: number, t: string, h: number?, a: string?, d: number?, f: number?, l: string?, m: string? } -- l torch, m board-built machine
export type Snapshot = {
	At: number, -- os.time() when you left
	Day: number,
	Harbor: number,
	StoryAct: number,
	Pieces: { Piece },
	Ups: { any }?, -- upper floors (RaftService.GetUpperLayout); nil in old saves
	Raft: { [string]: any }, -- raft attributes (string/number/boolean)
	Missing: string?, -- "Name:Place,..." (CampService.Rebuild)
	Helpers: { [string]: { Level: number, Box: number } }?, -- saved helpers' level and supply box (HelperJobService)
	Items: { [string]: number },
	Sack: { { item: string, amount: number } }?, -- what was in the sack (CarryService), last in = last
	Hunger: number,
	Thirst: number,
}

local ResumeService = {}

-- The saved helpers standing on this raft (workspace.Camps crew models, attributes Crew / RaftName).
local function helpersOn(raft: Model): { Model }
	local out = {}
	local folder = workspace:FindFirstChild("Camps")
	for _, crew in if folder then folder:GetChildren() else {} do
		if crew:IsA("Model") and crew:GetAttribute("RaftName") == raft.Name and typeof(crew:GetAttribute("Crew")) == "string" then
			table.insert(out, crew)
		end
	end
	return out
end

local remote: RemoteEvent
local offers: { [Player]: number } = {} -- player -> os.clock() until which the offer is open
local lastRequest: { [Player]: number } = {}

-- Raft attributes that belong to this server's raft, not to the run.
local KEEP_OUT: { [string]: boolean } = { OwnerUserId = true, OriginX = true, OriginY = true, OriginZ = true, TownX = true, TownZ = true, Missing = true }

local function service(name: string): any
	local module = script.Parent:FindFirstChild(name)
	return if module and module:IsA("ModuleScript") then require(module) :: any else nil
end

local function isCount(v: any): boolean
	return typeof(v) == "number" and v == v and v >= 0 and v < 1e9 and math.floor(v) == v
end

-- Is this snapshot something we can use? (It comes from a save: old, broken or edited data is possible.)
local function valid(s: any): boolean
	return typeof(s) == "table"
		and typeof(s.At) == "number"
		and s.At == s.At
		and s.At <= os.time() + 60 -- os.time() is ~1.8e9: bigger than isCount's limit
		and isCount(s.Day)
		and s.Day >= 1
		and s.Day <= Config.TOTAL_DAYS
		and typeof(s.Pieces) == "table"
		and os.time() - s.At <= Config.RESUME_SECONDS
end

-- Called by SaveService while the player leaves (before the raft and crew are taken apart).
function ResumeService.Snapshot(player: Player): Snapshot?
	if player:GetAttribute("InLobby") == true or player:GetAttribute("DataLoaded") ~= true then
		return nil -- not in a run
	end
	local Crew = service("CrewService")
	if Crew then
		for _, member in Crew.GetMembers(player) do
			if member ~= player and member.Parent == Players then
				return nil -- the crew sails on here: RejoinService holds your seat
			end
		end
	end
	local Raft = service("RaftService")
	local raft = Raft and Raft.GetPlayRaft(player)
	if not raft then
		return nil
	end
	local pieces: { Piece } = {}
	for _, child in raft:GetChildren() do
		local x, z, t = child:GetAttribute("GridX"), child:GetAttribute("GridZ"), child:GetAttribute("PieceType")
		if child:IsA("BasePart") and typeof(x) == "number" and typeof(z) == "number" and typeof(t) == "string" then
			local h = child:GetAttribute("Health")
			local a, d, f = child:GetAttribute("Addon"), child:GetAttribute("StairDir"), child:GetAttribute("FlagDesign")
			local l, m = child:GetAttribute("Torch"), child:GetAttribute("Machine")
			table.insert(pieces, { x = x, z = z, t = t, h = if typeof(h) == "number" then h else nil,
				a = if typeof(a) == "string" then a else nil, d = if typeof(d) == "number" then d else nil,
				f = if typeof(f) == "number" then f else nil, l = if typeof(l) == "string" then l else nil,
				-- a machine item placed as an add-on comes back with its "Addon"; only board-built ones go here
				m = if typeof(m) == "string" and child:GetAttribute("MachineAddon") ~= true then m else nil })
		end
	end
	local state: { [string]: any } = {}
	for name, value in raft:GetAttributes() do
		local kind = typeof(value)
		if not KEEP_OUT[name] and (kind == "string" or kind == "number" or kind == "boolean") then
			state[name] = value
		end
	end
	local Inventory = service("InventoryService")
	local ok, items = pcall(function()
		return Inventory.GetAll(player)
	end)
	local Carry = service("CarryService")
	local sackOk, sack = pcall(function()
		return Carry.GetSack(player)
	end)
	local missing = raft:GetAttribute("Missing")
	-- Helpers' level and supply box (brother A's list 2026-12-11: "helpers forget their level on rejoin").
	local helpers: { [string]: { Level: number, Box: number } } = {}
	for _, crew in helpersOn(raft) do
		local lv, bx = crew:GetAttribute("Level"), crew:GetAttribute("Box")
		helpers[crew:GetAttribute("Crew") :: string] = {
			Level = if typeof(lv) == "number" then lv else 1,
			Box = if typeof(bx) == "number" then bx else 0,
		}
	end
	local function num(name: string, default: number): number
		local v = player:GetAttribute(name)
		return if typeof(v) == "number" and v == v then v else default
	end
	return {
		At = os.time(),
		Day = math.clamp(math.floor(num("RunDay", 1)), 1, Config.TOTAL_DAYS),
		Harbor = math.max(0, math.floor(num("LastHarborDay", 0))),
		StoryAct = math.max(0, math.floor(num("StoryAct", 0))),
		Pieces = pieces,
		Ups = (function()
			local ups = Raft.GetUpperLayout(raft)
			return if #ups > 0 then ups else nil
		end)(),
		Raft = state,
		Missing = if typeof(missing) == "string" then missing else nil,
		Helpers = if next(helpers) then helpers else nil,
		Items = if ok and typeof(items) == "table" then table.clone(items) else {},
		Sack = if sackOk and typeof(sack) == "table" and #sack > 0 then sack else nil,
		Hunger = num("Hunger", Config.MAX_HUNGER),
		Thirst = num("Thirst", Config.MAX_THIRST),
	}
end

-- Rebuild the run here and put the player on it.
local function restore(player: Player, s: Snapshot)
	local Save = service("SaveService")
	local Raft = service("RaftService")
	Save.SetRun(player, s.Day, s.Harbor)
	player:SetAttribute("StoryAct", math.max(1, s.StoryAct)) -- no opening movie for a run you already started
	-- Items first: LoadLayout hands back add-ons that no longer fit, and SetAll would wipe them.
	if typeof(s.Items) == "table" then
		-- The Water Cannon is gone (boss 2026-12-14): an old resume's cannon comes back as a Deck Pump Hose (a/city-defense,
		-- the raft's water defense; InventoryService.SetAll also maps it through Config.ITEM_RENAMED).
		local items = table.clone(s.Items)
		if typeof(items.WaterCannon) == "number" and items.WaterCannon >= 1 then
			items.DeckPump = math.max(1, if typeof(items.DeckPump) == "number" then items.DeckPump else 0)
			items.WaterCannon = nil
		end
		pcall(service("InventoryService").SetAll, player, items) -- SetAll checks every name and amount
	end
	local layout = {}
	for _, p in s.Pieces do
		if typeof(p) == "table" then
			table.insert(layout, { x = p.x, z = p.z, pieceType = p.t, health = p.h, addon = p.a, flag = p.f, dir = p.d })
		end
	end
	Raft.LoadLayout(player, layout, s.Ups)
	local raft = Raft.GetRaftOf(player)
	if raft then
		-- Torches and board-built machines are piece attributes, not part of the layout: put them back too.
		local Machine = service("MachineService")
		for _, p in s.Pieces do
			if typeof(p) == "table" and (typeof(p.l) == "string" or typeof(p.m) == "string") then
				for _, child in raft:GetChildren() do
					if child:IsA("BasePart") and child:GetAttribute("GridX") == p.x and child:GetAttribute("GridZ") == p.z then
						if typeof(p.l) == "string" and Config.TORCH_KINDS[p.l] and child:GetAttribute("Torch") == nil then
							child:SetAttribute("Torch", p.l)
						end
						if typeof(p.m) == "string" and Machine and Machine.Restore then
							pcall(Machine.Restore, child, p.m)
						end
						break
					end
				end
			end
		end
		local function applyRaft()
			if typeof(s.Raft) ~= "table" or raft.Parent == nil then
				return
			end
			for name, value in s.Raft do
				local kind = typeof(value)
				if typeof(name) == "string" and not KEEP_OUT[name] and #name <= 100 and string.match(name, "^[%w_]+$")
					and (kind == "string" or kind == "number" or kind == "boolean") then
					raft:SetAttribute(name, value)
				end
			end
		end
		applyRaft()
		-- SupplyBenchService sets up a new core one step later (task.defer) and starts the fire and store over:
		-- put the saved values back after it.
		task.delay(0.3, applyRaft)
		local Camp = service("CampService")
		if typeof(s.Missing) == "string" and Camp and Camp.Rebuild then
			pcall(Camp.Rebuild, raft, s.Missing)
		end
		-- Their level and box come back too (checked: a known level, a box that fits it).
		local jobs = (Config :: any).HELPER_JOBS
		if typeof(s.Helpers) == "table" and jobs then
			for _, crew in helpersOn(raft) do
				local saved = (s.Helpers :: any)[crew:GetAttribute("Crew")]
				if typeof(saved) == "table" and typeof(saved.Level) == "number" and saved.Level == saved.Level
					and typeof(saved.Box) == "number" and saved.Box == saved.Box then
					local lv = math.clamp(math.floor(saved.Level), 1, jobs.Levels)
					crew:SetAttribute("Level", lv)
					crew:SetAttribute("BoxMax", jobs.Box[lv])
					crew:SetAttribute("Box", math.clamp(math.floor(saved.Box), 0, jobs.Box[lv]))
				end
			end
		end
	end
	if typeof(s.Sack) == "table" then
		pcall(service("CarryService").SetSack, player, s.Sack) -- SetSack checks every entry and the size
	end
	player:SetAttribute("LobbyBoat", nil)
	player:SetAttribute("InLobby", false)
	Raft.MoveOntoRaft(player)
	task.delay(Config.REJOIN_RESTORE_DELAY + 0.5, function()
		if player.Parent == Players then
			if typeof(s.Hunger) == "number" then
				player:SetAttribute("Hunger", math.clamp(s.Hunger, 0, Config.MAX_HUNGER))
			end
			if typeof(s.Thirst) == "number" then
				player:SetAttribute("Thirst", math.clamp(s.Thirst, 0, Config.MAX_THIRST))
			end
		end
	end)
	remote:FireClient(player, "Done", s.Day)
end

local function onRequest(player: Player, action: any)
	if action ~= "Yes" and action ~= "No" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < 1 then
		return
	end
	lastRequest[player] = now
	local open = offers[player]
	offers[player] = nil
	if not open or open < now or player:GetAttribute("InLobby") ~= true then
		return -- no open offer from this server
	end
	local Save = service("SaveService")
	local s = Save.GetResume(player)
	Save.ClearResume(player) -- used or refused: either way it is gone
	if action == "Yes" and valid(s) then
		restore(player, s)
	end
end

-- On the Dock with a fresh enough snapshot and no crew to go back to: offer it.
local function check(player: Player)
	if player:GetAttribute("DataLoaded") ~= true or player:GetAttribute("InLobby") ~= true or offers[player] then
		return
	end
	local Save = service("SaveService")
	local s = Save.GetResume(player)
	if s == nil then
		return
	end
	if not valid(s) then
		Save.ClearResume(player) -- too late (or broken): a new run
		return
	end
	local secondsLeft = math.max(5, Config.RESUME_SECONDS - (os.time() - s.At))
	offers[player] = os.clock() + secondsLeft
	remote:FireClient(player, "Offer", s.Day, secondsLeft)
end

local function onPlayerAdded(player: Player)
	player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
		task.delay(Config.RESUME_OFFER_DELAY, check, player)
	end)
	task.delay(Config.RESUME_OFFER_DELAY, check, player)
end

function ResumeService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Resume"
	remote.Parent = remotes
end

function ResumeService.Start()
	remote.OnServerEvent:Connect(onRequest)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		offers[player] = nil
		lastRequest[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return ResumeService
