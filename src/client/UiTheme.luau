--!strict
-- One look for every menu (A-AI 2026-12-09; brother A: "make way better craft menu and all menus"; art-style.md:
-- bright and fun). Deep sea-blue window, soft top light, gold edge, a fat title ribbon with an icon, a big round ✕,
-- and a little pop when it opens. Panels keep their own content and call:
--   UiTheme.Skin(gui: ScreenGui, panel: Frame, title: string, icon: string, onClose: () -> ())
--   UiTheme.Button(button: GuiButton, kind: "go" | "off" | "plain")  -- green / grey / blue rounded buttons
--   UiTheme.Row(frame: Frame)                                          -- a list row: rounded, lighter
-- Chunky "hit game" look (brother A 2026-12-09 "ForgeUI-style revamp"; recipe in docs/research/forgeui.md; built here
-- for free, no paid tool): glossy top-to-bottom gradients, thick dark outlines, a white shine on the top half,
-- buttons that squash when pressed.
--   UiTheme.Gloss(frame, top, bottom)        -- vertical gradient fill
--   UiTheme.Shine(frame, radius)              -- white shine over the top 45 %
--   UiTheme.Outline(frame, color, thickness)  -- the one dark outline (Border mode, round joins)
--   UiTheme.Pressable(button)                 -- squash + spring when pressed
--   UiTheme.Chunky(button, kind)              -- all of the above; kind "go" | "main" | "info" | "close" | "off"

local TweenService = game:GetService("TweenService")

local UiTheme = {}

-- Theme (brother A 2026-12-10: "blue backgrounds look bad, look at other games"): dark glass panels with a gold
-- edge, like the hits' objective cards (100 Days at Sea) and the Blade Ball dev's "white, not blue" advice: neutral
-- charcoal so the white text and the coloured buttons carry the colour, not the window.
UiTheme.BODY = Color3.fromRGB(26, 26, 32)
UiTheme.BODY_TOP = Color3.fromRGB(52, 50, 58)
UiTheme.ROW = Color3.fromRGB(58, 56, 64)
UiTheme.EDGE = Color3.fromRGB(255, 205, 90)
UiTheme.RIBBON = Color3.fromRGB(255, 140, 60)
UiTheme.GO = Color3.fromRGB(70, 190, 100)
UiTheme.OFF = Color3.fromRGB(95, 105, 115)
UiTheme.PLAIN = Color3.fromRGB(90, 88, 98)
UiTheme.TEXT = Color3.fromRGB(245, 250, 255)
UiTheme.SOFT = Color3.fromRGB(220, 216, 206)
UiTheme.TITLE_FONT = Enum.Font.FredokaOne

local function corner(parent: Instance, r: number)
	local c = parent:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

UiTheme.INK = Color3.fromRGB(24, 22, 28) -- outlines and text strokes
-- top, bottom, outline per kind (forgeui.md: colour means action).
UiTheme.KINDS = {
	go = { Color3.fromRGB(123, 227, 90), Color3.fromRGB(47, 165, 59), Color3.fromRGB(20, 90, 30) },
	main = { Color3.fromRGB(255, 225, 90), Color3.fromRGB(255, 165, 31), Color3.fromRGB(138, 75, 0) },
	info = { Color3.fromRGB(110, 106, 120), Color3.fromRGB(62, 60, 70), Color3.fromRGB(24, 22, 28) }, -- neutral (was blue)
	close = { Color3.fromRGB(255, 122, 122), Color3.fromRGB(224, 59, 59), Color3.fromRGB(122, 20, 20) },
	off = { Color3.fromRGB(170, 180, 190), Color3.fromRGB(110, 120, 132), Color3.fromRGB(50, 56, 64) },
	purple = { Color3.fromRGB(205, 150, 255), Color3.fromRGB(135, 75, 225), Color3.fromRGB(60, 20, 120) },
	tile = { Color3.fromRGB(255, 250, 236), Color3.fromRGB(222, 204, 170), Color3.fromRGB(24, 22, 28) },
}

function UiTheme.Gloss(frame: GuiObject, top: Color3, bottom: Color3)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 0
	local g = frame:FindFirstChild("Gloss") :: UIGradient? or Instance.new("UIGradient")
	g.Name = "Gloss"
	g.Rotation = 90
	-- A light band at the top works as the shine on labels (a child shine would sit over their text).
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top:Lerp(Color3.new(1, 1, 1), 0.3)),
		ColorSequenceKeypoint.new(0.4, top),
		ColorSequenceKeypoint.new(1, bottom),
	})
	g.Parent = frame
end

function UiTheme.Shine(frame: GuiObject, radius: number?)
	if frame:FindFirstChild("Shine") then
		return
	end
	if (frame:IsA("TextLabel") or frame:IsA("TextButton")) and frame.Text ~= "" then
		return -- Gloss's light band is the shine here
	end
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Active = false
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.Position = UDim2.fromOffset(3, 2)
	shine.Size = UDim2.new(1, -6, 0.45, 0)
	shine.ZIndex = frame.ZIndex
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new(0.55, 1)
	g.Parent = shine
	corner(shine, radius or 10)
	shine.Parent = frame
end

function UiTheme.Outline(frame: GuiObject, color: Color3, thickness: number)
	local stroke = frame:FindFirstChild("ThemeStroke") :: UIStroke? or Instance.new("UIStroke")
	stroke.Name = "ThemeStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = color
	stroke.Transparency = 0
	stroke.Thickness = thickness
	stroke.Parent = frame
	return stroke
end

-- Text that reads on any background: white with a dark outline.
function UiTheme.Text(label: TextLabel | TextButton, size: number?)
	label.Font = UiTheme.TITLE_FONT
	label.TextColor3 = UiTheme.TEXT
	if size then
		label.TextSize = size
	end
	local stroke = label:FindFirstChild("TextStroke") :: UIStroke? or Instance.new("UIStroke")
	stroke.Name = "TextStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = UiTheme.INK
	stroke.Thickness = 2
	stroke.Parent = label
end

function UiTheme.Pressable(button: GuiButton)
	if button:FindFirstChild("PressScale") then
		return
	end
	local scale = Instance.new("UIScale")
	scale.Name = "PressScale"
	scale.Parent = button
	button.AutoButtonColor = false
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.9 }):Play()
	end)
	local function up()
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(up)
	button.MouseLeave:Connect(up)
	button.Activated:Connect(up)
end

function UiTheme.Chunky(button: GuiButton, kind: string?)
	local k = UiTheme.KINDS[kind or "info"] or UiTheme.KINDS.info
	UiTheme.Gloss(button, k[1], k[2])
	corner(button, 14)
	UiTheme.Outline(button, k[3], 3)
	UiTheme.Shine(button, 12)
	UiTheme.Pressable(button)
	if button:IsA("TextButton") then
		UiTheme.Text(button)
	end
end

function UiTheme.Button(button: GuiButton, kind: string?)
	-- Old kinds map onto the chunky ones: go = green, off = grey, plain = blue.
	UiTheme.Chunky(button, if kind == "go" then "go" elseif kind == "off" then "off" elseif kind == "main" then "main" else "info")
end

-- An icon button with no box and no outline (brother A 2026-12-10: "better transparent, no outline"): just the
-- picture, its key and word in outlined white text, and a squash when pressed.
function UiTheme.IconButton(button: GuiButton)
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	for _, c in button:GetChildren() do
		if c:IsA("UIGradient") or c.Name == "ThemeStroke" or c.Name == "Shine" then
			c:Destroy()
		end
	end
	UiTheme.Pressable(button)
end

function UiTheme.Row(frame: Frame)
	frame.BackgroundColor3 = UiTheme.ROW
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	corner(frame, 12)
end

function UiTheme.Skin(gui: ScreenGui, panel: Frame, title: string, icon: string, onClose: () -> ())
	panel.BackgroundColor3 = UiTheme.BODY
	panel.BackgroundTransparency = 0.02
	panel.BorderSizePixel = 0
	corner(panel, 20)
	local stroke = Instance.new("UIStroke")
	stroke.Color = UiTheme.INK
	stroke.Thickness = 5
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = panel
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(UiTheme.BODY_TOP, UiTheme.BODY)
	grad.Parent = panel

	-- Title ribbon sits on the top edge, half outside: icon + name.
	local ribbon = Instance.new("TextLabel")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbon.Position = UDim2.new(0.5, 0, 0, 0)
	ribbon.Size = UDim2.fromOffset(math.max(170, 26 * (#title + 3)), 40)
	ribbon.BackgroundColor3 = UiTheme.RIBBON
	ribbon.Font = UiTheme.TITLE_FONT
	ribbon.TextSize = 24
	ribbon.TextColor3 = UiTheme.TEXT
	ribbon.TextStrokeTransparency = 0.6
	ribbon.Text = `{icon}  {title}`
	ribbon.ZIndex = 20
	ribbon.Parent = panel
	corner(ribbon, 14)
	UiTheme.Gloss(ribbon, UiTheme.KINDS.main[1], UiTheme.KINDS.main[2])
	UiTheme.Outline(ribbon, UiTheme.KINDS.main[3], 3)
	UiTheme.Shine(ribbon, 12)
	UiTheme.Text(ribbon, 26)

	-- Big round close button on the top-right corner.
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = UDim2.fromOffset(40, 40)
	close.BackgroundColor3 = Color3.fromRGB(235, 70, 70)
	close.Font = Enum.Font.GothamBlack -- FredokaOne has no ✕ glyph
	close.TextSize = 22
	close.TextColor3 = UiTheme.TEXT
	close.Text = "X"
	close.ZIndex = 21
	close.Parent = panel
	UiTheme.Chunky(close, "close")
	close.Font = Enum.Font.GothamBlack -- FredokaOne has no ✕ glyph
	corner(close, 20)
	close.Activated:Connect(onClose)

	-- Pop in when the menu opens, shrunk to fit small (phone) screens.
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function opened()
		if gui.Enabled and panel.Visible then
			local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
			local size = panel.AbsoluteSize / math.max(scale.Scale, 0.01) -- unscaled size
			local fit = math.min(1, view.Y * 0.86 / math.max(size.Y, 1), view.X * 0.94 / math.max(size.X, 1))
			scale.Scale = fit * 0.85
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
		end
	end
	gui:GetPropertyChangedSignal("Enabled"):Connect(opened) -- panels that switch their ScreenGui
	panel:GetPropertyChangedSignal("Visible"):Connect(opened) -- panels that show / hide their frame
	return ribbon, close
end

-- Wood board look for a skinned panel (driftwood, like the hits' journal books): warm brown body, dark brown edge.
UiTheme.WOOD = Color3.fromRGB(122, 78, 44)
UiTheme.WOOD_DARK = Color3.fromRGB(74, 44, 24)
UiTheme.WOOD_INK = Color3.fromRGB(48, 26, 12)
function UiTheme.Wood(panel: Frame)
	panel.BackgroundColor3 = UiTheme.WOOD
	local grad = panel:FindFirstChildOfClass("UIGradient")
	if grad then
		grad.Color = ColorSequence.new(Color3.fromRGB(150, 100, 58), UiTheme.WOOD)
	end
	local stroke = panel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = UiTheme.WOOD_INK
	end
end

-- A small tab with an arrow that slides a group of buttons off the screen edge and back, so a player can hide the
-- buttons they don't use (brother A 2026-12-09). One choice for all groups, saved: the setting "HideButtons"
-- (ProgressService), read back as the player attribute "SetHideButtons". The tab keeps a red dot when a hidden button
-- has something waiting (call the returned setDot).
--   groups: { {frame, away} }: each frame of buttons and how far it slides to hide; outward / inward: the arrows.
function UiTheme.HideTab(parent: Instance, groups: { { any } }, anchorX: number, pos: UDim2, width: number, outward: string, inward: string): (boolean) -> ()
	local player = game:GetService("Players").LocalPlayer
	local remote = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Progress") :: RemoteEvent
	local homes = {}
	for i, g in groups do
		homes[i] = (g[1] :: GuiObject).Position
	end
	local tab = Instance.new("TextButton")
	tab.Name = "HideTab"
	tab.AnchorPoint = Vector2.new(anchorX, 0)
	tab.Position = pos
	tab.Size = UDim2.fromOffset(width, 30)
	tab.Text = ""
	tab.Parent = parent
	UiTheme.IconButton(tab)
	local arrow = Instance.new("TextLabel")
	arrow.BackgroundTransparency = 1
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.Font = Enum.Font.GothamBlack -- FredokaOne has no arrow glyphs
	arrow.TextSize = 22
	arrow.TextColor3 = UiTheme.TEXT
	arrow.TextStrokeTransparency = 0.2
	arrow.ZIndex = tab.ZIndex + 2
	arrow.Parent = tab
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1 - anchorX, if anchorX == 0 then -2 else 2, 0, 2)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.BackgroundColor3 = Color3.fromRGB(235, 50, 50)
	dot.ZIndex = tab.ZIndex + 3
	dot.Visible = false
	dot.Parent = tab
	corner(dot, 8)
	UiTheme.Outline(dot, Color3.new(1, 1, 1), 2)
	local waiting = false
	local function apply(animate: boolean)
		local hidden = player:GetAttribute("SetHideButtons") == true
		-- the arrow points where the buttons will go: toward the edge to hide, back in to show
		arrow.Text = if hidden then (if #inward > 1 then inward else `{inward}{inward}`) else outward
		dot.Visible = hidden and waiting
		for i, g in groups do
			local frame = g[1] :: GuiObject
			local goal = if hidden then homes[i] + (g[2] :: UDim2) else homes[i]
			if animate then
				TweenService:Create(frame, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = goal }):Play()
			else
				frame.Position = goal
			end
		end
	end
	tab.Activated:Connect(function()
		local hide = player:GetAttribute("SetHideButtons") ~= true
		player:SetAttribute("SetHideButtons", hide) -- show it now; the server saves it and sets the same value
		remote:FireServer("Setting", "HideButtons", hide)
	end)
	player:GetAttributeChangedSignal("SetHideButtons"):Connect(function()
		apply(true)
	end)
	apply(false)
	return function(on: boolean)
		waiting = on
		dot.Visible = on and player:GetAttribute("SetHideButtons") == true
	end
end

return UiTheme
