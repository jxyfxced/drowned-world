--!strict
-- Daily Diamonds (a/daily-diamonds, A-AI 2026-12-13; boss: "favorite and like game pop ups in lobby when opening a
-- monster chest for daily Diamonds"). Config.DAILY_CHEST.
--
-- A friendly monster chest on the Dock's plaza. Each player opens it once per real day (UTC midnight, like the daily
-- quests), saved in SaveData.Progress.ChestDay. Opening gives a random Config.DAILY_CHEST.Roll amount of Diamonds (the Dock's 💎
-- currency, saved as Pearls: SaveService.AddPearls), always, no strings attached.
--
-- workspace.Lobby.DailyChest: an invisible anchored box (tag "DailyChest", attribute Width) with a ProximityPrompt
-- "OpenChest"; DailyChest.client draws the chest over it and hides the prompt while yours is used up.
-- Player attribute "ChestReady" = true while today's chest is still yours to open (refreshed every 20 s).
-- Remotes.DailyChest is server -> client only: ("Opened", diamonds, showLoveCard). showLoveCard is true for players
-- who have played before (not on the very first visit, they get the intro); the card itself is only an invitation
-- (DailyChest.client), the server never asks or checks whether anyone favorited.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SaveService = require(script.Parent:WaitForChild("SaveService"))

local C = Config.DAILY_CHEST

-- The day's amount: pick a band by weight, then a whole number inside it (Config.DAILY_CHEST.Roll).
local function roll(): number
	local total = 0
	for _, b in C.Roll do
		total += b[3]
	end
	local r = math.random() * total
	for _, b in C.Roll do
		r -= b[3]
		if r <= 0 then
			return math.random(b[1], b[2])
		end
	end
	return C.Roll[1][1]
end

local DailyChestService = {}

local remote: RemoteEvent
local anchor: BasePart? = nil
local lastTry: { [Player]: number } = {}

local function today(): number
	return math.floor(os.time() / 86400)
end

local function ready(player: Player): boolean
	local pr = SaveService.GetProgress(player)
	return pr ~= nil and pr.ChestDay ~= today()
end

local function refresh(player: Player)
	if player:GetAttribute("DataLoaded") == true then
		player:SetAttribute("ChestReady", ready(player))
	end
end

-- Played before = has watched the opening film or spent time at sea: only then the favorite / like card.
local function returning(player: Player): boolean
	local pr = SaveService.GetProgress(player)
	if not pr then
		return false
	end
	return pr.SeenFilm == true or (pr.Stats.Nights or 0) > 0 or (pr.Stats.Minutes or 0) > 0
end

local function onOpen(player: Player)
	local now = os.clock()
	if (lastTry[player] or 0) > now - 1 then
		return
	end
	lastTry[player] = now
	local a = anchor
	if not a or player:GetAttribute("InLobby") ~= true or not SaveService.IsLoaded(player) then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or (root.Position - a.Position).Magnitude > C.PromptDistance + 6 then
		return
	end
	local pr = SaveService.GetProgress(player)
	if not pr or pr.ChestDay == today() then
		refresh(player)
		return
	end
	pr.ChestDay = today()
	local amount = roll()
	SaveService.AddPearls(player, amount)
	SaveService.SaveNow(player)
	player:SetAttribute("ChestReady", false)
	remote:FireClient(player, "Opened", amount, C.LoveCard == true and returning(player))
end

local function build()
	local lobby = workspace:WaitForChild("Lobby", 60)
	if not lobby then
		warn("[DailyChestService] no workspace.Lobby: no daily chest")
		return
	end
	local O = Config.LOBBY.Origin
	local w = C.Width
	local p = Instance.new("Part")
	p.Name = "DailyChest"
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = true -- you walk round it, not through it
	p.CanTouch = false
	p.Size = Vector3.new(w, w * 0.62, w * 0.7)
	local at = Vector3.new(O.X + C.X, O.Y + 1 + p.Size.Y / 2, O.Z + C.Z)
	local spawnAt = Vector3.new(O.X, at.Y, O.Z + Config.LOBBY.SpawnZ)
	p.CFrame = CFrame.lookAt(at, spawnAt) -- front (-Z) faces the spawn
	p:SetAttribute("Width", w)
	CollectionService:AddTag(p, "DailyChest")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenChest"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Daily 💎"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = C.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = p
	prompt.Triggered:Connect(onOpen)
	p.Parent = lobby
	anchor = p
end

function DailyChestService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "DailyChest"
	remote.Parent = remotes
end

function DailyChestService.Start()
	if not (C.Enabled and Config.LOBBY.Enabled) then
		return
	end
	task.spawn(build)
	local function watch(player: Player)
		player:GetAttributeChangedSignal("DataLoaded"):Connect(function()
			refresh(player)
		end)
		refresh(player)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastTry[p] = nil
	end)
	task.spawn(function() -- a new UTC day opens the chest again for everyone still here
		while true do
			task.wait(20)
			for _, p in Players:GetPlayers() do
				refresh(p)
			end
		end
	end)
end

return DailyChestService
