--!strict
-- Ledge hop (A-AI, 2026-12-09). Walk or run at a low wall, railing or crate and jump (W + Space, or the jump
-- button while you push the stick): you put a hand down and swing
-- over it; at a low ledge that's too deep to hop (a roof edge, a dock) you climb up onto it. Not every ledge works:
-- only ones between VAULT.MinHeight and MaxHeight over your feet, with room above and a safe landing.
-- Your own character is yours to move (Roblox gives each player their own body), so this runs on the client like
-- any jump; it never changes anything else. A hint shows while a ledge is in reach.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))
local V = Config.VAULT
if not V or not V.Enabled then
	return
end

local player = Players.LocalPlayer

type Plan = { kind: string, path: { Vector3 }, dir: Vector3 }

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = false

local function refreshFilter(char: Model)
	local list: { Instance } = { char }
	for _, p in Players:GetPlayers() do
		if p ~= player and p.Character then
			table.insert(list, p.Character)
		end
	end
	params.FilterDescendantsInstances = list
end

local function noVault(inst: Instance?): boolean
	return inst ~= nil and inst:GetAttribute("NoVault") == true
end

-- What a jump right now would do: nil (a normal jump) or a plan to hop over / climb onto the ledge in front.
local function scan(char: Model, airborne: boolean?): Plan?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or hum.Health <= 0 or hum.Sit or root.Anchored then
		return nil
	end
	local state = hum:GetState()
	local grounded = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.RunningNoPhysics
		or state == Enum.HumanoidStateType.Landed or state == Enum.HumanoidStateType.Swimming
	local inAir = state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
	if not grounded and not (airborne and inAir) then
		return nil
	end
	-- Only while walking into it: you have to be moving forward, not just standing next to a wall.
	local dir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
	if dir.Magnitude < 0.3 then
		return nil
	end
	dir = dir.Unit
	local lift = root.Size.Y / 2 + hum.HipHeight -- root centre above the feet
	local feetY = root.Position.Y - lift
	local flat = Vector3.new(root.Position.X, 0, root.Position.Z)

	-- 1. A wall in front at knee height, facing us.
	local knee = Vector3.new(flat.X, feetY + math.min(1.2, V.MinHeight - 0.2), flat.Z)
	local wall = workspace:Raycast(knee, dir * (V.Reach + root.Size.Z / 2), params)
	if not wall or math.abs(wall.Normal.Y) > 0.35 or wall.Material == Enum.Material.Water or noVault(wall.Instance) then
		return nil
	end
	-- 2. Its top: low enough to get over, high enough to be worth it.
	local face = Vector3.new(wall.Position.X, 0, wall.Position.Z)
	local probe = face + dir * 0.4
	local downFrom = feetY + V.MaxHeight + 0.5
	local top = workspace:Raycast(Vector3.new(probe.X, downFrom, probe.Z), Vector3.new(0, -(V.MaxHeight + 0.5 - V.MinHeight + 0.6), 0), params)
	if not top or top.Normal.Y < 0.6 or noVault(top.Instance) then
		return nil
	end
	local topY = top.Position.Y
	local h = topY - feetY
	if h < V.MinHeight or h > V.MaxHeight then
		return nil
	end
	-- 3. Room above the wall for a body (nothing hanging over it, between us and it).
	local over = Vector3.new(flat.X, topY + 1.6, flat.Z)
	if workspace:Raycast(over, dir * ((face - flat).Magnitude + 1.5), params) then
		return nil
	end
	if workspace:Raycast(Vector3.new(probe.X, topY + 0.3, probe.Z), Vector3.new(0, 4.5, 0), params) then
		return nil
	end
	-- 4. How deep is the top? Thin = hop over; deep = climb onto.
	local thick: number? = nil
	local d = 0.8
	while d <= V.MaxThick + 0.01 do
		local at = face + dir * d
		local hit = workspace:Raycast(Vector3.new(at.X, topY + 0.4, at.Z), Vector3.new(0, -0.9, 0), params)
		if not hit then
			thick = d
			break
		end
		d += 0.4
	end
	local start = root.Position
	local apex = Vector3.new(probe.X, topY + lift + 1.1, probe.Z)
	if thick then
		local land = face + dir * (thick + 2.2)
		local downStart = Vector3.new(land.X, topY + 0.5, land.Z)
		local ground = workspace:Raycast(downStart, Vector3.new(0, -(h + V.MaxDrop), 0), params)
		if not ground or topY - ground.Position.Y > V.MaxDrop or noVault(ground.Instance) then
			return nil
		end
		-- Landing area has room to stand.
		if workspace:Raycast(ground.Position + Vector3.new(0, 0.2, 0), Vector3.new(0, 4.5, 0), params) then
			return nil
		end
		local mid = face + dir * (thick / 2)
		local landY = ground.Position.Y + lift
		if ground.Material == Enum.Material.Water then
			landY = ground.Position.Y + 0.5
		end
		return {
			kind = "over",
			dir = dir,
			path = { start, Vector3.new(mid.X, apex.Y, mid.Z), Vector3.new(land.X, landY, land.Z) },
		}
	end
	-- Deep top: climb up and stand on it.
	local onto = face + dir * 1.6
	if workspace:Raycast(Vector3.new(onto.X, topY + 0.3, onto.Z), Vector3.new(0, 4.5, 0), params) then
		return nil
	end
	return {
		kind = "up",
		dir = dir,
		path = { start, Vector3.new(probe.X - dir.X * 0.6, apex.Y, probe.Z - dir.Z * 0.6), Vector3.new(onto.X, topY + lift + 0.05, onto.Z) },
	}
end

-- The hop animation (Studio AI). If it can't load, the hop still works without it.
local animation = Instance.new("Animation")
animation.AnimationId = "rbxassetid://" .. tostring(V.AnimId)
local track: AnimationTrack? = nil
local trackOwner: Model? = nil
local function getTrack(char: Model): AnimationTrack?
	if trackOwner == char then
		return track
	end
	trackOwner = char
	track = nil
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		local ok, t = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if ok then
			track = t
			t.Priority = Enum.AnimationPriority.Action4
			t.Looped = false
		end
	end
	return track
end

local busy = false
local lastHop = 0

local function bezier(p: { Vector3 }, t: number): Vector3
	local a = p[1]:Lerp(p[2], t)
	local b = p[2]:Lerp(p[3], t)
	return a:Lerp(b, t)
end

local function hop(char: Model, plan: Plan)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or not hum.AutoRotate or player:GetAttribute("Climbing") ~= nil then
		return -- the climb out of the water (ClimbOut.client) already holds the body: hopping too left AutoRotate off for good, the body stuck facing one way (boss 2026-12-14)
	end
	busy = true
	lastHop = os.clock()
	player:SetAttribute("Vaulting", plan.kind)
	local total = if plan.kind == "up" then V.ClimbTime else V.Time
	local auto = hum.AutoRotate
	hum.AutoRotate = false
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	local t = getTrack(char)
	if t then
		local len = t.Length
		t:Play(0.05, 1, if len > 0 then len / total else 1)
	end
	local facing = CFrame.lookAt(Vector3.zero, plan.dir)
	local t0 = os.clock()
	while true do
		local k = math.clamp((os.clock() - t0) / total, 0, 1)
		local e = k * k * (3 - 2 * k) -- ease in and out
		if not root.Parent or hum.Health <= 0 then
			break
		end
		root.CFrame = facing + bezier(plan.path, e)
		root.AssemblyLinearVelocity = Vector3.zero
		if k >= 1 then
			break
		end
		RunService.PreSimulation:Wait()
	end
	if root.Parent and hum.Health > 0 then
		root.AssemblyLinearVelocity = plan.dir * math.min(hum.WalkSpeed, 16) * 0.6
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	hum.AutoRotate = auto
	player:SetAttribute("Vaulting", nil)
	busy = false
end

local function tryHop(): boolean
	local char = player.Character
	if busy or not char or os.clock() - lastHop < V.Cooldown or player:GetAttribute("InCutscene") ~= nil then
		return false
	end
	refreshFilter(char)
	local plan = scan(char)
	if not plan then
		return false
	end
	task.spawn(hop, char, plan)
	return true
end

-- A jump starts a short window: if the wall comes into reach while you're still rising (a running jump that
-- started a step early), the hop still happens.
local jumpWindowUntil = 0
UserInputService.JumpRequest:Connect(function()
	if not tryHop() then
		jumpWindowUntil = os.clock() + 0.35
	end
end)
RunService.Heartbeat:Connect(function()
	if os.clock() > jumpWindowUntil or busy then
		return
	end
	local char = player.Character
	if not char or os.clock() - lastHop < V.Cooldown or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	refreshFilter(char)
	local plan = scan(char, true)
	if plan then
		jumpWindowUntil = 0
		task.spawn(hop, char, plan)
	end
end)

-- A small hint while a ledge is in reach.
local gui = Instance.new("ScreenGui")
gui.Name = "VaultHint"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = V.Hint
gui.Parent = player:WaitForChild("PlayerGui")
local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -126) -- above the survival bars
hint.Size = UDim2.fromOffset(190, 32)
hint.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
hint.BackgroundTransparency = 0.25
hint.TextColor3 = Color3.new(1, 1, 1)
hint.Font = Enum.Font.FredokaOne
hint.TextSize = 20
hint.Visible = false
hint.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = hint

local function jumpWord(): string
	local pref = UserInputService.PreferredInput
	if pref == Enum.PreferredInput.Touch then
		return "Sprint + ⤴"
	elseif pref == Enum.PreferredInput.Gamepad then
		-- the jump button's own name on this controller ("A" on Xbox, "×" on PlayStation; KeyHint / PadMap)
		return PadMap.Short(Enum.KeyCode.ButtonA)
	end
	return "W + Space"
end

local nextScan = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextScan then
		return
	end
	nextScan = now + 0.15
	local char = player.Character
	local plan: Plan? = nil
	if char and not busy and player:GetAttribute("InCutscene") == nil then
		refreshFilter(char)
		plan = scan(char)
	end
	hint.Visible = plan ~= nil
	if plan then
		hint.Text = jumpWord() .. (if plan.kind == "up" then ": climb up" else ": hop over")
	end
	player:SetAttribute("VaultReady", if plan then plan.kind else nil)
end)
