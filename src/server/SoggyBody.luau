--!strict
-- SoggyBody (realism-6): swaps a Soggy's blocky R15 avatar pieces for the Blender waterlogged-human meshes
-- (art/blender/scripts/real/soggy_body.py -> SoggyBody.fbx + SoggyBody.json; Config.MUTANTS.SoggyBody).
-- Keeps the Humanoid, the HumanoidRootPart, every part's name (so hit boxes, the head weak spot, the WeakSpot
-- attribute and the mutation parts welded to a part all still work) and rebuilds the joints from the new rig
-- attachments (the slumped pose). Shirt, pants, face decal and hair go: the mesh has its own soaked clothes and hair.
-- Does nothing until Config.MUTANTS.SoggyBody.Model has an uploaded id (pending.txt), or if the load fails.
--   SoggyBody.Apply(model): boolean  -- true when the swap happened

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local JointUtil = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JointUtil"))

local SoggyBody = {}

local S = (Config.MUTANTS :: any).SoggyBody
local template: Model? = nil
local tried = false

local function load(): Model?
	if tried then
		return template
	end
	tried = true
	if not S or not S.Enabled or typeof(S.Model) ~= "number" then
		return nil
	end
	local ok, m = pcall(function()
		return InsertService:LoadAsset(S.Model)
	end)
	if ok and m then
		template = m
	else
		warn("[SoggyBody] could not load the mesh model", m)
		LookRetry.Later("SoggyBody", function() -- let a later mutant try again (a new asset can still be processing)
			tried = false
		end)
	end
	return template
end

-- Attachment name per R15 part that the joint on it uses (parent side and child side share the name).
local JOINT_OF: { [string]: { string } } = {
	Head = { "NeckRigAttachment" },
	UpperTorso = { "NeckRigAttachment", "WaistRigAttachment", "LeftShoulderRigAttachment", "RightShoulderRigAttachment" },
	LowerTorso = { "WaistRigAttachment", "RootRigAttachment", "LeftHipRigAttachment", "RightHipRigAttachment" },
	LeftUpperArm = { "LeftShoulderRigAttachment", "LeftElbowRigAttachment" },
	LeftLowerArm = { "LeftElbowRigAttachment", "LeftWristRigAttachment" },
	LeftHand = { "LeftWristRigAttachment" },
	RightUpperArm = { "RightShoulderRigAttachment", "RightElbowRigAttachment" },
	RightLowerArm = { "RightElbowRigAttachment", "RightWristRigAttachment" },
	RightHand = { "RightWristRigAttachment" },
	LeftUpperLeg = { "LeftHipRigAttachment", "LeftKneeRigAttachment" },
	LeftLowerLeg = { "LeftKneeRigAttachment", "LeftAnkleRigAttachment" },
	LeftFoot = { "LeftAnkleRigAttachment" },
	RightUpperLeg = { "RightHipRigAttachment", "RightKneeRigAttachment" },
	RightLowerLeg = { "RightKneeRigAttachment", "RightAnkleRigAttachment" },
	RightFoot = { "RightAnkleRigAttachment" },
}

function SoggyBody.Apply(m: Model): boolean
	local t = load()
	local root = m:FindFirstChild("HumanoidRootPart")
	local hum = m:FindFirstChildOfClass("Humanoid")
	if not t or not root or not root:IsA("BasePart") or not hum then
		return false
	end
	-- the avatar's own height vs. the default R15 the manifest is measured on (a scaled Soggy stays scaled)
	local k = root.Size.Y / 2
	local rootCF = root.CFrame
	local joints: { [string]: Vector3 } = {}
	for name, v in S.Joints do
		joints[name .. "RigAttachment"] = rootCF:PointToWorldSpace(v * k)
	end
	for name, box in S.Parts do
		local old = m:FindFirstChild(name)
		local src = t:FindFirstChild(name, true)
		if old and old:IsA("BasePart") and src and src:IsA("MeshPart") then
			local new = src:Clone()
			new.Name = name
			new.Size = box.Size * k
			new.CFrame = rootCF * CFrame.new(box.Center * k)
			new.Anchored = old.Anchored
			new.CanCollide = old.CanCollide
			new.CanTouch = old.CanTouch
			new.CanQuery = old.CanQuery
			new.Massless = old.Massless
			new.CastShadow = true
			for key, value in old:GetAttributes() do
				new:SetAttribute(key, value)
			end
			-- move everything over (attachments keep their world place; rig attachments go to the new joints)
			for _, child in old:GetChildren() do
				if JointUtil.IsJoint(child) then -- old joints of either kind: rebuilt below
					child:Destroy()
				elseif child:IsA("Attachment") then
					local at = joints[child.Name]
					local world = if at then CFrame.new(at) * (child.WorldCFrame - child.WorldCFrame.Position) else child.WorldCFrame
					child.Parent = new
					child.WorldCFrame = world
				elseif not child:IsA("SpecialMesh") and not child:IsA("SurfaceAppearance") and not child:IsA("Decal") then
					child.Parent = new
				end
			end
			for _, a in JOINT_OF[name] or {} do
				if not new:FindFirstChild(a) and joints[a] then
					local att = Instance.new("Attachment")
					att.Name = a
					att.Parent = new
					att.WorldPosition = joints[a]
				end
			end
			-- welds from other parts (mutation crusts, coral, weapons) point at the new part
			for _, d in m:GetDescendants() do
				if (d:IsA("Weld") or d:IsA("WeldConstraint")) and d ~= new then
					if (d :: any).Part0 == old then
						(d :: any).Part0 = new
					end
					if (d :: any).Part1 == old then
						(d :: any).Part1 = new
					end
				end
			end
			new.Parent = m
			old:Destroy()
		end
	end
	-- root side of the Root joint
	local rootAtt = root:FindFirstChild("RootRigAttachment")
	if rootAtt and rootAtt:IsA("Attachment") and joints.RootRigAttachment then
		rootAtt.WorldPosition = joints.RootRigAttachment
	end
	for _, d in m:GetDescendants() do
		if JointUtil.IsJoint(d) then -- Motor6D or (upgraded avatar) AnimationConstraint
			d:Destroy()
		end
	end
	pcall(function()
		hum:BuildRigFromAttachments()
	end)
	for _, d in m:GetChildren() do
		if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or (d:IsA("Accessory") and d.AccessoryType == Enum.AccessoryType.Hair) then
			d:Destroy()
		end
	end
	local head = m:FindFirstChild("Head")
	local face = head and head:FindFirstChild("face")
	if face then
		face:Destroy()
	end
	-- the PBR look (Shared.Looks[S.Surface]) on every new piece
	local looks = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Looks")
	local look = looks and looks:FindFirstChild(S.Surface)
	if look then
		for name in S.Parts do
			local p = m:FindFirstChild(name)
			if p and p:IsA("MeshPart") and not p:FindFirstChildWhichIsA("SurfaceAppearance") then
				look:Clone().Parent = p
			end
		end
	end
	return true
end

return SoggyBody
