--!strict
-- Run recap card (brother A's kept idea 6, A-AI 2026-12-12). When a crew's run ends (SaveService resetCrew: BACK TO
-- DOCK after the win, the Last City), every member gets a paper card before the day goes back to 1:
-- days lived, fish caught (player attributes RunFish / RunBestFish, FishingService), bosses beaten (the crew raft's
-- Beat_<BossId> attributes) and the best moment. Then this run's counters start again.
-- Remotes.Recap server -> client only: ("Show", { Day, Fish, Bosses, Best }) (Recap.client).
-- Server API: RecapService.Show(captain, members)  -- SaveService calls it; nothing a client sends is used.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local RecapService = {}

local remote: RemoteEvent

function RecapService.Show(captain: Player, members: { Player })
	local raft = RaftService.GetPlayRaft(captain)
	local beaten: { string } = {}
	if raft then
		for name, value in raft:GetAttributes() do
			if value == true and name:sub(1, 5) == "Beat_" then
				local id = name:sub(6)
				table.insert(beaten, (Config.RUN_RECAP.BossNames :: any)[id] or id)
			end
		end
	end
	table.sort(beaten)
	for _, member in members do
		if member.Parent == nil then
			continue
		end
		local day = (member:GetAttribute("RunDay") :: number?) or 1
		local fish = (member:GetAttribute("RunFish") :: number?) or 0
		local bestFish = member:GetAttribute("RunBestFish")
		local best: string
		if day >= Config.TOTAL_DAYS then
			best = "🏙️ Made it to the Last City!"
		elseif #beaten > 0 then
			best = `👑 Beat {beaten[#beaten]}!`
		elseif typeof(bestFish) == "string" then
			best = `🎣 Caught a {bestFish}!`
		else
			best = `🌙 Lived through {math.max(0, day - 1)} nights!`
		end
		remote:FireClient(member, "Show", { Day = day, Fish = fish, Bosses = #beaten, Best = best })
		member:SetAttribute("RunFish", nil)
		member:SetAttribute("RunBestFish", nil)
		member:SetAttribute("RunBestFishRank", nil)
	end
end

function RecapService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Recap"
	remote.Parent = remotes
end

function RecapService.Start() end

return RecapService
