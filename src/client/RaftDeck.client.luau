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
local BOARD = Color3.fromRGB(128, 124, 122) -- tint over the wood texture: weathered, not bright brown (brother A 2026-12-10 "i don't like the bright brown on wooden floor"; was 188,164,140)
local STRONG = Color3.fromRGB(108, 102, 98)
local ROPE = Color3.fromRGB(232, 200, 150) -- light: the rope texture brings its own dark grooves
local STRAP = Color3.fromRGB(96, 100, 108)

-- The rope texture comes with a full rojo build (default.project.json). Where the place doesn't have it yet, make it
-- here (looks only, this player's screen); if the engine refuses, the rope stays plain fabric.
do
	local MaterialService = game:GetService("MaterialService")
	if not MaterialService:FindFirstChild("RaftRope") then
		pcall(function()
			local v = Instance.new("MaterialVariant")
			v.Name = "RaftRope"
			v.BaseMaterial = Enum.Material.Fabric
			v.ColorMap = "rbxassetid://102915814617192"
			v.NormalMap = "rbxassetid://123121379685274"
			v.RoughnessMap = "rbxassetid://72116402704958"
			v.MetalnessMap = "rbxassetid://83616826090402"
			v.StudsPerTile = 2
			v.Parent = MaterialService
		end)
	end
end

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

-- Light reaction (brother A 2026-12-10: "lightweight reaction when on anything on water"): a deck piece sinks a
-- little under whoever stands on it and dips more when someone lands on it, then springs back. Looks only.
type Deck = { parts: { BasePart }, homes: { CFrame }, off: number, vel: number, piece: BasePart }
local decks: { [BasePart]: Deck } = {}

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

	-- A dark board under the planks, a bit wider than the floor: no sea shows through the plank gaps or between
	-- floors (brother A 2026-12-10: "blue water patches on the deck").
	-- The terrain sea rounds up to the deck's middle (y 0) and its waves reach ~0.35, so the board sits just under
	-- the plank tops (0.35..0.45), above the waves; only the gaps show it.
	deco(folder, "Underlay", Vector3.new(SIZE + 0.6, 0.1, SIZE + 0.6), base * CFrame.new(0, top - 0.1, 0), Color3.fromRGB(52, 38, 28), Enum.Material.Wood)

	-- Planks: run along Z (across the logs), small gaps, each a bit uneven.
	local width = SIZE / PLANKS
	for i = 1, PLANKS do
		local x = -SIZE / 2 + width * (i - 0.5)
		local h = PLANK_THICK + rng:NextNumber(-0.04, 0.04)
		local cf = base
			* CFrame.new(x, top - h / 2 + rng:NextNumber(-0.03, 0.03), rng:NextNumber(-0.15, 0.15))
			* CFrame.Angles(0, math.rad(rng:NextNumber(-1.2, 1.2)), math.rad(rng:NextNumber(-0.8, 0.8)))
		local shade = rng:NextNumber(0.86, 1.0)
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
			local rope = cylinderAlongX(folder, "Rope", SIZE - 0.3, 0.2, cf, ROPE, Enum.Material.Fabric)
			rope.MaterialVariant = "RaftRope" -- twisted strands (Studio AI material, default.project.json)
			for _, x in { -SIZE / 2 + 0.25, SIZE / 2 - 0.25 } do
				local knot = deco(folder, "Knot", Vector3.new(0.6, 0.9, 0.9), base * CFrame.new(x, top - 0.25, z), ROPE, Enum.Material.Fabric)
				knot.Shape = Enum.PartType.Ball
				knot.MaterialVariant = "RaftRope"
			end
		end
	end

	folder.Parent = piece
	piece.Transparency = 1 -- the flat server floor hides; it still holds you up
	local parts, homes = {}, {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			table.insert(homes, base:ToObjectSpace(p.CFrame))
		end
	end
	decks[piece] = { parts = parts, homes = homes, off = 0, vel = 0, piece = piece }
	piece.Destroying:Connect(function()
		decks[piece] = nil
	end)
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

-- Who is standing on which piece: a short ray down from each nearby character.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local lastPiece: { [Model]: BasePart? } = {}
RunService.Heartbeat:Connect(function(dt)
	local list = {}
	for piece in decks do
		table.insert(list, piece)
	end
	if #list == 0 then
		return
	end
	rayParams.FilterDescendantsInstances = list
	local load: { [BasePart]: number } = {}
	local cam = Workspace.CurrentCamera
	for _, plr in Players:GetPlayers() do
		local char = plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if char and root and cam and (root.Position - cam.CFrame.Position).Magnitude < 120 then
			local hit = Workspace:Raycast(root.Position, Vector3.new(0, -4.5, 0), rayParams)
			local piece = hit and hit.Instance :: BasePart?
			if piece and decks[piece] then
				load[piece] = (load[piece] or 0) + 1
				if lastPiece[char] ~= piece and root.AssemblyLinearVelocity.Y < -6 then
					decks[piece].vel -= math.min(-root.AssemblyLinearVelocity.Y * 0.06, 1.6) -- landing dip
				end
			end
			lastPiece[char] = piece
		end
	end
	dt = math.min(dt, 0.05)
	for piece, d in decks do
		local target = -math.min((load[piece] or 0) * 0.1, 0.25)
		d.vel += ((target - d.off) * 60 - d.vel * 7) * dt -- soft spring
		d.off += d.vel * dt
		if math.abs(d.off) > 0.002 or math.abs(d.vel) > 0.002 or target ~= 0 then
			local base = piece.CFrame * CFrame.new(0, d.off, 0)
			local cfs = table.create(#d.parts)
			for i, home in d.homes do
				cfs[i] = base * home
			end
			Workspace:BulkMoveTo(d.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end)
