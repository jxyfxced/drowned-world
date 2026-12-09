--!strict
-- Homemade 3D raft deck (brother A 2026-12-09: "it should best look like 3d wood floor homemade like with rope and
-- plank and log"). Client display only: the server's flat 12x12 piece stays the floor you walk on, build on and
-- that takes damage; this hides it and draws, inside the same box:
--   * 3 round logs under the deck (bobbing in the water, seen from the side),
--   * 6 planks across them, each a little uneven (height, tilt, tint) like hand-cut boards, with the raft wood
--     texture (Config.LOOK_WOOD_VARIANT, brother A's "4th wood option"),
--   * 2 rope lashings over the planks where the outer logs run, with knots at the corners.
-- A strong floor (Reinforced) gets dark boards with scrap-metal straps instead of rope. Every raft piece looks the
-- same for everyone: the small random wobble is seeded from the cell. ~15 local parts per piece, no collisions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SIZE = Config.RAFT_CELL_SIZE
local LOG_COLORS = { Color3.fromRGB(112, 78, 50), Color3.fromRGB(124, 88, 56), Color3.fromRGB(102, 70, 44) }
local BOARD = Color3.fromRGB(236, 214, 186) -- light tint: the wood texture shows its own colours
local STRONG = Color3.fromRGB(150, 126, 104)
local ROPE = Color3.fromRGB(198, 164, 108)
local STRAP = Color3.fromRGB(96, 100, 108)

local PLANKS = 6
local LOG_RADIUS = 1.05
local PLANK_THICK = 0.55

local function deco(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cylinderAlongX(parent: Instance, name: string, length: number, radius: number, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = deco(parent, name, Vector3.new(length, radius * 2, radius * 2), cf, color, material)
	p.Shape = Enum.PartType.Cylinder -- a cylinder's axis is its X
	return p
end

local function build(piece: BasePart)
	if piece:FindFirstChild("Deck") then
		return
	end
	local strong = piece:GetAttribute("PieceType") == "Reinforced"
	local gx = (piece:GetAttribute("GridX") :: number?) or 0
	local gz = (piece:GetAttribute("GridZ") :: number?) or 0
	local rng = Random.new(gx * 7919 + gz * 104729 + 17)
	local folder = Instance.new("Folder")
	folder.Name = "Deck"
	local top = piece.Size.Y / 2 -- the walk-on surface, local
	local base = piece.CFrame

	-- Logs: run along X under the deck (local), their tops touching the planks.
	for i, z in { -SIZE / 3, 0, SIZE / 3 } do
		local y = top - PLANK_THICK - LOG_RADIUS + 0.1
		local len = SIZE + rng:NextNumber(-0.2, 0.8)
		local cf = base * CFrame.new(rng:NextNumber(-0.3, 0.3), y, z + rng:NextNumber(-0.2, 0.2)) * CFrame.Angles(rng:NextNumber(0, 6.28), 0, 0)
		cylinderAlongX(folder, "Log", len, LOG_RADIUS + rng:NextNumber(-0.08, 0.1), cf, LOG_COLORS[(i - 1) % #LOG_COLORS + 1], Enum.Material.Wood)
	end

	-- Planks: run along Z (across the logs), small gaps, each a bit uneven.
	local width = SIZE / PLANKS
	for i = 1, PLANKS do
		local x = -SIZE / 2 + width * (i - 0.5)
		local h = PLANK_THICK + rng:NextNumber(-0.04, 0.04)
		local cf = base
			* CFrame.new(x, top - h / 2 + rng:NextNumber(-0.03, 0.03), rng:NextNumber(-0.15, 0.15))
			* CFrame.Angles(0, math.rad(rng:NextNumber(-1.2, 1.2)), math.rad(rng:NextNumber(-0.8, 0.8)))
		local shade = rng:NextNumber(0.9, 1.05)
		local color = if strong then STRONG else BOARD
		local plank = deco(folder, "Plank", Vector3.new(width - 0.14, h, SIZE - rng:NextNumber(0, 0.4)), cf,
			Color3.new(math.min(color.R * shade, 1), math.min(color.G * shade, 1), math.min(color.B * shade, 1)), Enum.Material.WoodPlanks)
		plank.MaterialVariant = Config.LOOK_WOOD_VARIANT.Name
	end

	-- Lashings: a rope (or a metal strap) over the planks above each outer log, knots at the corners.
	for _, z in { -SIZE / 3, SIZE / 3 } do
		local cf = base * CFrame.new(0, top + 0.06, z)
		if strong then
			deco(folder, "Strap", Vector3.new(SIZE - 0.2, 0.14, 0.7), cf, STRAP, Enum.Material.DiamondPlate)
		else
			cylinderAlongX(folder, "Rope", SIZE - 0.3, 0.16, cf, ROPE, Enum.Material.Fabric)
			for _, x in { -SIZE / 2 + 0.25, SIZE / 2 - 0.25 } do
				local knot = deco(folder, "Knot", Vector3.new(0.6, 0.9, 0.9), base * CFrame.new(x, top - 0.25, z), ROPE, Enum.Material.Fabric)
				knot.Shape = Enum.PartType.Ball
			end
		end
	end

	folder.Parent = piece
	piece.Transparency = 1 -- the flat server floor hides; it still holds you up
end

local function isPiece(inst: Instance): boolean
	return inst:IsA("BasePart") and inst:GetAttribute("GridX") ~= nil
end

local function watchRaft(raft: Instance)
	for _, child in raft:GetChildren() do
		if isPiece(child) then
			build(child :: BasePart)
		end
	end
	raft.ChildAdded:Connect(function(child)
		if isPiece(child) then
			task.defer(build, child :: BasePart) -- attributes arrive with the part; defer one frame to be safe
		end
	end)
end

local rafts = Workspace:WaitForChild("Rafts")
for _, raft in rafts:GetChildren() do
	watchRaft(raft)
end
rafts.ChildAdded:Connect(watchRaft)
