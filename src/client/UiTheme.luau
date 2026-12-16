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
function UiTheme.Text(label: TextLabel | TextButton, size: number?, thick: number?)
	label.Font = UiTheme.TITLE_FONT
	label.TextColor3 = UiTheme.TEXT
	if size then
		label.TextSize = size
	end
	local stroke = label:FindFirstChild("TextStroke") :: UIStroke? or Instance.new("UIStroke")
	stroke.Name = "TextStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = UiTheme.INK
	stroke.Thickness = thick or 2
	stroke.Parent = label
end

-- A word under a picture button, like the hits: chunky white letters with a thick dark outline, no box.
function UiTheme.Word(label: TextLabel | TextButton, size: number?)
	UiTheme.Text(label, size, 3)
	label.TextStrokeTransparency = 1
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

-- Open panels (brother A 2026-12-12 phone test: "could not close the craft bench except by running away"; the log
-- button, Help!, arrows, tool bar and Sprint drew over the log text). Every full panel registers here:
--   * its ScreenGui draws above the whole HUD while it is open (Config.UI_PHONE.PanelOrder);
--   * a dark layer behind it dims the HUD, and tapping / clicking that layer (outside the panel) closes it;
--   * B (controller) or Esc closes the panel opened last;
--   * Roblox's thumbstick and jump button hide while a panel is open (they drew over the panel's bottom);
--   * Player attribute "PanelOpen" = true while any panel is open (other HUD scripts may hide with it).
-- UiTheme.Modal(gui, panel, onClose, opts?) -- opts.backdrop = false when the panel brings its own dim layer.
local UI = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")) :: any).UI_PHONE
type ModalEntry = { gui: ScreenGui, panel: GuiObject, onClose: () -> (), open: boolean, at: number }
local modals: { ModalEntry } = {}
local baseOrder: { [ScreenGui]: number } = {}
local modalWired = false

-- The ScreenGui the panel sits in right now: a panel can move to another screen (the Settings panel goes onto
-- "SettingsAtSea" at sea), and the raised / dimmed screen must be the one it is really in, or the dark layer drew
-- over the panel (boss 2026-12-14: "blur over settings").
local function curGui(e: ModalEntry): ScreenGui
	local g = e.panel:FindFirstAncestorOfClass("ScreenGui")
	if g then
		e.gui = g
	end
	return e.gui
end

local function isShown(e: ModalEntry): boolean
	curGui(e)
	return e.gui.Enabled and e.panel.Visible and e.panel:IsDescendantOf(game) and e.gui:IsDescendantOf(game)
end

local function topModal(): ModalEntry?
	local best: ModalEntry? = nil
	for _, e in modals do
		if e.open and isShown(e) and (not best or e.at > best.at) then
			best = e
		end
	end
	return best
end

-- One shared dark layer under every open panel (its own ScreenGui, just under the panels' DisplayOrder): the HUD
-- dims, and a tap on it (outside the panel) closes the panel opened last.
local backdropGui: ScreenGui? = nil
local backdrop: TextButton? = nil
local function getBackdrop(): TextButton
	if backdrop then
		return backdrop
	end
	local g = Instance.new("ScreenGui")
	g.Name = "PanelBackdrop"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = UI.PanelOrder - 1
	g.Enabled = false
	g.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local b = Instance.new("TextButton")
	b.Name = "Dim"
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BackgroundTransparency = UI.BackdropDim
	b.BorderSizePixel = 0
	b.Size = UDim2.fromScale(1, 1)
	b.Selectable = false
	b.Parent = g
	b.Activated:Connect(function()
		local e = topModal()
		if e and (e :: any).backdrop ~= false then
			e.onClose()
		end
	end)
	backdropGui, backdrop = g, b
	return b
end

local function syncModals()
	local any, anyDim = false, false
	local openAt: { [ScreenGui]: number } = {}
	for _, e in modals do
		if e.open and isShown(e) then
			any = true
			if (e :: any).backdrop ~= false then
				anyDim = true
				e.gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			end
			openAt[e.gui] = math.max(openAt[e.gui] or 0, e.at)
		elseif e.open then
			e.open = false
		end
	end
	-- open panels draw above the HUD; the one opened last on top
	local order: { ScreenGui } = {}
	for g in openAt do
		table.insert(order, g)
	end
	table.sort(order, function(a, b)
		return (openAt[a] :: number) < (openAt[b] :: number)
	end)
	for rank, g in order do -- (gui = the panel's current screen, curGui)
		if baseOrder[g] == nil then
			baseOrder[g] = g.DisplayOrder
		end
		g.DisplayOrder = math.max(baseOrder[g] :: number, math.min(UI.PanelOrder + rank - 1, 49))
	end
	for g, was in baseOrder do
		if not openAt[g] then
			g.DisplayOrder = was
			baseOrder[g] = nil
		end
	end
	getBackdrop()
	if backdropGui then
		backdropGui.Enabled = anyDim
	end
	local player = game:GetService("Players").LocalPlayer
	if player and (player:GetAttribute("PanelOpen") == true) ~= any then
		player:SetAttribute("PanelOpen", if any then true else nil)
		pcall(function()
			game:GetService("GuiService").TouchControlsEnabled = not any
		end)
	end
end

local function wireModalKeys()
	if modalWired then
		return
	end
	modalWired = true
	game:GetService("UserInputService").InputBegan:Connect(function(input)
		local k = input.KeyCode
		if k ~= Enum.KeyCode.ButtonB and k ~= Enum.KeyCode.Escape and k ~= Enum.KeyCode.Backspace then
			return
		end
		-- Backspace (the PC close key: Roblox's own menu usually takes Esc) never while typing in a box
		if k == Enum.KeyCode.Backspace and game:GetService("UserInputService"):GetFocusedTextBox() then
			return
		end
		local e = topModal()
		if not e then
			return
		end
		-- a panel that handles B itself may already have closed: only close what is still open
		task.defer(function()
			if e.open and isShown(e) then
				e.onClose()
			end
		end)
	end)
end

-- "Press or tap X to close" (boss 2026-12-14): a small line under every open panel, by device, swapping live with
-- UserInputService.PreferredInput: controller = the real B button picture, PC = a Backspace key cap, phone = "Tap ✕".
-- B / Esc close the panel opened last (wireModalKeys); the ✕ tap is the panel's own close button.
function UiTheme.CloseHint(panel: GuiObject)
	if panel:FindFirstChild("CloseHint") then
		return
	end
	local UIS = game:GetService("UserInputService")
	local row = Instance.new("Frame")
	row.Name = "CloseHint"
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 1, 8)
	row.Size = UDim2.fromOffset(0, 26)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.BackgroundColor3 = Color3.new(0, 0, 0)
	row.BackgroundTransparency = 0.45
	row.ZIndex = 30
	row.Parent = panel
	corner(row, 13)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = row
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local function word(order: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromOffset(0, 22)
		l.Font = Enum.Font.GothamBold
		l.TextSize = 15
		l.TextColor3 = Color3.new(1, 1, 1)
		l.LayoutOrder = order
		l.ZIndex = 31
		l.Parent = row
		return l
	end
	local first, last = word(1), word(4)
	last.Text = "to close"
	local pic = Instance.new("ImageLabel")
	pic.BackgroundTransparency = 1
	pic.Size = UDim2.fromOffset(22, 22)
	pic.LayoutOrder = 2
	pic.ZIndex = 31
	pic.Parent = row
	local key = word(3)
	key.BackgroundTransparency = 0
	key.BackgroundColor3 = Color3.fromRGB(240, 240, 240)
	key.TextColor3 = Color3.fromRGB(30, 30, 30)
	key.TextSize = 13
	corner(key, 5)
	local kp = Instance.new("UIPadding")
	kp.PaddingLeft, kp.PaddingRight = UDim.new(0, 5), UDim.new(0, 5)
	kp.Parent = key
	local function refresh()
		local kind = (UIS :: any).PreferredInput
		if kind == Enum.PreferredInput.Gamepad then
			first.Text = "Press"
			local ok, img = pcall(UIS.GetImageForKeyCode, UIS, Enum.KeyCode.ButtonB)
			pic.Image = if ok and img then img else ""
			pic.Visible = true
			key.Visible = pic.Image == ""
			key.Text = "B"
		elseif kind == Enum.PreferredInput.Touch then
			first.Text = "Tap"
			pic.Visible = false
			key.Visible = true
			key.Text = "X"
		else
			first.Text = "Press"
			pic.Visible = false
			key.Visible = true
			key.Text = "Backspace" -- Roblox's own menu takes Esc (and blurs the screen); Esc still closes if it gets through
		end
	end
	refresh()
	pcall(function()
		UIS:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	end)
end

function UiTheme.Modal(gui: ScreenGui, panel: GuiObject, onClose: () -> (), opts: { backdrop: boolean? }?)
	wireModalKeys()
	local entry: ModalEntry = { gui = gui, panel = panel, onClose = onClose, open = false, at = 0 };
	(entry :: any).backdrop = not (opts and opts.backdrop == false)
	table.insert(modals, entry)
	-- the panel's top frame inside the gui (a panel may sit inside a holder frame)
	local top: GuiObject = panel
	while top.Parent and top.Parent ~= gui and top.Parent:IsA("GuiObject") do
		top = top.Parent :: GuiObject
	end
	-- The panel draws over the rest of its own gui (the Dock's PLAY drew over the Classes panel): its gui sorts by
	-- sibling and the panel's frame goes on top.
	if (entry :: any).backdrop then
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		if top.ZIndex < 50 then
			top.ZIndex = 50
		end
	end
	local function update()
		local shown = isShown(entry)
		if shown and not entry.open then
			entry.at = os.clock()
		end
		entry.open = shown
		syncModals()
	end
	gui:GetPropertyChangedSignal("Enabled"):Connect(update)
	panel:GetPropertyChangedSignal("Visible"):Connect(update)
	local watched: { [ScreenGui]: boolean } = { [gui] = true }
	panel.AncestryChanged:Connect(function()
		local g = panel:FindFirstAncestorOfClass("ScreenGui")
		if g then
			if (entry :: any).backdrop then
				g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			end
			if not watched[g] then
				watched[g] = true
				g:GetPropertyChangedSignal("Enabled"):Connect(update)
			end
		end
		update()
	end)
	UiTheme.CloseHint(top)
	if top ~= panel then
		top:GetPropertyChangedSignal("Visible"):Connect(update)
	end
	update()
	return entry
end

-- A short screen (a landscape phone): Config.UI_PHONE.ShortHeight, judged by the viewport, never by TouchEnabled.
function UiTheme.IsShort(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and cam.ViewportSize.Y < UI.ShortHeight
end

-- How much of the screen a panel may fill (fitX, fitY): clamped so panels never cover top bars, hotbars, or side buttons.
function UiTheme.PanelFit(): (number, number)
	if UiTheme.IsShort() then
		return math.min(UI.PanelFitX, 0.70), math.min(UI.PanelFitY, 0.72)
	end
	return math.min(UI.PanelFitXBig, 0.80), math.min(UI.PanelFitYBig, 0.72)
end

-- Keeps a panel's X big enough for a thumb whatever the panel's scale, and inside the panel's top-right corner.
function UiTheme.ThumbClose(close: GuiObject, scale: number)
	local px = math.max(40, UI.CloseMinPx / math.max(scale, 0.05))
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Size = UDim2.fromOffset(px, px)
	close.Position = UDim2.new(1, -px * 0.32, 0, px * 0.32)
	if close:IsA("TextButton") then
		close.TextSize = math.floor(px * 0.55)
	end
	local c = close:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(0.5, 0)
	end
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
	-- an open menu frees the mouse in first person (CameraView.client), so it can be clicked; only while it is open,
	-- or a hidden panel would keep the mouse free in first person too
	local function syncCloseModal()
		local cur = panel:FindFirstAncestorOfClass("ScreenGui")
		close.Modal = cur ~= nil and cur.Enabled and panel.Visible
	end
	syncCloseModal()
	panel:GetPropertyChangedSignal("Visible"):Connect(syncCloseModal)
	close.Parent = panel
	UiTheme.Chunky(close, "close")
	close.Font = Enum.Font.GothamBlack -- FredokaOne has no ✕ glyph
	corner(close, 20)
	close.Activated:Connect(onClose)

	-- Pop in when the menu opens, shrunk to fit any viewport cleanly without covering top bars or hotbars.
	local scale = panel:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = panel
	local sizeConstraint = panel:FindFirstChildOfClass("UISizeConstraint") or Instance.new("UISizeConstraint")
	sizeConstraint.Parent = panel

	local function computeFit(): number
		local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local fx, fy = UiTheme.PanelFit()
		-- Keep generous room for the top ribbon + bottom close hint + hotbar/top bar
		local maxW = math.max(260, math.floor(view.X * fx))
		local maxH = math.max(220, math.floor(math.min(view.Y * fy, view.Y - 96)))
		sizeConstraint.MaxSize = Vector2.new(math.max(maxW, panel.Size.X.Offset), math.max(maxH, panel.Size.Y.Offset))
		local baseW = if panel.Size.X.Offset > 0 then panel.Size.X.Offset else (panel.AbsoluteSize.X / math.max(scale.Scale, 0.01))
		local baseH = if panel.Size.Y.Offset > 0 then panel.Size.Y.Offset else (panel.AbsoluteSize.Y / math.max(scale.Scale, 0.01))
		return math.min(1, maxH / math.max(baseH, 1), maxW / math.max(baseW, 1))
	end

	local function fitNow(animate: boolean)
		local cur = panel:FindFirstAncestorOfClass("ScreenGui")
		syncCloseModal()
		if cur and cur.Enabled and panel.Visible then
			local fit = computeFit()
			UiTheme.ThumbClose(close, fit)
			if animate then
				scale.Scale = fit * 0.88
				TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
			else
				scale.Scale = fit
			end
		end
	end

	local watchedGuis: { [ScreenGui]: boolean } = { [gui] = true }
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		fitNow(true)
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		fitNow(true)
	end)
	panel.AncestryChanged:Connect(function()
		local cur = panel:FindFirstAncestorOfClass("ScreenGui")
		if cur and not watchedGuis[cur] then
			watchedGuis[cur] = true
			cur:GetPropertyChangedSignal("Enabled"):Connect(function()
				fitNow(true)
			end)
		end
		fitNow(false)
	end)
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			fitNow(false)
		end)
	end
	UiTheme.Modal(gui, panel, onClose)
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
	UiTheme.PlankTexture(panel)
end

-- Subtle weathered wood-plank grain & seam lines + nautical inner border so panels never look like flat solid rectangles.
function UiTheme.PlankTexture(panel: Frame)
	if panel:FindFirstChild("PlankTex") then
		return
	end
	local holder = Instance.new("Frame")
	holder.Name = "PlankTex"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	holder.ZIndex = 0
	holder.Parent = panel
	corner(holder, 20)

	-- Horizontal weathered wood plank seams + subtle top highlight per plank
	for i = 1, 5 do
		local y = i / 6
		local seam = Instance.new("Frame")
		seam.Name = "PlankSeam" .. i
		seam.Position = UDim2.fromScale(0, y)
		seam.Size = UDim2.new(1, 0, 0, 2)
		seam.BackgroundColor3 = UiTheme.WOOD_INK
		seam.BackgroundTransparency = 0.72
		seam.BorderSizePixel = 0
		seam.ZIndex = 0
		seam.Parent = holder

		local sheen = Instance.new("Frame")
		sheen.Name = "PlankSheen" .. i
		sheen.Position = UDim2.new(0, 0, y, 2)
		sheen.Size = UDim2.new(1, 0, 0, 2)
		sheen.BackgroundColor3 = Color3.fromRGB(255, 224, 178)
		sheen.BackgroundTransparency = 0.86
		sheen.BorderSizePixel = 0
		sheen.ZIndex = 0
		sheen.Parent = holder
	end

	-- Recessed coastal timber inner frame border + corner brass rivets
	local inner = Instance.new("Frame")
	inner.Name = "InnerTrim"
	inner.Position = UDim2.fromOffset(8, 8)
	inner.Size = UDim2.new(1, -16, 1, -16)
	inner.BackgroundTransparency = 1
	inner.ZIndex = 0
	inner.Parent = holder
	corner(inner, 14)
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(255, 220, 148)
	st.Thickness = 2
	st.Transparency = 0.72
	st.Parent = inner
end

-- Crew-style bright ocean-blue glossy outlined title banner (+ optional gold right pill chip).
function UiTheme.CrewBanner(parent: Frame, titleText: string, rightText: string?): (Frame, TextLabel, TextLabel?)
	local holder = Instance.new("Frame")
	holder.Name = "CrewBanner"
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(18, 28)
	holder.Size = UDim2.new(1, -36, 0, 44)
	holder.ZIndex = 2
	holder.Parent = parent

	local hasRight = rightText ~= nil and rightText ~= ""
	local flag = Instance.new("Frame")
	flag.Name = "Banner"
	flag.AnchorPoint = Vector2.new(0, 0.5)
	flag.Position = UDim2.fromScale(0, 0.5)
	flag.Size = if hasRight then UDim2.new(1, -138, 1, 0) else UDim2.fromScale(1, 1)
	flag.ZIndex = 2
	flag.Parent = holder
	UiTheme.Gloss(flag, Color3.fromRGB(80, 190, 240), Color3.fromRGB(30, 120, 200))
	UiTheme.Outline(flag, UiTheme.WOOD_INK, 3)
	corner(flag, 12)
	UiTheme.Shine(flag, 10)

	local txt = Instance.new("TextLabel")
	txt.Name = "BannerText"
	txt.BackgroundTransparency = 1
	txt.Position = UDim2.fromOffset(12, 4)
	txt.Size = UDim2.new(1, -24, 1, -8)
	txt.TextScaled = true
	txt.Text = titleText
	txt.ZIndex = 3
	txt.Parent = flag
	UiTheme.Text(txt, nil, 3)

	local chip: TextLabel? = nil
	if hasRight then
		local c = Instance.new("TextLabel")
		c.Name = "RightChip"
		c.AnchorPoint = Vector2.new(1, 0.5)
		c.Position = UDim2.fromScale(1, 0.5)
		c.Size = UDim2.fromOffset(128, 38)
		c.TextScaled = true
		c.Text = rightText :: string
		c.ZIndex = 3
		c.Parent = holder
		UiTheme.Gloss(c, UiTheme.KINDS.main[1], UiTheme.KINDS.main[2])
		UiTheme.Outline(c, UiTheme.KINDS.main[3], 3)
		corner(c, 12)
		UiTheme.Text(c, nil, 2.5)
		chip = c
	end

	return holder, txt, chip
end

-- Story looks (brother A 2026-12-10: "theme it off the story, not only colour: where a book matters, the book is the
-- UI; keep it simple"). Each menu looks like the thing it is in Sunny Bay, after UiTheme.Skin:
--   canvas = your Bag, a canvas duffel with a stitched seam and a leather tag
--   tide   = the Fish Book, a waterproof fishing guide (Old Gil's tide chart blue)
--   paper  = a Bottle note, an old page with a strip of tape for its title
--   radio  = the Crew, a walkie-talkie: dark plastic and a green screen for its title (Juno's radio)
--   cork   = the Dock's notice board (the marina): cork with coloured pins
--   wood   = the workbench / the Dock's boards
-- (The Log is already a paper logbook of its own, ShipsLog.client.)
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local STORY = {
	canvas = { body = rgb(172, 148, 100), top = rgb(198, 176, 126), edge = rgb(70, 54, 32), tag = { rgb(178, 104, 58), rgb(132, 70, 36), rgb(66, 34, 16) }, seam = rgb(224, 208, 168) },
	tide = { body = rgb(188, 220, 230), top = rgb(220, 240, 245), edge = rgb(36, 78, 98), tag = { rgb(72, 156, 196), rgb(40, 104, 146), rgb(18, 48, 68) }, ink = true },
	paper = { body = rgb(228, 212, 172), top = rgb(244, 234, 206), edge = rgb(122, 92, 54), tag = { rgb(240, 228, 170), rgb(222, 206, 146), rgb(150, 126, 76) }, ink = true, tape = true },
	radio = { body = rgb(42, 46, 42), top = rgb(66, 72, 64), edge = rgb(16, 18, 16), tag = { rgb(150, 232, 120), rgb(78, 170, 70), rgb(18, 46, 18) }, lcd = true },
	cork = { body = rgb(190, 142, 88), top = rgb(212, 166, 110), edge = rgb(86, 56, 28), tag = { rgb(250, 242, 222), rgb(226, 212, 180), rgb(86, 56, 28) }, pins = true },
	wood = { body = rgb(122, 78, 44), top = rgb(150, 100, 58), edge = rgb(48, 26, 12), tag = nil },
}
local INK_BROWN = rgb(58, 40, 24)
function UiTheme.Story(panel: Frame, kind: string)
	local s = STORY[kind]
	if not s then
		return
	end
	panel.BackgroundColor3 = s.body
	local grad = panel:FindFirstChildOfClass("UIGradient")
	if grad then
		grad.Color = ColorSequence.new(s.top, s.body)
	end
	local stroke = panel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = s.edge
	end
	if kind == "wood" then
		UiTheme.PlankTexture(panel)
	end
	local ribbon = panel:FindFirstChild("Ribbon") :: TextLabel?
	if ribbon and s.tag then
		UiTheme.Gloss(ribbon, s.tag[1], s.tag[2])
		UiTheme.Outline(ribbon, s.tag[3], 3)
		if s.lcd or s.tape or s.pins then -- dark letters on a light screen / tape / card
			ribbon.TextColor3 = s.tag[3]
			local ts = ribbon:FindFirstChild("TextStroke") :: UIStroke?
			if ts then
				ts.Transparency = 1
			end
		end
		if s.tape then
			ribbon.Rotation = -3
			ribbon.BackgroundTransparency = 0.08
		end
		local shine = ribbon:FindFirstChild("Shine")
		if shine and (s.tape or s.lcd) then
			shine:Destroy()
		end
	end
	if s.seam then -- a stitched seam just inside the edge
		local seam = Instance.new("Frame")
		seam.Name = "Seam"
		seam.BackgroundTransparency = 1
		seam.Position = UDim2.fromOffset(7, 7)
		seam.Size = UDim2.new(1, -14, 1, -14)
		seam.ZIndex = 0
		seam.Parent = panel
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 15)
		c.Parent = seam
		local st = Instance.new("UIStroke")
		st.Color = s.seam
		st.Thickness = 2
		st.Transparency = 0.35
		st.Parent = seam
	end
	if s.pins then -- four push pins hold the card to the board
		for i, at in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			local pin = Instance.new("Frame")
			pin.Name = "Pin"
			pin.AnchorPoint = Vector2.new(0.5, 0.5)
			pin.Position = UDim2.new(at.X, if at.X == 0 then 16 else -16, at.Y, if at.Y == 0 then 16 else -16)
			pin.Size = UDim2.fromOffset(12, 12)
			pin.BackgroundColor3 = ({ rgb(220, 60, 60), rgb(60, 130, 220), rgb(240, 200, 60), rgb(70, 170, 90) })[i]
			pin.ZIndex = 19
			pin.Parent = panel
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = pin
			local st = Instance.new("UIStroke")
			st.Color = s.edge
			st.Thickness = 1.5
			st.Parent = pin
		end
	end
	if s.ink then -- on paper, plain light words turn to brown ink (outlined words stay as they are)
		local function inkify(d: Instance)
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and not d:FindFirstChild("TextStroke") and d ~= ribbon then
				local c = d.TextColor3
				if (c.R + c.G + c.B) / 3 > 0.62 and d.TextStrokeTransparency >= 0.9 then
					local parent = d.Parent
					-- only words that sit on the page itself (not inside a dark row or button)
					if parent == panel or (parent and parent:IsA("GuiObject") and parent.BackgroundTransparency > 0.9) then
						d.TextColor3 = INK_BROWN
					end
				end
			end
		end
		for _, d in panel:GetDescendants() do
			inkify(d)
		end
		panel.DescendantAdded:Connect(function(d)
			task.defer(inkify, d)
		end)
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
			local home = if g[3] then (g[3] :: () -> UDim2)() else homes[i] -- optional: a home that moves with the screen
			local goal = if hidden then home + (g[2] :: UDim2) else home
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
