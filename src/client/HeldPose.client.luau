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
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local localPlayer = Players.LocalPlayer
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
local COMPACT_GUNS: { [string]: boolean } = {
	Pistol = true,
	FlareGun = true,
	NailGun = true,
}

type State = {
	char: Model,
	shoulder: any?,
	elbow: any?,
	leftShoulder: any?,
	leftElbow: any?,
	waist: any?,
	w: number, -- 0 = plain animation, 1 = melee/tool held pose
	gunW: number, -- 0 = plain animation, 1 = braced gun stance
	recoil: number,
	lastShot: number,
	lastBlasterShot: number,
	grip: { [string]: any }?,
	gunName: string?,
	busy: boolean, -- an Action animation is playing
	nextCheck: number,
	wrote: { [string]: CFrame },
}
local states: { [Player]: State } = {}

local function heldWeaponOrTool(char: Model): (string?, string?)
	local weapon = char:FindFirstChild("HeldWeapon")
	if weapon then
		return weapon:GetAttribute("Weapon") :: string?, nil
	end
	local tool = char:FindFirstChild("HeldTool")
	if tool then
		local tAttr = tool:GetAttribute("Tool")
		local gAttr = tool:GetAttribute("Gun")
		if tAttr == "Gun" or typeof(gAttr) == "string" then
			return nil, (if typeof(gAttr) == "string" then gAttr else "Gun")
		end
		return tAttr :: string?, nil
	end
	return nil, nil
end

local function isInWaterOrBlocked(plr: Player, hum: Humanoid?): boolean
	if not hum or hum.Health <= 0 or OFF_STATES[hum:GetState()] then
		return true
	end
	if plr:GetAttribute("Underwater") == true or plr:GetAttribute("Downed") ~= nil or plr:GetAttribute("InCutscene") ~= nil then
		return true
	end
	if plr == localPlayer then
		if HudBus.GetState("Swimming") == true or HudBus.GetState("SwimDeep") == true
			or HudBus.GetState("SwimKick") == true or HudBus.GetState("ClimbOut") == true then
			return true
		end
	end
	return false
end

local function checkActionTracks(s: State, hum: Humanoid, now: number)
	s.nextCheck = now + 0.08
	s.busy = false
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

local JOINT_CLAMPS: { [string]: { minP: number, maxP: number, minY: number, maxY: number, minR: number, maxR: number } } = {
	RightShoulder = { minP = -135, maxP = 115, minY = -95, maxY = 95, minR = -90, maxR = 90 },
	LeftShoulder = { minP = -135, maxP = 115, minY = -95, maxY = 95, minR = -90, maxR = 90 },
	RightElbow = { minP = -135, maxP = 10, minY = -30, maxY = 30, minR = -30, maxR = 30 },
	LeftElbow = { minP = -135, maxP = 10, minY = -30, maxY = 30, minR = -30, maxR = 30 },
	Waist = { minP = -45, maxP = 45, minY = -55, maxY = 55, minR = -35, maxR = 35 },
}

local function clampJointCF(key: string, cf: CFrame): CFrame
	local lim = JOINT_CLAMPS[key]
	if not lim then
		return cf
	end
	local rx, ry, rz = cf:ToEulerAnglesXYZ()
	local cx = math.clamp(rx, math.rad(lim.minP), math.rad(lim.maxP))
	local cy = math.clamp(ry, math.rad(lim.minY), math.rad(lim.maxY))
	local cz = math.clamp(rz, math.rad(lim.minR), math.rad(lim.maxR))
	return CFrame.new(cf.Position) * CFrame.fromEulerAnglesXYZ(cx, cy, cz)
end

local function apply(s: State, joint: any, key: string, pose: CFrame, additive: boolean, w: number)
	if not joint or not joint.Parent then
		return
	end
	local now = joint.Transform :: CFrame
	local from = if s.wrote[key] == now then CFrame.identity else now -- the animation did not write it this frame
	local cf = clampJointCF(key, if additive then from:Lerp(from * pose, w) else from:Lerp(pose, w))
	joint.Transform = cf
	s.wrote[key] = cf
end

local function resetJoint(s: State, joint: any, key: string)
	if s.wrote[key] ~= nil then
		if joint and joint.Parent and joint.Transform == s.wrote[key] then
			joint.Transform = CFrame.identity
		end
		s.wrote[key] = nil
	end
end

local function resetGunJoints(s: State)
	s.gunW = 0
	s.recoil = 0
	resetJoint(s, s.shoulder, "GS")
	resetJoint(s, s.elbow, "GE")
	resetJoint(s, s.leftShoulder, "GLS")
	resetJoint(s, s.leftElbow, "GLE")
	resetJoint(s, s.waist, "GW")
end

local function resetHeldJoints(s: State)
	s.w = 0
	resetJoint(s, s.shoulder, "S")
	resetJoint(s, s.elbow, "E")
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
				leftShoulder = JointUtil.Find(char, "LeftShoulder", true),
				leftElbow = JointUtil.Find(char, "LeftElbow", true),
				waist = JointUtil.Find(char, "Waist", true),
				w = 0,
				gunW = 0,
				recoil = 0,
				lastShot = 0,
				lastBlasterShot = 0,
				grip = nil,
				gunName = nil,
				busy = false,
				nextCheck = 0,
				wrote = {},
			}
			states[plr] = s
		end
		local st = s :: State
		local hum = char:FindFirstChildOfClass("Humanoid")
		local blocked = isInWaterOrBlocked(plr, hum)
		local itemName, gunName = heldWeaponOrTool(char)

		-- Exact-frame clean reset the moment the player switches away from a gun, unequips, or enters water/boost/seat
		if blocked or not gunName then
			if st.gunW > 0 or st.wrote.GS or st.wrote.GE or st.wrote.GLS or st.wrote.GLE or st.wrote.GW then
				resetGunJoints(st)
			end
			st.gunName = nil
		end

		if blocked then
			if st.w > 0 or st.wrote.S or st.wrote.E then
				resetHeldJoints(st)
			end
			st.grip = nil
			continue
		end

		if hum and now >= st.nextCheck then
			checkActionTracks(st, hum, now)
		end

		-- Braced bent-elbow 3rd-person gun stance (replaces Roblox's stiff straight-out tool-hold track)
		if gunName then
			if st.w > 0 or st.wrote.S or st.wrote.E then
				resetHeldJoints(st)
			end
			st.grip = nil
			st.gunName = gunName

			-- Detect shot recoil for crisp kick & recovery
			local shotAt = if plr == localPlayer then plr:GetAttribute("LastShot") else nil
			if typeof(shotAt) == "number" and shotAt ~= st.lastShot then
				st.lastShot = shotAt
				st.recoil = 1
			end
			local bShot = plr:GetAttribute("BlasterShotAt")
			if typeof(bShot) == "number" and bShot ~= st.lastBlasterShot then
				st.lastBlasterShot = bShot
				st.recoil = 1
			end
			st.recoil = math.max(0, st.recoil - dt * 6.5)

			local target = if not st.busy then 1 else 0
			local step = dt / 0.14
			st.gunW = if target > st.gunW then math.min(1, st.gunW + step) else math.max(0, st.gunW - step)
			if st.gunW <= 0.001 then
				resetGunJoints(st)
				continue
			end

			local w = st.gunW * st.gunW * (3 - 2 * st.gunW)
			local breath = math.sin(now * 2.1 + plr.UserId * 0.7)
			local kick = st.recoil * st.recoil
			local compact = COMPACT_GUNS[gunName] == true

			-- Slight braced torso lean + gentle recoil lean-back
			local waistPitch = math.rad((if compact then -4 else -6) + kick * 3.5 + breath * 0.5)
			local waistYaw = math.rad(if compact then 10 else 14)
			apply(st, st.waist, "GW", CFrame.Angles(waistPitch, waistYaw, 0), true, w)

			-- Trigger arm: natural raised shoulder + clearly bent elbow (never stiffly straight out)
			local rShPitch = math.rad((if compact then 56 else 46) + kick * 12 + breath * 1.2)
			local rShYaw = math.rad(if compact then -10 else -12)
			local rShRoll = math.rad(if compact then -12 else -16)
			local rElPitch = math.rad((if compact then 36 else 48) + kick * 6 + breath * 0.8)
			apply(st, st.shoulder, "GS", CFrame.Angles(rShPitch, rShYaw, rShRoll), false, w)
			apply(st, st.elbow, "GE", CFrame.Angles(rElPitch, 0, 0), false, w)

			-- Support arm: let OffHandIK pull the left hand onto the gun's OffHandGrip when present; otherwise tuck inward
			local hasIK = hum ~= nil and hum:FindFirstChild("OffHandIK") ~= nil
			if hasIK then
				resetJoint(st, st.leftShoulder, "GLS")
				resetJoint(st, st.leftElbow, "GLE")
			else
				local lShPitch = math.rad((if compact then 52 else 54) + kick * 9 + breath * 1.0)
				local lShYaw = math.rad(if compact then -18 else 12)
				local lShRoll = math.rad(if compact then 16 else 28)
				local lElPitch = math.rad((if compact then 64 else 62) + kick * 5)
				apply(st, st.leftShoulder, "GLS", CFrame.Angles(lShPitch, lShYaw, lShRoll), false, w)
				apply(st, st.leftElbow, "GLE", CFrame.Angles(lElPitch, 0, 0), false, w)
			end
			continue
		end

		-- Non-gun melee / tool idle bend (spear, axe, wrench, etc.)
		if itemName then
			local g = HeldItem.Grip(itemName)
			st.grip = if g.Elbow or g.Shoulder then g else nil
		end
		local target = if itemName and st.grip and not st.busy then 1 else 0
		if st.w == 0 and target == 0 then
			if st.wrote.S or st.wrote.E then
				resetHeldJoints(st)
			end
			continue
		end
		local step = dt / H.PoseSeconds
		st.w = if target > st.w then math.min(1, st.w + step) else math.max(0, st.w - step)
		local g = st.grip
		if not g or st.w <= 0.001 then
			resetHeldJoints(st)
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
