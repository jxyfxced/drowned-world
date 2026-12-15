--!strict
-- Looking through the water tower binoculars (ExploreService "Scope"), and Old Gus's easter egg (PeekService,
-- Config.PEEK, docs/story.md "Old Gus").
--  * Scope: a quick black blink and the view cuts straight through them, from your own eyes, facing out (boss
--    2026-12-14); your character lifts them to the eyes with both hands (arms up, a little pair in the hands,
--    BINO.RaiseSeconds), which other players see, with a lens glint while you look. No note or HUD over the lens: two round lenses with black all around, the
--    normal HUD hidden. Like shift lock: look anywhere, your body turns with the view (boss 2026-12-14 "I can't look
--    around ... some type of shift lock"). Turning slows as you zoom in; the view sways a little with your breathing.
--    Look:  PC mouse (locked in the middle, no click needed) | controller either stick | phone drag.
--    Zoom:  PC wheel or + / -  | controller RT / RB in, LT / LB out | phone pinch or the + / − buttons.
--    Close: PC E, Q, Backspace (Esc too if Roblox passes it) | controller B | phone the big ✖. Walking away too.
--    Every one of those keys is bound at high priority and sunk while you look (ContextActionService), so the tool
--    bar, the controller's Use / Drop and the prompts never fire under the lens (brother A 2026-12-11: "you
--    can't look around on controller or PC", "you cannot zoom in or exit out"). Closing lowers the binoculars again.
--    Button pictures, not words: B / RT / LT from Roblox's own controller art, a key cap on PC.
--  * Zoom to x10 or closer (PEEK.StareZoom) with Old Gus anywhere in the lens: the lens locks onto him for StareSeconds (2 s), then the server is asked ("Stare") and plays the
--    rest (he looks around, turns, his head locks on to you, red eyes, then he runs). Once he runs, the view closes.
--    He lives off to the EAST of the tower (PeekService, Config.PEEK.HomeBearing): you have to turn to find him.
--  * "Caught": a short scene: black bars, the camera on his grin, his line, one big "🍪 Take" button. Take it and he
--    goes home; don't, and he follows you around offering it (his "Take 🍪" prompt only shows for you).
-- Remotes.Explore server -> client ("Scope", eye, lookDir, bino); client -> server ("ScopeEnd"); Remotes.Peek client -> server ("Stare", npc) |
-- ("Take", npc); server -> client ("Caught", npc, line, name).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local JointUtil = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JointUtil"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Voice = require(script.Parent:WaitForChild("Voice")) -- Old Gus says his line out loud

local P = Config.PEEK
local B = Config.BINO
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local explore = remotes:WaitForChild("Explore") :: RemoteEvent
local peek = remotes:WaitForChild("Peek") :: RemoteEvent

local INK = Color3.fromRGB(40, 50, 90)

local function controls(on: boolean)
	local playerScripts = player:FindFirstChild("PlayerScripts")
	local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
	if not playerModule or not playerModule:IsA("ModuleScript") then
		return
	end
	local ok, err = pcall(function()
		local c = require(playerModule):GetControls()
		if on then
			c:Enable()
		else
			c:Disable()
		end
	end)
	if not ok then
		warn("[Binoculars] could not toggle movement controls:", err)
	end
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
local KEEP = { Binoculars = true, PeekScene = true } -- (no ExploreNote: no note over the lens)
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
-- Two round lenses, joined: the black narrows in at the top and bottom middle (a binocular shape), and nothing is drawn
-- across the view itself (brother A: "no lines in middle of binoculars view"). Just a faint glint of glass on each.
for _, y in { 0, 1 } do
	local notch = Instance.new("Frame")
	notch.AnchorPoint = Vector2.new(0.5, 0.5)
	notch.Position = UDim2.fromScale(0.5, y)
	notch.Size = UDim2.fromScale(0.16, 0.26)
	notch.BackgroundColor3 = Color3.new(0, 0, 0)
	notch.BorderSizePixel = 0
	notch.Parent = lens
	corner(notch, 0.5)
end
for _, x in { 0.2, 0.62 } do
	local glint = Instance.new("Frame")
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(x, 0.18)
	glint.Size = UDim2.fromScale(0.1, 0.05)
	glint.Rotation = -32
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BackgroundTransparency = 0.85
	glint.Parent = lens
	corner(glint, 0.5)
end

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
-- ✖ sits below Roblox's own top bar (at the very top its buttons took the tap) and is big enough for small thumbs.
local closeB = button("✖", UDim2.new(1, -70, 0, 128), 88)
local plusB = button("+", UDim2.new(1, -70, 0.5, -88), 76)
local minusB = button("−", UDim2.new(1, -70, 0.5, 88), 76)
for _, b in { closeB, plusB, minusB } do
	b.Selectable = false -- the controller has its own buttons here; nothing to pick with the D-pad
end

-- Which button does it on what's in your hands: a controller picture (Roblox's own Xbox / PlayStation art) or a PC key
-- cap, to the left of each round button. Phones just tap the round buttons, so no badge.
type Badge = { img: ImageLabel, cap: TextLabel }
local function badge(b: GuiObject): Badge
	local img = Instance.new("ImageLabel")
	img.AnchorPoint = Vector2.new(1, 0.5)
	img.Position = UDim2.new(0, -8, 0.5, 0)
	img.Size = UDim2.fromOffset(48, 48)
	img.BackgroundTransparency = 1
	img.ZIndex = 4
	img.Parent = b
	local cap = Instance.new("TextLabel")
	cap.AnchorPoint = Vector2.new(1, 0.5)
	cap.Position = UDim2.new(0, -8, 0.5, 0)
	cap.Size = UDim2.fromOffset(44, 44)
	cap.BackgroundColor3 = Color3.fromRGB(245, 245, 250)
	cap.Font = Enum.Font.FredokaOne
	cap.TextScaled = true
	cap.TextColor3 = INK
	cap.ZIndex = 4
	cap.Parent = b
	corner(cap, 0.2)
	stroke(cap, 2, INK, 0.2)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.15, 0)
	pad.PaddingBottom = UDim.new(0.15, 0)
	pad.Parent = cap
	return { img = img, cap = cap }
end
local closeBadge = badge(closeB)
local plusBadge = badge(plusB)
local minusBadge = badge(minusB)

local zoomLabel = Instance.new("TextLabel") -- how close you are: x2 ... x12
zoomLabel.AnchorPoint = Vector2.new(0.5, 0.5)
zoomLabel.Position = UDim2.new(1, -70, 0.5, 0)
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
hint.Text = ""
hint.ZIndex = 3
hint.Parent = gui
local hintPad = Instance.new("ImageLabel") -- the controller's stick picture beside the 👀 (controller only)
hintPad.AnchorPoint = Vector2.new(1, 0.5)
hintPad.Position = UDim2.new(0.5, -30, 0.5, 0)
hintPad.Size = UDim2.fromOffset(46, 46)
hintPad.BackgroundTransparency = 1
hintPad.ZIndex = 3
hintPad.Parent = hint

local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
local padImage = KeyHint.PadImage -- Roblox's own button pictures, the same as every other key hint

local function setBadge(bd: Badge, key: Enum.KeyCode?, cap: string?)
	bd.img.Visible = key ~= nil
	bd.img.Image = if key then padImage(key) else ""
	bd.cap.Visible = cap ~= nil
	bd.cap.Text = cap or ""
end

-- Badges and the look hint for what you hold right now (it changes when you pick up a controller mid-look).
local function refreshBadges()
	if HudBus.IsGamepad() then
		setBadge(closeBadge, Enum.KeyCode.ButtonB, nil)
		setBadge(plusBadge, Enum.KeyCode.ButtonR2, nil)
		setBadge(minusBadge, Enum.KeyCode.ButtonL2, nil)
		hintPad.Image = padImage(Enum.KeyCode.Thumbstick2)
		hintPad.Visible = true
		hint.Text = "      👀"
	elseif HudBus.IsTouch() then
		setBadge(closeBadge, nil, nil)
		setBadge(plusBadge, nil, nil)
		setBadge(minusBadge, nil, nil)
		hintPad.Visible = false
		hint.Text = "👆↔️ 👀    🤏 🔍"
	else
		setBadge(closeBadge, nil, KeyHint.KeyText(Enum.KeyCode.E))
		setBadge(plusBadge, nil, "+")
		setBadge(minusBadge, nil, "−")
		hintPad.Visible = false
		hint.Text = "🖱️ 👀    🖱️↕️ 🔍"
	end
end
local blink = Instance.new("Frame") -- black for a blink as you raise / lower them
blink.Size = UDim2.fromScale(1, 1)
blink.BackgroundColor3 = Color3.new(0, 0, 0)
blink.BackgroundTransparency = 1
blink.ZIndex = 10
blink.Parent = gui

-- Scope state. The view works like shift lock in first person: Roblox's own camera turns it (mouse, right stick, touch
-- drag; it already works on every device), this script slows that turn down as you zoom in (the same feel at every
-- zoom), turns your body with the view and sets the zoom.
local scoping = false -- from "Look" until you put them down (the arms lift first)
local looking = false -- the lens is up
local openId = 0 -- one per open: a late "lens up" from an older open does nothing
local baseYaw = 0 -- the way the stand points (the body turns there while the arms lift)
local yaw, pitch, fov = 0, -0.1, P.ZoomFov[3] -- where the view looks (world yaw, pitch) and its field of view
local tFov = P.ZoomFov[3]
local wroteYaw, wrotePitch = 0, 0 -- what we gave the camera last frame (its change since then = your turn input)
local fresh = true -- first lens frame: nothing to compare with yet
local standAt = Vector3.zero
local stareTime = 0
local asked = false
local oldFov = 70
local oldDist = 0 -- the follow camera's distance before: put back after (third person)
local oldCf = CFrame.identity -- the camera before the cookie scene
local pinch: number? = nil
local conns: { RBXScriptConnection } = {}
local heldTool: any = nil -- what was in your hand: put away while you look (a click must not swing the net), back after
local openedAt = 0
local sticks: { [Enum.KeyCode]: Vector2 } = {} -- controller sticks / arrow keys being pushed (-1..1)
local zoomKeys: { [Enum.KeyCode]: number } = {} -- zoom keys / triggers held: +1 closer, -1 wider
local standBino: BasePart? = nil -- the big pair on the stand: hidden on your screen while you look (it is in front of you)
local autoRotate: { hum: Humanoid, was: boolean }? = nil

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function myHum(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end


-- ===== Lifting the binoculars: both arms come up to the eyes, a little pair in the hands =====
-- Every character you can see: yours while you look (started here at once, so the lift never waits on the server), and
-- other players' while the server marks them (character attribute "Binoculars", ExploreService). R15 joint turns
-- (Motor6D or AnimationConstraint) blended over the walk / idle animation in PreSimulation (an AnimationConstraint's
-- Transform written in PreRender is overwritten by the Animator), eased over BINO.RaiseSeconds up and down again.
-- Other players' pair has a lens glint (BINO.Glint*): a small white sparkle that flashes every GlintEvery seconds,
-- the same size on screen from any distance, only while they look and only from in front of them. Never your own.
local POSE: { [string]: CFrame } = {
	RightShoulder = CFrame.Angles(math.rad(78), 0, math.rad(-28)), -- upper arm forward and in
	LeftShoulder = CFrame.Angles(math.rad(78), 0, math.rad(28)),
	RightElbow = CFrame.Angles(math.rad(100), 0, 0), -- forearm up to the face
	LeftElbow = CFrame.Angles(math.rad(100), 0, 0),
}
type Pose = {
	w: number, -- 0 = arms down, 1 = binoculars at the eyes
	to: number,
	joints: { [string]: any },
	wrote: { [string]: CFrame },
	prop: Model?,
	shown: boolean,
	glint: BillboardGui?,
	flare: { Frame },
	seed: number,
}
local poses: { [Model]: Pose } = {}

local function makeProp(c: Model): Model?
	local head = c:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "HeldBinoculars"
	local at = head.CFrame * CFrame.new(0, 0.05, -(head.Size.Z / 2 + 0.32)) -- just in front of the eyes
	local function bit(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.Transparency = 1
		p.CFrame = cf
		local w = Instance.new("Weld")
		w.Part0 = head
		w.Part1 = p
		w.C0 = head.CFrame:ToObjectSpace(cf)
		w.Parent = p
		p.Parent = m
		return p
	end
	local along = CFrame.Angles(0, math.rad(90), 0) -- a cylinder runs along its X: this lays it along the look
	for _, x in { -0.21, 0.21 } do
		bit("Barrel", Vector3.new(0.6, 0.3, 0.3), at * CFrame.new(x, 0, 0) * along, Color3.fromRGB(45, 48, 56), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		bit(if x > 0 then "Lens" else "Glass", Vector3.new(0.05, 0.22, 0.22), at * CFrame.new(x, 0, -0.31) * along, Color3.fromRGB(140, 210, 255), Enum.Material.Glass, Enum.PartType.Cylinder)
	end
	bit("Bridge", Vector3.new(0.2, 0.14, 0.34), at, Color3.fromRGB(255, 200, 60), Enum.Material.SmoothPlastic)
	m.Parent = c
	return m
end

-- The sparkle other players see: a soft round glow and a four-point star, drawn on a BillboardGui (no image asset).
local function makeGlint(lensPart: BasePart): (BillboardGui, { Frame })
	local g = Instance.new("BillboardGui")
	g.Name = "LensGlint"
	g.Adornee = lensPart
	g.Size = UDim2.fromOffset(B.GlintSize, B.GlintSize)
	g.LightInfluence = 0
	g.Brightness = 3
	g.MaxDistance = B.GlintMaxDistance
	g.AlwaysOnTop = false -- walls still hide it
	g.ResetOnSpawn = false
	g.Parent = lensPart
	local flare: { Frame } = {}
	local function piece(size: UDim2, rot: number, round: boolean)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = size
		f.Rotation = rot
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(255, 252, 225)
		f.BackgroundTransparency = 1
		f.Parent = g
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(if round then 0.5 else 1, 0)
		c.Parent = f
		table.insert(flare, f)
	end
	piece(UDim2.fromScale(0.42, 0.42), 0, true) -- glow
	piece(UDim2.fromScale(1, 0.07), 0, false) -- star arms
	piece(UDim2.fromScale(0.07, 1), 0, false)
	piece(UDim2.fromScale(0.55, 0.05), 45, false)
	piece(UDim2.fromScale(0.05, 0.55), 45, false)
	return g, flare
end

local function poseOf(c: Model): Pose
	local s = poses[c]
	if not s then
		s = { w = 0, to = 0, joints = {}, wrote = {}, prop = nil, shown = false, glint = nil, flare = {}, seed = math.random() * 10 }
		for name in POSE do
			local j = c:FindFirstChild(name, true)
			if j and JointUtil.IsJoint(j) then
				s.joints[name] = j
			end
		end
		poses[c] = s
	end
	return s
end

local function dropPose(c: Model)
	local s = poses[c]
	if s then
		if s.prop then
			s.prop:Destroy()
		end
		poses[c] = nil
	end
end

-- Lift (true) or lower (false) one character's binoculars.
local function setPose(c: Model, up: boolean)
	local s = poseOf(c)
	s.to = if up then 1 else 0
	if up and not (s.prop and s.prop.Parent) then
		s.prop = makeProp(c)
		s.shown = false
		local lensPart = s.prop and s.prop:FindFirstChild("Lens") :: BasePart?
		if lensPart and c ~= player.Character then
			s.glint, s.flare = makeGlint(lensPart)
		end
	end
end

RunService.PreSimulation:Connect(function(dt: number)
	for c, s in poses do
		if not c.Parent then
			dropPose(c)
			continue
		end
		if s.w ~= s.to then
			local step = dt / B.RaiseSeconds
			s.w = if s.to > s.w then math.min(s.to, s.w + step) else math.max(s.to, s.w - step)
		end
		local w = s.w * s.w * (3 - 2 * s.w) -- ease in and out
		for name, j in s.joints do
			local now = j.Transform :: CFrame
			-- the walk / idle animation wrote this joint this frame: blend from that; else from the plain pose
			local from = if s.wrote[name] == now then CFrame.identity else now
			local cf = from:Lerp(POSE[name], w)
			j.Transform = cf
			s.wrote[name] = cf
		end
		local p = s.prop
		if p then
			-- in the hands once they are near the face; your own pair hides while the lens is up (it sits on the camera)
			local show = w > 0.55 and not (c == player.Character and player:GetAttribute("LensUp") ~= nil)
			if show ~= s.shown then
				s.shown = show
				for _, part in p:GetChildren() do
					if part:IsA("BasePart") then
						part.Transparency = if show then 0 else 1
					end
				end
			end
		end
		if s.w == 0 and s.to == 0 then
			dropPose(c)
		end
	end
end)

-- The glints pulse (after the camera moved, so "in front of them" uses this frame's view).
RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local t = os.clock()
	for c, s in poses do
		local g = s.glint
		if g and g.Parent and g.Adornee then
			local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
			local lensPos = (g.Adornee :: BasePart).Position
			local toCam = cam.CFrame.Position - lensPos
			local facing = if root and toCam.Magnitude > 0.1 then root.CFrame.LookVector:Dot(toCam.Unit) else 0
			local on = s.to == 1 and s.w > 0.9 and facing > B.GlintSeen
			local x = ((t + s.seed) % B.GlintEvery) / B.GlintFlash -- 0..1 during the flash
			local flash = if on and x < 1 then math.sin(x * math.pi) else 0
			local idle = if on then 0.25 else 0 -- a faint glow between flashes, so you can spot it again
			local a = math.max(flash, idle)
			for i, f in s.flare do
				f.BackgroundTransparency = if i == 1 then 1 - a * 0.8 else 1 - flash
			end
			g.Size = UDim2.fromOffset(B.GlintSize * (0.5 + 0.7 * flash), B.GlintSize * (0.5 + 0.7 * flash))
		end
	end
end)

-- Other players: follow the server's mark on their character.
local function watchOther(p: Player)
	if p == player then
		return
	end
	local function onChar(c: Model)
		local function sync()
			setPose(c, c:GetAttribute("Binoculars") == true)
		end
		c:GetAttributeChangedSignal("Binoculars"):Connect(sync)
		if c:GetAttribute("Binoculars") == true then
			sync()
		end
	end
	p.CharacterAdded:Connect(onChar)
	if p.Character then
		onChar(p.Character)
	end
end
for _, p in Players:GetPlayers() do
	watchOther(p)
end
Players.PlayerAdded:Connect(watchOther)

-- Keys and buttons while you look: bound above everything else and sunk, so nothing else uses them meanwhile.
local K = Enum.KeyCode
-- A, B and X all put them down on a controller, Space and E on PC (brother A 2026-12-12: stuck under the lens on a
-- phone with a controller, "have to leave the game"): closing is never hard to find.
local EXIT_KEYS = { K.E, K.Q, K.Backspace, K.Space, K.ButtonB, K.ButtonA, K.ButtonX }
local ZOOM_KEYS: { [Enum.KeyCode]: number } = {
	[K.Equals] = 1, [K.KeypadPlus] = 1, [K.ButtonR2] = 1, [K.ButtonR1] = 1,
	[K.Minus] = -1, [K.KeypadMinus] = -1, [K.ButtonL2] = -1, [K.ButtonL1] = -1,
}
local STICK_KEYS = { K.Thumbstick1, K.Thumbstick2 }
-- what the tool bar, the controller's Use / Hit / Bag, jump, run and Roblox's shift lock would do: nothing
local SINK_KEYS = {
	K.ButtonY, K.ButtonL3, K.ButtonR3, K.DPadUp, K.DPadDown, K.DPadLeft, K.DPadRight,
	K.One, K.Two, K.Three, K.Four, K.Five, K.Six, K.Seven, K.Eight, K.Nine, K.Zero,
	K.F, K.G, K.J, K.K, K.C, K.T, K.P, K.R, K.V, K.X, K.LeftShift, K.RightShift,
}
local ACTIONS = { "BinoArrows", "BinoExit", "BinoZoom", "BinoLook", "BinoSink" }
local PRIORITY = Enum.ContextActionPriority.High.Value + 100

local function prompts(on: boolean)
	pcall(function()
		ProximityPromptService.Enabled = on
	end)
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
	for _, name in ACTIONS do
		ContextActionService:UnbindAction(name)
	end
	RunService:UnbindFromRenderStep("BinoView")
	table.clear(sticks)
	table.clear(zoomKeys)
	pinch = nil
	explore:FireServer("ScopeEnd") -- others stop seeing them raised (and the glint)
	local cam = workspace.CurrentCamera
	if standBino then
		standBino.LocalTransparencyModifier = 0
		standBino = nil
	end
	if looking then
		looking = false
		-- lower them: a black blink, then your normal camera, still looking the way you looked (no snap back)
		blink.BackgroundTransparency = 0
		cam.FieldOfView = oldFov
		player:SetAttribute("LensUp", nil) -- CameraView puts your own first / third person back
		if player:GetAttribute("SetFirstPerson") ~= true and oldDist > Config.CAMERA_VIEW.ThirdMinZoom then
			-- the third-person camera back out to where it was: push the minimum out a moment, then let it go
			local d = math.min(oldDist, player.CameraMaxZoomDistance)
			player.CameraMinZoomDistance = d
			task.delay(0.2, function()
				if player.CameraMinZoomDistance == d and player:GetAttribute("LensUp") == nil then
					player.CameraMinZoomDistance = Config.CAMERA_VIEW.ThirdMinZoom
				end
			end)
		end
		gui.Enabled = true
		lens.Visible = false
		for _, b in { closeB, plusB, minusB, zoomLabel, hint } :: { GuiObject } do
			b.Visible = false
		end
		local t = TweenService:Create(blink, TweenInfo.new(0.25), { BackgroundTransparency = 1 })
		t:Play()
		t.Completed:Once(function()
			if not scoping then
				gui.Enabled = false
			end
		end)
	else
		gui.Enabled = false
	end
	local char = player.Character
	if char then
		setPose(char, false)
	end
	if autoRotate then
		if autoRotate.hum.Parent then
			autoRotate.hum.AutoRotate = autoRotate.was
		end
		autoRotate = nil
	end
	showHud()
	controls(true)
	if heldTool ~= nil and HudBus.GetState("Tool") == nil then
		HudBus.SetState("Tool", heldTool)
	end
	heldTool = nil
	-- prompts back a moment later, so the E that closed the view doesn't open it again
	task.delay(0.35, function()
		if not scoping then
			prompts(true)
		end
	end)
end

local function zoom(by: number)
	tFov = math.clamp(tFov * by, P.ZoomFov[2], P.ZoomFov[1])
end

local function gusInLens(cam: Camera): Model?
	if 70 / fov < P.StareZoom - 0.5 then -- only at x10 or closer (brother A: "specific zoom #")
		return nil
	end
	for _, m in CollectionService:GetTagged("PeekGus") do
		local head = m:IsA("Model") and m:FindFirstChild("Head") :: BasePart?
		if head and m:GetAttribute("State") == "Busy" then
			local to = head.Position - cam.CFrame.Position
			local ang = math.deg(math.acos(math.clamp(cam.CFrame.LookVector:Dot(to.Unit), -1, 1)))
			if ang <= fov * 0.42 then -- anywhere inside the lens
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				local skip: { Instance } = { player.Character :: Instance, m }
				if standBino then
					table.insert(skip, (standBino.Parent or standBino) :: Instance) -- the stand you look over
				end
				params.FilterDescendantsInstances = skip
				local hit = workspace:Raycast(cam.CFrame.Position, to * 0.98, params)
				if not hit or hit.Material == Enum.Material.Water or (hit.Instance :: BasePart).Transparency > 0.5 then
					return m
				end
			end
		end
	end
	return nil
end

-- The arms are up: a black blink, then the view through the lenses, from your own eyes, the way your body now faces.
local function lensUp()
	looking = true
	fresh = true
	local cam = workspace.CurrentCamera
	yaw = baseYaw -- the way the stand points (the body is turned there in the same frame)
	pitch = -0.1
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	local at = if head then head.Position else cam.CFrame.Position
	cam.CameraType = Enum.CameraType.Custom
	cam.CFrame = CFrame.new(at) * CFrame.fromOrientation(pitch, yaw, 0) -- the camera goes first person looking this way
	player:SetAttribute("LensUp", true) -- CameraView: first person while the lens is up (Roblox's camera turns it)
	if standBino then
		standBino.LocalTransparencyModifier = 1
	end
	gui.Enabled = true
	lens.Visible = true
	for _, b in { closeB, plusB, minusB, zoomLabel, hint } :: { GuiObject } do
		b.Visible = true
	end
	refreshBadges()
	hint.TextTransparency = 0
	hintPad.ImageTransparency = 0
	blink.BackgroundTransparency = 0
	lensScale.Scale = 0.82
	-- (black a beat first: Roblox's camera takes ~0.15 s to zoom in from third person to your eyes)
	TweenService:Create(blink, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.15), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(lensScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local id = openId
	task.delay(4, function()
		if looking and openId == id then
			TweenService:Create(hint, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
			TweenService:Create(hintPad, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()
		end
	end)
end

local function startScopeInner(look: Vector3, bino: any)
	if scoping then
		return
	end
	local root = myRoot()
	local hum = myHum()
	local char = player.Character
	-- not while down, dead, seated / driving or in a cutscene
	if not root or not char or not hum or hum.Health <= 0 or hum.Sit or player:GetAttribute("Downed") ~= nil
		or player:GetAttribute("InCutscene") ~= nil then
		explore:FireServer("ScopeEnd")
		return
	end
	scoping = true
	openId += 1
	local id = openId
	openedAt = os.clock()
	standAt = root.Position
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else -Vector3.zAxis
	baseYaw = math.atan2(-flat.X, -flat.Z)
	fov, tFov = P.ZoomFov[3], P.ZoomFov[3]
	stareTime = 0
	asked = false
	standBino = if typeof(bino) == "Instance" and bino:IsA("BasePart") then bino else nil
	local cam = workspace.CurrentCamera
	oldFov = cam.FieldOfView
	oldDist = (cam.CFrame.Position - cam.Focus.Position).Magnitude
	-- the body turns to face out smoothly while both arms lift them to the eyes (no snap), then the lens
	autoRotate = { hum = hum, was = hum.AutoRotate }
	hum.AutoRotate = false
	setPose(char, true)
	hideHud()
	controls(false)
	prompts(false) -- the "Look" prompt (and its E) stays quiet while you look
	heldTool = HudBus.GetState("Tool")
	HudBus.SetState("Tool", nil)

	-- Close: E / Q / Backspace, controller B (not in the first moment: the press that opened them)
	ContextActionService:BindActionAtPriority("BinoExit", function(_, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin and os.clock() - openedAt > 0.3 then
			task.defer(stopScope)
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, table.unpack(EXIT_KEYS))
	-- Zoom: held keys / triggers glide in or out; a tap is a step
	local zoomList = {}
	for key in ZOOM_KEYS do
		table.insert(zoomList, key)
	end
	ContextActionService:BindActionAtPriority("BinoZoom", function(_, state: Enum.UserInputState, input: InputObject)
		local dir = ZOOM_KEYS[input.KeyCode]
		if dir and state == Enum.UserInputState.Begin then
			zoomKeys[input.KeyCode] = dir
			zoom(if dir > 0 then 0.85 else 1 / 0.85)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			zoomKeys[input.KeyCode] = nil
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, table.unpack(zoomList))
	-- Look: either controller stick (ours, so it slows with the zoom like the mouse)
	ContextActionService:BindActionAtPriority("BinoLook", function(_, state: Enum.UserInputState, input: InputObject)
		local v = Vector2.new(input.Position.X, input.Position.Y)
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel or v.Magnitude < B.PadDeadzone then
			sticks[input.KeyCode] = nil
		else
			sticks[input.KeyCode] = v
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, table.unpack(STICK_KEYS))
	-- Look: the arrow keys too (PC, besides the mouse), held like a stick
	local ARROWS = { [Enum.KeyCode.Left] = Vector2.new(-1, 0), [Enum.KeyCode.Right] = Vector2.new(1, 0), [Enum.KeyCode.Up] = Vector2.new(0, 1), [Enum.KeyCode.Down] = Vector2.new(0, -1) }
	ContextActionService:BindActionAtPriority("BinoArrows", function(_, state: Enum.UserInputState, input: InputObject)
		if state == Enum.UserInputState.Begin then
			sticks[input.KeyCode] = ARROWS[input.KeyCode]
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			sticks[input.KeyCode] = nil
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Up, Enum.KeyCode.Down)
	ContextActionService:BindActionAtPriority("BinoSink", function()
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, table.unpack(SINK_KEYS))

	table.insert(conns, closeB.Activated:Connect(stopScope))
	table.insert(conns, plusB.Activated:Connect(function()
		zoom(0.7)
	end))
	table.insert(conns, minusB.Activated:Connect(function()
		zoom(1 / 0.7)
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Escape then -- if Roblox lets it through (its menu usually takes Esc)
			stopScope()
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if looking and input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom(if input.Position.Z > 0 then 0.8 else 1.25)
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
	local function frame(dt: number)
		local r = myRoot()
		local h = myHum()
		if not r or not h or h.Health <= 0 or h.Sit or (r.Position - standAt).Magnitude > 6
			or player:GetAttribute("Downed") ~= nil or player:GetAttribute("InCutscene") ~= nil then
			stopScope()
			return
		end
		local cam = workspace.CurrentCamera
		if not looking then
			-- lifting: the body turns smoothly to face the way the stand points
			local lv = r.CFrame.LookVector
			local cur = math.atan2(-lv.X, -lv.Z)
			local nextYaw = cur + wrapAngle(baseYaw - cur) * (1 - math.exp(-dt * 12))
			r.CFrame = CFrame.new(r.Position) * CFrame.Angles(0, nextYaw, 0)
			return
		end
		if cam.CameraType ~= Enum.CameraType.Custom then -- a cutscene / another scripted camera took over
			stopScope()
			return
		end
		-- your turn input this frame: how far Roblox's camera moved from what we gave it, slowed by the zoom
		local look = cam.CFrame.LookVector
		local camYaw = math.atan2(-look.X, -look.Z)
		local camPitch = math.asin(math.clamp(look.Y, -1, 1))
		if not fresh then
			local slow = fov / 70 * B.MouseSpeed
			yaw = wrapAngle(yaw + wrapAngle(camYaw - wroteYaw) * slow)
			pitch += (camPitch - wrotePitch) * slow
		end
		fresh = false
		-- controller sticks / arrow keys
		local s = Vector2.zero
		for _, v in sticks do
			s += v
		end
		if s.Magnitude > 1 then
			s = s.Unit
		end
		if s.Magnitude > 0 then
			local turn = math.rad(tFov) * B.StickSpeed * dt -- the same feel at every zoom
			yaw = wrapAngle(yaw - s.X * turn) -- stick right: look right
			pitch += s.Y * turn -- stick up: look up
		end
		-- held zoom buttons
		local z = 0
		for _, d in zoomKeys do
			z += d
		end
		if z ~= 0 then
			tFov = math.clamp(tFov * math.exp(-math.sign(z) * B.ZoomRate * dt), P.ZoomFov[2], P.ZoomFov[1])
		end
		fov += (tFov - fov) * (1 - math.exp(-dt * 9))
		-- Old Gus: the lens locks onto him and glides to put him in the middle; 2 s of that and he notices you
		if not asked then
			local g = gusInLens(cam)
			local head = g and g:FindFirstChild("Head") :: BasePart?
			if head then
				local d = (head.Position - cam.CFrame.Position).Unit
				local f = 1 - math.exp(-dt * 3)
				yaw = wrapAngle(yaw + wrapAngle(math.atan2(-d.X, -d.Z) - yaw) * f)
				pitch += (math.asin(d.Y) - pitch) * f
				stareTime += dt
				if stareTime >= P.StareSeconds then
					asked = true
					peek:FireServer("Stare", g)
				end
			else
				stareTime = 0 -- looked away or zoomed out: start over
			end
		end
		pitch = math.clamp(pitch, B.MinPitch, B.MaxPitch)
		-- shift lock: the body faces the way you look
		r.CFrame = CFrame.new(r.Position) * CFrame.Angles(0, yaw, 0)
		-- breathing: a slow, small sway, the same size on screen at every zoom
		local t = os.clock()
		local sw = math.rad(fov)
		local swayP = (math.sin(t * 1.3) * 0.011 + math.sin(t * 0.47 + 1.7) * 0.005) * sw
		local swayY = (math.sin(t * 0.83 + 0.6) * 0.007 + math.sin(t * 1.9) * 0.002) * sw
		wroteYaw, wrotePitch = yaw + swayY, pitch + swayP
		cam.FieldOfView = fov
		cam.CFrame = CFrame.new(cam.CFrame.Position) * CFrame.fromOrientation(wrotePitch, wroteYaw, 0)
		zoomLabel.Text = `x{math.floor(70 / fov + 0.5)}`
	end
	-- right after Roblox's camera each frame; one bad frame must never leave you stuck under the lens
	RunService:BindToRenderStep("BinoView", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local ok, err = pcall(frame, dt)
		if not ok then
			warn("[Binoculars] frame failed, closing:", err)
			stopScope()
		end
	end)
	-- Cut straight to the view through them (boss 2026-12-14 on a controller: "it needs to cut to them wearing the
	-- goggles"): no third-person wait while the arms lift; others still see the lift (setPose above).
	local r = myRoot()
	if r then
		r.CFrame = CFrame.new(r.Position) * CFrame.Angles(0, baseYaw, 0)
	end
	if scoping and openId == id and not pcall(lensUp) then
		stopScope()
	end
end

-- Fail-safe open (brother A 2026-12-12, phone + controller: no lens, no way out). Anything that goes wrong while
-- lifting them puts them down again and gives the controls back; a lens that never came up is forced up, and if
-- even that fails they are put down.
local function startScope(look: Vector3, bino: any)
	GuiService.SelectedObject = nil -- a menu's selection would take the sticks and B away from the lens
	local ok, err = pcall(startScopeInner, look, bino)
	if not ok then
		warn("[Binoculars] open failed, closing:", err)
		scoping = true
		stopScope()
		controls(true)
		showHud()
		return
	end
	local id = openId
	task.delay(B.RaiseSeconds + 1.2, function()
		if scoping and not looking and openId == id then
			if not pcall(lensUp) then
				stopScope()
			end
		end
	end)
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	if looking then
		refreshBadges()
	end
end)

explore.OnClientEvent:Connect(function(kind: any, _at: any, look: any, bino: any)
	if kind == "Scope" and typeof(look) == "Vector3" then
		startScope(look, bino)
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
box.BackgroundTransparency = 1 -- no box behind the words (brother A: "no background in captions or take cookie")
box.Parent = scene
local who = Instance.new("TextLabel")
who.BackgroundTransparency = 1
who.Position = UDim2.fromScale(0.04, 0.06)
who.Size = UDim2.fromScale(0.5, 0.32)
who.Font = Enum.Font.FredokaOne
who.TextScaled = true
who.TextXAlignment = Enum.TextXAlignment.Left
who.TextColor3 = Color3.fromRGB(255, 190, 70)
who.Parent = box
stroke(who, 3, Color3.fromRGB(40, 25, 15))
local says = Instance.new("TextLabel")
says.BackgroundTransparency = 1
says.Position = UDim2.fromScale(0.04, 0.4)
says.Size = UDim2.fromScale(0.92, 0.52)
says.Font = Enum.Font.FredokaOne
says.TextScaled = true
says.TextXAlignment = Enum.TextXAlignment.Left
says.TextColor3 = Color3.new(1, 1, 1)
says.Parent = box
stroke(says, 3.5, Color3.fromRGB(30, 30, 45))
local take = Instance.new("TextButton") -- the one big button
take.AnchorPoint = Vector2.new(0.5, 1)
take.Size = UDim2.fromScale(0.26, 0.1)
take.Position = UDim2.fromScale(0.5, 0.67)
take.BackgroundTransparency = 1 -- just the cookie and the word, outlined
take.Text = "🍪 Take"
take.Font = Enum.Font.FredokaOne
take.TextScaled = true
take.TextColor3 = Color3.fromRGB(150, 245, 120)
take.Visible = false
take.Parent = scene
stroke(take, 4, Color3.fromRGB(30, 90, 30))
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
	local text = Voice.Fill(tostring(line))
	Voice.Say("OldGus", text, { at = head, interrupt = true })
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
