--!strict
-- Story intro + one story beat per Act (ideas.md #4). The server decides when story plays; the client
-- (Story.client.luau) only shows it. Texts are in Config `-- Story`.
--
-- Intro: when a player's save loads ("DataLoaded" = true) on a fresh run (RunDay 1, LastHarborDay 0), the
-- intro panels play once for that join. Radio: when SaveService.HarborReached starts a new Act, that Act's
-- broadcast plays (Config.STORY_RADIO[act]) and a line goes into the ship's log.
-- Player attribute "StoryAct": the last Act whose broadcast this player heard this session (1 after the intro).
--
-- Remotes.Story:
--   server -> client: FireClient(player, "Intro")         -- play Config.STORY_INTRO_PANELS
--                     FireClient(player, "Radio", act)    -- play Config.STORY_RADIO[act]
--   client -> server: FireServer("Replay")                -- see the intro again (STORY_REPLAY_COOLDOWN)
-- Anything else a client sends is ignored.
--
-- Server API:
--   StoryService.PlayIntro(player): boolean
--   StoryService.PlayRadio(player, act): boolean   -- false if there is no broadcast for that Act
-- TODO(brother): "intro seen" is not saved; a rejoin on day 1 of a new run shows it again (it can be skipped).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SaveService = require(script.Parent:WaitForChild("SaveService")) :: any
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService")) :: any

type Beat = { Title: string, Text: string }

local StoryService = {}

local storyEvent: RemoteEvent
local introPlayed: { [Player]: boolean } = {}
local lastReplay: { [Player]: number } = {}

local function count(value: any): number
	return if typeof(value) == "number" then value else 0
end

function StoryService.PlayIntro(player: Player): boolean
	if not player:IsDescendantOf(Players) then
		return false
	end
	introPlayed[player] = true
	storyEvent:FireClient(player, "Intro")
	if count(player:GetAttribute("StoryAct")) < 1 then
		player:SetAttribute("StoryAct", 1)
	end
	return true
end

function StoryService.PlayRadio(player: Player, act: any): boolean
	if typeof(act) ~= "number" or not player:IsDescendantOf(Players) then
		return false
	end
	local beat = (Config.STORY_RADIO :: { [number]: Beat })[act]
	if not beat then
		return false
	end
	storyEvent:FireClient(player, "Radio", act)
	player:SetAttribute("StoryAct", act)
	ShipsLogService.AddEntry(player, Config.STORY_LOG_PREFIX .. beat.Title)
	return true
end

local function isFreshRun(player: Player): boolean
	return count(player:GetAttribute("RunDay")) <= 1 and count(player:GetAttribute("LastHarborDay")) == 0
end

local function onLoaded(player: Player)
	if introPlayed[player] or player:GetAttribute("DataLoaded") ~= true or not isFreshRun(player) then
		return
	end
	if count(player:GetAttribute("StoryAct")) >= 1 then
		return -- intro already seen (saved StoryAct, SaveService)
	end
	StoryService.PlayIntro(player)
	ShipsLogService.AddEntry(player, Config.STORY_LOG_PREFIX .. "\"This is the Last City. Sail east.\"")
end

local function onPlayerAdded(player: Player)
	player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
		onLoaded(player)
	end)
	onLoaded(player)
end

local function onRequest(player: Player, action: any)
	if action ~= "Replay" then
		return
	end
	local now = os.clock()
	if now - (lastReplay[player] or -math.huge) < Config.STORY_REPLAY_COOLDOWN then
		return
	end
	lastReplay[player] = now
	storyEvent:FireClient(player, "Intro")
end

function StoryService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	storyEvent = Instance.new("RemoteEvent")
	storyEvent.Name = "Story"
	storyEvent.Parent = remotes
end

-- Studio-only test hook: ServerStorage.StoryServiceDebug:Invoke("Intro", player) / ("Radio", player, act).
-- Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "StoryServiceDebug"
	hook.OnInvoke = function(action: string, player: any, act: any): any
		if typeof(player) ~= "Instance" or not player:IsA("Player") then
			return nil
		end
		if action == "Intro" then
			return StoryService.PlayIntro(player)
		elseif action == "Radio" then
			return StoryService.PlayRadio(player, act)
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function StoryService.Start()
	storyEvent.OnServerEvent:Connect(onRequest)
	SaveService.HarborReached:Connect(function(player: Player, _day: number, nextAct: number)
		StoryService.PlayRadio(player, nextAct)
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		introPlayed[player] = nil
		lastReplay[player] = nil
	end)
	if game:GetService("RunService"):IsStudio() then
		makeStudioDebugHook()
	end
end

return StoryService
