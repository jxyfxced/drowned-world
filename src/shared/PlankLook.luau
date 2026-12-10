--!strict
-- A plank looks like planks (brother A 2026-12-10: "make wood in game look like planks"): a Studio AI mesh of three
-- boards tied with rope, put on a plain Part with a SpecialMesh so the part stays a part (night mimics disguise as a
-- plank with the same look, MimicService; carried planks, CarryService; floating planks, DebrisService).
-- PlankLook.Apply(part): sizes the mesh to the part. PlankLook.Remove(part): back to a plain part (a mimic reveals).
local Config = require(script.Parent:WaitForChild("Config"))

local PlankLook = {}

function PlankLook.Apply(part: BasePart)
	local look = Config.PLANK_MESH
	if not look then
		return
	end
	local mesh = part:FindFirstChild("PlankMesh") :: SpecialMesh? or Instance.new("SpecialMesh")
	mesh.Name = "PlankMesh"
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = look.Mesh
	mesh.TextureId = look.Texture
	local s = part.Size
	mesh.Scale = Vector3.new(s.X / look.MeshSize.X, s.Y / look.MeshSize.Y, s.Z / look.MeshSize.Z)
	mesh.Parent = part
	part.Color = Color3.new(1, 1, 1) -- the texture shows its own colours
end

function PlankLook.Remove(part: BasePart)
	local mesh = part:FindFirstChild("PlankMesh")
	if mesh then
		mesh:Destroy()
	end
end

return PlankLook
