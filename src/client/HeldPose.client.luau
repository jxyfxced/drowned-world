--!strict
-- HeldPose: the arm holding something bends to hold it like a person would (brother A 2026-12-14: "If it's a spear
-- and the hand is down, the spear is going to be tilted. It cannot just be default stance through the hand").
-- Third person, every player you can see: while a HeldWeapon / HeldTool is in the right hand (Shared.HeldItem welds it
-- to the hand), the right elbow and shoulder ease into that item's idle bend (Config.HELD_ITEMS: a spear leans
-- tip-forward from a low hand, an axe or Sal's wrench rests on the shoulder). Blended over the walk / idle animation
-- in PreSimulation (works on Motor6D and AnimationConstraint joints, like Binoculars.client); it fades out while an
-- Action animation plays (swings, throws, the gun's own hold), when seated, swimming or climbing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local JointUtil = require(Shared:WaitForChild("JointUtil"))
local HeldItem = require(Shared:WaitForChild("HeldItem"))

local H = Config.HELD_ITEMS
local ACTION: { [Enum.AnimationPriority]: boolean } = {
	[Enum.AnimationPriority.Action] = true,
	[Enum.AnimationPriority.Action2] = true,
	[Enum.AnimationPriority.Action3] = true,
	[Enum.AnimationPriority.Action4] = true,
}
local OFF_STATES: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Seated] = true,
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Dead] = true,
	[Enum.HumanoidStateType.Physics] = true,
}

type State = {
	char: Model,
	shoulder: any?,
	elbow: any?,
	w: number, -- 0 = plain animation, 1 = the held pose
	grip: { [string]: any }?,
	busy: boolean, -- an Action animation is playing
	nextCheck: number,
	wrote: { [string]: CFrame },
}
local states: { [Player]: State } = {}

local function heldName(char: Model): string?
	local weapon = char:FindFirstChild("HeldWeapon")
	if weapon then
		return weapon:GetAttribute("Weapon") :: string?
	end
	local tool = char:FindFirstChild("HeldTool")
	if tool and tool:GetAttribute("Tool") ~= "Gun" then
		return tool:GetAttribute("Tool") :: string?
	end
	return nil
end

local function check(s: State, now: number)
	s.nextCheck = now + 0.1
	local name = heldName(s.char)
	if name then
		local g = HeldItem.Grip(name)
		s.grip = if g.Elbow or g.Shoulder then g else nil
	end -- put away: keep the last numbers while it eases out (busy below)
	s.busy = false
	local hum = s.char:FindFirstChildOfClass("Humanoid")
	if not name or not hum or OFF_STATES[hum:GetState()] then
		s.busy = true
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, t in animator:GetPlayingAnimationTracks() do
			if ACTION[t.Priority] and t.WeightCurrent > 0.1 then
				s.busy = true
				return
			end
		end
	end
end

local function apply(s: State, joint: any, key: string, pose: CFrame, additive: boolean, w: number)
	local now = joint.Transform :: CFrame
	local from = if s.wrote[key] == now then CFrame.identity else now -- the animation did not write it this frame
	local cf = if additive then from:Lerp(from * pose, w) else from:Lerp(pose, w)
	joint.Transform = cf
	s.wrote[key] = cf
end

RunService.PreSimulation:Connect(function(dt: number)
	local now = os.clock()
	for _, plr in Players:GetPlayers() do
		local char = plr.Character
		local s = states[plr]
		if not char then
			states[plr] = nil
			continue
		end
		if not s or s.char ~= char then
			s = {
				char = char,
				shoulder = JointUtil.Find(char, "RightShoulder", true),
				elbow = JointUtil.Find(char, "RightElbow", true),
				w = 0,
				grip = nil,
				busy = true,
				nextCheck = 0,
				wrote = {},
			}
			states[plr] = s
		end
		local st = s :: State
		if now >= st.nextCheck then
			check(st, now)
		end
		local target = if st.grip and not st.busy then 1 else 0
		if st.w == 0 and target == 0 then
			continue
		end
		local step = dt / H.PoseSeconds
		st.w = if target > st.w then math.min(1, st.w + step) else math.max(0, st.w - step)
		local g = st.grip
		if not g then
			st.w = 0
			continue
		end
		local w = st.w * st.w * (3 - 2 * st.w)
		if st.elbow and g.Elbow then
			apply(st, st.elbow, "E", CFrame.Angles(math.rad(g.Elbow), 0, 0), false, w)
		end
		if st.shoulder and g.Shoulder then
			apply(st, st.shoulder, "S", CFrame.Angles(math.rad(g.Shoulder), 0, 0), true, w) -- keeps the walk's arm swing
		end
	end
end)

Players.PlayerRemoving:Connect(function(plr)
	states[plr] = nil
end)
