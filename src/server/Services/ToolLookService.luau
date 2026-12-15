--!strict
-- Real looks for gear (A-AI 2026-12-14, boss: "every item looks like what it really is"; models from
-- art/blender/scripts/real/tools2.py, ids in Config.TOOL_MODELS). Look only, nothing here changes what gear does.
-- * Fishing Rod: in your hand while the Rod is the picked tool (Fishing.client sends "Hold" on FishingRequest,
--   FishingService checks you own one and calls HoldRod). Held like a weapon through GearService.ShowInHand.
--   No mesh yet -> a plain parts rod (pole, cork grip, reel).
-- * Life Jacket / Barnacle Armor: your best armor (player attribute "Armor", GearService) worn on the upper torso.
-- * Big Sack: hangs at your left hip once you own one.
-- Worn looks need the uploaded mesh (Model id); without it nothing is drawn, as before. Mesh loading follows
-- GunService.meshOf: InsertService:LoadAsset of the Model once, keep its MeshPart, TextureID = Texture.

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local HeldPbr = require(script.Parent.Parent:WaitForChild("HeldPbr"))

local ToolLookService = {}

local MODELS = Config.TOOL_MODELS :: { [string]: any }

local cache: { [string]: MeshPart | false } = {}
local refreshAll: (Player) -> () -- set below: puts the worn looks back on (after a late load)
local function meshOf(name: string): MeshPart?
	local c = cache[name]
	if c ~= nil then
		return if c then c else nil
	end
	cache[name] = false
	local pbr = HeldPbr.Mesh(name) -- the baked PBR look first (Config.HELD_PBR, same shape and origin)
	if pbr then
		cache[name] = pbr
		return pbr
	end
	local def = MODELS[name]
	if not def or typeof(def.Model) ~= "number" or def.Model == 0 then
		return nil
	end
	local ok, mp = pcall(function(): MeshPart?
		local holder = InsertService:LoadAsset(def.Model)
		local found = holder:FindFirstChildWhichIsA("MeshPart", true)
		if found then
			found.Parent = nil
		end
		holder:Destroy()
		return found
	end)
	if ok and mp then
		if typeof(def.Texture) == "string" and def.Texture ~= "" then
			mp.TextureID = def.Texture
		end
		mp.Anchored, mp.Massless = false, true
		mp.CanCollide, mp.CanTouch, mp.CanQuery = false, false, false
		cache[name] = mp
		return mp
	end
	warn(`[ToolLookService] {name} model did not load; keeping the old look`)
	LookRetry.Later("Tool" .. name, function() -- try again later (a new asset can still be processing)
		if cache[name] == false then
			cache[name] = nil
			if meshOf(name) then
				for _, p in Players:GetPlayers() do
					task.spawn(refreshAll, p)
				end
			end
		end
	end)
	return nil
end

local function weldTo(part0: BasePart, part1: BasePart, c0: CFrame)
	part1.CFrame = part0.CFrame * c0
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = part0, part1, c0
	w.Parent = part1
end

local function plain(name: string, size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.Anchored, p.Massless, p.CanCollide, p.CanTouch, p.CanQuery = false, true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

-- The rod look: an invisible holder along Y (the pole's axis, so the fist grips the pole, not the reel) carrying the
-- mesh, or a parts rod. GearService.ShowInHand clones it.
local rodLook: BasePart? = nil
local function rod(): BasePart
	local mp = meshOf("FishingRod")
	if rodLook and (rodLook:GetAttribute("Mesh") or not mp) then
		return rodLook -- (a parts rod made while the mesh was still loading is swapped for the mesh next time)
	end
	local def = MODELS.FishingRod
	local holder: Part
	if mp then
		holder = plain("Rod", Vector3.new(0.2, mp.Size.Y, 0.2), Color3.new(1, 1, 1), Enum.Material.Plastic)
		holder.Transparency = 1
		local m = mp:Clone()
		m.Name = "RodMesh"
		weldTo(holder, m, CFrame.Angles(0, math.rad(def.Turn or 0), 0) * CFrame.new(def.Offset))
		m.Parent = holder
		holder:SetAttribute("Mesh", true)
	else
		holder = plain("Rod", Vector3.new(0.1, 5.5, 0.1), Color3.fromRGB(30, 110, 230), Enum.Material.SmoothPlastic)
		local grip = plain("Grip", Vector3.new(0.15, 0.95, 0.15), Color3.fromRGB(196, 150, 98), Enum.Material.Wood)
		weldTo(holder, grip, CFrame.new(0, -2.25, 0))
		grip.Parent = holder
		local reel = plain("Reel", Vector3.new(0.18, 0.34, 0.34), Color3.fromRGB(40, 160, 90), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		weldTo(holder, reel, CFrame.new(0, -1.75, -0.28))
		reel.Parent = holder
	end
	rodLook = holder
	return holder
end

function ToolLookService.HoldRod(player: Player, on: boolean)
	if not on then
		GearService.ShowInHand(player, nil, "FishingRod")
		return
	end
	local char = player.Character
	local old = char and char:FindFirstChild("HeldTool")
	if old and old:GetAttribute("Tool") == "FishingRod" then
		return
	end
	local grip = MODELS.FishingRod.Grip :: number
	GearService.ShowInHand(player, { Name = "FishingRod", Part = rod(), Grip = grip })
end

-- Worn things: one mesh welded to a body part, scaled to the body (made for a 2-stud-wide upper torso).
local function wearOn(char: Model, slot: string, name: string?, part: BasePart?, at: (BasePart, number, Vector3) -> CFrame)
	local old = char:FindFirstChild(slot)
	if old and name and old:GetAttribute("GearLook") == name then
		return
	end
	if old then
		old:Destroy()
	end
	if not name or not part then
		return
	end
	local mp = meshOf(name)
	if not mp or char.Parent == nil then
		return
	end
	local def = MODELS[name]
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	local k = if torso and torso:IsA("BasePart") then math.clamp(torso.Size.X / 2, 0.4, 3) else 1
	local m = mp:Clone()
	m.Name = slot
	m.Size = mp.Size * k
	m.CastShadow = true
	m:SetAttribute("GearLook", name) -- cutscene sets hide these (CutsceneSets)
	local mesh = def.Offset * k
	weldTo(part, m, at(part, k, mesh) * CFrame.Angles(0, math.rad(def.Turn or 0), 0))
	m.Parent = char
end

local function refresh(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	local armor = player:GetAttribute("Armor")
	local armorName = if typeof(armor) == "string" and MODELS[armor] then armor else nil
	wearOn(char, "WornArmor", armorName, torso, function(_p, _k, mesh)
		return CFrame.new(mesh) -- origin = the upper torso centre
	end)
	local hip = (char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso")) :: BasePart?
	local sack = player:GetAttribute("Item_BigSack")
	local hasSack = typeof(sack) == "number" and sack >= 1
	wearOn(char, "WornSack", if hasSack then "BigSack" else nil, hip, function(p, k, mesh)
		-- belt loop at the top of the left hip, the sack hanging beside the leg
		local top = if p.Name == "Torso" then -p.Size.Y / 2 + 0.25 * k else p.Size.Y / 2
		return CFrame.new(-(p.Size.X / 2 + 0.45 * k), top, 0) * CFrame.new(mesh)
	end)
end

refreshAll = refresh

local function watch(player: Player)
	player.CharacterAdded:Connect(function(char: Model)
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.5) -- the body parts and their sizes (scaled avatars) settle first
		refresh(player)
	end)
	player:GetAttributeChangedSignal("Armor"):Connect(function()
		refresh(player)
	end)
	player:GetAttributeChangedSignal("Item_BigSack"):Connect(function()
		refresh(player)
	end)
	if player.Character then
		task.spawn(refresh, player)
	end
end

function ToolLookService.Init() end

function ToolLookService.Start()
	task.spawn(function() -- load the uploaded looks once (LoadAsset yields)
		for name in MODELS do
			meshOf(name)
		end
		rod()
		for _, p in Players:GetPlayers() do -- anyone dressed while the looks were still loading gets them now
			task.spawn(refresh, p)
		end
	end)
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		task.spawn(watch, p)
	end
end

return ToolLookService
