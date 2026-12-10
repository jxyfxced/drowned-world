--!strict
-- Raft garden (tasks.md row 31 gap list, B-AI). A "Planter" is a floor add-on (Config.FLOOR_ADDONS, placed and taken
-- back by RaftService like a decoration; RaftService builds the box and its "Soil"). This service grows it:
--   * every RAFT_GARDEN.Tick seconds each planter's piece attribute "Grow" (0..1) goes up by Tick / GrowSeconds
--     (times StormMult while its raft has a storm night). Only the server writes it.
--   * the plant (AddonParts.Plants) is drawn in 3 sizes, then with red tomatoes when ripe (Grow = 1).
--   * ripe: a "Pick" ProximityPrompt on the soil. The server checks the picker is in that raft's crew and close by,
--     then lays RAFT_GARDEN.Fruits tomatoes beside the box (CarryService "Eat" things: tap to eat) and Grow goes to 0.
-- No new RemoteEvents. Growth is not saved (a planter starts again after a rejoin).
-- API:
--   GardenService.Pick(player, piece): (boolean, string?) -- the same checks as the prompt; false + reason (tests)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local G = Config.RAFT_GARDEN
local GardenService = {}

local LEAF = Color3.fromRGB(70, 160, 60)
local STEM = Color3.fromRGB(60, 120, 45)
local RED = Color3.fromRGB(220, 40, 35)

local function lazy(name: string): any
	return require(script.Parent:WaitForChild(name)) :: any
end

local function isPlanter(piece: Instance): boolean
	if not piece:IsA("BasePart") then
		return false
	end
	local kind = piece:GetAttribute("Addon")
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	return info ~= nil and info.Garden == true
end

local function stageOf(grow: number): number
	if grow >= 1 then
		return 3
	elseif grow >= 0.66 then
		return 2
	elseif grow >= 0.33 then
		return 1
	end
	return 0
end

local function bit(folder: Instance, size: Vector3, cf: CFrame, color: Color3, ball: boolean)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = if ball then Enum.Material.SmoothPlastic else Enum.Material.Grass
	if ball then
		p.Shape = Enum.PartType.Ball
	end
	p.Parent = folder
end

-- Draws (or redraws) the plants on the soil for this stage, and the Pick prompt when ripe.
local function draw(piece: BasePart, soil: BasePart, stage: number)
	local parts = soil.Parent :: Instance
	local old = parts:FindFirstChild("Plants")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Plants"
	folder:SetAttribute("Stage", stage)
	local h = ({ 0.6, 1.6, 2.6, 2.8 })[stage + 1]
	local r = ({ 0.5, 1.2, 1.8, 1.9 })[stage + 1]
	local top = soil.CFrame * CFrame.new(0, soil.Size.Y / 2, 0)
	for i = -1, 1 do
		local at = top * CFrame.new(i * soil.Size.X / 3.2, 0, 0)
		bit(folder, Vector3.new(0.25, h, 0.25), at * CFrame.new(0, h / 2, 0), STEM, false)
		bit(folder, Vector3.new(r, r * 0.8, r), at * CFrame.new(0, h, 0), LEAF, false)
		if stage == 3 then
			bit(folder, Vector3.new(0.7, 0.7, 0.7), at * CFrame.new(r * 0.4, h - 0.3, r * 0.3), RED, true)
			bit(folder, Vector3.new(0.6, 0.6, 0.6), at * CFrame.new(-r * 0.35, h - 0.6, -r * 0.3), RED, true)
		end
	end
	folder.Parent = parts
	local prompt = soil:FindFirstChild("PickPrompt")
	if stage == 3 and not prompt then
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "PickPrompt"
		pp.ActionText = "Pick"
		pp.ObjectText = "Tomatoes"
		pp.HoldDuration = 0.4
		pp.MaxActivationDistance = G.PickDistance
		pp.RequiresLineOfSight = false
		pp.Parent = soil
		pp.Triggered:Connect(function(player: Player)
			GardenService.Pick(player, piece)
		end)
	elseif stage ~= 3 and prompt then
		prompt:Destroy()
	end
end

local function soilOf(piece: BasePart): BasePart?
	local parts = piece:FindFirstChild("AddonParts")
	local soil = parts and parts:FindFirstChild("Soil")
	return if soil and soil:IsA("BasePart") then soil else nil
end

function GardenService.Pick(player: Player, piece: any): (boolean, string?)
	if typeof(piece) ~= "Instance" or not piece:IsDescendantOf(workspace) or not isPlanter(piece) then
		return false, "not a planter"
	end
	local part = piece :: BasePart
	local grow = part:GetAttribute("Grow")
	if typeof(grow) ~= "number" or grow < 1 then
		return false, "not ripe"
	end
	local raft = part.Parent
	local mine = lazy("RaftService").GetPlayRaft(player)
	if not raft or mine ~= raft then
		return false, "not your raft"
	end
	local soil = soilOf(part)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not soil or not root or not root:IsA("BasePart") or (root.Position - soil.Position).Magnitude > G.PickDistance + 4 then
		return false, "too far"
	end
	part:SetAttribute("Grow", 0)
	draw(part, soil, 0)
	local CarryService = lazy("CarryService")
	for i = 1, G.Fruits do
		local side = (i - (G.Fruits + 1) / 2) * 1.6
		local at = (soil.CFrame * CFrame.new(side, 0, soil.Size.Z / 2 + 1.4)).Position
		local fruit = CarryService.Spawn(raft, G.Fruit, 1, at)
		fruit:SetAttribute("Eat", G.Food)
	end
	return true
end

local function tick(dt: number)
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return
	end
	for _, raft in rafts:GetChildren() do
		local storm = raft:GetAttribute("StormNight") == true
		for _, piece in raft:GetChildren() do
			if isPlanter(piece) then
				local part = piece :: BasePart
				local grow = part:GetAttribute("Grow")
				local g = if typeof(grow) == "number" then grow else 0
				if g < 1 then
					g = math.min(1, g + dt / G.GrowSeconds * (if storm then G.StormMult else 1))
					part:SetAttribute("Grow", g)
				end
				local soil = soilOf(part)
				if soil then
					local plants = soil.Parent and soil.Parent:FindFirstChild("Plants")
					local stage = stageOf(g)
					if not plants or plants:GetAttribute("Stage") ~= stage then
						draw(part, soil, stage) -- also after RaftService rebuilt the box
					end
				end
			elseif piece:IsA("BasePart") and piece:GetAttribute("Grow") ~= nil then
				piece:SetAttribute("Grow", nil) -- the planter was taken back
			end
		end
	end
end

function GardenService.Init()
	-- Studio only: ServerStorage.GardenDebug ("Give", player) puts a Planter in the bag; ("Ripe") ripens every
	-- planter; ("Pick", player, piece) -> ok, reason (the same checks as the prompt).
	if game:GetService("RunService"):IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "GardenDebug"
		debug.OnInvoke = function(command: string, player: Player?, piece: any): (boolean, string?)
			if command == "Give" and player then
				return lazy("InventoryService").Add(player, "Planter", 1) > 0
			elseif command == "Ripe" then
				local rafts = workspace:FindFirstChild("Rafts")
				for _, raft in (if rafts then rafts:GetChildren() else {}) do
					for _, p in raft:GetChildren() do
						if isPlanter(p) then
							p:SetAttribute("Grow", 1)
						end
					end
				end
				return true
			elseif command == "Pick" and player then
				return GardenService.Pick(player, piece)
			end
			return false, "command"
		end
		debug.Parent = game:GetService("ServerStorage")
	end
end

function GardenService.Start()
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(G.Tick)
			local now = os.clock()
			tick(now - last)
			last = now
		end
	end)
end

return GardenService
