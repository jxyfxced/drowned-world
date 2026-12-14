--!strict
-- How you move (A-AI 2026-12-09; brother A: "change players run walks jumps, basically movement, to a bit more
-- realistic ragdoll, smoother animations, nothing janky or bland/robotic or slow/static"). Looks only, your own
-- character (the server still decides speed and everything else; Config.MOVE):
--   * Roblox's Rthro animation pack (natural walk/run/jump/fall/swim) in the Animate script, instead of the stiff
--     default. Animations you play replicate, so everyone sees your new moves.
--   * Lean: the body tips forward with speed and sideways into turns (Root joint), the head turns toward where the
--     camera looks (Neck), a dip on hard landings; all eased so nothing snaps.
--   * Tumble: falling hard makes you ragdoll for a moment (joints swap to ball sockets), then you get back up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims")) -- recoil lean (the net haul)
local JointUtil = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JointUtil"))

local M = Config.MOVE
local player = Players.LocalPlayer

-- Animate script values: folder name -> its Animation children in order.
local function setAnims(character: Model)
	local animate = character:WaitForChild("Animate", 10)
	if not animate then
		return
	end
	for folderName, ids in M.Anims :: { [string]: { string } } do
		local folder = animate:FindFirstChild(folderName)
		if folder then
			local i = 0
			for _, a in folder:GetChildren() do
				if a:IsA("Animation") then
					i += 1
					if i > #ids then
						-- An extra variant (the default idle's look-around, Animation2): the Animate script rolls a
						-- random variant at every loop end and restarts the track when it picks another one, so a
						-- standing player kept "doing an animation". One Animation = one steady loop.
						a:Destroy()
					else
						a.AnimationId = "rbxassetid://" .. ids[i]
					end
				end
			end
		end
	end
	-- Restart what is playing now so the new idle shows straight away.
	local hum = character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, t in animator:GetPlayingAnimationTracks() do
			t:Stop(0.2)
		end
	end
end

-- A Motor6D (older rigs) or an AnimationConstraint (upgraded player avatars): see JointUtil.
local function motor(character: Model, partName: string, jointName: string): any?
	local p = character:FindFirstChild(partName)
	return p and JointUtil.Find(p, jointName)
end

local tumbling = false

-- Ragdoll: every joint (Motor6D or AnimationConstraint) swaps to a ball socket on its rig attachments, then back.
local function tumble(character: Model, hum: Humanoid)
	if tumbling or hum.Health <= 0 then
		return
	end
	tumbling = true
	local made: { Instance } = {}
	local off: { any } = {}
	hum.RequiresNeck = false
	for _, m in character:GetDescendants() do
		local j = m :: any
		if JointUtil.IsJoint(m) and j.Part0 and j.Part1 and m.Name ~= "Root" then
			local name = m.Name .. "RigAttachment"
			local a0 = j.Part0:FindFirstChild(name)
			local a1 = j.Part1:FindFirstChild(name)
			if a0 and a1 and a0:IsA("Attachment") and a1:IsA("Attachment") then
				local s = Instance.new("BallSocketConstraint")
				s.Attachment0, s.Attachment1 = a0, a1
				s.LimitsEnabled = true
				s.UpperAngle = 60
				s.TwistLimitsEnabled = true
				s.TwistLowerAngle, s.TwistUpperAngle = -40, 40
				s.Parent = j.Part1
				table.insert(made, s)
				j.Enabled = false
				table.insert(off, j)
			end
		end
	end
	hum.PlatformStand = true
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	task.delay(M.TumbleSeconds, function()
		for _, m in off do
			if m.Parent then
				m.Enabled = true
			end
		end
		for _, s in made do
			s:Destroy()
		end
		if hum.Parent and hum.Health > 0 then
			hum.PlatformStand = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		hum.RequiresNeck = true
		tumbling = false
	end)
end

local function onCharacter(character: Model)
	task.spawn(setAnims, character)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not (hum and root) then
		return
	end
	local rootJoint = motor(character, "LowerTorso", "Root")
	local neck = motor(character, "Head", "Neck")
	local rootC0 = rootJoint and rootJoint.C0
	local neckC0 = neck and neck.C0
	-- Upgraded avatars (AnimationConstraint joints) can't have C0 written: the same lean / head turn goes on top of
	-- the animation through Transform in PreSimulation instead (after the Animator wrote it this frame).
	local rootT: CFrame? = if rootJoint and not JointUtil.IsMotor(rootJoint) then CFrame.identity else nil
	local neckT: CFrame? = if neck and not JointUtil.IsMotor(neck) then CFrame.identity else nil
	if rootT or neckT then
		local pre: RBXScriptConnection
		pre = RunService.PreSimulation:Connect(function()
			if not character.Parent then
				pre:Disconnect()
				return
			end
			if rootJoint and rootT and not tumbling then
				rootJoint.Transform = rootT * rootJoint.Transform
			end
			if neck and neckT then
				neck.Transform = neckT * neck.Transform
			end
		end)
	end
	local pitch, roll, yaw, look, dip = 0, 0, 0, 0, 0
	local lastYaw = select(2, root.CFrame:ToOrientation())
	local fallSpeed = 0

	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed then
			if fallSpeed >= M.TumbleFall and player:GetAttribute("InCutscene") ~= true then
				tumble(character, hum)
			elseif fallSpeed >= M.HardLand then
				dip = M.LandDip * math.clamp(fallSpeed / M.TumbleFall, 0.4, 1)
			end
			fallSpeed = 0
		end
	end)

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		if not character.Parent then
			conn:Disconnect()
			return
		end
		local k = math.min(1, dt * M.Smooth)
		local vel = root.AssemblyLinearVelocity
		if vel.Y < 0 then
			fallSpeed = math.max(fallSpeed, -vel.Y)
		end
		-- Lean forward with speed, sideways into turns.
		local rel = root.CFrame:VectorToObjectSpace(Vector3.new(vel.X, 0, vel.Z))
		local speed = math.max(hum.WalkSpeed, 1)
		local _, yawNow = root.CFrame:ToOrientation()
		local turn = (yawNow - lastYaw + math.pi) % (2 * math.pi) - math.pi
		lastYaw = yawNow
		local turnRate = turn / math.max(dt, 1 / 240)
		local moving = rel.Magnitude > 1 and not tumbling and hum.FloorMaterial ~= Enum.Material.Air
		local wantPitch = if moving then math.clamp(rel.Z / speed, -1, 1) * math.rad(M.LeanForward) else 0
		local wantRoll = if moving then math.clamp(turnRate / 8, -1, 1) * math.rad(M.LeanTurn) * math.clamp(rel.Magnitude / speed, 0, 1) else 0
		pitch += (wantPitch - pitch) * k
		roll += (wantRoll - roll) * k
		dip += (0 - dip) * math.min(1, dt * 6)
		if rootJoint and rootC0 and not tumbling then
			local rollPitch, rollDip = ActionAnims.RollPose() -- a dodge roll (CombatFeel.client)
			local hitPitch, hitYaw, hitDip = ActionAnims.StrikePose() -- a weapon combo move (Weapon.client)
			local offset = CFrame.new(0, -dip - rollDip - hitDip, 0) * CFrame.Angles(pitch + ActionAnims.Lean() + rollPitch + hitPitch, hitYaw, roll)
			if rootT then
				rootT = JointUtil.C0OffsetToTransform(rootJoint, offset)
			else
				rootJoint.C0 = offset * rootC0
			end
		end
		-- Head turns toward where the camera looks (not in first person, not in a cutscene).
		local cam = workspace.CurrentCamera
		if neck and neckC0 and cam then
			local wantYaw, wantLook = 0, 0
			local far = (cam.CFrame.Position - root.Position).Magnitude > 2
			if far and player:GetAttribute("InCutscene") ~= true then
				local dir = root.CFrame:VectorToObjectSpace(cam.CFrame.LookVector)
				wantYaw = math.clamp(math.atan2(-dir.X, -dir.Z), -math.rad(M.HeadYaw), math.rad(M.HeadYaw))
				wantLook = math.clamp(math.asin(math.clamp(dir.Y, -1, 1)), -math.rad(M.HeadPitch), math.rad(M.HeadPitch))
				if math.abs(math.atan2(-dir.X, -dir.Z)) > math.rad(120) then
					wantYaw = 0 -- looking at your own face: the head stays forward
				end
			end
			yaw += (wantYaw - yaw) * k
			look += (wantLook - look) * k
			if neckT then
				neckT = CFrame.Angles(look, yaw, 0)
			else
				neck.C0 = neckC0 * CFrame.Angles(look, yaw, 0)
			end
		end
	end)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end
