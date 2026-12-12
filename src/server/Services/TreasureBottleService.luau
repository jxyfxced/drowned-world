--!strict
-- Treasure bottle (tasks.md row 85 extra 3, AI-picked; story.md "Treasure bottles"): by day now and then a glowing
-- bottle bobs in the sea near a played raft. A crew member of that raft holds "Read": the note shows in A-AI's
-- ExploreNote card (Remotes.Explore "Note") and a red-and-white ❌ buoy pops up a short swim away, with a small
-- chest TREASURE_BOTTLE.Depth studs under it. Dive down and open it: Coins × the day multiplier + rolled loot for
-- everyone on that raft. One bottle or treasure per raft at a time; both go away after their LifeSeconds.
--
-- The server decides everything: when (daylight, per-raft cooldown, Chance), where (rings around the raft core),
-- and who may read/open (same raft, at sea, within Reach, still there). No new remotes: ProximityPrompts on server
-- parts, the note goes through ExploreService's existing Remotes.Explore.
--
-- Server API:
--   TreasureBottleService.Spawn(raft: Model): boolean -- a bottle now (e.g. a Radio find); false if that raft has one
-- In Studio only: ServerStorage.TreasureBottleDebug (BindableFunction) ("Spawn"|"Read"|"Open", player) -> boolean.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService")) :: any

local TreasureBottleService = {}

local T = Config.TREASURE_BOTTLE
local D = Config.DAWN_CHEST -- same day multiplier rule

type State = { bottle: BasePart?, chest: BasePart?, buoy: BasePart?, lastAt: number }
local states: { [Model]: State } = {}
local folder: Folder
local exploreRemote: RemoteEvent? = nil
local rng = Random.new()

local function atSea(player: Player): boolean
	return player:GetAttribute("InLobby") ~= true
end

local function seaRaft(player: Player): Model?
	if not atSea(player) then
		return nil
	end
	local raft = RaftService.GetPlayRaft(player)
	if raft and raft.Parent then
		return raft
	end
	return nil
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

local function stateOf(raft: Model): State
	local s = states[raft]
	if not s then
		s = { lastAt = os.clock() - T.CooldownSeconds + T.FirstWaitSeconds }
		states[raft] = s
	end
	return s
end

local function kill(part: BasePart?)
	if part and part.Parent then
		part:Destroy()
	end
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function near(player: Player, part: BasePart): boolean
	local root = rootOf(player)
	return root ~= nil and (root.Position - part.Position).Magnitude <= T.Reach + 4
end

-- A spot on the sea surface around the raft core (raft-near things use Origin, not the town centre).
local function ringPoint(raft: Model, minD: number, maxD: number): Vector3
	local coreY = (raft:GetAttribute("OriginY") :: number?) or Config.RAFT_DECK_Y
	local x = (raft:GetAttribute("OriginX") :: number?) or 0
	local z = (raft:GetAttribute("OriginZ") :: number?) or 0
	local angle = rng:NextNumber(0, 2 * math.pi)
	local dist = rng:NextNumber(minD, maxD)
	return Vector3.new(x + math.cos(angle) * dist, coreY + Config.WATER_SURFACE_OFFSET, z + math.sin(angle) * dist)
end

local function bob(part: BasePart, height: number)
	local up = part.CFrame * CFrame.new(0, height, 0)
	TweenService:Create(part, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { CFrame = up }):Play()
end

local function label(parent: Instance, text: string, color: Color3, offsetY: number, maxDistance: number, width: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Marker"
	gui.AlwaysOnTop = true
	gui.Size = UDim2.fromOffset(width or 150, 40)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = maxDistance
	gui:SetAttribute("KeepBox", true) -- UiStyle leaves our label box alone (A-AI lesson)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	l.BackgroundTransparency = 0.3
	l.TextColor3 = color
	l.TextScaled = true
	l.Font = Enum.Font.GothamBold
	l.Text = text
	l.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = l
	gui.Parent = parent
end

local function prompt(parent: BasePart, action: string, object: string, hold: number, onTrigger: (Player) -> ())
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = T.Reach
	p.RequiresLineOfSight = false
	p.Parent = parent
	p.Triggered:Connect(onTrigger)
end

local function weldTo(part: BasePart, to: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = part
	w.Parent = part
	part.Parent = to
end

local function rollLoot(): (string, number)
	local total = 0
	for _, e in T.Loot do
		total += e.Weight
	end
	local pick = rng:NextNumber(0, total)
	for _, e in T.Loot do
		pick -= e.Weight
		if pick <= 0 then
			return e.Item, e.Amount
		end
	end
	local last = T.Loot[#T.Loot]
	return last.Item, last.Amount
end

local function openChest(player: Player, raft: Model): boolean
	local s = states[raft]
	local chest = s and s.chest
	if not s or not chest or not chest.Parent then
		return false
	end
	if seaRaft(player) ~= raft or not near(player, chest) then
		return false
	end
	local mult = multiplierFor(raft)
	local coins = T.Coins * mult
	local got: { [string]: number } = {}
	for _ = 1, T.Rolls do
		local item, amount = rollLoot()
		got[item] = math.min((got[item] or 0) + amount * mult, T.MaxEach)
	end
	local parts = { `+{coins} coins` }
	for item, amount in got do
		table.insert(parts, `+{amount} {item}`)
	end
	local text = "💰 Treasure! " .. table.concat(parts, " ")
	local at = chest.Position + Vector3.new(0, 3, 0)
	kill(s.chest)
	kill(s.buoy)
	s.chest, s.buoy = nil, nil
	s.lastAt = os.clock()
	for _, member in playersOn(raft) do
		InventoryService.Add(member, "Coins", coins)
		for item, amount in got do
			InventoryService.Add(member, item, amount)
		end
		HitMarkerService.Show(member, if member == player then at else (rootOf(member) or chest).Position + Vector3.new(0, 4, 0), text)
		ShipsLogService.AddEntry(member, `{player.DisplayName} dived up a bottle's treasure for the raft.`)
	end
	return true
end

local function buildTreasure(raft: Model, s: State)
	local surface = ringPoint(raft, T.TreasureMinDistance, T.TreasureMaxDistance)

	local buoy = Instance.new("Part")
	buoy.Name = "TreasureBuoy"
	buoy.Shape = Enum.PartType.Cylinder
	buoy.Size = Vector3.new(2.4, 2.2, 2.2)
	buoy.Color = Color3.fromRGB(220, 50, 40)
	buoy.Material = Enum.Material.SmoothPlastic
	buoy.Anchored = true
	buoy.CanCollide = false
	buoy.CFrame = CFrame.new(surface + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local stripe = Instance.new("Part")
	stripe.Name = "Stripe"
	stripe.Shape = Enum.PartType.Cylinder
	stripe.Size = Vector3.new(0.7, 2.3, 2.3)
	stripe.Color = Color3.fromRGB(245, 245, 240)
	stripe.Material = Enum.Material.SmoothPlastic
	stripe.CFrame = buoy.CFrame
	weldTo(stripe, buoy)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 80, 60)
	light.Range = 12
	light.Parent = buoy
	label(buoy, "❌ TREASURE · dive here", Color3.fromRGB(255, 220, 120), 4, T.MarkerDistance)
	buoy.Parent = folder
	bob(buoy, 0.35)

	local chest = Instance.new("Part")
	chest.Name = "TreasureChest"
	chest.Size = Vector3.new(3, 2, 2)
	chest.Color = Color3.fromRGB(110, 70, 35)
	chest.Material = Enum.Material.WoodPlanks
	chest.Anchored = true
	chest.CanCollide = true
	chest.CFrame = CFrame.new(surface - Vector3.new(0, T.Depth, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	local lid = Instance.new("Part")
	lid.Name = "Lid"
	lid.Size = Vector3.new(3.1, 0.6, 2.1)
	lid.Color = Color3.fromRGB(85, 52, 25)
	lid.Material = Enum.Material.WoodPlanks
	lid.CFrame = chest.CFrame * CFrame.new(0, 1.3, 0)
	weldTo(lid, chest)
	local lock = Instance.new("Part")
	lock.Name = "Lock"
	lock.Size = Vector3.new(0.6, 0.7, 0.2)
	lock.Color = Color3.fromRGB(240, 195, 60)
	lock.Material = Enum.Material.Neon
	lock.CFrame = chest.CFrame * CFrame.new(0, 0.6, -1.05)
	weldTo(lock, chest)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 210, 90)
	glow.Range = 16
	glow.Brightness = 2
	glow.Parent = chest
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mist")).Add(lock, Color3.fromRGB(255, 220, 120), true) -- a treasure: rare, mist + sparkles (A-AI 2026-12-10)
	chest.Parent = folder
	prompt(chest, "Open", "Treasure chest", 1, function(player)
		openChest(player, raft)
	end)

	s.buoy, s.chest = buoy, chest
	task.delay(T.TreasureLifeSeconds, function()
		if s.chest == chest then
			kill(s.chest)
			kill(s.buoy)
			s.chest, s.buoy = nil, nil
			s.lastAt = os.clock()
		end
	end)
end

local function readBottle(player: Player, raft: Model): boolean
	local s = states[raft]
	local bottle = s and s.bottle
	if not s or not bottle or not bottle.Parent then
		return false
	end
	if seaRaft(player) ~= raft or not near(player, bottle) then
		return false
	end
	kill(s.bottle)
	s.bottle = nil
	local note = T.Notes[rng:NextInteger(1, #T.Notes)]
	local remote = exploreRemote
	if remote then
		remote:FireClient(player, "Note", "🍾 Message in a bottle", note)
	end
	buildTreasure(raft, s)
	for _, member in playersOn(raft) do
		local root = rootOf(member)
		if root then
			HitMarkerService.Show(member, root.Position + Vector3.new(0, 4, 0), "❌ A treasure map! Follow the red buoy and dive")
		end
	end
	return true
end

function TreasureBottleService.Spawn(raft: Model): boolean
	if not raft or not raft.Parent then
		return false
	end
	local s = stateOf(raft)
	if s.bottle or s.chest then
		return false
	end
	local at = ringPoint(raft, T.BottleMinDistance, T.BottleMaxDistance)

	local bottle = Instance.new("Part")
	bottle.Name = "TreasureBottle"
	bottle.Shape = Enum.PartType.Cylinder
	bottle.Size = Vector3.new(1.8, 0.8, 0.8)
	bottle.Color = Color3.fromRGB(120, 200, 150)
	bottle.Material = Enum.Material.Glass
	bottle.Transparency = 0.25
	bottle.Anchored = true
	bottle.CanCollide = false
	bottle.CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(15))
	local cork = Instance.new("Part")
	cork.Name = "Cork"
	cork.Shape = Enum.PartType.Cylinder
	cork.Size = Vector3.new(0.35, 0.45, 0.45)
	cork.Color = Color3.fromRGB(170, 120, 70)
	cork.Material = Enum.Material.Wood
	cork.CFrame = bottle.CFrame * CFrame.new(1.05, 0, 0)
	weldTo(cork, bottle)
	local paper = Instance.new("Part")
	paper.Name = "Paper"
	paper.Shape = Enum.PartType.Cylinder
	paper.Size = Vector3.new(1.1, 0.4, 0.4)
	paper.Color = Color3.fromRGB(240, 225, 180)
	paper.Material = Enum.Material.SmoothPlastic
	paper.CFrame = bottle.CFrame
	weldTo(paper, bottle)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 255, 190)
	light.Range = 10
	light.Parent = bottle
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mist")).Add(bottle, Color3.fromRGB(200, 255, 220)) -- mist, not sparkles (brother A 2026-12-10)
	label(bottle, "🍾", Color3.fromRGB(200, 255, 220), 3, T.BottleMarkerDistance, 44) -- icon-sized box, not a wide empty pill
	bottle.Parent = folder
	bob(bottle, 0.3)
	prompt(bottle, "Read", "Message in a bottle", 0.5, function(player)
		readBottle(player, raft)
	end)

	s.bottle = bottle
	s.lastAt = os.clock()
	for _, member in playersOn(raft) do
		local root = rootOf(member)
		if root then
			HitMarkerService.Show(member, root.Position + Vector3.new(0, 4, 0), "🍾 A bottle is floating near the raft!")
		end
	end
	task.delay(T.BottleLifeSeconds, function()
		if s.bottle == bottle then
			kill(s.bottle)
			s.bottle = nil
			s.lastAt = os.clock()
		end
	end)
	return true
end

local function check()
	-- Forget rafts that are gone.
	for raft, s in states do
		if not raft.Parent then
			kill(s.bottle)
			kill(s.chest)
			kill(s.buoy)
			states[raft] = nil
		end
	end
	if workspace:GetAttribute("IsNight") == true then
		return
	end
	local seen: { [Model]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local raft = seaRaft(player)
		if raft and not seen[raft] then
			seen[raft] = true
			local s = stateOf(raft)
			if not s.bottle and not s.chest and os.clock() - s.lastAt >= T.CooldownSeconds and rng:NextNumber() < T.Chance then
				TreasureBottleService.Spawn(raft)
			end
		end
	end
end

function TreasureBottleService.Init()
	folder = Instance.new("Folder")
	folder.Name = "TreasureBottles"
	folder.Parent = workspace
	if RunService:IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "TreasureBottleDebug"
		debug.OnInvoke = function(command: string, player: Player?): boolean
			local who = player or Players:GetPlayers()[1]
			local raft = who and RaftService.GetPlayRaft(who)
			if not who or not raft then
				return false
			end
			if command == "Spawn" then
				return TreasureBottleService.Spawn(raft)
			elseif command == "Read" then
				return readBottle(who, raft) -- same checks as the prompt
			elseif command == "Open" then
				return openChest(who, raft)
			end
			return false
		end
		debug.Parent = ServerStorage
	end
end

function TreasureBottleService.Start()
	exploreRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Explore", 30) :: RemoteEvent?
	while true do
		task.wait(T.CheckSeconds)
		check()
	end
end

return TreasureBottleService
