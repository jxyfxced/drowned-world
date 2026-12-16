--!strict
-- Craft bench panel (design.md §8 "Craft"; remade by A-AI 2026-12-09, laid out again 2026-12-11 for brother A's queue
-- "craft bench layout and icons"). Kid-simple, like the hits' crafting grids:
--   * at most 3 tabs on top (Config.CRAFT_TABS): Tools / Raft / Boats;
--   * a grid of big item tiles: the picture first, a short name under it, then the pictures of what it needs with a
--     small count each (green = you have enough, red = not yet). A tile you can't make yet is dimmed;
--   * on the right the picked item, big, and ONE big Craft button (grey with the reason when you can't).
-- Phone: tap a tile, then Craft. Controller: D-pad over the tiles, A crafts the tile you are on. PC: click, Enter crafts.
-- Far-off fire levels show "?" until the crew's fire is one level below (99 Nights' "?" boxes: you want to know).
-- "Craft" asks the server; the server checks bench, items and cooldown again (display only here).
-- Reads Player attributes "Item_<Name>", "Chest_<Name>" and "BenchTier" (set by CraftingService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local ItemInfo = require(Shared:WaitForChild("ItemInfo"))
local Icons = require(Shared:WaitForChild("Icons"))
local ModelPreview = require(Shared:WaitForChild("ModelPreview"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CraftRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))

type Recipe = { Name: string, Tier: number, RaftLevel: number?, Amount: number, Cost: { [string]: number } }
type Tab = { Name: string, Icon: string, Kinds: { string } }
local recipes = Config.CRAFT_RECIPES :: { Recipe }
local TABS = Config.CRAFT_TABS :: { Tab }

local TILE = Config.CRAFT_TILE :: number
local TILE_H = TILE + 12
local GAP = 8
local COLS, ROWS = 5, 3
local DETAIL_W = 200
local GRID_W = COLS * TILE + (COLS - 1) * GAP + 12 -- + room for the scroll bar
local PANEL_W = 14 + GRID_W + 12 + DETAIL_W + 14
local PANEL_H = 84 + ROWS * TILE_H + (ROWS - 1) * GAP + 22
local RED = Color3.fromRGB(255, 120, 110)
local GREEN = Color3.fromRGB(140, 240, 150)
local PICK = Color3.fromRGB(255, 215, 80)

local gui = Instance.new("ScreenGui")
gui.Name = "CraftPanel"
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

-- A fixed size: UiTheme.Skin shrinks the whole panel to fit the screen (a landscape phone too), so tiles stay square.
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.53)
panel.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
panel.Parent = gui

-- Controller: the D-pad stays inside this panel (it doesn't wander to the HUD buttons behind it).
panel.SelectionGroup = true
panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

UiTheme.Skin(gui, panel, "Craft", "🔨", function()
	gui.Enabled = false
end)
UiTheme.Story(panel, "wood") -- looks like the real thing in the story (UiTheme.Story)

local function have(item: string): number
	local v = player:GetAttribute("Item_" .. item)
	local c = player:GetAttribute("Chest_" .. item) -- the Supply Chest, while you stand at your bench
	return (if typeof(v) == "number" then v else 0) + (if typeof(c) == "number" then c else 0)
end

-- The highest campfire level and Raft Level (1-10) the crew reached.
local function myRaft(): Model?
	local rafts = workspace:FindFirstChild("Rafts")
	local leaderId = player:GetAttribute("CrewLeaderId")
	local r = rafts and ((if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil) or rafts:FindFirstChild(`Raft_{player.UserId}`))
	return if r and r:IsA("Model") then r else nil
end

local function fireLevel(): number
	local raft = myRaft()
	local lvl = raft and raft:GetAttribute("FireLevel")
	return if typeof(lvl) == "number" then lvl else 1
end

local function raftLevel(): number
	local raft = myRaft()
	local lvl = raft and raft:GetAttribute("RaftLevel")
	return if typeof(lvl) == "number" then lvl else 1
end

local function subParts(): number
	local raft = myRaft()
	local n = raft and raft:GetAttribute("SubParts")
	return if typeof(n) == "number" then n else 0
end

local function benchTier(): number
	local bench = player:GetAttribute("BenchTier")
	return if typeof(bench) == "number" then bench else 0
end

-- A small material picture (no outline copies: dozens of these must stay cheap on phones). Emoji when there is no
-- picture yet.
local function smallPic(parent: GuiObject, item: string, size: number)
	local info = ItemInfo.Get(item)
	local image = Icons.Image(item) or Icons.Image(info.Icon)
	if image then
		local pic = Instance.new("ImageLabel")
		pic.Name = "Pic"
		pic.BackgroundTransparency = 1
		pic.Size = UDim2.fromOffset(size, size)
		pic.ScaleType = Enum.ScaleType.Fit
		if not Icons.Set(pic, item) then
			Icons.Set(pic, info.Icon)
		end
		pic.Parent = parent
	else
		local emoji = Instance.new("TextLabel")
		emoji.Name = "Pic"
		emoji.BackgroundTransparency = 1
		emoji.Size = UDim2.fromOffset(size, size)
		emoji.TextScaled = true
		emoji.Font = Enum.Font.GothamBold
		emoji.Text = info.Icon
		emoji.Parent = parent
	end
end

-- One cost chip: the material picture with its count in the corner (like a bag slot). Returns the count label.
local function costChip(parent: GuiObject, item: string, n: number, size: number, order: number): TextLabel
	local chip = Instance.new("Frame")
	chip.Name = item
	chip.LayoutOrder = order
	chip.BackgroundTransparency = 1
	chip.Size = UDim2.fromOffset(size, size)
	chip.Parent = parent
	smallPic(chip, item, size)
	local count = Instance.new("TextLabel")
	count.Name = "Count"
	count.AnchorPoint = Vector2.new(1, 1)
	count.Position = UDim2.new(1, 2, 1, 2)
	count.Size = UDim2.new(1, 0, 0, math.floor(size * 0.6))
	count.BackgroundTransparency = 1
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.Text = tostring(n)
	count.ZIndex = 3
	count.Parent = chip
	UiTheme.Text(count, math.floor(size * 0.6), 2)
	return count
end

local function sortedCosts(cost: { [string]: number }): { string }
	local items: { string } = {}
	for item in cost do
		table.insert(items, item)
	end
	table.sort(items)
	return items
end

-- Tabs ---------------------------------------------------------------------------------------------------

local tabOf: { [string]: number } = {} -- kind -> tab index
for i, tab in TABS do
	for _, kind in tab.Kinds do
		tabOf[kind] = i
	end
end
local function tabFor(name: string): number
	local kind = Config.CRAFT_KIND[name]
	return if kind then (tabOf[kind] or 1) else 1
end
local KIND_ORDER: { [string]: number } = {}
for i, kind in Config.CRAFT_KIND_ORDER do
	KIND_ORDER[kind] = i
end
local function kindRank(name: string): number
	local kind = Config.CRAFT_KIND[name]
	return if kind then (KIND_ORDER[kind] or 99) else 99
end

local tabRow = Instance.new("Frame")
tabRow.Name = "Tabs"
tabRow.Position = UDim2.fromOffset(14, 30)
tabRow.Size = UDim2.fromOffset(GRID_W, 46)
tabRow.BackgroundTransparency = 1
tabRow.Parent = panel
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = tabRow
local tabButtons: { TextButton } = {}
local currentTab = 1

-- Tile grid ----------------------------------------------------------------------------------------------

local list = Instance.new("ScrollingFrame")
list.Name = "Tiles"
list.Position = UDim2.fromOffset(14, 84)
list.Size = UDim2.new(0, GRID_W, 1, -84 - 14)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = UiTheme.EDGE
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.Selectable = false
list.Parent = panel
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(TILE, TILE_H)
grid.CellPadding = UDim2.fromOffset(GAP, GAP)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = list
local listPad = Instance.new("UIPadding")
listPad.PaddingTop = UDim.new(0, 4) -- room for the picked tile's gold edge
listPad.PaddingLeft = UDim.new(0, 4)
listPad.Parent = list

-- Picked item (right column) -----------------------------------------------------------------------------

local detail = Instance.new("Frame")
detail.Name = "Picked"
detail.AnchorPoint = Vector2.new(1, 0)
detail.Position = UDim2.new(1, -14, 0, 30)
detail.Size = UDim2.new(0, DETAIL_W, 1, -30 - 14)
detail.Parent = panel
UiTheme.Row(detail)

local benchLabel = Instance.new("TextLabel")
benchLabel.Name = "Fire"
benchLabel.Position = UDim2.fromOffset(6, 4)
benchLabel.Size = UDim2.new(1, -12, 0, 22)
benchLabel.BackgroundTransparency = 1
benchLabel.TextScaled = true
benchLabel.Parent = detail
UiTheme.Text(benchLabel, 16)
benchLabel.TextColor3 = Color3.fromRGB(255, 205, 90)

local bigPic = Instance.new("TextLabel")
bigPic.Name = "Icon"
bigPic.AnchorPoint = Vector2.new(0.5, 0)
bigPic.Position = UDim2.new(0.5, 0, 0, 30)
bigPic.Size = UDim2.fromOffset(84, 84)
bigPic.BackgroundTransparency = 1
bigPic.TextScaled = true
bigPic.Font = Enum.Font.GothamBold
bigPic.Parent = detail
local bigScale = Instance.new("UIScale")
bigScale.Parent = bigPic

local bigOwned = Instance.new("TextLabel")
bigOwned.Name = "Owned"
bigOwned.AnchorPoint = Vector2.new(1, 0)
bigOwned.Position = UDim2.new(1, -8, 0, 30)
bigOwned.Size = UDim2.fromOffset(48, 22)
bigOwned.BackgroundTransparency = 1
bigOwned.TextXAlignment = Enum.TextXAlignment.Right
bigOwned.Parent = detail
UiTheme.Text(bigOwned, 18)

local bigName = Instance.new("TextLabel")
bigName.Name = "Title"
bigName.Position = UDim2.fromOffset(6, 118)
bigName.Size = UDim2.new(1, -12, 0, 26)
bigName.BackgroundTransparency = 1
bigName.TextScaled = true
bigName.Parent = detail
UiTheme.Text(bigName, 22)
local nameLimit = Instance.new("UITextSizeConstraint")
nameLimit.MaxTextSize = 22
nameLimit.Parent = bigName

-- What it is for (Config.CRAFT_WHAT; brother A 2026-12-12): one short line under the name.
local whatFor = Instance.new("TextLabel")
whatFor.Name = "WhatFor"
whatFor.Position = UDim2.fromOffset(6, 146)
whatFor.Size = UDim2.new(1, -12, 0, 34)
whatFor.BackgroundTransparency = 1
whatFor.TextWrapped = true
whatFor.TextScaled = true
whatFor.Text = ""
whatFor.Parent = detail
UiTheme.Text(whatFor, 16)
whatFor.TextColor3 = Color3.fromRGB(200, 235, 255)
local whatLimit = Instance.new("UITextSizeConstraint")
whatLimit.MaxTextSize = 16
whatLimit.Parent = whatFor
local WHAT = (Config :: any).CRAFT_WHAT :: { [string]: string }?

local bigCosts = Instance.new("Frame")
bigCosts.Name = "Needs"
bigCosts.Position = UDim2.fromOffset(6, 184)
bigCosts.Size = UDim2.new(1, -12, 0, 40)
bigCosts.BackgroundTransparency = 1
bigCosts.Parent = detail
local bigCostLayout = Instance.new("UIListLayout")
bigCostLayout.FillDirection = Enum.FillDirection.Horizontal
bigCostLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
bigCostLayout.Padding = UDim.new(0, 8)
bigCostLayout.SortOrder = Enum.SortOrder.LayoutOrder
bigCostLayout.Parent = bigCosts

local status = Instance.new("TextLabel")
status.Name = "Status"
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.new(0.5, 0, 1, -84)
status.Size = UDim2.new(1, -12, 0, 40)
status.BackgroundTransparency = 1
status.TextWrapped = true
status.TextScaled = true
status.Text = ""
status.Parent = detail
UiTheme.Text(status, 18)
status.TextColor3 = Color3.fromRGB(255, 225, 130)
local statusLimit = Instance.new("UITextSizeConstraint")
statusLimit.MaxTextSize = 18
statusLimit.Parent = status

-- The one big Craft button.
local craftButton = Instance.new("TextButton")
craftButton.Name = "Craft"
craftButton.AnchorPoint = Vector2.new(0.5, 1)
craftButton.Position = UDim2.new(0.5, 0, 1, -10)
craftButton.Size = UDim2.new(1, -20, 0, 64)
craftButton.TextSize = 26
craftButton.Text = "Craft"
craftButton.Parent = detail
UiTheme.Button(craftButton, "go")
local craftHint = KeyHint.Chip(craftButton, Enum.KeyCode.Return, Enum.KeyCode.ButtonA, 24, 12)
craftHint.Frame.Position = UDim2.fromOffset(-6, -6) -- on the corner, clear of "🔥 Level 3" / "Need more"

-- Tiles --------------------------------------------------------------------------------------------------

type Tile = {
	recipe: Recipe,
	tab: number,
	button: TextButton,
	pic: TextLabel,
	mystery: TextLabel,
	name: TextLabel,
	owned: TextLabel,
	lock: TextLabel,
	dim: Frame,
	pick: UIStroke,
	costRow: Frame,
	counts: { [string]: TextLabel },
	ready: boolean,
	hidden: boolean,
	tierOk: boolean,
	done: boolean, -- a boat you already have (one of each kind, unless it was stolen: BoatService)
}
local tiles: { Tile } = {}
local picked: Tile? = nil
local refresh: () -> () -- set below

local function craft(tile: Tile?)
	if not tile then
		return
	end
	if tile.done then
		status.Text = "✔"
		return
	end
	if not tile.ready then
		local reqRaft = tile.recipe.RaftLevel or 1
		if raftLevel() < reqRaft then
			status.Text = `📋 Need Raft Level {reqRaft}`
		elseif tile.recipe.Name == "SalvageSub" and subParts() < 4 then
			status.Text = `🤿 Need 4 Sub parts ({subParts()}/4)`
		elseif tile.hidden or not tile.tierOk then
			status.Text = `🔥 Need fire level {tile.recipe.Tier}`
		else
			status.Text = "Find more stuff first"
		end
		return
	end
	requestEvent:FireServer("Craft", tile.recipe.Name)
	ActionAnims.Play("Craft", 1.3)
end

local function pick(tile: Tile)
	picked = tile
	refresh()
end

for i, recipe in recipes do
	local info = ItemInfo.Get(recipe.Name)
	local tileTab = tabFor(recipe.Name)
	local button = Instance.new("TextButton")
	button.Name = recipe.Name
	button.Text = ""
	button.AutoButtonColor = false
	button.LayoutOrder = math.max(1, recipe.Tier) * 10000 + kindRank(recipe.Name) * 100 + i -- cheap first, kinds together
	button.Parent = list
	UiTheme.Row(button :: any)
	UiTheme.Pressable(button)

	local pickStroke = Instance.new("UIStroke")
	pickStroke.Name = "Pick"
	pickStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pickStroke.Color = PICK
	pickStroke.Thickness = 4
	pickStroke.Enabled = false
	pickStroke.Parent = button

	local pic = Instance.new("TextLabel")
	pic.Name = "Icon"
	pic.AnchorPoint = Vector2.new(0.5, 0)
	pic.Position = UDim2.new(0.5, 0, 0, 6)
	pic.Size = UDim2.fromOffset(TILE - 36, TILE - 36)
	pic.BackgroundTransparency = 1
	pic.TextScaled = true
	pic.Font = Enum.Font.GothamBold
	pic.Parent = button
	if ModelPreview.Has(recipe.Name) then
		pic.Text = ""
		ModelPreview.Attach(pic, recipe.Name, {
			Bg = Color3.fromRGB(36, 64, 92),
			StrokeColor = UiTheme.INK,
			StrokeThickness = 2,
			CornerRadius = 10,
		})
	else
		Icons.Put(pic, info.Icon, 0)
	end

	local mystery = Instance.new("TextLabel")
	mystery.Name = "Mystery"
	mystery.AnchorPoint = pic.AnchorPoint
	mystery.Position = pic.Position
	mystery.Size = pic.Size
	mystery.BackgroundTransparency = 1
	mystery.Text = "?"
	mystery.TextScaled = true
	mystery.Font = Enum.Font.GothamBlack
	mystery.TextColor3 = Color3.new(1, 1, 1)
	mystery.Visible = false
	mystery.Parent = button

	local name = Instance.new("TextLabel")
	name.Name = "Title"
	name.Position = UDim2.fromOffset(3, TILE - 31)
	name.Size = UDim2.new(1, -6, 0, 16) -- ends where the cost row starts
	name.BackgroundTransparency = 1
	name.TextScaled = true -- "Strong Floor", "Fence Gate" shrink a little instead of being cut off
	name.Text = ItemInfo.Short(recipe.Name)
	name.Parent = button
	UiTheme.Text(name, 14)
	local nameMax = Instance.new("UITextSizeConstraint")
	nameMax.MaxTextSize = 14
	nameMax.Parent = name

	-- What it needs: a picture each with a small count, side by side.
	local costRow = Instance.new("Frame")
	costRow.Name = "Needs"
	costRow.AnchorPoint = Vector2.new(0.5, 1)
	costRow.Position = UDim2.new(0.5, 0, 1, -5)
	costRow.Size = UDim2.new(1, -4, 0, 22)
	costRow.BackgroundTransparency = 1
	costRow.Parent = button
	local costLayout = Instance.new("UIListLayout")
	costLayout.FillDirection = Enum.FillDirection.Horizontal
	costLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	costLayout.Padding = UDim.new(0, 1)
	costLayout.SortOrder = Enum.SortOrder.LayoutOrder
	costLayout.Parent = costRow
	local counts: { [string]: TextLabel } = {}
	for order, item in sortedCosts(recipe.Cost) do
		counts[item] = costChip(costRow, item, recipe.Cost[item], 20, order)
	end

	local owned = Instance.new("TextLabel") -- how many you hold, small top-right
	owned.Name = "Owned"
	owned.AnchorPoint = Vector2.new(1, 0)
	owned.Position = UDim2.new(1, -5, 0, 3)
	owned.Size = UDim2.fromOffset(36, 16)
	owned.BackgroundTransparency = 1
	owned.TextXAlignment = Enum.TextXAlignment.Right
	owned.ZIndex = 3
	owned.Parent = button
	UiTheme.Text(owned, 13)

	local lock = Instance.new("TextLabel") -- the fire level it needs, small top-left, only while too low
	lock.Name = "Fire"
	lock.Position = UDim2.fromOffset(4, 3)
	lock.Size = UDim2.fromOffset(34, 16)
	lock.BackgroundTransparency = 1
	lock.TextXAlignment = Enum.TextXAlignment.Left
	lock.Text = `🔥{recipe.Tier}`
	lock.ZIndex = 6
	lock.Visible = false
	lock.Parent = button
	UiTheme.Text(lock, 13)

	local dim = Instance.new("Frame") -- over everything but the fire badge: "not yet"
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.ZIndex = 5
	dim.Visible = false
	dim.Parent = button
	local dimCorner = Instance.new("UICorner")
	dimCorner.CornerRadius = UDim.new(0, 12)
	dimCorner.Parent = dim

	local tile: Tile = {
		recipe = recipe, tab = tileTab, button = button, pic = pic, mystery = mystery, name = name, owned = owned,
		lock = lock, dim = dim, pick = pickStroke, costRow = costRow, counts = counts, ready = false, hidden = false, tierOk = false, done = false,
	}
	table.insert(tiles, tile)

	button.Activated:Connect(function(input: InputObject)
		-- Controller: A crafts the tile you are on. Mouse / touch: the tile is picked, the big button crafts.
		if input.KeyCode == Enum.KeyCode.ButtonA then
			pick(tile)
			craft(tile)
		else
			pick(tile)
		end
	end)
	button.SelectionGained:Connect(function() -- the D-pad moved here
		if picked ~= tile then
			pick(tile)
		end
	end)
end

craftButton.Activated:Connect(function()
	craft(picked)
end)

-- The tiles of the open tab, in grid order.
local function tabTiles(): { Tile }
	local out: { Tile } = {}
	for _, t in tiles do
		if t.tab == currentTab then
			table.insert(out, t)
		end
	end
	table.sort(out, function(a, b)
		return a.button.LayoutOrder < b.button.LayoutOrder
	end)
	return out
end

-- Picks a tile in the open tab when the picked one is not in it: the first one you can make, else the first one.
local function pickDefault()
	if picked and picked.tab == currentTab then
		return
	end
	local shown = tabTiles()
	picked = shown[1]
	for _, t in shown do
		if t.ready then
			picked = t
			break
		end
	end
end

local function selectForPad()
	if gui.Enabled and KeyHint.Mode() == "Gamepad" and picked then
		GuiService.SelectedObject = picked.button
	end
end

local function setTab(index: number)
	currentTab = index
	list.CanvasPosition = Vector2.zero
	refresh() -- updates the tiles' ready state first
	pickDefault()
	refresh()
	selectForPad()
end

for i, tab in TABS do
	local b = Instance.new("TextButton")
	b.Name = tab.Name
	b.LayoutOrder = i
	local gap = 6
	b.Size = UDim2.fromOffset(math.floor((GRID_W - (#TABS - 1) * gap) / #TABS), 46)
	b.Text = `{tab.Icon} {tab.Name}`
	b.TextScaled = true
	b.Parent = tabRow
	local tLim = Instance.new("UITextSizeConstraint")
	tLim.MaxTextSize = 18
	tLim.Parent = b
	UiTheme.Button(b, "info")
	b.Activated:Connect(function()
		setTab(i)
	end)
	table.insert(tabButtons, b)
end

-- Display only: the server checks all of this again.
local function refreshTile(t: Tile, tier: number, fire: number, rLv: number)
	local canPay = true
	for item, n in t.recipe.Cost do
		local enough = have(item) >= n
		canPay = canPay and enough
		t.counts[item].TextColor3 = if enough then GREEN else RED
	end
	local reqRaft = t.recipe.RaftLevel or 1
	local raftOk = rLv >= reqRaft
	local subOk = t.recipe.Name ~= "SalvageSub" or subParts() >= 4
	t.hidden = t.recipe.Tier > fire + 1
	t.tierOk = tier >= t.recipe.Tier and raftOk and subOk
	local n = have(t.recipe.Name)
	local isBoat = (Config.BOATS :: any)[t.recipe.Name] ~= nil
	local stolen = isBoat and player:GetAttribute(`BoatStolen_{t.recipe.Name}`) == true
	t.done = isBoat and n > 0 and not stolen
	t.ready = canPay and t.tierOk and not t.hidden and not t.done
	t.owned.Text = if t.done then "✔" elseif stolen then "💔" elseif n > 0 then `×{n}` else ""
	t.pic.Visible = not t.hidden
	t.mystery.Visible = t.hidden
	t.costRow.Visible = not t.hidden
	t.name.Text = if t.hidden then "???" else ItemInfo.Short(t.recipe.Name)
	t.lock.Text = if not raftOk then `📋L{reqRaft}` elseif not subOk then `🤿{subParts()}/4` else `🔥{t.recipe.Tier}`
	t.lock.Visible = not t.tierOk
	t.dim.Visible = not t.ready
	t.button.Visible = t.tab == currentTab
	t.pick.Enabled = t == picked
end

local shownRecipe: string? = nil -- the recipe whose cost chips are in the right column now
local shownHidden = false -- ...and whether it was a "?" then
local bigCounts: { [string]: TextLabel } = {}

refresh = function()
	local tier = benchTier()
	local fire = fireLevel()
	local rLv = raftLevel()
	benchLabel.Text = if tier > 0 then `📋 Raft Lv {rLv} · 🔥 Lv {tier}` else `📋 Raft Lv {rLv} · Go to bench`
	for _, t in tiles do
		refreshTile(t, tier, fire, rLv)
	end
	for i, b in tabButtons do
		UiTheme.Button(b, if i == currentTab then "main" else "info")
	end

	local p = picked
	detail.Visible = p ~= nil
	if not p then
		return
	end
	if shownRecipe ~= p.recipe.Name or shownHidden ~= p.hidden then
		shownRecipe, shownHidden = p.recipe.Name, p.hidden
		for _, c in bigCosts:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		table.clear(bigCounts)
		if not p.hidden then
			for order, item in sortedCosts(p.recipe.Cost) do
				bigCounts[item] = costChip(bigCosts, item, p.recipe.Cost[item], 36, order)
			end
		end
		local oldVp = bigPic:FindFirstChild("ModelPreview3D")
		if oldVp then
			oldVp:Destroy()
		end
		if not p.hidden and ModelPreview.Has(p.recipe.Name) then
			bigPic.Text = ""
			local oldImg = bigPic:FindFirstChild("Pic")
			if oldImg and oldImg:IsA("GuiObject") then
				oldImg.Visible = false
			end
			ModelPreview.Attach(bigPic, p.recipe.Name, {
				Bg = Color3.fromRGB(36, 64, 92),
				StrokeColor = UiTheme.INK,
				StrokeThickness = 3,
				CornerRadius = 12,
			})
		else
			Icons.Put(bigPic, if p.hidden then "❓" else ItemInfo.Get(p.recipe.Name).Icon, 0)
		end
		status.Text = ""
	end
	for item, label in bigCounts do
		label.TextColor3 = if have(item) >= (p.recipe.Cost[item] or 0) then GREEN else RED
	end
	bigName.Text = if p.hidden then "???" else ItemInfo.Get(p.recipe.Name).Title
	whatFor.Text = if p.hidden or not WHAT then "" else (WHAT[p.recipe.Name] or "")
	local n = have(p.recipe.Name)
	bigOwned.Text = if n > 0 then `×{n}` else ""
	local reqRaft = p.recipe.RaftLevel or 1
	local subNeed = p.recipe.Name == "SalvageSub" and subParts() < 4
	craftButton.Text = if p.done then "✔"
		elseif p.ready then "Craft"
		elseif rLv < reqRaft then `📋 Raft Lv {reqRaft}`
		elseif subNeed then `🤿 Parts {subParts()}/4`
		elseif not p.tierOk or p.hidden then `🔥 Level {p.recipe.Tier}`
		else "Need more"
	UiTheme.Button(craftButton, if p.ready then "go" else "off")
end

player.AttributeChanged:Connect(function(attribute)
	if gui.Enabled and (attribute == "BenchTier" or attribute:sub(1, 5) == "Item_" or attribute:sub(1, 6) == "Chest_" or attribute:sub(1, 11) == "BoatStolen_") then
		refresh()
	end
end)

local watchedRaft: Model? = nil
local subConn: RBXScriptConnection? = nil
local function watchRaftAttrs()
	local r = myRaft()
	if r == watchedRaft then
		return
	end
	watchedRaft = r
	if subConn then
		subConn:Disconnect()
		subConn = nil
	end
	if r then
		subConn = r.AttributeChanged:Connect(function(attr)
			if gui.Enabled and (attr == "SubParts" or attr == "RaftLevel" or attr == "FireLevel") then
				refresh()
			end
		end)
	end
end
player:GetAttributeChangedSignal("CrewLeaderId"):Connect(watchRaftAttrs)
workspace:WaitForChild("Rafts").ChildAdded:Connect(watchRaftAttrs)
task.defer(watchRaftAttrs)

-- PC: Enter crafts the picked tile; Controller: L1 / R1 switches between the 4 build tabs.
UserInputService.InputBegan:Connect(function(input, processed)
	if not gui.Enabled then
		return
	end
	if not processed and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) then
		craft(picked)
	elseif input.KeyCode == Enum.KeyCode.ButtonL1 then
		setTab(((currentTab - 2) % #TABS) + 1)
	elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
		setTab((currentTab % #TABS) + 1)
	end
end)

local function toggle()
	gui.Enabled = not gui.Enabled
	status.Text = ""
	if gui.Enabled then
		setTab(currentTab)
	else
		local sel = GuiService.SelectedObject
		if sel and sel:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end
end
HudBus.Register("Craft", toggle)
-- The Supply Bench's "Craft" prompt (SupplyBenchService) opens this panel.
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CraftPrompt" and not gui.Enabled then
		toggle()
	end
end)
-- Controller B / ○ clears the selection: that closes the panel (opened at the bench, so Gamepad.client doesn't know it).
GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
	if GuiService.SelectedObject ~= nil or not gui.Enabled or KeyHint.Mode() ~= "Gamepad" then
		return
	end
	task.defer(function()
		if GuiService.SelectedObject == nil and gui.Enabled then
			toggle()
		end
	end)
end)
-- The ✕ (UiTheme.Skin) only switches the ScreenGui off: let go of the controller selection then too.
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not gui.Enabled then
		local sel = GuiService.SelectedObject
		if sel and sel:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end
end)

-- Only at the Workbench (brother A 2026-12-09): no C key, no HUD button; walk away and it closes.
local benchPart: BasePart? = nil
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CraftPrompt" then
		local p = prompt.Parent
		benchPart = if p and p:IsA("BasePart") then p elseif p and p:IsA("Attachment") then p.Parent :: BasePart else nil
	end
end)
task.spawn(function()
	while true do
		task.wait(0.5)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if gui.Enabled and benchPart and root and root:IsA("BasePart")
			and (benchPart.Parent == nil or (benchPart.Position - root.Position).Magnitude > 18) then
			toggle()
		end
	end
end)

local function bounce(scale: UIScale)
	scale.Scale = 1.15
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local statusToken = 0
requestEvent.OnClientEvent:Connect(function(_action: string, ok: boolean, detailText: string?)
	statusToken += 1
	local mine = statusToken
	if ok and detailText then
		pcall(function() -- a quick saw, then the click of it done
			local Audio = require(script.Parent:WaitForChild("Audio")) :: any
			Audio.Play("Craft")
			task.delay(0.9, function()
				Audio.Play("CraftDone")
			end)
		end)
		status.Text = `✨ Made a {ItemInfo.Get(detailText).Title}!`
		for _, t in tiles do -- the tile you made bounces
			if t.recipe.Name == detailText then
				local s = t.button:FindFirstChild("PressScale") :: UIScale?
				if s then
					bounce(s)
				end
			end
		end
		if picked and picked.recipe.Name == detailText then
			bounce(bigScale)
		end
	else
		status.Text = `Can't craft: {detailText or "no"}`
	end
	task.delay(3, function()
		if statusToken == mine then
			status.Text = ""
		end
	end)
end)
