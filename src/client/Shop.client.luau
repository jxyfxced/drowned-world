--!strict
-- Hank's shop and your coins (brother A 2026-12-09: "chests give currency for a trader").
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

local DARK = Color3.fromRGB(10, 25, 40)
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
coinBox.Position = UDim2.new(1, -14, 0, 116)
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
workspace:GetAttributeChangedSignal("RaidNight"):Connect(function()
	if workspace:GetAttribute("RaidNight") == true then
		bigPop("⚠️ Raid! Guard the fire!", Color3.fromRGB(255, 90, 70))
	end
end)

-- Shop panel
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.52)
panel.Size = UDim2.fromOffset(520, 290)
panel.BackgroundColor3 = DARK
panel.BackgroundTransparency = 0.08
panel.Visible = false
panel.Parent = gui
round(panel, 18)
stroke(panel, GOLD, 3)
local scale = Instance.new("UIScale")
scale.Parent = panel

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(20, 10)
title.Size = UDim2.new(1, -80, 0, 44)
title.Font = Enum.Font.FredokaOne
title.TextSize = 30
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "🛒 Shop"
title.Parent = panel

local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -12, 0, 10)
close.Size = UDim2.fromOffset(46, 46)
close.BackgroundColor3 = Color3.fromRGB(220, 70, 60)
close.Font = Enum.Font.FredokaOne
close.TextSize = 28
close.TextColor3 = Color3.new(1, 1, 1)
close.Text = "X"
close.Parent = panel
round(close, 23)

local row = Instance.new("Frame")
row.BackgroundTransparency = 1
row.Position = UDim2.fromOffset(20, 66)
row.Size = UDim2.new(1, -40, 0, 200)
row.Parent = panel
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Padding = UDim.new(0, 16)
layout.Parent = row

local function defOf(item: string): any
	for _, d in Config.TRADER_ITEMS do
		if d.Item == item then
			return d
		end
	end
	return nil
end

local cards: { TextButton } = {}
local function fill()
	for _, c in cards do
		c:Destroy()
	end
	table.clear(cards)
	for item in string.gmatch((workspace:GetAttribute("TraderStock") :: string?) or "", "[^,]+") do
		local d = defOf(item)
		if not d then
			continue
		end
		local can = coins() >= d.Price
		local card = Instance.new("TextButton")
		card.Name = item
		card.Size = UDim2.fromOffset(148, 196)
		card.BackgroundColor3 = if can then Color3.fromRGB(40, 90, 130) else Color3.fromRGB(60, 66, 74)
		card.AutoButtonColor = can
		card.Text = ""
		card.Parent = row
		round(card, 14)
		stroke(card, if can then GOLD else Color3.fromRGB(110, 110, 110), 2)
		local icon = Instance.new("TextLabel")
		icon.BackgroundTransparency = 1
		icon.Position = UDim2.fromOffset(0, 10)
		icon.Size = UDim2.new(1, 0, 0, 80)
		icon.TextScaled = true
		icon.Text = d.Icon
		icon.Parent = card
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromOffset(0, 94)
		name.Size = UDim2.new(1, 0, 0, 34)
		name.Font = Enum.Font.FredokaOne
		name.TextSize = 24
		name.TextColor3 = Color3.new(1, 1, 1)
		name.Text = d.Label
		name.Parent = card
		local price = Instance.new("TextLabel")
		price.AnchorPoint = Vector2.new(0.5, 1)
		price.Position = UDim2.new(0.5, 0, 1, -10)
		price.Size = UDim2.new(1, -20, 0, 42)
		price.BackgroundColor3 = if can then Color3.fromRGB(90, 200, 90) else Color3.fromRGB(90, 90, 90)
		price.Font = Enum.Font.FredokaOne
		price.TextSize = 26
		price.TextColor3 = Color3.new(1, 1, 1)
		price.Text = `💰 {d.Price}`
		price.Parent = card
		round(price, 10)
		card.Activated:Connect(function()
			shopEvent:FireServer("Buy", item)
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
		scale.Scale = 0.8
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end
close.Activated:Connect(function()
	setOpen(false)
end)

local shopTitle = "🛒 Shop"
shopEvent.OnClientEvent:Connect(function(action, ok, reason)
	if action == "Open" then
		shopTitle = if typeof(ok) == "string" then `🛒 {ok}'s Shop` else "🛒 Shop"
		title.Text = shopTitle
		setOpen(true)
	elseif action == "Found" then
		bigPop(`🙋 You found {if typeof(ok) == "string" then ok else "a helper"}!`, Color3.fromRGB(120, 230, 255))
		Audio.Play("Coin", nil, 0.5)
	elseif action == "Buy" then
		if ok then
			Audio.Play("Coin", nil, 0.8)
		else
			title.Text = if reason == "need coins" then "🛒 Need more 💰" elseif reason == "have max" then "🛒 You have enough" else shopTitle
			task.delay(1.6, function()
				title.Text = "🛒 Shop"
			end)
		end
		if open then
			fill()
		end
	end
end)
workspace:GetAttributeChangedSignal("TraderStock"):Connect(function()
	if open then
		fill()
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
			local camps = workspace:FindFirstChild("Camps")
			if root and camps then
				for _, camp in camps:GetChildren() do
					local hank = camp:FindFirstChild("Helper")
					if hank and hank:IsA("Model") and (hank:GetPivot().Position - root.Position).Magnitude <= Config.TRADER_DISTANCE + 4 then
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
