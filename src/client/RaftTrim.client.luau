--!strict
-- Raft tiers (brother A's kept idea 4, A-AI 2026-12-12): the raft's open edges show how far the crew has built.
-- RaftService sets raft attribute "RaftTier" from the number of floor pieces (Config.RAFT_TIERS):
--   1 Rope     short posts with a rope between them
--   2 Rail     posts with two plank rails
--   3 Painted  the rails painted (Trim colour) with a bright stripe (Stripe colour) along the deck edge
-- Looks only, on this screen: local parts in workspace.RaftTrimLocal, no collisions, touches, raycasts or shadows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SIZE = Config.RAFT_CELL_SIZE
local WOOD = Color3.fromRGB(120, 84, 54)
local CURB = Config.RAFT_DECK_LOOK.RimCurb
local PONTOON = Color3.fromRGB(94, 62, 36)
local ROPE = Color3.fromRGB(222, 190, 140)
local POST_WHITE = Color3.fromRGB(240, 236, 226)

local root = Instance.new("Folder")
root.Name = "RaftTrimLocal"
root.Parent = workspace

local folders: { [Model]: Folder } = {}
local dirty: { [Model]: boolean } = {}

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, cylinder: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if cylinder then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Parent = parent
	return p
end

-- One open side of a piece. edge = CFrame on the deck top at the middle of that side, X along the side.
local function side(parent: Instance, edge: CFrame, tier: number, isLowerDeck: boolean)
	-- Darker weathered timber perimeter rim curb flush along every exposed outer deck edge
	part(parent, Vector3.new(SIZE + 0.24, 0.55, 0.65), edge * CFrame.new(0, 0.12, 0.28), CURB, Enum.Material.WoodPlanks)
	-- Thick buoyant outer pontoon log along the waterline underneath lower-deck exposed edges
	if isLowerDeck then
		part(parent, Vector3.new(SIZE + 0.4, 1.85, 1.85), edge * CFrame.new(0, -1.25, -0.35), PONTOON, Enum.Material.Wood, true)
	end
	local t = Config.RAFT_TIERS[tier]
	local half = SIZE / 2 - 0.3
	local inset = CFrame.new(0, 0, 0.35) -- a little in from the very edge (local -Z points out to sea)
	local postColor = if tier >= 3 then POST_WHITE else WOOD
	local posts = if tier >= 2 then { -half, 0, half } else { -half, half }
	local height = if tier >= 2 then 2.4 else 1.8
	for _, x in posts do
		part(parent, Vector3.new(0.45, height, 0.45), edge * inset * CFrame.new(x, height / 2, 0), postColor, Enum.Material.Wood)
	end
	if tier == 1 then
		-- a rope that sags a little: two pieces meeting low in the middle
		for _, sgn in { -1, 1 } do
			local a = edge * inset * CFrame.new(sgn * half, 1.5, 0)
			local b = edge * inset * CFrame.new(0, 1.15, 0)
			local mid = a.Position:Lerp(b.Position, 0.5)
			local len = (a.Position - b.Position).Magnitude
			part(parent, Vector3.new(len, 0.2, 0.2), CFrame.lookAt(mid, b.Position) * CFrame.Angles(0, math.rad(90), 0), ROPE, Enum.Material.Fabric, true)
		end
		return
	end
	local railColor = if tier >= 3 and t.Trim then t.Trim else WOOD
	local railMaterial = if tier >= 3 then Enum.Material.SmoothPlastic else Enum.Material.Wood
	part(parent, Vector3.new(SIZE - 0.2, 0.35, 0.3), edge * inset * CFrame.new(0, height, 0), railColor, railMaterial)
	part(parent, Vector3.new(SIZE - 0.2, 0.3, 0.25), edge * inset * CFrame.new(0, height * 0.5, 0), railColor, railMaterial)
	if tier >= 3 and t.Stripe then
		part(parent, Vector3.new(SIZE, 0.35, 0.12), edge * CFrame.new(0, -0.3, -0.05), t.Stripe, Enum.Material.SmoothPlastic)
	end
end

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function rebuild(raft: Model)
	local old = folders[raft]
	if old then
		old:Destroy()
		folders[raft] = nil
	end
	if not raft.Parent then
		return
	end
	local tier = raft:GetAttribute("RaftTier")
	if typeof(tier) ~= "number" or not Config.RAFT_TIERS[tier] then
		return
	end
	local cells: { [string]: BasePart } = {}
	for _, child in raft:GetChildren() do
		local gx, gz = child:GetAttribute("GridX"), child:GetAttribute("GridZ")
		if child:IsA("BasePart") and typeof(gx) == "number" and typeof(gz) == "number" then
			cells[`{gx},{gz}`] = child
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = raft.Name
	for _, piece in cells do
		local gx, gz = piece:GetAttribute("GridX") :: number, piece:GetAttribute("GridZ") :: number
		local isLower = ((piece:GetAttribute("FloorLevel") :: number?) or 1) == 1
		local top = piece.CFrame * CFrame.new(0, piece.Size.Y / 2, 0)
		for _, d in DIRS do
			if cells[`{gx + d[1]},{gz + d[2]}`] then
				continue -- a neighbour floor: not an edge
			end
			-- Grid X/Z run along the raft's own X/Z (RaftService places cells at origin + grid * size).
			local out = Vector3.new(d[1], 0, d[2])
			local edge = top * CFrame.new(out * (SIZE / 2)) * CFrame.lookAt(Vector3.zero, out)
			side(folder, edge, tier, isLower)
		end
	end
	folder.Parent = root
	folders[raft] = folder
end

local function mark(raft: Model)
	if dirty[raft] then
		return
	end
	dirty[raft] = true
	task.delay(0.3, function()
		dirty[raft] = nil
		rebuild(raft)
	end)
end

local function watch(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local function hook(child: Instance)
		if child:IsA("BasePart") then
			child:GetPropertyChangedSignal("CFrame"):Connect(function()
				mark(raft)
			end)
		end
	end
	raft.ChildAdded:Connect(function(child)
		hook(child)
		mark(raft)
	end)
	raft.ChildRemoved:Connect(function()
		mark(raft)
	end)
	for _, child in raft:GetChildren() do
		hook(child)
	end
	raft:GetAttributeChangedSignal("RaftTier"):Connect(function()
		mark(raft)
	end)
	raft.AncestryChanged:Connect(function()
		if not raft.Parent then
			mark(raft)
		end
	end)
	mark(raft)
end

local rafts = workspace:WaitForChild("Rafts")
rafts.ChildAdded:Connect(watch)
for _, r in rafts:GetChildren() do
	watch(r)
end
