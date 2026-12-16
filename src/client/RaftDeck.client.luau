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
local DL = Config.RAFT_DECK_LOOK
local LOG_COLORS = { Color3.fromRGB(118, 80, 48), Color3.fromRGB(132, 92, 56), Color3.fromRGB(104, 70, 42) }
local BOARD = DL.HoneyBase
local WARMTH_JITTER = DL.WarmthJitter
local SEAM_GROOVE = DL.SeamGroove
local STEEL_GRATE = DL.SteelGrate
local HAZARD_Y = DL.HazardYellow
local HAZARD_B = DL.HazardBlack
local ROPE = Color3.fromRGB(232, 200, 150)
local STRAP = Color3.fromRGB(96, 102, 112)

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
	local floorLv = (piece:GetAttribute("FloorLevel") :: number?) or 1
	local isUpper = floorLv >= 2
	local isSteelTile = strong or isUpper
	local gx = (piece:GetAttribute("GridX") :: number?) or 0
	local gz = (piece:GetAttribute("GridZ") :: number?) or 0
	local rng = Random.new(gx * 7919 + gz * 104729 + floorLv * 313 + 17)
	local folder = Instance.new("Folder")
	folder.Name = "Deck"
	local top = piece.Size.Y / 2 -- the walk-on surface, local
	local base = piece.CFrame

	-- Buoyant sub-deck logs/pontoons along the waterline underneath lower-deck tiles
	if not isUpper then
		for i, z in { -SIZE / 3, 0, SIZE / 3 } do
			local y = top - PLANK_THICK - LOG_RADIUS + 0.08
			local len = SIZE + rng:NextNumber(-0.1, 0.7)
			local cf = base * CFrame.new(rng:NextNumber(-0.18, 0.18), y, z + rng:NextNumber(-0.1, 0.1)) * CFrame.Angles(rng:NextNumber(0, 6.28), 0, 0)
			cylinderAlongX(folder, "Log", len, LOG_RADIUS + rng:NextNumber(-0.04, 0.08), cf, LOG_COLORS[(i - 1) % #LOG_COLORS + 1], Enum.Material.Wood)
		end
	else
		-- Structural dark steel cross-beams underneath 2nd-deck tiles
		for _, z in { -SIZE / 3, SIZE / 3 } do
			deco(folder, "DeckBeam", Vector3.new(SIZE, 0.55, 0.65), base * CFrame.new(0, top - PLANK_THICK - 0.28, z), Color3.fromRGB(54, 60, 70), Enum.Material.Metal)
		end
	end

	-- Dark-brown recessed seam groove underlay directly beneath the planks so every plank seam reads crisply
	deco(folder, "Underlay", Vector3.new(SIZE + 0.35, 0.12, SIZE + 0.35), base * CFrame.new(0, top - 0.14, 0), if isSteelTile then Color3.fromRGB(36, 40, 48) else SEAM_GROOVE, if isSteelTile then Enum.Material.Metal else Enum.Material.Wood)

	-- Crisp horizontal boardwalk planks (flush & level for stations, subtle +/-10 RGB warmth variation)
	-- or riveted coastal steel/dark timber grating + hazard corner plates for Reinforced / 2nd-Deck tiles.
	local width = SIZE / PLANKS
	local baseR, baseG, baseB = math.floor(BOARD.R * 255 + 0.5), math.floor(BOARD.G * 255 + 0.5), math.floor(BOARD.B * 255 + 0.5)
	for i = 1, PLANKS do
		local z = -SIZE / 2 + width * (i - 0.5)
		local h = PLANK_THICK + rng:NextNumber(-0.008, 0.008)
		local cf = base
			* CFrame.new(rng:NextNumber(-0.05, 0.05), top - h / 2, z)
			* CFrame.Angles(0, math.rad(rng:NextNumber(-0.22, 0.22)), 0)
		if isSteelTile then
			local shade = rng:NextNumber(0.92, 1.05)
			local col = Color3.new(math.clamp(STEEL_GRATE.R * shade, 0, 1), math.clamp(STEEL_GRATE.G * shade, 0, 1), math.clamp(STEEL_GRATE.B * shade, 0, 1))
			deco(folder, "GratePlank", Vector3.new(SIZE - 0.14, h, width - 0.18), cf, col, Enum.Material.DiamondPlate)
		else
			local dr = rng:NextInteger(-WARMTH_JITTER, WARMTH_JITTER)
			local dg = rng:NextInteger(-WARMTH_JITTER, WARMTH_JITTER)
			local db = rng:NextInteger(-math.floor(WARMTH_JITTER * 0.7), math.floor(WARMTH_JITTER * 0.7))
			local col = Color3.fromRGB(
				math.clamp(baseR + dr, 0, 255),
				math.clamp(baseG + dg, 0, 255),
				math.clamp(baseB + db, 0, 255)
			)
			local plank = deco(folder, "Plank", Vector3.new(SIZE - 0.14, h, width - 0.16), cf, col, Enum.Material.WoodPlanks)
			plank.MaterialVariant = Config.LOOK_WOOD_VARIANT.Name
		end
	end

	-- Reinforced / 2nd-deck riveted steel straps & hazard-striped corner plates; standard deck gets subtle rope ties
	if isSteelTile then
		for _, x in { -SIZE / 3, SIZE / 3 } do
			deco(folder, "Strap", Vector3.new(0.55, 0.08, SIZE - 0.25), base * CFrame.new(x, top + 0.03, 0), STRAP, Enum.Material.Metal)
		end
		for _, cx in { -SIZE / 2 + 0.9, SIZE / 2 - 0.9 } do
			for _, cz in { -SIZE / 2 + 0.9, SIZE / 2 - 0.9 } do
				deco(folder, "HazardCorner", Vector3.new(1.4, 0.09, 1.4), base * CFrame.new(cx, top + 0.04, cz), HAZARD_Y, Enum.Material.Metal)
				deco(folder, "HazardStripe", Vector3.new(1.42, 0.1, 0.42), base * CFrame.new(cx, top + 0.045, cz) * CFrame.Angles(0, math.rad(45), 0), HAZARD_B, Enum.Material.Metal)
			end
		end
	else
		for _, x in { -SIZE / 2 + 0.65, SIZE / 2 - 0.65 } do
			local rope = deco(folder, "Rope", Vector3.new(0.24, 0.16, SIZE - 0.4), base * CFrame.new(x, top + 0.04, 0), ROPE, Enum.Material.Fabric)
			rope.MaterialVariant = "RaftRope"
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
