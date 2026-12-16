--!strict
-- Supply drop (tasks.md row 73 extra 1, AI-picked): by day now and then a crate on a red parachute with red smoke
-- falls into the sea near a played raft. Everyone in the server sees its marker and races (swim or dinghy); the first
-- player to reach it and open it gives everyone on THEIR raft Config.SUPPLY_DROP.Coins × the day multiplier and a few
-- rolled materials. One drop at a time; an unopened crate sinks after LifeSeconds.
--
-- The server decides everything: when (daylight, cooldown, Chance), where (ring around a raft core at sea level), and
-- who may open it (crate landed and still there, opener plays on a raft, stands within Reach). No remotes: the crate
-- is a server Part with a ProximityPrompt; the falling look is the server moving one anchored root (welded parts follow).
--
-- Server API:
--   SupplyDropService.Drop(nearRaft: Model?, landAt: Vector3?, windFrom: Vector3?): boolean -- one now (e.g. a Radio call);
--     false if one is already out. landAt = where the crate's middle comes to rest (a roof top; default: the sea round
--     the raft); windFrom = where it starts from, sideways from over landAt (the wind blows it in at a slant).
--   SupplyDropService.Current(): BasePart? -- the crate falling or waiting right now
--   SupplyDropService.Clear()          -- the crate out right now sinks away (the "drop gone wrong" event ended)
-- In Studio only: ServerStorage.SupplyDropDebug (BindableFunction) ("Drop", player?) / ("Open", player) -> boolean.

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

local SupplyDropService = {}

local S = Config.SUPPLY_DROP
local D = Config.DAWN_CHEST -- same day multiplier rule
local folder: Folder
local current: BasePart? -- the crate out right now
local landed = false
local lastDrop = 0
local rng = Random.new()

-- Out at sea, not waiting at the Dock (players in the lobby still have a raft).
local function atSea(player: Player): boolean
	return player:GetAttribute("InLobby") ~= true
end

local function playersOn(raft: Model): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if atSea(player) and RaftService.GetPlayRaft(player) == raft then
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

local function rollLoot(): (string, number)
	local total = 0
	for _, e in S.Loot do
		total += e.Weight
	end
	local pick = rng:NextNumber(0, total)
	for _, e in S.Loot do
		pick -= e.Weight
		if pick <= 0 then
			return e.Item, e.Amount
		end
	end
	local last = S.Loot[#S.Loot]
	return last.Item, last.Amount
end

local function playedRafts(): { Model }
	local list, seen = {}, {}
	for _, player in Players:GetPlayers() do
		local raft = atSea(player) and RaftService.GetPlayRaft(player)
		if raft and raft.Parent and not seen[raft] then
			seen[raft] = true
			table.insert(list, raft)
		end
	end
	return list
end

local function clear()
	local crate = current
	current = nil
	landed = false
	if crate and crate.Parent then
		crate:Destroy()
	end
end

local function weld(part: BasePart, to: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = part
	w.Parent = part
	part.Parent = to
end

local function open(player: Player, crate: BasePart): boolean
	if current ~= crate or not landed or not crate.Parent then
		return false
	end
	local raft = RaftService.GetPlayRaft(player)
	if not raft or not raft.Parent or not atSea(player) then
		return false
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - crate.Position).Magnitude > S.Reach + 4 then
		return false
	end
	local mult = multiplierFor(raft)
	local coins = S.Coins * mult
	local got: { [string]: number } = {}
	for _ = 1, S.Rolls do
		local item, amount = rollLoot()
		got[item] = math.min((got[item] or 0) + amount * mult, S.MaxEach)
	end
	local parts = { `+{coins} coins` }
	for item, amount in got do
		table.insert(parts, `+{amount} {item}`)
	end
	local text = "📦 " .. table.concat(parts, " ")
	local at = crate.Position + Vector3.new(0, 3, 0)
	clear()
	RaftService.GrantSubPart(raft, "SubFrame", player)
	for _, member in playersOn(raft) do
		local fb = tonumber(member:GetAttribute("FriendBonus")) or 1
		local payout = if fb > 1 then math.max(coins, math.round(coins * fb)) else coins
		InventoryService.Add(member, "Coins", payout)
		for item, amount in got do
			InventoryService.Add(member, item, amount)
		end
		HitMarkerService.Show(member, at, text)
		ShipsLogService.AddEntry(member, `{player.DisplayName} grabbed a supply drop for the raft.`)
	end
	return true
end

local function build(at: Vector3): BasePart
	local crate = Instance.new("Part")
	crate.Name = "SupplyDrop"
	crate.Size = S.CrateSize
	crate.Color = S.CrateColor
	crate.Material = Enum.Material.WoodPlanks
	crate.Anchored = true
	crate.CanCollide = false
	crate.CFrame = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)

	local band = Instance.new("Part")
	band.Name = "Band"
	band.Size = Vector3.new(S.CrateSize.X + 0.1, 0.4, S.CrateSize.Z + 0.1)
	band.Color = Color3.fromRGB(240, 240, 235)
	band.Material = Enum.Material.SmoothPlastic
	band.CFrame = crate.CFrame
	weld(band, crate)

	local flare = Instance.new("Part")
	flare.Name = "Flare"
	flare.Shape = Enum.PartType.Cylinder
	flare.Size = Vector3.new(1, 0.4, 0.4)
	flare.Color = S.SmokeColor
	flare.Material = Enum.Material.Neon
	flare.CFrame = crate.CFrame * CFrame.new(0, S.CrateSize.Y / 2 + 0.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
	weld(flare, crate)
	local smoke = Instance.new("Smoke")
	smoke.Color = S.SmokeColor
	smoke.Opacity = 0.35
	smoke.RiseVelocity = 12
	smoke.Size = 4
	smoke.Parent = flare
	local light = Instance.new("PointLight")
	light.Color = S.SmokeColor
	light.Range = 14
	light.Brightness = 2
	light.Parent = flare

	local chute = Instance.new("Part")
	chute.Name = "Chute"
	chute.Shape = Enum.PartType.Ball
	chute.Size = Vector3.new(12, 12, 12)
	chute.Color = S.ChuteColor
	chute.Material = Enum.Material.Fabric
	chute.CFrame = crate.CFrame * CFrame.new(0, 11, 0)
	weld(chute, crate)
	local squash = Instance.new("SpecialMesh") -- a flat dome
	squash.MeshType = Enum.MeshType.Sphere
	squash.Scale = Vector3.new(1, 0.35, 1)
	squash.Parent = chute
	for i, corner in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(corner.X * S.CrateSize.X / 2, S.CrateSize.Y / 2, corner.Z * S.CrateSize.Z / 2)
		a0.Parent = crate
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(corner.X * 4, -1.5, corner.Z * 4)
		a1.Parent = chute
		local line = Instance.new("Beam")
		line.Name = `Line{i}`
		line.Attachment0 = a0
		line.Attachment1 = a1
		line.Width0, line.Width1 = 0.12, 0.12
		line.FaceCamera = true
		line.Color = ColorSequence.new(Color3.fromRGB(230, 230, 220))
		line.Parent = chute
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "Marker"
	gui.AlwaysOnTop = true
	gui.Size = UDim2.fromOffset(48, 44) -- just the 📦 icon
	gui.StudsOffset = Vector3.new(0, 6, 0)
	gui.MaxDistance = S.MarkerDistance
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	label.BackgroundTransparency = 0.3
	label.TextColor3 = Color3.fromRGB(255, 220, 120)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = "📦" -- the icon finds it from far; no words on the crate (2026-12-11)
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	gui.Parent = crate

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Supply drop"
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = S.Reach
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false -- on when it lands
	prompt.Parent = crate
	prompt.Triggered:Connect(function(player: Player)
		open(player, crate)
	end)
	return crate
end

function SupplyDropService.Current(): BasePart?
	return if current and current.Parent then current else nil
end

function SupplyDropService.Clear()
	clear()
end

function SupplyDropService.Drop(nearRaft: Model?, landAt: Vector3?, windFrom: Vector3?): boolean
	if current then
		return false
	end
	local raft = nearRaft
	if not raft or not raft.Parent then
		local list = playedRafts()
		if #list == 0 then
			return false
		end
		raft = list[rng:NextInteger(1, #list)]
	end
	assert(raft)
	local coreY = (raft:GetAttribute("OriginY") :: number?) or Config.RAFT_DECK_Y
	local core = Vector3.new((raft:GetAttribute("OriginX") :: number?) or 0, coreY, (raft:GetAttribute("OriginZ") :: number?) or 0)
	local angle = rng:NextNumber(0, 2 * math.pi)
	local dist = rng:NextNumber(S.MinDistance, S.MaxDistance)
	local seaY = coreY + Config.WATER_SURFACE_OFFSET
	local land = landAt or core + Vector3.new(math.cos(angle) * dist, seaY - coreY + S.CrateSize.Y * 0.3, math.sin(angle) * dist)

	local crate = build(land + (windFrom or Vector3.zero) + Vector3.new(0, S.FallHeight, 0))
	crate.Parent = folder
	current = crate
	landed = false
	lastDrop = os.clock()

	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and atSea(player) then
			HitMarkerService.Show(player, root.Position + Vector3.new(0, 4, 0), "📦 Supply drop incoming! Look for the red smoke")
		end
	end

	local goal = CFrame.new(land) * crate.CFrame.Rotation
	local tween = TweenService:Create(crate, TweenInfo.new(S.FallSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = goal })
	tween.Completed:Connect(function()
		if current ~= crate then
			return
		end
		landed = true
		local chute = crate:FindFirstChild("Chute")
		if chute then
			chute:Destroy()
		end
		local prompt = crate:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Enabled = true
		end
		task.delay(S.LifeSeconds, function()
			if current == crate then
				clear()
			end
		end)
	end)
	tween:Play()
	return true
end

local function check()
	if current or workspace:GetAttribute("IsNight") == true then
		return
	end
	if os.clock() - lastDrop < S.CooldownSeconds then
		return
	end
	if rng:NextNumber() < S.Chance then
		SupplyDropService.Drop(nil)
	end
end

function SupplyDropService.Init()
	folder = Instance.new("Folder")
	folder.Name = "SupplyDrops"
	folder.Parent = workspace
	-- First drop no sooner than FirstWaitSeconds after the server starts.
	lastDrop = os.clock() - S.CooldownSeconds + S.FirstWaitSeconds
	if RunService:IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "SupplyDropDebug"
		debug.OnInvoke = function(command: string, player: Player?): boolean
			if command == "Drop" then
				local who = player or Players:GetPlayers()[1]
				return SupplyDropService.Drop(who and RaftService.GetPlayRaft(who))
			elseif command == "Open" and player and current then
				return open(player, current) -- same checks as the prompt
			end
			return false
		end
		debug.Parent = ServerStorage
	end
end

function SupplyDropService.Start()
	while true do
		task.wait(S.CheckSeconds)
		check()
	end
end

return SupplyDropService
