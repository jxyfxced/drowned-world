--!strict
-- TreeLook (a/leafy-trees, A-AI 2026-12-13; boss: "can all trees kinda have leaves but not fps killing" / "not cheap
-- still needs to look good"): the game's trees with real leaves, made in Blender (art/blender/scripts/real/trees.py).
-- One shared model per kind (Config.TREES): the server loads each once with InsertService into
-- ReplicatedStorage.TreeLooks; every tree in the game is a clone of it (two MeshParts: an opaque trunk and a cut-out
-- leaves mesh with CastShadow off), so a whole street of palms costs two meshes and two textures.
-- TreeLook.Place(kind, cf, height, parent) -> Model?  cf = the foot of the trunk (Y up), height in studs.
-- It returns nil when the model can't load: callers keep their old look then.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TreeLook = {}

local DEFS = (Config :: any).TREES or {}
local templates: { [string]: Model | false } = {}
local loading: { [string]: boolean } = {}

local function looks(): Instance?
	return ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Looks")
end

local function folder(): Folder
	local f = ReplicatedStorage:FindFirstChild("TreeLooks")
	if not f then
		f = Instance.new("Folder")
		f.Name = "TreeLooks"
		f.Parent = ReplicatedStorage
	end
	return f :: Folder
end

-- server: load one kind and tidy it (anchored, no collisions, the surface looks, leaves cut out and shadowless, the
-- pivot at the trunk's foot, attribute Height = native height)
local function build(kind: string, def: any): Model?
	local ok, holder = pcall(function()
		return InsertService:LoadAsset(def.Model)
	end)
	if not ok or not holder then
		warn("[TreeLook] tree did not load, old look stays:", kind, holder)
		return nil
	end
	local m = Instance.new("Model")
	m.Name = kind
	local trunk: MeshPart? = nil
	for _, d in holder:GetDescendants() do
		if d:IsA("MeshPart") then
			local isLeaves = string.find(d.Name, "Leaves") ~= nil
			d.Anchored = true
			d.CanCollide, d.CanTouch = false, false
			d.CanQuery = false
			d.Massless = true
			d.CastShadow = not isLeaves -- leaves: no shadow pass (phones)
			d.RenderFidelity = Enum.RenderFidelity.Automatic -- far trees drop to the simpler mesh levels
			for _, old in d:GetChildren() do
				if old:IsA("SurfaceAppearance") then
					old:Destroy()
				end
			end
			local lk = looks()
			local sa = lk and lk:FindFirstChild(if isLeaves then def.Leaves else def.Trunk)
			if sa and sa:IsA("SurfaceAppearance") then
				local c = sa:Clone()
				if isLeaves then
					c.AlphaMode = Enum.AlphaMode.Transparency -- the colour map's alpha cuts the leaflets out
				end
				c.Parent = d
			end
			d.Name = if isLeaves then "Leaves" else "Trunk"
			d.Parent = m
			if not isLeaves then
				trunk = d
			end
		end
	end
	holder:Destroy()
	if not trunk then
		warn("[TreeLook] no trunk mesh in", kind)
		return nil
	end
	m.PrimaryPart = trunk
	local cf, size = m:GetBoundingBox()
	-- the foot: bottom of the box, at the trunk's own foot across (Config Foot = fraction of the trunk box, X/Z)
	local foot = def.Foot or Vector3.zero
	local tb = (trunk :: MeshPart).Size
	local tp = (trunk :: MeshPart).Position
	m.WorldPivot = CFrame.new(tp.X + foot.X * tb.X, cf.Position.Y - size.Y / 2, tp.Z + foot.Z * tb.Z)
	m:SetAttribute("Height", size.Y)
	return m
end

-- The shared template, or nil if it can't load. Server: loads it (yields, once). Client: waits for the server's copy.
function TreeLook.Get(kind: string, wait: number?): Model?
	local got = templates[kind]
	if got ~= nil then
		return got or nil
	end
	local def = DEFS[kind]
	if not def then
		return nil
	end
	if RunService:IsServer() then
		if loading[kind] then
			while templates[kind] == nil do
				task.wait(0.1)
			end
			return templates[kind] or nil
		end
		loading[kind] = true
		local m = build(kind, def)
		if m then
			m.Parent = folder()
		end
		templates[kind] = m or false
		return m
	end
	local f = ReplicatedStorage:WaitForChild("TreeLooks", wait or 20)
	local m = f and f:WaitForChild(kind, wait or 20)
	if m and m:IsA("Model") then
		templates[kind] = m
		return m
	end
	return nil -- not cached as missing: a later call may still find it
end

-- A tree of `kind` standing at cf (its foot), `height` studs tall. Nil if the model isn't there.
function TreeLook.Place(kind: string, cf: CFrame, height: number, parent: Instance?, wait: number?): Model?
	local t = TreeLook.Get(kind, wait)
	if not t then
		return nil
	end
	local m = t:Clone()
	local native = (t:GetAttribute("Height") :: number?) or 20
	m:ScaleTo(math.max(height / native, 0.05))
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- Preload on the server so the first clients find it ready.
function TreeLook.Preload()
	for kind in DEFS do
		task.spawn(TreeLook.Get, kind)
	end
end

return TreeLook
