--!strict
-- BlenderModels: loads each Blender-made rigged model (Config.BLENDER_MODELS, uploaded by us 2026-12-12) once with
-- InsertService:LoadAsset into ReplicatedStorage.BlenderModels, ready for clients (BlenderSkin) to clone. Looks only.
-- Fixes what the importer did: the big sea ones came in shrunk by the 2048-stud import cap (scaled to Width), and
-- some lost their texture (the uploaded Image is put on every mesh). A model that fails to load is just missing:
-- clients keep the old look.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))

local B = Config.BLENDER_MODELS

local BlenderModels = {}

local folder: Folder
local looks = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Looks")

-- def.Plain = mesh-name prefixes that get no texture (BlenderSkin colours them)
local function isPrefixed(list: { string }?, name: string): boolean
	for _, p in list or {} do
		if string.sub(name, 1, #p) == p then
			return true
		end
	end
	return false
end

local function isPlain(def: any, name: string): boolean
	return isPrefixed(def.Plain, name)
end

local function prepare(name: string, def: any, container: Instance): Model?
	local inner = container:FindFirstChildWhichIsA("Model") or container
	local m = Instance.new("Model")
	m.Name = name
	for _, c in inner:GetChildren() do
		c.Parent = m
	end
	container:Destroy()
	local biggest: MeshPart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
		if d:IsA("MeshPart") and isPlain(def, d.Name) then
			-- a plain piece (a dog's collar): no texture, coloured per creature by the client (BlenderSkin)
			d.TextureID = ""
			d.Material = Enum.Material.SmoothPlastic
		elseif d:IsA("MeshPart") then
			-- Surface = a SurfaceAppearance in ReplicatedStorage.Shared.Looks (PBR colour / normal / roughness maps,
			-- realism pass a/realism-1): it goes on every non-plain mesh and wins over any texture
			-- NoSurface = mesh-name prefixes that keep def.Texture instead (the saucer's glowing lights and glass dome)
			local look = def.Surface and not isPrefixed(def.NoSurface, d.Name) and looks and looks:FindFirstChild(def.Surface)
			if look and look:IsA("SurfaceAppearance") then
				for _, old in d:GetChildren() do
					if old:IsA("SurfaceAppearance") then
						old:Destroy()
					end
				end
				local sa = look:Clone()
				if string.find(d.Name, "Fur") or string.find(d.Name, "Fins") then
					sa.AlphaMode = Enum.AlphaMode.Transparency -- fur cards (realism-2): the colour map's alpha cuts the tufts out
				end
				sa.Parent = d
			end
			-- Retex = true: use def.Texture even over the texture baked into the uploaded model (a recolour without a
			-- new model upload, e.g. the iguana's natural green 2026-12-12).
			if d.TextureID:find("136215617009689") or d.TextureID:find("86229252406338") then
				d.TextureID = if d:FindFirstChildWhichIsA("SurfaceAppearance") then "" elseif def.Texture then "rbxassetid://" .. tostring(def.Texture) else ""
			elseif (d.TextureID == "" or def.Retex) and not d:FindFirstChildWhichIsA("SurfaceAppearance") then
				d.TextureID = "rbxassetid://" .. tostring(def.Texture)
			end
			for _, g in def.Glow or {} do
				if string.sub(d.Name, 1, #g) == g then
					d.Material = Enum.Material.Neon
				end
			end
			local b = biggest
			if not b or d.Size.Magnitude > b.Size.Magnitude then
				biggest = d
			end
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
			d:Destroy() -- never scripts from an asset
		end
	end
	if not biggest then
		m:Destroy()
		return nil
	end
	m.PrimaryPart = biggest
	biggest.PivotOffset = CFrame.identity -- the importer turns the pivot (FBX Z-up): keep the box world-aligned
	if def.Width then
		local _, size = m:GetBoundingBox()
		if size.X > 0 then
			m:ScaleTo(m:GetScale() * def.Width / size.X)
		end
	end
	return m
end

function BlenderModels.Init()
	folder = Instance.new("Folder")
	folder.Name = "BlenderModels"
	folder.Parent = ReplicatedStorage
end

function BlenderModels.Start()
	if not B.Enabled then
		return
	end
	for name, def in B :: any do
		if type(def) ~= "table" or not def.Model then
			continue
		end
		local function loadOne()
			local ok, res = pcall(InsertService.LoadAsset, InsertService, def.Model)
			if not ok or typeof(res) ~= "Instance" then
				warn("[BlenderModels] could not load " .. name .. ": " .. tostring(res))
				-- try again later (a new asset can still be processing); clients that retry put it on when it appears
				LookRetry.Later("Blender" .. name, loadOne)
				return
			end
			local m = prepare(name, def, res)
			if m then
				m.Parent = folder
			end
		end
		task.spawn(loadOne)
	end
end

return BlenderModels
