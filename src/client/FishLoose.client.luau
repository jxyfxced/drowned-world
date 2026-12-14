--!strict
-- A loose fish looks like a real fish (boss 2026-12-14: "the birds been given these like balls ... it needs to just
-- give us fish, like as if we was to use the fishing rod"). CarryService lays a fish down as a plain blue ball part
-- (still the real thing: you click it to pick it up). On each client that ball is hidden and the same FishLook fish
-- the rod shows lies on its side on top of it, flopping a little, and follows it while you carry it. Looks only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FishLook = require(script.Parent:WaitForChild("FishLook"))

local looseFolder = workspace:WaitForChild("Loose")
local holder = Instance.new("Folder")
holder.Name = "LooseFishLooks"
holder.Parent = workspace

type Entry = { fish: any, seed: number }
local looks: { [BasePart]: Entry } = {}

local SIDE = CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2) -- nose along the part's long side, lying on its flank

local function add(part: Instance)
	if not part:IsA("Part") or looks[part] then
		return -- a MeshPart already has its own look
	end
	local item = part:GetAttribute("Item")
	if typeof(item) ~= "string" or not (Config.FISH_TYPES :: any)[item] then
		return
	end
	part.LocalTransparencyModifier = 1
	part.Transparency = 1 -- the ball stays (clicks still find it) but is never seen
	local fish = FishLook.Build(FishLook.KindFor(item), holder, part.Size.X / 1.8)
	looks[part] = { fish = fish, seed = math.random() * 10 }
end

local function remove(part: Instance)
	local e = looks[part :: BasePart]
	if e then
		e.fish.model:Destroy()
		looks[part :: BasePart] = nil
	end
end

for _, p in looseFolder:GetChildren() do
	add(p)
end
looseFolder.ChildAdded:Connect(add)
looseFolder.ChildRemoved:Connect(remove)

local parts: { BasePart } = {}
local cfs: { CFrame } = {}
RunService.Heartbeat:Connect(function()
	if next(looks) == nil then
		return
	end
	table.clear(parts)
	table.clear(cfs)
	local t = os.clock()
	for part, e in looks do
		if not part.Parent then
			remove(part)
			continue
		end
		local _, yaw = part.CFrame:ToOrientation()
		local drop = part.Size.Y / 2 - e.fish.W / 2
		local root = CFrame.new(part.Position - Vector3.new(0, drop, 0)) * CFrame.Angles(0, yaw, 0) * SIDE
		-- a little flop now and then: a short tail beat every few seconds, otherwise lying still
		local beat = math.max(0, math.sin((t + e.seed) * 0.9)) ^ 6
		FishLook.Pose(e.fish, root, (t + e.seed) * 14, 0.15 + beat * 0.9, 0, parts, cfs)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
