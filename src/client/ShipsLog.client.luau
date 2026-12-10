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

type Entry = { Day: number, Text: string }
type Recipe = { Name: string, Tier: number, Amount: number, Cost: { [string]: number } }
type FishType = { Weight: number, Food: number, Time: string }

local PAPER = Color3.fromRGB(226, 212, 176)
local INK = Color3.fromRGB(45, 35, 25)
local DARK = Color3.fromRGB(25, 25, 31)
local LIGHT = Color3.fromRGB(235, 245, 255)
local TABS = { "Tips", "Log", "Fish", "Builds", "Guide", "Career" }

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
	l.Size = UDim2.new(1, -8, 0, height)
	l.LayoutOrder = order
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextSize = 15
	l.TextColor3 = INK
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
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
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(540, 400)
panel.BackgroundColor3 = PAPER
panel.Visible = false
panel.Parent = gui
corner(panel, 10)

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 8)
title.Size = UDim2.new(1, -60, 0, 28)
title.Font = Enum.Font.GothamBlack
title.TextSize = 22
title.TextColor3 = INK
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "SHIP'S LOG"
title.Parent = panel

local close = Instance.new("TextButton")
close.Name = "Close"
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -8, 0, 8)
close.Size = UDim2.fromOffset(28, 28)
close.BackgroundColor3 = INK
close.TextColor3 = PAPER
close.Font = Enum.Font.GothamBold
close.TextSize = 16
close.Text = "×"
close.Parent = panel
corner(close, 6)

local tabBar = Instance.new("Frame")
tabBar.Name = "Tabs"
tabBar.BackgroundTransparency = 1
tabBar.Position = UDim2.fromOffset(12, 42)
tabBar.Size = UDim2.new(1, -24, 0, 30)
tabBar.Parent = panel
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = tabBar

local page = Instance.new("ScrollingFrame")
page.Name = "Page"
page.Position = UDim2.fromOffset(12, 80)
page.Size = UDim2.new(1, -24, 1, -92)
page.BackgroundColor3 = Color3.fromRGB(240, 230, 200)
page.BorderSizePixel = 0
page.ScrollBarThickness = 6
page.ScrollBarImageColor3 = INK
page.AutomaticCanvasSize = Enum.AutomaticSize.Y
page.CanvasSize = UDim2.new()
page.Parent = panel
corner(page, 6)
local pagePad = Instance.new("UIPadding")
pagePad.PaddingLeft = UDim.new(0, 10)
pagePad.PaddingTop = UDim.new(0, 8)
pagePad.PaddingBottom = UDim.new(0, 8)
pagePad.Parent = page
local pageLayout = Instance.new("UIListLayout")
pageLayout.Padding = UDim.new(0, 4)
pageLayout.SortOrder = Enum.SortOrder.LayoutOrder
pageLayout.Parent = page

local tabButtons: { [string]: TextButton } = {}

local function clearPage()
	for _, child in page:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function smallButton(parent: Instance, text: string, order: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(200, 28)
	b.LayoutOrder = order
	b.BackgroundColor3 = DARK
	b.TextColor3 = LIGHT
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Text = text
	b.Parent = parent
	corner(b, 6)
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
		local replay = smallButton(page, "▶ Replay the story intro", #(Config.SHIPSLOG_TIPS :: { string }) + 1)
		replay.Name = "ReplayIntro"
		replay.Activated:Connect(function()
			(storyRemote :: RemoteEvent):FireServer("Replay")
		end)
	end
end

renderers.Log = function()
	if #entries == 0 then
		label(page, "Nothing written yet.", 24, 1)
		return
	end
	for i = #entries, 1, -1 do
		local e = entries[i]
		local l = label(page, `Day {e.Day} · {e.Text}`, 22, #entries - i + 1)
		l.AutomaticSize = Enum.AutomaticSize.Y
	end
end

renderers.Fish = function()
	local found = 0
	for _, name in fishOrder do
		if num(player:GetAttribute(`Fish_{name}`)) > 0 then
			found += 1
		end
	end
	label(page, `Species found: {found} / {#fishOrder}`, 24, 0, true)
	for i, name in fishOrder do
		local caught = num(player:GetAttribute(`Fish_{name}`))
		local info = fishTypes[name]
		local text = if caught > 0
			then `{name} · caught {caught} · {info.Time} · +{info.Food} food`
			else `??? · {info.Time}`
		label(page, text, 22, i)
	end
	local open = smallButton(page, "Open fish logbook (H) to eat", #fishOrder + 1)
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
		row.Size = UDim2.new(1, -8, 0, 44)
		row.BackgroundTransparency = 1
		row.Parent = page
		local where = if recipe.Tier == 0 then "by hand" else `Supply Bench, fire level {recipe.Tier}`
		local text = label(row, `{recipe.Name}  ({where})\n{costText(recipe.Cost)}`, 44, 0, false)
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

local function card(parent: Instance, order: number, icon: string, big: string, small: string, bigSize: number)
	local c = Instance.new("Frame")
	c.Name = "Card"
	c.LayoutOrder = order
	c.BackgroundColor3 = Color3.fromRGB(250, 243, 222)
	c.Parent = parent
	corner(c, 8)
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.Thickness = 1.5
	edge.Transparency = 0.55
	edge.Parent = c
	local i = Instance.new("TextLabel")
	i.Name = "Icon"
	i.BackgroundTransparency = 1
	i.Position = UDim2.fromOffset(4, 0)
	i.Size = UDim2.new(0, 42, 1, 0)
	i.Font = Enum.Font.GothamBold
	i.TextSize = 30
	i.Text = icon
	i.Parent = c
	local t = Instance.new("TextLabel")
	t.Name = "Big"
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(50, 5)
	t.Size = UDim2.new(1, -54, 0, bigSize + 4)
	t.Font = Enum.Font.GothamBlack
	t.TextSize = bigSize
	t.TextColor3 = INK
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Text = big
	t.Parent = c
	local d = Instance.new("TextLabel")
	d.Name = "Small"
	d.BackgroundTransparency = 1
	d.Position = UDim2.fromOffset(50, bigSize + 9)
	d.Size = UDim2.new(1, -54, 1, -(bigSize + 11))
	d.Font = Enum.Font.Gotham
	d.TextSize = 13
	d.TextColor3 = INK
	d.TextXAlignment = Enum.TextXAlignment.Left
	d.TextYAlignment = Enum.TextYAlignment.Top
	d.TextWrapped = true
	d.Text = small
	d.Parent = c
end

local function header(text: string, order: number)
	local h = label(page, text, 26, order, true)
	h.Font = Enum.Font.GothamBlack
	h.TextSize = 17
end

renderers.Guide = function()
	local order = 0
	for _, group in Config.GLOSSARY_GROUPS :: { { Id: string, Title: string } } do
		order += 1
		header(group.Title, order)
		order += 1
		local g = grid(order, UDim2.new(0.5, -3, 0, 60))
		for i, e in Config.GLOSSARY :: { { Group: string, Icon: string, Name: string, Text: string } } do
			if e.Group == group.Id then
				card(g, i, e.Icon, e.Name, e.Text, 16)
			end
		end
	end
end

-- Career numbers: the latest "State" from ProgressService (lifetime, saved).
local career: { [string]: number } = {}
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
	header(`📅 This run: day {day}`, 1)
	local g = grid(2, UDim2.new(1 / 3, -4, 0, 58))
	for i, tile in Config.CAREER_TILES :: { { Stat: string, Icon: string, Label: string } } do
		local v = career[tile.Stat] or 0
		card(g, i, tile.Icon, if tile.Stat == "Minutes" then timeText(v) else tostring(v), tile.Label, 20)
	end
	label(page, "Saved forever. Keep playing to grow them!", 24, 3).TextTransparency = 0.35
end

render = function(resetScroll: boolean?)
	for name, button in tabButtons do
		local on = name == currentTab
		button.BackgroundColor3 = if on then INK else Color3.fromRGB(190, 175, 140)
		button.TextColor3 = if on then PAPER else INK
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
	b.Size = UDim2.fromOffset(80, 30)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.Text = name
	b.Parent = tabBar
	corner(b, 6)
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
		logEvent:FireServer("Get")
		render(true)
	end
end
close.Activated:Connect(toggle)
HudBus.Register("ShipsLog", toggle)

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
