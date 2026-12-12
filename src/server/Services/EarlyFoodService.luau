--!strict
-- Easy early food and water (brother A 2026-12-12: "once you get hungry it's very hard to get food ... too deep to
-- access for a kid"). On run days 1..Config.EARLY_FOOD.Days, when a player's hunger or thirst falls under HungryAt, a
-- snack crate (🍎💧) washes up on the deck of their raft. One tap ("Eat & drink") fills both. The server decides
-- everything: who gets a crate, where, and the tap (alive, on the run, close enough).
-- Crates are tagged "SnackCrate" with attribute OwnerId (KidTips.client points an edge arrow at the owner's).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local EarlyFoodService = {}

local C = Config.EARLY_FOOD
local crates: { [Player]: BasePart } = {}
local nextAt: { [Player]: number } = {}

local function deckSpot(raft: Model): Vector3?
	local ox, oy, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginY"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oy) ~= "number" or typeof(oz) ~= "number" then
		return nil
	end
	-- a starter piece next to the core (the core holds the bench); keep only cells that still exist
	local cells = {}
	for _, c in Config.RAFT_START_PIECES do
		if raft:FindFirstChild(`{c[1]},{c[2]}`) then
			table.insert(cells, c)
		end
	end
	local cell = if #cells > 0 then cells[math.random(1, #cells)] else { 0, 0 }
	local size = Config.RAFT_CELL_SIZE
	local jitter = Vector3.new((math.random() - 0.5) * size * 0.4, 0, (math.random() - 0.5) * size * 0.4)
	return Vector3.new(ox + cell[1] * size, oy + Config.RAFT_PIECE_THICKNESS / 2 + 0.8, oz + cell[2] * size) + jitter
end

local function take(player: Player, crate: BasePart)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or player:GetAttribute("Downed") ~= nil then
		return
	end
	if (root.Position - crate.Position).Magnitude > C.Reach or crate.Parent == nil then
		return
	end
	local owner = Players:GetPlayerByUserId((crate:GetAttribute("OwnerId") :: number?) or 0)
	crate:Destroy()
	if owner then
		crates[owner] = nil
		nextAt[owner] = os.clock() + C.Every
	end
	local FoodService = require(script.Parent:WaitForChild("FoodService")) :: any
	local SurvivalService = require(script.Parent:WaitForChild("SurvivalService")) :: any
	FoodService.Eat(player, "Coconut", C.Hunger)
	SurvivalService.Drink(player, C.Thirst)
end

local function spawnCrate(player: Player, at: Vector3)
	local crate = Instance.new("Part")
	crate.Name = "SnackCrate"
	crate.Size = Vector3.new(2.2, 1.6, 2.2)
	crate.Anchored = true
	crate.CanCollide = false
	crate.Material = Enum.Material.WoodPlanks
	crate.Color = Color3.fromRGB(255, 170, 60)
	crate.CFrame = CFrame.new(at) * CFrame.Angles(0, math.random() * math.pi, 0)
	crate:SetAttribute("OwnerId", player.UserId)

	local glow = Instance.new("Highlight") -- stands out from the deck
	glow.FillTransparency = 0.75
	glow.FillColor = Color3.fromRGB(255, 230, 120)
	glow.OutlineColor = Color3.fromRGB(255, 240, 150)
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = crate

	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = Color3.fromRGB(255, 240, 160)
	sparkle.Parent = crate

	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(70, 36)
	tag.StudsOffset = Vector3.new(0, 2.2, 0)
	tag.MaxDistance = 60
	tag.Parent = crate
	local pic = Instance.new("TextLabel")
	pic.Size = UDim2.fromScale(1, 1)
	pic.BackgroundTransparency = 1
	pic.TextScaled = true
	pic.Text = "🍎💧"
	pic.Parent = tag

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Eat & drink"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = C.Reach - 2
	prompt.RequiresLineOfSight = false
	prompt.Parent = crate
	prompt.Triggered:Connect(function(by: Player)
		take(by, crate)
	end)

	CollectionService:AddTag(crate, "SnackCrate")
	crate.Parent = workspace
	crates[player] = crate
end

local function check(player: Player)
	local crate = crates[player]
	if crate and crate.Parent then
		return
	end
	crates[player] = nil
	if player:GetAttribute("InLobby") == true or player:GetAttribute("Downed") ~= nil then
		return
	end
	local day = player:GetAttribute("RunDay")
	if typeof(day) ~= "number" or day > C.Days then
		return
	end
	if os.clock() < (nextAt[player] or 0) then
		return
	end
	local hunger = (player:GetAttribute("Hunger") :: number?) or Config.MAX_HUNGER
	local thirst = (player:GetAttribute("Thirst") :: number?) or Config.MAX_THIRST
	if hunger >= Config.MAX_HUNGER * C.HungryAt and thirst >= Config.MAX_THIRST * C.HungryAt then
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local RaftService = require(script.Parent:WaitForChild("RaftService")) :: any
	local raft = RaftService.GetPlayRaft(player) :: Model?
	local at: Vector3? = if raft and raft.Parent then deckSpot(raft) else nil
	if at then
		spawnCrate(player, at)
	end
end

function EarlyFoodService.Init() end

function EarlyFoodService.Start()
	Players.PlayerRemoving:Connect(function(player)
		local crate = crates[player]
		if crate then
			crate:Destroy()
		end
		crates[player] = nil
		nextAt[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(C.CheckSeconds)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(check, player)
				if not ok then
					warn("EarlyFoodService:", err)
				end
			end
		end
	end)
end

return EarlyFoodService
