--!strict
-- Ship's log on J (ideas.md #2): one journal with tabs Tips, Log, Fish, Builds, Guide, Career. Display only.
--   Log    = lines the server writes (Remotes.ShipsLog "All" / "Entry"); newest first.
--   Fish   = every species from Config.FISH_TYPES ("???" until caught); the button opens the fish logbook (H) to eat.
--   Builds = Config.CRAFT_RECIPES with costs; "Track" asks the server to pin one (Player attribute "TrackedRecipe").
--   Guide  = picture glossary (Config.GLOSSARY_GROUPS / GLOSSARY), every entry shown from the start.
--   Career = saved lifetime totals (Config.CAREER_TILES) from Remotes.Progress "State" (ProgressService); opening it
--            asks "Hello" so the numbers are fresh. "This run" line = Player attribute RunDay.
-- The tracker (pinned recipe, have/need per item) sits above the right-edge buttons while a recipe is tracked.
-- TODO(brother): waterlogged-journal art, page-turn sound, Bestiary tab once there is more than one enemy,
-- "complete a tab for a reward" (ideas.md #2) needs a saved "claimed" flag first.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local logEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ShipsLog") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

type Entry = { Day: number, Text: string }
type Recipe = { Name: string, Tier: number, Amount: number, Cost: { [string]: number } }
type FishType = { Weight: number, Food: number, Time: string }

-- The kid's notebook (brother A 2026-12-12: "Ship's Log -> a kid's notebook. The story is a kid looking for their
-- mom, with a backpack"): a spiral notebook out of the backpack. Lined paper with a red margin, a spiral along the
-- top, words in a handwriting font, coloured sticky-note tabs, the Guide's pictures as taped photos, buttons drawn
-- like pencil boxes. Little text (CLAUDE.md "Simple enough for young kids"; things look like what they are).
local PAPER = Color3.fromRGB(252, 250, 240)
local LINE = Color3.fromRGB(160, 200, 235)
local MARGIN = Color3.fromRGB(235, 120, 120)
local INK = Color3.fromRGB(40, 55, 110) -- blue ballpoint
local PENCIL = Color3.fromRGB(70, 70, 78)
local DARK = Color3.fromRGB(25, 25, 31)
local LIGHT = Color3.fromRGB(235, 245, 255)
local HAND = Enum.Font.PatrickHand -- handwriting
local MARKER = Enum.Font.PermanentMarker -- the title, written in marker on the cover page
local TABS = { "Tips", "Log", "Fish", "Builds", "Guide", "Career" }
-- what each sticky note says (short words a kid reads) and its colour
local TAB_WORD: { [string]: string } = { Tips = "Tips", Log = "Diary", Fish = "Fish", Builds = "Builds", Guide = "Guide", Career = "Me" }
local TAB_COLOR: { [string]: Color3 } = {
	Tips = Color3.fromRGB(255, 236, 120), Log = Color3.fromRGB(255, 170, 200), Fish = Color3.fromRGB(150, 220, 255),
	Builds = Color3.fromRGB(170, 235, 150), Guide = Color3.fromRGB(255, 190, 120), Career = Color3.fromRGB(210, 180, 255),
}
local ROW = 26 -- px between the ruled lines; one handwritten line sits on each

local recipes = Config.CRAFT_RECIPES :: { Recipe }
local fishTypes = Config.FISH_TYPES :: { [string]: FishType }
local fishOrder = {}
for name in fishTypes do
	table.insert(fishOrder, name)
end
table.sort(fishOrder, function(a, b)
	return fishTypes[a].Weight > fishTypes[b].Weight
end)

local entries: { Entry } = {}
local currentTab = "Log"

local function num(value: any): number
	return if typeof(value) == "number" then value else 0
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, text: string, height: number, order: number, bold: boolean?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, -8, 0, math.max(ROW, math.ceil(height / ROW) * ROW))
	l.LayoutOrder = order
	l.Font = HAND
	l.TextSize = if bold then 22 else 20
	l.TextColor3 = INK
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Bottom
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
	-- whole ruled lines: a long line wraps onto the next ruled line, never between two
	task.defer(function()
		local w = l.AbsoluteSize.X
		local s = l.AbsoluteSize.Y / math.max(1, l.Size.Y.Offset) -- the panel's scale
		if w > 0 and s > 0 then
			local need = game:GetService("TextService"):GetTextSize(l.Text, l.TextSize, l.Font, Vector2.new(w / s, 10000)).Y
			l.Size = UDim2.new(l.Size.X, UDim.new(0, math.max(l.Size.Y.Offset, math.ceil((need + 4) / ROW) * ROW)))
		end
	end)
	return l
end

-- Panel ---------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "ShipsLog"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.53)
panel.Size = UDim2.fromOffset(560, 410)
panel.BackgroundColor3 = PAPER
panel.Visible = false
panel.Parent = gui
corner(panel, 10)
local paperEdge = Instance.new("UIStroke")
paperEdge.Color = Color3.fromRGB(200, 190, 165)
paperEdge.Thickness = 3
paperEdge.Parent = panel
local panelScale = Instance.new("UIScale")
panelScale.Parent = panel

-- The ruled lines and the red margin (drawn on the paper, under the words).
local ruled = Instance.new("Frame")
ruled.Name = "Ruled"
ruled.BackgroundTransparency = 1
ruled.Position = UDim2.fromOffset(0, 92)
ruled.Size = UDim2.new(1, 0, 1, -100)
ruled.ClipsDescendants = true
ruled.Parent = panel
for i = 0, 14 do
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.BorderSizePixel = 0
	line.BackgroundColor3 = LINE
	line.Position = UDim2.fromOffset(0, 6 + ROW + i * ROW)
	line.Size = UDim2.new(1, 0, 0, 2)
	line.Parent = ruled
end
local margin = Instance.new("Frame")
margin.Name = "Margin"
margin.BorderSizePixel = 0
margin.BackgroundColor3 = MARGIN
margin.Position = UDim2.new(0, 44, 0, -92)
margin.Size = UDim2.new(0, 2, 1, 100)
margin.Parent = ruled

-- The spiral along the top: rings over the edge, a punched hole under each.
for i = 0, 15 do
	local x = 26 + i * 34
	local hole = Instance.new("Frame")
	hole.Name = "Hole"
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromOffset(x, 12)
	hole.Size = UDim2.fromOffset(10, 10)
	hole.BackgroundColor3 = Color3.fromRGB(60, 60, 66)
	hole.Parent = panel
	corner(hole, 5)
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 1)
	ring.Position = UDim2.fromOffset(x, 13)
	ring.Size = UDim2.fromOffset(8, 22)
	ring.BackgroundColor3 = Color3.fromRGB(190, 195, 205)
	ring.ZIndex = 3
	ring.Parent = panel
	corner(ring, 4)
	local rs = Instance.new("UIStroke")
	rs.Color = Color3.fromRGB(90, 95, 105)
	rs.Thickness = 1.5
	rs.Parent = ring
end

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(20, 18)
title.Size = UDim2.fromOffset(230, 34)
title.Font = MARKER
title.TextSize = 26
title.TextColor3 = INK
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "My Notebook"
title.Rotation = -2
title.Parent = panel
-- a pencil doodle in the corner: the story in one line (a kid looking for Mom)
local doodle = Instance.new("TextLabel")
doodle.Name = "Doodle"
doodle.BackgroundTransparency = 1
doodle.AnchorPoint = Vector2.new(1, 1)
doodle.Position = UDim2.new(1, -14, 1, -6)
doodle.Size = UDim2.fromOffset(150, 24)
doodle.Font = HAND
doodle.TextSize = 18
doodle.TextColor3 = Color3.fromRGB(220, 80, 110)
doodle.TextXAlignment = Enum.TextXAlignment.Right
doodle.Text = "find Mom ♥"
doodle.Rotation = -4
doodle.ZIndex = 4
doodle.Parent = panel

local close = Instance.new("TextButton")
close.Name = "Close"
close.Size = UDim2.fromOffset(40, 40)
close.Text = "X"
close.ZIndex = 6
close.Parent = panel
UiTheme.Chunky(close, "close")
close.Font = Enum.Font.GothamBlack

-- Sticky-note tabs along the top, right of the title.
local tabBar = Instance.new("Frame")
tabBar.Name = "Tabs"
tabBar.BackgroundTransparency = 1
tabBar.Position = UDim2.fromOffset(14, 54)
tabBar.Size = UDim2.new(1, -28, 0, 34)
tabBar.Parent = panel
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
tabLayout.Parent = tabBar

local page = Instance.new("ScrollingFrame")
page.Name = "Page"
page.Position = UDim2.fromOffset(52, 94)
page.Size = UDim2.new(1, -64, 1, -124)
page.BackgroundTransparency = 1
page.BorderSizePixel = 0
page.ScrollBarThickness = 6
page.ScrollBarImageColor3 = PENCIL
page.AutomaticCanvasSize = Enum.AutomaticSize.Y
page.CanvasSize = UDim2.new()
page.ZIndex = 2
page.Parent = panel
local pagePad = Instance.new("UIPadding")
pagePad.PaddingLeft = UDim.new(0, 4)
pagePad.PaddingTop = UDim.new(0, 4)
pagePad.PaddingBottom = UDim.new(0, 8)
pagePad.Parent = page
local pageLayout = Instance.new("UIListLayout")
pageLayout.Padding = UDim.new(0, 0)
pageLayout.SortOrder = Enum.SortOrder.LayoutOrder
pageLayout.Parent = page
-- the ruled lines scroll with the words
page:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
	ruled.Position = UDim2.fromOffset(0, 92 - page.CanvasPosition.Y % ROW)
end)

-- Smaller on a phone, and the X stays thumb-sized (UiTheme.PanelFit / ThumbClose).
local function fitPanel()
	local cam = workspace.CurrentCamera
	local view = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local fx, fy = UiTheme.PanelFit()
	local fit = math.min(1, view.X * fx / 560, view.Y * fy / 410)
	panelScale.Scale = fit
	UiTheme.ThumbClose(close, fit)
end
fitPanel()

local tabButtons: { [string]: TextButton } = {}

local function clearPage()
	for _, child in page:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function smallButton(parent: Instance, text: string, order: number): TextButton
	-- a word in a box drawn with a pencil (a little crooked)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(200, ROW + 4)
	b.LayoutOrder = order
	b.BackgroundColor3 = Color3.fromRGB(255, 244, 170)
	b.BackgroundTransparency = 0.1
	b.TextColor3 = INK
	b.Font = HAND
	b.TextSize = 20
	b.Text = text
	b.Rotation = -1
	b.Parent = parent
	corner(b, 4)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = PENCIL
	s.Thickness = 2
	s.Parent = b
	UiTheme.Pressable(b)
	return b
end

local function costText(cost: { [string]: number }): string
	local names = {}
	for item in cost do
		table.insert(names, item)
	end
	table.sort(names)
	local parts = {}
	for _, item in names do
		table.insert(parts, `{cost[item]} {item}`)
	end
	return table.concat(parts, ", ")
end

local render: (resetScroll: boolean?) -> ()

local renderers: { [string]: () -> () } = {}

renderers.Tips = function()
	for i, tip in Config.SHIPSLOG_TIPS :: { string } do
		label(page, `• {tip}`, 38, i)
	end
	-- Story intro again (StoryService answers "Replay" with "Intro").
	local storyRemote = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Story")
	if storyRemote then
		local replay = smallButton(page, "▶ Watch the story", #(Config.SHIPSLOG_TIPS :: { string }) + 1)
		replay.Name = "ReplayIntro"
		replay.Activated:Connect(function()
			(storyRemote :: RemoteEvent):FireServer("Replay")
		end)
	end
end

renderers.Log = function()
	if #entries == 0 then
		label(page, "Nothing written yet...", 24, 1)
		return
	end
	for i = #entries, 1, -1 do
		local e = entries[i]
		label(page, `Day {e.Day}: {e.Text}`, 22, #entries - i + 1)
	end
end

renderers.Fish = function()
	local found = 0
	for _, name in fishOrder do
		if num(player:GetAttribute(`Fish_{name}`)) > 0 then
			found += 1
		end
	end
	label(page, `🐟 {found} / {#fishOrder} found`, 24, 0, true)
	for i, name in fishOrder do
		local caught = num(player:GetAttribute(`Fish_{name}`))
		local info = fishTypes[name]
		local text = if caught > 0 then `✓ {name} x{caught}  ({info.Time})` else `? ? ?  ({info.Time})`
		label(page, text, 22, i)
	end
	local open = smallButton(page, "🐟 Eat fish", #fishOrder + 1)
	open.Activated:Connect(function()
		HudBus.Toggle("Logbook")
	end)
end

renderers.Builds = function()
	local tracked = player:GetAttribute("TrackedRecipe")
	for i, recipe in recipes do
		local row = Instance.new("Frame")
		row.Name = recipe.Name
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -8, 0, ROW * 2)
		row.BackgroundTransparency = 1
		row.Parent = page
		local where = if recipe.Tier == 0 then "by hand" else `bench 🔥{recipe.Tier}`
		local text = label(row, `{recipe.Name}  ({where})\n{costText(recipe.Cost)}`, ROW * 2, 0, false)
		text.Size = UDim2.new(1, -110, 1, 0)
		local track = smallButton(row, if tracked == recipe.Name then "Untrack" else "Track", 0)
		track.Name = "Track"
		track.AnchorPoint = Vector2.new(1, 0.5)
		track.Position = UDim2.new(1, 0, 0.5, 0)
		track.Size = UDim2.fromOffset(96, 30)
		track.Activated:Connect(function()
			logEvent:FireServer("Track", if player:GetAttribute("TrackedRecipe") == recipe.Name then "" else recipe.Name)
		end)
	end
end

-- Cards (Guide and Career): a big icon, a bold line and a small line, in a grid.
local function grid(order: number, cell: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = "Grid"
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, -8, 0, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = order
	local g = Instance.new("UIGridLayout")
	g.CellSize = cell
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = f
	f.Parent = page
	return f
end

-- A taped photo (Guide and Me cards): a white instant photo, a little crooked, with a strip of tape on top; the
-- picture in the photo, the name and a short line handwritten under it.
local function card(parent: Instance, order: number, icon: string, big: string, small: string, bigSize: number)
	local holder = Instance.new("Frame")
	holder.Name = "Card"
	holder.LayoutOrder = order
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local c = Instance.new("Frame")
	c.Name = "Photo"
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = UDim2.fromScale(0.5, 0.5)
	c.Size = UDim2.new(1, -8, 1, -8)
	c.BackgroundColor3 = Color3.new(1, 1, 1)
	c.Rotation = if order % 2 == 0 then 2 else -2
	c.Parent = holder
	corner(c, 3)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(150, 145, 130)
	edge.Thickness = 1.5
	edge.Parent = c
	local shot = Instance.new("TextLabel") -- the "photo": a sky-blue square with the picture in it
	shot.Name = "Icon"
	shot.Position = UDim2.fromOffset(6, 6)
	shot.Size = UDim2.new(0, 48, 1, -12)
	shot.BackgroundColor3 = Color3.fromRGB(190, 225, 245)
	shot.BorderSizePixel = 0
	shot.Font = Enum.Font.GothamBold
	shot.TextScaled = true
	shot.Text = icon
	shot.Parent = c
	local tape = Instance.new("Frame")
	tape.Name = "Tape"
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.new(0.5, 0, 0, 0)
	tape.Size = UDim2.fromOffset(46, 14)
	tape.BackgroundColor3 = Color3.fromRGB(250, 235, 160)
	tape.BackgroundTransparency = 0.25
	tape.BorderSizePixel = 0
	tape.Rotation = if order % 2 == 0 then -6 else 5
	tape.ZIndex = 3
	tape.Parent = c
	local t = Instance.new("TextLabel")
	t.Name = "Big"
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(60, 4)
	t.Size = UDim2.new(1, -64, 0, bigSize + 8)
	t.Font = HAND
	t.TextSize = bigSize + 4
	t.TextColor3 = INK
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Text = big
	t.Parent = c
	local d = Instance.new("TextLabel")
	d.Name = "Small"
	d.BackgroundTransparency = 1
	d.Position = UDim2.fromOffset(60, bigSize + 10)
	d.Size = UDim2.new(1, -64, 1, -(bigSize + 12))
	d.Font = HAND
	d.TextSize = 16
	d.TextColor3 = PENCIL
	d.TextXAlignment = Enum.TextXAlignment.Left
	d.TextYAlignment = Enum.TextYAlignment.Top
	d.TextWrapped = true
	d.TextTruncate = Enum.TextTruncate.AtEnd
	d.Text = small
	d.Parent = c
end

-- A heading written in marker, underlined with a wobbly pencil line.
local function header(text: string, order: number)
	local h = label(page, text, 26, order, true)
	h.Font = MARKER
	h.TextSize = 19
	local under = Instance.new("Frame")
	under.Name = "Underline"
	under.BorderSizePixel = 0
	under.BackgroundColor3 = Color3.fromRGB(235, 120, 120)
	under.Position = UDim2.new(0, 0, 1, -3)
	under.Size = UDim2.fromOffset(math.min(260, 11 * #text), 2)
	under.Rotation = -1
	under.Parent = h
end

local career: { [string]: number } = {} -- Career tab numbers + saved Saw_<id> mutant cards (filled below)

renderers.Guide = function()
	local order = 0
	for _, group in Config.GLOSSARY_GROUPS :: { { Id: string, Title: string } } do
		order += 1
		header(group.Title, order)
		order += 1
		local g = grid(order, UDim2.new(0.5, -3, 0, 70))
		for i, e in Config.GLOSSARY :: { { Group: string, Icon: string, Name: string, Text: string } } do
			if e.Group == group.Id then
				card(g, i, e.Icon, e.Name, e.Text, 16)
			end
		end
	end
	-- Mutants (Config.MUTATIONS): a card shows once you have seen that one (player attribute / saved stat Saw_<id>)
	local M = Config.MUTATIONS
	order += 1
	header("MUTANTS", order)
	order += 1
	local g = grid(order, UDim2.new(0.5, -3, 0, 70))
	for i, id in M.Order :: { string } do
		local def = M.List[id]
		if def then
			local key = "Saw_" .. id
			if player:GetAttribute(key) == true or (career[key] or 0) > 0 then
				card(g, i, def.Icon, def.Name, def.Text, 16)
			else
				card(g, i, "❓", "???", "Not seen yet. Look far out at night!", 16)
			end
		end
	end
end

-- Career numbers: the latest "State" from ProgressService (lifetime, saved). (career is declared above the Guide tab)
local progressRemote: RemoteEvent? = nil
task.spawn(function()
	local r = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Progress", 30)
	if r and r:IsA("RemoteEvent") then
		progressRemote = r
		r.OnClientEvent:Connect(function(kind: any, state: any)
			if kind == "State" and typeof(state) == "table" and typeof(state.Stats) == "table" then
				career = {}
				for k, v in state.Stats do
					if typeof(k) == "string" and typeof(v) == "number" then
						career[k] = v
					end
				end
				if panel.Visible and currentTab == "Career" then
					render()
				end
			end
		end)
		r:FireServer("Hello")
	end
end)

local function timeText(minutes: number): string
	if minutes < 60 then
		return `{minutes} min`
	end
	return `{minutes // 60}h {minutes % 60}m`
end

renderers.Career = function()
	local day = math.max(1, num(player:GetAttribute("RunDay")))
	header(`📅 Day {day}`, 1)
	local g = grid(2, UDim2.new(1 / 3, -4, 0, 66))
	for i, tile in Config.CAREER_TILES :: { { Stat: string, Icon: string, Label: string } } do
		local v = career[tile.Stat] or 0
		card(g, i, tile.Icon, if tile.Stat == "Minutes" then timeText(v) else tostring(v), tile.Label, 20)
	end
end

render = function(resetScroll: boolean?)
	for name, button in tabButtons do -- the open tab's sticky note stands up taller and straight
		local on = name == currentTab
		button.Size = UDim2.fromOffset(78, if on then 34 else 27)
		button.Rotation = if on then 0 else (if button.LayoutOrder % 2 == 0 then 2 else -2)
		button.BackgroundTransparency = if on then 0 else 0.2
		button.TextColor3 = if on then INK else PENCIL
	end
	clearPage()
	if resetScroll then
		page.CanvasPosition = Vector2.zero
	end
	renderers[currentTab]()
end

for i, name in TABS do
	local b = Instance.new("TextButton")
	b.Name = name
	b.LayoutOrder = i
	b.Size = UDim2.fromOffset(78, 27)
	b.BackgroundColor3 = TAB_COLOR[name] or PAPER
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Font = HAND
	b.TextSize = 22
	b.Text = TAB_WORD[name] or name
	b.Parent = tabBar
	corner(b, 3)
	tabButtons[name] = b
	b.Activated:Connect(function()
		currentTab = name
		if name == "Career" and progressRemote then
			progressRemote:FireServer("Hello")
		end
		render(true)
	end)
end

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		fitPanel()
		logEvent:FireServer("Get")
		render(true)
	end
end
close.Activated:Connect(function()
	panel.Visible = false
end)
HudBus.Register("ShipsLog", toggle)
-- Tap outside, B or Esc closes it; while open it draws over the HUD (UiTheme.Modal).
UiTheme.Modal(gui, panel, function()
	panel.Visible = false
end)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitPanel)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.J then
		toggle()
	end
end)

-- Tracker (pinned recipe) -----------------------------------------------------------------------------

local tracker = Instance.new("Frame")
tracker.Name = "Tracker"
tracker.AnchorPoint = Vector2.new(1, 1)
tracker.Position = UDim2.new(1, -12, 0.5, -230) -- above the right-edge button column
tracker.Size = UDim2.fromOffset(200, 40)
tracker.AutomaticSize = Enum.AutomaticSize.Y
tracker.BackgroundColor3 = DARK
tracker.BackgroundTransparency = 0.25
tracker.Visible = false
tracker.Parent = gui
corner(tracker, 8)
local trackerPad = Instance.new("UIPadding")
trackerPad.PaddingLeft = UDim.new(0, 8)
trackerPad.PaddingTop = UDim.new(0, 6)
trackerPad.PaddingBottom = UDim.new(0, 6)
trackerPad.Parent = tracker
local trackerText = Instance.new("TextLabel")
trackerText.Name = "Text"
trackerText.BackgroundTransparency = 1
trackerText.Size = UDim2.new(1, -30, 0, 0)
trackerText.AutomaticSize = Enum.AutomaticSize.Y
trackerText.Font = Enum.Font.Gotham
trackerText.RichText = true
trackerText.TextSize = 14
trackerText.TextColor3 = LIGHT
trackerText.TextXAlignment = Enum.TextXAlignment.Left
trackerText.TextYAlignment = Enum.TextYAlignment.Top
trackerText.Parent = tracker
local untrack = Instance.new("TextButton")
untrack.Name = "Untrack"
untrack.AnchorPoint = Vector2.new(1, 0)
untrack.Position = UDim2.new(1, -4, 0, 0)
untrack.Size = UDim2.fromOffset(22, 22)
untrack.BackgroundTransparency = 1
untrack.TextColor3 = LIGHT
untrack.Font = Enum.Font.GothamBold
untrack.TextSize = 16
untrack.Text = "×"
untrack.Parent = tracker
untrack.Activated:Connect(function()
	logEvent:FireServer("Track", "")
end)

local function refreshTracker()
	local name = player:GetAttribute("TrackedRecipe")
	local recipe: Recipe? = nil
	for _, r in recipes do
		if r.Name == name then
			recipe = r
		end
	end
	if not recipe then
		tracker.Visible = false
		return
	end
	local lines = { `<b>TRACKING · {recipe.Name}</b>` }
	local ready = true
	local items = {}
	for item in recipe.Cost do
		table.insert(items, item)
	end
	table.sort(items)
	for _, item in items do
		local need = recipe.Cost[item]
		local have = num(player:GetAttribute(`Item_{item}`))
		if have < need then
			ready = false
		end
		local mark = if have >= need then "✓" else "·"
		table.insert(lines, `{mark} {item} {math.min(have, need)}/{need}`)
	end
	if ready then
		table.insert(lines, `<font color="#9be89b">Ready: craft it (C)</font>`)
	end
	trackerText.Text = table.concat(lines, "\n")
	tracker.Visible = true
end

-- Wiring ----------------------------------------------------------------------------------------------

logEvent.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "All" and typeof(data) == "table" then
		entries = data
	elseif kind == "Entry" and typeof(data) == "table" then
		table.insert(entries, data)
		while #entries > Config.SHIPSLOG_MAX_ENTRIES do
			table.remove(entries, 1)
		end
	else
		return
	end
	if panel.Visible and currentTab == "Log" then
		render()
	end
end)

player.AttributeChanged:Connect(function(name)
	if name == "TrackedRecipe" or string.sub(name, 1, 5) == "Item_" then
		refreshTracker()
	end
	local relevant = name == "TrackedRecipe" or name == "RunDay" or name == "Act" or name == "RareFinds"
		or name == "MimicKills" or name == "Crafts" or string.sub(name, 1, 5) == "Fish_"
	if relevant and panel.Visible and currentTab ~= "Log" and currentTab ~= "Tips" and currentTab ~= "Guide" then
		render()
	end
end)

refreshTracker()
logEvent:FireServer("Get")
