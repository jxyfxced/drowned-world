--!strict
-- Raft machines v1 (B-AI 2026-12-09, docs/gear.md): Rain Catcher (water) and Crab Trap (fish / junk).
-- v2: Grill (your smallest fish from the bag, eaten at Config.MACHINES.Grill.Grill times its raw food).
-- Every raft's Hearth floor gets a Machine Board: one server ProximityPrompt per machine kind ("Build <Title>").
-- Building pays Config.MACHINES[kind].Cost from the crew store first, then the builder's bag (all or nothing),
-- needs the campfire at Tier, and puts the machine on the free plain floor (Config.MACHINE_FLOOR_TYPES, no torch,
-- no machine) nearest the fire. Raft piece attributes: "Machine" = kind, "MachineReady" = 0..Cap.
-- Machines make 1 every Every seconds. Prompts on the machine: Rain Catcher "Drink", Crab Trap "Pull trap".
-- The server decides everything (distance, cooldown, own raft, ready count); clients only press prompts.
--
-- Server API:
--   MachineService.Count(raft, kind): number
--   MachineService.Build(player, kind): (boolean, string?)   -- same checks as the board prompt (for tests / A's UI)

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local SupplyBenchService = require(script.Parent:WaitForChild("SupplyBenchService"))
local SurvivalService = require(script.Parent:WaitForChild("SurvivalService"))

local MachineService = {}

local rng = Random.new()
local lastUse: { [Player]: number } = {}
local timers: { [BasePart]: number } = {}
local meshes: { [string]: MeshPart } = {} -- kind -> loaded Config.MACHINE_MODELS mesh (template)

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function prompt(parent: Instance, name: string, action: string, object: string): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = object
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.MaxActivationDistance = Config.MACHINE_USE_DISTANCE
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

-- A tower, decoration or planter fills the floor; a wall on the edge doesn't.
local function addonTakesFloor(p: BasePart): boolean
	local kind = p:GetAttribute("Addon")
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	return info ~= nil and not info.Edge
end

function MachineService.Count(raft: Model, kind: string): number
	local n = 0
	for _, p in raft:GetChildren() do
		if p:GetAttribute("Machine") == kind then
			n += 1
		end
	end
	return n
end

local function near(player: Player, at: BasePart): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and (root.Position - at.Position).Magnitude <= Config.MACHINE_USE_DISTANCE + 4
end

local function cooled(player: Player): boolean
	local now = os.clock()
	if now - (lastUse[player] or 0) < Config.MACHINE_USE_COOLDOWN then
		return false
	end
	lastUse[player] = now
	return true
end

local function hearthOf(raft: Model): BasePart?
	for _, p in raft:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("PieceType") == "Hearth" then
			return p
		end
	end
	return nil
end

local function costText(cost: { [string]: number }): string
	local bits = {}
	for item, n in cost do
		table.insert(bits, `{item} {n}`)
	end
	table.sort(bits)
	return table.concat(bits, " · ")
end

local function setText(piece: BasePart)
	local kind = piece:GetAttribute("Machine")
	local info = if typeof(kind) == "string" then Config.MACHINES[kind] else nil
	local pp = piece:FindFirstChild("MachinePrompt", true)
	if not (info and pp and pp:IsA("ProximityPrompt")) then
		return
	end
	local ready = (piece:GetAttribute("MachineReady") :: number?) or 0
	pp.Enabled = ready > 0
	pp.ObjectText = `{info.Icon} {info.Title} ({ready}/{info.Cap})`
end

-- Loads every Config.MACHINE_MODELS mesh once (yields; called from Start in its own thread).
local function loadMeshes()
	for kind, look in Config.MACHINE_MODELS do
		if look.Mesh == "" then
			continue
		end
		local ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if not ok or not result then
			warn("[Machine] mesh did not load, using parts:", kind, result)
			continue
		end
		local mesh = result :: MeshPart
		mesh.TextureID = look.Texture
		mesh.Size = look.MeshSize
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.Massless = true
		meshes[kind] = mesh
	end
end

-- Puts the Studio AI model on the machine and hides the placeholder parts it replaces.
local function addMesh(model: Model, top: CFrame, kind: string)
	local look = Config.MACHINE_MODELS[kind]
	local template = meshes[kind]
	if not (look and template) then
		return
	end
	local hide: { [string]: boolean } = {}
	for _, name in look.Hide do
		hide[name] = true
	end
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and hide[child.Name] then
			child.Transparency = 1
		end
	end
	local mesh = template:Clone()
	mesh.Name = "Look"
	mesh.CFrame = top * CFrame.new(0, look.MeshSize.Y / 2, 0)
	mesh.Parent = model
end

-- The machine's look: placeholder parts, then the Studio AI mesh over them (Config.MACHINE_MODELS).
local function dress(piece: BasePart, kind: string, lookOnly: boolean?)
	local model = Instance.new("Model")
	model.Name = "Machine_" .. kind
	local top = piece.CFrame * CFrame.new(0, piece.Size.Y / 2, 0)
	local body: BasePart
	if kind == "RainCatcher" then
		part("Barrel", Vector3.new(2.6, 3, 2.6), top * CFrame.new(0, 1.5, 0), Color3.fromRGB(40, 110, 190), Enum.Material.Plastic, model)
		for i = 0, 3 do
			local a = i * math.pi / 2 + math.pi / 4
			part("Pole", Vector3.new(0.3, 5, 0.3), top * CFrame.new(math.cos(a) * 2.2, 2.5, math.sin(a) * 2.2), Color3.fromRGB(120, 80, 45), Enum.Material.Wood, model)
		end
		body = part("Tarp", Vector3.new(5, 0.2, 5), top * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, math.rad(6)), Color3.fromRGB(70, 150, 220), Enum.Material.Fabric, model)
		part("Water", Vector3.new(2.2, 0.2, 2.2), top * CFrame.new(0, 2.95, 0), Color3.fromRGB(120, 200, 255), Enum.Material.Glass, model).Transparency = 0.3
	elseif kind == "Grill" then
		part("Drum", Vector3.new(3.2, 1.6, 2), top * CFrame.new(0, 2.2, 0), Color3.fromRGB(55, 55, 60), Enum.Material.Metal, model)
		for _, x in { -1.2, 1.2 } do
			part("Leg", Vector3.new(0.25, 1.6, 0.25), top * CFrame.new(x, 0.8, 0), Color3.fromRGB(40, 40, 44), Enum.Material.Metal, model)
		end
		part("Coals", Vector3.new(2.8, 0.2, 1.6), top * CFrame.new(0, 3, 0), Color3.fromRGB(255, 110, 40), Enum.Material.Neon, model)
		body = part("Rack", Vector3.new(3, 0.15, 1.8), top * CFrame.new(0, 3.2, 0), Color3.fromRGB(150, 150, 155), Enum.Material.DiamondPlate, model)
	else
		body = part("Cage", Vector3.new(3, 2, 3), top * CFrame.new(0, 1, 0), Color3.fromRGB(150, 150, 140), Enum.Material.DiamondPlate, model)
		body.Transparency = 0.35
		part("Bait", Vector3.new(0.8, 0.5, 0.8), top * CFrame.new(0, 0.4, 0), Color3.fromRGB(230, 120, 90), Enum.Material.SmoothPlastic, model)
		part("Rope", Vector3.new(0.2, 0.2, 3.6), top * CFrame.new(0, 2.1, 2.6), Color3.fromRGB(210, 190, 140), Enum.Material.Fabric, model)
		part("Buoy", Vector3.new(0.8, 0.8, 0.8), top * CFrame.new(0, 0.6, 4.6), Color3.fromRGB(240, 80, 50), Enum.Material.SmoothPlastic, model).Shape = Enum.PartType.Ball
	end
	model.PrimaryPart = body
	addMesh(model, top, kind)
	model.Parent = piece
	if lookOnly then
		return
	end
	local action = if kind == "RainCatcher" then "Drink" elseif kind == "Grill" then "Grill fish" else "Pull trap"
	local pp = prompt(body, "MachinePrompt", action, "")
	pp.HoldDuration = 0.5
	pp.Triggered:Connect(function(player: Player)
		MachineService.Use(player, piece)
	end)
	setText(piece)
end

-- NPC bases (NpcBaseService): the same machine look on a floor of a base, no prompt and no timer.
function MachineService.DressLook(piece: BasePart, kind: string)
	dress(piece, kind, true)
end

-- Pays all of cost from the store, then the bag; nothing is taken if it isn't all there.
local function pay(player: Player, raft: Model, cost: { [string]: number }): boolean
	for item, n in cost do
		if SupplyBenchService.Count(raft, item) + InventoryService.Get(player, item) < n then
			return false
		end
	end
	for item, n in cost do
		local fromStore = math.min(n, SupplyBenchService.Count(raft, item))
		if fromStore > 0 then
			SupplyBenchService.Take(raft, item, fromStore)
		end
		if n - fromStore > 0 then
			InventoryService.Remove(player, item, n - fromStore)
		end
	end
	return true
end

function MachineService.Build(player: Player, kind: any): (boolean, string?)
	if typeof(kind) ~= "string" or not Config.MACHINES[kind] then
		return false, "bad machine"
	end
	local info = Config.MACHINES[kind]
	local raft = RaftService.GetPlayRaft(player)
	local hearth = raft and hearthOf(raft)
	if not (raft and hearth) then
		return false, "no raft"
	end
	if not near(player, hearth) then
		return false, "too far"
	end
	if MachineService.Count(raft, kind) >= info.Max then
		return false, "max " .. info.Max
	end
	if SupplyBenchService.FireTier(raft) < info.Tier then
		return false, `campfire level {info.Tier}`
	end
	local best, bestDist = nil, math.huge
	for _, p in raft:GetChildren() do
		if p:IsA("BasePart") and Config.MACHINE_FLOOR_TYPES[p:GetAttribute("PieceType") :: any]
			and p:GetAttribute("Machine") == nil and p:GetAttribute("Torch") == nil
			and not addonTakesFloor(p) then -- one thing per floor (brother A 2026-12-10)
			local d = (p.Position - hearth.Position).Magnitude
			if d < bestDist then
				best, bestDist = p, d
			end
		end
	end
	if not best then
		return false, "no free floor"
	end
	if not pay(player, raft, info.Cost) then
		return false, "need " .. costText(info.Cost)
	end
	best:SetAttribute("Machine", kind)
	best:SetAttribute("MachineReady", 0)
	timers[best] = 0
	dress(best, kind)
	return true, nil
end

function MachineService.Use(player: Player, piece: BasePart): (boolean, string?)
	local kind = piece:GetAttribute("Machine")
	local info = if typeof(kind) == "string" then Config.MACHINES[kind] else nil
	if not info or piece.Parent ~= RaftService.GetPlayRaft(player) then
		return false, "not your machine"
	end
	if not near(player, piece) then
		return false, "too far"
	end
	if not cooled(player) then
		return false, "wait"
	end
	local ready = (piece:GetAttribute("MachineReady") :: number?) or 0
	if ready < 1 then
		return false, "empty"
	end
	if info.Drink then
		SurvivalService.Drink(player, info.Drink)
	elseif info.Grill then
		local small, smallFood = nil, math.huge
		for name, fish in Config.FISH_TYPES do
			if fish.Food < smallFood and InventoryService.Get(player, name) > 0 then
				small, smallFood = name, fish.Food
			end
		end
		if not small or not InventoryService.Remove(player, small, 1) then
			return false, "no fish"
		end
		-- Not eaten at once (brother A 2026-12-10 "you don't cook automatically"): the fish sizzles on the rack,
		-- then a grilled fish lies there; tap it to eat (CarryService "Eat" thing).
		local rack = piece:FindFirstChild("Rack", true) :: BasePart?
		local at = if rack then rack.Position + Vector3.new(0, 0.6, 0) else piece.Position + Vector3.new(0, 3.5, 0)
		local raft = piece.Parent :: Model
		local sizzle = Instance.new("ParticleEmitter")
		sizzle.Texture = "rbxasset://textures/particles/smoke_main.dds"
		sizzle.Color = ColorSequence.new(Color3.fromRGB(240, 240, 240))
		sizzle.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		sizzle.Size = NumberSequence.new(0.6, 2)
		sizzle.Rate = 12
		sizzle.Speed = NumberRange.new(2, 4)
		sizzle.Lifetime = NumberRange.new(1, 1.5)
		sizzle.Parent = rack or piece
		task.delay(Config.GRILL_COOK_SECONDS, function()
			sizzle.Enabled = false
			game:GetService("Debris"):AddItem(sizzle, 2)
			if raft.Parent then
				local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
				local fish = CarryService.Spawn(raft, "GrilledFish", 1, at)
				fish:SetAttribute("Eat", smallFood * info.Grill)
			end
		end)
	else
		local total = 0
		for _, l in info.Loot do
			total += l.Weight
		end
		local roll, item = rng:NextNumber(0, total), info.Loot[1].Item
		for _, l in info.Loot do
			roll -= l.Weight
			if roll <= 0 then
				item = l.Item
				break
			end
		end
		if Config.CARRY_ITEMS[item] then -- Junk comes out into your hands: drop it in the shredder (A-AI 2026-12-09)
			local CarryService = require(script.Parent:WaitForChild("CarryService")) :: any
			CarryService.Give(player, item, 1)
		else
			if not InventoryService.HasRoom(player, item) then
				return false, "bag full"
			end
			InventoryService.Add(player, item, 1)
		end
	end
	piece:SetAttribute("MachineReady", ready - 1)
	setText(piece)
	return true, nil
end

local function setUpBoard(raft: Model, hearth: BasePart)
	if hearth:FindFirstChild("MachineBoard") then
		return
	end
	-- On the hearth's outer -X edge, away from the firewood (+Z) and behind the fire as you walk up from the raft's
	-- middle (brother A 2026-12-11 "no add wood button in fire": the board stood on the near +X side, and with one
	-- prompt at a time its "Build" prompts hid the fire's "Add wood").
	local top = hearth.CFrame * CFrame.new(-5.2, hearth.Size.Y / 2, -3)
	local post = part("MachineBoard", Vector3.new(0.4, 3.4, 0.4), top * CFrame.new(0, 1.7, 0), Color3.fromRGB(110, 70, 40), Enum.Material.Wood, hearth)
	local board = part("Sign", Vector3.new(0.2, 1.4, 2.4), top * CFrame.new(0, 3.2, 0), Color3.fromRGB(170, 120, 70), Enum.Material.WoodPlanks, post)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Right -- faces the fire and the raft
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "🔧 MACHINES"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 230, 140)
	label.Parent = gui
	-- One spot per machine along the board (brother A 2026-12-12 phone test: three Build prompts sat on one post and a
	-- tap picked the wrong one): each prompt hangs on its own attachment, a step apart, so the one you stand in
	-- front of is the one that shows.
	local kinds: { string } = {}
	for kind in Config.MACHINES do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	for i, kind in kinds do
		local info = Config.MACHINES[kind]
		local spot = Instance.new("Attachment")
		spot.Name = "BuildSpot_" .. kind
		spot.Position = Vector3.new(0, 0, (i - (#kinds + 1) / 2) * 1.6)
		spot.Parent = board
		local pp = prompt(spot, "Build_" .. kind, `Build {info.Icon} {info.Title}`, costText(info.Cost))
		pp.HoldDuration = 0.3
		pp.MaxActivationDistance = 6 -- walk round to the board; near the fire, "Add wood" shows
		pp.Triggered:Connect(function(player: Player)
			if cooled(player) then
				MachineService.Build(player, kind)
			end
		end)
	end
end

-- A machine item placed on a floor (Config.FLOOR_ADDONS[kind].Machine; RaftService sets "Addon"): the floor works
-- like a board-built machine. Taking the item back (X) takes the machine away. Attribute "MachineAddon" = true.
local function onAddon(piece: BasePart)
	local kind = piece:GetAttribute("Addon")
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	local machine = info and info.Machine
	if machine and Config.MACHINES[machine] and piece:GetAttribute("Machine") == nil then
		piece:SetAttribute("Machine", machine)
		piece:SetAttribute("MachineReady", 0)
		piece:SetAttribute("MachineAddon", true)
		timers[piece] = 0
		dress(piece, machine)
	elseif not machine and piece:GetAttribute("MachineAddon") == true then
		local old = piece:FindFirstChild("Machine_" .. tostring(piece:GetAttribute("Machine")))
		if old then
			old:Destroy()
		end
		piece:SetAttribute("Machine", nil)
		piece:SetAttribute("MachineReady", nil)
		piece:SetAttribute("MachineAddon", nil)
		timers[piece] = nil
	end
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local function onChild(child: Instance)
		if child:IsA("BasePart") and child:GetAttribute("PieceType") == "Hearth" then
			task.defer(setUpBoard, raft, child)
		end
		if child:IsA("BasePart") and child:GetAttribute("PieceType") ~= nil then
			child:GetAttributeChangedSignal("Addon"):Connect(function()
				onAddon(child)
			end)
			task.defer(onAddon, child)
		end
	end
	raft.ChildAdded:Connect(onChild)
	for _, child in raft:GetChildren() do
		onChild(child)
	end
end

-- Studio-only test hook: ServerStorage.MachineServiceDebug:Invoke("Build", player, kind) / ("Use", player, piece)
-- / ("Every", kind, seconds) / ("Raft", player). Not made in live servers.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "MachineServiceDebug"
	hook.OnInvoke = function(action: string, a: any, b: any): any
		if action == "Build" then
			return MachineService.Build(a, b)
		elseif action == "Use" then
			return MachineService.Use(a, b)
		elseif action == "Every" and Config.MACHINES[a] and typeof(b) == "number" then
			Config.MACHINES[a].Every = b
			return true
		elseif action == "Raft" then
			return RaftService.GetPlayRaft(a)
		elseif action == "Bag" then -- ("Bag", player, { item = n }): adds (n > 0), returns the counts
			local out = {}
			for item, n in b do
				if n > 0 then
					InventoryService.Add(a, item, n)
				end
				out[item] = InventoryService.Get(a, item)
			end
			return out
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

function MachineService.Init()
	if game:GetService("RunService"):IsStudio() then
		makeStudioDebugHook()
	end
end

function MachineService.Start()
	task.spawn(loadMeshes)
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
	local rafts = workspace:WaitForChild("Rafts")
	rafts.ChildAdded:Connect(watchRaft)
	for _, raft in rafts:GetChildren() do
		watchRaft(raft)
	end
	task.spawn(function()
		while true do
			local dt = task.wait(1)
			for piece, t in timers do
				if not piece.Parent then
					timers[piece] = nil
					continue
				end
				local info = Config.MACHINES[piece:GetAttribute("Machine") :: any]
				local ready = (piece:GetAttribute("MachineReady") :: number?) or 0
				if not info or ready >= info.Cap then
					timers[piece] = 0
					continue
				end
				t += dt
				if t >= info.Every then
					t = 0
					piece:SetAttribute("MachineReady", ready + 1)
					setText(piece)
				end
				timers[piece] = t
			end
		end
	end)
end

return MachineService
