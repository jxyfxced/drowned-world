--!strict
-- JointUtil: R15 player avatars now spawn with AnimationConstraint joints (Roblox "Avatar Joint Upgrade"); older
-- rigs and our saved NPC rigs still use Motor6D. Both have Transform (the Animator writes it each frame before
-- PreSimulation), but only a Motor6D lets you write C0 / C1 (on an AnimationConstraint they are read-only and a write
-- errors). Never assume Motor6D on a player: find joints with IsJoint / Find, and pose them through Transform in a
-- PreSimulation handler (or keep the old C0 path only when IsMotor says so).
local JointUtil = {}

function JointUtil.IsJoint(i: Instance): boolean
	return i:IsA("Motor6D") or i:IsA("AnimationConstraint")
end

function JointUtil.IsMotor(i: Instance): boolean
	return i:IsA("Motor6D")
end

-- A joint by name under parent (recursive when asked), of either kind.
function JointUtil.Find(parent: Instance, name: string, recursive: boolean?): any?
	local j = parent:FindFirstChild(name, recursive)
	return if j and JointUtil.IsJoint(j) then j else nil
end

-- A C0-side offset (old code wrote joint.C0 = offset * C0) turned into the matching Transform pre-multiply:
-- C0 * y * T == offset * C0 * T  =>  y = C0:Inverse() * offset * C0. (C0 is readable on both kinds.)
function JointUtil.C0OffsetToTransform(joint: any, offset: CFrame): CFrame
	local c0 = joint.C0 :: CFrame
	return c0:Inverse() * offset * c0
end

return JointUtil
