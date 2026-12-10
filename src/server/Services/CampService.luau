--!strict
-- Hank's camp (brother A 2026-12-09: "one closer with a starter NPC that helps, give it a character").
-- Hank ran Sunny Bay Gas, the closest place to every raft. He stayed "to keep a light on for the boats": a little
-- plank float by the gas station with two burning torches, a safe circle of its own. He is the first person a new
-- crew meets. Talk to him (prompt): the first time he gives you a Torch and tells you what light is for; after that
-- a tip each time. Places further out have no light: that is where it gets dangerous.
-- Found, not given (brother A 2026-12-09): each raft's sea gets C.PerRaft camps, each a random helper by a random
-- place (Places.luau), removed with the raft. Coming within C.FoundDistance the first time: the helper waves and
-- Remotes.Shop ("Found", name) pops "You found <name>!" on that player's screen.
-- He is also the trader (brother A 2026-12-09 "chests give currency for a trader"): prompt "Trade" opens his shelf
-- (Config.TRADER_ITEMS, always the same three, also in workspace attribute "TraderStock"). Remotes.Shop:
--   client -> server: ("Buy", item); server -> client: ("Open") | ("Buy", ok, reason)
-- The server checks: Hank of your raft within TRADER_DISTANCE, the item on the shelf now, enough Coins, tank limit.
-- He turns to face the nearest player and has a 🛒 sign over his head (research: NPC icons show what they do).
-- Not always Hank (brother A 2026-12-09): camps pick from C.Helpers at random, no two the same in one sea.
-- The NPC model is named "Helper" (attribute HelperName); the camp model has attribute "Helper" too.
-- MISSING board (99 Nights' missing-kid posters, brother A 2026-12-09): raft attribute "Missing" = "Name:Place,..."
-- (this sea's helpers and where they are); raft attribute "Met_<Name without spaces>" = true once anyone of the crew found them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))

local CampService = {}

local C = Config.CAMP
local folder: Folder
local camps: { [Model]: { Model } } = {} -- raft -> its camps
local found: { [Player]: { [Model]: boolean } } = {} -- camps a player has come close to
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

local function onStock(item: string): boolean
	return traderDef(item) ~= nil -- the shelf never changes (brother A 2026-12-09)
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
		say(hank, (string.gsub(C.FirstLine, "{name}", tostring(hank:GetAttribute("HelperName") or "Hank"))))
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
	for _, list in camps do
		for _, camp in list do
			local hank = camp:FindFirstChild("Helper") :: Model?
			if hank and (hank:GetPivot().Position - root.Position).Magnitude <= Config.TRADER_DISTANCE then
				return hank
			end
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
	elseif item == "Medkit" and InventoryService.Get(player, "Medkit") >= Config.MEDKIT_MAX then
		reason = "have max"
	elseif item == "SupplyDrop" and not RaftService.GetPlayRaft(player) then
		reason = "no raft"
	elseif item ~= "SupplyDrop" and not InventoryService.HasRoom(player, item) then
		reason = "bag full"
	end
	if reason then
		shopEvent:FireClient(player, "Buy", false, reason)
		return
	end
	InventoryService.Remove(player, "Coins", def.Price)
	if item == "SupplyDrop" then
		CarryService.SupplyDrop(RaftService.GetPlayRaft(player) :: Model) -- the helicopter
	else
		InventoryService.Add(player, item, def.Amount)
	end
	shopEvent:FireClient(player, "Buy", true, item)
	if hank then
		say(hank, "Pleasure doing business!")
	end
end


-- A simple hat built from parts, welded to the head.
local function hat(npc: Model, kind: string, color: Color3)
	local head = npc:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local function piece(size: Vector3, offset: CFrame, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = "Hat"
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.CFrame = head.CFrame * offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = p
		w.Parent = p
		p.Parent = npc
		return p
	end
	local top = head.Size.Y / 2
	if kind == "Cap" then
		piece(Vector3.new(1.3, 0.45, 1.3), CFrame.new(0, top + 0.1, 0))
		piece(Vector3.new(1.2, 0.12, 0.7), CFrame.new(0, top - 0.05, -0.85))
	elseif kind == "Straw" then
		piece(Vector3.new(0.2, 2.6, 2.6), CFrame.new(0, top - 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		piece(Vector3.new(0.6, 1.3, 1.3), CFrame.new(0, top + 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
	elseif kind == "Nurse" then
		local c = piece(Vector3.new(1, 0.4, 0.5), CFrame.new(0, top + 0.15, -0.2))
		c.Color = Color3.new(1, 1, 1)
		local cross = piece(Vector3.new(0.3, 0.3, 0.05), CFrame.new(0, top + 0.15, -0.46))
		cross.Color = Color3.fromRGB(220, 40, 50)
	elseif kind == "Bucket" then
		piece(Vector3.new(0.7, 1.4, 1.4), CFrame.new(0, top + 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		piece(Vector3.new(0.12, 2, 2), CFrame.new(0, top - 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
	elseif kind == "Paper" then
		piece(Vector3.new(1.3, 0.6, 0.6), CFrame.new(0, top + 0.25, 0))
	elseif kind == "Band" then
		piece(Vector3.new(1.25, 0.25, 1.25), CFrame.new(0, top - 0.25, 0))
		local whistle = piece(Vector3.new(0.25, 0.2, 0.4), CFrame.new(0.2, -top - 0.6, -0.6))
		whistle.Color = Color3.fromRGB(200, 200, 210)
	end
end

local function buildCamp(raft: Model, entry: any, who: any): Model?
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
	camp.Name = `HelperCamp_{raft.Name}_{entry.Name}`
	camp:SetAttribute("RaftName", raft.Name)
	camp:SetAttribute("Place", entry.Name)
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
	signText.Text = who.Sign
	signText.Parent = signGui
	signGui.Parent = sign
	part(camp, "Cooler", Vector3.new(2.6, 1.6, 1.6), face * CFrame.new(3, 1.9, 2), Color3.fromRGB(236, 236, 230), Enum.Material.Plastic)
	local top = deck.Position.Y + deck.Size.Y / 2
	torchPost(camp, (face * CFrame.new(-7, 0, -5)).Position + Vector3.new(0, top - at.Y, 0))
	torchPost(camp, (face * CFrame.new(7, 0, -5)).Position + Vector3.new(0, top - at.Y, 0))

	-- Hank: the helper's Studio AI actor (ReplicatedStorage.CutsceneActors, real clothes and face, same as in the
	-- movie) if there is one, else a body in the helper's colours with a code-built hat.
	local actors = ReplicatedStorage:FindFirstChild("CutsceneActors")
	local actorSrc = actors and actors:FindFirstChild(who.Name)
	local fromActor = actorSrc ~= nil and actorSrc:IsA("Model") and actorSrc:FindFirstChildOfClass("Humanoid") ~= nil and actorSrc:FindFirstChild("HumanoidRootPart") ~= nil
	local ok, hank = pcall(function()
		if fromActor then
			local m = (actorSrc :: Model):Clone()
			for _, d in m:GetDescendants() do
				if d:IsA("LuaSourceContainer") then
					d:Destroy()
				end
			end
			return m
		end
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = who.Skin
		desc.TorsoColor = who.Shirt
		desc.LeftArmColor = who.Skin
		desc.RightArmColor = who.Skin
		desc.LeftLegColor = who.Pants
		desc.RightLegColor = who.Pants
		desc.HeightScale = who.Height
		desc.DepthScale = who.Height
		desc.WidthScale = if who.Name == "Coach Dale" then 1.15 else 1
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and hank then
		hank.Name = "Helper"
		hank:SetAttribute("HelperName", who.Name)
		camp:SetAttribute("Helper", who.Name)
		if not fromActor then
			hat(hank, who.Hat, who.HatColor)
		end
		local root = hank:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.Anchored = true
		end
		local humanoid = hank:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayName = who.Name
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
			humanoid.NameDisplayDistance = 60
		end
		local hipHeight = if humanoid then humanoid.HipHeight else 2
		local rootHalf = if root then root.Size.Y / 2 else 1
		hank:PivotTo(face * CFrame.new(0, top - at.Y + hipHeight + rootHalf, 1))
		if fromActor then
			-- an AI actor's pivot is not at its hips: stand it on the deck by its feet, and give it the idle loop
			-- (it comes in a T-pose)
			local box, size = hank:GetBoundingBox()
			hank:PivotTo(hank:GetPivot() + Vector3.new(0, top - (box.Position.Y - size.Y / 2), 0))
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			if humanoid and not animator then
				animator = Instance.new("Animator")
				animator.Parent = humanoid
			end
			if animator then
				-- started only once the camp is in the world, or it never reaches the players' screens
				local actorModel = hank :: Model
				task.spawn(function()
					while actorModel.Parent and not actorModel:IsDescendantOf(workspace) do
						task.wait(0.2)
					end
					if not actorModel.Parent then
						return
					end
					local anim = Instance.new("Animation")
					anim.AnimationId = "rbxassetid://" .. Config.CUTSCENE_ANIMS.Idle
					local ok2, track = pcall(function()
						return (animator :: Animator):LoadAnimation(anim)
					end)
					if ok2 and track then
						track.Looped = true
						track:Play()
					end
				end)
			end
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Talk"
		prompt.ObjectText = who.Name
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 14
		prompt.Parent = root or hank
		prompt.Triggered:Connect(function(player)
			onTalk(player, hank)
		end)
		local trade = Instance.new("ProximityPrompt")
		trade.ActionText = "Trade"
		trade.ObjectText = "Shop"
		trade.KeyboardKeyCode = Enum.KeyCode.F
		trade.RequiresLineOfSight = false
		trade.MaxActivationDistance = 14
		trade.UIOffset = Vector2.new(0, 70) -- under "Talk"
		trade.Parent = root or hank
		trade.Triggered:Connect(function(player)
			if player:GetAttribute("MetHank") ~= true then
				onTalk(player, hank) -- meet him first: the gift
			end
			shopEvent:FireClient(player, "Open", who.Name)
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
					local lines = table.clone(C.IdleLines)
					table.insert(lines, who.Line)
					say(hank, lines[rng:NextInteger(1, #lines)])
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
	for raft, list in camps do
		if not raft.Parent then
			for _, camp in list do
				camp:Destroy()
			end
			camps[raft] = nil
		end
	end
	for _, raft in rafts:GetChildren() do
		if raft:IsA("Model") and not camps[raft] and raft:GetAttribute("OriginX") ~= nil then
			-- Random places and random people, no repeats in one sea.
			local places = table.clone(Places.List())
			local people = table.clone(C.Helpers)
			local list, missing = {}, {}
			for _ = 1, math.min(C.PerRaft or 1, #places, #people) do
				local entry = table.remove(places, rng:NextInteger(1, #places))
				local who = table.remove(people, rng:NextInteger(1, #people))
				local camp = buildCamp(raft, entry, who)
				if camp then
					table.insert(list, camp)
					table.insert(missing, `{who.Name}:{entry.Name}`)
				end
			end
			camps[raft] = list
			raft:SetAttribute("Missing", table.concat(missing, ",")) -- the MISSING board (MissingBoard.client)
		end
	end
end

-- A resumed run (ResumeService): this raft's sea gets back the same helpers at the same places ("Name:Place,...").
function CampService.Rebuild(raft: Model, missing: string)
	for _, camp in camps[raft] or {} do
		camp:Destroy()
	end
	local list, kept = {}, {}
	for _, pair in string.split(missing, ",") do
		local who, place = string.match(pair, "^(.-):(.*)$")
		local helper, entry = nil, nil
		for _, h in C.Helpers do
			if h.Name == who then
				helper = h
			end
		end
		for _, e in Places.List() do
			if e.Name == place then
				entry = e
			end
		end
		if helper and entry then
			local camp = buildCamp(raft, entry, helper)
			if camp then
				table.insert(list, camp)
				table.insert(kept, `{who}:{place}`)
			end
		end
	end
	camps[raft] = list
	raft:SetAttribute("Missing", table.concat(kept, ","))
end

function CampService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Camps"
	folder.Parent = workspace
	Players.PlayerRemoving:Connect(function(player)
		lastTalk[player] = nil
		tipIndex[player] = nil
		lastBuy[player] = nil
		found[player] = nil
	end)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local names = {}
	for _, d in Config.TRADER_ITEMS do
		table.insert(names, d.Item)
	end
	workspace:SetAttribute("TraderStock", table.concat(names, ","))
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
			task.wait(2)
		end
	end)
	-- Hank turns to the nearest player close by (research: NPCs that notice you feel alive).
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, list in camps do
				for _, camp in list do
				local hank = camp:FindFirstChild("Helper") :: Model?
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
					-- Found: the first time a player comes close, a wave and a pop on their screen.
					for _, p in Players:GetPlayers() do
						local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local mine = found[p]
						if r and not (mine and mine[camp]) and (r.Position - at.Position).Magnitude <= (C.FoundDistance or 45) then
							mine = mine or {}
							mine[camp] = true
							found[p] = mine
							local name = tostring(hank:GetAttribute("HelperName") or "a helper")
							shopEvent:FireClient(p, "Found", name)
							local raftName = camp:GetAttribute("RaftName")
							local raftsFolder = workspace:FindFirstChild("Rafts")
							local home = raftsFolder and typeof(raftName) == "string" and raftsFolder:FindFirstChild(raftName)
							local key = "Met_" .. string.gsub(name, "[^%w_]", "") -- attribute names can't have spaces ("Nurse June")
							if home and home:GetAttribute(key) ~= true then
								home:SetAttribute(key, true) -- the crew's MISSING board shows them FOUND
							end
							say(hank, `Hey! Over here! I'm {name}!`)
						end
					end
				end
				end
			end
		end
	end)
end

return CampService
