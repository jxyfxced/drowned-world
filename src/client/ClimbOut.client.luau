--!strict
-- Climb out of the water (boss phone test 2026-12-12: "once in the water you can't get out unless you walk onto
-- something"). Config.CLIMB_OUT. While you swim at the surface, this looks for an edge in front of you (the raft,
-- a boat, a dock, a rock, any floor) no higher than MaxHeight above the sea. Found: an ⬆ sign shows on it, and
--   * Jump (PC Space, controller A, the phone's jump button) climbs out, and
--   * on a phone, swimming into the edge for AutoSeconds climbs out too.
-- The server checks the spot first (SwimService "Climb" on Remotes.Swim); then this plays a short pull-up: up the
-- side, then forward onto the top, with the climb animation. HudBus state "ClimbOut" = true meanwhile (the
-- first-person hands reach onto the edge). Your own body only; nothing here decides anything for others.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))

local C = Config.CLIMB_OUT
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local player = Players.LocalPlayer
local swimEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Swim") :: RemoteEvent

-- The ⬆ sign on the edge -------------------------------------------------------------------------------------------
local signAt = Instance.new("Part") -- (an Attachment in Terrain did not move: a small hidden part holds the sign)
signAt.Name = "ClimbOutSign"
signAt.Size = Vector3.new(0.2, 0.2, 0.2)
signAt.Transparency = 1
signAt.Anchored = true
signAt.CanCollide = false
signAt.CanQuery = false
signAt.CanTouch = false
signAt.Parent = workspace
local sign = Instance.new("BillboardGui")
sign.Name = "ClimbOutSign"
sign.Size = UDim2.fromOffset(C.SignSize or 46, C.SignSize or 46)
sign.AlwaysOnTop = true
sign.LightInfluence = 0
sign.Enabled = false
sign.ResetOnSpawn = false
sign.Active = true -- the sign is a button: tap or click it to climb out (2026-12-13)
sign.Adornee = signAt
-- a white disc (a Frame: UiStyle restyles text labels) with a blue arrow drawn from two bars, no font needed
local disc = Instance.new("Frame")
disc.Name = "Disc"
disc.Size = UDim2.fromScale(1, 1)
disc.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
disc.BackgroundTransparency = 0.1
disc.Parent = sign
Instance.new("UICorner", disc).CornerRadius = UDim.new(1, 0)
local ring = Instance.new("UIStroke")
ring.Thickness = 3
ring.Color = Color3.fromRGB(40, 150, 220)
ring.Parent = disc
local BLUE = Color3.fromRGB(40, 150, 220)
local function bar(size: UDim2, pos: UDim2, rot: number)
	local b = Instance.new("Frame")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = size
	b.Position = pos
	b.Rotation = rot
	b.BackgroundColor3 = BLUE
	b.BorderSizePixel = 0
	b.Parent = disc
	Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
end
bar(UDim2.fromScale(0.14, 0.5), UDim2.fromScale(0.5, 0.58), 0) -- the shaft
bar(UDim2.fromScale(0.14, 0.36), UDim2.fromScale(0.39, 0.36), 45) -- the head
bar(UDim2.fromScale(0.14, 0.36), UDim2.fromScale(0.61, 0.36), -45)
-- tap / click the sign = climb (a BillboardGui only takes clicks from PlayerGui, with the hidden part as Adornee)
local tap = Instance.new("TextButton")
tap.Name = "Tap"
tap.Size = UDim2.fromScale(1, 1)
tap.BackgroundTransparency = 1
tap.Text = ""
tap.ZIndex = 5
tap.Parent = sign
sign.Parent = player:WaitForChild("PlayerGui")

-- Finding an edge ---------------------------------------------------------------------------------------------------
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.RespectCanCollide = true

local STEPS = { 1.0, 1.7, 2.4, 3.1, 3.8 }

-- the floor top at (x, z) between the sea and MaxHeight above it, with room to stand
local function topAt(x: number, z: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, SURFACE + C.MaxHeight + 1, z), Vector3.new(0, -(C.MaxHeight + 1.6), 0), params)
	if not hit or hit.Normal.Y < 0.7 or hit.Position.Y < SURFACE - 0.3 then
		return nil
	end
	if workspace:Raycast(hit.Position + Vector3.new(0, 0.2, 0), Vector3.new(0, 4.5, 0), params) then
		return nil -- no room to stand
	end
	return hit.Position
end

-- nothing solid between you and the landing spot, at chest and head height over the landing floor
local function clearPath(from: Vector3, land: Vector3): boolean
	local flat = Vector3.new(land.X - from.X, 0, land.Z - from.Z)
	for _, up in { 2.2, 3.6 } do -- (over a low boat rail you climb across)
		local o = Vector3.new(from.X, land.Y + up, from.Z)
		if workspace:Raycast(o, flat, params) then
			return false
		end
	end
	return true
end

-- returns the landing spot and the edge distance
local function findEdge(root: BasePart, dir: Vector3): (Vector3?, number)
	local from = root.Position
	for _, d in STEPS do
		local s = d * C.Reach / STEPS[#STEPS]
		local p = from + dir * s
		local top = topAt(p.X, p.Z)
		if top then
			-- land a little past the edge when the floor goes on (not right on the lip)
			local q = from + dir * (s + C.Inward)
			local further = topAt(q.X, q.Z)
			-- 2026-12-13: never land on a thin top (a fence rail): there must be floor a step further in too. Behind a
			-- low fence that floor can be lower (the plaza): land there.
			-- and nothing in the way at body height (a wall, an invisible fence): never climb through things
			if further and clearPath(from, further) then
				return further, s
			end
		end
	end
	return nil, 0
end

-- The pull-up -----------------------------------------------------------------------------------------------------
local climbTrack: AnimationTrack? = nil
local busy = false
local pending: Vector3? = nil
local pendingAt = 0
local edge: Vector3? = nil
local edgeDist = 0
local edgeDir = Vector3.new(0, 0, -1)
local pushing = 0 -- seconds swimming into the edge (phone auto-climb)

local function onCharacter(character: Model)
	climbTrack = nil
	busy = false
	pending = nil
	HudBus.SetState("ClimbOut", nil)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local animator = hum and hum:WaitForChild("Animator", 10) :: Animator?
	if animator then
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. C.Anim
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = true
			climbTrack = track
		end
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

local function inWater(hum: Humanoid, root: BasePart): boolean
	-- by height, not only the Swimming state: at the water line Roblox flips between Swimming, Running and Freefall
	local depth = SURFACE - root.Position.Y
	-- (2026-12-13: Dive.client now holds the body at the real water top and says so with HudBus "Swimming")
	local swimming = HudBus.GetState("Swimming") == true or hum:GetState() == Enum.HumanoidStateType.Swimming
		or (depth > 0.6 and hum.FloorMaterial == Enum.Material.Air)
		or hum.FloorMaterial == Enum.Material.Water
	return hum.Health > 0 and hum.SeatPart == nil and swimming and depth > -0.5
		and depth < C.MaxDepth + 1.5 and player:GetAttribute("Downed") == nil and player:GetAttribute("InCutscene") == nil
end

local function pullUp(top: Vector3, dist: number, dir: Vector3)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not hum or not root or busy or player:GetAttribute("Vaulting") ~= nil then
		return
	end
	busy = true
	HudBus.SetState("ClimbOut", true)
	player:SetAttribute("Climbing", true) -- Vault.client waits (both turning AutoRotate off and back left it off)
	sign.Enabled = false
	local h = hum :: Humanoid
	local r = root :: BasePart
	local start = r.Position
	local standY = top.Y + h.HipHeight + r.Size.Y / 2 + 0.1
	local lip = Vector3.new(start.X, 0, start.Z) + dir * math.max(0, dist - 1.1)
	local mid = Vector3.new(lip.X, standY + 0.5, lip.Z)
	local stop = Vector3.new(top.X, standY, top.Z)
	local face = CFrame.lookAt(Vector3.zero, Vector3.new(dir.X, 0, dir.Z)).Rotation
	local autoRotate = h.AutoRotate
	h.AutoRotate = false
	h:ChangeState(Enum.HumanoidStateType.Physics)
	local t = climbTrack
	if t then
		t:Play(0.08, 1, 2.2)
	end
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local a = math.clamp((os.clock() - t0) / C.Seconds, 0, 1)
		local p: Vector3
		if a < 0.6 then
			local e = a / 0.6
			e = 1 - (1 - e) ^ 2 -- quick out of the water, slowing at the top
			p = start:Lerp(mid, e)
		else
			local e = (a - 0.6) / 0.4
			e = e * e * (3 - 2 * e)
			p = mid:Lerp(stop, e)
		end
		if r.Parent then
			r.AssemblyLinearVelocity = Vector3.zero
			r.CFrame = CFrame.new(p) * face
		end
		if a >= 1 or not r.Parent or h.Health <= 0 then
			conn:Disconnect()
			if t then
				t:Stop(0.15)
			end
			h.AutoRotate = autoRotate or player:GetAttribute("LensUp") == nil -- never leave you stuck facing one way
			player:SetAttribute("Climbing", nil)
			if h.Health > 0 then
				h:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
			busy = false
			task.delay(0.15, function()
				HudBus.SetState("ClimbOut", nil)
			end)
		end
	end)
end

local function ask()
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if busy or pending or not edge or not hum or not root or not inWater(hum, root) then
		return
	end
	pending = edge
	pendingAt = os.clock()
	swimEvent:FireServer("Climb", edge)
end

swimEvent.OnClientEvent:Connect(function(what: string, ok: any, top: any)
	if what ~= "Climb" then
		return
	end
	local want = pending
	pending = nil
	if ok == true and want and typeof(top) == "Vector3" and (top - want).Magnitude < 0.01 then
		pullUp(want, edgeDist, edgeDir)
	end
end)

tap.Activated:Connect(function()
	ask()
end)

UserInputService.JumpRequest:Connect(function()
	if edge then
		ask()
	end
end)

-- One loop: look for an edge while you swim at the surface -----------------------------------------------------------
local scanAt = 0
RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()
	if pending and now - pendingAt > 1.2 then
		pending = nil -- no answer: free to try again
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if busy or not character or not hum or not root or not inWater(hum, root) then
		edge = nil
		sign.Enabled = false
		pushing = 0
		return
	end
	if now >= scanAt then
		scanAt = now + 0.1
		params.FilterDescendantsInstances = { character }
		-- swimming: only the way you swim. Floating still: the nearest edge all round (a kid treading water next to the
		-- raft should not have to turn to face it first).
		local move = hum.MoveDirection
		local dirs: { Vector3 } = {}
		if move.Magnitude > 0.1 and Vector3.new(move.X, 0, move.Z).Magnitude > 0.05 then
			dirs = { Vector3.new(move.X, 0, move.Z).Unit }
		else
			local look = root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.05 then
				table.insert(dirs, flat.Unit)
			end
			for i = 0, 7 do
				local a = i * math.pi / 4
				table.insert(dirs, Vector3.new(math.cos(a), 0, math.sin(a)))
			end
		end
		local best: Vector3?, bestDist, bestDir = nil, math.huge, dirs[1]
		for _, dir in dirs do
			local top, dist = findEdge(root, dir)
			if top and dist < bestDist - 0.3 then
				best, bestDist, bestDir = top, dist, dir
			end
		end
		edge, edgeDist, edgeDir = best, bestDist, bestDir
		if best then
			signAt.CFrame = CFrame.new(best + Vector3.new(0, 2.2, 0))
		end
	end
	sign.Enabled = edge ~= nil
	sign.StudsOffset = Vector3.new(0, math.abs(math.sin(now * 4)) * 0.5, 0) -- a little bounce: "up here!"
	-- phone: swimming into the edge climbs by itself
	local auto = not C.AutoTouchOnly or KeyHint.Mode() == "Touch"
	if edge and auto and hum.MoveDirection.Magnitude > 0.3 and hum.MoveDirection.Unit:Dot(edgeDir) > 0.6 then
		pushing += dt
		if pushing >= C.AutoSeconds then
			pushing = 0
			ask()
		end
	else
		pushing = 0
	end
end)
