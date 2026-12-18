--!strict
-- Inventory panel on G (design.md §8 "Inventory (G)"). Display only: lists every item you hold,
-- read from the Player attributes "Item_<Name>" that InventoryService sets on the server.
-- B-AI bag slots: the title shows "Bag used/slots" (Player attributes BagUsed / BagSlots); each row has a 🗑 button
-- that asks the server to throw the stack away (Remotes.BagRequest "Drop"); toasts for "Bag full!" (BagFullCount)
-- and for a backpack found (Config.BAG_PACKS).
-- TODO(brother): item icons and final panel art (docs/art-needed.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ModelPreview = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ModelPreview"))
local bagRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BagRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))

-- A grid of squares (brother A 2026-12-10: "bag in grid not list"), like the hits' backpacks: one square per slot,
-- the item's picture with its count in the corner, empty squares for free space. Tap a square: its name and a
-- throw-away button show under the grid (tap twice to throw).
local ROW_H = 30
local COLS, CELL, GAP = 5, 58, 8
local MAX_ROWS = 4 -- rows of squares shown (20 squares)
local GRID_W = COLS * CELL + (COLS - 1) * GAP

local gui = Instance.new("ScreenGui")
gui.Name = "InventoryPanel"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(GRID_W + 40, 70 + MAX_ROWS * (CELL + GAP) + 52)
panel.Parent = gui
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
UiTheme.Skin(gui, panel, "Backpack", "🎒", function()
	gui.Enabled = false
end)
UiTheme.Story(panel, "canvas") -- looks like the real thing in the story (UiTheme.Story)
-- Weapons and armor are worn (GearService): shown with "worn", no throw-away button.
local worn: { [string]: boolean } = {}
for _, list in { Config.GEAR_WEAPONS, Config.GEAR_ARMOR } :: { { any } } do
	for _, g in list do
		worn[g.Name] = true
	end
end

local title = Instance.new("TextLabel")
title.Position = UDim2.fromOffset(0, 26) -- under the ribbon: "Bag 5/14"
title.Size = UDim2.new(1, 0, 0, 22)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.TextColor3 = UiTheme.SOFT
title.Text = "Inventory (G)"
title.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.Position = UDim2.fromOffset(16, 54)
list.Size = UDim2.new(1, -32, 1, -62)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.CanvasSize = UDim2.fromOffset(0, 0)
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollBarThickness = 0
list.ScrollBarImageColor3 = UiTheme.SOFT
list.ScrollingEnabled = false
list.ClipsDescendants = true
list.Parent = panel

local empty = Instance.new("TextLabel")
empty.Size = UDim2.new(1, 0, 0, ROW_H * 2)
empty.BackgroundTransparency = 1
empty.Font = Enum.Font.Gotham
empty.TextSize = 16
empty.TextColor3 = Color3.fromRGB(220, 235, 245)
empty.TextXAlignment = Enum.TextXAlignment.Left
empty.TextYAlignment = Enum.TextYAlignment.Top
empty.TextWrapped = true
empty.Text = "Empty. Hook debris from the sea (aim + F)."
empty.Parent = list

local packs: { [string]: { Title: string, Icon: string, Slots: number } } = {}
for _, pack in Config.BAG_PACKS do
	packs[pack.Item] = pack
end

-- Toast under the middle of the screen (outside the panel, so it shows with the panel closed).
local toastGui = Instance.new("ScreenGui")
toastGui.Name = "BagToast"
toastGui.ResetOnSpawn = false
toastGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
toastGui.DisplayOrder = 5
toastGui.Parent = player:WaitForChild("PlayerGui")
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, -290)
toast.Size = UDim2.fromOffset(360, 34)
toast.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
toast.BackgroundTransparency = 0.25
toast.Font = Enum.Font.GothamBold
toast.TextSize = 18
toast.TextColor3 = Color3.fromRGB(255, 230, 120)
toast.Visible = false
toast.Parent = toastGui
Instance.new("UICorner").Parent = toast
local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(2.5, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(CELL, CELL)
grid.CellPadding = UDim2.fromOffset(GAP, GAP)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = list
list.Size = UDim2.new(0, GRID_W, 0, MAX_ROWS * (CELL + GAP))
list.Position = UDim2.fromOffset(20, 54)
empty.Size = UDim2.fromOffset(0, 0) -- the empty squares say "empty" now
empty.Visible = false

-- Under the grid: the picked item's name and its throw-away button.
local info = Instance.new("Frame")
info.Name = "Picked"
info.AnchorPoint = Vector2.new(0.5, 1)
info.Position = UDim2.new(0.5, 0, 1, -10)
info.Size = UDim2.fromOffset(GRID_W, 40)
info.BackgroundTransparency = 1
info.Parent = panel
local infoName = Instance.new("TextLabel")
infoName.Size = UDim2.new(1, -60, 1, 0)
infoName.BackgroundTransparency = 1
UiTheme.Text(infoName, 18)
infoName.TextXAlignment = Enum.TextXAlignment.Left
infoName.Text = ""
infoName.Parent = info
local throw = Instance.new("TextButton")
throw.Name = "Drop"
throw.AnchorPoint = Vector2.new(1, 0.5)
throw.Position = UDim2.new(1, 0, 0.5, 0)
throw.Size = UDim2.fromOffset(48, 36)
throw.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
throw.Font = Enum.Font.GothamBold
throw.TextSize = 20
throw.TextColor3 = Color3.fromRGB(255, 235, 235)
throw.Text = "🗑"
throw.Visible = false
throw.Parent = info
Instance.new("UICorner").Parent = throw
-- 🎁 Give: 1 of the picked item to the nearest crewmate close by (Config.GIVE_ITEM; the server checks it all).
-- Shown only while a crewmate is within range, so the button means "you can hand this over now".
local give = Instance.new("TextButton")
give.Name = "Give"
give.AnchorPoint = Vector2.new(1, 0.5)
give.Position = UDim2.new(1, -56, 0.5, 0)
give.Size = UDim2.fromOffset(48, 36)
give.BackgroundColor3 = Color3.fromRGB(50, 110, 60)
give.Font = Enum.Font.GothamBold
give.TextSize = 20
give.TextColor3 = Color3.fromRGB(235, 255, 235)
give.Text = "🎁"
give.Visible = false
give.Parent = info
Instance.new("UICorner").Parent = give
-- ✋ Hold: a fish goes from the backpack into your hand (the 🍽 Food slot), to eat it there (FoodService; brother A
-- 2026-12-11 "be able to move food that goes in backpack into hand to eat").
local hold = Instance.new("TextButton")
hold.Name = "Hold"
hold.AnchorPoint = Vector2.new(1, 0.5)
hold.Position = UDim2.new(1, -56, 0.5, 0)
hold.Size = UDim2.fromOffset(48, 36)
hold.BackgroundColor3 = Color3.fromRGB(200, 140, 40)
hold.Font = Enum.Font.GothamBold
hold.TextSize = 20
hold.TextColor3 = Color3.new(1, 1, 1)
hold.Text = "✋"
hold.Visible = false
hold.Parent = info
Instance.new("UICorner").Parent = hold
local foodEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Food") :: RemoteEvent
-- 🔨 Place: anything you put on a floor (the missing board, decorations, towers...) goes in your hands in build mode
-- (brother A 2026-12-11: "an item you pick up into inventory, then go to base to place on floor; make other things the
-- same way"). Same as its hotbar slot; things with no hotbar slot are placed only from here.
local placeOf: { [string]: string } = {}
for _, stack in Config.BUILD_PIECE_STACKS :: { { Piece: string, Item: string } } do
	placeOf[stack.Item] = stack.Piece
end
local place = Instance.new("TextButton")
place.Name = "Place"
place.AnchorPoint = Vector2.new(1, 0.5)
place.Size = UDim2.fromOffset(48, 36)
place.BackgroundColor3 = Color3.fromRGB(60, 150, 70)
place.Font = Enum.Font.GothamBold
place.TextSize = 20
place.TextColor3 = Color3.new(1, 1, 1)
place.Text = "🔨"
place.Visible = false
place.Parent = info
Instance.new("UICorner").Parent = place
-- 🍴 Use: eat or drink 1 straight from the bag (boss 2026-12-11 "everything in bag need to be usable or dropped").
local use = Instance.new("TextButton")
use.Name = "Use"
use.AnchorPoint = Vector2.new(1, 0.5)
use.Size = UDim2.fromOffset(48, 36)
use.BackgroundColor3 = Color3.fromRGB(60, 150, 70)
use.Font = Enum.Font.GothamBold
use.TextSize = 20
use.TextColor3 = Color3.new(1, 1, 1)
use.Text = "🍴"
use.Visible = false
use.Parent = info
Instance.new("UICorner").Parent = use
-- What the picked item is for, small, under its name.
local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0, 1)
hint.Position = UDim2.new(0, 0, 1, 2)
hint.Size = UDim2.new(1, -8, 0, 13)
hint.BackgroundTransparency = 1
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.TextTruncate = Enum.TextTruncate.AtEnd
hint.Text = ""
hint.Parent = info
UiTheme.Text(hint, 12, 1.5)
local DROP_LOOSE = (Config :: any).BAG_DROP_LOOSE == true
local DROP_ICON = if DROP_LOOSE then "⬇" else "🗑"
throw.Text = DROP_ICON
local picked: string? = nil
local armed = false
local dropArmToken = 0
use.Activated:Connect(function()
	local k = if picked then ItemInfo.UseKind(picked) else nil
	if k == "throw" then
		local carry = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("Carry")
		if carry and carry:IsA("RemoteEvent") then
			carry:FireServer("AirDrop")
			gui.Enabled = false -- watch it come down
		end
	elseif k == "boat" and picked then
		-- ⚓ this boat out at the raft (one of your own at a time; BoatService swaps it with a splash)
		local boatPick = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("BoatPick")
		if boatPick and boatPick:IsA("RemoteEvent") then
			boatPick:FireServer(picked)
		end
	elseif k and picked then
		foodEvent:FireServer("Use", picked)
	end
end)
local function crewmateNear(): Player?
	local crewId = player:GetAttribute("CrewId")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if typeof(crewId) ~= "string" or not root then
		return nil
	end
	local best: Player? = nil
	local bestDist = Config.GIVE_ITEM.Range
	for _, other in Players:GetPlayers() do
		local otherChar = other.Character
		local otherRoot = otherChar and otherChar:FindFirstChild("HumanoidRootPart") :: BasePart?
		if other ~= player and otherRoot and other:GetAttribute("CrewId") == crewId then
			local d = (otherRoot.Position - root.Position).Magnitude
			if d <= bestDist then
				best, bestDist = other, d
			end
		end
	end
	return best
end
place.Activated:Connect(function()
	local piece = if picked then placeOf[picked] else nil
	if piece then
		HudBus.SetState("Tool", `Piece:{piece}`)
		gui.Enabled = false -- back to the raft to put it down
	end
end)
hold.Activated:Connect(function()
	if picked and (Config.FISH_TYPES :: any)[picked] then
		foodEvent:FireServer("Hold", picked)
	end
end)
give.Activated:Connect(function()
	if picked then
		bagRequest:FireServer("Give", picked)
	end
end)
throw.Activated:Connect(function()
	if not picked then
		return
	end
	if not armed and not DROP_LOOSE then -- first tap arms it, second tap throws the stack away (a drop needs no second tap)
		armed = true
		dropArmToken += 1
		local mine = dropArmToken
		throw.Text = "?"
		throw.BackgroundColor3 = Color3.fromRGB(170, 50, 50)
		task.delay(2, function()
			if dropArmToken == mine and armed then
				armed = false
				throw.Text = DROP_ICON
				throw.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
			end
		end)
		return
	end
	armed = false
	dropArmToken += 1
	throw.Text = DROP_ICON
	throw.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
	bagRequest:FireServer("Drop", picked)
	pcall(function()
		(require(script.Parent:WaitForChild("Audio")) :: any).Play("UiDelete")
	end)
	picked = nil
end)

local rows: { GuiObject } = {}
local function refresh()
	local used = player:GetAttribute("BagUsed")
	local bagSlotsAttr = player:GetAttribute("BagSlots")
	local usedCount = if typeof(used) == "number" then used else 0
	local slots = if typeof(bagSlotsAttr) == "number" then bagSlotsAttr else Config.BAG_SLOTS
	title.Text = `{usedCount} of {slots} slots used`
	local items = {}
	for attribute, value in player:GetAttributes() do
		local name = attribute:sub(6)
		-- Hand things (tools, weapons, hotbar build stacks; Config.ITEM_SECTIONS) live on the hotbar, not in a square.
		local onHotbar = ItemInfo.Section(name) == "Hand" and not (Config :: any).FOODS[name]
		if attribute:sub(1, 5) == "Item_" and typeof(value) == "number" and value > 0 and not onHotbar then
			table.insert(items, { name = name, count = value })
		end
	end
	table.sort(items, function(a, b)
		-- packs first, then by name
		if (packs[a.name] ~= nil) ~= (packs[b.name] ~= nil) then
			return packs[a.name] ~= nil
		end
		return a.name < b.name
	end)
	for _, row in rows do
		row:Destroy()
	end
	table.clear(rows)
	local total = math.max(slots, #items, COLS * 2)
	local totalRows = math.ceil(total / COLS)
	local visibleRows = math.clamp(totalRows, 2, MAX_ROWS)
	list.Size = UDim2.new(0, GRID_W, 0, visibleRows * (CELL + GAP))
	list.ScrollingEnabled = totalRows > MAX_ROWS
	list.ScrollBarThickness = if list.ScrollingEnabled then 4 else 0
	panel.Size = UDim2.fromOffset(GRID_W + 40, 70 + visibleRows * (CELL + GAP) + 52) -- fits the squares
	local stillThere = false
	for i = 1, total do
		local item = items[i]
		local cell = Instance.new("TextButton")
		cell.Name = if item then item.name else "Empty"
		cell.LayoutOrder = i
		cell.AutoButtonColor = false
		cell.Text = ""
		cell.BackgroundColor3 = if item then Color3.fromRGB(122, 100, 64) else Color3.fromRGB(140, 118, 78) -- canvas pockets
		cell.BackgroundTransparency = if item then 0 else 0.35
		cell.Parent = list
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 10)
		round.Parent = cell
		if item then
			local pack = packs[item.name]
			local itemInfo = ItemInfo.Get(item.name)
			local icon = Instance.new("TextLabel")
			icon.Name = "Icon"
			icon.Size = UDim2.fromScale(1, 1)
			icon.BackgroundTransparency = 1
			icon.TextScaled = true
			icon.Font = Enum.Font.GothamBold
			icon.Parent = cell
			local pad = Instance.new("UIPadding")
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 7), UDim.new(0, 15)
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
			pad.Parent = icon
			if ModelPreview.Has(item.name) then
				icon.Text = ""
				ModelPreview.Attach(icon, item.name, {
					Bg = Color3.fromRGB(36, 62, 88),
					StrokeColor = UiTheme.INK,
					StrokeThickness = 2,
					CornerRadius = 8,
				})
			else
				Icons.Put(icon, itemInfo.Icon, 0)
			end
			-- Its name, small but readable, along the bottom (brother A 2026-12-10).
			local name = Instance.new("TextLabel")
			name.Name = "ItemName"
			name.AnchorPoint = Vector2.new(0.5, 1)
			name.Position = UDim2.new(0.5, 0, 1, -1)
			name.Size = UDim2.new(1, -2, 0, 14)
			name.BackgroundTransparency = 1
			name.TextScaled = true
			name.Text = ItemInfo.Short(item.name) -- the word only: the picture is right above it
			name.TextWrapped = false -- one line, shrunk to fit (a wrapped name was cut: "Spanish", "Big Sal's")
			name.TextTruncate = Enum.TextTruncate.AtEnd
			name.ZIndex = 3
			name.Parent = cell
			UiTheme.Text(name)
			local fit = Instance.new("UITextSizeConstraint")
			fit.MaxTextSize = 13
			fit.MinTextSize = 9
			fit.Parent = name
			-- How many: a white bubble top-right with a black "×5", only when more than one.
			if not pack and not worn[item.name] and item.count > 1 then
				local count = Instance.new("TextLabel")
				count.Name = "Count"
				count.AnchorPoint = Vector2.new(1, 0)
				count.Position = UDim2.new(1, 5, 0, -5)
				count.Size = UDim2.fromOffset(0, 22)
				count.AutomaticSize = Enum.AutomaticSize.X
				count.BackgroundColor3 = Color3.new(1, 1, 1)
				count.Font = UiTheme.TITLE_FONT
				count.TextSize = 14
				count.TextColor3 = Color3.fromRGB(15, 15, 20)
				count.RichText = true
				count.Text = `<font size="10">×</font>{item.count}`
				count.ZIndex = 4
				count.Parent = cell
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(1, 0)
				round.Parent = count
				local inner = Instance.new("UIPadding")
				inner.PaddingLeft, inner.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
				inner.Parent = count
				local sizeMin = Instance.new("UISizeConstraint")
				sizeMin.MinSize = Vector2.new(22, 22)
				sizeMin.Parent = count
				local ring = Instance.new("UIStroke")
				ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				ring.Color = Color3.fromRGB(15, 15, 20)
				ring.Thickness = 1.5
				ring.Parent = count
			end
			if pack or worn[item.name] then -- worn gear and packs: a gold edge, they take no slot
				local edge = Instance.new("UIStroke")
				edge.Color = Color3.fromRGB(255, 205, 80)
				edge.Thickness = 2
				edge.Parent = cell
			end
			if picked == item.name then
				stillThere = true
				cell.BackgroundColor3 = UiTheme.PLAIN
			end
			cell.Activated:Connect(function()
				picked = item.name
				armed = false
				refresh()
			end)
		end
		table.insert(rows, cell)
	end
	if not stillThere then
		picked = nil
	end
	if not armed then
		throw.Text = DROP_ICON
		throw.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
	end
	if picked then
		local pack = packs[picked]
		local count = (player:GetAttribute("Item_" .. picked) :: number?) or 0
		infoName.Text = if pack then `{pack.Icon} {pack.Title}`
			elseif worn[picked] then `{ItemInfo.Label(picked)} (worn)`
			else `{ItemInfo.Label(picked)}  ×{count}`
		throw.Visible = not pack and not ((Config :: any).BAG_NO_DROP or {})[picked]
		hint.Text = ItemInfo.Hint(picked)
		local useKind = ItemInfo.UseKind(picked)
		use.Visible = useKind ~= nil
		use.Text = if useKind == "drink" then "💧" elseif useKind == "throw" then "🚁" elseif useKind == "heal" then "💊"
			elseif useKind == "boat" then (if player:GetAttribute("BoatPick") == picked then "✅" else "⚓")
			else "🍴"
		local mate = if throw.Visible then crewmateNear() else nil
		give.Visible = mate ~= nil
		if mate then
			infoName.Text ..= `  → {mate.DisplayName}`
		end
		hold.Visible = (Config.FISH_TYPES :: any)[picked] ~= nil
		place.Visible = placeOf[picked] ~= nil
		if picked == "MissingBoard" then
			throw.Visible = false -- one per base: place it, don't throw it
		end
		local x = if throw.Visible then -56 else 0
		for _, b in { give, hold, place, use } do
			if b.Visible then
				b.Position = UDim2.new(1, x, 0.5, 0)
				x -= 52
			end
		end
	else
		infoName.Text = if #items == 0 then "Empty. Hook things from the sea!" else "Tap an item"
		throw.Visible = false
		give.Visible = false
		hold.Visible = false
		place.Visible = false
		use.Visible = false
		hint.Text = ""
	end
	local buttons = (if throw.Visible then 1 else 0) + (if give.Visible then 1 else 0) + (if hold.Visible then 1 else 0)
		+ (if place.Visible then 1 else 0) + (if use.Visible then 1 else 0)
	infoName.Size = UDim2.new(1, -8 - buttons * 52, 1, -12) -- room for the hint line under it
	hint.Size = UDim2.new(1, -8 - buttons * 52, 0, 13)
end

-- While the bag is open, show/hide 🎁 as crewmates walk in and out of range.
task.spawn(function()
	while true do
		task.wait(0.5)
		if gui.Enabled and picked and (crewmateNear() ~= nil) ~= give.Visible then
			refresh()
		end
	end
end)

player.AttributeChanged:Connect(function(attribute)
	if attribute == "BagFullCount" then
		showToast("🎒 Backpack full! Drop something (G)")
		return
	end
	local name = attribute:sub(6)
	if attribute:sub(1, 5) == "Item_" and packs[name] and (player:GetAttribute(attribute) :: number?) == 1 then
		showToast(`{packs[name].Icon} Found a {packs[name].Title}! {packs[name].Slots} slots`)
	end
	if gui.Enabled and (attribute:sub(1, 5) == "Item_" or attribute == "BagUsed" or attribute == "BagSlots" or attribute == "BoatPick") then
		refresh()
	end
end)
bagRequest.OnClientEvent:Connect(function(action, ok, info, ...)
	if action == "Drop" and ok and typeof(info) == "string" then
		showToast(if DROP_LOOSE then `⬇ Dropped {ItemInfo.Label(info)}` else `Threw away the {info}`)
	elseif action == "Give" and typeof(info) == "string" then
		local to = select(1, ...)
		showToast(if ok then `🎁 Gave 1 {ItemInfo.Label(info)} to {to}` else `Can't give: {info}`)
	elseif action == "Got" and typeof(ok) == "string" and typeof(info) == "string" then
		showToast(`🎁 {info} gave you 1 {ItemInfo.Label(ok)}`)
	end
end)
refresh()

local function toggle()
	gui.Enabled = not gui.Enabled
	armed = false
	dropArmToken += 1
	if gui.Enabled then
		refresh()
	end
end
HudBus.Register("Inventory", toggle)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.G then
		toggle()
	end
end)
