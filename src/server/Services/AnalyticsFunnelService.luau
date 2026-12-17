--!strict
-- AnalyticsFunnelService: logs Roblox Creator Hub onboarding funnel steps (AnalyticsService)
-- so First-Play Bounce and D1 drop-offs are measurable in Creator Hub without polling or client trust.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local AnalyticsFunnelService = {}

local logged: { [Player]: number } = {}

local function logStep(player: Player, step: number, name: string)
	if player.Parent ~= Players then
		return
	end
	local prev = logged[player] or 0
	if step <= prev then
		return
	end
	logged[player] = step
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

local function watchCharacter(player: Player, char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.StateChanged:Connect(function(_, newState)
			if newState == Enum.HumanoidStateType.Swimming and player:GetAttribute("InLobby") == false then
				logStep(player, 4, "SwamOrDived")
			end
		end)
	end
end

local function watchPlayer(player: Player)
	logged[player] = 0
	local startCoins: number? = nil
	local startPearls: number? = nil

	local function captureBaselines()
		if startCoins == nil and player:GetAttribute("DataLoaded") == true then
			startCoins = tonumber(player:GetAttribute("Item_Coins")) or 0
			startPearls = tonumber(player:GetAttribute("Pearls")) or 0
			logStep(player, 1, "LoadedInLobby")
		end
	end
	captureBaselines()

	local function onEnteredWorld()
		if player:GetAttribute("InLobby") == false then
			captureBaselines()
			logStep(player, 2, "BoardedRaft")
		end
	end
	player:GetAttributeChangedSignal("DataLoaded"):Connect(captureBaselines)
	player:GetAttributeChangedSignal("InLobby"):Connect(onEnteredWorld)
	onEnteredWorld()

	player:GetAttributeChangedSignal("ObjectiveStep"):Connect(function()
		if player:GetAttribute("InLobby") ~= false or player:GetAttribute("DataLoaded") ~= true then
			return
		end
		local step = tonumber(player:GetAttribute("ObjectiveStep")) or 1
		if step >= 2 or step == 0 then
			logStep(player, 3, "UsedFirstTool")
		end
		if step >= 3 then
			logStep(player, 5, "FirstRewardOrUpgrade")
		end
	end)

	player:GetAttributeChangedSignal("Underwater"):Connect(function()
		if player:GetAttribute("Underwater") == true and player:GetAttribute("InLobby") == false then
			logStep(player, 4, "SwamOrDived")
		end
	end)

	local function checkReward()
		if player:GetAttribute("InLobby") ~= false or startCoins == nil or startPearls == nil then
			return
		end
		local c = tonumber(player:GetAttribute("Item_Coins")) or 0
		local pr = tonumber(player:GetAttribute("Pearls")) or 0
		if c > startCoins or pr > startPearls then
			logStep(player, 5, "FirstRewardOrUpgrade")
		end
	end
	player:GetAttributeChangedSignal("Item_Coins"):Connect(checkReward)
	player:GetAttributeChangedSignal("Pearls"):Connect(checkReward)

	player.CharacterAdded:Connect(function(char)
		watchCharacter(player, char)
	end)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
end

function AnalyticsFunnelService.Init()
end

function AnalyticsFunnelService.Start()
	Players.PlayerAdded:Connect(watchPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(watchPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		logged[p] = nil
	end)
end

return AnalyticsFunnelService
