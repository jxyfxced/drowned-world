--!strict
-- One look for every menu (A-AI 2026-12-09; brother A: "make way better craft menu and all menus"; art-style.md:
-- bright and fun). Deep sea-blue window, soft top light, gold edge, a fat title ribbon with an icon, a big round ✕,
-- and a little pop when it opens. Panels keep their own content and call:
--   UiTheme.Skin(gui: ScreenGui, panel: Frame, title: string, icon: string, onClose: () -> ())
--   UiTheme.Button(button: GuiButton, kind: "go" | "off" | "plain")  -- green / grey / blue rounded buttons
--   UiTheme.Row(frame: Frame)                                          -- a list row: rounded, lighter

local TweenService = game:GetService("TweenService")

local UiTheme = {}

UiTheme.BODY = Color3.fromRGB(22, 52, 82)
UiTheme.BODY_TOP = Color3.fromRGB(38, 92, 132)
UiTheme.ROW = Color3.fromRGB(36, 78, 112)
UiTheme.EDGE = Color3.fromRGB(255, 205, 90)
UiTheme.RIBBON = Color3.fromRGB(255, 140, 60)
UiTheme.GO = Color3.fromRGB(70, 190, 100)
UiTheme.OFF = Color3.fromRGB(95, 105, 115)
UiTheme.PLAIN = Color3.fromRGB(60, 140, 210)
UiTheme.TEXT = Color3.fromRGB(245, 250, 255)
UiTheme.SOFT = Color3.fromRGB(190, 215, 235)
UiTheme.TITLE_FONT = Enum.Font.FredokaOne

local function corner(parent: Instance, r: number)
	local c = parent:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

function UiTheme.Button(button: GuiButton, kind: string?)
	button.BackgroundColor3 = if kind == "go" then UiTheme.GO elseif kind == "off" then UiTheme.OFF else UiTheme.PLAIN
	button.BackgroundTransparency = 0
	button.AutoButtonColor = true
	corner(button, 12)
	local stroke = button:FindFirstChild("ThemeStroke") :: UIStroke? or Instance.new("UIStroke")
	stroke.Name = "ThemeStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.6
	stroke.Thickness = 1.5
	stroke.Parent = button
	if button:IsA("TextButton") then
		button.Font = UiTheme.TITLE_FONT
		button.TextColor3 = UiTheme.TEXT
	end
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
	stroke.Color = UiTheme.EDGE
	stroke.Thickness = 3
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
	local rs = Instance.new("UIStroke")
	rs.Color = UiTheme.EDGE
	rs.Thickness = 2.5
	rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rs.Parent = ribbon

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
	corner(close, 20)
	local cs = Instance.new("UIStroke")
	cs.Color = Color3.new(1, 1, 1)
	cs.Thickness = 2.5
	cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cs.Parent = close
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

return UiTheme
