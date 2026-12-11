--!strict
-- TrophyService (B-AI, tasks "Show off" row: boss trophy on the raft). Config.BOSS_TROPHY.
--
-- Watches each crew raft's run goal attributes Beat_<BossId> (set by BossService / HoodBossService when the crew wins).
-- The first time one turns on in a run, the boss's trophy item goes into the bag of the raft's owner (or the first
-- crewmate with room) and the crew gets a Ship's Log line; the raft remembers it with attribute Trophy_<BossId>.
-- The trophy is placed on a floor from the backpack's 🔨 Place like a decoration (RaftService FLOOR_ADDONS, Trophy =
-- true; look in TrophyLook). When Beat_ goes away (a new run) Trophy_ is cleared, so the next win gives a new one.
-- A placed trophy's gold stars follow the raft's Stars_<BossId> (★★/★★★ rematch wins, BossService).
--
-- No remotes: the server gives the item; placing it goes through RaftService's checked "Addon" request.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local TrophyLook = require(Shared:WaitForChild("TrophyLook"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService")) :: any
local InventoryService = require(Services:WaitForChild("InventoryService")) :: any
local ShipsLogService = require(Services:WaitForChild("ShipsLogService")) :: any

local TrophyService = {}

-- The raft's players: owner first (raft "Raft_<UserId>"), then the rest of the crew on it.
local function crewOf(raft: Model): { Player }
	local list: { Player } = {}
	local ownerId = tonumber(string.match(raft.Name, "^Raft_(%d+)$") or "")
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			if p.UserId == ownerId then
				table.insert(list, 1, p)
			else
				table.insert(list, p)
			end
		end
	end
	return list
end

local function refreshStars(raft: Model, item: string, stars: number)
	local want = math.clamp(stars, 1, 3)
	for _, piece in raft:GetChildren() do
		if piece:GetAttribute("Addon") == item then
			local folder = piece:FindFirstChild("AddonParts")
			if folder then
				local have = 0
				for _, c in folder:GetChildren() do
					if c.Name == "TrophyStar" then
						have += 1
					end
				end
				if have ~= want * 2 then -- a star is 2 parts
					TrophyLook.SetStars(folder, want)
				end
			end
		end
	end
end

local function checkRaft(raft: Model)
	local cfg = Config.BOSS_TROPHY
	for bossId, t in cfg.Bosses do
		local beat = raft:GetAttribute("Beat_" .. bossId) == true
		local given = raft:GetAttribute("Trophy_" .. bossId) == true
		if not beat then
			if given then
				raft:SetAttribute("Trophy_" .. bossId, nil) -- new run: the next win gives a new trophy
			end
		elseif not given then
			local crew = crewOf(raft)
			for _, p in crew do
				-- HasRoom first: Add on a full bag would flash "Bag full!" every tick
				if InventoryService.HasRoom(p, t.Item) and InventoryService.Add(p, t.Item, 1) >= 1 then
					raft:SetAttribute("Trophy_" .. bossId, true)
					for _, q in crew do
						ShipsLogService.AddEntry(q, string.format(cfg.Log, t.Name))
					end
					break
				end
			end -- every bag full (or nobody aboard): try again next tick
		end
		local stars = raft:GetAttribute("Stars_" .. bossId)
		if typeof(stars) == "number" and stars > 1 then
			refreshStars(raft, t.Item, stars)
		end
	end
end

function TrophyService.Init() end

function TrophyService.Start()
	task.spawn(function()
		while true do
			task.wait(Config.BOSS_TROPHY.Tick)
			local seen: { [Model]: boolean } = {}
			for _, p in Players:GetPlayers() do
				local raft = RaftService.GetPlayRaft(p)
				if raft and not seen[raft] and raft.Parent then
					seen[raft] = true
					local ok, err = pcall(checkRaft, raft)
					if not ok then
						warn("[TrophyService]", err)
					end
				end
			end
		end
	end)
end

return TrophyService
