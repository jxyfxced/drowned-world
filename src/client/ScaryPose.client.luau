--!strict
-- Scary poses (boss 2026-12-14: "monsters usually have scaring pose like the trending games"). Looks only, on each
-- client; the server still moves the mutants and decides everything (Config.CREATURE_SCARY).
-- Person-shaped mutants (Soggies: a Humanoid in workspace.Mutants) get their joints bent on top of the server's
-- walk / idle / wind-up animation, by State:
--   * Idle: hunched, head hanging low, arms loose and a little out.
--   * spots you (Idle -> Chase): rears up, arms thrown wide, head snaps toward you, a growl (SpotSeconds).
--   * Chase: leans in, arms out and reaching, head up glaring at you.
--   * Crouch (the Dash warning) / Tell (the strike wind-up, half as deep): drops low, arms back, legs bent.
--   * Dash: lunges forward, arms reaching.
-- Crabs and raccoons (jointed rigs) get their crouch from CreatureLife / MutantRigs. Never player avatars.
-- Cheap: one PreSimulation loop for all, only mutants within Range (half with LiteMode), the list refreshed 3x a second.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local JointUtil = require(Shared:WaitForChild("JointUtil"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local S = Config.CREATURE_SCARY
local P = S.Poses
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local KEYS = { "Waist", "Neck", "Arm", "Out", "Elbow", "Hip", "Knee", "Drop" }
local JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftHip", "RightHip", "LeftKnee", "RightKnee" }

type Rec = {
	model: Model,
	root: BasePart,
	joints: { [string]: any },
	wrote: { [string]: CFrame },
	pose: { [string]: number },
	yaw: number,
	state: string,
	spotUntil: number,
}

local recs: { [Model]: Rec } = {}
local nextScan = 0
local nextGrowl = 0

local function newRec(model: Model, root: BasePart): Rec
	local joints = {}
	for _, name in JOINTS do
		joints[name] = JointUtil.Find(model, name, true)
	end
	local st = model:GetAttribute("State")
	local pose = {}
	for _, k in KEYS do
		pose[k] = 0
	end
	return {
		model = model,
		root = root,
		joints = joints,
		wrote = {},
		pose = pose,
		yaw = 0,
		state = if typeof(st) == "string" then st else "Idle",
		spotUntil = 0,
	}
end

local function scan()
	local folder = workspace:FindFirstChild("Mutants")
	local range = S.Range * (if workspace:GetAttribute("LiteMode") == true then S.LiteRange else 1)
	local camPos = camera.CFrame.Position
	local seen: { [Model]: boolean } = {}
	if folder then
		for _, m in folder:GetChildren() do
			if not m:IsA("Model") or not m:FindFirstChildOfClass("Humanoid") then
				continue
			end
			local root = m.PrimaryPart
			if root and (root.Position - camPos).Magnitude <= range then
				seen[m] = true
				if not recs[m] then
					recs[m] = newRec(m, root)
				end
			end
		end
	end
	for m in recs do
		if not seen[m] then
			recs[m] = nil
		end
	end
end

-- The pose this state wants (Tell: half way between Chase and Crouch).
local function want(rec: Rec, now: number): { [string]: number }?
	local st = rec.state
	if now < rec.spotUntil then
		return P.Spot
	elseif st == "Crouch" then
		return P.Crouch
	elseif st == "Dash" then
		return P.Dash
	elseif st == "Tell" then
		local mix = {}
		for _, k in KEYS do
			mix[k] = ((P.Chase[k] or 0) + (P.Crouch[k] or 0)) * 0.5
		end
		return mix
	elseif st == "Chase" or st == "Latch" then
		return P.Chase
	elseif st == "Idle" then
		return P.Calm
	end
	return nil -- Beaten / Evolve: let go
end

local function apply(rec: Rec, name: string, offset: CFrame)
	local j = rec.joints[name]
	if not j or not j.Parent then
		return
	end
	local now = j.Transform :: CFrame
	local from = if rec.wrote[name] == now then CFrame.identity else now -- the animation did not write it this frame
	local cf = from * offset
	j.Transform = cf
	rec.wrote[name] = cf
end

RunService.PreSimulation:Connect(function(dt: number)
	local now = os.clock()
	if now >= nextScan then
		nextScan = now + 0.33
		scan()
	end
	if next(recs) == nil then
		return
	end
	local myChar = player.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local k = 1 - math.exp(-S.Ease * dt)
	for m, rec in recs do
		if not m.Parent then
			recs[m] = nil
			continue
		end
		local stv = m:GetAttribute("State")
		local st = if typeof(stv) == "string" then stv else "Idle"
		if st ~= rec.state then
			if st == "Chase" and rec.state == "Idle" then
				rec.spotUntil = now + S.SpotSeconds -- it just spotted someone: rear up and growl
				if now >= nextGrowl then
					nextGrowl = now + S.GrowlGap
					Audio.Play("Growl", rec.root.Position, 0.85 + math.random() * 0.2)
				end
			end
			rec.state = st
		end
		local target = want(rec, now)
		local spotting = now < rec.spotUntil
		local kk = if spotting then math.min(1, k * 2.5) else k
		for _, key in KEYS do
			local goal = if target then target[key] or 0 else 0
			rec.pose[key] += (goal - rec.pose[key]) * kk
		end
		-- head turns toward you while it is after someone (snaps fast when it spots you)
		local wantYaw = 0
		if target and target ~= P.Calm and myRoot then
			local lp = rec.root.CFrame:PointToObjectSpace(myRoot.Position)
			wantYaw = math.clamp(math.atan2(-lp.X, -lp.Z), -math.rad(S.LookMax), math.rad(S.LookMax))
		end
		rec.yaw += (wantYaw - rec.yaw) * (if spotting then math.min(1, k * 4) else k)
		local p = rec.pose
		local r = math.rad
		apply(rec, "Root", CFrame.new(0, -p.Drop, 0))
		apply(rec, "Waist", CFrame.Angles(r(p.Waist), 0, 0))
		apply(rec, "Neck", CFrame.Angles(0, rec.yaw, 0) * CFrame.Angles(r(p.Neck), 0, 0))
		apply(rec, "LeftShoulder", CFrame.Angles(r(p.Arm), 0, -r(p.Out)))
		apply(rec, "RightShoulder", CFrame.Angles(r(p.Arm), 0, r(p.Out)))
		apply(rec, "LeftElbow", CFrame.Angles(r(p.Elbow), 0, 0))
		apply(rec, "RightElbow", CFrame.Angles(r(p.Elbow), 0, 0))
		apply(rec, "LeftHip", CFrame.Angles(r(p.Hip), 0, 0))
		apply(rec, "RightHip", CFrame.Angles(r(p.Hip), 0, 0))
		apply(rec, "LeftKnee", CFrame.Angles(r(p.Knee), 0, 0))
		apply(rec, "RightKnee", CFrame.Angles(r(p.Knee), 0, 0))
	end
end)
