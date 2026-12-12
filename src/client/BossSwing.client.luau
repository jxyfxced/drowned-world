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

-- One record per boss body. Every frame (one Heartbeat loop) its pose = the attack keys (if one is playing) + slow
-- breathing + a flinch when the landmark's Health drops (creature life pass 2026-12-11: never frozen, reacts to hits).
type Boss = {
	landmark: Model,
	body: Model,
	last: CFrame, -- the offset applied last frame (undone before the next one, so server moves are kept)
	baseLocal: Vector3, -- bottom middle of the body, in its resting pivot's space
	keys: { Key }?,
	started: number,
	hurtAt: number,
	lastHp: number?,
	phase: number,
}
local bosses: { [Model]: Boss } = {}

local function bossOf(landmark: Model): Boss?
	local b = bosses[landmark]
	if b and b.body.Parent then
		return b
	end
	local body = landmark:FindFirstChild(C.Body, true)
	if not body or not body:IsA("Model") then
		return nil
	end
	local cf, size = body:GetBoundingBox()
	local bottom = cf.Position - Vector3.new(0, size.Y / 2, 0)
	local hp = landmark:GetAttribute("Health")
	local made: Boss = {
		landmark = landmark,
		body = body,
		last = CFrame.identity,
		baseLocal = body:GetPivot():PointToObjectSpace(bottom),
		started = 0,
		hurtAt = -100,
		lastHp = if typeof(hp) == "number" then hp else nil,
		phase = math.random() * 6,
	}
	bosses[landmark] = made
	return made
end

local function play(landmark: Model)
	local kind = landmark:GetAttribute("Attack")
	local keys = (typeof(kind) == "string" and C.Keys[kind]) :: { Key }?
	local b = bossOf(landmark)
	if not keys or #keys < 2 or not b then
		return
	end
	b.keys = keys -- a newer attack takes over from the current pose
	b.started = os.clock()
end

RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	local camPos = camera.CFrame.Position
	local lite = workspace:GetAttribute("LiteMode") == true
	for landmark, b in bosses do
		local body = b.body
		if not body.Parent or not landmark.Parent then
			bosses[landmark] = nil
			continue
		end
		local hp = landmark:GetAttribute("Health")
		if typeof(hp) == "number" then
			local was = b.lastHp
			if was and hp < was then
				b.hurtAt = now
			end
			b.lastHp = hp
		end
		local rest = b.last:Inverse() * body:GetPivot()
		local base = rest * b.baseLocal
		local d = (camPos - base).Magnitude
		local swinging = b.keys ~= nil
		-- far away: only the attack plays (big moves seen from afar); breathing and flinches need you nearer
		if d > C.Range or (not swinging and d > C.Range * (if lite then 0.15 else 0.35)) then
			if b.last ~= CFrame.identity then
				body:PivotTo(rest)
				b.last = CFrame.identity
			end
			continue
		end
		local up, pitch, forward = 0, 0, 0
		local keys = b.keys
		if keys then
			local t = now - b.started
			if t >= keys[#keys].t then
				b.keys = nil
			else
				up, pitch, forward = pose(keys, t)
			end
		end
		local B = C.Breathe
		local breath = math.sin((now / B.Seconds) * math.pi * 2 + b.phase)
		up += breath * B.Up
		pitch += breath * B.Pitch
		local R = C.Recoil
		local h = (now - b.hurtAt) / R.Seconds
		if h >= 0 and h < 1 then
			local k = math.sin((if h < 0.25 then h / 0.25 else 1 - (h - 0.25) / 0.75) * math.pi / 2)
			up += R.Up * k
			pitch += R.Pitch * k
			forward += R.Forward * k
		end
		local fwd = forwardOf(landmark, base)
		local right = fwd:Cross(Vector3.yAxis)
		local offset = CFrame.new(base + Vector3.yAxis * up + fwd * forward)
			* CFrame.fromAxisAngle(right, math.rad(pitch))
			* CFrame.new(-base)
		body:PivotTo(offset * rest)
		b.last = offset
	end
end)

local function watch(landmark: Instance)
	if not landmark:IsA("Model") then
		return
	end
	local lm = landmark :: Model
	lm:GetAttributeChangedSignal("AttackAt"):Connect(function()
		play(lm)
	end)
	task.spawn(function() -- breathe from the start (the body may be built a moment later)
		for _ = 1, 20 do
			if bossOf(lm) or not lm.Parent then
				return
			end
			task.wait(1)
		end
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
