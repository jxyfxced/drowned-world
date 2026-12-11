--!strict
-- Looking through the water tower binoculars (ExploreService "Scope"), and Old Gus's easter egg (PeekService,
-- Config.PEEK, docs/story.md "Old Gus").
--  * Scope: you raise the binoculars (a quick black blink), the camera goes to their eye, two round lenses with black
--    all around, the normal HUD hidden (only ✖, + / − and the zoom number). Drag to look, scroll / pinch / + − to zoom.
--    Turning and zooming glide (smoothed every frame) and the view sways a little with your breathing
--    (brother A 2026-12-11: "better binoculars view hud ui and smoother movement", "slight breathing to binoculars").
--    ✖, Q / Esc / Backspace or walking away puts them down.
--  * Keep Old Gus in the middle of the lens, zoomed in, for StareSeconds: the server is asked ("Stare") and plays the
--    rest (he looks around, turns, his head locks on to you, red eyes, then he runs). Once he runs, the view closes.
--  * "Caught": a short scene: black bars, the camera on his grin, his line, one big "🍪 Take" button. Take it and he
--    goes home; don't, and he follows you around offering it (his "Take 🍪" prompt only shows for you).
-- Remotes.Explore server -> client ("Scope", eye, lookDir, bino); Remotes.Peek client -> server ("Stare", npc) |
-- ("Take", npc); server -> client ("Caught", npc, line, name).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local P = Config.PEEK
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local explore = remotes:WaitForChild("Explore") :: RemoteEvent
local peek = remotes:WaitForChild("Peek") :: RemoteEvent

local INK = Color3.fromRGB(40, 50, 90)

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

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(r, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number, color: Color3, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

-- The normal HUD goes away while you look / while the little scene plays (the same rule as Cutscene.client).
local hidden: { ScreenGui } = {}
local KEEP = { Binoculars = true, PeekScene = true, ExploreNote = true }
local function hideHud()
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and not KEEP[g.Name] and g:GetAttribute("KeepInCutscene") ~= true then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
end
local function showHud()
	for _, g in hidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hidden)
end

-- ===== The binocular look =====
local gui = Instance.new("ScreenGui")
gui.Name = "Binoculars"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 4 -- under the "You spot:" note card
gui.Enabled = false
gui:SetAttribute("KeepInCutscene", true)
gui.Parent = playerGui

local lens = Instance.new("Frame") -- the see-through middle; its huge stroke is the black around it
lens.AnchorPoint = Vector2.new(0.5, 0.5)
lens.Position = UDim2.fromScale(0.5, 0.5)
lens.Size = UDim2.fromScale(0.88, 0.88)
lens.BackgroundTransparency = 1
lens.Parent = gui
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1.75
aspect.Parent = lens
corner(lens, 0.5)
stroke(lens, 3000, Color3.new(0, 0, 0))
local lensScale = Instance.new("UIScale")
lensScale.Parent = lens
for _, x in { 0.27, 0.73 } do -- each lens: a dark rim, a soft shadow inside it, a glint of glass
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(x, 0.5)
	ring.Size = UDim2.fromScale(0.56, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = lens
	local ra = Instance.new("UIAspectRatioConstraint")
	ra.Parent = ring
	corner(ring, 0.5)
	stroke(ring, 10, Color3.fromRGB(16, 18, 26), 0.1)
	local shade = Instance.new("Frame")
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.fromScale(0.97, 0.97)
	shade.BackgroundTransparency = 1
	shade.Parent = ring
	corner(shade, 0.5)
	stroke(shade, 26, Color3.new(0, 0, 0), 0.7)
	local glint = Instance.new("Frame")
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(0.3, 0.22)
	glint.Size = UDim2.fromScale(0.2, 0.06)
	glint.Rotation = -32
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BackgroundTransparency = 0.82
	glint.Parent = ring
	corner(glint, 0.5)
end
local dot = Instance.new("Frame") -- a tiny middle mark: "look here"
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(8, 8)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.BackgroundTransparency = 0.45
dot.Parent = gui
corner(dot, 0.5)

local function button(text: string, pos: UDim2, size: number): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = text
	b.TextScaled = true
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = INK
	b.AutoButtonColor = true
	b.ZIndex = 3
	b.Parent = gui
	corner(b, 0.5)
	stroke(b, 3, INK, 0.2)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.Parent = b
	return b
end
local closeB = button("✖", UDim2.new(1, -56, 0, 56), 72)
local plusB = button("+", UDim2.new(1, -56, 0.5, -84), 72)
local minusB = button("−", UDim2.new(1, -56, 0.5, 84), 72)
local zoomLabel = Instance.new("TextLabel") -- how close you are: x2 ... x12
zoomLabel.AnchorPoint = Vector2.new(0.5, 0.5)
zoomLabel.Position = UDim2.new(1, -56, 0.5, 0)
zoomLabel.Size = UDim2.fromOffset(84, 44)
zoomLabel.BackgroundTransparency = 1
zoomLabel.Font = Enum.Font.FredokaOne
zoomLabel.TextScaled = true
zoomLabel.TextColor3 = Color3.new(1, 1, 1)
zoomLabel.ZIndex = 3
zoomLabel.Parent = gui
stroke(zoomLabel, 2, Color3.new(0, 0, 0), 0.3)
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -22)
hint.Size = UDim2.fromOffset(420, 38)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.FredokaOne
hint.TextScaled = true
hint.TextColor3 = Color3.new(1, 1, 1)
hint.Text = "🖐️ Drag to look   🔍 Zoom"
hint.ZIndex = 3
hint.Parent = gui
local blink = Instance.new("Frame") -- black for a blink as you raise / lower them
blink.Size = UDim2.fromScale(1, 1)
blink.BackgroundColor3 = Color3.new(0, 0, 0)
blink.BackgroundTransparency = 1
blink.ZIndex = 10
blink.Parent = gui

-- Scope state: the targets your fingers set, and the smoothed values the camera shows.
local scoping = false
local eye = Vector3.zero
local baseYaw = 0
local yaw, pitch, fov = 0, -0.1, P.ZoomFov[3]
local tYaw, tPitch, tFov = 0, -0.1, P.ZoomFov[3]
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
local openedAt = 0

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function stopScope()
	if not scoping then
		return
	end
	scoping = false
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	-- lower them: a black blink, then your normal view
	blink.BackgroundTransparency = 0
	local cam = workspace.CurrentCamera
	cam.FieldOfView = oldFov
	cam.CFrame = oldCf
	cam.CameraType = Enum.CameraType.Custom
	gui.Enabled = true
	lens.Visible = false
	for _, b in { closeB, plusB, minusB, zoomLabel, hint, dot } :: { GuiObject } do
		b.Visible = false
	end
	local t = TweenService:Create(blink, TweenInfo.new(0.25), { BackgroundTransparency = 1 })
	t:Play()
	t.Completed:Once(function()
		if not scoping then
			gui.Enabled = false
		end
	end)
	showHud()
	controls(true)
	if heldTool ~= nil and HudBus.GetState("Tool") == nil then
		HudBus.SetState("Tool", heldTool)
	end
	heldTool = nil
end

local function zoom(by: number)
	tFov = math.clamp(tFov * by, P.ZoomFov[2], P.ZoomFov[1])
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
	openedAt = os.clock()
	eye = at
	standAt = root.Position
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	baseYaw = math.atan2(-flat.X, -flat.Z)
	yaw, pitch, fov = 0, -0.1, P.ZoomFov[3]
	tYaw, tPitch, tFov = yaw, pitch, fov
	stareTime = 0
	asked = false
	local cam = workspace.CurrentCamera
	oldFov = cam.FieldOfView
	oldCf = cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	-- raise them: black, then the lenses open
	gui.Enabled = true
	lens.Visible = true
	for _, b in { closeB, plusB, minusB, zoomLabel, hint, dot } :: { GuiObject } do
		b.Visible = true
	end
	hint.TextTransparency = 0
	blink.BackgroundTransparency = 0
	lensScale.Scale = 0.82
	TweenService:Create(blink, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(lensScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3.5, function()
		if scoping and os.clock() - openedAt >= 3.4 then
			TweenService:Create(hint, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		end
	end)
	hideHud()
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
		elseif input.KeyCode == Enum.KeyCode.Equals or input.KeyCode == Enum.KeyCode.KeypadPlus then
			zoom(0.7)
		elseif input.KeyCode == Enum.KeyCode.Minus or input.KeyCode == Enum.KeyCode.KeypadMinus then
			zoom(1 / 0.7)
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
		elseif dragging and pinch == nil and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if lastPos then
				local d = p - lastPos
				local k = math.rad(tFov) / math.max(200, cam.ViewportSize.Y) -- the same feel at every zoom
				tYaw = math.clamp(tYaw - d.X * k, -1.3, 1.3) -- drag right: look right
				tPitch = math.clamp(tPitch - d.Y * k, -0.6, 0.35) -- drag down: look down
			end
			lastPos = p
		end
	end))
	table.insert(conns, UserInputService.TouchPinch:Connect(function(_, scale, _, state)
		if state == Enum.UserInputState.Begin then
			pinch = tFov
		elseif pinch and scale > 0 then
			tFov = math.clamp(pinch / scale, P.ZoomFov[2], P.ZoomFov[1])
		end
		if state == Enum.UserInputState.End then
			pinch = nil
		end
	end))
	table.insert(conns, RunService.RenderStepped:Connect(function(dt)
		local r = myRoot()
		if not r or (r.Position - standAt).Magnitude > 6 or player:GetAttribute("Downed") ~= nil then
			stopScope()
			return
		end
		-- glide toward where your fingers point (frame-rate independent)
		local a = 1 - math.exp(-dt * 14)
		local z = 1 - math.exp(-dt * 9)
		yaw += (tYaw - yaw) * a
		pitch += (tPitch - pitch) * a
		fov += (tFov - fov) * z
		-- breathing: a slow, small sway, the same size on screen at every zoom
		local t = os.clock()
		local s = math.rad(fov)
		local swayP = (math.sin(t * 1.3) * 0.011 + math.sin(t * 0.47 + 1.7) * 0.005) * s
		local swayY = (math.sin(t * 0.83 + 0.6) * 0.007 + math.sin(t * 1.9) * 0.002) * s
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = fov
		cam.CFrame = CFrame.new(eye) * CFrame.fromOrientation(pitch + swayP, baseYaw + yaw + swayY, 0)
		zoomLabel.Text = `x{math.floor(70 / fov + 0.5)}`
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

-- ===== Old Gus, seen from here =====
-- He started running at you: the view stays a beat so you see him go, then you get your legs back. His "Take 🍪"
-- prompt shows only for the one he's following.
local function watchGus(m: Instance)
	local prompt = m:FindFirstChild("TakePrompt", true) :: ProximityPrompt?
	local function mine(): boolean
		return m:GetAttribute("Target") == player.UserId
	end
	local function promptOn()
		prompt = prompt or m:FindFirstChild("TakePrompt", true) :: ProximityPrompt?
		if prompt and prompt.Enabled and not mine() then
			prompt.Enabled = false
		end
	end
	m:GetAttributeChangedSignal("State"):Connect(function()
		if m:GetAttribute("State") == "Chase" and mine() then
			task.delay(1.1, stopScope)
		end
		promptOn()
	end)
	m:GetAttributeChangedSignal("Target"):Connect(promptOn)
	if prompt then
		prompt:GetPropertyChangedSignal("Enabled"):Connect(promptOn)
	end
	promptOn()
end
for _, m in CollectionService:GetTagged("PeekGus") do
	watchGus(m)
end
CollectionService:GetInstanceAddedSignal("PeekGus"):Connect(watchGus)

-- ===== The cookie scene: black bars, his grin, his line, one big Take button =====
local scene = Instance.new("ScreenGui")
scene.Name = "PeekScene"
scene.IgnoreGuiInset = true
scene.ResetOnSpawn = false
scene.DisplayOrder = 110
scene.Enabled = false
scene:SetAttribute("KeepInCutscene", true)
scene.Parent = playerGui
for _, y in { 0, 1 } do
	local b = Instance.new("Frame")
	b.AnchorPoint = Vector2.new(0, y)
	b.Position = UDim2.fromScale(0, y)
	b.Size = UDim2.new(1, 0, 0.12, 0)
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BorderSizePixel = 0
	b.Parent = scene
end
local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0.5, 1)
box.Position = UDim2.new(0.5, 0, 0.86, 0)
box.Size = UDim2.new(0.8, 0, 0.17, 0)
box.BackgroundColor3 = Color3.fromRGB(255, 250, 235)
box.Parent = scene
corner(box, 0.2)
stroke(box, 4, Color3.fromRGB(60, 40, 30))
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
says.Size = UDim2.fromScale(0.92, 0.52)
says.Font = Enum.Font.FredokaOne
says.TextScaled = true
says.TextXAlignment = Enum.TextXAlignment.Left
says.TextColor3 = Color3.fromRGB(40, 40, 60)
says.Parent = box
local take = Instance.new("TextButton") -- the one big button
take.AnchorPoint = Vector2.new(0.5, 1)
take.Size = UDim2.fromScale(0.26, 0.1)
take.Position = UDim2.fromScale(0.5, 0.67)
take.BackgroundColor3 = Color3.fromRGB(110, 210, 90)
take.Text = "🍪 Take"
take.Font = Enum.Font.FredokaOne
take.TextScaled = true
take.TextColor3 = Color3.new(1, 1, 1)
take.Visible = false
take.Parent = scene
corner(take, 0.3)
stroke(take, 4, Color3.fromRGB(40, 110, 40))
local takeScale = Instance.new("UIScale")
takeScale.Parent = take
local tpad = Instance.new("UIPadding")
tpad.PaddingTop = UDim.new(0.14, 0)
tpad.PaddingBottom = UDim.new(0.14, 0)
tpad.Parent = take
local skip = Instance.new("TextButton")
skip.AnchorPoint = Vector2.new(1, 0)
skip.Position = UDim2.new(1, -20, 0.02, 0)
skip.Size = UDim2.fromOffset(120, 44)
skip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
skip.Text = "Skip ⏩"
skip.Font = Enum.Font.FredokaOne
skip.TextScaled = true
skip.TextColor3 = INK
skip.Parent = scene
corner(skip, 0.4)

local sceneToken = 0
local sceneNpc: Instance? = nil
-- your own character, see-through on your screen only while the scene's camera stands where you are
local function ghost(on: boolean)
	local c = player.Character
	if not c then
		return
	end
	for _, p in c:GetDescendants() do
		if p:IsA("BasePart") or p:IsA("Decal") then
			p.LocalTransparencyModifier = if on then 1 else 0
		end
	end
end
local function endScene(token: number)
	if token ~= sceneToken then
		return
	end
	sceneToken += 1
	scene.Enabled = false
	take.Visible = false
	local cam = workspace.CurrentCamera
	cam.FieldOfView = 70
	cam.CFrame = oldCf
	cam.CameraType = Enum.CameraType.Custom
	ghost(false)
	showHud()
	controls(true)
end
skip.Activated:Connect(function()
	endScene(sceneToken)
end)
take.Activated:Connect(function()
	if not take.Visible or not sceneNpc then
		return
	end
	peek:FireServer("Take", sceneNpc)
	take.Visible = false
	says.Text = "🍪 Yum!"
	if GuiService.SelectedObject then
		GuiService.SelectedObject = nil
	end
	local token = sceneToken
	task.delay(1, endScene, token)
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
	sceneNpc = npc
	controls(false)
	hideHud()
	who.Text = tostring(name)
	says.Text = ""
	take.Visible = false
	scene.Enabled = true
	local cam = workspace.CurrentCamera
	oldCf = cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	-- your view of his face (from between you and him, so nothing is in the way), then a slow push in
	-- straight in front of his face (the server turns him to face you), head and shoulders in the shot
	local face = head.Position
	local look = Vector3.new(head.CFrame.LookVector.X, 0, head.CFrame.LookVector.Z)
	local toYou = Vector3.new(root.Position.X - face.X, 0, root.Position.Z - face.Z)
	local dir = if look.Magnitude > 0.1 then look.Unit elseif toYou.Magnitude > 0.1 then toYou.Unit else Vector3.zAxis
	local aim = face - Vector3.new(0, 0.6, 0)
	-- a clear line to his face: straight on if nothing's there, else swing round him (a tank wall, a roof post)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { npc, player.Character :: Instance }
	local best, bestRoom = dir, -1
	for _, turn in { 0, 35, -35, 70, -70, 110, -110 } do
		local d = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(dir)
		local hit = workspace:Raycast(face, d * 6.5, params)
		local room = if hit then hit.Distance else 6.5
		if room > bestRoom + 0.5 then
			best, bestRoom = d, room
		end
		if room >= 6.5 then
			break
		end
	end
	dir = best
	local far = math.clamp(bestRoom - 0.6, 2.2, 6)
	cam.CFrame = CFrame.lookAt(face + dir * far + Vector3.new(0, 0.3, 0), aim)
	TweenService:Create(cam, TweenInfo.new(6, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(face + dir * math.max(2, far - 1.4) + Vector3.new(0, 0.2, 0), aim) }):Play()
	ghost(true) -- you stand where the camera is: hide yourself (only on your screen) so he fills the shot
	-- the words appear a few at a time, then the big button pops up (and bounces now and then)
	local text = tostring(line)
	task.spawn(function()
		for i = 1, #text do
			if token ~= sceneToken then
				return
			end
			says.Text = string.sub(text, 1, i)
			task.wait(0.035)
		end
		if token ~= sceneToken then
			return
		end
		take.Visible = true
		takeScale.Scale = 0.2
		TweenService:Create(takeScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		while token == sceneToken and take.Visible do
			task.wait(1.2)
			if token == sceneToken and take.Visible then
				TweenService:Create(takeScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { Scale = 1.1 }):Play()
			end
		end
	end)
	task.delay(P.OfferSeconds - 1, endScene, token) -- not taken: he'll follow you with it
end)
