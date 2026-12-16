--!strict
-- LobbyRetention: Phase 2 weathered-wood & parchment modals for Sunny Bay Marina:
--   1. Companion Crate Shop (4 crates with exact drop-rate odds & 1-5★ rarity + MY COMPANIONS equip)
--   2. Sunny Bay Charms (rotating shop with live stock timer + MY CHARMS Tier I/II/III upgrades)
--   3. 7-Day Daily Login Streak (7 pinned parchment cards + live streak count & HH:MM:SS countdown)
--   4. Create Party Modal (NORMAL / HARDCORE + Crew Size 1-5 + Custom Seed + Challenge Tiers 1-6)
-- Full PC, Controller (B/Escape close), and Mobile support; toggles PanelOpen cleanly.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local jobsRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Jobs") :: RemoteEvent
local lobbyRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Lobby") :: RemoteEvent

local WOOD_DARK = Color3.fromRGB(68, 44, 28)
local WOOD_MID = Color3.fromRGB(108, 72, 44)
local PARCHMENT = Color3.fromRGB(242, 232, 206)
local PARCHMENT_DARK = Color3.fromRGB(218, 202, 168)
local INK_DARK = Color3.fromRGB(42, 30, 20)
local GOLD = Color3.fromRGB(240, 192, 68)
local SEA_GREEN = Color3.fromRGB(48, 178, 112)
local CRIMSON = Color3.fromRGB(185, 62, 54)

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyRetention"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 14
gui.Enabled = false
gui.Parent = playerGui

local function corner(o: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = o
end

local function label(parent: Instance, txt: string, pos: UDim2, size: UDim2, col: Color3?, font: Enum.Font?, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.Text = txt
	t.TextScaled = true
	t.Font = font or Enum.Font.GothamBlack
	t.TextColor3 = col or INK_DARK
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.Parent = parent
	return t
end

-- Result toast inside LobbyRetention
local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 14)
toast.Size = UDim2.fromOffset(400, 40)
toast.BackgroundColor3 = WOOD_DARK
toast.TextColor3 = GOLD
toast.Font = Enum.Font.GothamBlack
toast.TextScaled = true
toast.Visible = false
toast.ZIndex = 40
toast.Parent = gui
corner(toast, 10)
UiTheme.Outline(toast, GOLD, 2)
local toastTok = 0
local function showToast(msg: string, col: Color3?)
	toastTok += 1
	local tok = toastTok
	toast.Text = msg
	toast.TextColor3 = col or GOLD
	toast.Visible = true
	task.delay(2.6, function()
		if tok == toastTok then
			toast.Visible = false
		end
	end)
end

local modals: { [string]: Frame } = {}
local activeModal: string? = nil

local function closeAll()
	for _, f in modals do
		f.Visible = false
	end
	if activeModal ~= nil then
		activeModal = nil
		player:SetAttribute("PanelOpen", false)
	end
end

local function openModal(name: string)
	if activeModal == name then
		closeAll()
		return
	end
	for k, f in modals do
		f.Visible = k == name
	end
	activeModal = name
	player:SetAttribute("PanelOpen", true)
end

local function makeBookModal(name: string, titleTxt: string, maxW: number, maxH: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(0.88, 0.84)
	f.BackgroundColor3 = PARCHMENT
	f.Visible = false
	f.ZIndex = 20
	f.Parent = gui
	corner(f, 16)
	UiTheme.Outline(f, WOOD_DARK, 6)
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(310, 270)
	c.MaxSize = Vector2.new(maxW, maxH)
	c.Parent = f

	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, 0, 0, 46)
	head.BackgroundColor3 = WOOD_DARK
	head.Parent = f
	corner(head, 12)
	label(head, titleTxt, UDim2.fromOffset(14, 6), UDim2.new(1, -64, 1, -12), GOLD, Enum.Font.GothamBlack, Enum.TextXAlignment.Left)

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -8, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(34, 34)
	closeBtn.BackgroundColor3 = CRIMSON
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.TextScaled = true
	closeBtn.Text = "X"
	closeBtn.Parent = head
	corner(closeBtn, 8)
	closeBtn.Activated:Connect(closeAll)

	modals[name] = f
	return f
end

local function findCompanion(id: string): { [string]: any }?
	for _, c in Config.COMPANIONS do
		if c.Id == id then
			return c
		end
	end
	return nil
end

-- ============================================================================================================
-- 1. COMPANION CRATE SHOP & MY COMPANIONS (4 Sunny Bay Crates with exact drop-rate odds + 8 3D follower pets)
-- ============================================================================================================
local compModal = makeBookModal("Companions", "🐾 SUNNY BAY COMPANIONS", 820, 500)
local compTab = "Shop"

local compShopTabBtn = Instance.new("TextButton")
compShopTabBtn.Position = UDim2.new(0, 14, 0, 54)
compShopTabBtn.Size = UDim2.fromOffset(165, 34)
compShopTabBtn.Font = Enum.Font.GothamBlack
compShopTabBtn.TextScaled = true
compShopTabBtn.Text = "📦 CRATE SHOP"
compShopTabBtn.Parent = compModal
corner(compShopTabBtn, 8)

local compInvTabBtn = Instance.new("TextButton")
compInvTabBtn.Position = UDim2.new(0, 188, 0, 54)
compInvTabBtn.Size = UDim2.fromOffset(175, 34)
compInvTabBtn.Font = Enum.Font.GothamBlack
compInvTabBtn.TextScaled = true
compInvTabBtn.Text = "🐾 MY COMPANIONS"
compInvTabBtn.Parent = compModal
corner(compInvTabBtn, 8)

local compShopScroll = Instance.new("ScrollingFrame")
compShopScroll.BackgroundTransparency = 1
compShopScroll.BorderSizePixel = 0
compShopScroll.Position = UDim2.new(0, 14, 0, 96)
compShopScroll.Size = UDim2.new(1, -28, 1, -108)
compShopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
compShopScroll.CanvasSize = UDim2.new()
compShopScroll.ScrollBarThickness = 6
compShopScroll.Parent = compModal
local compShopGrid = Instance.new("UIGridLayout")
compShopGrid.CellSize = UDim2.new(0.5, -8, 0, 185)
compShopGrid.CellPadding = UDim2.fromOffset(10, 10)
compShopGrid.SortOrder = Enum.SortOrder.LayoutOrder
compShopGrid.Parent = compShopScroll

for idx, crate in Config.COMPANION_CRATES do
	local card = Instance.new("Frame")
	card.LayoutOrder = idx
	card.BackgroundColor3 = PARCHMENT_DARK
	card.Parent = compShopScroll
	corner(card, 12)
	UiTheme.Outline(card, crate.Color, 3)

	label(card, `{crate.Icon} {crate.Title}`, UDim2.new(0, 10, 0, 6), UDim2.new(1, -20, 0, 26), INK_DARK, Enum.Font.GothamBlack, Enum.TextXAlignment.Left)

	local oddsLines = {}
	for _, d in crate.Drops do
		local c = findCompanion(d.Id)
		local stars = if c then string.rep("★", c.Stars) else "★"
		local title = if c then `{c.Icon} {c.Title}` else d.Id
		table.insert(oddsLines, `{title} ({stars}) — {d.Odds}%`)
	end
	local oddsLbl = Instance.new("TextLabel")
	oddsLbl.BackgroundTransparency = 1
	oddsLbl.Position = UDim2.new(0, 10, 0, 34)
	oddsLbl.Size = UDim2.new(1, -20, 1, -86)
	oddsLbl.Text = table.concat(oddsLines, "\n")
	oddsLbl.TextWrapped = true
	oddsLbl.TextScaled = true
	oddsLbl.Font = Enum.Font.GothamBold
	oddsLbl.TextColor3 = Color3.fromRGB(62, 46, 32)
	oddsLbl.TextXAlignment = Enum.TextXAlignment.Left
	oddsLbl.TextYAlignment = Enum.TextYAlignment.Top
	oddsLbl.Parent = card

	local openBtn = Instance.new("TextButton")
	openBtn.AnchorPoint = Vector2.new(0.5, 1)
	openBtn.Position = UDim2.new(0.5, 0, 1, -8)
	openBtn.Size = UDim2.new(1, -20, 0, 38)
	openBtn.BackgroundColor3 = SEA_GREEN
	openBtn.TextColor3 = Color3.new(1, 1, 1)
	openBtn.Font = Enum.Font.GothamBlack
	openBtn.TextScaled = true
	openBtn.Text = `OPEN CRATE  💎 {crate.Price}`
	openBtn.Parent = card
	corner(openBtn, 9)
	openBtn.Activated:Connect(function()
		jobsRemote:FireServer("OpenCrate", crate.Id)
	end)
end

local compInvScroll = Instance.new("ScrollingFrame")
compInvScroll.BackgroundTransparency = 1
compInvScroll.BorderSizePixel = 0
compInvScroll.Position = UDim2.new(0, 14, 0, 96)
compInvScroll.Size = UDim2.new(1, -28, 1, -108)
compInvScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
compInvScroll.CanvasSize = UDim2.new()
compInvScroll.ScrollBarThickness = 6
compInvScroll.Visible = false
compInvScroll.Parent = compModal
local compInvGrid = Instance.new("UIGridLayout")
compInvGrid.CellSize = UDim2.new(0.25, -8, 0, 165)
compInvGrid.CellPadding = UDim2.fromOffset(8, 8)
compInvGrid.SortOrder = Enum.SortOrder.LayoutOrder
compInvGrid.Parent = compInvScroll

local compCards: { [string]: TextButton } = {}
for idx, c in Config.COMPANIONS do
	local card = Instance.new("Frame")
	card.LayoutOrder = idx
	card.BackgroundColor3 = PARCHMENT_DARK
	card.Parent = compInvScroll
	corner(card, 10)
	UiTheme.Outline(card, c.Color, 2)
	label(card, c.Icon, UDim2.new(0, 4, 0, 6), UDim2.new(1, -8, 0, 46), INK_DARK, Enum.Font.FredokaOne)
	label(card, c.Title, UDim2.new(0, 6, 0, 52), UDim2.new(1, -12, 0, 22), INK_DARK, Enum.Font.GothamBlack)
	label(card, string.rep("★", c.Stars), UDim2.new(0, 6, 0, 74), UDim2.new(1, -12, 0, 16), Color3.fromRGB(190, 128, 22), Enum.Font.GothamBold)
	label(card, c.PerkText, UDim2.new(0, 6, 0, 92), UDim2.new(1, -12, 0, 26), Color3.fromRGB(68, 52, 36), Enum.Font.GothamMedium)
	local eqBtn = Instance.new("TextButton")
	eqBtn.AnchorPoint = Vector2.new(0.5, 1)
	eqBtn.Position = UDim2.new(0.5, 0, 1, -8)
	eqBtn.Size = UDim2.new(1, -14, 0, 34)
	eqBtn.Font = Enum.Font.GothamBlack
	eqBtn.TextScaled = true
	eqBtn.TextColor3 = Color3.new(1, 1, 1)
	eqBtn.Parent = card
	corner(eqBtn, 8)
	eqBtn.Activated:Connect(function()
		if player:GetAttribute("Comp_" .. c.Id) ~= true then
			return
		end
		local eq = player:GetAttribute("EquippedCompanion") == c.Id
		jobsRemote:FireServer("EquipCompanion", if eq then "" else c.Id)
	end)
	compCards[c.Id] = eqBtn
end

local function refreshCompanions()
	compShopScroll.Visible = compTab == "Shop"
	compInvScroll.Visible = compTab == "Inv"
	compShopTabBtn.BackgroundColor3 = if compTab == "Shop" then GOLD else PARCHMENT_DARK
	compInvTabBtn.BackgroundColor3 = if compTab == "Inv" then GOLD else PARCHMENT_DARK
	local eqId = player:GetAttribute("EquippedCompanion")
	for _, c in Config.COMPANIONS do
		local btn = compCards[c.Id]
		local owned = player:GetAttribute("Comp_" .. c.Id) == true
		if eqId == c.Id then
			btn.Text = "✓ EQUIPPED"
			btn.BackgroundColor3 = Color3.fromRGB(218, 152, 42)
		elseif owned then
			btn.Text = "EQUIP"
			btn.BackgroundColor3 = SEA_GREEN
		else
			btn.Text = "🔒 LOCKED"
			btn.BackgroundColor3 = Color3.fromRGB(122, 108, 92)
		end
	end
end
compShopTabBtn.Activated:Connect(function()
	compTab = "Shop"
	refreshCompanions()
end)
compInvTabBtn.Activated:Connect(function()
	compTab = "Inv"
	refreshCompanions()
end)

-- ============================================================================================================
-- 2. SUNNY BAY CHARMS (Rotating Charm Shop with stock timer + MY CHARMS Tier I / II / III upgrades)
-- ============================================================================================================
local charmModal = makeBookModal("Charms", "🔮 SUNNY BAY CHARMS", 820, 480)
local charmTab = "Shop"

local charmShopBtn = Instance.new("TextButton")
charmShopBtn.Position = UDim2.new(0, 14, 0, 54)
charmShopBtn.Size = UDim2.fromOffset(165, 34)
charmShopBtn.Font = Enum.Font.GothamBlack
charmShopBtn.TextScaled = true
charmShopBtn.Text = "🏪 CHARM SHOP"
charmShopBtn.Parent = charmModal
corner(charmShopBtn, 8)

local charmInvBtn = Instance.new("TextButton")
charmInvBtn.Position = UDim2.new(0, 188, 0, 54)
charmInvBtn.Size = UDim2.fromOffset(165, 34)
charmInvBtn.Font = Enum.Font.GothamBlack
charmInvBtn.TextScaled = true
charmInvBtn.Text = "🔮 MY CHARMS"
charmInvBtn.Parent = charmModal
corner(charmInvBtn, 8)

local charmTimerLbl = label(charmModal, "Restock: 30:00", UDim2.new(1, -210, 0, 56), UDim2.fromOffset(196, 30), WOOD_DARK, Enum.Font.GothamBold, Enum.TextXAlignment.Right)

local charmScroll = Instance.new("ScrollingFrame")
charmScroll.BackgroundTransparency = 1
charmScroll.BorderSizePixel = 0
charmScroll.Position = UDim2.new(0, 14, 0, 96)
charmScroll.Size = UDim2.new(1, -28, 1, -108)
charmScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
charmScroll.CanvasSize = UDim2.new()
charmScroll.ScrollBarThickness = 6
charmScroll.Parent = charmModal
local charmGrid = Instance.new("UIGridLayout")
charmGrid.CellSize = UDim2.new(0.333, -8, 0, 175)
charmGrid.CellPadding = UDim2.fromOffset(10, 10)
charmGrid.SortOrder = Enum.SortOrder.LayoutOrder
charmGrid.Parent = charmScroll

local function currentCharmStock(): { [string]: boolean }
	local cfg = Config.CHARM_SHOP
	local slot = math.floor(os.time() / math.max(cfg.RotateSeconds, 60))
	local rng = Random.new(slot * 48271 + 1337)
	local pool = table.clone(Config.CHARMS)
	local out: { [string]: boolean } = {}
	for _ = 1, math.min(cfg.StockCount, #pool) do
		local idx = rng:NextInteger(1, #pool)
		local picked = table.remove(pool, idx)
		if picked then
			out[picked.Id] = true
		end
	end
	return out
end

type CharmUI = { card: Frame, tierLbl: TextLabel, descLbl: TextLabel, primaryBtn: TextButton, upgBtn: TextButton }
local charmUIs: { [string]: CharmUI } = {}
for idx, ch in Config.CHARMS do
	local card = Instance.new("Frame")
	card.LayoutOrder = idx
	card.BackgroundColor3 = PARCHMENT_DARK
	card.Parent = charmScroll
	corner(card, 12)
	UiTheme.Outline(card, WOOD_MID, 2)
	label(card, `{ch.Icon} {ch.Title}`, UDim2.new(0, 8, 0, 6), UDim2.new(1, -16, 0, 26), INK_DARK, Enum.Font.GothamBlack)
	local tierLbl = label(card, "Tier I", UDim2.new(0, 8, 0, 32), UDim2.new(1, -16, 0, 20), Color3.fromRGB(48, 92, 152), Enum.Font.GothamBold)
	local descLbl = label(card, ch.Tiers[1], UDim2.new(0, 8, 0, 54), UDim2.new(1, -16, 0, 36), Color3.fromRGB(62, 46, 32), Enum.Font.GothamMedium)
	descLbl.TextWrapped = true

	local primaryBtn = Instance.new("TextButton")
	primaryBtn.Position = UDim2.new(0, 8, 1, -76)
	primaryBtn.Size = UDim2.new(1, -16, 0, 32)
	primaryBtn.Font = Enum.Font.GothamBlack
	primaryBtn.TextScaled = true
	primaryBtn.TextColor3 = Color3.new(1, 1, 1)
	primaryBtn.Parent = card
	corner(primaryBtn, 8)

	local upgBtn = Instance.new("TextButton")
	upgBtn.Position = UDim2.new(0, 8, 1, -38)
	upgBtn.Size = UDim2.new(1, -16, 0, 30)
	upgBtn.Font = Enum.Font.GothamBlack
	upgBtn.TextScaled = true
	upgBtn.TextColor3 = Color3.new(1, 1, 1)
	upgBtn.Parent = card
	corner(upgBtn, 8)

	primaryBtn.Activated:Connect(function()
		local tier = tonumber(player:GetAttribute("Charm_" .. ch.Id)) or 0
		if charmTab == "Shop" and tier == 0 then
			jobsRemote:FireServer("BuyCharm", ch.Id)
		elseif tier >= 1 then
			local eq = player:GetAttribute("EquippedCharm") == ch.Id
			jobsRemote:FireServer("EquipCharm", if eq then "" else ch.Id)
		end
	end)
	upgBtn.Activated:Connect(function()
		jobsRemote:FireServer("UpgradeCharm", ch.Id)
	end)

	charmUIs[ch.Id] = { card = card, tierLbl = tierLbl, descLbl = descLbl, primaryBtn = primaryBtn, upgBtn = upgBtn }
end

local ROMAN = { "I", "II", "III" }
local function refreshCharms()
	charmShopBtn.BackgroundColor3 = if charmTab == "Shop" then GOLD else PARCHMENT_DARK
	charmInvBtn.BackgroundColor3 = if charmTab == "Inv" then GOLD else PARCHMENT_DARK
	local stock = currentCharmStock()
	local eqId = player:GetAttribute("EquippedCharm")
	local rot = math.max(Config.CHARM_SHOP.RotateSeconds, 60)
	local left = rot - (os.time() % rot)
	charmTimerLbl.Text = string.format("Restock: %02d:%02d", math.floor(left / 60), left % 60)

	for _, ch in Config.CHARMS do
		local ui = charmUIs[ch.Id]
		local tier = tonumber(player:GetAttribute("Charm_" .. ch.Id)) or 0
		local inStock = stock[ch.Id] == true
		if charmTab == "Shop" then
			ui.card.Visible = true
			ui.tierLbl.Text = if tier >= 1 then `OWNED · Tier {ROMAN[tier]}` elseif inStock then "✓ IN STOCK" else "⏳ ROTATING"
			ui.descLbl.Text = ch.Tiers[math.max(tier, 1)]
			ui.upgBtn.Visible = false
			if tier >= 1 then
				ui.primaryBtn.Text = if eqId == ch.Id then "✓ EQUIPPED" else "EQUIP"
				ui.primaryBtn.BackgroundColor3 = if eqId == ch.Id then Color3.fromRGB(218, 152, 42) else SEA_GREEN
			elseif inStock then
				ui.primaryBtn.Text = `BUY  💎 {ch.Price}`
				ui.primaryBtn.BackgroundColor3 = Color3.fromRGB(218, 132, 34)
			else
				ui.primaryBtn.Text = "OUT OF STOCK"
				ui.primaryBtn.BackgroundColor3 = Color3.fromRGB(122, 108, 92)
			end
		else
			ui.card.Visible = tier >= 1
			if tier >= 1 then
				ui.tierLbl.Text = `Tier {ROMAN[tier]} / III`
				ui.descLbl.Text = ch.Tiers[tier]
				ui.primaryBtn.Text = if eqId == ch.Id then "✓ EQUIPPED" else "EQUIP"
				ui.primaryBtn.BackgroundColor3 = if eqId == ch.Id then Color3.fromRGB(218, 152, 42) else SEA_GREEN
				ui.upgBtn.Visible = true
				if tier >= 3 then
					ui.upgBtn.Text = "★ MAX TIER III"
					ui.upgBtn.BackgroundColor3 = Color3.fromRGB(82, 128, 92)
				else
					local cost = ch.UpgradePrices[tier] or 100
					ui.upgBtn.Text = `⬆️ TIER {ROMAN[tier + 1]}  💎 {cost}`
					ui.upgBtn.BackgroundColor3 = Color3.fromRGB(132, 82, 204)
				end
			end
		end
	end
end
charmShopBtn.Activated:Connect(function()
	charmTab = "Shop"
	refreshCharms()
end)
charmInvBtn.Activated:Connect(function()
	charmTab = "Inv"
	refreshCharms()
end)

-- ============================================================================================================
-- 3. 7-DAY DAILY LOGIN STREAK (7 pinned parchment cards + live streak count & HH:MM:SS countdown)
-- ============================================================================================================
local dailyModal = makeBookModal("DailyLogin", "🎁 7-DAY DAILY LOGIN STREAK", 780, 440)
local dailySub = label(dailyModal, "Current Streak: 0 / 7 Days", UDim2.new(0, 16, 0, 52), UDim2.new(1, -32, 0, 26), WOOD_DARK, Enum.Font.GothamBlack)

local dailyGridFrame = Instance.new("Frame")
dailyGridFrame.BackgroundTransparency = 1
dailyGridFrame.Position = UDim2.new(0, 14, 0, 84)
dailyGridFrame.Size = UDim2.new(1, -28, 1, -156)
dailyGridFrame.Parent = dailyModal
local dailyGrid = Instance.new("UIGridLayout")
dailyGrid.CellSize = UDim2.new(0.25, -8, 0.5, -8)
dailyGrid.CellPadding = UDim2.fromOffset(8, 8)
dailyGrid.SortOrder = Enum.SortOrder.LayoutOrder
dailyGrid.Parent = dailyGridFrame

type DayCard = { frame: Frame, status: TextLabel }
local dayCards: { DayCard } = {}
for idx, d in Config.DAILY_GIFT.Days do
	local card = Instance.new("Frame")
	card.LayoutOrder = idx
	card.BackgroundColor3 = PARCHMENT_DARK
	card.Parent = dailyGridFrame
	corner(card, 10)
	UiTheme.Outline(card, WOOD_MID, 2)
	-- Red thumbtack pin
	local pin = Instance.new("Frame")
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Position = UDim2.new(0.5, 0, 0, 4)
	pin.Size = UDim2.fromOffset(10, 10)
	pin.BackgroundColor3 = Color3.fromRGB(218, 44, 44)
	pin.Parent = card
	corner(pin, 5)
	label(card, d.Title, UDim2.new(0, 4, 0, 10), UDim2.new(1, -8, 0, 20), WOOD_DARK, Enum.Font.GothamBlack)
	label(card, d.Icon, UDim2.new(0, 4, 0, 30), UDim2.new(1, -8, 0, 42), INK_DARK, Enum.Font.FredokaOne)
	local desc = label(card, d.Desc, UDim2.new(0, 6, 0, 72), UDim2.new(1, -12, 0, 28), INK_DARK, Enum.Font.GothamBold)
	desc.TextWrapped = true
	local st = label(card, "", UDim2.new(0, 4, 1, -24), UDim2.new(1, -8, 0, 20), SEA_GREEN, Enum.Font.GothamBlack)
	table.insert(dayCards, { frame = card, status = st })
end

local dailyClaimBtn = Instance.new("TextButton")
dailyClaimBtn.AnchorPoint = Vector2.new(0.5, 1)
dailyClaimBtn.Position = UDim2.new(0.5, 0, 1, -14)
dailyClaimBtn.Size = UDim2.fromOffset(290, 46)
dailyClaimBtn.BackgroundColor3 = SEA_GREEN
dailyClaimBtn.TextColor3 = Color3.new(1, 1, 1)
dailyClaimBtn.Font = Enum.Font.GothamBlack
dailyClaimBtn.TextScaled = true
dailyClaimBtn.Text = "🎁 CLAIM REWARD"
dailyClaimBtn.Parent = dailyModal
corner(dailyClaimBtn, 12)
UiTheme.Outline(dailyClaimBtn, WOOD_DARK, 3)
dailyClaimBtn.Activated:Connect(function()
	jobsRemote:FireServer("ClaimDailyGift")
end)

local function fmtHMS(sec: number): string
	local s = math.max(0, math.floor(sec))
	return string.format("%02d:%02d:%02d", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
end

local function refreshDaily()
	local streak = math.clamp(tonumber(player:GetAttribute("LoginStreak")) or 0, 0, 7)
	local nextAt = tonumber(player:GetAttribute("DailyGiftNextAt")) or 0
	local left = nextAt - os.time()
	local ready = left <= 0
	local nextDay = (streak % 7) + 1
	dailySub.Text = `🔥 Streak: {streak} / 7 Days   ·   {if ready then "Reward Ready!" else "Next in " .. fmtHMS(left)}`
	for i, dc in dayCards do
		if i <= streak then
			dc.frame.BackgroundColor3 = Color3.fromRGB(220, 248, 224)
			dc.status.Text = "✓ CLAIMED"
			dc.status.TextColor3 = Color3.fromRGB(24, 132, 68)
		elseif i == nextDay and ready then
			dc.frame.BackgroundColor3 = Color3.fromRGB(255, 242, 186)
			dc.status.Text = "★ READY!"
			dc.status.TextColor3 = Color3.fromRGB(186, 110, 18)
		else
			dc.frame.BackgroundColor3 = PARCHMENT_DARK
			dc.status.Text = "LOCKED"
			dc.status.TextColor3 = Color3.fromRGB(115, 98, 78)
		end
	end
	if ready then
		dailyClaimBtn.Text = `🎁 CLAIM DAY {nextDay}`
		dailyClaimBtn.BackgroundColor3 = SEA_GREEN
	else
		dailyClaimBtn.Text = `⏰ NEXT IN {fmtHMS(left)}`
		dailyClaimBtn.BackgroundColor3 = Color3.fromRGB(122, 108, 92)
	end
end

-- ============================================================================================================
-- 4. CREATE PARTY MODAL (NORMAL / HARDCORE + Crew Size 1-5 + Custom Seed + Challenge Tiers 1-6)
-- ============================================================================================================
local partyModal = makeBookModal("CreateParty", "⛵ CREATE SUNNY BAY PARTY", 620, 450)
local partyMode = "Normal"
local partyCrew = 4
local partyTier = 1
local partyPadKind = "Everyone"

local normBtn = Instance.new("TextButton")
normBtn.Position = UDim2.new(0, 16, 0, 56)
normBtn.Size = UDim2.new(0.5, -22, 0, 38)
normBtn.Font = Enum.Font.GothamBlack
normBtn.TextScaled = true
normBtn.Text = "🌊 NORMAL"
normBtn.Parent = partyModal
corner(normBtn, 10)

local hardBtn = Instance.new("TextButton")
hardBtn.Position = UDim2.new(0.5, 6, 0, 56)
hardBtn.Size = UDim2.new(0.5, -22, 0, 38)
hardBtn.Font = Enum.Font.GothamBlack
hardBtn.TextScaled = true
hardBtn.Text = "💀 HARDCORE"
hardBtn.Parent = partyModal
corner(hardBtn, 10)

label(partyModal, "CREW SIZE (1–5)", UDim2.new(0, 16, 0, 104), UDim2.new(1, -32, 0, 22), WOOD_DARK, Enum.Font.GothamBlack, Enum.TextXAlignment.Left)
local crewBtns: { TextButton } = {}
for i = 1, 5 do
	local b = Instance.new("TextButton")
	b.Position = UDim2.new(0, 16 + (i - 1) * 72, 0, 130)
	b.Size = UDim2.fromOffset(64, 40)
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.Text = `{i} 👤`
	b.Parent = partyModal
	corner(b, 8)
	b.Activated:Connect(function()
		partyCrew = i
		for j, ob in crewBtns do
			ob.BackgroundColor3 = if j == partyCrew then GOLD else PARCHMENT_DARK
		end
	end)
	table.insert(crewBtns, b)
end

label(partyModal, "CUSTOM SEED (OPTIONAL)", UDim2.new(0, 16, 0, 180), UDim2.new(1, -32, 0, 22), WOOD_DARK, Enum.Font.GothamBlack, Enum.TextXAlignment.Left)
local seedBox = Instance.new("TextBox")
seedBox.Position = UDim2.new(0, 16, 0, 206)
seedBox.Size = UDim2.new(1, -32, 0, 36)
seedBox.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
seedBox.TextColor3 = INK_DARK
seedBox.PlaceholderText = "Leave blank for random Sunny Bay seed..."
seedBox.Text = ""
seedBox.ClearTextOnFocus = false
seedBox.Font = Enum.Font.GothamBold
seedBox.TextSize = 16
seedBox.Parent = partyModal
corner(seedBox, 8)
UiTheme.Outline(seedBox, WOOD_MID, 2)

local tierHeader = label(partyModal, "HARDCORE CHALLENGE TIER (1–6)", UDim2.new(0, 16, 0, 252), UDim2.new(1, -32, 0, 22), CRIMSON, Enum.Font.GothamBlack, Enum.TextXAlignment.Left)
local tierBtns: { TextButton } = {}
for i = 1, #Config.PARTY_TIERS do
	local b = Instance.new("TextButton")
	b.Position = UDim2.new(0, 16 + (i - 1) * 62, 0, 278)
	b.Size = UDim2.fromOffset(54, 38)
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.Text = `T{i}`
	b.Parent = partyModal
	corner(b, 8)
	b.Activated:Connect(function()
		partyTier = i
		for j, ob in tierBtns do
			ob.BackgroundColor3 = if j == partyTier then CRIMSON else PARCHMENT_DARK
			ob.TextColor3 = if j == partyTier then Color3.new(1, 1, 1) else INK_DARK
		end
	end)
	table.insert(tierBtns, b)
end
local tierDesc = label(partyModal, "", UDim2.new(0, 16, 0, 322), UDim2.new(1, -32, 0, 42), INK_DARK, Enum.Font.GothamBold, Enum.TextXAlignment.Left)
tierDesc.TextWrapped = true

local launchBtn = Instance.new("TextButton")
launchBtn.AnchorPoint = Vector2.new(0.5, 1)
launchBtn.Position = UDim2.new(0.5, 0, 1, -14)
launchBtn.Size = UDim2.fromOffset(280, 46)
launchBtn.BackgroundColor3 = SEA_GREEN
launchBtn.TextColor3 = Color3.new(1, 1, 1)
launchBtn.Font = Enum.Font.GothamBlack
launchBtn.TextScaled = true
launchBtn.Text = "⛵ CREATE & BOARD"
launchBtn.Parent = partyModal
corner(launchBtn, 12)
UiTheme.Outline(launchBtn, WOOD_DARK, 3)

local function refreshParty()
	local isHard = partyMode == "Hardcore"
	normBtn.BackgroundColor3 = if not isHard then Color3.fromRGB(80, 195, 238) else PARCHMENT_DARK
	hardBtn.BackgroundColor3 = if isHard then CRIMSON else PARCHMENT_DARK
	hardBtn.TextColor3 = if isHard then Color3.new(1, 1, 1) else INK_DARK
	for j, ob in crewBtns do
		ob.BackgroundColor3 = if j == partyCrew then GOLD else PARCHMENT_DARK
	end
	tierHeader.Visible = isHard
	for j, ob in tierBtns do
		ob.Visible = isHard
		ob.BackgroundColor3 = if j == partyTier then CRIMSON else PARCHMENT_DARK
		ob.TextColor3 = if j == partyTier then Color3.new(1, 1, 1) else INK_DARK
	end
	if isHard then
		local t = Config.PARTY_TIERS[partyTier]
		tierDesc.Text = `Tier {t.Tier} ({t.Name}): Enemy HP {t.EnemyHp}× · Hunger {t.Hunger}× · Bonus 💎 {t.DiamondMult}×`
		tierDesc.TextColor3 = CRIMSON
	else
		tierDesc.Text = "Standard Sunny Bay survival rules · 1.0× Diamond rewards"
		tierDesc.TextColor3 = WOOD_DARK
	end
end
normBtn.Activated:Connect(function()
	partyMode = "Normal"
	refreshParty()
end)
hardBtn.Activated:Connect(function()
	partyMode = "Hardcore"
	refreshParty()
end)
for _, tb in tierBtns do
	tb.Activated:Connect(refreshParty)
end
launchBtn.Activated:Connect(function()
	lobbyRemote:FireServer("CreateParty", {
		Mode = partyMode,
		CrewSize = partyCrew,
		Seed = seedBox.Text,
		Tier = if partyMode == "Hardcore" then partyTier else 0,
		PadKind = partyPadKind,
	})
	closeAll()
end)

-- ============================================================================================================
-- WIRING: HudBus, Physical Marina Prompts, Server Results, Controller B/Esc
-- ============================================================================================================
HudBus.Register("Companions", function()
	refreshCompanions()
	openModal("Companions")
end)
HudBus.Register("Charms", function()
	refreshCharms()
	openModal("Charms")
end)
HudBus.Register("DailyLogin", function()
	refreshDaily()
	openModal("DailyLogin")
end)
HudBus.Register("CreateParty", function()
	refreshParty()
	openModal("CreateParty")
end)

local function hookStall(p: Instance)
	if p:IsA("ProximityPrompt") then
		p.Triggered:Connect(function()
			refreshCompanions()
			openModal("Companions")
		end)
	end
end
for _, p in CollectionService:GetTagged("CompanionStall") do
	hookStall(p)
end
CollectionService:GetInstanceAddedSignal("CompanionStall"):Connect(hookStall)

local function hookPartyPad(p: Instance)
	if p:IsA("ProximityPrompt") then
		p.Triggered:Connect(function()
			local m = p.Parent and p.Parent.Parent
			partyPadKind = if m and m:GetAttribute("Kind") == "Private" then "Private" else "Everyone"
			refreshParty()
			openModal("CreateParty")
		end)
	end
end
for _, p in CollectionService:GetTagged("PartyPadPrompt") do
	hookPartyPad(p)
end
CollectionService:GetInstanceAddedSignal("PartyPadPrompt"):Connect(hookPartyPad)

jobsRemote.OnClientEvent:Connect(function(kind: string, ok: boolean, message: string)
	if kind == "CrateResult" then
		showToast(message, if ok then SEA_GREEN else CRIMSON)
		refreshCompanions()
	elseif kind == "CharmResult" then
		showToast(message, if ok then SEA_GREEN else CRIMSON)
		refreshCharms()
	elseif kind == "GiftResult" then
		showToast(message, if ok then SEA_GREEN else GOLD)
		refreshDaily()
	end
end)

player.AttributeChanged:Connect(function(attr)
	if attr == "InLobby" then
		local inLobby = player:GetAttribute("InLobby") == true
		gui.Enabled = inLobby
		if not inLobby then
			closeAll()
		end
	elseif attr == "EquippedCompanion" or string.sub(attr, 1, 5) == "Comp_" then
		refreshCompanions()
	elseif attr == "EquippedCharm" or string.sub(attr, 1, 6) == "Charm_" then
		refreshCharms()
	elseif attr == "LoginStreak" or attr == "DailyGiftNextAt" then
		refreshDaily()
	end
end)

UserInputService.InputBegan:Connect(function(input, _processed)
	if activeModal and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then
		closeAll()
	end
end)

gui.Enabled = player:GetAttribute("InLobby") == true
refreshCompanions()
refreshCharms()
refreshDaily()
refreshParty()

task.spawn(function()
	while true do
		task.wait(1)
		if activeModal == "Charms" then
			refreshCharms()
		elseif activeModal == "DailyLogin" then
			refreshDaily()
		end
	end
end)
