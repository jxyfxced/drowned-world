--!strict
-- Hank's camp (brother A 2026-12-09: "one closer with a starter NPC that helps, give it a character").
-- Hank ran Sunny Bay Gas, the closest place to every raft. He stayed "to keep a light on for the boats": a little
-- plank float by the gas station with two burning torches, a safe circle of its own. He is the first person a new
-- crew meets. Talk to him (prompt): the first time he gives you a Torch and tells you what light is for; after that
-- a tip each time. Places further out have no light: that is where it gets dangerous.
-- One camp per raft, built where that raft's gas station is (Places.luau), removed with the raft.
-- He is also the trader (brother A 2026-12-09 "chests give currency for a trader"): prompt "Trade" opens his shelf
-- (Config.TRADER_ITEMS, TRADER_SHOW at a time, a new shelf every TRADER_ROTATE s, shown to all in workspace attribute
-- "TraderStock" = "Fish,Torch,AirTank" and "TraderNext" = os.time() of the next shelf). Remotes.Shop:
--   client -> server: ("Buy", item); server -> client: ("Open") | ("Buy", ok, reason)
-- The server checks: Hank of your raft within TRADER_DISTANCE, the item on the shelf now, enough Coins, tank limit.
-- He turns to face the nearest player and has a 🛒 sign over his head (research: NPC icons show what they do).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local CampService = {}

local C = Config.CAMP
local folder: Folder
local camps: { [Model]: Model } = {} -- raft -> camp
local lastTalk: { [Player]: number } = {}
local tipIndex: { [Player]: number } = {}
local rng = Random.new()
local shopEvent: RemoteEvent
local lastBuy: { [Player]: number } = {}

local function traderDef(item: string): any
	for _, d in Config.TRADER_ITEMS do
		if d.Item == item then
			return d
		end
	end
	return nil
end

-- A new shelf every TRADER_ROTATE seconds: one of the two cheapest things always, plus others at random.
local function rotateStock()
	local items = Config.TRADER_ITEMS
	local pick = Random.new(os.time() // Config.TRADER_ROTATE)
	local cheap = items[pick:NextInteger(1, 2)].Item
	local rest = {}
	for _, d in items do
		if d.Item ~= cheap then
			table.insert(rest, d.Item)
		end
	end
	local stock = { cheap }
	while #stock < Config.TRADER_SHOW and #rest > 0 do
		table.insert(stock, table.remove(rest, pick:NextInteger(1, #rest)) :: string)
	end
	workspace:SetAttribute("TraderStock", table.concat(stock, ","))
	workspace:SetAttribute("TraderNext", (os.time() // Config.TRADER_ROTATE + 1) * Config.TRADER_ROTATE)
end

local function onStock(item: string): boolean
	for word in string.gmatch((workspace:GetAttribute("TraderStock") :: string?) or "", "[^,]+") do
		if word == item then
			return true
		end
	end
	return false
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function torchPost(parent: Instance, at: Vector3)
	part(parent, "Stick", Vector3.new(0.6, 5, 0.6), CFrame.new(at + Vector3.new(0, 2.5, 0)), Color3.fromRGB(120, 82, 50), Enum.Material.Wood)
	local flame = part(parent, "Flame", Vector3.new(0.8, 1.3, 0.8), CFrame.new(at + Vector3.new(0, 5.6, 0)), Color3.fromRGB(255, 170, 80), Enum.Material.Neon)
	flame.CanCollide = false
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 6
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 80)
	light.Range = 24
	light.Brightness = 1.6
	light.Parent = flame
end

local function say(hank: Model, text: string)
	local head = hank:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("SayBubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SayBubble"
	gui.Size = UDim2.fromOffset(260, 56)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 90
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.new(1, 1, 1)
	label.TextColor3 = Color3.fromRGB(30, 40, 60)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = head
	task.delay(5, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

local function onTalk(player: Player, hank: Model)
	local now = os.clock()
	if now - (lastTalk[player] or 0) < 1.5 then
		return
	end
	lastTalk[player] = now
	if player:GetAttribute("MetHank") ~= true then
		player:SetAttribute("MetHank", true)
		InventoryService.Add(player, "Torch", C.GiftTorches)
		say(hank, C.FirstLine)
		return
	end
	local i = (tipIndex[player] or 0) % #C.Tips + 1
	tipIndex[player] = i
	say(hank, C.Tips[i])
end

local function nearHank(player: Player): Model?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	for _, camp in camps do
		local hank = camp:FindFirstChild("Hank") :: Model?
		if hank and (hank:GetPivot().Position - root.Position).Magnitude <= Config.TRADER_DISTANCE then
			return hank
		end
	end
	return nil
end

local function buy(player: Player, item: any)
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.3 then
		return
	end
	lastBuy[player] = now
	if typeof(item) ~= "string" then
		return
	end
	local def = traderDef(item)
	local hank = nearHank(player)
	local reason: string? = nil
	if not def then
		reason = "not sold"
	elseif not hank then
		reason = "too far"
	elseif not onStock(item) then
		reason = "sold out"
	elseif InventoryService.Get(player, "Coins") < def.Price then
		reason = "need coins"
	elseif item == "AirTank" and InventoryService.Get(player, "AirTank") >= Config.AIR_TANK_MAX then
		reason = "have max"
	elseif not InventoryService.HasRoom(player, item) then
		reason = "bag full"
	end
	if reason then
		shopEvent:FireClient(player, "Buy", false, reason)
		return
	end
	InventoryService.Remove(player, "Coins", def.Price)
	InventoryService.Add(player, item, def.Amount)
	shopEvent:FireClient(player, "Buy", true, item)
	if hank then
		say(hank, "Pleasure doing business!")
	end
end

local function buildCamp(raft: Model): Model?
	local entry
	for _, e in Places.List() do
		if e.Name == C.Place then
			entry = e
		end
	end
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if not entry or typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return nil
	end
	local radius = Places.Radius(entry)
	local dist = math.max(C.MinDistance, entry.Distance - radius - C.Gap)
	local surface = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local at = Vector3.new(ox, surface, oz) + Places.Offset(entry.Bearing, dist)
	local toRaft = Vector3.new(ox, surface, oz) - at
	local face = CFrame.lookAt(at, at + Vector3.new(toRaft.X, 0, toRaft.Z))

	local camp = Instance.new("Model")
	camp.Name = `HankCamp_{raft.Name}`
	-- A plank float on barrels.
	local deck = part(camp, "Deck", Vector3.new(16, 1, 12), face * CFrame.new(0, 0.6, 0), Color3.fromRGB(160, 118, 76), Enum.Material.WoodPlanks)
	for _, off in { Vector3.new(-6, -0.4, -4), Vector3.new(6, -0.4, -4), Vector3.new(-6, -0.4, 4), Vector3.new(6, -0.4, 4) } do
		local barrel = part(camp, "Barrel", Vector3.new(3, 2.4, 2.4), face * CFrame.new(off) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(46, 92, 150), Enum.Material.Plastic)
		barrel.Shape = Enum.PartType.Cylinder
	end
	-- A gas-station sign leaning on a crate, two torches, a cooler to sit on.
	part(camp, "Crate", Vector3.new(3, 3, 3), face * CFrame.new(-4.5, 2.6, 3), Color3.fromRGB(176, 142, 96), Enum.Material.Wood)
	local sign = part(camp, "Sign", Vector3.new(5, 3, 0.3), face * CFrame.new(-4.5, 4.6, 4.6) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(230, 60, 50), Enum.Material.SmoothPlastic)
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Front
	local signText = Instance.new("TextLabel")
	signText.Size = UDim2.fromScale(1, 1)
	signText.BackgroundTransparency = 1
	signText.TextColor3 = Color3.new(1, 1, 1)
	signText.Font = Enum.Font.FredokaOne
	signText.TextScaled = true
	signText.Text = "HANK'S · OPEN"
	signText.Parent = signGui
	signGui.Parent = sign
	part(camp, "Cooler", Vector3.new(2.6, 1.6, 1.6), face * CFrame.new(3, 1.9, 2), Color3.fromRGB(236, 236, 230), Enum.Material.Plastic)
	local top = deck.Position.Y + deck.Size.Y / 2
	torchPost(camp, (face * CFrame.new(-7, 0, -5)).Position + Vector3.new(0, top - at.Y, 0))
	torchPost(camp, (face * CFrame.new(7, 0, -5)).Position + Vector3.new(0, top - at.Y, 0))

	-- Hank.
	local ok, hank = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = Color3.fromRGB(196, 140, 100)
		desc.TorsoColor = Color3.fromRGB(70, 110, 170)
		desc.LeftArmColor = Color3.fromRGB(196, 140, 100)
		desc.RightArmColor = Color3.fromRGB(196, 140, 100)
		desc.LeftLegColor = Color3.fromRGB(60, 60, 70)
		desc.RightLegColor = Color3.fromRGB(60, 60, 70)
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and hank then
		hank.Name = "Hank"
		local root = hank:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.Anchored = true
		end
		local humanoid = hank:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayName = "Hank"
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
			humanoid.NameDisplayDistance = 60
		end
		local hipHeight = if humanoid then humanoid.HipHeight else 2
		local rootHalf = if root then root.Size.Y / 2 else 1
		hank:PivotTo(face * CFrame.new(0, top - at.Y + hipHeight + rootHalf, 1))
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Talk"
		prompt.ObjectText = "Hank"
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 14
		prompt.Parent = root or hank
		prompt.Triggered:Connect(function(player)
			onTalk(player, hank)
		end)
		local trade = Instance.new("ProximityPrompt")
		trade.ActionText = "Trade"
		trade.ObjectText = "Hank's shop"
		trade.KeyboardKeyCode = Enum.KeyCode.F
		trade.RequiresLineOfSight = false
		trade.MaxActivationDistance = 14
		trade.UIOffset = Vector2.new(0, 70) -- under "Talk"
		trade.Parent = root or hank
		trade.Triggered:Connect(function(player)
			if player:GetAttribute("MetHank") ~= true then
				onTalk(player, hank) -- meet him first: the gift
			end
			shopEvent:FireClient(player, "Open")
		end)
		-- What he does, over his head: a cart sign.
		local sign = Instance.new("BillboardGui")
		sign.Name = "ShopSign"
		sign.Size = UDim2.fromOffset(46, 46)
		sign.StudsOffset = Vector3.new(0, 4.6, 0)
		sign.MaxDistance = 120
		sign.Parent = hank:FindFirstChild("Head") or root or hank
		local icon = Instance.new("TextLabel")
		icon.Size = UDim2.fromScale(1, 1)
		icon.BackgroundColor3 = Color3.fromRGB(255, 205, 70)
		icon.Text = "🛒"
		icon.TextScaled = true
		icon.Parent = sign
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = icon
		hank.Parent = camp
		task.spawn(function()
			while hank.Parent do
				task.wait(rng:NextNumber(C.IdleTalkMin, C.IdleTalkMax))
				if hank.Parent then
					say(hank, C.IdleLines[rng:NextInteger(1, #C.IdleLines)])
				end
			end
		end)
	end
	camp:SetAttribute("SafeRadius", C.SafeRadius)
	camp.Parent = folder
	return camp
end

local function refresh()
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return
	end
	for raft, camp in camps do
		if not raft.Parent then
			camp:Destroy()
			camps[raft] = nil
		end
	end
	for _, raft in rafts:GetChildren() do
		if raft:IsA("Model") and not camps[raft] and raft:GetAttribute("OriginX") ~= nil then
			local camp = buildCamp(raft)
			if camp then
				camps[raft] = camp
			end
		end
	end
end

function CampService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Camps"
	folder.Parent = workspace
	Players.PlayerRemoving:Connect(function(player)
		lastTalk[player] = nil
		tipIndex[player] = nil
		lastBuy[player] = nil
	end)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	shopEvent = Instance.new("RemoteEvent")
	shopEvent.Name = "Shop"
	shopEvent.Parent = remotes
	shopEvent.OnServerEvent:Connect(function(player, action, item)
		if action == "Buy" then
			buy(player, item)
		end
	end)
end

function CampService.Start()
	if not C.Enabled then
		return
	end
	task.spawn(function()
		while true do
			refresh()
			if os.time() >= ((workspace:GetAttribute("TraderNext") :: number?) or 0) then
				rotateStock()
			end
			task.wait(2)
		end
	end)
	-- Hank turns to the nearest player close by (research: NPCs that notice you feel alive).
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, camp in camps do
				local hank = camp:FindFirstChild("Hank") :: Model?
				if hank then
					local at = hank:GetPivot()
					local best, bestD = nil, 20
					for _, p in Players:GetPlayers() do
						local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if r then
							local d = (r.Position - at.Position).Magnitude
							if d < bestD then
								best, bestD = r, d
							end
						end
					end
					if best then
						local target = Vector3.new(best.Position.X, at.Y, best.Position.Z)
						if (target - at.Position).Magnitude > 0.5 then
							hank:PivotTo(CFrame.lookAt(at.Position, target))
						end
					end
				end
			end
		end
	end)
end

return CampService
