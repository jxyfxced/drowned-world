--!strict
-- The Axe and the palm islets (A-AI 2026-12-10; brother A: "add the axe"; Config.CHOP).
-- Every town gets a few little sand islets between its places, each with drowned-town palms. With the Axe out (tool bar
-- key 5) a click / the phone Chop button sends ("Chop", target): a palm takes CHOP.Hits hits, falls over and puts
-- CHOP.Planks planks in your sack (CarryService.Stash: sack, else hands, else at your feet); it grows back after
-- CHOP.Regrow seconds. Aimed at a building's loot spot, the axe breaks in CHOP.BreakMult times faster (PlaceService.Hit).
-- Aimed at a BreakIn barrier (boards / door / window) one swing counts CHOP.BreakHits tries and the last drops CHOP.BreakLoot.
-- Remotes.Chop  client -> server: ("Hold", bool) shows the axe in your hand | ("Chop", Instance)
--               server -> client: ("Chopped", palm) when a palm falls (a little "+3 🌲" pop)
-- Palms: workspace.ChopIslets.<raft>.Islet.Palm (Model, attributes Health, MaxHealth; the "Trunk" part is the target).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local TreeLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TreeLook"))
local BreakInService = require(script.Parent:WaitForChild("BreakInService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local PlaceService = require(script.Parent:WaitForChild("PlaceService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local ChopService = {}

local C = Config.CHOP
local remote: RemoteEvent
local folder: Folder
local built: { [Model]: Model } = {}
local lastChop: { [Player]: number } = {}
local PALM = Config.LOBBY_MESHES.Palm -- { mesh, texture, size }

local function sound(at: BasePart, name: string)
	local info = Config.AUDIO_SFX[name]
	if not info then
		return
	end
	local s = Instance.new("Sound")
	local ids = (info :: any).Ids
	s.SoundId = if ids then ids[math.random(#ids)] else info.Id -- a random take (Config.AUDIO_SFX Ids)
	s.Volume = info.Volume
	s.RollOffMaxDistance = 120
	s.Parent = at
	s:Play()
	game:GetService("Debris"):AddItem(s, 4)
end

local function waterY(): number
	return Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
end

local function makePalm(parent: Instance, at: Vector3, yaw: number)
	local m = Instance.new("Model")
	m.Name = "Palm"
	local h = PALM[3].Y * C.PalmScale
	local trunk = Instance.new("Part")
	trunk.Name = "Trunk"
	trunk.Anchored = true
	trunk.Transparency = 1
	trunk.Size = Vector3.new(2, h * 0.75, 2)
	trunk.CFrame = CFrame.new(at + Vector3.new(0, h * 0.375, 0))
	trunk.Size = Vector3.new(math.max(trunk.Size.X, 2.6), trunk.Size.Y, math.max(trunk.Size.Z, 2.6))
	trunk.CanCollide = true -- solid thick trunk so player & camera can never clip inside sandbar palms
	trunk.Parent = m
	-- Prefer imported Blender solid coastal palm if present, else TreeLook with thick solid trunk
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local importedPalm = assets and assets:FindFirstChild("CoastalPalm")
	if importedPalm then
		local c = importedPalm:Clone()
		c.Name = "Look"
		if c:IsA("Model") then
			c:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw, 0))
			for _, d in c:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false -- trunk handles solid collision
				end
			end
		end
		c.Parent = m
		m.PrimaryPart = trunk
		m:SetAttribute("MaxHealth", C.Hits)
		m:SetAttribute("Health", C.Hits)
		m:SetAttribute("Base", at)
		m:SetAttribute("Yaw", yaw)
		CollectionService:AddTag(m, "ChopPalm")
		m.Parent = parent
		return
	end
	local tree = if (Config :: any).TREE_USE.Islets
		then TreeLook.Place("Palm", CFrame.new(at) * CFrame.Angles(0, yaw, 0), h * 1.18, nil)
		else nil
	if tree then
		tree.Name = "Look"
		tree.Parent = m
		m.PrimaryPart = trunk
		m:SetAttribute("MaxHealth", C.Hits)
		m:SetAttribute("Health", C.Hits)
		m:SetAttribute("Base", at)
		m:SetAttribute("Yaw", yaw)
		CollectionService:AddTag(m, "ChopPalm")
		m.Parent = parent
		return
	end
	local look = Instance.new("Part")
	look.Name = "Look"
	look.Anchored = true
	look.CanCollide = false
	look.CanQuery = false
	look.Size = PALM[3] * C.PalmScale
	look.CFrame = CFrame.new(at + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, yaw, 0)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://" .. PALM[1]
	mesh.TextureId = "rbxassetid://" .. PALM[2]
	mesh.Scale = Vector3.one * C.PalmScale
	mesh.Parent = look
	look.Parent = m
	m.PrimaryPart = trunk
	m:SetAttribute("MaxHealth", C.Hits)
	m:SetAttribute("Health", C.Hits)
	m:SetAttribute("Base", at)
	m:SetAttribute("Yaw", yaw)
	CollectionService:AddTag(m, "ChopPalm")
	m.Parent = parent
end

-- Islet spots: between the places and landmarks, the same for everyone in that town (seeded by the town).
local function isletSpots(town: Vector3): { Vector3 }
	local rng = Random.new(math.floor(town.X * 7 + town.Z * 13))
	local blockers: { { at: Vector3, r: number } } = {}
	for _, entry in Places.List() do
		table.insert(blockers, { at = town + Places.Offset(entry.Bearing, entry.Distance), r = Places.Radius(entry) + C.IsletClear })
	end
	for _, info in Config.LANDMARKS do
		table.insert(blockers, { at = town + Places.Offset(info.Bearing, info.Distance * Config.MAP_SPREAD), r = 40 + C.IsletClear })
	end
	local out = {}
	for i = 1, C.Islets do
		for _ = 1, 20 do
			local bearing = (i - 1) * (360 / C.Islets) + rng:NextNumber(-20, 20)
			-- outside the ring where rafts start (so no raft starts on an islet), among the places
			local at = town + Places.Offset(bearing, Places.StartSpotReach() + rng:NextNumber(C.IsletDist[1], C.IsletDist[2]))
			local ok = true
			for _, b in blockers do
				local d = Vector3.new(at.X - b.at.X, 0, at.Z - b.at.Z).Magnitude
				if d < b.r then
					ok = false
					break
				end
			end
			if ok then
				table.insert(out, at)
				table.insert(blockers, { at = at, r = 40 })
				break
			end
		end
	end
	return out
end

local function build(raft: Model)
	if built[raft] or not raft.Parent then
		return
	end
	local town = Places.TownOf(raft)
	if not town then
		return
	end
	local m = Instance.new("Model")
	m.Name = raft.Name
	local top = waterY() + 0.9
	local seabedY = waterY() - (Config.LOOK_WATER_DEPTH or 40) - 6
	local islandH = top - seabedY
	for _, at in isletSpots(town) do
		local islet = Instance.new("Model")
		islet.Name = "Islet"
		-- Grounded sand & rock shoal descending continuously all the way to seabed (never a floating pancake!)
		workspace.Terrain:FillCylinder(CFrame.new(at.X, seabedY + islandH * 0.5, at.Z), islandH, 13.5, Enum.Material.Sand)
		workspace.Terrain:FillCylinder(CFrame.new(at.X, seabedY + islandH * 0.35, at.Z), islandH * 0.7, 17.5, Enum.Material.Rock)
		local sand = Instance.new("Part")
		sand.Name = "Sand"
		sand.Shape = Enum.PartType.Cylinder
		sand.Anchored = true
		sand.Material = Enum.Material.Sand
		sand.Color = Color3.fromRGB(196, 172, 122)
		sand.Size = Vector3.new(islandH, 24, 24)
		sand.CFrame = CFrame.new(at.X, top - islandH * 0.5, at.Z) * CFrame.Angles(0, 0, math.rad(90))
		sand.Parent = islet
		for k = 1, C.PalmsPerIslet do
			local a = (k / C.PalmsPerIslet) * math.pi * 2 + at.X
			makePalm(islet, Vector3.new(at.X + math.cos(a) * 5, top, at.Z + math.sin(a) * 5), a)
		end
		islet.Parent = m
	end
	m.Parent = folder
	built[raft] = m
end

local function fell(palm: Model, player: Player)
	local trunk = palm:FindFirstChild("Trunk") :: BasePart?
	local look = palm:FindFirstChild("Look") :: PVInstance? -- a Part (old look) or the TreeLook Model
	local base = palm:GetAttribute("Base") :: Vector3?
	local parent = palm.Parent
	if not (trunk and look and base and parent) then
		return
	end
	palm:SetAttribute("Fallen", true)
	trunk.CanCollide = false
	trunk.CanQuery = false
	sound(trunk, "WoodBreak")
	-- tip over away from the chopper
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local away = if root then Vector3.new(base.X - root.Position.X, 0, base.Z - root.Position.Z) else Vector3.xAxis
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	local axis = Vector3.yAxis:Cross(away)
	local pivot = CFrame.new(base)
	local lookPv = look :: PVInstance
	local rel = pivot:ToObjectSpace(lookPv:GetPivot())
	local v = Instance.new("NumberValue")
	v.Changed:Connect(function(t: number)
		lookPv:PivotTo(pivot * CFrame.fromAxisAngle(axis, math.rad(85) * t) * rel)
	end)
	TweenService:Create(v, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 1 }):Play()
	CarryService.Stash(player, "Plank", C.Planks)
	remote:FireClient(player, "Chopped", palm)
	task.delay(2.5, function()
		local fade: { Instance } = if look:IsA("BasePart") then { look } else look:GetDescendants()
		for _, d in fade do
			if d:IsA("BasePart") then
				TweenService:Create(d, TweenInfo.new(0.8), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.9)
		v:Destroy()
		local yaw = palm:GetAttribute("Yaw") :: number? or 0
		palm:Destroy()
		task.delay(C.Regrow, function()
			if parent.Parent then
				makePalm(parent, base, yaw)
			end
		end)
	end)
end

local function chop(player: Player, target: any)
	if typeof(target) ~= "Instance" then
		return
	end
	if InventoryService.Get(player, "Axe") < 1 then
		return -- the axe is crafted now (CRAFT_RECIPES), not a starter tool
	end
	local now = os.clock()
	if now - (lastChop[player] or 0) < C.Cooldown then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	-- boards, a door or a window (tag BreakIn): one swing counts as CHOP.BreakHits tries (BreakInService checks range,
	-- its own cooldown, not broken yet); when it breaks open, a little wood / scrap goes in your sack
	if target:IsA("BasePart") and CollectionService:HasTag(target, "BreakIn") then
		lastChop[player] = now
		local kind = (target:GetAttribute("Kind") :: string?) or "Boards"
		if kind ~= "Glass" and not target:GetAttribute("Broken") then
			sound(target, "Chop")
		end
		if BreakInService.Hit(player, target, C.BreakHits) then
			local loot = (C.BreakLoot :: any)[kind]
			if loot then
				CarryService.Stash(player, loot[1], loot[2])
			end
		end
		return
	end
	-- a building's loot spot: the axe breaks in faster (PlaceService checks raft, range, cooldown)
	if target:IsA("BasePart") and target.Name == "LootSpot" then
		lastChop[player] = now
		PlaceService.Hit(player, target, C.BreakMult)
		return
	end
	local palm = if target:IsA("Model") then target else target.Parent
	if not (palm and palm:IsA("Model") and CollectionService:HasTag(palm, "ChopPalm")) or palm:GetAttribute("Fallen") then
		return
	end
	local trunk = palm:FindFirstChild("Trunk") :: BasePart?
	if not trunk then
		return
	end
	local flat = Vector3.new(trunk.Position.X - root.Position.X, 0, trunk.Position.Z - root.Position.Z)
	if flat.Magnitude > C.Reach + 3 then
		return
	end
	lastChop[player] = now
	local health = ((palm:GetAttribute("Health") :: number?) or C.Hits) - 1
	palm:SetAttribute("Health", health)
	palm:SetAttribute("HitCount", ((palm:GetAttribute("HitCount") :: number?) or 0) + 1)
	sound(trunk, "Chop")
	if health <= 0 then
		fell(palm, player)
	end
end

local AXE = { Name = "Axe", Mesh = C.AxeMesh, Texture = C.AxeTexture, Length = C.AxeLength, Grip = C.AxeGrip }

function ChopService.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = Instance.new("RemoteEvent")
	remote.Name = "Chop"
	remote.Parent = remotes
	folder = Instance.new("Folder")
	folder.Name = "ChopIslets"
	folder.Parent = workspace
end

function ChopService.Start()
	TreeLook.Preload() -- load the leafy trees once, early (lobby, islets, streets, the movie all clone them)
	remote.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if not CanAct.Check(player) and not (action == "Hold" and arg == false) then
			return -- down or dead: hands off (CanAct); putting the axe away still works
		end
		if action == "Hold" and typeof(arg) == "boolean" then
			GearService.ShowInHand(player, if arg and InventoryService.Get(player, "Axe") >= 1 then AXE else nil, AXE.Name)
		elseif action == "Chop" then
			chop(player, arg)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastChop[p] = nil
	end)
	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.delay(1.5, build, raft)
		raft:GetAttributeChangedSignal("TownX"):Connect(function()
			if built[raft] then
				built[raft]:Destroy()
				built[raft] = nil
			end
			task.delay(0.6, build, raft)
		end)
		raft.AncestryChanged:Connect(function()
			if not raft.Parent and built[raft] then
				built[raft]:Destroy()
				built[raft] = nil
			end
		end)
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end
end

return ChopService
