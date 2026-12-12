--!strict
-- ClassPose: the class hero's signature move in the Classes panel (Config.CLASS_HEROES Pose), on the anchored class
-- avatar (JobLook.Build: R15 mesh parts, no joints). Each frame the arms are turned round the shoulder and elbow
-- points and the whole figure turned by `turn`. Parts with attribute Held (the class tool) move with the right hand;
-- pieces in "JobOutfit" move with the head or torso they sit on (they stay where they are: the torso and head don't move).
-- Looks only.

export type State = { model: Model, base: { [BasePart]: CFrame }, pose: string }

local ClassPose = {}

local ARM = { "UpperArm", "LowerArm", "Hand" }

function ClassPose.Start(model: Model, pose: string): State
	local base: { [BasePart]: CFrame } = {}
	local pivot = model:GetPivot()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			base[d] = pivot:ToObjectSpace(d.CFrame)
		end
	end
	return { model = model, base = base, pose = pose }
end

-- Arm angles (degrees) for a pose at time t: fx = raise forward, sz = raise out to the side (+ = away from the body),
-- ex = bend the elbow forward/up, ez = bend the elbow sideways (+ = up when the arm is out).
type Arm = { fx: number, sz: number, ex: number, ez: number }
local function arms(pose: string, t: number): (Arm, Arm, number, number)
	local s = math.sin
	local R: Arm = { fx = 0, sz = 6, ex = 8, ez = 0 }
	local L: Arm = { fx = 0, sz = 6, ex = 8, ez = 0 }
	local spin, hop = 0, 0
	if pose == "Wave" then
		R = { fx = 10, sz = 150 + 14 * s(t * 9), ex = 0, ez = 0 }
	elseif pose == "Flex" then
		local p = 6 * s(t * 4)
		R = { fx = 0, sz = 90, ex = 0, ez = 85 + p }
		L = { fx = 0, sz = 90, ex = 0, ez = 85 + p }
	elseif pose == "Heart" then
		R = { fx = 30, sz = -40, ex = 40, ez = -60 }
		L = { fx = 30, sz = -40, ex = 40, ez = -60 }
		hop = math.max(0, s(t * 5)) * 0.25
	elseif pose == "Point" then
		R = { fx = 88 + 4 * s(t * 3), sz = 4, ex = 0, ez = 0 }
	elseif pose == "Salute" then
		R = { fx = 90, sz = -50, ex = 60, ez = -40 + 6 * s(t * 3) }
	elseif pose == "Chill" then -- arms crossed, a slow nod
		R = { fx = 40, sz = -60, ex = 10, ez = -40 }
		L = { fx = 32, sz = -60, ex = 16, ez = -40 }
		spin = 6 * s(t * 1.5)
	elseif pose == "Thumbs" then
		R = { fx = 70, sz = 0, ex = 10 + 8 * s(t * 5), ez = -40 }
	elseif pose == "Lantern" then
		R = { fx = 20, sz = 160 + 5 * s(t * 2), ex = 0, ez = 0 }
	elseif pose == "Sword" then
		R = { fx = 30, sz = 165, ex = 0, ez = 0 }
		L = { fx = 0, sz = 40, ex = 0, ez = 70 } -- hand on hip
		hop = math.max(0, s(t * 4)) * 0.2
	elseif pose == "Ninja" then
		R = { fx = 90, sz = -60, ex = 0, ez = -20 }
		L = { fx = 84, sz = -60, ex = 0, ez = -20 }
		hop = math.abs(s(t * 2.5)) * 0.15
	elseif pose == "Cape" then -- the vampire's cape swish: an arm across the face
		L = { fx = 120, sz = -60, ex = 0, ez = -40 }
		R = { fx = 0, sz = 30 + 10 * s(t * 3), ex = 0, ez = 0 }
	elseif pose == "Coin" then
		R = { fx = 70, sz = 0, ex = 10 + 30 * math.max(0, s(t * 6)), ez = -40 }
	elseif pose == "Robot" then
		local a = if s(t * 3) > 0 then 1 else -1
		R = { fx = 45 + 35 * a, sz = 4, ex = 90, ez = 0 }
		L = { fx = 45 - 35 * a, sz = 4, ex = 90, ez = 0 }
	elseif pose == "Spin" then
		spin = (t * 140) % 360
		R = { fx = 0, sz = 80, ex = 0, ez = 0 }
		L = { fx = 0, sz = 80, ex = 0, ez = 0 }
	end
	return R, L, spin, hop
end

local function rotAbout(p: Vector3, r: CFrame): CFrame
	return CFrame.new(p) * r * CFrame.new(-p)
end

-- Put the model in its pose at time t, turned by `turn` (a CFrame for the whole figure, e.g. the panel's slow sway).
function ClassPose.Apply(state: State, turn: CFrame, t: number)
	local R, L, spin, hop = arms(state.pose, t)
	local posed: { [BasePart]: CFrame } = {}
	local function find(name: string): BasePart?
		local p = state.model:FindFirstChild(name)
		return if p and p:IsA("BasePart") and state.base[p] then p else nil
	end
	for _, side in { "Right", "Left" } do
		local a = if side == "Right" then R else L
		local sign = if side == "Right" then 1 else -1
		local upper, lower = find(side .. "UpperArm"), find(side .. "LowerArm")
		if not (upper and lower) then
			continue
		end
		local ub = state.base[upper]
		local lb = state.base[lower]
		local shoulder = (ub * CFrame.new(0, upper.Size.Y / 2 - 0.15, 0)).Position
		local r1 = rotAbout(shoulder, CFrame.Angles(math.rad(a.fx), 0, math.rad(a.sz * sign)))
		local elbow = (r1 * lb * CFrame.new(0, lower.Size.Y / 2, 0)).Position
		-- the elbow bends in the arm's own frame
		local armRot = (r1 * ub).Rotation
		local r2 = rotAbout(elbow, armRot * CFrame.Angles(math.rad(a.ex), 0, math.rad(a.ez * sign)) * armRot:Inverse())
		for _, n in ARM do
			local p = find(side .. n)
			if p then
				posed[p] = if n == "UpperArm" then r1 * state.base[p] else r2 * r1 * state.base[p]
			end
		end
		if side == "Right" then
			for p, b in state.base do
				if p:GetAttribute("Held") then
					posed[p] = r2 * r1 * b
				end
			end
		end
	end
	local whole = turn * CFrame.new(0, hop, 0) * CFrame.Angles(0, math.rad(spin), 0) -- the figure's pivot (feet) at `turn`
	for p, b in state.base do
		if p.Parent then
			p.CFrame = whole * (posed[p] or b)
		end
	end
end

return ClassPose
