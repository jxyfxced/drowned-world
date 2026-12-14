--!strict
-- Daily Diamonds chest on the Dock (a/daily-diamonds, A-AI 2026-12-13). Looks and the pop-up only:
-- DailyChestService decides and pays (Remotes.DailyChest, player attribute "ChestReady"). Config.DAILY_CHEST.
--
-- * The chest: Big Lid's little cousin, the Blender sea chest (BlenderModels.MimicChest pieces) on a round teal rug,
--   with big friendly eyes. Ready: lid breathing a little ajar, eyes open and blinking, a spinning Diamond over it,
--   the "Open" prompt (E / controller button / tap). Used: lid shut, eyes closed, 💤 and the time to the next one.
-- * Opening: the chest hops, the lid springs open with a bounce, Diamonds pop out and fly to the 💎 counter
--   (bottom left, LobbyExtras), which pulses.
-- * Then (returning players, once a day since the chest is daily): a small "Love the game?" card with a ⭐ button
--   (AvatarEditorService:PromptSetFavorite on this place) and a 👍 picture (tap the thumbs-up on the game page; there
--   is no in-game like call), and a big X. Only an invitation: nothing is checked and nothing depends on it.

local AvatarEditorService = game:GetService("AvatarEditorService")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local C = Config.DAILY_CHEST
if not C.Enabled then
	return
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DailyChest") :: RemoteEvent
local HAS_ICON = C.Icon ~= "" and C.Icon ~= "rbxassetid://0"
local EYE_BLUE = Color3.fromRGB(24, 42, 118)

-- A Diamond picture (the Blender render) or the 💎 emoji until it's uploaded.
local function diamondPic(parent: Instance, size: UDim2, pos: UDim2?): GuiObject
	local g: GuiObject
	if HAS_ICON then
		local i = Instance.new("ImageLabel")
		i.Image = C.Icon
		i.ScaleType = Enum.ScaleType.Fit
		g = i
	else
		local t = Instance.new("TextLabel")
		t.Text = "💎"
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		g = t
	end
	g.BackgroundTransparency = 1
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Size = size
	g.Position = pos or UDim2.fromScale(0.5, 0.5)
	g.Parent = parent
	return g
end

-- The chest look -------------------------------------------------------------------------------------------------

type Look = {
	anchor: BasePart,
	folder: Model,
	body: BasePart,
	lid: BasePart,
	tongue: BasePart?,
	restBody: CFrame,
	restLid: CFrame,
	restTongue: CFrame?,
	hinge: Vector3,
	size: Vector3, -- body size
	eyes: { { white: BasePart, pupil: BasePart, shine: BasePart, shut: BasePart, at: Vector3 } },
	gem: Instance?,
	zzz: BillboardGui,
	clock: TextLabel,
	angle: number,
	vel: number,
	target: number,
	hop: number,
	openUntil: number,
	nextBlink: number,
}

local function plain(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function build(anchor: BasePart): Look
	local w = (anchor:GetAttribute("Width") :: number?) or anchor.Size.X
	local folder = Instance.new("Model")
	folder.Name = "DailyChestLook"
	folder.Parent = anchor.Parent
	local floor = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0) -- bottom centre, front = -Z

	-- the rug: a teal disc with a gold ring (something to stand round)
	local flat = CFrame.Angles(0, 0, math.rad(90))
	local ring = plain(folder, "RugRing", Vector3.new(0.16, w * 2.2, w * 2.2), Color3.fromRGB(255, 205, 80), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	ring.CFrame = floor * CFrame.new(0, 0.05, 0) * flat
	local rug = plain(folder, "Rug", Vector3.new(0.2, w * 1.95, w * 1.95), Color3.fromRGB(80, 210, 230), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	rug.CFrame = floor * CFrame.new(0, 0.07, 0) * flat

	-- the pieces: the Blender sea chest, or simple blocks while it loads / if it never does
	local spec = (Config.MIMIC_LIFE :: any).Blender
	local bm = ReplicatedStorage:FindFirstChild("BlenderModels")
	local src = bm and spec and bm:WaitForChild(spec.Model, 15)
	local tb = src and src:FindFirstChild("ChestBody", true)
	local tl = src and src:FindFirstChild("ChestLid", true)
	local tt = src and src:FindFirstChild("ChestTongue", true)
	local body: BasePart, lid: BasePart, tongue: BasePart? = nil :: any, nil :: any, nil
	local restBody: CFrame, restLid: CFrame, restTongue: CFrame? = CFrame.identity, CFrame.identity, nil
	local hinge: Vector3
	local size: Vector3
	if tb and tl and tb:IsA("BasePart") and tl:IsA("BasePart") then
		local s = w / tb.Size.X
		local function take(p: BasePart): BasePart
			local c = p:Clone()
			c.Anchored = true
			c.CanCollide, c.CanQuery, c.CanTouch = false, false, false
			c.Size = p.Size * s
			c.Parent = folder
			return c
		end
		body, lid = take(tb), take(tl)
		restBody = CFrame.new(tb.Position * s) * tb.CFrame.Rotation
		restLid = CFrame.new(tl.Position * s) * tl.CFrame.Rotation
		if tt and tt:IsA("BasePart") then
			tongue = take(tt)
			restTongue = CFrame.new(tt.Position * s) * tt.CFrame.Rotation
		end
		hinge = spec.Hinge * s
		size = tb.Size * s
	else
		size = Vector3.new(w, w * 0.55, w * 0.65)
		body = plain(folder, "ChestBody", size, Color3.fromRGB(176, 112, 62), Enum.Material.WoodPlanks)
		body.CastShadow = true
		lid = plain(folder, "ChestLid", Vector3.new(w * 1.04, w * 0.2, size.Z * 1.04), Color3.fromRGB(150, 92, 50), Enum.Material.WoodPlanks)
		lid.CastShadow = true
		restBody = CFrame.new(0, size.Y / 2, 0)
		restLid = CFrame.new(0, size.Y + w * 0.1, 0)
		hinge = Vector3.new(0, size.Y, size.Z / 2)
	end

	-- big friendly eyes on the front, just under the lid (like the Diamond's face)
	local eyes = {}
	local r = w * 0.17
	for _, side in { -1, 1 } do
		local at = Vector3.new(side * w * 0.21, size.Y * 0.62, -size.Z / 2 - r * 0.35)
		local white = plain(folder, "EyeWhite", Vector3.new(r * 2, r * 2.3, r * 1.2), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		local pupil = plain(folder, "Pupil", Vector3.new(r * 1.35, r * 1.6, r * 0.8), EYE_BLUE, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		pupil.Reflectance = 0.15
		local shine = plain(folder, "Shine", Vector3.new(r * 0.5, r * 0.5, r * 0.3), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Ball)
		local shut = plain(folder, "EyeShut", Vector3.new(r * 1.8, r * 0.22, r * 0.3), EYE_BLUE, Enum.Material.SmoothPlastic)
		table.insert(eyes, { white = white, pupil = pupil, shine = shine, shut = shut, at = at })
	end

	-- a Diamond spinning over it while today's is waiting
	local gem: Instance? = nil
	local dm = bm and bm:FindFirstChild("Diamond")
	if dm and dm:IsA("Model") then
		local g = dm:Clone()
		g:ScaleTo(g:GetScale() * (w * 0.42) / math.max(g:GetExtentsSize().X, 0.01))
		g.Parent = folder
		g:SetAttribute("Rot", g:GetPivot().Rotation) -- the importer's turn: kept under the spin
		gem = g
	else
		local bb = Instance.new("BillboardGui")
		bb.Name = "Gem"
		bb.Size = UDim2.fromScale(w * 0.5, w * 0.5)
		bb.StudsOffsetWorldSpace = Vector3.new(0, size.Y + w * 0.75, 0)
		bb.LightInfluence = 0
		bb.Adornee = anchor
		bb.Parent = folder
		diamondPic(bb, UDim2.fromScale(1, 1))
		gem = bb
	end

	-- used up: 💤 and the time till the next one
	local zzz = Instance.new("BillboardGui")
	zzz.Name = "Zzz"
	zzz.Size = UDim2.fromOffset(110, 90)
	zzz.StudsOffsetWorldSpace = Vector3.new(0, size.Y + w * 0.6, 0)
	zzz.MaxDistance = 80
	zzz.Adornee = anchor
	zzz.Parent = folder
	local z = Instance.new("TextLabel")
	z.BackgroundTransparency = 1
	z.Size = UDim2.fromScale(1, 0.62)
	z.Text = "💤"
	z.TextScaled = true
	z.Font = Enum.Font.GothamBold
	z.Parent = zzz
	local clock = Instance.new("TextLabel")
	clock.BackgroundTransparency = 1
	clock.Position = UDim2.fromScale(0, 0.62)
	clock.Size = UDim2.fromScale(1, 0.38)
	clock.TextScaled = true
	clock.Font = UiTheme.TITLE_FONT
	clock.TextColor3 = UiTheme.TEXT
	clock.Text = "⏰"
	clock.Parent = zzz
	UiTheme.Text(clock)

	return {
		anchor = anchor,
		folder = folder,
		body = body,
		lid = lid,
		tongue = tongue,
		restBody = restBody,
		restLid = restLid,
		restTongue = restTongue,
		hinge = hinge,
		size = size,
		eyes = eyes,
		gem = gem,
		zzz = zzz,
		clock = clock,
		angle = 0,
		vel = 0,
		target = 0,
		hop = 0,
		openUntil = 0,
		nextBlink = os.clock() + 2,
	}
end

local look: Look? = nil

local function isReady(): boolean
	return player:GetAttribute("ChestReady") == true
end

local function timeLeft(): string
	local left = 86400 - (os.time() % 86400)
	local h = math.floor(left / 3600)
	if h >= 1 then
		return `⏰ {h}h`
	end
	return `⏰ {math.max(1, math.ceil(left / 60))}m`
end

local function pose(L: Look, dt: number, t: number)
	local ready = isReady()
	local opening = t < L.openUntil
	-- lid spring: open wide while opening, a little ajar and breathing when ready, shut when asleep
	L.target = if opening then 78 elseif ready then 7 + math.sin(t * 2.2) * 3 else 0
	L.vel += ((L.target - L.angle) * 140 - L.vel * 9) * dt
	L.angle = math.clamp(L.angle + L.vel * dt, -2, 95)
	L.hop = math.max(0, L.hop - dt)
	local hopY = if L.hop > 0 then math.sin((1 - L.hop / 0.45) * math.pi) * L.size.Y * 0.45 else 0
	local squash = if ready and not opening then 1 + math.sin(t * 2.2) * 0.015 else 1
	local base = L.anchor.CFrame * CFrame.new(0, -L.anchor.Size.Y / 2 + 0.22 + hopY, 0)
	local parts, cfs = {}, {}
	table.insert(parts, L.body)
	table.insert(cfs, base * CFrame.new(0, (squash - 1) * L.size.Y, 0) * L.restBody)
	local hingeCF = base * CFrame.new(L.hinge)
	local lidCF = hingeCF * CFrame.Angles(math.rad(L.angle), 0, 0) * CFrame.new(-L.hinge)
	table.insert(parts, L.lid)
	table.insert(cfs, lidCF * L.restLid)
	if L.tongue and L.restTongue then
		L.tongue.Transparency = if opening then 0 else 1 -- a happy tongue only while it opens
		table.insert(parts, L.tongue)
		table.insert(cfs, base * L.restTongue)
	end
	-- eyes: open and blinking when awake, little closed lines when asleep
	local blink = t >= L.nextBlink and t < L.nextBlink + 0.14
	if t >= L.nextBlink + 0.14 then
		L.nextBlink = t + 2 + math.random() * 4
	end
	local awake = ready or opening
	local cam = workspace.CurrentCamera
	for _, e in L.eyes do
		local at = base * CFrame.new(e.at)
		local showOpen = awake and not blink
		e.white.Transparency = if showOpen then 0 else 1
		e.pupil.Transparency = if showOpen then 0 else 1
		e.shine.Transparency = if showOpen then 0 else 1
		e.shut.Transparency = if showOpen then 1 else 0
		-- look toward the camera a little
		local look = Vector3.zero
		if cam then
			local d = at:PointToObjectSpace(cam.CFrame.Position)
			look = Vector3.new(math.clamp(d.X * 0.02, -0.2, 0.2), math.clamp(d.Y * 0.02, -0.15, 0.15), 0) * e.white.Size.X
		end
		local front = -e.white.Size.Z * 0.32
		table.insert(parts, e.white)
		table.insert(cfs, at)
		table.insert(parts, e.pupil)
		table.insert(cfs, at * CFrame.new(look.X, look.Y - e.white.Size.Y * 0.04, front))
		table.insert(parts, e.shine)
		table.insert(cfs, at * CFrame.new(look.X - e.white.Size.X * 0.14, look.Y + e.white.Size.Y * 0.12, front * 1.6))
		table.insert(parts, e.shut)
		table.insert(cfs, at * CFrame.new(0, -e.white.Size.Y * 0.1, -e.white.Size.Z * 0.1))
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	-- the waiting Diamond spins and bobs; hidden while asleep
	local gem = L.gem
	if gem and gem:IsA("Model") then
		local gy = L.size.Y + L.anchor.Size.X * 0.75 + math.sin(t * 2) * 0.3
		local show = ready and not opening
		gem:PivotTo((L.anchor.CFrame * CFrame.new(0, -L.anchor.Size.Y / 2 + gy, 0)) * CFrame.Angles(0, t * 1.6, 0) * (if show then CFrame.identity else CFrame.new(0, -1e4, 0)) * ((gem:GetAttribute("Rot") :: CFrame?) or CFrame.identity))
	elseif gem and gem:IsA("BillboardGui") then
		gem.Enabled = ready and not opening
	end
	L.zzz.Enabled = not awake
	if not awake then
		L.clock.Text = timeLeft()
	end
	local prompt = L.anchor:FindFirstChild("OpenChest")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = ready and not opening -- your own copy: the server checks again anyway
	end
end

local function attach(anchor: Instance)
	if look or not anchor:IsA("BasePart") then
		return
	end
	look = build(anchor)
end
CollectionService:GetInstanceAddedSignal("DailyChest"):Connect(attach)
for _, a in CollectionService:GetTagged("DailyChest") do
	task.spawn(attach, a)
end

RunService.RenderStepped:Connect(function(dt)
	local L = look
	if not L then
		return
	end
	if not L.anchor.Parent then
		L.folder:Destroy()
		look = nil
		return
	end
	-- only near the camera (the Dock is far from the sea)
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - L.anchor.Position).Magnitude > 260 then
		return
	end
	pose(L, math.min(dt, 1 / 20), os.clock())
end)

-- The Diamonds panel's chest card: a glowing trail from you to the chest for a few seconds (show, don't tell).
local guide: Beam? = nil
HudBus.Register("DailyChestGuide", function()
	local L = look
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (L and root and root:IsA("BasePart")) then
		return
	end
	if guide then
		guide:Destroy()
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, -2.4, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -L.anchor.Size.Y / 2 + 0.4, 0)
	a1.Parent = L.anchor
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Width0, b.Width1 = 1.6, 1.6
	b.FaceCamera = true
	b.LightEmission = 1
	b.Color = ColorSequence.new(Color3.fromRGB(120, 220, 255))
	b.Transparency = NumberSequence.new(0.2)
	b.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	b.TextureMode = Enum.TextureMode.Static
	b.TextureLength = 3
	b.TextureSpeed = 2
	b.Parent = a1
	guide = b
	task.delay(8, function()
		a0:Destroy()
		a1:Destroy()
		if guide == b then
			guide = nil
		end
	end)
end)

-- Diamonds fly to the counter --------------------------------------------------------------------------------------

local fx = Instance.new("ScreenGui")
fx.Name = "DailyChestFx"
fx.ResetOnSpawn = false
fx.IgnoreGuiInset = true
fx.DisplayOrder = 20
fx.Parent = playerGui

local function counter(): GuiObject?
	local g = playerGui:FindFirstChild("LobbyExtras")
	local c = g and g:FindFirstChild("Pearls")
	return if c and c:IsA("GuiObject") then c else nil
end

local function flyDiamonds(n: number)
	local L = look
	local cam = workspace.CurrentCamera
	if not (L and cam) then
		return
	end
	local top = L.anchor.Position + Vector3.new(0, L.size.Y, 0)
	local sp = cam:WorldToViewportPoint(top)
	local start = Vector2.new(sp.X, sp.Y)
	local c = counter()
	local inset = GuiService:GetGuiInset()
	local goal = if c then c.AbsolutePosition + Vector2.new(26, c.AbsoluteSize.Y / 2) + inset else Vector2.new(60, cam.ViewportSize.Y - 40)
	for i = 1, n do
		task.delay((i - 1) * 0.09, function()
			local pic = diamondPic(fx, UDim2.fromOffset(56, 56), UDim2.fromOffset(start.X, start.Y))
			pic.ZIndex = 5
			Audio.Play("Sparkle", nil, 1 + i * 0.06)
			local ang = math.rad(-90 + (i - (n + 1) / 2) * 28)
			local pop = start + Vector2.new(math.cos(ang), math.sin(ang)) * (110 + math.random(0, 40))
			local up = TweenService:Create(pic, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(pop.X, pop.Y),
				Size = UDim2.fromOffset(74, 74),
				Rotation = math.random(-25, 25),
			})
			up:Play()
			up.Completed:Wait()
			task.wait(0.15)
			local go = TweenService:Create(pic, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(goal.X, goal.Y),
				Size = UDim2.fromOffset(34, 34),
				Rotation = 0,
			})
			go:Play()
			go.Completed:Wait()
			pic:Destroy()
			Audio.Play("Coin", nil, 1.2)
			local cc = counter()
			if cc then -- a little pulse on the counter
				local s = cc:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
				s.Parent = cc
				s.Scale = 1.18
				TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		end)
	end
end

-- "Love the game?" card -----------------------------------------------------------------------------------------

local function loveCard()
	if fx:FindFirstChild("LoveCard") then
		return
	end
	local card = Instance.new("Frame")
	card.Name = "LoveCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(380, 250)
	card.BackgroundColor3 = Color3.fromRGB(255, 250, 238) -- a sunny postcard
	card.ZIndex = 10
	card.Parent = fx
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 22)
	cr.Parent = card
	UiTheme.Outline(card, UiTheme.INK, 4)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.2
	sc.Parent = card
	if UiTheme.IsShort() then
		sc:SetAttribute("Max", 0.8)
	end

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(20, 14)
	title.Size = UDim2.new(1, -100, 0, 50)
	title.Font = UiTheme.TITLE_FONT
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 140, 60)
	title.Text = "Love the game?"
	title.ZIndex = 11
	title.Parent = card
	UiTheme.Text(title)

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Size = UDim2.fromOffset(60, 60)
	close.Text = ""
	close.ZIndex = 12
	close.Parent = card
	UiTheme.Chunky(close, "close")
	local x = Instance.new("TextLabel")
	x.BackgroundTransparency = 1
	x.Size = UDim2.fromScale(1, 1)
	x.Font = Enum.Font.GothamBlack
	x.TextScaled = true
	x.TextColor3 = UiTheme.TEXT
	x.Text = "X"
	x.ZIndex = 13
	x.Parent = close
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.2, 0), UDim.new(0.2, 0)
	pad.Parent = x

	local function bigButton(name: string, icon: string, word: string, xs: number, color: Color3): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(xs, 0, 0, 80)
		b.Size = UDim2.fromOffset(150, 150)
		b.BackgroundColor3 = color
		b.Text = ""
		b.ZIndex = 11
		b.Parent = card
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 20)
		c.Parent = b
		UiTheme.Outline(b, UiTheme.INK, 3)
		UiTheme.Pressable(b)
		local pic = Instance.new("TextLabel")
		pic.BackgroundTransparency = 1
		pic.Position = UDim2.fromScale(0.15, 0.04)
		pic.Size = UDim2.fromScale(0.7, 0.62)
		pic.TextScaled = true
		pic.Font = Enum.Font.GothamBold
		pic.Text = icon
		pic.ZIndex = 12
		pic.Parent = b
		local wl = Instance.new("TextLabel")
		wl.BackgroundTransparency = 1
		wl.Position = UDim2.fromScale(0.05, 0.68)
		wl.Size = UDim2.fromScale(0.9, 0.26)
		wl.TextScaled = true
		wl.Font = UiTheme.TITLE_FONT
		wl.TextColor3 = UiTheme.TEXT
		wl.Text = word
		wl.ZIndex = 12
		wl.Parent = b
		UiTheme.Text(wl)
		return b
	end
	local fav = bigButton("Favorite", "⭐", "Favorite", 0.27, Color3.fromRGB(255, 190, 60))
	local like = bigButton("Like", "👍", "Like us", 0.73, Color3.fromRGB(80, 170, 240))
	local hint: TextLabel? = nil

	local done = false
	local function shut()
		if done then
			return
		end
		done = true
		Audio.Play("UiClose")
		local t = TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.1 })
		t:Play()
		t.Completed:Wait()
		card:Destroy()
	end
	close.Activated:Connect(shut)
	UiTheme.Modal(fx, card, function() task.spawn(shut) end, { backdrop = false }) -- B / Backspace / Esc + close hint
	fav.Activated:Connect(function()
		Audio.Play("UiClick")
		if game.PlaceId ~= 0 then
			pcall(function()
				AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
			end)
		end
		task.delay(0.3, shut)
	end)
	like.Activated:Connect(function()
		Audio.Play("UiClick")
		-- no in-game like: show where it is (the 👍 on the game page)
		if not hint then
			local h = Instance.new("TextLabel")
			h.BackgroundTransparency = 1
			h.AnchorPoint = Vector2.new(0.5, 0)
			h.Position = UDim2.new(0.5, 0, 1, 6)
			h.Size = UDim2.new(1, 0, 0, 40)
			h.TextScaled = true
			h.Font = UiTheme.TITLE_FONT
			h.TextColor3 = UiTheme.TEXT
			h.Text = "Tap 👍 on the game page!"
			h.ZIndex = 11
			h.Parent = card
			UiTheme.Text(h)
			hint = h
		end
	end)
	Audio.Play("UiOpen")
	local target = if UiTheme.IsShort() then 0.75 else 1
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
	task.delay(25, shut) -- never in the way for long
end

remote.OnClientEvent:Connect(function(kind: string, diamonds: number?, love: boolean?)
	if kind ~= "Opened" then
		return
	end
	local amount = tonumber(diamonds) or 0
	local big = amount >= (C.Jackpot or 100)
	local L = look
	if L then
		L.openUntil = os.clock() + (if big then 4.5 else 3.2)
		L.hop = if big then 0.8 else 0.45
		L.vel += if big then 420 else 260
		Audio.Play("Chest", L.anchor.Position)
	end
	if big then
		Audio.Play("Win")
	end
	-- one flying Diamond per ~10 (5 at 20, 15 at 150): the burst grows with the roll
	task.delay(0.35, flyDiamonds, math.clamp(math.floor(amount / 10), 4, 15))
	if love == true and C.LoveCard then
		task.delay(C.LoveDelay, loveCard)
	end
end)
