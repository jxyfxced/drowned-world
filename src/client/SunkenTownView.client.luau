--!strict
-- Draws the sunken street around your crew's town (SunkenTown.luau; brother A 2026-12-09 "a lot more drowned, an
-- underwater town"): drowned beach houses on the sea floor. Each is a Studio AI house mesh (bungalow, raised stilt
-- house, corner shop, two-storey; Config.SUNKEN_HOUSE_LOOK, brother A 2026-12-12 "less plain") over invisible simple
-- walls with a way in, kelp and a fallen lamp post when near, and a broken roof tip floating over each place's first
-- house. Distance LOD: mesh within Draw, detail within Detail (halved in Lite mode). Built once per raft origin,
-- client only (looks only: the chests inside are the server's, ChestService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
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

local LOOK = Config.SUNKEN_HOUSE_LOOK
local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

-- A Part that draws a Studio AI mesh (runtime scripts cannot set MeshPart.MeshId): looks only, nothing collides.
local function meshPart(name: string, mesh: string, texture: string, generated: Vector3, size: Vector3, cf: CFrame, tint: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size -- the part's box is what the camera culls by, so it matches the drawn mesh
	p.CFrame = cf
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.FileMesh
	sm.MeshId = mesh
	sm.TextureId = texture
	sm.Scale = Vector3.new(size.X / generated.X, size.Y / generated.Y, size.Z / generated.Z)
	sm.VertexColor = Vector3.new(tint.R, tint.G, tint.B)
	sm.Parent = p
	return p
end

type Drawn = {
	at: Vector3, -- centre (world), for the distance check
	frame: CFrame, -- floor centre, -Z = the door side
	size: Vector3,
	look: Instance, -- the mesh (parented while within Draw)
	detail: Instance, -- kelp, lamp post (parented while within Detail)
	model: Model,
	walls: { BasePart }, -- invisible gameplay walls, shown from inside (a camera inside sees walls, not the open sea)
	shell: boolean, -- walls are a closed room (not the open stilt house): shown while you or the camera are inside
	near: boolean,
	far: boolean,
	inside: boolean,
}
local drawn: { Drawn } = {}

local function spotSeed(p: Vector3): number
	return math.abs(math.floor(p.X * 7.31 + p.Z * 3.17)) % 100003
end

-- One drowned house: a Studio AI house mesh (one of LOOK.Kinds, picked by its spot) stretched to the house's size
-- from SunkenTown, invisible simple walls to swim around (way in where the mesh's door/window is; a raised house is
-- open underneath), kelp and a fallen lamp post when near. The chest spots (SunkenTown.Chests) are unchanged.
local function house(h: SunkenTown.House, origin: Vector3, parent: Instance)
	local m = Instance.new("Model")
	m.Name = "SunkenHouse_" .. h.place
	local base = h.cframe + origin
	local rng = Random.new(spotSeed(base.Position))
	local kind = LOOK.Kinds[rng:NextInteger(1, #LOOK.Kinds)]
	local s = Vector3.new(h.size.X, h.size.Y * (kind.Tall or 1), h.size.Z)
	local tintC = Color3.new(1, 1, 1):Lerp(h.color, LOOK.Tint)
	local tint = Color3.new(tintC.R * LOOK.Darken, tintC.G * LOOK.Darken, tintC.B * LOOK.Darken)
	local inner = mossy(h.color):Lerp(Color3.new(0, 0, 0), 0.35)
	local walls: { BasePart } = {}
	local function wall(size: Vector3, cf: CFrame)
		local p = part(m, size, base * cf, inner, Enum.Material.WoodPlanks)
		p.Name = "Wall"
		p.Transparency = 1
		p.CanTouch = false
		table.insert(walls, p)
	end
	local T = 1
	local raised = kind.Raised
	if raised then
		-- Stilt house: the body is solid from Raised x height up; under it the crate lies among the pilings.
		local bottom = s.Y * raised
		local top = s.Y * 0.62
		wall(Vector3.new(s.X * 0.8, top - bottom, s.Z * 0.6), CFrame.new(0, (bottom + top) / 2, s.Z * 0.1))
		for _, c in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
			wall(Vector3.new(1.2, bottom, 1.2), CFrame.new(c.X * s.X * 0.38, bottom / 2, s.Z * 0.1 + c.Y * s.Z * 0.28))
		end
	else
		local floor = part(m, Vector3.new(s.X - 2, 1, s.Z - 2), base * CFrame.new(0, 0.5, 0), inner, Enum.Material.WoodPlanks)
		floor.Transparency = 1
		floor.CanTouch = false
		local wx, wz = s.X * 0.82, s.Z * 0.82 -- a little inside the mesh's box (roof overhang, bushes)
		local hy = s.Y * 0.8 -- ceiling under the roof
		wall(Vector3.new(wx, hy, T), CFrame.new(0, hy / 2, wz / 2))
		wall(Vector3.new(T, hy, wz), CFrame.new(-wx / 2, hy / 2, 0))
		wall(Vector3.new(T, hy, wz), CFrame.new(wx / 2, hy / 2, 0))
		wall(Vector3.new(wx, T, wz), CFrame.new(0, hy, 0))
		-- Front wall (-Z, facing the place) with the way in: 6 wide at DoorX, between the DoorY shares of the height.
		local dw = 6
		local dx = math.clamp(kind.DoorX * s.X, -wx / 2 + dw / 2 + 1, wx / 2 - dw / 2 - 1)
		local y0 = kind.DoorY[1] * s.Y
		local y1 = math.min(math.max(kind.DoorY[2] * s.Y, y0 + 7), hy - 1)
		local leftW = dx - dw / 2 + wx / 2
		local rightW = wx / 2 - (dx + dw / 2)
		wall(Vector3.new(leftW, hy, T), CFrame.new(-wx / 2 + leftW / 2, hy / 2, -wz / 2))
		wall(Vector3.new(rightW, hy, T), CFrame.new(wx / 2 - rightW / 2, hy / 2, -wz / 2))
		wall(Vector3.new(dw, hy - y1, T), CFrame.new(dx, (y1 + hy) / 2, -wz / 2))
		if y0 > 0.5 then
			wall(Vector3.new(dw, y0, T), CFrame.new(dx, y0 / 2, -wz / 2))
		end
	end
	local look = meshPart("Look", kind.Mesh, kind.Texture, kind.Size, s, base * CFrame.new(0, s.Y / 2, 0), tint)
	-- Near detail: kelp clumps by the side walls (never in the doorway) and a fallen lamp post by the door.
	local detail = Instance.new("Folder")
	detail.Name = "Detail"
	local K = LOOK.Kelp
	for i = 1, K.Count do
		local ks = K.Size * rng:NextNumber(K.Scale[1], K.Scale[2])
		local x = (if i % 2 == 0 then 1 else -1) * (s.X / 2 + rng:NextNumber(0.5, 3))
		local z = rng:NextNumber(-s.Z / 2, s.Z / 2)
		local kelp = meshPart("Kelp", K.Mesh, K.Texture, K.Size, ks, base * CFrame.new(x, ks.Y / 2, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), Color3.new(0.85, 0.9, 0.85))
		kelp.Parent = detail
	end
	local post = part(detail, Vector3.new(0.8, 12, 0.8), base * CFrame.new(s.X / 2 + 4, 1, -s.Z / 2 - 4) * CFrame.Angles(math.rad(80), 0, math.rad(20)), Color3.fromRGB(60, 70, 80), Enum.Material.Metal)
	post.CanCollide = false
	post.CanQuery = false
	m.Parent = parent
	table.insert(drawn, {
		at = base.Position + Vector3.new(0, s.Y / 2, 0),
		frame = base,
		size = s,
		look = look,
		detail = detail,
		model = m,
		walls = walls,
		shell = not raised,
		near = false,
		far = false,
		inside = false,
	})
end

-- The tip of a broken roof floating at the surface over the place's first house (where its lockbox is).
local function floatingRoof(h: SunkenTown.House, origin: Vector3, parent: Instance)
	local R = LOOK.Roof
	local p = h.cframe.Position + origin
	local rng = Random.new(spotSeed(p) + 11)
	local size = R.Size * R.Scale
	local cf = CFrame.new(p.X, SEA_Y - R.Sink + size.Y / 2, p.Z)
		* CFrame.Angles(math.rad(rng:NextNumber(-6, 6)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-8, 8)))
	local holder = Instance.new("Model")
	holder.Name = "FloatingRoof_" .. h.place
	local roof = meshPart("FloatingRoof", R.Mesh, R.Texture, R.Size, size, cf, Color3.new(1, 1, 1))
	holder.Parent = parent
	table.insert(drawn, {
		at = cf.Position,
		frame = cf,
		size = size,
		look = roof,
		detail = Instance.new("Folder"),
		model = holder,
		walls = {},
		shell = false,
		near = false,
		far = false,
		inside = false,
	})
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
	for _, d in drawn do -- the mesh and detail may be out of their model right now (LOD)
		d.look:Destroy()
		d.detail:Destroy()
	end
	table.clear(drawn)
	view:ClearAllChildren()
	local tx, tz = raft:GetAttribute("TownX"), raft:GetAttribute("TownZ") -- the town centre (the raft starts inside it)
	local origin = if typeof(tx) == "number" and typeof(tz) == "number" then Vector3.new(tx, 0, tz) else Vector3.new(x, 0, z)
	local roofed: { [string]: boolean } = {}
	for i, h in SunkenTown.Houses() do
		house(h, origin, view)
		if not roofed[h.place] then
			roofed[h.place] = true
			floatingRoof(h, origin, view)
		end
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

-- Distance LOD (one loop, a few times a second): the house mesh only within Draw, kelp and lamp post only within
-- Detail (x LiteShare in Lite mode); a camera inside a house sees its walls instead of looking out through the mesh.
task.spawn(function()
	while true do
		task.wait(LOOK.Every)
		local cam = workspace.CurrentCamera
		if not cam then
			continue
		end
		local eye = cam.CFrame.Position
		-- Your character too: invisible walls do not stop the camera (it only stops at solid, see-through < 0.25
		-- parts), so while you swim inside, the walls are shown and the camera stays in the room with you instead of
		-- looking at the house mesh from outside.
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local body: Vector3? = if root and root:IsA("BasePart") then root.Position else nil
		local share = if workspace:GetAttribute("LiteMode") == true then LOOK.LiteShare else 1
		local drawR, detailR = LOOK.Draw * share, LOOK.Detail * share
		for _, d in drawn do
			local dist = (d.at - eye).Magnitude
			local far = dist < drawR
			local near = dist < detailR
			if far ~= d.far then
				d.far = far
				d.look.Parent = if far then d.model else nil
			end
			if near ~= d.near then
				d.near = near
				d.detail.Parent = if near then d.model else nil
			end
			local inside = false
			if near and d.shell then
				local function within(w: Vector3): boolean
					local l = d.frame:PointToObjectSpace(w)
					return math.abs(l.X) < d.size.X * 0.41 and math.abs(l.Z) < d.size.Z * 0.41 and l.Y > 0 and l.Y < d.size.Y * 0.8
				end
				inside = within(eye) or (body ~= nil and within(body))
			end
			if inside ~= d.inside then
				d.inside = inside
				for _, w in d.walls do
					w.Transparency = if inside then 0 else 1
				end
			end
		end
	end
end)
