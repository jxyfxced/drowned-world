--!strict
-- Controls screen (brother A 2026-12-10: "controls settings pc, mobile, generic, xbox, ps5 controllers"). Opens from
-- the 🎮 button (PC column, phone menu) or D-pad ← on a controller. Five tabs: PC, Phone, Xbox, PlayStation and
-- Other controller; it opens on the one you are using. Each row is the button's picture, an icon and a word or two.
-- The lists live in PadMap.luau, the same lists Gamepad.client follows, so the screen never tells a different story.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer

local W, H = 600, 470
local ROW_H, CHIP_W = 40, 112

local gui = Instance.new("ScreenGui")
gui.Name = "Controls"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 12 -- over the lobby words (Controls open from Settings, also on the Dock)
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.52)
panel.Size = UDim2.fromOffset(W, H)
panel.Parent = gui

local function setOpen(open: boolean)
	gui.Enabled = open
end
UiTheme.Skin(gui, panel, "Controls", "🎮", function()
	setOpen(false)
end)

local function corner(o: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = o
end

-- Tabs -------------------------------------------------------------------------------------------------

local TABS = {
	{ Name = "PC", Text = "⌨️ PC" },
	{ Name = "Phone", Text = "📱 Phone" },
	{ Name = "Xbox", Text = "Xbox" },
	{ Name = "PlayStation", Text = "PlayStation" },
	{ Name = "Other", Text = "🎮 Other" },
}
local tabRow = Instance.new("Frame")
tabRow.Name = "Tabs"
tabRow.BackgroundTransparency = 1
tabRow.Position = UDim2.fromOffset(16, 34)
tabRow.Size = UDim2.new(1, -32, 0, 44)
tabRow.Parent = panel
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabLayout.Padding = UDim.new(0, 8)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = tabRow

local body = Instance.new("Frame")
body.Name = "Body"
body.BackgroundTransparency = 1
body.Position = UDim2.fromOffset(20, 92)
body.Size = UDim2.new(1, -40, 1, -108)
body.Parent = panel
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.new(0.5, -8, 0, ROW_H)
grid.CellPadding = UDim2.fromOffset(16, 6)
grid.FillDirection = Enum.FillDirection.Vertical
grid.FillDirectionMaxCells = 8
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = body

-- One button picture: a round coloured face button, a dot on a diamond (other controllers), or a key cap.
local function chip(parent: Frame, label: PadMap.Label)
	local holder = Instance.new("Frame")
	holder.Name = "Chip"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(CHIP_W, ROW_H)
	holder.Parent = parent
	if label.Dot then
		-- Four small circles in a diamond; the one to press is big and white.
		local spots = { Top = Vector2.new(0.5, 0.12), Right = Vector2.new(0.88, 0.5), Bottom = Vector2.new(0.5, 0.88), Left = Vector2.new(0.12, 0.5) }
		local box = Instance.new("Frame")
		box.BackgroundColor3 = UiTheme.PLAIN -- a round plate, so the three small dots show on the dark row
		corner(box, ROW_H // 2)
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromOffset(ROW_H - 2, ROW_H - 2)
		box.Parent = holder
		for name, at in spots do
			local on = name == label.Dot
			local d = Instance.new("Frame")
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Position = UDim2.fromScale(at.X, at.Y)
			d.Size = UDim2.fromOffset(if on then 18 else 10, if on then 18 else 10)
			d.BackgroundColor3 = if on then UiTheme.TEXT else UiTheme.SOFT
			d.BackgroundTransparency = if on then 0 else 0.45
			d.Parent = box
			corner(d, 9)
			if on then
				UiTheme.Outline(d, UiTheme.INK, 2)
			end
		end
		return
	end
	local round = label.Color ~= nil
	local cap = Instance.new("TextLabel")
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.5, 0.5)
	cap.Size = if round then UDim2.fromOffset(38, 38) else UDim2.fromOffset(math.clamp(18 + #label.Text * 12, 40, CHIP_W), 34)
	cap.BackgroundColor3 = label.Color or UiTheme.PLAIN
	cap.Font = Enum.Font.GothamBlack
	cap.Text = label.Text
	cap.Parent = holder
	UiTheme.Text(cap, if round then 26 elseif #label.Text > 6 then 15 else 20)
	cap.Font = Enum.Font.GothamBlack -- FredokaOne has no ✕ △ □ ○ glyphs
	corner(cap, if round then 19 else 9)
	UiTheme.Outline(cap, UiTheme.INK, 2)
end

local function row(i: number, label: PadMap.Label, icon: string, word: string)
	local r = Instance.new("Frame")
	r.Name = "Row" .. i
	r.LayoutOrder = i
	r.BackgroundColor3 = UiTheme.ROW
	r.Parent = body
	corner(r, 12)
	chip(r, label)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(CHIP_W + 6, 0)
	t.Size = UDim2.new(1, -CHIP_W - 10, 1, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = `{icon}  {word}`
	t.Parent = r
	UiTheme.Text(t, 20)
end

local tabButtons: { [string]: TextButton } = {}
local current = ""

local function show(name: string)
	current = name
	for _, child in body:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	if name == "PC" or name == "Phone" then
		for i, r in (if name == "PC" then PadMap.PC else PadMap.PHONE) :: { PadMap.Row } do
			row(i, { Text = r.Chip }, r.Icon, r.Word)
		end
	else
		local i = 0
		for _, list in { PadMap.BUILT_IN, PadMap.NORMAL } :: { { PadMap.Bind } } do
			for _, b in list do
				i += 1
				row(i, PadMap.Label(b.Key, name), b.Icon, b.Word)
			end
		end
	end
	for tab, button in tabButtons do
		local on = tab == name
		local k = UiTheme.KINDS[if on then "main" else "info"]
		UiTheme.Gloss(button, k[1], k[2])
		button.TextColor3 = if on then UiTheme.TEXT else UiTheme.SOFT
	end
end

for i, info in TABS do
	local b = Instance.new("TextButton")
	b.Name = info.Name
	b.LayoutOrder = i
	b.Size = UDim2.fromOffset(if info.Name == "PlayStation" then 136 else 112, 40)
	b.Text = info.Text
	b.Parent = tabRow
	UiTheme.Chunky(b, "info")
	UiTheme.Text(b, 18)
	tabButtons[info.Name] = b
	b.Activated:Connect(function()
		show(info.Name)
	end)
end

-- The tab for what you are holding right now.
local function deviceTab(): string
	if HudBus.IsTouch() then
		return "Phone"
	elseif HudBus.IsGamepad() then
		return PadMap.Style()
	end
	return "PC"
end

HudBus.Register("Controls", function()
	if gui.Enabled then
		setOpen(false)
	else
		show(deviceTab())
		setOpen(true)
	end
end)

-- Switch tabs by itself when you pick up another device while it is open.
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	if gui.Enabled and current ~= deviceTab() and (current == "PC" or current == "Phone" or HudBus.IsGamepad()) then
		show(deviceTab())
	end
end)

show("PC")
