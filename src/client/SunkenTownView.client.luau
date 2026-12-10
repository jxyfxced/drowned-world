--!strict
-- Draws the sunken street around your crew's town (SunkenTown.luau; brother A 2026-12-09 "a lot more drowned, an
-- underwater town"): drowned beach houses on the sea floor, each with an open doorway, empty windows, a caved-in roof
-- with a hole to swim through, seaweed, a fallen lamp post. Built once per raft origin, client only (looks only:
-- the chests inside are the server's, ChestService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SunkenTown = require(Shared:WaitForChild("SunkenTown"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")

local view = Instance.new("Folder")
view.Name = "SunkenTownView"
view.Parent = workspace

local function myRaft(): Model?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return if raft and raft:IsA("Model") then raft else nil
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local ALGAE = Color3.fromRGB(70, 120, 80)
local function mossy(c: Color3): Color3
	return c:Lerp(ALGAE, 0.25)
end

-- One drowned house: floor, 4 walls (door in the front, windows left/right), half a roof.
local function house(h: SunkenTown.House, origin: Vector3, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "SunkenHouse_" .. h.place
	local s = h.size
	local base = h.cframe + origin
	local wall = mossy(h.color)
	local T = 1
	part(m, Vector3.new(s.X, 1, s.Z), base * CFrame.new(0, 0.5, 0), Color3.fromRGB(150, 130, 100), Enum.Material.WoodPlanks)
	-- Back wall (solid) and side walls (with a window gap in the middle).
	part(m, Vector3.new(s.X, s.Y, T), base * CFrame.new(0, s.Y / 2, s.Z / 2), wall)
	for _, side in { -1, 1 } do
		local x = side * s.X / 2
		local seg = (s.Z - 6) / 2
		part(m, Vector3.new(T, s.Y, seg), base * CFrame.new(x, s.Y / 2, -s.Z / 2 + seg / 2), wall)
		part(m, Vector3.new(T, s.Y, seg), base * CFrame.new(x, s.Y / 2, s.Z / 2 - seg / 2), wall)
		part(m, Vector3.new(T, 4, 6), base * CFrame.new(x, 2, 0), wall) -- below the window
		part(m, Vector3.new(T, s.Y - 9, 6), base * CFrame.new(x, 9 + (s.Y - 9) / 2, 0), wall) -- above it
	end
	-- Front wall with an open doorway (6 wide, 9 high), facing the place (-Z of the house frame).
	local side = (s.X - 6) / 2
	part(m, Vector3.new(side, s.Y, T), base * CFrame.new(-s.X / 2 + side / 2, s.Y / 2, -s.Z / 2), wall)
	part(m, Vector3.new(side, s.Y, T), base * CFrame.new(s.X / 2 - side / 2, s.Y / 2, -s.Z / 2), wall)
	part(m, Vector3.new(6, s.Y - 9, T), base * CFrame.new(0, 9 + (s.Y - 9) / 2, -s.Z / 2), wall)
	-- Door frame: a bright trim so the way in reads from far (research: "doorways get a stripe").
	part(m, Vector3.new(6.6, 0.6, 1.4), base * CFrame.new(0, 9.2, -s.Z / 2), Color3.fromRGB(255, 220, 90), Enum.Material.Neon)
	-- Half a roof, tilted down where it caved in: the other half is open to swim in from above.
	local roof = Color3.fromRGB(180, 90, 70):Lerp(ALGAE, 0.3)
	part(m, Vector3.new(s.X + 2, 1, s.Z / 2 + 1), base * CFrame.new(0, s.Y + 0.5, s.Z / 4) * CFrame.Angles(math.rad(-12), 0, 0), roof, Enum.Material.Slate)
	-- Seaweed: a few tall thin green strands by the walls.
	local rng = Random.new(math.floor(base.X * 7 + base.Z))
	for _ = 1, 5 do
		local x = rng:NextNumber(-s.X / 2 - 3, s.X / 2 + 3)
		local z = if rng:NextNumber() < 0.5 then -s.Z / 2 - 2 else s.Z / 2 + 2
		local hgt = rng:NextNumber(4, 9)
		local weed = part(m, Vector3.new(0.6, hgt, 0.6), base * CFrame.new(x, hgt / 2, z) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-12, 12))), Color3.fromRGB(60, 170, 90), Enum.Material.Grass)
		weed.CanCollide = false
	end
	-- A fallen lamp post by the door.
	local post = part(m, Vector3.new(0.8, 12, 0.8), base * CFrame.new(s.X / 2 + 4, 1, -s.Z / 2 - 4) * CFrame.Angles(math.rad(80), 0, math.rad(20)), Color3.fromRGB(60, 70, 80), Enum.Material.Metal)
	post.CanCollide = false
	m.Parent = parent
end

local builtFor: string? = nil
local function rebuild()
	local raft = myRaft()
	local x, z = raft and raft:GetAttribute("OriginX"), raft and raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return
	end
	local key = `{x},{z}`
	if key == builtFor then
		return
	end
	builtFor = key
	view:ClearAllChildren()
	local tx, tz = raft:GetAttribute("TownX"), raft:GetAttribute("TownZ") -- the town centre (the raft starts inside it)
	local origin = if typeof(tx) == "number" and typeof(tz) == "number" then Vector3.new(tx, 0, tz) else Vector3.new(x, 0, z)
	for i, h in SunkenTown.Houses() do
		house(h, origin, view)
		if i % 6 == 0 then
			task.wait()
		end
	end
end

-- Wait for the map templates (place sizes) so the layout matches the server's chests.
task.spawn(function()
	ReplicatedStorage:WaitForChild("MapTemplates", 30)
	while true do
		if player:GetAttribute("InLobby") ~= true then
			rebuild()
		end
		task.wait(2)
	end
end)
