--!strict
-- Captain Lou's swap shop and your coins (brother A 2026-12-09: "chests give currency for a trader"; 2026-12-10 the
-- shop moved off the helpers onto Lou's boat, TraderService).
-- * Coin counter (top right): 💰 and the number, always there once you have coins.
-- * Shop panel: opens when you pick "Trade" at Hank (server sends "Open"). Three big cards (icon, name, price);
--   tap one to buy (the server checks everything, Remotes.Shop). Grey card = not enough coins. Closes when you walk off.
-- Kid rules: 3 choices, icons first, no text over 2 words, one big X.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local player = Players.LocalPlayer
local shopEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Shop") :: RemoteEvent

local DARK = Color3.fromRGB(25, 25, 31)
local GOLD = Color3.fromRGB(255, 210, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "Shop"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local function round(inst: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end
local function stroke(inst: GuiObject, color: Color3, t: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = t
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end

-- Coin counter
local coinBox = Instance.new("TextLabel")
coinBox.Name = "Coins"
coinBox.AnchorPoint = Vector2.new(1, 0)
-- In the row under the mini map, left of the 270px-wide places/bosses/mom counter bar without overlapping it
local function coinSpot()
	local cam = workspace.CurrentCamera
	local vh = if cam then cam.ViewportSize.Y else 720
	local px = (Config :: any).MinimapPx(vh)
	local f = math.clamp(vh / 560, 0.7, 1)
	local goalsW = math.ceil(270 * f)
	coinBox.Position = UDim2.new(1, -14 - goalsW - 12, 0, Config.MINIMAP.Top + px + (if px > 0 then 10 else 2))
end
coinSpot()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(coinSpot)
end
coinBox.Size = UDim2.fromOffset(120, 40)
coinBox.BackgroundColor3 = DARK
coinBox.BackgroundTransparency = 0.15
coinBox.TextColor3 = GOLD
coinBox.Font = Enum.Font.FredokaOne
coinBox.TextSize = 26
coinBox.Text = "💰 0"
coinBox.Visible = false
coinBox.Parent = gui
round(coinBox, 14)
do -- chunky gold badge (UiTheme)
	local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
	UiTheme.Gloss(coinBox, UiTheme.KINDS.main[1], UiTheme.KINDS.main[2])
	UiTheme.Outline(coinBox, UiTheme.KINDS.main[3], 4)
	UiTheme.Shine(coinBox, 12)
	UiTheme.Text(coinBox, 26)
end

local function coins(): number
	return (player:GetAttribute("Item_Coins") :: number?) or 0
end
local shown = 0
local function updateCoins()
	local c = coins()
	coinBox.Visible = c > 0 and player:GetAttribute("InLobby") ~= true
	coinBox.Text = `💰 {c}`
	if c > shown then
		coinBox.Size = UDim2.fromOffset(140, 48)
		TweenService:Create(coinBox, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(120, 40) }):Play()
	end
	shown = c
end
player:GetAttributeChangedSignal("Item_Coins"):Connect(updateCoins)
player:GetAttributeChangedSignal("InLobby"):Connect(updateCoins)
updateCoins()

-- Big pop in the middle of the screen (medkit, raid).
local function bigPop(text: string, color: Color3)
	local pop = Instance.new("TextLabel")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.32)
	pop.Size = UDim2.fromOffset(520, 70)
	pop.BackgroundTransparency = 1
	pop.TextColor3 = color
	pop.TextStrokeTransparency = 0.1
	pop.Font = Enum.Font.FredokaOne
	pop.TextSize = 46
	pop.Text = text
	pop.Parent = gui
	TweenService:Create(pop, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(2.7, function()
		pop:Destroy()
	end)
end
-- "+12 💰" pop when a chest opens.
player:GetAttributeChangedSignal("LastChest"):Connect(function()
	local info = player:GetAttribute("LastChest")
	if typeof(info) ~= "string" then
		return
	end
	local tier, n = string.match(info, "^(%a+)|(%d+)")
	local special = string.match(info, "|([%a]+)$")
	if special == "ScubaGear" then
		bigPop("🤿 Scuba Gear! Way more air!", Color3.fromRGB(80, 240, 255))
		return
	end
	local pop = Instance.new("TextLabel")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.4)
	pop.Size = UDim2.fromOffset(260, 60)
	pop.BackgroundTransparency = 1
	pop.TextColor3 = GOLD
	pop.TextStrokeTransparency = 0.2
	pop.Font = Enum.Font.FredokaOne
	pop.TextSize = if tier == "Safe" then 52 else 40
	pop.Text = `+{n} 💰`
	pop.Parent = gui
	Audio.Play("Chest")
	TweenService:Create(pop, TweenInfo.new(1.4), { Position = UDim2.fromScale(0.5, 0.28), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.5, function()
		pop:Destroy()
	end)
end)

player:GetAttributeChangedSignal("MedkitUsed"):Connect(function()
	bigPop("💊 Back up!", Color3.fromRGB(120, 255, 140))
end)
-- Raids (brother A 2026-12-11: no big warning text mid-screen): a raider-boat cue at the screen edge on the side the
-- nearest raider is (top edge until one is close), a red edge pulse; the bell / horn come from AudioMix.
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))
local function nearestRaider(): Vector3?
	local folder = workspace:FindFirstChild("Mimics")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not folder or not root or not root:IsA("BasePart") then
		return nil
	end
	local me = (root :: BasePart).Position
	local best: Vector3? = nil
	local bestD = 400
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Raider") == true then
			local p = m:GetPivot().Position
			local d = (p - me).Magnitude
			if d < bestD then
				bestD = d
				best = p
			end
		end
	end
	return best
end
local function raidCue()
	EdgeWarn.Show("Raid", { icon = "🚤", color = Color3.fromRGB(255, 80, 60), at = nearestRaider, topIfLost = true, pulse = Color3.fromRGB(220, 30, 30), seconds = 8 })
end
player:GetAttributeChangedSignal("RaidNight"):Connect(function() -- per crew (MimicService)
	if player:GetAttribute("RaidNight") == true then
		raidCue()
	end
end)
player:GetAttributeChangedSignal("DayRaid"):Connect(function()
	if player:GetAttribute("DayRaid") == true then
		raidCue()
	end
end)

-- Shop panel: Captain Lou's chalkboard (story.md "Captain Lou"; brother A 2026-12-10: "shops should have way more and
-- better UI based on story theme"). A wooden frame round a green chalkboard, chalk words, three wooden tabs (Build /
-- Light / Survive) and up to 5 crate cards a tab with a cardboard price tag: all visible at once, no scrolling.
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local WOOD = Color3.fromRGB(122, 78, 44)
local WOOD_DARK = Color3.fromRGB(74, 44, 24)
-- 2026-12-12 (brother A: "I want his shop to be upgraded. It looks very plain"): a market stall on Lou's boat. A red and
-- white striped awning with scallops over a sunny plank counter, picture tiles like the craft bench (the item's own
-- picture, big), and the price as a coin + number on a tag. Locked (grey) tiles when you can't pay yet.
local CHALK_BOARD = Color3.fromRGB(214, 168, 112) -- (was a green chalkboard) warm painted counter planks
local CHALK = Color3.fromRGB(245, 245, 232)
local TAG = Color3.fromRGB(232, 200, 140)

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.53)
panel.Size = UDim2.fromOffset(700, 400)
panel.BackgroundColor3 = WOOD
panel.Visible = false
panel.Parent = gui
round(panel, 18)
stroke(panel, WOOD_DARK, 5)
local scale = Instance.new("UIScale")
scale.Parent = panel

-- The awning: red and white stripes, scalloped edge, over the whole stall.
local awning = Instance.new("Frame")
awning.Name = "Awning"
awning.AnchorPoint = Vector2.new(0.5, 1)
awning.Position = UDim2.new(0.5, 0, 0, 22)
awning.Size = UDim2.new(1, 36, 0, 64)
awning.BackgroundColor3 = Color3.new(1, 1, 1)
awning.ZIndex = 2
awning.Parent = panel
round(awning, 14)
stroke(awning, Color3.fromRGB(150, 30, 30), 4)
do
	local keys = {}
	local n = 10
	for i = 0, n - 1 do
		local c = if i % 2 == 0 then Color3.fromRGB(230, 60, 55) else Color3.fromRGB(255, 248, 238)
		table.insert(keys, ColorSequenceKeypoint.new(i / n, c))
		table.insert(keys, ColorSequenceKeypoint.new(math.min(1, (i + 1) / n - 0.001), c))
	end
	keys[#keys] = ColorSequenceKeypoint.new(1, keys[#keys].Value)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(keys)
	g.Parent = awning
	for i = 0, n - 1 do -- scallops hanging under each stripe
		local sc = Instance.new("Frame")
		sc.AnchorPoint = Vector2.new(0.5, 0.5)
		sc.Position = UDim2.new((i + 0.5) / n, 0, 1, 0)
		sc.Size = UDim2.new(1 / n, -2, 0, 22)
		sc.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(230, 60, 55) else Color3.fromRGB(255, 248, 238)
		sc.ZIndex = 1
		sc.Parent = awning
		local r = Instance.new("UICorner")
		r.CornerRadius = UDim.new(0.5, 0)
		r.Parent = sc
	end
end

local board = Instance.new("Frame")
board.Position = UDim2.fromOffset(16, 84)
board.Size = UDim2.new(1, -32, 1, -80)
board.BackgroundColor3 = CHALK_BOARD
board.Parent = panel
round(board, 10)
stroke(board, WOOD_DARK, 3)
do -- a little chalk dust shading
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 200, 185))
	g.Parent = board
	for i = 1, 3 do -- plank seams
		local seam = Instance.new("Frame")
		seam.BackgroundColor3 = WOOD_DARK
		seam.BackgroundTransparency = 0.7
		seam.BorderSizePixel = 0
		seam.Position = UDim2.new(0, 4, i / 4, 0)
		seam.Size = UDim2.new(1, -8, 0, 2)
		seam.Parent = board
	end
end

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(22, -38)
title.ZIndex = 4
title.Size = UDim2.fromOffset(240, 50)
title.Font = Enum.Font.PermanentMarker
title.TextSize = 32
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Swap Shop"
title.Parent = panel
UiTheme.Text(title, 32)

local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(0.5, 0.5)
close.Position = UDim2.new(1, -6, 0, 6)
close.Size = UDim2.fromOffset(46, 46)
close.BackgroundColor3 = Color3.fromRGB(220, 70, 60)
close.Font = Enum.Font.GothamBlack
close.TextSize = 24
close.TextColor3 = Color3.new(1, 1, 1)
close.Text = "X"
close.ZIndex = 5
close.Parent = panel
UiTheme.Chunky(close, "close")
close.Font = Enum.Font.GothamBlack
round(close, 23)

-- Tabs: wooden tags along the top edge.
local tabRow = Instance.new("Frame")
tabRow.BackgroundTransparency = 1
tabRow.AnchorPoint = Vector2.new(1, 0)
tabRow.Position = UDim2.new(1, -40, 0, 30)
tabRow.Size = UDim2.fromOffset(390, 48)
tabRow.Parent = panel
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
tabLayout.Padding = UDim.new(0, 8)
tabLayout.Parent = tabRow

local row = Instance.new("Frame")
row.BackgroundTransparency = 1
row.Position = UDim2.fromOffset(12, 14)
row.Size = UDim2.new(1, -24, 1, -28)
row.Parent = board
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.Padding = UDim.new(0, 12)
layout.Parent = row

local function defOf(item: string): any
	for _, d in Config.TRADER_ITEMS do
		if d.Item == item then
			return d
		end
	end
	return nil
end

local tab = (Config :: any).TRADER_TABS[1].Name
local shopKind: string? = nil -- nil = Captain Lou; "GunShop" = the gun counter at Sunny Bay Outdoors (Config.GUN_SHOP)
local tabButtons: { [string]: TextButton } = {}
local cards: { TextButton } = {}
local fill: () -> ()

for _, t in (Config :: any).TRADER_TABS do
	local b = Instance.new("TextButton")
	b.Name = t.Name
	b.Size = UDim2.fromOffset(124, 46)
	b.BackgroundColor3 = WOOD_DARK
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 24
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = `{t.Icon} {t.Name}`
	b.Parent = tabRow
	round(b, 12)
	stroke(b, Color3.fromRGB(40, 22, 10), 3)
	UiTheme.Text(b, 24)
	b.Activated:Connect(function()
		tab = t.Name
		fill()
	end)
	tabButtons[t.Name] = b
end

fill = function()
	for _, c in cards do
		c:Destroy()
	end
	table.clear(cards)
	for _, t in (Config :: any).TRADER_TABS do -- only this counter's tabs
		local b = tabButtons[t.Name]
		if b then
			b.Visible = t.Shop == shopKind
		end
	end
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == tab then Color3.fromRGB(255, 190, 70) else WOOD_DARK
	end
	for _, d in Config.TRADER_ITEMS do
		if (d :: any).Tab ~= tab or (d :: any).Shop ~= shopKind then
			continue
		end
		local item = d.Item
		local can = coins() >= d.Price
		-- A crate card: wood box, chalk picture, the name, a cardboard price tag hanging on a string.
		local card = Instance.new("TextButton")
		card.Name = item
		card.Size = UDim2.fromOffset(118, 236)
		card.BackgroundColor3 = if can then Color3.fromRGB(176, 126, 76) else Color3.fromRGB(110, 92, 74)
		card.AutoButtonColor = can
		card.Text = ""
		card.Parent = row
		round(card, 12)
		stroke(card, WOOD_DARK, 3)
		UiTheme.Pressable(card)
		for _, y in { 0.3, 0.62 } do -- crate slats
			local slat = Instance.new("Frame")
			slat.BackgroundColor3 = WOOD_DARK
			slat.BackgroundTransparency = 0.55
			slat.BorderSizePixel = 0
			slat.Position = UDim2.new(0, 6, y, 0)
			slat.Size = UDim2.new(1, -12, 0, 3)
			slat.Parent = card
		end
		-- the item's own picture (Icons, like the craft bench), big on a light spot; emoji when there's no picture
		local spot = Instance.new("Frame")
		spot.AnchorPoint = Vector2.new(0.5, 0)
		spot.Position = UDim2.new(0.5, 0, 0, 8)
		spot.Size = UDim2.fromOffset(92, 82)
		spot.BackgroundColor3 = Color3.fromRGB(255, 246, 222)
		spot.BackgroundTransparency = if can then 0.1 else 0.5
		spot.Parent = card
		round(spot, 16)
		local image = Icons.Image(item) or Icons.Image(d.Icon)
		if image then
			local pic = Instance.new("ImageLabel")
			pic.BackgroundTransparency = 1
			pic.AnchorPoint = Vector2.new(0.5, 0.5)
			pic.Position = UDim2.fromScale(0.5, 0.5)
			pic.Size = UDim2.fromScale(0.9, 0.95)
			pic.ScaleType = Enum.ScaleType.Fit
			if not Icons.Set(pic, item) then
				Icons.Set(pic, d.Icon)
			end
			pic.ImageTransparency = if can then 0 else 0.35
			pic.Parent = spot
		else
			local icon = Instance.new("TextLabel")
			icon.BackgroundTransparency = 1
			icon.Size = UDim2.fromScale(1, 1)
			icon.TextScaled = true
			icon.Text = d.Icon
			icon.Parent = spot
		end
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromOffset(4, 92)
		name.Size = UDim2.new(1, -8, 0, 30)
		name.Font = Enum.Font.FredokaOne
		name.TextScaled = true
		name.TextColor3 = Color3.new(1, 1, 1)
		name.Text = if d.Amount > 1 then `{d.Label} ×{d.Amount}` else d.Label
		name.Parent = card
		UiTheme.Text(name, 22)
		local string_ = Instance.new("Frame")
		string_.BackgroundColor3 = Color3.fromRGB(240, 230, 200)
		string_.BorderSizePixel = 0
		string_.AnchorPoint = Vector2.new(0.5, 0)
		string_.Position = UDim2.new(0.5, 0, 0, 120)
		string_.Size = UDim2.fromOffset(2, 26)
		string_.Parent = card
		local price = Instance.new("TextLabel")
		price.AnchorPoint = Vector2.new(0.5, 1)
		price.Position = UDim2.new(0.5, 0, 1, -14)
		price.Size = UDim2.new(1, -18, 0, 58)
		price.BackgroundColor3 = if can then TAG else Color3.fromRGB(150, 140, 125)
		price.Font = Enum.Font.PermanentMarker
		price.TextSize = 28
		price.TextColor3 = if can then Color3.fromRGB(60, 40, 20) else Color3.fromRGB(90, 80, 70)
		price.Text = `💰{d.Price}`
		price.Rotation = -4
		price.Parent = card
		round(price, 8)
		stroke(price, Color3.fromRGB(120, 90, 50), 2)
		card.Activated:Connect(function()
			shopEvent:FireServer("Buy", item, shopKind)
		end)
		table.insert(cards, card)
	end
end

local open = false
local function setOpen(on: boolean)
	open = on
	panel.Visible = on
	if on then
		fill()
		local view = workspace.CurrentCamera.ViewportSize
		local fx, fy = UiTheme.PanelFit() -- smaller on a phone (brother A 2026-12-12)
		local fit = math.min(1, view.X * fx / 736, view.Y * math.min(fy, 0.8) / 440) -- (the awning sticks out above and to the sides)
		UiTheme.ThumbClose(close, fit)
		close.Position = UDim2.new(1, -4, 0, 4) -- on the corner: the tab tags sit just inside it
		scale.Scale = fit * 0.8
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = fit }):Play()
	end
end
close.Activated:Connect(function()
	setOpen(false)
end)
-- Tap outside, B or Esc closes it too; it draws over the HUD while open (UiTheme.Modal).
UiTheme.Modal(gui, panel, function()
	setOpen(false)
end)

local shopTitle = "Swap Shop"
shopEvent.OnClientEvent:Connect(function(action, ok, reason)
	if action == "Open" then
		shopKind = if ok == "GunShop" then "GunShop" else nil
		for _, t in (Config :: any).TRADER_TABS do -- open on this counter's first tab
			if t.Shop == shopKind then
				tab = t.Name
				break
			end
		end
		shopTitle = if shopKind == "GunShop" then "Gun Counter" else "Swap Shop" -- Lou's name is over his head; a long title runs into the tabs
		title.Text = shopTitle
		setOpen(true)
	elseif action == "Saved" then
		bigPop(`🎉 You saved {if typeof(ok) == "string" then ok else "a helper"}!`, Color3.fromRGB(120, 230, 255))
		if typeof(ok) == "string" then
			-- their real face over the words (Portrait.luau), the same person now on your raft
			local frame = Instance.new("Frame")
			frame.AnchorPoint = Vector2.new(0.5, 1)
			frame.Position = UDim2.new(0.5, 0, 0.32, -36)
			frame.Size = UDim2.fromOffset(120, 120)
			frame.BackgroundColor3 = Color3.fromRGB(150, 200, 235)
			frame.ClipsDescendants = true
			frame.Parent = gui
			Instance.new("UICorner", frame).CornerRadius = UDim.new(0.2, 0)
			local edge = Instance.new("UIStroke")
			edge.Color = Color3.fromRGB(255, 255, 255)
			edge.Thickness = 4
			edge.Parent = frame
			require(script.Parent:WaitForChild("Portrait")).Make(frame, ok)
			task.delay(2.6, function()
				frame:Destroy()
			end)
		end
		Audio.Play("Coin", nil, 0.5)
	elseif action == "Buy" then
		if ok then
			Audio.Play("Purchase")
			title.Text = "Thanks, kid!"
		else
			title.Text = if reason == "need coins" then "Need more 💰" elseif reason == "have max" then "You have enough" elseif reason == "bag full" then "Backpack full!" else shopTitle
		end
		task.delay(1.6, function()
			title.Text = shopTitle
		end)
		if open then
			fill()
		end
	end
end)
player:GetAttributeChangedSignal("Item_Coins"):Connect(function()
	if open then
		fill()
	end
end)

-- Walk away: close.
task.spawn(function()
	while true do
		task.wait(0.5)
		if open then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local near = false
			local traders = workspace:FindFirstChild("Traders")
			if root and shopKind == "GunShop" then
				local counters = workspace:FindFirstChild("GunShops")
				for _, shopModel in if counters then counters:GetChildren() else {} do
					local c = shopModel:FindFirstChild("Counter")
					if c and c:IsA("BasePart") and (c.Position - root.Position).Magnitude <= Config.GUN_SHOP.BuyDistance + 4 then
						near = true
					end
				end
			elseif root and traders then
				for _, boat in traders:GetChildren() do
					local lou = boat:FindFirstChild("Trader")
					if lou and lou:IsA("Model") and (lou:GetPivot().Position - root.Position).Magnitude <= Config.TRADER_DISTANCE + 4 then
						near = true
					end
				end
			end
			if not near then
				setOpen(false)
			end
		end
	end
end)
