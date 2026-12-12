--!strict
-- BlenderModels: loads each Blender-made rigged model (Config.BLENDER_MODELS, uploaded by us 2026-12-12) once with
-- InsertService:LoadAsset into ReplicatedStorage.BlenderModels, ready for clients (BlenderSkin) to clone. Looks only.
-- Fixes what the importer did: the big sea ones came in shrunk by the 2048-stud import cap (scaled to Width), and
-- some lost their texture (the uploaded Image is put on every mesh). A model that fails to load is just missing:
-- clients keep the old look.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local B = Config.BLENDER_MODELS

local BlenderModels = {}

local folder: Folder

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
		if d:IsA("MeshPart") then
			-- Retex = true: use def.Texture even over the texture baked into the uploaded model (a recolour without a
			-- new model upload, e.g. the iguana's natural green 2026-12-12).
			if (d.TextureID == "" or def.Retex) and not d:FindFirstChildWhichIsA("SurfaceAppearance") then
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
		task.spawn(function()
			local ok, res = pcall(InsertService.LoadAsset, InsertService, def.Model)
			if not ok or typeof(res) ~= "Instance" then
				warn("[BlenderModels] could not load " .. name .. ": " .. tostring(res))
				return
			end
			local m = prepare(name, def, res)
			if m then
				m.Parent = folder
			end
		end)
	end
end

return BlenderModels
