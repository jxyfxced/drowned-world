--!strict
-- Waking up on the raft (brother A 2026-12-10). Display only, this player's screen.
--  * Landing on the raft (leaving the Dock, after any movie): a first-person wake-up in one shot, no cuts (brother A:
--    "start on raft laying down, first person, opening eyes, sitting up while looking at hands, then locks on to a
--    bird and follows it, looks at the workbench and fire, and gets up; not too long but smooth"). About 9 seconds;
--    a tap or key skips it.
--  * After a respawn at sea: just the eyelids blinking open with a blur that clears.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BirdRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BirdRig"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer
player.CameraMaxZoomDistance = Config.CAMERA_VIEW.MaxZoom -- one zoom-out cap on every device (2026-12-12, was 200)

-- Empty hands until you wake up (brother A 2026-12-11: "make sure net or anything isn't in hand until you wake up"):
-- at the Dock, through the boat ride / movie / goals card, and while the eyes open, HudBus "Tool" stays nil, so the
-- net, axe and weapon scripts tell the server to take the thing out of your hand (the crew sees empty hands too).
-- A tool picked meanwhile (a number key, a script) is remembered and put back to nil. fillHands gives it back: the
-- run-start wake-up hands you the net as you grab it off the deck; a respawn blink gives back what you held.
local handsEmpty, savedTool = false, nil :: any
local function emptyHands()
	if not handsEmpty then
		handsEmpty = true
		savedTool = HudBus.GetState("Tool")
	end
	HudBus.SetState("Tool", nil)
end
local function fillHands(tool: any)
	if handsEmpty then
		handsEmpty = false
		if HudBus.GetState("Tool") == nil then
			HudBus.SetState("Tool", if tool ~= nil then tool else savedTool)
		end
	end
end
HudBus.StateChanged:Connect(function(key: string, value: any)
	if key == "Tool" and value ~= nil and handsEmpty then
		savedTool = value
		task.defer(function()
			if handsEmpty then
				HudBus.SetState("Tool", nil)
			end
		end)
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "WakeBlink"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None -- phones: cover the notch and rounded corners too (brother A 2026-12-10)
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

-- An eyelid: a black frame much wider than the screen with big round corners, so the opening between the two lids is
-- an eye shape. "open" 0 = shut (each lid covers half the screen), 1 = fully open (lids off screen).
local function lid(top: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = if top then "Top" else "Bottom"
	f.AnchorPoint = Vector2.new(0.5, if top then 1 else 0)
	f.Size = UDim2.fromScale(2.2, 0.8) -- wide enough for a phone held sideways
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	return f
end
local top, bottom = lid(true), lid(false)
local back = Instance.new("Frame") -- fills the corners the round lids leave while shut
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.new(0, 0, 0)
back.BorderSizePixel = 0
back.ZIndex = 0
back.Parent = gui

local function place(open: number): ({ Position: UDim2 }, { Position: UDim2 })
	-- shut: the lids meet a bit past the middle (they overlap); open: they leave the screen
	local gap = open * 0.55
	return { Position = UDim2.fromScale(0.5, 0.52 - gap) }, { Position = UDim2.fromScale(0.5, 0.48 + gap) }
end

local function to(open: number, seconds: number, style: Enum.EasingStyle?)
	local a, b = place(open)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(top, info, a):Play()
	local t = TweenService:Create(bottom, info, b)
	t:Play()
	t.Completed:Wait()
end

-- Coming round (fixes-9: "~6 s of black after the film"): while the raft and the wake-up get ready, the eyes keep
-- trying to open: a crack of soft, out-of-focus daylight flutters between the lids instead of plain black. Only a
-- blurry glow shows through (never the world: your body is already standing there).
local glow = Instance.new("Frame")
glow.Size = UDim2.fromScale(1, 1)
glow.BorderSizePixel = 0
glow.BackgroundColor3 = Color3.new(1, 1, 1)
glow.BackgroundTransparency = 1
glow.ZIndex = 0
glow.Parent = gui
local glowGrad = Instance.new("UIGradient")
glowGrad.Rotation = 90
glowGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 205, 235)), -- sky
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 236, 200)), -- the sun's haze
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 105, 70)), -- the deck
})
glowGrad.Parent = glow
local fluttering = false
local function stopFlutter()
	if not fluttering then
		return
	end
	fluttering = false
	glow.BackgroundTransparency = 1
	back.BackgroundTransparency = 0
	local a, b = place(0)
	top.Position, bottom.Position = a.Position, b.Position
end
local function startFlutter()
	if fluttering then
		return
	end
	fluttering = true
	gui.Enabled = true
	back.BackgroundTransparency = 1
	local F = Config.WAKE_FLUTTER
	local t0 = os.clock()
	task.spawn(function()
		while fluttering do
			local t = os.clock() - t0
			-- tries to open, then droops again; each try a little wider
			local try = math.max(0, math.sin(t * math.pi * 2 / F.Period)) ^ 2
			local open = math.min(F.Max, F.Crack + try * (F.Peek + t * F.Grow))
			local a, b = place(open)
			top.Position, bottom.Position = a.Position, b.Position
			glow.BackgroundTransparency = F.Haze - try * 0.25
			task.wait()
		end
	end)
end

local running = false
local function blink()
	stopFlutter()
	if running then
		return
	end
	running = true
	gui.Enabled = true
	back.BackgroundTransparency = 0
	local a, b = place(0)
	top.Position, bottom.Position = a.Position, b.Position
	local blur = Instance.new("BlurEffect")
	blur.Name = "WakeBlur"
	blur.Size = 24
	blur.Parent = Lighting
	-- brother A 2026-12-10 "a bit quicker but still smooth": ~1.6 s (was ~3.3 s), every move eased
	task.wait(0.25)
	back.BackgroundTransparency = 1
	to(0.35, 0.3) -- a sleepy peek
	task.wait(0.08)
	to(0.05, 0.12) -- blink
	TweenService:Create(blur, TweenInfo.new(0.8), { Size = 0 }):Play()
	to(0.7, 0.25)
	to(1.05, 0.35, Enum.EasingStyle.Quad) -- wide awake
	task.wait(0.25)
	blur:Destroy()
	gui.Enabled = false
	running = false
end


-- The first-person wake-up ---------------------------------------------------------------------------------------
local function ease(a: number, b: number, t: number): number
	local k = math.clamp((t - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end

local function myRaft(): Instance?
	local rafts = workspace:FindFirstChild("Rafts")
	if not rafts then
		return nil
	end
	local leaderId = player:GetAttribute("CrewLeaderId")
	return (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
end

-- A gull: the ready-made flapping bird (BirdRig), else the Studio AI gull meshes (Config.BIRD_LOOKS.Gull), else plain parts.
type Gull = { model: Model, body: BasePart, wings: { BasePart }, hinge: { CFrame }, off: { CFrame }, rig: BirdRig.Rig? }
local function makeGull(parent: Instance): Gull
	local m = Instance.new("Model")
	m.Name = "WakeGull"
	local function part(size: Vector3, color: Color3): BasePart
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Parent = m
		return p
	end
	-- the ready-made bird whose own wings flap (shared/BirdRig), like the sky gulls
	local rig = BirdRig.Build("Gull")
	if rig then
		rig.model.Name = "WakeGull"
		rig.model.Parent = parent
		return { model = rig.model, body = rig.body, wings = {}, hinge = {}, off = {}, rig = rig } :: any
	end
	local look = (Config :: any).BIRD_LOOKS and (Config :: any).BIRD_LOOKS.Gull
	if look then
		local ok, built = pcall(function()
			local function mesh(info: any): MeshPart
				local p = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. info[1]), { CollisionFidelity = Enum.CollisionFidelity.Box })
				p.TextureContent = Content.fromUri("rbxassetid://" .. info[2])
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Size = info[3] * look.Scale
				p.Parent = m
				return p
			end
			local body = mesh(look.Body)
			local wings, hinge, off = {}, {}, {}
			for i, info in { look.L, look.R } do
				local w = mesh(info)
				local o = info[4] * look.Scale
				local sideSign = if i == 1 then -1 else 1
				local h = Vector3.new(o.X - sideSign * w.Size.X / 2, o.Y - w.Size.Y / 2, o.Z)
				table.insert(wings, w)
				table.insert(hinge, CFrame.new(h))
				table.insert(off, CFrame.new(o - h))
			end
			return { model = m, body = body, wings = wings, hinge = hinge, off = off, mesh = true }
		end)
		if ok and built then
			m.Parent = parent
			return built :: any
		end
		m:ClearAllChildren()
	end
	local body = part(Vector3.new(1.1, 1, 2.8), Color3.fromRGB(248, 248, 244))
	local w1 = part(Vector3.new(4.6, 0.2, 1.3), Color3.fromRGB(205, 210, 218))
	local w2 = part(Vector3.new(4.6, 0.2, 1.3), Color3.fromRGB(205, 210, 218))
	m.Parent = parent
	return {
		model = m,
		body = body,
		wings = { w1, w2 },
		hinge = { CFrame.new(-0.4, 0.2, 0), CFrame.new(0.4, 0.2, 0) },
		off = { CFrame.new(-2.3, 0, 0), CFrame.new(2.3, 0, 0) },
	}
end

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end
local function along(pts: { Vector3 }, u: number): Vector3
	local n = #pts - 1
	local x = math.clamp(u, 0, 0.9999) * n
	local i = math.floor(x) + 1
	local f = x - (i - 1)
	return catmull(pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(#pts, i + 2)], f)
end

-- A copy of your own forearms and hands, held in front of the camera (the real body is hidden while the camera is
-- in your head).
type Arm = { hand: BasePart, lower: BasePart?, side: number }
local function makeArms(char: Model, parent: Instance): { Arm }
	-- Your own arms (brother A 2026-12-10: "the literal arms / hands the character playing has"): a copy of your whole
	-- avatar with its Humanoid, shirt and skin colours, so the sleeves and skin look exactly like yours; only the arms show.
	local was = char.Archivable
	char.Archivable = true
	local ok, body = pcall(function()
		return char:Clone()
	end)
	char.Archivable = was
	if not ok or not body then
		return {}
	end
	local keepParts = { LeftHand = true, RightHand = true, LeftLowerArm = true, RightLowerArm = true, ["Left Arm"] = true, ["Right Arm"] = true }
	body.Name = "WakeBody"
	local held = body:FindFirstChild("HeldTool") -- the net / weapon in your hand stays out of the shot (brother A 2026-12-11)
	if held then
		held:Destroy()
	end
	for _, d in body:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Accessory")
			or d:IsA("ForceField") or d:IsA("Sound") or d:IsA("BillboardGui")
			or (d:IsA("Decal") and d.Parent and not keepParts[d.Parent.Name]) then -- pictures show even on a see-through part
			d:Destroy()
		end
	end
	local hum = body:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local keep = keepParts
	for _, p in body:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.LocalTransparencyModifier = 0
			p.Transparency = if keep[p.Name] then 0 else 1
		end
	end
	body.Parent = parent
	local arms = {}
	for _, sideName in { "Left", "Right" } do
		local hand = body:FindFirstChild(sideName .. "Hand") or body:FindFirstChild(sideName .. " Arm")
		local lower = body:FindFirstChild(sideName .. "LowerArm")
		if hand and hand:IsA("BasePart") then
			table.insert(arms, {
				hand = hand,
				lower = if lower and lower:IsA("BasePart") then lower else nil,
				side = if sideName == "Left" then -1 else 1,
			})
		end
	end
	return arms
end

local function placeArms(arms: { Arm }, cam: CFrame, raise: number, roll: number)
	for _, a in arms do
		local s = a.side
		local shown = Vector3.new(0.38 * s, -0.3, -1.9)
		local hidden = Vector3.new(0.55 * s, -2.4, -1.0)
		local handPos = cam:PointToWorldSpace(hidden:Lerp(shown, raise))
		local elbowPos = cam:PointToWorldSpace(Vector3.new(0.95 * s, -1.9, -0.7))
		local up = (elbowPos - handPos).Unit
		local right = cam.RightVector
		local x = (right - up * right:Dot(up)).Unit
		local frame = CFrame.fromMatrix(handPos, x, up) * CFrame.Angles(0, roll * s, 0)
		a.hand.CFrame = frame
		if a.lower then
			a.lower.CFrame = frame * CFrame.new(0, a.hand.Size.Y / 2 + a.lower.Size.Y / 2 - 0.15, 0)
		elseif a.hand.Size.Y > 1.5 then -- an R6 arm is one long part
			a.hand.CFrame = frame * CFrame.new(0, a.hand.Size.Y / 2 - 0.4, 0)
		end
	end
end

-- The throw net lying on the deck beside you: uses the real 3D Blender PBR Net mesh when loaded.
local function makeNet(parent: Instance): BasePart
	local heldPbr = ReplicatedStorage:FindFirstChild("HeldPbr")
	local realNet = heldPbr and heldPbr:FindFirstChild("Net")
	if realNet and realNet:IsA("BasePart") then
		local n = realNet:Clone()
		n.Name = "WakeNet"
		n.Size = realNet.Size * 1.35
		n.Anchored, n.CanCollide, n.CanQuery, n.CanTouch, n.CastShadow = true, false, false, false, false
		n.Parent = parent
		return n
	end
	local p = Instance.new("Part")
	p.Name = "WakeNet"
	p.Size = Vector3.new(0.35, 2, 1.3)
	p.Color = Color3.fromRGB(225, 205, 160)
	p.Material = Enum.Material.Fabric
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local t = Instance.new("Texture")
		t.Texture = "rbxassetid://13537433913"
		t.Face = face
		t.StudsPerTileU, t.StudsPerTileV = 1.3, 1.3
		t.Color3 = Color3.fromRGB(90, 70, 40)
		t.Parent = p
	end
	local float = Instance.new("Part")
	float.Name = "Float"
	float.Shape = Enum.PartType.Cylinder
	float.Size = Vector3.new(0.5, 0.45, 0.45)
	float.Color = Color3.fromRGB(235, 95, 60)
	float.Material = Enum.Material.SmoothPlastic
	float.Anchored, float.CanCollide, float.CanQuery, float.CanTouch, float.CastShadow = false, false, false, false, false
	float.Massless = true
	float.CFrame = p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = p, float
	w.C0 = CFrame.new(0, -p.Size.Y / 2, 0)
	w.Parent = float
	float.Parent = p
	p.Parent = parent
	return p
end

-- The right hand reaching down to the net on the deck (reach 0..1), lifting it up in front of you (lift 0..1) and
-- going down out of sight as you stand (drop 0..1). The arm hangs from an elbow below the camera like placeArms.
local function placeReach(a: Arm, cam: CFrame, ground: Vector3, reach: number, lift: number, drop: number)
	local hidden = cam:PointToWorldSpace(Vector3.new(0.55, -2.4, -1.0))
	local held = cam:PointToWorldSpace(Vector3.new(0.45, -0.75, -1.8))
	local handPos = hidden:Lerp(ground + Vector3.yAxis * 0.45, reach):Lerp(held, lift):Lerp(hidden, drop)
	local elbowPos = cam:PointToWorldSpace(Vector3.new(0.95, -1.9, -0.7))
	local d = elbowPos - handPos
	local up = if d.Magnitude > 0.01 then d.Unit else cam.UpVector
	local right = cam.RightVector
	local x = right - up * right:Dot(up)
	x = if x.Magnitude > 0.01 then x.Unit else cam.LookVector
	local frame = CFrame.fromMatrix(handPos, x, up)
	a.hand.CFrame = frame
	if a.lower then
		a.lower.CFrame = frame * CFrame.new(0, a.hand.Size.Y / 2 + a.lower.Size.Y / 2 - 0.15, 0)
	elseif a.hand.Size.Y > 1.5 then
		a.hand.CFrame = frame * CFrame.new(0, a.hand.Size.Y / 2 - 0.4, 0)
	end
end

local sceneRunning = false
local function wakeScene(): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local raft = myRaft()
	if sceneRunning or not (char and root and hum and raft) then
		return false
	end
	-- wait until we are standing on our raft (the boat ride puts us there)
	for _ = 1, 50 do
		if (root.Position - (raft :: any):GetPivot().Position).Magnitude < 70 then
			break
		end
		task.wait(0.1)
	end
	local bench = raft:FindFirstChild("Workbench", true) :: BasePart?
	local fire = raft:FindFirstChild("FireCore", true) :: BasePart?
	if not (bench and fire and bench:IsA("BasePart") and fire:IsA("BasePart")) then
		return false
	end
	sceneRunning = true
	stopFlutter()

	local cam = workspace.CurrentCamera
	local S = root.Position
	local deckY = S.Y - hum.HipHeight - root.Size.Y / 2
	local W, C = bench.Position, fire.Position
	local M = (W + C) / 2
	local flat = Vector3.new(M.X - S.X, 0, M.Z - S.Z)
	local F = if flat.Magnitude > 1 then flat.Unit else Vector3.new(0, 0, -1)
	local side = F:Cross(Vector3.yAxis).Unit
	local UP = Vector3.yAxis

	local lying = Vector3.new(S.X, deckY + 0.75, S.Z) - F * 1.6
	local sitting = Vector3.new(S.X, deckY + 2.6, S.Z) - F * 0.5
	local standing = Vector3.new(S.X, S.Y + 1.5, S.Z)
	local birdPts = {
		M - side * 46 + UP * 13 + F * 6,
		M - side * 20 + UP * 8 + F * 5,
		W + Vector3.new(W.X - S.X, 0, W.Z - S.Z).Unit * 5 + UP * 6, -- past the bench, a little beyond it (never overhead)
		C + Vector3.new(C.X - S.X, 0, C.Z - S.Z).Unit * 5 + UP * 5.5,
		C + side * 20 + F * 16 + UP * 14,
		C + side * 52 + F * 40 + UP * 30,
	}

	-- set up: hold the body still facing the bench and fire, hide it and the HUD, own the camera
	root.Anchored = true
	root.CFrame = CFrame.lookAt(S, S + F)
	player:SetAttribute("InCutscene", "Wake")
	local hiddenGuis = {}
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g ~= gui and g:GetAttribute("KeepInCutscene") ~= true then
			g.Enabled = false
			table.insert(hiddenGuis, g)
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "WakeScene"
	folder.Parent = workspace
	local arms = makeArms(char, folder)
	local gull = makeGull(folder)
	-- the throw net on the deck beside you, in reach of your right hand: you look down and pick it up before you stand
	local netGround = Vector3.new(S.X, deckY, S.Z) + F * 1.25 + side * 0.85
	local net = makeNet(folder)
	local netFlat = CFrame.fromMatrix(netGround + UP * 0.18, UP, F)
	net.CFrame = netFlat
	local grabbed = false
	-- the real body wakes up too, so crewmates see you lie there, sit up and get up (brother A 2026-12-10)
	local animator = hum:FindFirstChildOfClass("Animator")
	local lie: AnimationTrack?, rise: AnimationTrack? = nil, nil
	if animator then
		local function track(id: string): AnimationTrack
			local a = Instance.new("Animation")
			a.AnimationId = id
			local tr = animator:LoadAnimation(a)
			tr.Priority = Enum.AnimationPriority.Action4
			tr.Looped = false
			return tr
		end
		lie, rise = track(Config.WAKE_ANIMS.Lie), track(Config.WAKE_ANIMS.Rise)
		;(lie :: AnimationTrack):Play(0, 1, 0.4)
	end
	local riseStarted, riseSpeed = false, -1
	local oldType, oldFov = cam.CameraType, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 70

	-- eyes: black, a sleepy peek, a blink, then wide open; a blur that clears
	gui.Enabled = true
	back.BackgroundTransparency = 0
	local a0, b0 = place(0)
	top.Position, bottom.Position = a0.Position, b0.Position
	local blur = Instance.new("BlurEffect")
	blur.Name = "WakeBlur"
	blur.Size = 22
	blur.Parent = Lighting
	local skipped = false
	task.spawn(function()
		task.wait(0.2)
		back.BackgroundTransparency = 1
		for _, step in { { 0.4, 0.25 }, { 0.05, 0.1 }, { 0.75, 0.22 }, { 1.05, 0.33 } } do -- quicker, still eased
			if skipped then
				return
			end
			if step[1] == 0.75 then
				TweenService:Create(blur, TweenInfo.new(1.1), { Size = 0 }):Play()
			end
			to(step[1], step[2])
		end
		gui.Enabled = false
	end)

	-- waking sounds: a yawn as the eyes open, a grunt to sit up, a breath out, a grunt to stand
	for _, cue in { { 0.8, "Yawn", 1 }, { 1.55, "Grunt", 0.85 }, { 3.3, "Exhale", 1 }, { 7.05, "Grunt", 0.78 } } do
		task.delay(cue[1], function()
			if not skipped then
				Audio.Play(cue[2], nil, cue[3])
			end
		end)
	end

	local T_END = 9
	local t = 0
	local dir = (UP + F * 0.35).Unit
	-- Only a Skip button skips (brother A 2026-12-10: "basically skipped waking up scene"): any key or touch used to
	-- end it, so pressing W or touching the phone's joystick at the start threw it away.
	local skipGui = Instance.new("ScreenGui")
	skipGui.Name = "WakeSkip"
	skipGui.IgnoreGuiInset = true
	skipGui.DisplayOrder = 52
	skipGui.ResetOnSpawn = false
	local skipBtn = Instance.new("TextButton")
	skipBtn.AnchorPoint = Vector2.new(1, 1)
	skipBtn.Position = UDim2.new(1, -18, 1, -18)
	skipBtn.Size = UDim2.fromOffset(120, 46)
	skipBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	skipBtn.BackgroundTransparency = 0.35
	skipBtn.TextColor3 = Color3.new(1, 1, 1)
	skipBtn.Font = Enum.Font.FredokaOne
	skipBtn.TextSize = 24
	skipBtn.Text = "Skip ⏩"
	skipBtn.Visible = false
	skipBtn.Parent = skipGui
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 12)
	sc.Parent = skipBtn
	skipGui.Parent = player.PlayerGui
	task.delay(1.2, function()
		skipBtn.Visible = true
	end)
	skipBtn.Activated:Connect(function()
		skipped = true
		skipBtn.Visible = false
	end)
	local skipConn = UserInputService.InputBegan:Connect(function(input)
		if t > 1.2 and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return) then
			skipped = true
		end
	end)
	local done = Instance.new("BindableEvent")
	-- A real movie (a boss, the aliens) can start while you are still waking up: the wake ends at once and leaves the
	-- camera and the screens to it (it was clearing InCutscene and putting the HUD back in the middle of the boss intro).
	local takenOver = false
	local movieConn = player:GetAttributeChangedSignal("InCutscene"):Connect(function()
		local now = player:GetAttribute("InCutscene")
		if now ~= nil and now ~= "Wake" and not takenOver then
			takenOver = true
			done:Fire()
		end
	end)
	local handoffFrom: CFrame? = nil
	RunService:BindToRenderStep("WakeScene", Enum.RenderPriority.Camera.Value + 1, function(dt)
		t += dt
		if skipped and t < 8.1 then
			t = 8.1
			local a1, b1 = place(1.05)
			top.Position, bottom.Position = a1.Position, b1.Position
			gui.Enabled = false
			-- a skip that feels good: a whoosh, a flash, a quick zoom punch and a blur that snaps clear
			Audio.Play("Whoosh")
			local flash = Instance.new("ColorCorrectionEffect")
			flash.Name = "SkipFlash"
			flash.Brightness = 0.3
			flash.Parent = Lighting
			TweenService:Create(flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
			task.delay(0.5, function()
				flash:Destroy()
			end)
			blur.Size = 14
			TweenService:Create(blur, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Size = 0 }):Play()
			cam.FieldOfView = 84
			TweenService:Create(cam, TweenInfo.new(0.55, Enum.EasingStyle.Back), { FieldOfView = 70 }):Play()
			if lie and rise then
				lie:Stop(0.15)
				if not riseStarted then
					riseStarted = true
					rise:Play(0.15)
				end
				rise.TimePosition = 4.8
			end
		end
		-- the body's pose (everyone sees it): Lie until 1.5 s, then Rise, its speed stretched to the camera's beats
		-- (sits up 1.5-3.0, sits 3.0-7.0, stands up 7.0-8.1)
		if lie and rise then
			if t >= 1.5 and not riseStarted then
				riseStarted = true
				rise:Play(0.8, 1, 1.07)
				lie:Stop(0.8)
			end
			local speed = if t < 3.0 then 1.07 elseif t < 7.0 then 0.45 elseif t < 8.1 then 1.36 else 1
			if riseStarted and speed ~= riseSpeed then
				riseSpeed = speed
				rise:AdjustSpeed(speed)
			end
		end
		-- hide the body from this player's own eyes while the camera is in the head, then fade it in as the camera
		-- glides out behind you (8.1-8.9 s). It used to stay hidden until the very end and pop in at full size.
		local hide = 1 - ease(8.25, 8.8, t)
		local low = math.huge
		for _, d in char:GetDescendants() do
			if d:IsA("Decal") then -- Decal and Texture: the net's mesh pattern showed over the camera (brother A 2026-12-11)
				d.LocalTransparencyModifier = hide
			elseif d:IsA("BasePart") then
				d.LocalTransparencyModifier = hide
				if d.Parent == char and d ~= root then
					local cf, sz = d.CFrame, d.Size
					local half = (math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z) / 2
					low = math.min(low, d.Position.Y - half)
				end
			end
		end
		if lie and low < math.huge then
			root.CFrame -= UP * (low - deckY) * math.min(1, dt * 10)
		end
		-- where the head is: lying, sitting up (1.5-3.0 s), standing up (7.0-8.1 s), with a slow breath
		local sitK, standK = ease(1.5, 3.0, t), ease(7.0, 8.1, t)
		local pos = lying:Lerp(sitting, sitK):Lerp(standing, standK)
		pos += UP * math.sin(t * 1.8) * 0.05 * (1 - ease(6.5, 7.5, t))
		-- a body moves in arcs: the head swings forward while sitting up, dips forward before standing
		pos += F * math.sin(math.pi * sitK) * 0.45 + F * math.sin(math.pi * standK) * 0.6 - UP * math.sin(math.pi * standK) * 0.25
		-- what the eyes want: the sky, then the hands, then the gull, then the fire, then straight ahead
		local handsDir = (F * 0.85 - UP * 0.6).Unit
		local want = (UP + F * 0.35).Unit:Lerp(handsDir, ease(1.6, 3.0, t))
		local u = math.clamp((t - 4.2) / 3.4, 0, 1)
		local birdPos = along(birdPts, u)
		want = want:Lerp((birdPos - pos).Unit, ease(4.3, 4.9, t))
		want = want:Lerp((C - pos).Unit, ease(5.9, 6.4, t))
		want = want:Lerp((netGround - pos).Unit, ease(6.4, 6.85, t)) -- down at the net
		want = want:Lerp((F - UP * 0.08).Unit, ease(7.2, 7.9, t))
		want = want.Unit
		if t > 4 and want.Y > 0.45 then -- following the gull: never crane the neck straight up
			local flatW = Vector3.new(want.X, 0, want.Z)
			flatW = if flatW.Magnitude > 0.01 then flatW.Unit else F
			want = (flatW * 0.89 + UP * 0.45).Unit
		end
		dir = dir:Lerp(want, 1 - math.exp(-6 * dt)).Unit
		local upHint = UP:Lerp(-F, math.clamp(dir.Y, 0, 1) ^ 3)
		local camCf = CFrame.lookAt(pos, pos + dir, upHint)
		-- the head tips while pushing up, a groggy sway after, a small lurch when getting up
		local roll = math.sin(math.pi * sitK) * 0.14 + math.sin(t * 1.3) * 0.035 * ease(3.0, 3.4, t) * (1 - ease(6.4, 7.0, t))
			- math.sin(math.pi * standK) * 0.08
		local nod = math.sin(math.pi * sitK) * 0.1 + math.sin(math.pi * standK) * 0.12
		camCf *= CFrame.Angles(-nod, 0, roll)
		-- after standing: glide back to the normal camera behind you, then hand over
		if t >= 8.1 then
			handoffFrom = handoffFrom or camCf
			local head = standing
			local behind = CFrame.lookAt(head - F * 17 + UP * 6, head + F * 2) -- the game's farther start view
			camCf = (handoffFrom :: CFrame):Lerp(behind, ease(8.1, 8.9, t))
		end
		cam.CFrame = camCf
		-- hands come up, turn over (palms up), go down
		local raise = ease(2.6, 3.3, t) * (1 - ease(4.3, 4.9, t))
		placeArms(arms, camCf, raise, ease(3.4, 4.2, t) * math.rad(150))
		-- then the right hand reaches down for the net (6.5-7.0), lifts it (7.0-7.45) and goes down as you stand
		local reach, lift, drop = ease(6.5, 7.0, t), ease(7.0, 7.45, t), ease(7.55, 8.0, t)
		local reaching = reach > 0.01 and drop < 0.99
		for _, a in arms do
			local shown = raise > 0.01
			if a.side == 1 and reaching then
				placeReach(a, camCf, netGround, reach, lift, drop)
				shown = true
			end
			a.hand.Transparency = if shown then 0 else 1
			if a.lower then
				a.lower.Transparency = a.hand.Transparency
			end
		end
		if t >= 7.0 and not grabbed then
			-- got it: the real net goes into your hand now (the server puts it there for everyone), well before the
			-- camera leaves your head, so it is already in your hand when your body fades in
			grabbed = true
			Audio.Play("Pickup")
			fillHands("Hook")
		end
		if reach >= 1 then
			local hand = nil :: BasePart?
			for _, a in arms do
				if a.side == 1 then
					hand = a.hand
				end
			end
			local handPos = if hand then hand.Position else netGround
			local flatF = Vector3.new(camCf.LookVector.X, 0, camCf.LookVector.Z)
			flatF = if flatF.Magnitude > 0.01 then flatF.Unit else F
			local hang = CFrame.fromMatrix(handPos - UP * (net.Size.Y / 2 - 0.25), flatF, UP)
			net.CFrame = netFlat:Lerp(hang, math.clamp(lift * 2.5, 0, 1))
		end
		net.Transparency = if drop >= 0.99 then 1 else 0 -- gone with the hand, out of sight below the camera
		for _, d in net:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.Transparency = net.Transparency
			end
		end
		-- the gull: glides along its path, flapping, facing where it flies
		local ahead = along(birdPts, math.min(1, u + 0.02))
		local face = if (ahead - birdPos).Magnitude > 0.01 then CFrame.lookAt(birdPos, ahead) else CFrame.new(birdPos)
		local bank = CFrame.Angles(0, 0, math.sin(t * 1.3) * 0.25)
		local bodyCf = face * bank * (if (gull :: any).mesh and not (Config :: any).BIRD_LOOKS.Gull.BeakForward then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
		if gull.rig then
			BirdRig.Pose(gull.rig, math.sin(t * 9) * 0.8)
		end
		gull.body.CFrame = bodyCf
		local flap = math.sin(t * 9) * 0.6
		for i, w in gull.wings do
			local sgn = if i == 1 then -1 else 1
			w.CFrame = bodyCf * gull.hinge[i] * CFrame.Angles(0, 0, sgn * flap) * gull.off[i]
		end
		gull.model.Parent = if t > 4.0 and t < 7.8 then folder else nil
		if t >= T_END then
			done:Fire()
		end
	end)
	done.Event:Wait()
	movieConn:Disconnect()
	RunService:UnbindFromRenderStep("WakeScene")
	if lie and rise then
		lie:Stop(0.3)
		rise:Stop(0.5)
	end
	root.CFrame = CFrame.lookAt(S, S + F)
	skipConn:Disconnect()
	skipGui:Destroy()
	folder:Destroy()
	blur:Destroy()
	gui.Enabled = false
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
	root.Anchored = false
	if takenOver then
		-- the movie owns the camera and InCutscene now; our hidden screens come back when it ends
		sceneRunning = false
		task.spawn(function()
			while player:GetAttribute("InCutscene") ~= nil do
				player:GetAttributeChangedSignal("InCutscene"):Wait()
			end
			for _, g in hiddenGuis do
				if g.Parent then
					g.Enabled = true
				end
			end
		end)
		return true
	end
	cam.FieldOfView = oldFov
	cam.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	-- start zoomed out like the end of the glide (brother A 2026-12-10 "better zoom out"): push the zoom out once
	local minZoom = player.CameraMinZoomDistance
	player.CameraMinZoomDistance = math.max(minZoom, 18)
	task.delay(0.2, function()
		player.CameraMinZoomDistance = minZoom
	end)
	for _, g in hiddenGuis do
		g.Enabled = true
	end
	player:SetAttribute("InCutscene", nil)
	sceneRunning = false
	return true
end

-- A dark cover from the moment you leave the Dock (or respawn at sea) until the eyes open, so nobody sees their
-- character already standing on the raft first (brother A 2026-12-10). Off while a movie plays (it has its own picture).
local coverOn = false
local function showCover()
	if running or sceneRunning then
		return
	end
	gui.Enabled = coverOn and player:GetAttribute("InCutscene") == nil
	back.BackgroundTransparency = 0
	local a, b = place(0)
	top.Position, bottom.Position = a.Position, b.Position
end

-- Wait out any movie, then blink once the character is standing on the raft.
local function wakeSoon(scene: boolean?)
	coverOn = true
	emptyHands()
	showCover()
	local doneBefore = player:GetAttribute("IntroDone")
	local leftAt = os.clock()
	task.spawn(function()
		for _ = 1, 4 do -- a movie may start a moment after the boat leaves
			task.wait(0.25)
			showCover()
		end
		for _ = 1, 240 do
			showCover()
			if player:GetAttribute("InCutscene") == nil then
				break
			end
			task.wait(0.25)
		end
		-- The black "Survive 100 days" card comes first, then you wake up (brother A 2026-12-10).
		task.wait(0.3)
		local goals = player:WaitForChild("PlayerGui"):FindFirstChild("IntroGoals")
		local goalsBack = goals and goals:FindFirstChild("Back")
		for _ = 1, 80 do
			if not (goalsBack and goalsBack:GetAttribute("Open")) then
				break
			end
			showCover()
			task.wait(0.25)
		end
		-- the start-of-run card comes before the film now (IntroGoals, Config.INTRO_CARD): the film starts as the card
		-- goes, so wait it out again before waking up
		for _ = 1, 480 do
			showCover()
			if player:GetAttribute("InCutscene") == nil then
				break
			end
			task.wait(0.25)
		end
		-- The run-start film can begin many seconds after you leave the Dock (the server gathers the crew, waits for the
		-- raft, then the card): the checks above saw "no film yet" and woke you up before it, or in the middle of it
		-- (boss 2026-12-14). While the server says a film is coming (FilmDue, StoryService) or one is playing, stay
		-- black and wake only when it ends (IntroDone); never longer than the server's own waits allow.
		if scene then
			local limit = Config.STORY_INTRO_GATHER + Config.STORY_INTRO_WAIT + Config.INTRO_CARD.Seconds + 8
			local started = false
			while player:GetAttribute("IntroDone") == doneBefore and player:GetAttribute("InLobby") ~= true do
				local playing = player:GetAttribute("InCutscene") ~= nil
				started = started or playing
				if not playing then
					local due = player:GetAttribute("FilmDue") == true
					if (started and not due) or (not due and os.clock() - leftAt > 2) or os.clock() - leftAt > limit then
						break
					end
				end
				showCover()
				task.wait(0.25)
			end
		end
		if player:GetAttribute("InLobby") ~= true then
			if scene then
				startFlutter() -- the film is over: come round while the wake-up gets ready
			end
			if not (scene and wakeScene()) then
				blink()
			end
			-- awake: the run start always hands you the net (the scene already did as you grabbed it); a respawn
			-- gives back what you held
			-- (another wake-up still playing: wait for it, or a respawn mid-scene after the grab left the hands empty
			-- for good; fillHands does nothing if that scene already handed the net over)
			while sceneRunning do
				task.wait(0.1)
			end
			if player:GetAttribute("InLobby") ~= true then
				fillHands(if scene then "Hook" else nil)
			end
		end
		stopFlutter()
		coverOn = false
		if not (running or sceneRunning) then
			gui.Enabled = false
		end
	end)
end

local wasInLobby = player:GetAttribute("InLobby") == true
if wasInLobby then
	emptyHands() -- nothing in your hands at the Dock: you pick up the net when you wake on the raft
end
player:GetAttributeChangedSignal("InLobby"):Connect(function()
	local now = player:GetAttribute("InLobby") == true
	if wasInLobby and not now then
		wakeSoon(true)
	elseif now then
		emptyHands()
	end
	wasInLobby = now
end)
player.CharacterAdded:Connect(function()
	-- a respawn at sea is waking up again (not the first spawn on the Dock)
	if player:GetAttribute("InLobby") ~= true and player:GetAttribute("DataLoaded") == true then
		wakeSoon()
	end
end)
