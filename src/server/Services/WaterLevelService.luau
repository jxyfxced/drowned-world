--!strict
-- The water goes down each Act (ideas.md #14). The server decides each player's water stage (Player attribute
-- "WaterStage", 1 = Act I .. one per Act); the client (WaterLevel.client.luau) draws the sea and the drowned city
-- around it, and lowers the water a step each time the stage goes up, so the city rises as the crew nears the Last City.
--
-- Stage = the Act of the crew's day ("Act", from SaveService). Right after a harbor (LastHarborDay == RunDay) it is
-- already the next Act's stage, so the water drops at the harbor, together with the radio broadcast.
-- No RemoteEvent: clients only read the attribute.
--
-- Public API:
--   WaterLevelService.GetStage(player) -> number
--   WaterLevelService.StageChanged: RBXScriptSignal -- (player, stage)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local WaterLevelService = {}

local changedEvent = Instance.new("BindableEvent")
WaterLevelService.StageChanged = changedEvent.Event

local override: { [Player]: number } = {} -- Studio debug only
local watched: { [Player]: { RBXScriptConnection } } = {}

local function maxStage(): number
	return math.max(1, math.ceil(Config.TOTAL_DAYS / Config.ACT_LENGTH_DAYS))
end

local function num(v: any, default: number): number
	if typeof(v) == "number" and v == v and v < math.huge and v > -math.huge then
		return v
	end
	return default
end

local function stageFor(player: Player): number
	local forced = override[player]
	if forced then
		return forced
	end
	local act = math.floor(num(player:GetAttribute("Act"), 1))
	local runDay = num(player:GetAttribute("RunDay"), 1)
	local lastHarbor = num(player:GetAttribute("LastHarborDay"), 0)
	if lastHarbor > 0 and lastHarbor >= runDay then
		act += 1 -- harbor reached today: the next Act's water already
	end
	return math.clamp(act, 1, maxStage())
end

local function refresh(player: Player)
	local stage = stageFor(player)
	if player:GetAttribute("WaterStage") ~= stage then
		player:SetAttribute("WaterStage", stage)
		changedEvent:Fire(player, stage)
	end
end

local function onPlayerAdded(player: Player)
	local conns = {}
	for _, name in { "Act", "RunDay", "LastHarborDay" } do
		table.insert(
			conns,
			player:GetAttributeChangedSignal(name):Connect(function()
				refresh(player)
			end)
		)
	end
	watched[player] = conns
	refresh(player)
end

function WaterLevelService.GetStage(player: Player): number
	return stageFor(player)
end

-- Studio-only test hook: ServerStorage.WaterLevelServiceDebug:Invoke("Set", player, stage) / ("Clear", player) /
-- ("Get", player). Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "WaterLevelServiceDebug"
	hook.OnInvoke = function(action: string, player: any, stage: any): any
		if typeof(player) ~= "Instance" or not player:IsA("Player") then
			return nil
		end
		if action == "Set" and typeof(stage) == "number" then
			override[player] = math.clamp(math.floor(stage), 1, maxStage())
		elseif action == "Clear" then
			override[player] = nil
		elseif action ~= "Get" then
			return nil
		end
		refresh(player)
		return player:GetAttribute("WaterStage")
	end
	hook.Parent = game:GetService("ServerStorage")
end

function WaterLevelService.Init() end

function WaterLevelService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		for _, c in watched[player] or {} do
			c:Disconnect()
		end
		watched[player] = nil
		override[player] = nil
	end)
	if game:GetService("RunService"):IsStudio() then
		makeStudioDebugHook()
	end
end

return WaterLevelService
