--!strict
-- Boss attack swings (row 14 "characters move": attack). Looks only, on each client: BossService stamps a landmark's
-- "Attack" + "AttackAt" attributes when an attack starts; the boss body (Config.BOSS_SWING.Body, a look-only Model in
-- the landmark) then rears back during the red warning, lunges at the raft and settles, following Config keys.
-- Moves are applied as a delta on top of wherever the server has the body, so a server move is never undone.
-- The server still decides every hit; the arms (and the claw slam) are never touched here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.BOSS_SWING
type Key = { t: number, Up: number, Pitch: number, Forward: number }
type Swing = { last: CFrame, gen: number }

local swings: { [Model]: Swing } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Pose at time t (seconds since start) between the keys, eased.
local function pose(keys: { Key }, t: number): (number, number, number)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b.t then
			local span = math.max(b.t - a.t, 1e-3)
			local x = TweenService:GetValue(math.clamp((t - a.t) / span, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			return a.Up + (b.Up - a.Up) * x, a.Pitch + (b.Pitch - a.Pitch) * x, a.Forward + (b.Forward - a.Forward) * x
		end
	end
	local z = keys[#keys]
	return z.Up, z.Pitch, z.Forward
end

-- Which way is "at the raft": toward my character, else the landmark's front (−Z, the way the arms reach).
local function forwardOf(landmark: Model, from: Vector3): Vector3
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local d = flat(root.Position - from)
		if d.Magnitude > 1 then
			return d.Unit
		end
	end
	local look = flat(landmark:GetPivot().LookVector)
	return if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
end

local function play(landmark: Model)
	local kind = landmark:GetAttribute("Attack")
	local keys = (typeof(kind) == "string" and C.Keys[kind]) :: { Key }?
	local body = landmark:FindFirstChild(C.Body, true)
	if not keys or #keys < 2 or not body or not body:IsA("Model") then
		return
	end
	local camera = workspace.CurrentCamera
	local bodyCf, size = body:GetBoundingBox()
	if camera and (camera.CFrame.Position - bodyCf.Position).Magnitude > C.Range then
		return
	end
	local swing = swings[body]
	if not swing then
		swing = { last = CFrame.identity, gen = 0 }
		swings[body] = swing
	end
	swing.gen += 1
	local gen = swing.gen
	-- Pivot at the bottom middle of the body; forward is flat toward the raft.
	local base = bodyCf.Position - Vector3.new(0, size.Y / 2, 0)
	local fwd = forwardOf(landmark, base)
	local right = fwd:Cross(Vector3.yAxis)
	local function apply(up: number, pitch: number, forward: number)
		local offset = CFrame.new(base + Vector3.yAxis * up + fwd * forward)
			* CFrame.fromAxisAngle(right, math.rad(pitch))
			* CFrame.new(-base)
		if body.Parent then
			body:PivotTo(offset * swing.last:Inverse() * body:GetPivot())
		end
		swing.last = offset
	end
	local started = os.clock()
	local finish = keys[#keys].t
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if swing.gen ~= gen then
			conn:Disconnect() -- a newer attack took over from our current pose
			return
		end
		if not body.Parent then
			conn:Disconnect()
			swings[body] = nil
			return
		end
		local t = os.clock() - started
		if t >= finish then
			conn:Disconnect()
			apply(0, 0, 0)
			return
		end
		apply(pose(keys, t))
	end)
end

local function watch(landmark: Instance)
	if not landmark:IsA("Model") then
		return
	end
	landmark:GetAttributeChangedSignal("AttackAt"):Connect(function()
		play(landmark)
	end)
end

task.spawn(function()
	local setPieces = workspace:WaitForChild("SetPieces", math.huge)
	if not setPieces then
		return
	end
	for _, c in setPieces:GetChildren() do
		watch(c)
	end
	setPieces.ChildAdded:Connect(watch)
end)
