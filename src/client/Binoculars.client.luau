--!strict
-- Looking through the water tower binoculars (ExploreService "Scope"), and Old Gus's easter egg (PeekService,
-- Config.PEEK, docs/story.md "Old Gus").
--  * Scope: the camera goes to the binoculars' eye, a binocular-shaped black mask around the view, drag to look
--    around, scroll / pinch / the + - buttons to zoom, ✖ (or walking away) to stop.
--  * Keep Old Gus in the middle of the lens, zoomed in, for StareSeconds: the server is asked ("Stare") and plays the
--    rest (he notices you, looks around, red eyes). When he starts running, the view closes so you can run too.
--  * "Caught": a short scene: black bars, the camera on his smiling face, his line, then the 🍪 lands in your hand.
-- Remotes.Explore server -> client ("Scope", eye, lookDir, bino); Remotes.Peek client -> server ("Stare", npc),
-- server -> client ("Caught", npc, line, name).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local P = Config.PEEK
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local explore = remotes:WaitForChild("Explore") :: RemoteEvent
local peek = remotes:WaitForChild("Peek") :: RemoteEvent

local function controls(on: boolean)
	pcall(function()
		local pm = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: any)
		local c = pm:GetControls()
		if on then
			c:Enable()
		else
			c:Disable()
		end
	end)
end

-- The binocular mask: two round lenses side by side, black all around.
local gui = Instance.new("ScreenGui")
gui.Name = "Binoculars"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 4 -- under the "You spot:" note card
gui.Enabled = false
gui:SetAttribute("KeepInCutscene", true)
gui.Parent = player:WaitForChild("PlayerGui")

local lens = Instance.new("Frame") -- the see-through middle; its huge stroke is the black around it
lens.AnchorPoint = Vector2.new(0.5, 0.5)
lens.Position = UDim2.fromScale(0.5, 0.5)
lens.Size = UDim2.fromScale(0.86, 0.86)
lens.BackgroundTransparency = 1
lens.Parent = gui
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1.75
aspect.Parent = lens
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = lens
local mask = Instance.new("UIStroke")
mask.Color = Color3.new(0, 0, 0)
mask.Thickness = 3000
mask.Parent = lens
for _, x in { 0.27, 0.73 } do -- the two lens rims
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(x, 0.5)
	ring.Size = UDim2.fromScale(0.56, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = lens
	local ra = Instance.new("UIAspectRatioConstraint")
	ra.Parent = ring
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	local rs = Instance.new("UIStroke")
	rs.Color = Color3.fromRGB(20, 22, 30)
	rs.Thickness = 6
	rs.Transparency = 0.3
	rs.Parent = ring
end
local dot = Instance.new("Frame") -- a tiny middle mark: "look here"
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(10, 10)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.BackgroundTransparency = 0.5
dot.Parent = gui
local dc = Instance.new("UICorner")
dc.CornerRadius = UDim.new(0.5, 0)
dc.Parent = dot

local function button(text: string, pos: UDim2, size: number): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	b.BackgroundTransparency = 0.1
	b.Text = text
	b.TextScaled = true
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = Color3.fromRGB(40, 50, 90)
	b.AutoButtonColor = true
	b.ZIndex = 3
	b.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.Parent = b
	return b
end
local closeB = button("✖", UDim2.new(1, -60, 0, 60), 76)
local plusB = button("+", UDim2.new(1, -60, 0.5, -50), 76)
local minusB = button("−", UDim2.new(1, -60, 0.5, 50), 76)
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -24)
hint.Size = UDim2.fromOffset(420, 40)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.FredokaOne
hint.TextScaled = true
hint.TextColor3 = Color3.new(1, 1, 1)
hint.Text = "🖐️ Drag to look   🔍 Zoom"
hint.ZIndex = 3
hint.Parent = gui

-- Scope state
local scoping = false
local eye = Vector3.zero
local baseYaw, yaw, pitch = 0, 0, -0.1
local fov = P.ZoomFov[3]
local standAt = Vector3.zero
local stareTime = 0
local asked = false
local oldFov = 70
local oldCf = CFrame.identity -- the camera before the scope / scene: put back so the follow camera keeps its distance
local dragging = false
local lastPos: Vector2? = nil
local pinch: number? = nil
local conns: { RBXScriptConnection } = {}
local heldTool: any = nil -- what was in your hand: put away while you look (a click must not swing the net), back after

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function stopScope()
	if not scoping then
		return
	end
	scoping = false
	gui.Enabled = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	local cam = workspace.CurrentCamera
	cam.FieldOfView = oldFov
	cam.CFrame = oldCf
	cam.CameraType = Enum.CameraType.Custom
	UserInputService.MouseIconEnabled = true
	controls(true)
	if heldTool ~= nil and HudBus.GetState("Tool") == nil then
		HudBus.SetState("Tool", heldTool)
	end
	heldTool = nil
end

local function zoom(by: number)
	fov = math.clamp(fov * by, P.ZoomFov[2], P.ZoomFov[1])
end

-- The Gus this lens is on (zoomed in, in the middle, nothing in the way), or nil.
local function gusInLens(cam: Camera): Model?
	if fov > 20 then
		return nil
	end
	for _, m in CollectionService:GetTagged("PeekGus") do
		local head = m:IsA("Model") and m:FindFirstChild("Head") :: BasePart?
		if head and m:GetAttribute("State") == "Busy" then
			local to = head.Position - cam.CFrame.Position
			local ang = math.deg(math.acos(math.clamp(cam.CFrame.LookVector:Dot(to.Unit), -1, 1)))
			if ang <= P.StareAngle * fov / 16 + 0.6 then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { player.Character :: Instance, m }
				local hit = workspace:Raycast(cam.CFrame.Position, to * 0.98, params)
				if not hit or hit.Material == Enum.Material.Water or (hit.Instance :: BasePart).Transparency > 0.5 then
					return m
				end
			end
		end
	end
	return nil
end

local function startScope(at: Vector3, look: Vector3)
	if scoping then
		return
	end
	local root = myRoot()
	if not root then
		return
	end
	scoping = true
	eye = at
	standAt = root.Position
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	baseYaw = math.atan2(-flat.X, -flat.Z)
	yaw, pitch = 0, -0.1
	fov = P.ZoomFov[3]
	stareTime = 0
	asked = false
	local cam = workspace.CurrentCamera
	oldFov = cam.FieldOfView
	oldCf = cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	gui.Enabled = true
	controls(false)
	heldTool = HudBus.GetState("Tool")
	HudBus.SetState("Tool", nil)
	table.insert(conns, closeB.Activated:Connect(stopScope))
	table.insert(conns, plusB.Activated:Connect(function()
		zoom(0.7)
	end))
	table.insert(conns, minusB.Activated:Connect(function()
		zoom(1 / 0.7)
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Q then
			stopScope()
		elseif not processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = true
			lastPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			lastPos = nil
			pinch = nil
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom(if input.Position.Z > 0 then 0.8 else 1.25)
		elseif dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if lastPos then
				local d = p - lastPos
				local k = math.rad(fov) / math.max(200, cam.ViewportSize.Y) -- the same feel at every zoom
				yaw = math.clamp(yaw - d.X * k, -1.3, 1.3) -- drag right: look right
				pitch = math.clamp(pitch - d.Y * k, -0.6, 0.35) -- drag down: look down
			end
			lastPos = p
		end
	end))
	table.insert(conns, UserInputService.TouchPinch:Connect(function(_, scale, _, state)
		if state == Enum.UserInputState.Begin then
			pinch = fov
		elseif pinch and scale > 0 then
			fov = math.clamp(pinch / scale, P.ZoomFov[2], P.ZoomFov[1])
		end
	end))
	table.insert(conns, RunService.RenderStepped:Connect(function(dt)
		local r = myRoot()
		if not r or (r.Position - standAt).Magnitude > 6 or player:GetAttribute("Downed") ~= nil then
			stopScope()
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = fov
		cam.CFrame = CFrame.new(eye) * CFrame.fromOrientation(pitch, baseYaw + yaw, 0)
		-- Old Gus: stay on him a moment and he notices
		if not asked then
			local g = gusInLens(cam)
			if g then
				stareTime += dt
				if stareTime >= P.StareSeconds then
					asked = true
					peek:FireServer("Stare", g)
				end
			else
				stareTime = math.max(0, stareTime - dt * 2)
			end
		end
	end))
end

explore.OnClientEvent:Connect(function(kind: any, at: any, look: any)
	if kind == "Scope" and typeof(at) == "Vector3" and typeof(look) == "Vector3" then
		startScope(at, look)
	end
end)

-- He started running: let the scope linger a beat so you see him go, then give you your legs back.
local function watchGus(m: Instance)
	m:GetAttributeChangedSignal("State"):Connect(function()
		local s = m:GetAttribute("State")
		if s == "Chase" and m:GetAttribute("Target") == player.UserId then
			task.delay(1.4, stopScope)
		end
	end)
end
for _, m in CollectionService:GetTagged("PeekGus") do
	watchGus(m)
end
CollectionService:GetInstanceAddedSignal("PeekGus"):Connect(watchGus)

-- The cookie scene: black bars, his smiling face, his line, the cookie.
local scene = Instance.new("ScreenGui")
scene.Name = "PeekScene"
scene.IgnoreGuiInset = true
scene.ResetOnSpawn = false
scene.DisplayOrder = 110
scene.Enabled = false
scene:SetAttribute("KeepInCutscene", true)
scene.Parent = player:WaitForChild("PlayerGui")
local bars: { Frame } = {}
for i, y in { 0, 1 } do
	local b = Instance.new("Frame")
	b.AnchorPoint = Vector2.new(0, y)
	b.Position = UDim2.fromScale(0, y)
	b.Size = UDim2.new(1, 0, 0.12, 0)
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BorderSizePixel = 0
	b.Parent = scene
	bars[i] = b
end
local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0.5, 1)
box.Position = UDim2.new(0.5, 0, 0.86, 0)
box.Size = UDim2.new(0.8, 0, 0.17, 0)
box.BackgroundColor3 = Color3.fromRGB(255, 250, 235)
box.Parent = scene
local bc = Instance.new("UICorner")
bc.CornerRadius = UDim.new(0.2, 0)
bc.Parent = box
local bs = Instance.new("UIStroke")
bs.Thickness = 4
bs.Color = Color3.fromRGB(60, 40, 30)
bs.Parent = box
local who = Instance.new("TextLabel")
who.BackgroundTransparency = 1
who.Position = UDim2.fromScale(0.04, 0.06)
who.Size = UDim2.fromScale(0.5, 0.32)
who.Font = Enum.Font.FredokaOne
who.TextScaled = true
who.TextXAlignment = Enum.TextXAlignment.Left
who.TextColor3 = Color3.fromRGB(220, 120, 40)
who.Parent = box
local says = Instance.new("TextLabel")
says.BackgroundTransparency = 1
says.Position = UDim2.fromScale(0.04, 0.4)
says.Size = UDim2.fromScale(0.78, 0.52)
says.Font = Enum.Font.FredokaOne
says.TextScaled = true
says.TextXAlignment = Enum.TextXAlignment.Left
says.TextColor3 = Color3.fromRGB(40, 40, 60)
says.Parent = box
local cookie = Instance.new("TextLabel")
cookie.AnchorPoint = Vector2.new(0.5, 0.5)
cookie.BackgroundTransparency = 1
cookie.Position = UDim2.fromScale(0.9, 0.5)
cookie.Size = UDim2.fromScale(0.16, 1.1)
cookie.Text = "🍪"
cookie.TextScaled = true
cookie.Visible = false
cookie.Parent = box
local skip = Instance.new("TextButton")
skip.AnchorPoint = Vector2.new(1, 0)
skip.Position = UDim2.new(1, -20, 0.02, 0)
skip.Size = UDim2.fromOffset(120, 44)
skip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
skip.Text = "Skip ⏩"
skip.Font = Enum.Font.FredokaOne
skip.TextScaled = true
skip.TextColor3 = Color3.fromRGB(40, 50, 90)
skip.Parent = scene
local sc = Instance.new("UICorner")
sc.CornerRadius = UDim.new(0.4, 0)
sc.Parent = skip

local sceneToken = 0
local function endScene(token: number)
	if token ~= sceneToken then
		return
	end
	sceneToken += 1
	scene.Enabled = false
	local cam = workspace.CurrentCamera
	cam.FieldOfView = 70
	cam.CFrame = oldCf
	cam.CameraType = Enum.CameraType.Custom
	controls(true)
end
skip.Activated:Connect(function()
	endScene(sceneToken)
end)

peek.OnClientEvent:Connect(function(kind: any, npc: any, line: any, name: any)
	if kind ~= "Caught" or typeof(npc) ~= "Instance" then
		return
	end
	stopScope()
	local head = npc:FindFirstChild("Head") :: BasePart?
	local root = myRoot()
	if not head or not root then
		return
	end
	sceneToken += 1
	local token = sceneToken
	controls(false)
	who.Text = tostring(name)
	says.Text = ""
	cookie.Visible = false
	scene.Enabled = true
	local cam = workspace.CurrentCamera
	oldCf = cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	-- over your shoulder onto his face, then a slow push in
	local face = head.Position
	local side = (root.CFrame.RightVector * 2.2) + Vector3.new(0, 1.6, 0)
	local from = root.Position + side + (root.Position - face).Unit * 2.5
	cam.CFrame = CFrame.lookAt(from, face)
	TweenService:Create(cam, TweenInfo.new(5, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(from:Lerp(face, 0.35), face) }):Play()
	-- the words appear a few at a time
	local text = tostring(line)
	task.spawn(function()
		for i = 1, #text do
			if token ~= sceneToken then
				return
			end
			says.Text = string.sub(text, 1, i)
			task.wait(0.035)
		end
	end)
	task.delay(2.9, function()
		if token == sceneToken then
			cookie.Visible = true
			cookie.Size = UDim2.fromScale(0.02, 0.2)
			TweenService:Create(cookie, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromScale(0.16, 1.1) }):Play()
		end
	end)
	task.delay(5, endScene, token)
end)
