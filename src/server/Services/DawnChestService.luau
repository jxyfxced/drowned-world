--!strict
-- Dawn chest (tasks.md row 73 extra 5, AI-picked): every night a crew survives, a small chest pops up on its deck
-- at dawn. Whoever opens it gives everyone on that raft Config.DAWN_CHEST.Coins × the day multiplier and one useful
-- thing rolled from Extras (bigger later in the run, like the dawn Pearls).
--
-- The server decides everything: dawn = workspace attribute IsNight going true -> false (DayCycleService). The chest
-- is a server Part ("DawnChest") in workspace.DawnChests with a ProximityPrompt. Opening checks the chest is still
-- there, the opener plays on its raft (RaftService.GetPlayRaft) and stands within reach. One chest per raft: an old
-- unopened one is replaced. Unopened chests sink after Seconds.
--
-- Server API:
--   DawnChestService.Drop(raft): boolean -- a chest right now (tests); false if the raft is gone
-- In Studio only: ServerStorage.DawnChestDebug (BindableFunction) ("Drop", player?) / ("Open", player) -> boolean.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))

local DawnChestService = {}

local D = Config.DAWN_CHEST
local folder: Folder
local chestOf: { [Model]: BasePart } = {} -- raft -> its unopened chest
local raftOf: { [BasePart]: Model } = {}
local rng = Random.new()

-- The raft a player plays on, only while at sea (players in the lobby don't count).
local function seaRaft(player: Player): Model?
	if player:GetAttribute("InLobby") == true then
		return nil
	end
	return RaftService.GetPlayRaft(player)
end

local function playersOn(raft: Model): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if seaRaft(player) == raft then
			table.insert(list, player)
		end
	end
	return list
end

local function multiplierFor(raft: Model): number
	local day = 1
	for _, player in playersOn(raft) do
		local d = player:GetAttribute("RunDay")
		if typeof(d) == "number" and d > day then
			day = d
		end
	end
	return math.clamp(math.floor(day / D.MultEveryDays) + 1, 1, D.MultMax)
end

local function rollExtra(): (string, number)
	local total = 0
	for _, e in D.Extras do
		total += e.Weight
	end
	local pick = rng:NextNumber(0, total)
	for _, e in D.Extras do
		pick -= e.Weight
		if pick <= 0 then
			return e.Item, e.Amount
		end
	end
	local last = D.Extras[#D.Extras]
	return last.Item, last.Amount
end

-- A spot on the deck near the core: ray down onto the raft, else just above deck height.
local function deckSpot(raft: Model): Vector3
	local core = Vector3.new(
		(raft:GetAttribute("OriginX") :: number?) or 0,
		(raft:GetAttribute("OriginY") :: number?) or Config.RAFT_DECK_Y,
		(raft:GetAttribute("OriginZ") :: number?) or 0
	)
	local angle = rng:NextNumber(0, 2 * math.pi)
	local at = core + Vector3.new(math.cos(angle), 0, math.sin(angle)) * D.Offset
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { raft }
	local hit = workspace:Raycast(at + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), params)
	if hit then
		return hit.Position + Vector3.new(0, D.Size.Y / 2, 0)
	end
	return Vector3.new(at.X, core.Y + 0.5 + D.Size.Y / 2, at.Z)
end

local function remove(chest: BasePart)
	local raft = raftOf[chest]
	raftOf[chest] = nil
	if raft and chestOf[raft] == chest then
		chestOf[raft] = nil
	end
	if chest.Parent then
		chest:Destroy()
	end
end

-- Opening. Server checks: still there, the opener plays on its raft and is really next to it.
local function open(player: Player, chest: BasePart): boolean
	local raft = raftOf[chest]
	if not raft or not chest.Parent or seaRaft(player) ~= raft then
		return false
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - chest.Position).Magnitude > D.Reach + 4 then
		return false
	end
	local mult = multiplierFor(raft)
	local coins = D.Coins * mult
	local item, amount = rollExtra()
	amount = math.min(amount * mult, D.MaxExtra)
	if chest:GetAttribute("Storm") == true then -- after a storm night the crew earned more (StormNightService)
		coins *= Config.STORM_NIGHT.ChestCoinsMult
		amount += Config.STORM_NIGHT.ChestExtraBonus
	end
	local at = chest.Position + Vector3.new(0, 3, 0)
	remove(chest)
	for _, member in playersOn(raft) do
		InventoryService.Add(member, "Coins", coins)
		InventoryService.Add(member, item, amount)
		HitMarkerService.Show(member, at, `☀ +{coins} coins +{amount} {item}`)
	end
	return true
end

function DawnChestService.Drop(raft: Model): boolean
	if not raft.Parent then
		return false
	end
	local old = chestOf[raft]
	if old then
		remove(old)
	end
	local chest = Instance.new("Part")
	chest.Name = "DawnChest"
	chest.Size = D.Size
	chest.Color = D.Color
	chest.Material = Enum.Material.WoodPlanks
	chest.Anchored = true
	chest.CanCollide = false
	chest.CFrame = CFrame.new(deckSpot(raft)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	chest:SetAttribute("RaftName", raft.Name)
	local storm = raft:GetAttribute("StormNight") == true
	if storm then
		chest:SetAttribute("Storm", true) -- bigger chest after a storm night (StormNightService)
		chest.Size = D.Size * 1.4
	end
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Size = Vector3.new(chest.Size.X + 0.1, chest.Size.Y * 0.2, chest.Size.Z + 0.1)
	band.Color = D.BandColor
	band.Material = Enum.Material.Neon
	band.Anchored = true
	band.CanCollide = false
	band.CFrame = chest.CFrame * CFrame.new(0, chest.Size.Y * 0.2, 0)
	band.Parent = chest
	local light = Instance.new("PointLight")
	light.Color = D.BandColor
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = chest
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mist")).Add(chest, D.BandColor) -- mist, not sparkles
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = if storm then "Storm chest" else "Dawn chest"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = D.Reach
	prompt.RequiresLineOfSight = false
	prompt.Parent = chest
	chest.Parent = folder

	chestOf[raft] = chest
	raftOf[chest] = raft
	prompt.Triggered:Connect(function(player: Player)
		open(player, chest)
	end)
	task.delay(D.Seconds, function()
		if raftOf[chest] then
			remove(chest)
		end
	end)
	return true
end

local function dawn()
	local seen: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local raft = seaRaft(player)
		if raft and raft.Parent and not seen[raft] then
			seen[raft] = true
			DawnChestService.Drop(raft)
		end
	end
end

function DawnChestService.Init()
	folder = Instance.new("Folder")
	folder.Name = "DawnChests"
	folder.Parent = workspace
	if RunService:IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "DawnChestDebug"
		debug.OnInvoke = function(command: string, player: Player?): boolean
			if command == "Drop" then
				local who = player or Players:GetPlayers()[1]
				local raft = who and RaftService.GetPlayRaft(who)
				return raft ~= nil and DawnChestService.Drop(raft)
			elseif command == "Open" and player then
				for chest in raftOf do
					return open(player, chest) -- same checks as the prompt
				end
			end
			return false
		end
		debug.Parent = ServerStorage
	end
end

function DawnChestService.Start()
	local wasNight = workspace:GetAttribute("IsNight") == true
	workspace:GetAttributeChangedSignal("IsNight"):Connect(function()
		local isNight = workspace:GetAttribute("IsNight") == true
		if wasNight and not isNight then
			dawn()
		end
		wasNight = isNight
	end)
end

return DawnChestService
