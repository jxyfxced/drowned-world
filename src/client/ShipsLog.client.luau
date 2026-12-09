--!strict
-- Ship's log on J (ideas.md #2): one journal with tabs Tips, Log, Fish, Builds, Stats. Display only.
--   Log    = lines the server writes (Remotes.ShipsLog "All" / "Entry"); newest first.
--   Fish   = every species from Config.FISH_TYPES ("???" until caught); the button opens the fish logbook (H) to eat.
--   Builds = Config.CRAFT_RECIPES with costs; "Track" asks the server to pin one (Player attribute "TrackedRecipe").
--   Stats  = Player attributes (RunDay, Act, Fish_*, RareFinds, MimicKills, Crafts).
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
local DARK = Color3.fromRGB(10, 25, 40)
local LIGHT = Color3.fromRGB(235, 245, 255)
local TABS = { "Tips", "Log", "Fish", "Builds", "Stats" }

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
		local where = if recipe.Tier == 0 then "by hand" elseif recipe.Tier == 1 then "Workbench" else "Workshop"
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

renderers.Stats = function()
	local caught, species = 0, 0
	for name in fishTypes do
		local n = num(player:GetAttribute(`Fish_{name}`))
		caught += n
		if n > 0 then
			species += 1
		end
	end
	local lines = {
		`Day {math.max(1, num(player:GetAttribute("RunDay")))} of {Config.TOTAL_DAYS}`,
		`Act {math.max(1, num(player:GetAttribute("Act")))}`,
		`Fish caught: {caught} ({species} species)`,
		`Rare finds: {num(player:GetAttribute("RareFinds"))}`,
		`Mimics sunk: {num(player:GetAttribute("MimicKills"))}`,
		`Things crafted: {num(player:GetAttribute("Crafts"))}`,
	}
	for i, line in lines do
		label(page, line, 24, i)
	end
	label(page, "Kills, finds and crafts count this session only.", 22, #lines + 1).TextTransparency = 0.4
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
	b.Size = UDim2.fromOffset(96, 30)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.Text = name
	b.Parent = tabBar
	corner(b, 6)
	tabButtons[name] = b
	b.Activated:Connect(function()
		currentTab = name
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
	if relevant and panel.Visible and currentTab ~= "Log" and currentTab ~= "Tips" then
		render()
	end
end)

refreshTracker()
logEvent:FireServer("Get")
