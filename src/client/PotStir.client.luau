--!strict
-- Stirring the pot (brother A 2026-12-10): "no interaction with the pot before putting food in; when it's in, a fire
-- lights under it and you stir until the bar is full. Controller: a stick goes in circles; mobile: a finger circles;
-- PC: the mouse goes in circles, no click. First and third person. The hand follows the mouse / finger / stick."
--  * The pot's prompt only shows when it has food in it, or you have a fish to put in.
--  * While stirring: you stand at the pot, the view holds still, a ring at the bottom shows where your hand is, and a
--    local ladle follows your input exactly (the server's ladle and the arm IK show it to everyone).
--  * Sends the hand angle to the server (Remotes.PotStir "Angle"); the server counts the turns and fills the bar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local function myRaft(): Instance?
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return nil
	end
	local leaderId = player:GetAttribute("CrewLeaderId")
	return (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
end

local function hasFish(): boolean
	for name in Config.FISH_TYPES do
		local n = player:GetAttribute("Item_" .. name)
		if typeof(n) == "number" and n > 0 then
			return true
		end
	end
	return false
end

-- Prompt: hidden until there is food in the pot or a fish in your bag.
task.spawn(function()
	while true do
		local raft = myRaft()
		local pp = raft and raft:FindFirstChild("PotPrompt", true)
		if pp and pp:IsA("ProximityPrompt") then
			local pot = pp.Parent :: Instance
			local free = pot:GetAttribute("Stirrer") == nil
			pp.Enabled = free and (pot:GetAttribute("Food") ~= nil or hasFish())
		end
		task.wait(0.4)
	end
end)

-- The ring at the bottom of the screen: where your hand is going round.
local gui = Instance.new("ScreenGui")
gui.Name = "PotStir"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local ring = Instance.new("Frame")
ring.AnchorPoint = Vector2.new(0.5, 1)
ring.Position = UDim2.new(0.5, 0, 1, -130) -- above the item bar
ring.Size = UDim2.fromOffset(150, 150)
ring.BackgroundTransparency = 1
ring.Parent = gui
local circle = Instance.new("Frame")
circle.Size = UDim2.fromScale(1, 1)
circle.BackgroundColor3 = Color3.new(0, 0, 0)
circle.BackgroundTransparency = 0.7
circle.Parent = ring
local cc = Instance.new("UICorner")
cc.CornerRadius = UDim.new(0.5, 0)
cc.Parent = circle
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.new(1, 1, 1)
stroke.Thickness = 4
stroke.Parent = circle
local spin = Instance.new("TextLabel")
spin.AnchorPoint = Vector2.new(0.5, 0.5)
spin.Position = UDim2.fromScale(0.5, 0.5)
spin.Size = UDim2.fromScale(0.5, 0.5)
spin.BackgroundTransparency = 1
spin.Text = "🔄"
spin.TextScaled = true
spin.Parent = ring
local handDot = Instance.new("TextLabel")
handDot.AnchorPoint = Vector2.new(0.5, 0.5)
handDot.Size = UDim2.fromOffset(46, 46)
handDot.BackgroundTransparency = 1
handDot.Text = "✋"
handDot.TextScaled = true
handDot.Parent = ring
local word = Instance.new("TextLabel")
word.AnchorPoint = Vector2.new(0.5, 1)
word.Position = UDim2.new(0.5, 0, 0, -8)
word.Size = UDim2.fromOffset(220, 40)
word.BackgroundTransparency = 1
word.Font = Enum.Font.FredokaOne
word.Text = "Stir in circles!"
word.TextColor3 = Color3.new(1, 1, 1)
word.TextScaled = true
word.Parent = ring
local wordStroke = Instance.new("UIStroke")
wordStroke.Thickness = 3
wordStroke.Parent = word
local stopBtn = Instance.new("TextButton")
stopBtn.AnchorPoint = Vector2.new(0, 0)
stopBtn.Position = UDim2.new(1, 8, 0, 0)
stopBtn.Size = UDim2.fromOffset(52, 52)
stopBtn.BackgroundColor3 = Color3.fromRGB(220, 70, 60)
stopBtn.Text = "X"
stopBtn.TextColor3 = Color3.new(1, 1, 1)
stopBtn.Font = Enum.Font.FredokaOne
stopBtn.TextScaled = true
stopBtn.Parent = ring
local sc = Instance.new("UICorner")
sc.CornerRadius = UDim.new(0.5, 0)
sc.Parent = stopBtn

-- how cooked it is (fixes-10: "the pot has no progress on screen"): a fat bar over the ring, fills with the pot's Stir
local doneBack = Instance.new("Frame")
doneBack.Name = "Done"
doneBack.AnchorPoint = Vector2.new(0.5, 1)
doneBack.Position = UDim2.new(0.5, 0, 0, -54) -- over "Stir in circles!", clear of the item bar
doneBack.Size = UDim2.fromOffset(170, 18)
doneBack.BackgroundColor3 = Color3.fromRGB(40, 26, 16)
doneBack.Parent = ring
local dbc = Instance.new("UICorner")
dbc.CornerRadius = UDim.new(0.5, 0)
dbc.Parent = doneBack
local dbs = Instance.new("UIStroke")
dbs.Color = Color3.new(1, 1, 1)
dbs.Thickness = 3
dbs.Parent = doneBack
local doneFill = Instance.new("Frame")
doneFill.Size = UDim2.fromScale(0, 1)
doneFill.BackgroundColor3 = Color3.fromRGB(120, 220, 90)
doneFill.Parent = doneBack
local dfc = Instance.new("UICorner")
dfc.CornerRadius = UDim.new(0.5, 0)
dfc.Parent = doneFill
local doneIcon = Instance.new("TextLabel") -- a bowl at the full end: that's where it goes
doneIcon.AnchorPoint = Vector2.new(0, 0.5)
doneIcon.Position = UDim2.new(1, 6, 0.5, 0)
doneIcon.Size = UDim2.fromOffset(30, 30)
doneIcon.BackgroundTransparency = 1
doneIcon.Text = "🍲"
doneIcon.TextScaled = true
doneIcon.Parent = doneBack

local remote: RemoteEvent? = nil
local stirring = false
local cleanup: { () -> () } = {}

-- A cleanup step that disconnects a connection. Was `(conn :: any).Disconnect` called as f() with no self: it threw,
-- and every step after it (the RenderStepped that holds the view) never ran, so the camera stayed stuck after
-- cooking (brother A 2026-12-10: "after cooking camera got stuck").
local function disconnecter(conn: RBXScriptConnection): () -> ()
	return function()
		conn:Disconnect()
	end
end

local function stop(tellServer: boolean)
	if not stirring then
		return
	end
	stirring = false
	gui.Enabled = false
	for _, f in cleanup do
		local ok, err = pcall(f) -- one bad step must never leave the camera held
		if not ok then
			warn("[PotStir] cleanup:", err)
		end
	end
	table.clear(cleanup)
	if tellServer and remote then
		remote:FireServer("Stop")
	end
end

local function ladleCf(pot: BasePart, angle: number): CFrame
	-- same as the server's placeLadle: the bowl in the soup, the handle leaning out
	local top = pot.Position + Vector3.new(0, pot.Size.X / 2, 0)
	local at = top + Vector3.new(math.cos(angle) * 0.6, 0.6, math.sin(angle) * 0.6)
	return CFrame.lookAt(at, at + Vector3.new(math.cos(angle) * 0.35, 1, math.sin(angle) * 0.35)) * CFrame.Angles(-math.pi / 2, 0, 0)
end

local function start(pot: BasePart)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if stirring or not (char and root and hum and head) then
		return
	end
	stirring = true
	gui.Enabled = true
	local function showDone()
		local v = pot:GetAttribute("Stir")
		doneFill.Size = UDim2.fromScale(math.clamp(if typeof(v) == "number" then v else 0, 0, 1), 1)
	end
	showDone()
	table.insert(cleanup, disconnecter(pot:GetAttributeChangedSignal("Stir"):Connect(showDone)))
	local cam = workspace.CurrentCamera
	local firstPerson = (cam.CFrame.Position - head.Position).Magnitude < 1.5

	-- stand at the pot, facing it, and stay put
	local potFlat = Vector3.new(pot.Position.X, root.Position.Y, pot.Position.Z)
	local away = Vector3.new(root.Position.X - pot.Position.X, 0, root.Position.Z - pot.Position.Z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
	root.CFrame = CFrame.lookAt(potFlat + away * 2.6, potFlat)
	local walk, jumpP, jumpH, autoRot = hum.WalkSpeed, hum.JumpPower, hum.JumpHeight, hum.AutoRotate
	hum.WalkSpeed, hum.JumpPower, hum.JumpHeight, hum.AutoRotate = 0, 0, 0, false
	table.insert(cleanup, function()
		hum.WalkSpeed, hum.JumpPower, hum.JumpHeight, hum.AutoRotate = walk, jumpP, jumpH, autoRot
	end)

	-- the view holds still (the mouse, a finger and the sticks stir now); first person looks down into the pot
	local oldType = cam.CameraType
	local potTop = pot.Position + Vector3.new(0, pot.Size.X / 2, 0)
	local view = if firstPerson then CFrame.lookAt(head.Position, potTop) else cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = view
	table.insert(cleanup, function()
		cam.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	end)

	-- lean in over the pot (everyone sees it)
	local animator = hum:FindFirstChildOfClass("Animator")
	local track: AnimationTrack? = nil
	if animator then
		local a = Instance.new("Animation")
		a.AnimationId = Config.POT_STIR_ANIM
		local tr = animator:LoadAnimation(a)
		tr.Priority = Enum.AnimationPriority.Action
		tr.Looped = true
		tr:Play(0.3, 1, 0.3)
		track = tr
		table.insert(cleanup, function()
			tr:Stop(0.3)
		end)
	end

	-- a local ladle that follows the input exactly; the server's one is hidden for this player only
	local serverLadle = pot.Parent and pot.Parent:FindFirstChild("Ladle") :: BasePart?
	local myLadle: BasePart? = nil
	if serverLadle then
		myLadle = serverLadle:Clone()
		;(myLadle :: BasePart).Parent = workspace
		for _, d in serverLadle:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			end
		end
		serverLadle.LocalTransparencyModifier = 1
		table.insert(cleanup, function()
			(myLadle :: BasePart):Destroy()
			serverLadle.LocalTransparencyModifier = 0
			for _, d in serverLadle:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 0
				end
			end
		end)
	end
	task.spawn(function()
		local ik = hum:WaitForChild("StirIK", 3)
		local grip = myLadle and myLadle:FindFirstChild("Grip")
		if ik and ik:IsA("IKControl") and grip and stirring then
			ik.Target = grip :: Attachment
		end
	end)

	-- input: a pointer that the mouse / a finger pushes around, or a stick's direction
	local v = Vector2.new(1, 0)
	local angle = 0
	local function push(delta: Vector2)
		v += delta * 0.03
		if v.Magnitude > 1 then
			v = v.Unit
		end
	end
	-- a free mouse reports no Delta (only Position), a locked one (first person) only Delta: use whichever moved
	local lastPos: { [Enum.UserInputType]: Vector3 } = {}
	table.insert(cleanup, disconnecter(UserInputService.InputChanged:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			local d = input.Delta
			local last = lastPos[t]
			lastPos[t] = input.Position
			if d.Magnitude < 0.01 and last then
				d = input.Position - last
			end
			if d.Magnitude < 60 then -- a new touch far away is not a move
				push(Vector2.new(d.X, d.Y))
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local p = Vector2.new(input.Position.X, -input.Position.Y)
			if p.Magnitude > 0.4 then
				v = p.Unit
			end
		end
	end) :: any))
	table.insert(cleanup, disconnecter(UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonB then
			stop(true)
		end
	end) :: any))
	table.insert(cleanup, disconnecter(stopBtn.Activated:Connect(function()
		stop(true)
	end) :: any))
	table.insert(cleanup, disconnecter(hum.Died:Connect(function()
		stop(true)
	end) :: any))

	local sendAt, lastAngle, rate = 0, 0, 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		if not pot.Parent then
			stop(true)
			return
		end
		cam.CFrame = view
		-- screen direction -> around the pot: right on screen = camera right, up on screen = away from you
		if v.Magnitude > 0.05 then
			local right = cam.CFrame.RightVector
			local fwd = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			fwd = if fwd.Magnitude > 0.01 then fwd.Unit else Vector3.new(0, 0, -1)
			local dir = right * v.X - fwd * v.Y
			angle = math.atan2(dir.Z, dir.X)
		end
		local d = (angle - lastAngle + math.pi) % (2 * math.pi) - math.pi
		lastAngle = angle
		rate += (math.abs(d) / math.max(dt, 1e-3) - rate) * math.min(1, dt * 6)
		if track then
			track:AdjustSpeed(0.3 + math.min(1.5, rate / (2 * math.pi)))
		end
		if myLadle then
			myLadle.CFrame = ladleCf(pot, angle)
		end
		local unit = if v.Magnitude > 0.05 then v.Unit else Vector2.new(1, 0)
		handDot.Position = UDim2.fromScale(0.5 + unit.X * 0.5, 0.5 + unit.Y * 0.5)
		spin.Rotation += math.deg(d) * 0.5
		sendAt -= dt
		if sendAt <= 0 and remote then
			sendAt = 1 / 15
			remote:FireServer("Angle", angle)
		end
	end)
	table.insert(cleanup, function()
		conn:Disconnect()
	end)
end

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local r = remotes:WaitForChild("PotStir") :: RemoteEvent
	remote = r
	r.OnClientEvent:Connect(function(kind: string, pot: BasePart?)
		if kind == "Start" and pot then
			start(pot)
		elseif kind == "End" then
			stop(false)
		end
	end)
end)
