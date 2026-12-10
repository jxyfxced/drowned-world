--!strict
-- Raft floats (tasks.md "Look like 100 Days at Sea" part 1, B-AI 2026-12-10). Client display only: nothing is sent
-- to the server. RaftDeck.client draws the planks, logs and rope of each 12x12 floor; this adds plastic drums under
-- every OPEN edge of the raft (a side with no floor next to it), peeking out past the deck so from the water the raft
-- reads as a homemade deck floating on barrels. When a floor is built or breaks, that raft's drums are redrawn.
-- 3 parts per drum (body + 2 dark rims), Config.RAFT_FLOATS.PerEdge drums per open side; no collide/touch/query.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local F = Config.RAFT_FLOATS
local SIZE: number = Config.RAFT_CELL_SIZE
local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function deco(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = "Float"
	p.Shape = Enum.PartType.Cylinder -- axis = X
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function isPiece(inst: Instance): boolean
	return inst:IsA("BasePart") and inst:GetAttribute("GridX") ~= nil
end

local function redraw(raft: Instance)
	local old = raft:FindFirstChild("Floats")
	if old then
		old:Destroy()
	end
	local cells: { [string]: boolean } = {}
	local pieces: { BasePart } = {}
	for _, child in raft:GetChildren() do
		if isPiece(child) then
			local part = child :: BasePart
			cells[`{part:GetAttribute("GridX")},{part:GetAttribute("GridZ")}`] = true
			table.insert(pieces, part)
		end
	end
	if #pieces == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Floats"
	for _, piece in pieces do
		local gx = piece:GetAttribute("GridX") :: number
		local gz = piece:GetAttribute("GridZ") :: number
		local rng = Random.new(gx * 7919 + gz * 104729 + 31)
		local top = piece.Size.Y / 2
		for _, s in SIDES do
			if not cells[`{gx + s[1]},{gz + s[2]}`] then
				-- Local frame of this side: "out" points away from the deck, "along" runs down the edge.
				local out = Vector3.new(s[1], 0, s[2])
				local along = Vector3.new(-s[2], 0, s[1])
				for i = 1, F.PerEdge do
					local t = (i - 0.5) / F.PerEdge - 0.5 -- -0.25, 0.25 for two drums
					local pos = out * (SIZE / 2 - F.Radius + F.Out) + along * (t * SIZE + rng:NextNumber(-0.4, 0.4))
						+ Vector3.new(0, top - F.Drop + rng:NextNumber(-0.1, 0.1), 0)
					-- Cylinder axis (X) along the edge, a small random roll so the drums aren't all the same.
					local cf = piece.CFrame
						* CFrame.fromMatrix(pos, along, Vector3.yAxis)
						* CFrame.Angles(rng:NextNumber(0, 6.28), math.rad(rng:NextNumber(-6, 6)), 0)
					local color = F.Colors[rng:NextInteger(1, #F.Colors)]
					local d = F.Radius * 2
					deco(folder, Vector3.new(F.Length, d, d), cf, color, Enum.Material.SmoothPlastic)
					for _, e in { -1, 1 } do
						deco(folder, Vector3.new(0.18, d + 0.12, d + 0.12), cf * CFrame.new(e * (F.Length / 2 - 0.25), 0, 0), F.Band, Enum.Material.Plastic)
					end
				end
			end
		end
	end
	folder.Parent = raft
end

local queued: { [Instance]: boolean } = {}
local function queue(raft: Instance)
	if queued[raft] then
		return
	end
	queued[raft] = true
	task.delay(0.2, function() -- one redraw for a burst of pieces (a raft loading, a storm wave)
		queued[raft] = nil
		if raft.Parent then
			redraw(raft)
		end
	end)
end

local function watchRaft(raft: Instance)
	queue(raft)
	raft.ChildAdded:Connect(function(child)
		if isPiece(child) then
			queue(raft)
		end
	end)
	raft.ChildRemoved:Connect(function(child)
		if isPiece(child) then
			queue(raft)
		end
	end)
end

local rafts = Workspace:WaitForChild("Rafts")
for _, raft in rafts:GetChildren() do
	watchRaft(raft)
end
rafts.ChildAdded:Connect(watchRaft)
