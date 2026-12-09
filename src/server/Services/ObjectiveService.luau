--!strict
-- Objective card + world beam (ideas.md #3). The server owns each player's starter step:
--   Player attribute "ObjectiveStep" = index into Config.OBJECTIVE_STEPS (1..n), 0 = finished / dismissed / past day 3.
-- It watches the step's Player attribute (items, logbook, BenchTier), and when the step is met it pays the step's
-- Reward through InventoryService and moves on. Clients only draw the card and the beam (ObjectiveCard.client.luau).
--
-- Steps already met when the player's save loads (DataLoaded) are skipped without a reward, so rejoining pays nothing.
-- TODO(brother): steps are not saved; a player who spent their planks and rejoins can earn step 1's reward again
-- (1 Plastic, only until day 3). Save "ObjectiveStep" in SaveService if that matters.
--
-- Remotes.Objective:
--   server -> client: FireClient(player, "Done", stepIndex, rewardText)
--   client -> server: FireServer("Dismiss")  -- turn the card off for this player (cooldown, nothing else accepted)
-- Server API:
--   ObjectiveService.GetStep(player): number       -- 0 when off
--   ObjectiveService.Finish(player)                 -- turn it off (e.g. a later tutorial takes over)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

type Step = { Text: string, Attr: string, Need: number, Target: string?, Button: string?, Reward: { [string]: number }? }

local STEPS = Config.OBJECTIVE_STEPS :: { Step }
local LOAD_TIMEOUT = 20 -- seconds: start anyway if no save system ever sets DataLoaded (e.g. Studio without API access)

local ObjectiveService = {}

local remote: RemoteEvent
local ready: { [Player]: boolean } = {}
local lastDismiss: { [Player]: number } = {}

local function progress(player: Player, attr: string): number
	if attr:sub(-1) == "*" then
		local prefix = attr:sub(1, -2)
		local total = 0
		for name, value in player:GetAttributes() do
			if name:sub(1, #prefix) == prefix and typeof(value) == "number" then
				total += value
			end
		end
		return total
	end
	local value = player:GetAttribute(attr)
	return if typeof(value) == "number" then value else 0
end

local function rewardText(reward: { [string]: number }?): string
	if not reward then
		return ""
	end
	local parts = {}
	for item, amount in reward do
		table.insert(parts, `+{amount} {item}`)
	end
	table.sort(parts)
	return table.concat(parts, "  ")
end

function ObjectiveService.GetStep(player: Player): number
	local step = player:GetAttribute("ObjectiveStep")
	return if typeof(step) == "number" then step else 0
end

function ObjectiveService.Finish(player: Player)
	player:SetAttribute("ObjectiveStep", 0)
end

local function evaluate(player: Player)
	if not ready[player] or player.Parent ~= Players then
		return
	end
	local step = ObjectiveService.GetStep(player)
	if step < 1 then
		return
	end
	local day = player:GetAttribute("RunDay")
	if typeof(day) == "number" and day > Config.OBJECTIVE_LAST_DAY then
		ObjectiveService.Finish(player)
		return
	end
	local met = 0
	for i = #STEPS, step, -1 do
		if progress(player, STEPS[i].Attr) >= STEPS[i].Need then
			met = i -- a later step met counts the earlier ones as done
			break
		end
	end
	if met == 0 then
		return
	end
	-- Move on first, then pay, so the reward's own attribute change can't pay twice.
	player:SetAttribute("ObjectiveStep", if met >= #STEPS then 0 else met + 1)
	for i = step, met do
		local reward = STEPS[i].Reward
		if reward then
			for item, amount in reward do
				InventoryService.Add(player, item, amount)
			end
		end
		remote:FireClient(player, "Done", i, rewardText(reward))
	end
end

-- First look once the save is in: skip (no reward) whatever is already met, or end it if past day 3.
local function begin(player: Player)
	if ready[player] or player.Parent ~= Players then
		return
	end
	local day = player:GetAttribute("RunDay")
	local step = 1
	local saved = player:GetAttribute("ObjectiveStep") -- set by SaveService from the save, before DataLoaded
	if typeof(saved) == "number" and saved >= 0 and saved <= #STEPS and saved % 1 == 0 then
		step = saved
	elseif typeof(day) == "number" and day > Config.OBJECTIVE_LAST_DAY then
		step = 0
	else
		for i = #STEPS, 1, -1 do
			if progress(player, STEPS[i].Attr) >= STEPS[i].Need then
				step = if i >= #STEPS then 0 else i + 1
				break
			end
		end
	end
	player:SetAttribute("ObjectiveStep", step)
	ready[player] = true
end

local function onPlayerAdded(player: Player)
	player.AttributeChanged:Connect(function(name)
		if name == "DataLoaded" and player:GetAttribute("DataLoaded") == true then
			begin(player)
		elseif name ~= "ObjectiveStep" then
			evaluate(player)
		end
	end)
	if player:GetAttribute("DataLoaded") == true then
		begin(player)
	else
		task.delay(LOAD_TIMEOUT, begin, player)
	end
end

function ObjectiveService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Objective"
	remote.Parent = remotes
end

function ObjectiveService.Start()
	remote.OnServerEvent:Connect(function(player: Player, action: any)
		if action ~= "Dismiss" then
			return
		end
		local now = os.clock()
		if now - (lastDismiss[player] or -math.huge) < Config.OBJECTIVE_DISMISS_COOLDOWN then
			return
		end
		lastDismiss[player] = now
		if ready[player] then
			ObjectiveService.Finish(player)
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
		lastDismiss[player] = nil
	end)
end

return ObjectiveService
