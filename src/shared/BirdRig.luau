--!strict
-- One ready-made bird whose own wings flap (brother A 2026-12-10: "actual wings flap, not added ones ... if there's
-- already birds that are plug in play that flap use those"). The mesh is the free Creator Store "Realistic Animated
-- Bird" (asset 122845179554687, AnthonyPixel2886; a skinned red-tail hawk mesh, docs/assets.md). Its wings bend on
-- bones, so we load the mesh by id, rebuild its 19 bones by name (that is how a skinned mesh finds them), and turn the
-- wing bones each frame. Its own animation and scripts are not used. Looks only (clients).
--
-- BirdRig.Build(kind) -> Rig? (yields once per game to load the mesh). Config.BIRD_RIG[kind]: Scale, and either
--   Color (plain colour, no feathers: the white gull) or Tint (feather texture tinted).
-- BirdRig.Pose(rig, flap) flap -1..1: + = wings down, - = wings up.

local AssetService = game:GetService("AssetService")
local Config = require(script.Parent:WaitForChild("Config"))

local MESH = "rbxassetid://5355675841"
local TEXTURE = "rbxassetid://5355675854"

-- name, parent ("" = the mesh part), CFrame in its parent: copied from the asset's own bones.
local BONES: { { any } } = {
	{ "Root", "", CFrame.new(0, 0.3984, -0.4548) },
	{ "Body", "Root", CFrame.new(0, 0.0601, 0.0989) },
	{ "LeftArm1_LoResClavical", "Body", CFrame.new(-0.2990, 0.0762, -0.5082) },
	{ "LeftArm1_LoResUpperArm", "LeftArm1_LoResClavical", CFrame.new(-0.0992, 0, 0, 0.9952, 0.0406, 0.0886, -0.0432, 0.9987, 0.0281, -0.0873, -0.0318, 0.9957) },
	{ "LeftArm1_LoResLowerArm", "LeftArm1_LoResUpperArm", CFrame.new(-0.5636, 0, 0, 0.9978, 0, -0.0666, 0, 1, 0, 0.0666, 0, 0.9978) },
	{ "LeftArm1_LoResHand", "LeftArm1_LoResLowerArm", CFrame.new(-1.7890, 0, 0) },
	{ "LeftLeg1_LoResUpperLeg", "Body", CFrame.new(-0.2688, -0.1837, 0.4838, 0.0917, 0.9902, -0.1055, 0.8396, -0.1338, -0.5264, -0.5353, -0.0403, -0.8437) },
	{ "LeftLeg1_LoResLowerLeg", "LeftLeg1_LoResUpperLeg", CFrame.new(-0.5012, 0, 0, 0.7535, 0, 0.6574, 0, 1, 0, -0.6574, 0, 0.7535) },
	{ "LeftLeg1_LoResFoot", "LeftLeg1_LoResLowerLeg", CFrame.new(-0.3591, 0, 0, 0.9469, -0.0265, -0.3205, 0.0139, -0.9923, 0.1230, -0.3213, -0.1209, -0.9392) },
	{ "RightArm1_LoResClavical", "Body", CFrame.new(0.2990, 0.0762, -0.5082, 1, 0, 0, 0, -1, 0, 0, 0, -1) },
	{ "RightArm1_LoResUpperArm", "RightArm1_LoResClavical", CFrame.new(0.0992, 0, 0, 0.9952, 0.0406, 0.0886, -0.0432, 0.9987, 0.0281, -0.0873, -0.0318, 0.9957) },
	{ "RightArm1_LoResLowerArm", "RightArm1_LoResUpperArm", CFrame.new(0.5636, 0, 0, 0.9978, 0, -0.0666, 0, 1, 0, 0.0666, 0, 0.9978) },
	{ "RightArm1_LoResHand", "RightArm1_LoResLowerArm", CFrame.new(1.7890, 0, 0) },
	{ "RightLeg1_LoResUpperLeg", "Body", CFrame.new(0.2688, -0.1837, 0.4838, 0.0917, 0.9902, -0.1055, -0.8396, 0.1338, 0.5264, 0.5353, 0.0403, 0.8437) },
	{ "RightLeg1_LoResLowerLeg", "RightLeg1_LoResUpperLeg", CFrame.new(0.5012, 0, 0, 0.7535, 0, 0.6574, 0, 1, 0, -0.6574, 0, 0.7535) },
	{ "RightLeg1_LoResFoot", "RightLeg1_LoResLowerLeg", CFrame.new(0.3591, 0, 0, 0.9469, -0.0265, -0.3205, 0.0139, -0.9923, 0.1230, -0.3213, -0.1209, -0.9392) },
	{ "Neck", "Body", CFrame.new(0, 0.0417, -0.8315, 1, 0, 0, 0, 0.9936, -0.1131, 0, 0.1131, 0.9936) },
	{ "Head", "Neck", CFrame.new(0, 0, -0.2418) },
	{ "Tail", "Body", CFrame.new(0, -0.0297, 1.1011) },
}

export type Rig = {
	model: Model,
	body: MeshPart,
	clav: { Bone }, -- left, right shoulder
	lower: { Bone }, -- left, right forearm
	tail: Bone?,
}

local BirdRig = {}

local template: MeshPart | false | nil = nil
local function base(): MeshPart?
	if template == nil then
		local ok, p = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(MESH), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and p then
			p.Name = "Body"
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.TextureContent = Content.fromUri(TEXTURE)
			local made: { [string]: Instance } = {}
			for _, b in BONES do
				local bone = Instance.new("Bone")
				bone.Name = b[1]
				bone.CFrame = b[3]
				bone.Parent = if b[2] == "" then p else made[b[2]]
				made[b[1]] = bone
			end
			template = p
		else
			template = false
		end
	end
	return if template then template else nil
end

function BirdRig.Build(kind: string): Rig?
	local look = (Config :: any).BIRD_RIG and (Config :: any).BIRD_RIG[kind] or (Config :: any).BIRD_RIG and (Config :: any).BIRD_RIG.Gull
	local t = base()
	if not (t and look) then
		return nil
	end
	local p = t:Clone()
	if look.Color then
		p.TextureContent = Content.fromUri("")
		p.Color = look.Color
		p.Material = Enum.Material.SmoothPlastic
	elseif look.Tint then
		p.Color = look.Tint -- multiplies the feather texture
	end
	local m = Instance.new("Model")
	m.Name = "Bird"
	p.Parent = m
	m.PrimaryPart = p
	if look.Scale ~= 1 then
		m:ScaleTo(look.Scale) -- scales the bones with the mesh
	end
	local function bone(name: string): Bone
		return p:FindFirstChild(name, true) :: Bone
	end
	-- legs folded back, as birds fly
	for _, n in { "LeftLeg1_LoResUpperLeg", "RightLeg1_LoResUpperLeg" } do
		bone(n).Transform = CFrame.Angles(0, 0, 1.3)
	end
	return {
		model = m,
		body = p,
		clav = { bone("LeftArm1_LoResClavical"), bone("RightArm1_LoResClavical") },
		lower = { bone("LeftArm1_LoResLowerArm"), bone("RightArm1_LoResLowerArm") },
		tail = bone("Tail"),
	}
end

-- flap -1..1: + = wings down, - = wings up. The forearm trails a little so the wing bends like a real one.
function BirdRig.Pose(rig: Rig, flap: number)
	local a = flap * 0.75
	local fore = CFrame.Angles(0, 0, -flap * 0.35)
	for i = 1, 2 do
		rig.clav[i].Transform = CFrame.Angles(0, 0, a)
		rig.lower[i].Transform = fore
	end
end

return BirdRig
