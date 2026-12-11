--!strict
-- Craft menu on C (design.md §8 "Craft (C)"; remade by A-AI 2026-12-09, brother A: "make way better craft menu").
-- Cards like the hits: a big picture, the name, what it costs (green = you have enough, red = not yet), and one big
-- button: green "Craft" when you can, grey with the reason when you can't ("🔥 Lv 2", "Need more"). What you can craft
-- right now comes first. "Craft" asks the server; the server checks bench, items and cooldown again.
-- Reads Player attributes "Item_<Name>", "Chest_<Name>" and "BenchTier" (set by CraftingService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ActionAnims = require(script.Parent:WaitForChild("ActionAnims"))
local ItemInfo = require(Shared:WaitForChild("ItemInfo"))
local Icons = require(Shared:WaitForChild("Icons"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CraftRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

type Recipe = { Name: string, Tier: number, Amount: number, Cost: { [string]: number } }
local recipes = Config.CRAFT_RECIPES :: { Recipe }

-- Compact cards (brother A 2026-12-10: "better craft UI, more organized and more visible before scrolling"): six
-- across and two rows fit on a phone without scrolling.
local CARD_W, CARD_H = 106, 124
local RED = Color3.fromRGB(255, 120, 110)
local GREEN = Color3.fromRGB(140, 240, 150)

local gui = Instance.new("ScreenGui")
gui.Name = "CraftPanel"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.53)
panel.Size = UDim2.fromScale(0.94, 0.86)
panel.Parent = gui
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(6 * CARD_W + 5 * 8 + 40, 2 * CARD_H + 8 + 96)
limit.Parent = panel

UiTheme.Skin(gui, panel, "Craft", "🔨", function()
	gui.Enabled = false
end)
UiTheme.Story(panel, "wood") -- looks like the real thing in the story (UiTheme.Story)

local benchLabel = Instance.new("TextLabel")
benchLabel.Position = UDim2.fromOffset(0, 26)
benchLabel.Size = UDim2.new(1, 0, 0, 22)
benchLabel.BackgroundTransparency = 1
benchLabel.TextColor3 = UiTheme.SOFT
benchLabel.Font = Enum.Font.GothamBold
benchLabel.TextSize = 15
benchLabel.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "Cards"
list.Position = UDim2.fromOffset(16, 50)
list.Size = UDim2.new(1, -32, 1, -80)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = UiTheme.EDGE
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.Parent = panel
-- One section per fire level, and inside a level the same kinds next to each other (brother A 2026-12-11:
-- "categorize work bench by level and each level put same categories in the level near each other").
local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 6)
listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
listLayout.Parent = list
local sections: { [number]: Frame } = {}
local function sectionFor(level: number): Frame
	local found = sections[level]
	if found then
		return found
	end
	local sec = Instance.new("Frame")
	sec.Name = "Level" .. level
	sec.LayoutOrder = level
	sec.BackgroundTransparency = 1
	sec.Size = UDim2.new(1, -8, 0, 0)
	sec.AutomaticSize = Enum.AutomaticSize.Y
	sec.Parent = list
	local secLayout = Instance.new("UIListLayout")
	secLayout.SortOrder = Enum.SortOrder.LayoutOrder
	secLayout.Padding = UDim.new(0, 4)
	secLayout.Parent = sec
	local head = Instance.new("TextLabel")
	head.Name = "Header"
	head.LayoutOrder = 0
	head.Size = UDim2.new(1, 0, 0, 26)
	head.BackgroundTransparency = 1
	head.Font = UiTheme.TITLE_FONT
	head.TextSize = 20
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.TextColor3 = Color3.fromRGB(255, 205, 90)
	head.Text = `🔥 Level {level}`
	head.Parent = sec
	local cardsFrame = Instance.new("Frame")
	cardsFrame.Name = "Cards"
	cardsFrame.LayoutOrder = 1
	cardsFrame.BackgroundTransparency = 1
	cardsFrame.Size = UDim2.new(1, 0, 0, 0)
	cardsFrame.AutomaticSize = Enum.AutomaticSize.Y
	cardsFrame.Parent = sec
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(CARD_W, CARD_H)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = cardsFrame
	sections[level] = sec
	return sec
end
local KIND_ORDER: { [string]: number } = {}
for i, kind in Config.CRAFT_KIND_ORDER do
	KIND_ORDER[kind] = i
end
local function kindRank(name: string): number
	local kind = Config.CRAFT_KIND[name]
	return if kind then (KIND_ORDER[kind] or 99) else 99
end
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 4)
pad.PaddingBottom = UDim.new(0, 4)
pad.Parent = list

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.new(0.5, 0, 1, -8)
status.Size = UDim2.new(1, -20, 0, 26)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(255, 225, 130)
status.Font = UiTheme.TITLE_FONT
status.TextSize = 20
status.Text = ""
status.Parent = panel

local function have(item: string): number
	local v = player:GetAttribute("Item_" .. item)
	local c = player:GetAttribute("Chest_" .. item) -- the Supply Chest, while you stand at your bench
	return (if typeof(v) == "number" then v else 0) + (if typeof(c) == "number" then c else 0)
end

type Card = { recipe: Recipe, frame: Frame, costs: { [string]: TextLabel }, button: TextButton, owned: TextLabel, index: number, pic: TextLabel, mystery: TextLabel, name: TextLabel, costRow: Frame, title: string }
local cards: { Card } = {}

for i, recipe in recipes do
	local info = ItemInfo.Get(recipe.Name)
	local card = Instance.new("Frame")
	card.Name = recipe.Name
	card.LayoutOrder = kindRank(recipe.Name) * 100 + i -- same kinds side by side, in recipe order
	card.Parent = (sectionFor(math.max(1, recipe.Tier)) :: any).Cards -- Tier 0 (no fire needed) shows under Level 1
	UiTheme.Row(card)

	local pic = Instance.new("TextLabel")
	pic.Name = "Icon"
	pic.AnchorPoint = Vector2.new(0.5, 0)
	pic.Position = UDim2.new(0.5, 0, 0, 5)
	pic.Size = UDim2.fromOffset(46, 40)
	pic.BackgroundTransparency = 1
	pic.TextScaled = true
	pic.Font = Enum.Font.GothamBold
	pic.Parent = card
	Icons.Put(pic, info.Icon, 0)
	-- Far-off levels show a "?" until the crew's fire is one level below (99 Nights' "?" boxes: you want to know).
	local mystery = Instance.new("TextLabel")
	mystery.Name = "Mystery"
	mystery.Position = pic.Position
	mystery.Size = pic.Size
	mystery.AnchorPoint = pic.AnchorPoint
	mystery.BackgroundTransparency = 1
	mystery.Text = "?"
	mystery.TextScaled = true
	mystery.Font = Enum.Font.GothamBlack
	mystery.TextColor3 = Color3.new(1, 1, 1)
	mystery.Visible = false
	mystery.Parent = card

	local owned = Instance.new("TextLabel") -- how many you hold, small top-right
	owned.Name = "Owned"
	owned.AnchorPoint = Vector2.new(1, 0)
	owned.Position = UDim2.new(1, -8, 0, 6)
	owned.Size = UDim2.fromOffset(44, 18)
	owned.BackgroundTransparency = 1
	owned.TextXAlignment = Enum.TextXAlignment.Right
	owned.Font = Enum.Font.GothamBold
	owned.TextSize = 13
	owned.TextColor3 = UiTheme.SOFT
	owned.Parent = card

	local name = Instance.new("TextLabel")
	name.Position = UDim2.fromOffset(3, 45)
	name.Size = UDim2.new(1, -6, 0, 18)
	name.BackgroundTransparency = 1
	name.Font = UiTheme.TITLE_FONT
	name.TextSize = 15
	name.TextColor3 = UiTheme.TEXT
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Text = info.Title
	name.Parent = card

	-- Cost chips: the picture and how many it takes ("🪵 2"), green with a tick when you have enough. No "46/2"
	-- (brother A's phone screenshot: confusing numbers).
	local costRow = Instance.new("Frame")
	costRow.Position = UDim2.fromOffset(2, 62)
	costRow.Size = UDim2.new(1, -4, 0, 24)
	costRow.BackgroundTransparency = 1
	costRow.Parent = card
	local cl = Instance.new("UIGridLayout")
	cl.CellSize = UDim2.fromOffset(32, 24)
	cl.CellPadding = UDim2.fromOffset(1, 0)
	cl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	cl.SortOrder = Enum.SortOrder.Name
	cl.Parent = costRow
	local costs: { [string]: TextLabel } = {}
	for item, _ in recipe.Cost do
		local chip = Instance.new("TextLabel")
		chip.Name = item
		chip.BackgroundTransparency = 1
		chip.Font = Enum.Font.GothamBold
		chip.TextScaled = true
		chip.Parent = costRow
		costs[item] = chip
	end

	local button = Instance.new("TextButton")
	button.Name = "Craft"
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -5)
	button.Size = UDim2.new(1, -10, 0, 30)
	button.TextSize = 17
	button.Text = "Craft"
	button.Parent = card
	UiTheme.Button(button, "go")
	button.Activated:Connect(function()
		requestEvent:FireServer("Craft", recipe.Name)
		ActionAnims.Play("Craft", 1.3)
	end)

	table.insert(cards, { recipe = recipe, frame = card, costs = costs, button = button, owned = owned, index = i, pic = pic, mystery = mystery, name = name, costRow = costRow, title = info.Title })
end

-- The highest campfire level the crew reached (raft "FireLevel", never goes down).
local function fireLevel(): number
	local rafts = workspace:FindFirstChild("Rafts")
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = rafts and ((if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil) or rafts:FindFirstChild(`Raft_{player.UserId}`))
	local lvl = raft and raft:GetAttribute("FireLevel")
	return if typeof(lvl) == "number" then lvl else 1
end

-- Display only: the server checks all of this again.
local function refresh()
	local bench = player:GetAttribute("BenchTier")
	local tier = if typeof(bench) == "number" then bench else 0
	benchLabel.Text = if tier > 0 then `At the Supply Bench  ·  🔥 Lv {tier}` else "🔥 Go to the Supply Bench to craft more"
	for _, c in cards do
		local canPay = true
		for item, n in c.recipe.Cost do
			local h = have(item)
			local enough = h >= n
			canPay = canPay and enough
			local chip = c.costs[item]
			chip.Text = `{ItemInfo.Get(item).Icon}{n}`
			chip.TextColor3 = if enough then GREEN else RED
		end
		local n = have(c.recipe.Name)
		c.owned.Text = if n > 0 then `×{n}` else ""
		local hidden = c.recipe.Tier > fireLevel() + 1
		c.pic.Visible = not hidden
		c.mystery.Visible = hidden
		c.costRow.Visible = not hidden
		c.name.Text = if hidden then "???" else c.title
		local tierOk = tier >= c.recipe.Tier
		local ready = canPay and tierOk
		c.button.Text = if ready then "Craft" elseif not tierOk then `🔥 Lv {c.recipe.Tier}` else "Need more"
		UiTheme.Button(c.button, if ready then "go" else "off")
	end
end

player.AttributeChanged:Connect(function(attribute)
	if gui.Enabled and (attribute == "BenchTier" or attribute:sub(1, 5) == "Item_" or attribute:sub(1, 6) == "Chest_") then
		refresh()
	end
end)

local function toggle()
	gui.Enabled = not gui.Enabled
	status.Text = ""
	if gui.Enabled then
		refresh()
	end
end
HudBus.Register("Craft", toggle)
-- The Supply Bench's "Craft" prompt (SupplyBenchService) opens this panel.
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CraftPrompt" and not gui.Enabled then
		toggle()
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

local statusToken = 0
requestEvent.OnClientEvent:Connect(function(_action: string, ok: boolean, detail: string?)
	statusToken += 1
	local mine = statusToken
	if ok and detail then
		pcall(function() -- a quick saw, then the click of it done
			local Audio = require(script.Parent:WaitForChild("Audio")) :: any
			Audio.Play("Craft")
			task.delay(0.9, function()
				Audio.Play("CraftDone")
			end)
		end)
		status.Text = `✨ Made a {ItemInfo.Get(detail).Title}!`
		for _, c in cards do -- the card you made bounces
			if c.recipe.Name == detail then
				local s = c.frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
				s.Parent = c.frame
				s.Scale = 1.12
				TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		end
	else
		status.Text = `Can't craft: {detail or "no"}`
	end
	task.delay(3, function()
		if statusToken == mine then
			status.Text = ""
		end
	end)
end)
