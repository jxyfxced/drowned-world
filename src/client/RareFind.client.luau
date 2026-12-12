--!strict
-- Rare-find callout, client side (display only). Listens to Remotes.RareFind from RareFindService:
--   "Found", finder, item, rarity, firstTime
-- The finder gets a card bottom-left (made to be screenshotted); everyone else gets a short feed
-- line top-right. The tag over the finder's head is made by the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RareFind") :: RemoteEvent

type Rarity = { Rank: number, Color: Color3 }
local rarities = Config.RARE_RARITIES :: { [string]: Rarity }

local ROMAN = { "I", "II", "III", "IV", "V", "VI" }
local FEED_MAX = 3
local FEED_SECONDS = 6

local gui = Instance.new("ScreenGui")
gui.Name = "RareFind"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

-- The finder's card ------------------------------------------------------------------------------

local card = Instance.new("TextButton") -- a button so a click closes it
card.Name = "Card"
card.AutoButtonColor = false
card.Text = ""
-- Bottom-left, so the player and the tag over their head stay in view for a screenshot.
card.AnchorPoint = Vector2.new(0, 1)
card.Position = UDim2.new(0, 16, 1, -84) -- above the hotbar row (HudLayout)
card.Size = UDim2.fromOffset(320, 150)
card.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
card.BackgroundTransparency = 0.08
card.Visible = false
card.Parent = gui

local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 12)
cardCorner.Parent = card

local cardStroke = Instance.new("UIStroke")
cardStroke.Thickness = 3
cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
cardStroke.Parent = card

local cardScale = Instance.new("UIScale")
cardScale.Parent = card

local function cardLabel(name: string, y: number, h: number, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 12, 0, y)
	label.Size = UDim2.new(1, -24, 0, h)
	label.Font = font
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = card
	return label
end

local rarityText = cardLabel("Rarity", 10, 30, Enum.Font.GothamBlack)
local itemText = cardLabel("Item", 42, 44, Enum.Font.GothamBold)
local firstText = cardLabel("First", 88, 20, Enum.Font.GothamMedium)
local footText = cardLabel("Foot", 114, 24, Enum.Font.Gotham)
footText.TextColor3 = Color3.fromRGB(170, 190, 205)

local cardShown = 0

local function showCard(item: string, rarityName: string, color: Color3, firstTime: boolean)
	cardShown += 1
	local mine = cardShown
	cardStroke.Color = color
	rarityText.TextColor3 = color
	rarityText.Text = `★ {string.upper(rarityName)} FIND ★`
	itemText.Text = item
	firstText.Text = if firstTime then "First one ever!" else ""
	local day = player:GetAttribute("RunDay")
	local act = player:GetAttribute("Act")
	local dayText = if typeof(day) == "number" then `Day {day}` else "Day ?"
	local actText = if typeof(act) == "number" then ` · Act {ROMAN[act] or tostring(act)}` else ""
	footText.Text = `{player.DisplayName} · {dayText}{actText}`
	card.Visible = true
	cardScale.Scale = 0.6
	TweenService:Create(cardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.delay(Config.RARE_CARD_SECONDS, function()
		if cardShown == mine then
			card.Visible = false
		end
	end)
end

card.Activated:Connect(function()
	cardShown += 1
	card.Visible = false
end)

-- Feed lines for everyone else -------------------------------------------------------------------

local feed = Instance.new("Frame")
feed.Name = "Feed"
feed.BackgroundTransparency = 1
feed.AnchorPoint = Vector2.new(1, 0)
feed.Position = UDim2.new(1, -16, 0, 70) -- top-right, above the HUD button column
feed.Size = UDim2.fromOffset(340, FEED_MAX * 28)
feed.Parent = gui
-- Left of the mini map (top-right corner is the mini map's, brother A 2026-12-11).
local function besideMap()
	local cam = workspace.CurrentCamera
	local px = (Config :: any).MinimapPx(if cam then cam.ViewportSize.Y else 720)
	feed.Position = UDim2.new(1, -(Config.MINIMAP.Right + px + (if px > 0 then 12 else 0)), feed.Position.Y.Scale, feed.Position.Y.Offset)
end
besideMap()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(besideMap)
end

local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.VerticalAlignment = Enum.VerticalAlignment.Top
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 4)
layout.Parent = feed

local feedOrder = 0

local function addFeedLine(text: string, color: Color3)
	-- Phone (short screen): one toast at a time above the tool bar instead of a feed column (Toast.luau).
	local Toast = require(script.Parent:WaitForChild("Toast"))
	if Toast.IsShort() then
		Toast.Queue(text, 2.2, color)
		return
	end
	feedOrder += 1
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.LayoutOrder = feedOrder
	line.Size = UDim2.new(1, 0, 0, 24)
	line.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
	line.BackgroundTransparency = 0.35
	line.Font = Enum.Font.GothamBold
	line.TextScaled = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextColor3 = color
	line.Text = "  " .. text
	line.Parent = feed
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = line

	local lines = {}
	for _, child in feed:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	table.sort(lines, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #lines - FEED_MAX do
		lines[i]:Destroy()
	end
	task.delay(FEED_SECONDS, function()
		if line.Parent then
			line:Destroy()
		end
	end)
end

remote.OnClientEvent:Connect(function(kind: any, finder: any, item: any, rarityName: any, firstTime: any)
	if kind ~= "Found" or typeof(finder) ~= "Instance" or not finder:IsA("Player") then
		return
	end
	if typeof(item) ~= "string" or typeof(rarityName) ~= "string" then
		return
	end
	local rarity = rarities[rarityName]
	local color = if rarity then rarity.Color else Color3.new(1, 1, 1)
	if finder == player then
		showCard(item, rarityName, color, firstTime == true)
	else
		addFeedLine(`{finder.DisplayName} found a {rarityName} {item}!`, color)
	end
end)
