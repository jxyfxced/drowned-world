--!strict
-- B-AI ("Show off" row: Pearl-bought flags). Each Flagpole has a "Buy flag" prompt (RaftService). This only changes
-- what THIS player sees on it: the next Pearl flag and its price, "Need N Pearls" when short, hidden when all are
-- owned. Reads the player attributes Pearls and FlagsBought (SaveService). The server decides every buy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local prompts: { [ProximityPrompt]: boolean } = {}

local function nextFlag(): ({ Name: string, Price: number? }?)
	local owned = player:GetAttribute("FlagsBought")
	local n = if typeof(owned) == "number" then owned else 0
	local k = 0
	for _, d in Config.RAFT_FLAG.Designs do
		if d.Price then
			k += 1
			if k == n + 1 then
				return d
			end
		end
	end
	return nil
end

local function refresh(prompt: ProximityPrompt)
	local d = nextFlag()
	if not d then
		prompt.Enabled = false
		return
	end
	prompt.Enabled = true
	local price = d.Price :: number
	local pearls = player:GetAttribute("Pearls")
	local have = if typeof(pearls) == "number" then pearls else 0
	prompt.ObjectText = `{d.Name} flag · {price} Pearls`
	prompt.ActionText = if have >= price then "Buy flag" else `Need {price - have} more Pearls`
end

local function refreshAll()
	for prompt in prompts do
		if prompt.Parent then
			refresh(prompt)
		else
			prompts[prompt] = nil
		end
	end
end

local function watch(inst: Instance)
	if inst:IsA("ProximityPrompt") and inst.Name == "BuyFlagPrompt" then
		prompts[inst] = true
		refresh(inst)
	end
end

for _, inst in workspace:GetDescendants() do
	watch(inst)
end
workspace.DescendantAdded:Connect(watch)
workspace.DescendantRemoving:Connect(function(inst)
	if inst:IsA("ProximityPrompt") then
		prompts[inst] = nil
	end
end)
player:GetAttributeChangedSignal("Pearls"):Connect(refreshAll)
player:GetAttributeChangedSignal("FlagsBought"):Connect(refreshAll)
