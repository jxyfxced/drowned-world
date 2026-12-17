--!strict
-- Chests to loot in the sunken town (brother A 2026-12-09: "have chests to loot, every chest gives you a certain
-- amount of currency for a trader"). Layout from SunkenTown.luau (the same on server and client), one set per crew
-- raft in workspace.Chests. Three tiers (Config.CHEST_TIERS): Crate (in every drowned house and on the sea floor),
-- Lockbox (first house of each place), Gold Safe (deep at the back of a house). Hold the prompt to open: coins for
-- the opener and every crewmate within CHEST_SHARE_DISTANCE (research: shared loot keeps crews together). The chest
-- stays open (lid up, no glow) until its Respawn time. The server checks the raft and the distance (the prompt's).
-- Coins are the inventory item "Coins" (takes no bag slot), so they save with the run.
--
-- Server API: ChestService.ChestsFor(raft): { Model }
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SunkenTown = require(Shared:WaitForChild("SunkenTown"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local ChestService = {}

local folder: Folder
local chestsByRaft: { [Model]: { Model } } = {}
local rng = Random.new()

local function originOf(raft: Model): Vector3?
	-- The sunken town is laid out round the crew's town centre (the raft starts somewhere inside it).
	local x, z = raft:GetAttribute("TownX") or raft:GetAttribute("OriginX"), raft:GetAttribute("TownZ") or raft:GetAttribute("OriginZ")
	if typeof(x) == "number" and typeof(z) == "number" then
		return Vector3.new(x, 0, z)
	end
	return nil
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function lidOpenCFrame(base: BasePart, lid: BasePart): CFrame
	local top = base.CFrame * CFrame.new(0, base.Size.Y / 2, base.Size.Z / 2)
	return top * CFrame.Angles(math.rad(-100), 0, 0) * CFrame.new(0, lid.Size.Y / 2, -lid.Size.Z / 2)
end

local function setOpen(chest: Model, open: boolean)
	chest:SetAttribute("Open", open)
	local lid = chest:FindFirstChild("Lid") :: BasePart?
	local base = chest:FindFirstChild("Base") :: BasePart?
	if lid and base then
		if open then
			-- ChestOpen.client swings the lid open (hinge tween + sparkle); the server's lid follows a beat later,
			-- so the swing isn't cut short and late joiners still see it open.
			task.delay(Config.CHEST_LID_SECONDS + 0.1, function()
				if chest:GetAttribute("Open") == true and lid.Parent then
					lid.CFrame = lidOpenCFrame(base, lid)
				end
			end)
		else
			lid.CFrame = base.CFrame * CFrame.new(0, base.Size.Y / 2 + lid.Size.Y / 2, 0)
		end
	end
	local glow = chest:FindFirstChild("Glow", true)
	if glow and glow:IsA("PointLight") then
		glow.Enabled = not open
	end
	local bubbles = chest:FindFirstChild("Bubbles", true)
	if bubbles and bubbles:IsA("ParticleEmitter") then
		bubbles.Enabled = not open
	end
	local prompt = chest:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		prompt.Enabled = not open
	end
end

local function open(player: Player, chest: Model, raft: Model)
	if chest:GetAttribute("Open") == true or RaftService.GetPlayRaft(player) ~= raft then
		return
	end
	local tier = (Config.CHEST_TIERS :: any)[chest:GetAttribute("Tier")]
	if not tier then
		return
	end
	chest:SetAttribute("OpenedBy", player.UserId)
	setOpen(chest, true)
	local tierName = chest:GetAttribute("Tier")
	local placeName = chest:GetAttribute("Place")
	if tierName == "Lockbox" then
		RaftService.GrantSubPart(raft, "SubFrame", player)
	elseif tierName == "Safe" then
		if placeName == "Mall" or placeName == "Clinic" or placeName == "School" then
			RaftService.GrantSubPart(raft, "SubDome", player)
		elseif placeName == "DeepwellRig" then
			RaftService.GrantSubPart(raft, "SubCore", player)
		end
	end
	local coins = rng:NextInteger(tier.Coins[1], tier.Coins[2])
	local at = chest:GetPivot().Position
	if tier.Gives and InventoryService.Get(player, tier.Gives) <= 0 then
		-- The opener's first time: the special find instead of coins.
		InventoryService.Add(player, tier.Gives, 1)
		player:SetAttribute("LastChest", `{chest:GetAttribute("Tier")}|0|{os.clock()}|{tier.Gives}`)
		task.delay(tier.Respawn, function()
			if chest.Parent then
				setOpen(chest, false)
			end
		end)
		return
	end
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and RaftService.GetPlayRaft(p) == raft and (p == player or (root.Position - at).Magnitude <= Config.CHEST_SHARE_DISTANCE) then
			local fb = tonumber(p:GetAttribute("FriendBonus")) or 1
			local payout = if fb > 1 then math.max(coins, math.round(coins * fb)) else coins
			InventoryService.Add(p, "Coins", payout)
			p:SetAttribute("LastChest", `{chest:GetAttribute("Tier")}|{payout}|{os.clock()}`)
		end
	end
	-- A Lock Pick now and then from the better chests (Config.BOAT_THEFT: takes another crew's boat).
	local pickChance = tonumber(tier.LockPickChance) or 0
	if pickChance > 0 and rng:NextNumber() < pickChance and InventoryService.Get(player, "LockPick") < Config.BOAT_THEFT.MaxPicks then
		InventoryService.Add(player, "LockPick", 1)
	end
	-- A hat for your gull now and then (Config.PET_HAT, kept idea 10).
	if rng:NextNumber() < Config.PET_HAT.FindChance then
		local ok, PetService = pcall(require, script.Parent:WaitForChild("PetService") :: ModuleScript)
		if ok then
			(PetService :: any).GiveHat(player)
		end
	end
	task.delay(tier.Respawn, function()
		if chest.Parent then
			setOpen(chest, false)
		end
	end)
end

local function makeChest(raft: Model, origin: Vector3, info: SunkenTown.Chest): Model
	local tier = (Config.CHEST_TIERS :: any)[info.tier]
	local m = Instance.new("Model")
	m.Name = "Chest"
	local big = info.tier == "Safe"
	local size = if big then Vector3.new(4.4, 3.0, 3.0)
		elseif info.tier == "Lockbox" then Vector3.new(3.8, 2.6, 2.6)
		elseif info.tier == "Locker" then Vector3.new(3.8, 2.7, 2.6)
		else Vector3.new(3.5, 2.4, 2.4)
	local cf = CFrame.new(origin + info.offset) * CFrame.Angles(0, math.rad((#info.id * 37) % 360), 0)
	local base = part(m, "Base", size, cf, tier.Color, Enum.Material.SmoothPlastic)
	base.CanCollide = true
	base.Transparency = 1
	local lid = part(m, "Lid", Vector3.new(size.X, 0.7, size.Z), cf * CFrame.new(0, size.Y / 2 + 0.35, 0), tier.Color:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.SmoothPlastic)
	lid.Transparency = 1
	local band = part(m, "Band", Vector3.new(size.X + 0.1, 0.3, size.Z + 0.1), cf * CFrame.new(0, size.Y * 0.15, 0), tier.Glow, Enum.Material.Neon)
	band.Transparency = 0.65
	-- Attach 3D PBR SunkenChest mesh tinted by rarity tier (Crate, Lockbox, Safe, Locker)
	task.spawn(function()
		local ok, mp = pcall(function()
			return game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri("rbxassetid://92633896368561"), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and mp and m.Parent then
			mp.Name = "ChestPbrMesh"
			mp.Anchored = true
			mp.CanCollide = false
			mp.Size = size
			mp.CFrame = cf * CFrame.new(0, size.Y * 0.1, 0)
			mp.TextureID = "rbxassetid://104491012907275"
			mp.Color = tier.Color
			mp.Material = Enum.Material.SmoothPlastic
			mp.Parent = m
		elseif m.Parent then
			base.Transparency = 0
			lid.Transparency = 0
		end
	end)
	m.PrimaryPart = base
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = tier.Glow
	light.Range = if big then 18 else 12
	light.Brightness = if big then 3 else 1.8
	light.Parent = base
	-- Bubbles rising from it: you can spot a chest from the surface (research: Sea of Thieves / Raft signposting).
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Texture = "rbxasset://textures/particles/smoke_main.dds" -- soft bubbles/mist, not sparkles (brother A 2026-12-10)
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	bubbles.Size = NumberSequence.new(0.5, 0.9)
	bubbles.Transparency = NumberSequence.new(0.2, 1)
	bubbles.Lifetime = NumberRange.new(4, 6)
	bubbles.Speed = NumberRange.new(6, 9)
	bubbles.SpreadAngle = Vector2.new(10, 10)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Rate = if big then 6 else 3
	bubbles.Parent = base
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = tier.Title
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = tier.Hold
	prompt.MaxActivationDistance = Config.CHEST_PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	prompt.Triggered:Connect(function(player)
		open(player, m, raft)
	end)
	m:SetAttribute("Tier", info.tier)
	m:SetAttribute("ChestId", info.id)
	m:SetAttribute("Place", info.place)
	m:SetAttribute("RaftName", raft.Name)
	m:SetAttribute("Open", false)
	m.Parent = folder
	return m
end

local function makeChests(raft: Model)
	local origin = originOf(raft)
	if not origin or chestsByRaft[raft] then
		return
	end
	local list = {}
	chestsByRaft[raft] = list
	for i, info in SunkenTown.Chests() do
		table.insert(list, makeChest(raft, origin, info))
		if i % 10 == 0 then
			task.wait()
		end
	end
end

function ChestService.ChestsFor(raft: Model): { Model }
	return chestsByRaft[raft] or {}
end

-- One more chest for this crew at a world point (its middle), e.g. on an outer-ring place (OuterRingService). Same
-- tiers, prompt, coins and respawn as the sunken-town chests. parent: where it lives (destroyed with it); it is not
-- in ChestsFor(raft).
function ChestService.Add(raft: Model, at: Vector3, tier: string, id: string, place: string, parent: Instance): Model
	local m = makeChest(raft, Vector3.zero, { id = id, place = place, offset = at, tier = tier })
	m.Parent = parent
	return m
end

function ChestService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Chests"
	folder.Parent = workspace
end

function ChestService.Start()
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if raft:IsA("Model") then
			task.defer(makeChests, raft)
			raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
				makeChests(raft)
			end)
			raft.AncestryChanged:Connect(function()
				if not raft.Parent then
					for _, c in chestsByRaft[raft] or {} do
						c:Destroy()
					end
					chestsByRaft[raft] = nil
				end
			end)
		end
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, raft in rafts:GetChildren() do
		onRaft(raft)
	end
end

return ChestService
