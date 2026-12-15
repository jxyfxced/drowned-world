--!strict
-- DinghyLook: a Studio AI mesh skin for the crew Dinghy that BoatService (A-AI) builds out of parts (Config.BOAT_LOOK).
-- Look only: the mesh has no collision; A's Hull/Floor/Rail stay as the invisible collision, seats and prompts are
-- untouched, and the Prop keeps its Wake particles. If the mesh fails to load, the boat keeps its part look.
--
--   DinghyLook.Dress(model)   -- call once after building, before or after PivotTo; never yields

local AssetService = game:GetService("AssetService")

local Config = require(script.Parent:WaitForChild("Config"))
local LookRetry = require(script.Parent:WaitForChild("LookRetry"))

local DinghyLook = {}

local LOOK = Config.BOAT_LOOK
local template: MeshPart? = nil
local loading = false
local loaded = false
local waiting: { () -> () } = {}

local function load()
	loading = true
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(LOOK.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if ok and result then
		local mesh = result :: MeshPart
		mesh.Name = "DinghyMesh"
		if LOOK.Texture ~= "" then
			mesh.TextureContent = Content.fromUri(LOOK.Texture)
		end
		mesh.Size = LOOK.Size
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanQuery = false
		mesh.CanTouch = false
		mesh.Massless = true
		mesh.CastShadow = true
		template = mesh
	elseif LookRetry.Later("Dinghy", load) then
		-- try again in 30 s (a new asset can still be processing); boats dressed meanwhile wait in the list
		warn("[DinghyLook] mesh did not load, trying again soon:", result)
		return
	else
		warn("[DinghyLook] mesh did not load, keeping the part boat:", result)
	end
	loaded = true
	for _, fn in waiting do
		task.spawn(fn)
	end
	table.clear(waiting)
end

local function apply(model: Model)
	local hull = model.PrimaryPart
	if not template or not hull or not model.Parent or model:FindFirstChild("DinghyMesh") then
		return
	end
	local mesh = template:Clone()
	mesh.CFrame = hull.CFrame * CFrame.new(LOOK.Offset)
	mesh.Parent = model
	for _, name in LOOK.Hide do
		for _, p in model:GetChildren() do
			if p.Name == name and p:IsA("BasePart") then
				p.Transparency = 1
			end
		end
	end
end

function DinghyLook.Dress(model: Model)
	if LOOK.Mesh == "" then
		return
	end
	if loaded then
		apply(model)
		return
	end
	table.insert(waiting, function()
		apply(model)
	end)
	if not loading then
		task.spawn(load)
	end
end

return DinghyLook
