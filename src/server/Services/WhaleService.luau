--!strict
-- The whale (tasks.md row 73 extra 4, AI-picked): now and then in daylight a huge friendly whale swims under a
-- crew's raft, rises near the surface, blows a spout and leaves a gift crate on the deck.
--
-- The server decides everything: which raft, when, the path, and who may open the gift. It does NOT move a model:
-- it puts one Configuration per pass in workspace.Whales with attributes, and WhaleLook.client builds and swims
-- the whale smoothly from them:
--   FromX, FromZ, ToX, ToZ  - the path (straight line through the raft core)
--   SurfaceY                - sea surface at this raft
--   StartAt, Seconds        - workspace:GetServerTimeNow() when it starts, and how long the pass takes
--   RaftName                - the raft it visits (clients show the banner only for their own)
-- The gift is a server Part ("WhaleGift") on the deck with a ProximityPrompt. Opening it checks the player plays
-- on that raft (RaftService.GetPlayRaft); everyone on that raft gets Config.WHALE.Gift. It sinks after GiftSeconds.
--
-- Server API:
--   WhaleService.Begin(raft): boolean -- a pass right now (tests); false if that raft already has a whale
-- In Studio only: ServerStorage.WhaleServiceDebug (BindableFunction) ("Begin", player?) / ("Open", player)
--   -> boolean, for playtests ("Open" runs the prompt's own server checks on the first unopened gift).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService")) :: any

local WhaleService = {}

local W = Config.WHALE
local folder: Folder
local busy: { [Model]: boolean } = {}
local lastVisit: { [Model]: number } = {}
local gifts: { [BasePart]: Model } = {} -- unopened gift -> its raft
local rng = Random.new()

local function coreOf(raft: Model): Vector3
	return Vector3.new(
		(raft:GetAttribute("OriginX") :: number?) or 0,
		(raft:GetAttribute("OriginY") :: number?) or Config.RAFT_DECK_Y,
		(raft:GetAttribute("OriginZ") :: number?) or 0
	)
end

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

-- A spot on the deck near the core: ray down onto the raft, else just above deck height.
local function deckSpot(raft: Model): Vector3
	local core = coreOf(raft)
	local angle = rng:NextNumber(0, 2 * math.pi)
	local at = core + Vector3.new(math.cos(angle), 0, math.sin(angle)) * W.GiftOffset
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { raft }
	local hit = workspace:Raycast(at + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), params)
	if hit then
		return hit.Position + Vector3.new(0, W.GiftSize.Y / 2, 0)
	end
	return Vector3.new(at.X, core.Y + 0.5 + W.GiftSize.Y / 2, at.Z)
end

-- Opening a gift. Server checks: still there, the opener plays on its raft and is really next to it.
local function openGift(player: Player, gift: BasePart): boolean
	local raft = gifts[gift]
	if not raft or not gift.Parent or seaRaft(player) ~= raft then
		return false
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - gift.Position).Magnitude > W.GiftReach + 4 then
		return false
	end
	gifts[gift] = nil
	for _, member in playersOn(raft) do
		for item, amount in W.Gift do
			InventoryService.Add(member, item, amount)
		end
	end
	gift:Destroy()
	return true
end

local function dropGift(raft: Model)
	if not raft.Parent then
		return
	end
	local gift = Instance.new("Part")
	gift.Name = "WhaleGift"
	gift.Size = W.GiftSize
	gift.Color = W.GiftColor
	gift.Material = Enum.Material.WoodPlanks
	gift.Anchored = true
	gift.CanCollide = false
	gift.CFrame = CFrame.new(deckSpot(raft)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	gift:SetAttribute("RaftName", raft.Name)
	local band = Instance.new("Part") -- a strip of seaweed tied round it: reads as "a present from the sea"
	band.Name = "Seaweed"
	band.Size = Vector3.new(W.GiftSize.X + 0.1, W.GiftSize.Y * 0.25, W.GiftSize.Z + 0.1)
	band.Color = Color3.fromRGB(46, 110, 60)
	band.Material = Enum.Material.Grass
	band.Anchored = true
	band.CanCollide = false
	band.CFrame = gift.CFrame
	band.Parent = gift
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Whale's gift"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = W.GiftReach
	prompt.RequiresLineOfSight = false
	prompt.Parent = gift
	gift.Parent = folder

	gifts[gift] = raft
	prompt.Triggered:Connect(function(player: Player)
		openGift(player, gift)
	end)
	task.delay(W.GiftSeconds, function()
		gifts[gift] = nil
		if gift.Parent then
			gift:Destroy()
		end
	end)
end

function WhaleService.Begin(raft: Model): boolean
	if busy[raft] or not raft.Parent then
		return false
	end
	busy[raft] = true
	lastVisit[raft] = os.clock()

	local core = coreOf(raft)
	local yaw = rng:NextNumber(0, 2 * math.pi)
	local dir = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local from = core - dir * W.HalfLength
	local to = core + dir * W.HalfLength

	local pass = Instance.new("Configuration")
	pass.Name = "Whale_" .. raft.Name
	pass:SetAttribute("FromX", from.X)
	pass:SetAttribute("FromZ", from.Z)
	pass:SetAttribute("ToX", to.X)
	pass:SetAttribute("ToZ", to.Z)
	pass:SetAttribute("SurfaceY", core.Y + Config.WATER_SURFACE_OFFSET)
	pass:SetAttribute("StartAt", workspace:GetServerTimeNow())
	pass:SetAttribute("Seconds", W.PassSeconds)
	pass:SetAttribute("RaftName", raft.Name)
	pass.Parent = folder

	for _, player in playersOn(raft) do
		ShipsLogService.AddEntry(player, "A whale swam under the raft and left a gift.")
	end

	task.delay(W.PassSeconds * W.SpoutAt, dropGift, raft)
	task.delay(W.PassSeconds + 1, function()
		pass:Destroy()
		busy[raft] = nil
	end)
	return true
end

-- Every CheckSeconds in daylight: each played raft past its cooldown rolls Chance.
local function check()
	if workspace:GetAttribute("IsNight") == true then
		return
	end
	local seen: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local raft = seaRaft(player)
		if raft and raft.Parent and not seen[raft] then
			seen[raft] = true
			local last = lastVisit[raft]
			if last == nil then
				lastVisit[raft] = os.clock() -- first seen: no whale until a full cooldown of play
			elseif not busy[raft] and os.clock() - last >= W.CooldownSeconds then
				if rng:NextNumber() < W.Chance then
					WhaleService.Begin(raft)
				end
			end
		end
	end
	for raft in lastVisit do
		if not raft.Parent then
			lastVisit[raft] = nil
		end
	end
end

function WhaleService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Whales"
	folder.Parent = workspace
	if RunService:IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "WhaleServiceDebug"
		debug.OnInvoke = function(command: string, player: Player?): boolean
			if command == "Begin" then
				local who = player or Players:GetPlayers()[1]
				local raft = who and RaftService.GetPlayRaft(who)
				return raft ~= nil and WhaleService.Begin(raft)
			elseif command == "Open" and player then
				for gift in gifts do
					return openGift(player, gift) -- same checks as the prompt
				end
			end
			return false
		end
		debug.Parent = ServerStorage
	end
end

function WhaleService.Start()
	while true do
		task.wait(W.CheckSeconds)
		check()
	end
end

return WhaleService
