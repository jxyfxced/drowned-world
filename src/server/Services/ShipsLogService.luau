--!strict
-- Ship's log (ideas.md #2). One journal per player (client: ShipsLog.client.luau, key J). The server writes the
-- "Log" tab itself from what really happens; clients can only ask for it and pick a build to track.
--
-- Auto-written lines: a new day (Player attribute "RunDay" goes up), a fish caught ("Fish_<Name>" goes up; first
-- one and rarity noted), a craft (CraftingService.Crafted), a mimic sunk (MimicService.MimicKilled), a harbor
-- reached (SaveService.HarborReached). Nothing is logged while a save is loading ("DataLoaded" not true).
-- Player attributes: "MimicKills" and "Crafts" (this session, for the Stats tab), "TrackedRecipe" (a CRAFT_RECIPES
-- name, or nil).
--
-- Remotes.ShipsLog:
--   client -> server: FireServer("Get")                  -- server answers FireClient(player, "All", entries)
--                     FireServer("Track", recipeName)    -- a CRAFT_RECIPES name, or "" to stop tracking
--   server -> client: FireClient(player, "Entry", entry) -- one new line; entry = { Day: number, Text: string }
-- Anything else (wrong action, wrong type, unknown recipe, too fast) is ignored.
--
-- Server API:
--   ShipsLogService.AddEntry(player, text): boolean   -- e.g. a random event: "A fuel tanker drifted past."
--   ShipsLogService.GetEntries(player): { Entry }     -- a copy, oldest first
--   ShipsLogService.SetEntries(player, list)          -- SaveService restores the saved log on join (checked here too)
-- The log is saved with the run (SaveService "ShipsLog", decided in docs/decisions.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CraftingService = require(script.Parent:WaitForChild("CraftingService")) :: any
local MimicService = require(script.Parent:WaitForChild("MimicService")) :: any
local SaveService = require(script.Parent:WaitForChild("SaveService")) :: any
local RareFindService = require(script.Parent:WaitForChild("RareFindService"))

type Entry = { Day: number, Text: string }

local ShipsLogService = {}

local FISH_PREFIX = "Fish_"
local MAX_TEXT = 120

local logEvent: RemoteEvent
local entries: { [Player]: { Entry } } = {}
local lastRequest: { [Player]: number } = {}
local lastDay: { [Player]: number } = {}
local fishSeen: { [Player]: { [string]: number } } = {}
local recipeNames: { [string]: boolean } = {}

local function count(value: any): number
	return if typeof(value) == "number" then value else 0
end

local function isLoaded(player: Player): boolean
	return player:GetAttribute("DataLoaded") == true
end

function ShipsLogService.AddEntry(player: Player, text: any): boolean
	if typeof(text) ~= "string" or text == "" or not player:IsDescendantOf(Players) then
		return false
	end
	local list = entries[player]
	if not list then
		list = {}
		entries[player] = list
	end
	local entry: Entry = { Day = math.max(1, count(player:GetAttribute("RunDay"))), Text = string.sub(text, 1, MAX_TEXT) }
	table.insert(list, entry)
	while #list > Config.SHIPSLOG_MAX_ENTRIES do
		table.remove(list, 1)
	end
	logEvent:FireClient(player, "Entry", entry)
	return true
end

function ShipsLogService.GetEntries(player: Player): { Entry }
	return table.clone(entries[player] or {})
end

function ShipsLogService.SetEntries(player: Player, list: any)
	local out: { Entry } = {}
	if typeof(list) == "table" then
		for _, e in ipairs(list) do
			if typeof(e) == "table" and typeof(e.Day) == "number" and typeof(e.Text) == "string" and e.Text ~= "" then
				table.insert(out, { Day = math.max(1, math.floor(e.Day)), Text = string.sub(e.Text, 1, MAX_TEXT) })
			end
		end
	end
	while #out > Config.SHIPSLOG_MAX_ENTRIES do
		table.remove(out, 1)
	end
	entries[player] = out
end

local function bump(player: Player, attribute: string)
	player:SetAttribute(attribute, count(player:GetAttribute(attribute)) + 1)
end

local function onAttributeChanged(player: Player, name: string)
	local value = player:GetAttribute(name)
	if name == "RunDay" then
		local day = count(value)
		local before = lastDay[player]
		lastDay[player] = day
		if before and day > before and isLoaded(player) then
			ShipsLogService.AddEntry(player, "A new day. Still afloat.")
		end
	elseif string.sub(name, 1, #FISH_PREFIX) == FISH_PREFIX then
		local fish = string.sub(name, #FISH_PREFIX + 1)
		local seen = fishSeen[player]
		if not seen then
			return
		end
		local n = count(value)
		local before = seen[fish] or 0
		seen[fish] = n
		if n > before and isLoaded(player) then
			local rarity, rank = RareFindService.GetRarity(fish)
			local note = if n == 1 then " The first one!" else ""
			local tag = if rank > 0 then ` ({rarity})` else ""
			ShipsLogService.AddEntry(player, `Caught a {fish}{tag}.{note}`)
		end
	elseif name == "DataLoaded" and value == true then
		-- The save just set RunDay and the logbook: take them as the starting point, no lines for them.
		lastDay[player] = count(player:GetAttribute("RunDay"))
		local seen = fishSeen[player]
		if seen then
			for attribute, v in player:GetAttributes() do
				if string.sub(attribute, 1, #FISH_PREFIX) == FISH_PREFIX then
					seen[string.sub(attribute, #FISH_PREFIX + 1)] = count(v)
				end
			end
		end
		if not entries[player] or #entries[player] == 0 then
			ShipsLogService.AddEntry(player, "Opened the ship's log.")
		end
	end
end

local function onPlayerAdded(player: Player)
	entries[player] = entries[player] or {}
	fishSeen[player] = {}
	lastDay[player] = count(player:GetAttribute("RunDay"))
	player.AttributeChanged:Connect(function(name)
		onAttributeChanged(player, name)
	end)
	if isLoaded(player) then
		onAttributeChanged(player, "DataLoaded")
	end
end

local function onRequest(player: Player, action: any, arg: any)
	if action ~= "Get" and action ~= "Track" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Config.SHIPSLOG_REQUEST_COOLDOWN then
		return
	end
	lastRequest[player] = now
	if action == "Get" then
		logEvent:FireClient(player, "All", ShipsLogService.GetEntries(player))
	elseif typeof(arg) == "string" then
		if arg == "" then
			player:SetAttribute("TrackedRecipe", nil)
		elseif recipeNames[arg] then
			player:SetAttribute("TrackedRecipe", arg)
		end
	end
end

function ShipsLogService.Init()
	for _, recipe in Config.CRAFT_RECIPES do
		recipeNames[(recipe :: any).Name] = true
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	logEvent = Instance.new("RemoteEvent")
	logEvent.Name = "ShipsLog"
	logEvent.Parent = remotes
end

-- Studio-only test hook: ServerStorage.ShipsLogServiceDebug:Invoke("Add", player, text) / ("Count", player)
-- / ("Last", player). Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "ShipsLogServiceDebug"
	hook.OnInvoke = function(action: string, player: any, text: any): any
		if typeof(player) ~= "Instance" or not player:IsA("Player") then
			return nil
		end
		if action == "Add" then
			return ShipsLogService.AddEntry(player, text)
		elseif action == "Count" then
			return #(entries[player] or {})
		elseif action == "Last" then
			local list = entries[player] or {}
			local last = list[#list]
			return last and `{last.Day}|{last.Text}`
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function ShipsLogService.Start()
	logEvent.OnServerEvent:Connect(onRequest)
	CraftingService.Crafted:Connect(function(player: Player, recipeName: string, amount: number)
		bump(player, "Crafts")
		ShipsLogService.AddEntry(player, if amount > 1 then `Crafted {amount} {recipeName}.` else `Crafted a {recipeName}.`)
	end)
	MimicService.MimicKilled:Connect(function(player: Player)
		bump(player, "MimicKills")
		ShipsLogService.AddEntry(player, "Sank a mimic that came in the dark.")
	end)
	SaveService.HarborReached:Connect(function(player: Player, day: number, nextAct: number)
		ShipsLogService.AddEntry(player, `Reached a harbor on day {day}. Act {nextAct} begins. The run is saved.`)
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		entries[player] = nil
		lastRequest[player] = nil
		lastDay[player] = nil
		fishSeen[player] = nil
	end)
	if game:GetService("RunService"):IsStudio() then
		makeStudioDebugHook()
	end
end

return ShipsLogService
