--!strict
-- Rare-find callout (ideas.md #9). When a player catches a rare fish or hooks rare debris, a rarity tag
-- pops over their head for everyone to see, every player gets a one-line feed message, and the finder
-- gets a card on screen (to screenshot and flex). The server decides what is rare; clients only display.
--
-- Rarity of an item = Config.RARE_ITEMS[item] (a name in Config.RARE_RARITIES), else "Common".
-- Only rarities with Rank >= Config.RARE_CALLOUT_MIN_RANK are announced.
--
-- Server -> client: ReplicatedStorage.Remotes.RareFind
--   FireAllClients("Found", finder: Player, item: string, rarity: string, firstTime: boolean)
-- Clients send nothing on this remote; anything they fire is ignored.
--
-- Server API (other services call these):
--   RareFindService.GetRarity(item): (string, number)          -- rarity name + rank (0 = Common)
--   RareFindService.Announce(player, item, firstTime?): boolean -- true if it was rare enough to announce
-- Player attribute "RareFinds" = rare finds this session (for a future stats tab).
-- Over-head tag: BillboardGui "RareFindTag" in the character's Head (made by the server, so it replicates).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

type Rarity = { Rank: number, Color: Color3 }

local RareFindService = {}

local foundEvent: RemoteEvent
local rarities = Config.RARE_RARITIES :: { [string]: Rarity }
local rareItems = Config.RARE_ITEMS :: { [string]: string }
local tagCount: { [Player]: number } = {}

function RareFindService.GetRarity(item: string): (string, number)
	local name = rareItems[item]
	local rarity = name and rarities[name]
	if name and rarity then
		return name, rarity.Rank
	end
	return "Common", 0
end

local function showTag(player: Player, item: string, rarityName: string, color: Color3)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("RareFindTag")
	if old then
		old:Destroy() -- a newer find replaces the old tag instead of stacking
	end

	local tag = Instance.new("BillboardGui")
	tag.Name = "RareFindTag"
	tag.Size = UDim2.fromOffset(220, 56)
	tag.StudsOffset = Vector3.new(0, 3.2, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = Config.RARE_TAG_MAX_DISTANCE
	tag.LightInfluence = 0
	tag:SetAttribute("Item", item)
	tag:SetAttribute("Rarity", rarityName)

	local rarityLabel = Instance.new("TextLabel")
	rarityLabel.Name = "Rarity"
	rarityLabel.BackgroundTransparency = 1
	rarityLabel.Size = UDim2.fromScale(1, 0.45)
	rarityLabel.Font = Enum.Font.GothamBlack
	rarityLabel.TextScaled = true
	rarityLabel.TextColor3 = color
	rarityLabel.TextStrokeTransparency = 0.2
	rarityLabel.Text = `★ {string.upper(rarityName)} ★`
	rarityLabel.Parent = tag

	local itemLabel = Instance.new("TextLabel")
	itemLabel.Name = "Item"
	itemLabel.BackgroundTransparency = 1
	itemLabel.Position = UDim2.fromScale(0, 0.45)
	itemLabel.Size = UDim2.fromScale(1, 0.55)
	itemLabel.Font = Enum.Font.GothamBold
	itemLabel.TextScaled = true
	itemLabel.TextColor3 = Color3.new(1, 1, 1)
	itemLabel.TextStrokeTransparency = 0.2
	itemLabel.Text = item
	itemLabel.Parent = tag

	tag.Parent = head

	tagCount[player] = (tagCount[player] or 0) + 1
	local mine = tagCount[player]
	task.delay(Config.RARE_TAG_SECONDS, function()
		if tagCount[player] == mine and tag.Parent then
			tag:Destroy()
		end
	end)
end

function RareFindService.Announce(player: Player, item: string, firstTime: boolean?): boolean
	if typeof(item) ~= "string" or not player:IsDescendantOf(Players) then
		return false
	end
	local rarityName, rank = RareFindService.GetRarity(item)
	if rank < Config.RARE_CALLOUT_MIN_RANK then
		return false
	end
	local rarity = rarities[rarityName]
	showTag(player, item, rarityName, rarity.Color)
	local before = player:GetAttribute("RareFinds")
	player:SetAttribute("RareFinds", (if typeof(before) == "number" then before else 0) + 1)
	foundEvent:FireAllClients("Found", player, item, rarityName, firstTime == true)
	return true
end

function RareFindService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	foundEvent = Instance.new("RemoteEvent")
	foundEvent.Name = "RareFind"
	foundEvent.Parent = remotes

	for item, name in rareItems do
		if rarities[name] == nil then
			warn(`[RareFindService] RARE_ITEMS.{item} = "{name}" is not in RARE_RARITIES; treated as Common`)
		end
	end
end

-- Studio-only test hook: ServerStorage.RareFindServiceDebug:Invoke("Announce", player, item, firstTime?)
-- or ("Rarity", item). Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "RareFindServiceDebug"
	hook.OnInvoke = function(action: string, a: any, b: any, c: any): any
		if action == "Announce" and typeof(a) == "Instance" and a:IsA("Player") then
			return RareFindService.Announce(a, b, c)
		elseif action == "Rarity" and typeof(a) == "string" then
			local name, rank = RareFindService.GetRarity(a)
			return `{name},{rank}`
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function RareFindService.Start()
	-- Server -> client only. Nothing a client sends here does anything.
	foundEvent.OnServerEvent:Connect(function() end)
	if game:GetService("RunService"):IsStudio() then
		makeStudioDebugHook()
	end
	Players.PlayerRemoving:Connect(function(player)
		tagCount[player] = nil
	end)
end

return RareFindService
