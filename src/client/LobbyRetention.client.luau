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

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Icons = require(Shared:WaitForChild("Icons"))
local ModelPreview = require(Shared:WaitForChild("ModelPreview"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local MarketplaceService = game:GetService("MarketplaceService")
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local jobsRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Jobs") :: RemoteEvent
local lobbyRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Lobby") :: RemoteEvent

local WOOD_DARK = UiTheme.WOOD_DARK
local WOOD_INK = UiTheme.WOOD_INK
local CREAM = Color3.fromRGB(255, 248, 230)
local TRAY_WOOD = Color3.fromRGB(90, 56, 30)
local INK_DARK = Color3.fromRGB(48, 28, 14)
local GOLD = Color3.fromRGB(255, 212, 74)
local SEA_GREEN = Color3.fromRGB(58, 192, 108)
local CRIMSON = Color3.fromRGB(218, 62, 56)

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
	activeModal = nil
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
end

-- Crew-matched chunky coastal wood-plank modal: glossy gold top pill + ocean-blue banner + coral-red circular X
local function makeCrewModal(name: string, pillTitle: string, pillIcon: string, bannerTitle: string, w: number, h: number, rightChip: string?): (Frame, TextLabel?)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.52)
	f.Size = UDim2.fromOffset(w, h)
	f.Visible = false
	f.ZIndex = 20
	f.Parent = gui
	UiTheme.Skin(gui, f, pillTitle, pillIcon, closeAll)
	UiTheme.Story(f, "wood")
	local _, _, chip = UiTheme.CrewBanner(f, bannerTitle, rightChip)
	modals[name] = f
	return f, chip
end

local function makeTray(parent: Frame, pos: UDim2, size: UDim2): Frame
	local t = Instance.new("Frame")
	t.Position = pos
	t.Size = size
	t.BackgroundColor3 = TRAY_WOOD
	t.BackgroundTransparency = 0.28
	t.BorderSizePixel = 0
	t.ZIndex = 2
	t.Parent = parent
	corner(t, 14)
	UiTheme.Outline(t, Color3.fromRGB(255, 226, 160), 2)
	return t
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
-- 1. COMPANION CRATE SHOP & MY COMPANIONS (Crew-matched coastal wood + live 3D ViewportFrame companion models)
-- ============================================================================================================
local compModal = makeCrewModal("Companions", "Companions", "🐾", "SUNNY BAY COMPANIONS", 820, 520)
local compTab = "Shop"

local compShopTabBtn = Instance.new("TextButton")
compShopTabBtn.Position = UDim2.new(0, 18, 0, 80)
compShopTabBtn.Size = UDim2.fromOffset(180, 38)
compShopTabBtn.TextScaled = true
compShopTabBtn.Text = "CRATE SHOP"
compShopTabBtn.ZIndex = 3
compShopTabBtn.Parent = compModal
UiTheme.Chunky(compShopTabBtn, "main")

local compInvTabBtn = Instance.new("TextButton")
compInvTabBtn.Position = UDim2.new(0, 208, 0, 80)
compInvTabBtn.Size = UDim2.fromOffset(195, 38)
compInvTabBtn.TextScaled = true
compInvTabBtn.Text = "MY COMPANIONS"
compInvTabBtn.ZIndex = 3
compInvTabBtn.Parent = compModal
UiTheme.Chunky(compInvTabBtn, "info")

local compTray = makeTray(compModal, UDim2.new(0, 18, 0, 126), UDim2.new(1, -36, 1, -142))

local compShopScroll = Instance.new("ScrollingFrame")
compShopScroll.BackgroundTransparency = 1
compShopScroll.BorderSizePixel = 0
compShopScroll.Position = UDim2.fromOffset(8, 8)
compShopScroll.Size = UDim2.new(1, -16, 1, -16)
compShopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
compShopScroll.CanvasSize = UDim2.new()
compShopScroll.ScrollBarThickness = 6
compShopScroll.ScrollBarImageColor3 = GOLD
compShopScroll.ZIndex = 3
compShopScroll.Parent = compTray
local compShopGrid = Instance.new("UIGridLayout")
compShopGrid.CellSize = UDim2.new(0.5, -8, 0, 174)
compShopGrid.CellPadding = UDim2.fromOffset(10, 10)
compShopGrid.SortOrder = Enum.SortOrder.LayoutOrder
compShopGrid.Parent = compShopScroll

for idx, crate in Config.COMPANION_CRATES do
	local card = Instance.new("Frame")
	card.LayoutOrder = idx
	card.BackgroundColor3 = CREAM
	card.ZIndex = 3
	card.Parent = compShopScroll
	corner(card, 14)
	UiTheme.Outline(card, WOOD_INK, 3)

	-- Live 3D ViewportFrame of the crate's featured companion on the left
	local previewHost = Instance.new("Frame")
	previewHost.Name = "Preview3D"
	previewHost.Position = UDim2.fromOffset(10, 10)
	previewHost.Size = UDim2.fromOffset(92, 92)
	previewHost.BackgroundTransparency = 1
	previewHost.ZIndex = 4
	previewHost.Parent = card
	local leadDrop = crate.Drops[1]
	if leadDrop then
		ModelPreview.Attach(previewHost, leadDrop.Id, { Bg = crate.Color, StrokeColor = WOOD_INK, StrokeThickness = 2.5, CornerRadius = 12 })
	end

	label(card, crate.Title, UDim2.new(0, 110, 0, 8), UDim2.new(1, -118, 0, 26), INK_DARK, UiTheme.TITLE_FONT, Enum.TextXAlignment.Left).ZIndex = 4

	local oddsLines = {}
	for _, d in crate.Drops do
		local c = findCompanion(d.Id)
		local stars = if c then string.rep("★", c.Stars) else "★"
		local title = if c then c.Title else d.Id
		table.insert(oddsLines, `{title} ({stars}) — {d.Odds}%`)
	end
	local oddsLbl = Instance.new("TextLabel")
	oddsLbl.BackgroundTransparency = 1
	oddsLbl.Position = UDim2.new(0, 110, 0, 36)
	oddsLbl.Size = UDim2.new(1, -118, 0, 74)
	oddsLbl.Text = table.concat(oddsLines, "\n")
	oddsLbl.TextWrapped = true
	oddsLbl.TextScaled = true
	oddsLbl.Font = Enum.Font.GothamBold
	oddsLbl.TextColor3 = Color3.fromRGB(68, 46, 28)
	oddsLbl.TextXAlignment = Enum.TextXAlignment.Left
	oddsLbl.TextYAlignment = Enum.TextYAlignment.Top
	oddsLbl.ZIndex = 4
	oddsLbl.Parent = card

	local openBtn = Instance.new("TextButton")
	openBtn.AnchorPoint = Vector2.new(0.5, 1)
	openBtn.Position = UDim2.new(0.5, 0, 1, -8)
	openBtn.Size = UDim2.new(1, -20, 0, 40)
	openBtn.TextScaled = true
	openBtn.Text = `OPEN CRATE · {crate.Price} 💎`
	openBtn.ZIndex = 4
	openBtn.Parent = card
	UiTheme.Chunky(openBtn, "go")
	openBtn.Activated:Connect(function()
		jobsRemote:FireServer("OpenCrate", crate.Id)
	end)
end

local compInvScroll = Instance.new("ScrollingFrame")
compInvScroll.BackgroundTransparency = 1
compInvScroll.BorderSizePixel = 0
compInvScroll.Position = UDim2.fromOffset(8, 8)
compInvScroll.Size = UDim2.new(1, -16, 1, -16)
compInvScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
compInvScroll.CanvasSize = UDim2.new()
compInvScroll.ScrollBarThickness = 6
compInvScroll.ScrollBarImageColor3 = GOLD
compInvScroll.Visible = false
compInvScroll.ZIndex = 3
compInvScroll.Parent = compTray
local compInvGrid = Instance.new("UIGridLayout")
compInvGrid.CellSize = UDim2.new(0.25, -8, 0, 178)
compInvGrid.CellPadding = UDim2.fromOffset(8, 8)
compInvGrid.SortOrder = Enum.SortOrder.LayoutOrder
compInvGrid.Parent = compInvScroll

local compCards: { [string]: TextButton } = {}
for idx, c in Config.COMPANIONS do
	local card = Instance.new("Frame")
	card.LayoutOrder = idx
	card.BackgroundColor3 = CREAM
	card.ZIndex = 3
	card.Parent = compInvScroll
	corner(card, 12)
	UiTheme.Outline(card, WOOD_INK, 3)

	-- Live 3D ViewportFrame thumbnail of this companion
	local vpHost = Instance.new("Frame")
	vpHost.Name = "Preview3D"
	vpHost.AnchorPoint = Vector2.new(0.5, 0)
	vpHost.Position = UDim2.new(0.5, 0, 0, 8)
	vpHost.Size = UDim2.fromOffset(66, 66)
	vpHost.BackgroundTransparency = 1
	vpHost.ZIndex = 4
	vpHost.Parent = card
	ModelPreview.Attach(vpHost, c.Id, { Bg = Color3.fromRGB(48, 86, 118), StrokeColor = WOOD_INK, StrokeThickness = 2.5, CornerRadius = 10 })

	label(card, c.Title, UDim2.new(0, 6, 0, 76), UDim2.new(1, -12, 0, 20), INK_DARK, UiTheme.TITLE_FONT).ZIndex = 4
	label(card, string.rep("★", c.Stars), UDim2.new(0, 6, 0, 96), UDim2.new(1, -12, 0, 16), Color3.fromRGB(210, 140, 18), Enum.Font.GothamBlack).ZIndex = 4
	label(card, c.PerkText, UDim2.new(0, 6, 0, 112), UDim2.new(1, -12, 0, 22), Color3.fromRGB(72, 50, 32), Enum.Font.GothamBold).ZIndex = 4
	local eqBtn = Instance.new("TextButton")
	eqBtn.AnchorPoint = Vector2.new(0.5, 1)
	eqBtn.Position = UDim2.new(0.5, 0, 1, -8)
	eqBtn.Size = UDim2.new(1, -14, 0, 34)
	eqBtn.TextScaled = true
	eqBtn.ZIndex = 4
	eqBtn.Parent = card
	UiTheme.Chunky(eqBtn, "off")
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
	UiTheme.Chunky(compShopTabBtn, if compTab == "Shop" then "main" else "info")
	UiTheme.Chunky(compInvTabBtn, if compTab == "Inv" then "main" else "info")
	local eqId = player:GetAttribute("EquippedCompanion")
	for _, c in Config.COMPANIONS do
		local btn = compCards[c.Id]
		local owned = player:GetAttribute("Comp_" .. c.Id) == true
		if eqId == c.Id then
			btn.Text = "EQUIPPED"
			UiTheme.Chunky(btn, "main")
		elseif owned then
			btn.Text = "EQUIP"
			UiTheme.Chunky(btn, "go")
		else
			btn.Text = "LOCKED"
			UiTheme.Chunky(btn, "off")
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
-- 2. SUNNY BAY CHARMS (Crew-matched coastal wood + 3D Charm ViewportFrames + Tier I/II/III upgrades)
-- ============================================================================================================
local charmModal, charmChip = makeCrewModal("Charms", "Charms", "✨", "SUNNY BAY CHARMS", 820, 520, "30:00")
local charmTab = "Shop"

local charmShopBtn = Instance.new("TextButton")
charmShopBtn.Position = UDim2.new(0, 18, 0, 80)
charmShopBtn.Size = UDim2.fromOffset(180, 38)
charmShopBtn.TextScaled = true
charmShopBtn.Text = "CHARM SHOP"
charmShopBtn.ZIndex = 3
charmShopBtn.Parent = charmModal
UiTheme.Chunky(charmShopBtn, "main")

local charmInvBtn = Instance.new("TextButton")
charmInvBtn.Position = UDim2.new(0, 208, 0, 80)
charmInvBtn.Size = UDim2.fromOffset(180, 38)
charmInvBtn.TextScaled = true
charmInvBtn.Text = "MY CHARMS"
charmInvBtn.ZIndex = 3
charmInvBtn.Parent = charmModal
UiTheme.Chunky(charmInvBtn, "info")

local charmTray = makeTray(charmModal, UDim2.new(0, 18, 0, 126), UDim2.new(1, -36, 1, -142))

local charmScroll = Instance.new("ScrollingFrame")
charmScroll.BackgroundTransparency = 1
charmScroll.BorderSizePixel = 0
charmScroll.Position = UDim2.fromOffset(8, 8)
charmScroll.Size = UDim2.new(1, -16, 1, -16)
charmScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
charmScroll.CanvasSize = UDim2.new()
charmScroll.ScrollBarThickness = 6
charmScroll.ScrollBarImageColor3 = GOLD
charmScroll.ZIndex = 3
charmScroll.Parent = charmTray
local charmGrid = Instance.new("UIGridLayout")
charmGrid.CellSize = UDim2.new(0.333, -8, 0, 184)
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
	card.BackgroundColor3 = CREAM
	card.ZIndex = 3
	card.Parent = charmScroll
	corner(card, 14)
	UiTheme.Outline(card, WOOD_INK, 3)

	-- Live 3D Charm talisman ViewportFrame thumbnail
	local vpHost = Instance.new("Frame")
	vpHost.Name = "Preview3D"
	vpHost.Position = UDim2.fromOffset(8, 8)
	vpHost.Size = UDim2.fromOffset(54, 54)
	vpHost.BackgroundTransparency = 1
	vpHost.ZIndex = 4
	vpHost.Parent = card
	ModelPreview.Attach(vpHost, "Charm_" .. ch.Id, { Bg = Color3.fromRGB(40, 74, 108), StrokeColor = WOOD_INK, StrokeThickness = 2.5, CornerRadius = 10 })

	label(card, ch.Title, UDim2.new(0, 68, 0, 8), UDim2.new(1, -74, 0, 24), INK_DARK, UiTheme.TITLE_FONT, Enum.TextXAlignment.Left).ZIndex = 4
	local tierLbl = label(card, "Tier I", UDim2.new(0, 68, 0, 34), UDim2.new(1, -74, 0, 20), Color3.fromRGB(36, 98, 168), Enum.Font.GothamBlack, Enum.TextXAlignment.Left)
	tierLbl.ZIndex = 4
	local descLbl = label(card, ch.Tiers[1], UDim2.new(0, 8, 0, 66), UDim2.new(1, -16, 0, 34), Color3.fromRGB(68, 46, 28), Enum.Font.GothamBold)
	descLbl.TextWrapped = true
	descLbl.ZIndex = 4

	local primaryBtn = Instance.new("TextButton")
	primaryBtn.Position = UDim2.new(0, 8, 1, -76)
	primaryBtn.Size = UDim2.new(1, -16, 0, 32)
	primaryBtn.TextScaled = true
	primaryBtn.ZIndex = 4
	primaryBtn.Parent = card
	UiTheme.Chunky(primaryBtn, "go")

	local upgBtn = Instance.new("TextButton")
	upgBtn.Position = UDim2.new(0, 8, 1, -38)
	upgBtn.Size = UDim2.new(1, -16, 0, 30)
	upgBtn.TextScaled = true
	upgBtn.ZIndex = 4
	upgBtn.Parent = card
	UiTheme.Chunky(upgBtn, "purple")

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
	UiTheme.Chunky(charmShopBtn, if charmTab == "Shop" then "main" else "info")
	UiTheme.Chunky(charmInvBtn, if charmTab == "Inv" then "main" else "info")
	local stock = currentCharmStock()
	local eqId = player:GetAttribute("EquippedCharm")
	local rot = math.max(Config.CHARM_SHOP.RotateSeconds, 60)
	local left = rot - (os.time() % rot)
	if charmChip then
		charmChip.Text = string.format("%02d:%02d", math.floor(left / 60), left % 60)
	end

	for _, ch in Config.CHARMS do
		local ui = charmUIs[ch.Id]
		local tier = tonumber(player:GetAttribute("Charm_" .. ch.Id)) or 0
		local inStock = stock[ch.Id] == true
		if charmTab == "Shop" then
			ui.card.Visible = true
			ui.tierLbl.Text = if tier >= 1 then `OWNED · Tier {ROMAN[tier]}` elseif inStock then "IN STOCK" else "ROTATING"
			ui.descLbl.Text = ch.Tiers[math.max(tier, 1)]
			ui.upgBtn.Visible = false
			if tier >= 1 then
				ui.primaryBtn.Text = if eqId == ch.Id then "EQUIPPED" else "EQUIP"
				UiTheme.Chunky(ui.primaryBtn, if eqId == ch.Id then "main" else "go")
			elseif inStock then
				ui.primaryBtn.Text = `BUY · {ch.Price} 💎`
				UiTheme.Chunky(ui.primaryBtn, "main")
			else
				ui.primaryBtn.Text = "OUT OF STOCK"
				UiTheme.Chunky(ui.primaryBtn, "off")
			end
		else
			ui.card.Visible = tier >= 1
			if tier >= 1 then
				ui.tierLbl.Text = `Tier {ROMAN[tier]} / III`
				ui.descLbl.Text = ch.Tiers[tier]
				ui.primaryBtn.Text = if eqId == ch.Id then "EQUIPPED" else "EQUIP"
				UiTheme.Chunky(ui.primaryBtn, if eqId == ch.Id then "main" else "go")
				ui.upgBtn.Visible = true
				if tier >= 3 then
					ui.upgBtn.Text = "MAX TIER III"
					UiTheme.Chunky(ui.upgBtn, "go")
				else
					local cost = ch.UpgradePrices[tier] or 100
					ui.upgBtn.Text = `TIER {ROMAN[tier + 1]} · {cost} 💎`
					UiTheme.Chunky(ui.upgBtn, "purple")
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
-- 3. 7-DAY DAILY LOGIN STREAK (Crew-matched coastal wood + 3D companion/outlined icons + live countdown)
-- ============================================================================================================
local dailyModal, dailyChip = makeCrewModal("DailyLogin", "Presents", "🎁", "🎄 SANTA'S DAILY PRESENTS", 810, 520, "0 / 7")

local dailyTray = makeTray(dailyModal, UDim2.new(0, 18, 0, 82), UDim2.new(1, -36, 1, -214))

local dailyGridFrame = Instance.new("Frame")
dailyGridFrame.BackgroundTransparency = 1
dailyGridFrame.Position = UDim2.fromOffset(10, 10)
dailyGridFrame.Size = UDim2.new(1, -20, 1, -20)
dailyGridFrame.ZIndex = 3
dailyGridFrame.Parent = dailyTray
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
	card.BackgroundColor3 = CREAM
	card.ZIndex = 3
	card.Parent = dailyGridFrame
	corner(card, 12)
	UiTheme.Outline(card, WOOD_INK, 3)

	label(card, d.Title, UDim2.new(0, 4, 0, 6), UDim2.new(1, -8, 0, 20), INK_DARK, UiTheme.TITLE_FONT).ZIndex = 4

	-- Show real 3D ViewportFrame for companion reward days (Day 2 SunnyCrab, Day 7 Pelican), outlined sticker icon otherwise
	local iconHost = Instance.new("Frame")
	iconHost.AnchorPoint = Vector2.new(0.5, 0)
	iconHost.Position = UDim2.new(0.5, 0, 0, 28)
	iconHost.Size = UDim2.fromOffset(52, 52)
	iconHost.BackgroundTransparency = 1
	iconHost.ZIndex = 4
	iconHost.Parent = card
	local compReward = (d :: any).Companion
	if typeof(compReward) == "string" and ModelPreview.Has(compReward) then
		ModelPreview.Attach(iconHost, compReward, { Bg = Color3.fromRGB(48, 92, 128), StrokeColor = WOOD_INK, StrokeThickness = 2, CornerRadius = 10 })
	else
		local ic = Instance.new("TextLabel")
		ic.BackgroundTransparency = 1
		ic.Size = UDim2.fromScale(1, 1)
		ic.TextScaled = true
		ic.ZIndex = 4
		ic.Parent = iconHost
		Icons.Put(ic, d.Icon, 2)
	end

	local desc = label(card, d.Desc, UDim2.new(0, 6, 0, 82), UDim2.new(1, -12, 0, 28), Color3.fromRGB(68, 46, 28), Enum.Font.GothamBold)
	desc.TextWrapped = true
	desc.ZIndex = 4
	local st = label(card, "", UDim2.new(0, 4, 1, -24), UDim2.new(1, -8, 0, 20), SEA_GREEN, Enum.Font.GothamBlack)
	st.ZIndex = 4
	table.insert(dayCards, { frame = card, status = st })
end

local day30Bar = Instance.new("Frame")
day30Bar.Position = UDim2.new(0, 18, 1, -124)
day30Bar.Size = UDim2.new(1, -36, 0, 54)
day30Bar.BackgroundColor3 = Color3.fromRGB(168, 36, 36)
day30Bar.ZIndex = 3
day30Bar.Parent = dailyModal
corner(day30Bar, 12)
UiTheme.Outline(day30Bar, Color3.fromRGB(255, 212, 82), 3)
local day30Title = label(day30Bar, "🎄 DAY 30 MEGA PRESENT: 1,000 💎 + Baby Blorp!", UDim2.new(0, 14, 0, 4), UDim2.new(1, -140, 0, 22), Color3.fromRGB(255, 236, 145), Enum.Font.GothamBlack)
day30Title.TextXAlignment = Enum.TextXAlignment.Left
day30Title.ZIndex = 4
local day30Sub = label(day30Bar, "Open daily presents to unlock Day 7 & Day 30 mega rewards", UDim2.new(0, 14, 0, 28), UDim2.new(1, -140, 0, 20), Color3.new(1, 1, 1), Enum.Font.GothamBold)
day30Sub.TextXAlignment = Enum.TextXAlignment.Left
day30Sub.ZIndex = 4
local day30Status = label(day30Bar, "0 / 30", UDim2.new(1, -122, 0, 8), UDim2.fromOffset(108, 38), Color3.fromRGB(255, 230, 110), Enum.Font.GothamBlack)
day30Status.ZIndex = 4

local dailyClaimBtn = Instance.new("TextButton")
dailyClaimBtn.AnchorPoint = Vector2.new(0.5, 1)
dailyClaimBtn.Position = UDim2.new(0.5, 0, 1, -14)
dailyClaimBtn.Size = UDim2.fromOffset(320, 48)
dailyClaimBtn.TextScaled = true
dailyClaimBtn.Text = "🎁 OPEN PRESENT"
dailyClaimBtn.ZIndex = 4
dailyClaimBtn.Parent = dailyModal
UiTheme.Chunky(dailyClaimBtn, "go")
dailyClaimBtn.Activated:Connect(function()
	jobsRemote:FireServer("ClaimDailyGift")
end)

local function fmtHMS(sec: number): string
	local s = math.max(0, math.floor(sec))
	return string.format("%02d:%02d:%02d", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
end

local function refreshDaily()
	local streak = math.clamp(tonumber(player:GetAttribute("LoginStreak")) or 0, 0, 7)
	local totalDays = math.max(0, math.floor(tonumber(player:GetAttribute("LoginTotalDays")) or streak))
	local claimed30 = player:GetAttribute("Day30GiftClaimed") == true
	local nextAt = tonumber(player:GetAttribute("DailyGiftNextAt")) or 0
	local left = nextAt - os.time()
	local ready = left <= 0
	local nextDay = (streak % 7) + 1
	if dailyChip then
		dailyChip.Text = `{streak} / 7`
	end
	day30Status.Text = if claimed30 then "OPENED!" else `{math.min(totalDays, 30)} / 30`
	day30Status.TextColor3 = if claimed30 then Color3.fromRGB(140, 255, 170) else Color3.fromRGB(255, 230, 110)
	for i, dc in dayCards do
		if i <= streak then
			dc.frame.BackgroundColor3 = Color3.fromRGB(218, 248, 222)
			dc.status.Text = "CLAIMED"
			dc.status.TextColor3 = Color3.fromRGB(24, 132, 68)
		elseif i == nextDay and ready then
			dc.frame.BackgroundColor3 = Color3.fromRGB(255, 242, 182)
			dc.status.Text = "READY!"
			dc.status.TextColor3 = Color3.fromRGB(196, 114, 14)
		else
			dc.frame.BackgroundColor3 = CREAM
			dc.status.Text = "LOCKED"
			dc.status.TextColor3 = Color3.fromRGB(122, 102, 82)
		end
	end
	if ready then
		dailyClaimBtn.Text = if nextDay == 1 and streak == 0 then "🎁 OPEN JOIN PRESENT!" else `🎁 OPEN DAY {nextDay} PRESENT`
		UiTheme.Chunky(dailyClaimBtn, "go")
	else
		dailyClaimBtn.Text = `NEXT PRESENT IN {fmtHMS(left)}`
		UiTheme.Chunky(dailyClaimBtn, "off")
	end
end

-- ============================================================================================================
-- 4. CREATE PARTY MODAL (Crew-matched coastal wood + NORMAL/HARDCORE + Crew Size 1-5 + Seed + Tiers 1-6)
-- ============================================================================================================
local partyModal = makeCrewModal("CreateParty", "Party", "⛵", "CREATE SUNNY BAY PARTY", 630, 480)
local partyMode = "Normal"
local partyCrew = 4
local partyTier = 1
local partyPadKind = "Everyone"

local partyTray = makeTray(partyModal, UDim2.new(0, 18, 0, 82), UDim2.new(1, -36, 1, -154))

local normBtn = Instance.new("TextButton")
normBtn.Position = UDim2.new(0, 12, 0, 12)
normBtn.Size = UDim2.new(0.5, -18, 0, 40)
normBtn.TextScaled = true
normBtn.Text = "NORMAL"
normBtn.ZIndex = 3
normBtn.Parent = partyTray
UiTheme.Chunky(normBtn, "go")

local hardBtn = Instance.new("TextButton")
hardBtn.Position = UDim2.new(0.5, 6, 0, 12)
hardBtn.Size = UDim2.new(0.5, -18, 0, 40)
hardBtn.TextScaled = true
hardBtn.Text = "HARDCORE"
hardBtn.ZIndex = 3
hardBtn.Parent = partyTray
UiTheme.Chunky(hardBtn, "info")

local crewLbl = label(partyTray, "CREW SIZE (1–5)", UDim2.new(0, 12, 0, 62), UDim2.new(1, -24, 0, 22), Color3.new(1, 1, 1), UiTheme.TITLE_FONT, Enum.TextXAlignment.Left)
crewLbl.ZIndex = 3
UiTheme.Text(crewLbl, 18, 2)

local crewBtns: { TextButton } = {}
for i = 1, 5 do
	local b = Instance.new("TextButton")
	b.Position = UDim2.new(0, 12 + (i - 1) * 76, 0, 88)
	b.Size = UDim2.fromOffset(68, 40)
	b.TextScaled = true
	b.Text = tostring(i)
	b.ZIndex = 3
	b.Parent = partyTray
	UiTheme.Chunky(b, if i == partyCrew then "main" else "info")
	b.Activated:Connect(function()
		partyCrew = i
		for j, ob in crewBtns do
			UiTheme.Chunky(ob, if j == partyCrew then "main" else "info")
		end
	end)
	table.insert(crewBtns, b)
end

local seedLbl = label(partyTray, "CUSTOM SEED (OPTIONAL)", UDim2.new(0, 12, 0, 138), UDim2.new(1, -24, 0, 22), Color3.new(1, 1, 1), UiTheme.TITLE_FONT, Enum.TextXAlignment.Left)
seedLbl.ZIndex = 3
UiTheme.Text(seedLbl, 18, 2)

local seedBox = Instance.new("TextBox")
seedBox.Position = UDim2.new(0, 12, 0, 164)
seedBox.Size = UDim2.new(1, -24, 0, 38)
seedBox.BackgroundColor3 = CREAM
seedBox.TextColor3 = INK_DARK
seedBox.PlaceholderText = "Leave blank for random Sunny Bay seed..."
seedBox.Text = ""
seedBox.ClearTextOnFocus = false
seedBox.Font = Enum.Font.GothamBlack
seedBox.TextSize = 16
seedBox.ZIndex = 3
seedBox.Parent = partyTray
corner(seedBox, 10)
UiTheme.Outline(seedBox, WOOD_INK, 2.5)

local tierHeader = label(partyTray, "HARDCORE CHALLENGE TIER (1–6)", UDim2.new(0, 12, 0, 212), UDim2.new(1, -24, 0, 22), Color3.fromRGB(255, 160, 150), UiTheme.TITLE_FONT, Enum.TextXAlignment.Left)
tierHeader.ZIndex = 3
UiTheme.Text(tierHeader, 17, 2)
local tierBtns: { TextButton } = {}
for i = 1, #Config.PARTY_TIERS do
	local b = Instance.new("TextButton")
	b.Position = UDim2.new(0, 12 + (i - 1) * 66, 0, 238)
	b.Size = UDim2.fromOffset(58, 38)
	b.TextScaled = true
	b.Text = `T{i}`
	b.ZIndex = 3
	b.Parent = partyTray
	UiTheme.Chunky(b, if i == partyTier then "close" else "info")
	b.Activated:Connect(function()
		partyTier = i
	end)
	table.insert(tierBtns, b)
end
local tierDesc = label(partyTray, "", UDim2.new(0, 12, 0, 282), UDim2.new(1, -24, 0, 36), CREAM, Enum.Font.GothamBold, Enum.TextXAlignment.Left)
tierDesc.TextWrapped = true
tierDesc.ZIndex = 3
UiTheme.Text(tierDesc, 15, 2)

local launchBtn = Instance.new("TextButton")
launchBtn.AnchorPoint = Vector2.new(0.5, 1)
launchBtn.Position = UDim2.new(0.5, 0, 1, -14)
launchBtn.Size = UDim2.fromOffset(290, 48)
launchBtn.TextScaled = true
launchBtn.Text = "CREATE & BOARD"
launchBtn.ZIndex = 4
launchBtn.Parent = partyModal
UiTheme.Chunky(launchBtn, "go")

local function refreshParty()
	local isHard = partyMode == "Hardcore"
	UiTheme.Chunky(normBtn, if not isHard then "go" else "info")
	UiTheme.Chunky(hardBtn, if isHard then "close" else "info")
	for j, ob in crewBtns do
		UiTheme.Chunky(ob, if j == partyCrew then "main" else "info")
	end
	tierHeader.Visible = isHard
	for j, ob in tierBtns do
		ob.Visible = isHard
		UiTheme.Chunky(ob, if j == partyTier then "close" else "info")
	end
	if isHard then
		local t = Config.PARTY_TIERS[partyTier]
		tierDesc.Text = `Tier {t.Tier} ({t.Name}): Enemy HP {t.EnemyHp}× · Hunger {t.Hunger}× · Bonus 💎 {t.DiamondMult}×`
		tierDesc.TextColor3 = Color3.fromRGB(255, 210, 195)
	else
		tierDesc.Text = "Standard Sunny Bay survival rules · 1.0× Diamond rewards"
		tierDesc.TextColor3 = CREAM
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
-- 5. SUNNY BAY STORE (Gamepasses, Utilities & Quick Jumps — inspired by 99 Nights / 100 Miles / Fisch)
-- ============================================================================================================
local shopModal, shopChip = makeCrewModal("Shop", "Store", "🛒", "SUNNY BAY STORE", 760, 490, "💎 0")
local shopPassTray = makeTray(shopModal, UDim2.new(0, 18, 0, 82), UDim2.new(1, -36, 0, 232))
local shopUtilTray = makeTray(shopModal, UDim2.new(0, 18, 0, 328), UDim2.new(1, -36, 1, -346))

local PASSES = (Config :: any).GAME_PASSES or {}
local passCards: { { attr: string, btn: TextButton, lbl: TextLabel, price: number, id: number } } = {}

local function makePassCard(idx: number, titleText: string, iconText: string, perkText: string, price: number, passId: number, attrName: string, badgeText: string?, topCol: Color3, botCol: Color3)
	local card = Instance.new("Frame")
	card.Position = UDim2.new(if idx == 1 then 0.02 else 0.51, 0, 0.05, 0)
	card.Size = UDim2.new(0.47, 0, 0.9, 0)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.ZIndex = 3
	card.Parent = shopPassTray
	corner(card, 14)
	UiTheme.Gloss(card, topCol, botCol)
	UiTheme.Outline(card, GOLD, 3)

	if badgeText then
		local rib = Instance.new("TextLabel")
		rib.AnchorPoint = Vector2.new(1, 0)
		rib.Position = UDim2.new(1, -10, 0, -10)
		rib.Size = UDim2.fromOffset(118, 26)
		rib.BackgroundColor3 = Color3.fromRGB(228, 48, 48)
		rib.Font = UiTheme.TITLE_FONT
		rib.TextScaled = true
		rib.TextColor3 = Color3.new(1, 1, 1)
		rib.Text = badgeText
		rib.ZIndex = 6
		rib.Parent = card
		corner(rib, 8)
		UiTheme.Outline(rib, Color3.fromRGB(95, 14, 14), 2)
		UiTheme.Word(rib)
	end

	local ic = Instance.new("TextLabel")
	ic.BackgroundTransparency = 1
	ic.Position = UDim2.new(0, 14, 0, 14)
	ic.Size = UDim2.fromOffset(64, 64)
	ic.Font = Enum.Font.GothamBold
	ic.TextScaled = true
	ic.Text = iconText
	ic.ZIndex = 4
	ic.Parent = card

	local ttl = Instance.new("TextLabel")
	ttl.BackgroundTransparency = 1
	ttl.Position = UDim2.new(0, 86, 0, 14)
	ttl.Size = UDim2.new(1, -96, 0, 32)
	ttl.Font = UiTheme.TITLE_FONT
	ttl.TextScaled = true
	ttl.TextXAlignment = Enum.TextXAlignment.Left
	ttl.TextColor3 = Color3.new(1, 1, 1)
	ttl.Text = titleText
	ttl.ZIndex = 4
	ttl.Parent = card
	UiTheme.Word(ttl)

	local desc = Instance.new("TextLabel")
	desc.BackgroundTransparency = 1
	desc.Position = UDim2.new(0, 86, 0, 48)
	desc.Size = UDim2.new(1, -96, 0, 62)
	desc.Font = Enum.Font.GothamBold
	desc.TextWrapped = true
	desc.TextScaled = true
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.TextColor3 = Color3.fromRGB(240, 248, 255)
	desc.Text = perkText
	desc.ZIndex = 4
	desc.Parent = card

	local buyBtn = Instance.new("TextButton")
	buyBtn.AnchorPoint = Vector2.new(0.5, 1)
	buyBtn.Position = UDim2.new(0.5, 0, 1, -12)
	buyBtn.Size = UDim2.new(0.86, 0, 0, 48)
	buyBtn.Text = ""
	buyBtn.ZIndex = 5
	buyBtn.Parent = card
	UiTheme.Chunky(buyBtn, "go")

	local buyLbl = Instance.new("TextLabel")
	buyLbl.BackgroundTransparency = 1
	buyLbl.Size = UDim2.fromScale(1, 1)
	buyLbl.Font = UiTheme.TITLE_FONT
	buyLbl.TextScaled = true
	buyLbl.TextColor3 = Color3.new(1, 1, 1)
	buyLbl.Text = `R$ {price}`
	buyLbl.ZIndex = 6
	buyLbl.Parent = buyBtn
	UiTheme.Word(buyLbl)

	buyBtn.Activated:Connect(function()
		if player:GetAttribute(attrName) == true then
			showToast("✓ Already owned!", SEA_GREEN)
			return
		end
		if passId > 0 then
			pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, passId)
			end)
		end
	end)

	table.insert(passCards, { attr = attrName, btn = buyBtn, lbl = buyLbl, price = price, id = passId })
end

makePassCard(
	1,
	"2x DIAMONDS",
	"💎",
	"Double Diamonds from every Dawn, Quest, Milestone & Boss!",
	199,
	tonumber(PASSES.DoublePearls) or 2124260507,
	"Pass_DoublePearls",
	"BEST VALUE",
	Color3.fromRGB(48, 166, 232),
	Color3.fromRGB(22, 92, 164)
)
makePassCard(
	2,
	"VIP SUPPORTER",
	"👑",
	"Gold [VIP] overhead crown + 30 starter Coins every voyage!",
	99,
	tonumber(PASSES.VipSupporter) or 2124199452,
	"Pass_VipSupporter",
	"POPULAR",
	Color3.fromRGB(226, 152, 42),
	Color3.fromRGB(168, 90, 18)
)

do
	local utilList = Instance.new("UIListLayout")
	utilList.FillDirection = Enum.FillDirection.Horizontal
	utilList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	utilList.VerticalAlignment = Enum.VerticalAlignment.Center
	utilList.Padding = UDim.new(0, 12)
	utilList.Parent = shopUtilTray

	local function quickTile(icon: string, titleText: string, subText: string, kind: string, onTap: () -> ())
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.23, 0, 0.84, 0)
		b.Text = ""
		b.ZIndex = 4
		b.Parent = shopUtilTray
		UiTheme.Chunky(b, kind)

		local ic = Instance.new("TextLabel")
		ic.BackgroundTransparency = 1
		ic.Position = UDim2.fromScale(0.08, 0.06)
		ic.Size = UDim2.fromScale(0.84, 0.44)
		ic.Font = Enum.Font.GothamBold
		ic.TextScaled = true
		ic.Text = icon
		ic.ZIndex = 5
		ic.Parent = b

		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.06, 0.5)
		t.Size = UDim2.fromScale(0.88, 0.24)
		t.Font = UiTheme.TITLE_FONT
		t.TextScaled = true
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Text = titleText
		t.ZIndex = 5
		t.Parent = b
		UiTheme.Word(t)

		local s = Instance.new("TextLabel")
		s.BackgroundTransparency = 1
		s.Position = UDim2.fromScale(0.06, 0.74)
		s.Size = UDim2.fromScale(0.88, 0.22)
		s.Font = Enum.Font.GothamBold
		s.TextScaled = true
		s.TextColor3 = Color3.fromRGB(235, 245, 255)
		s.Text = subText
		s.ZIndex = 5
		s.Parent = b

		b.Activated:Connect(onTap)
	end

	quickTile("🧰", "DAILY CHEST", "Free 💎 on Dock", "main", function()
		closeAll()
		HudBus.Toggle("DailyChestGuide")
	end)
	quickTile("🐾", "COMPANIONS", "Open Crates", "purple", function()
		openModal("Companions")
	end)
	quickTile("✨", "CHARMS", "Boost Your Run", "info", function()
		openModal("Charms")
	end)
	quickTile("❤️‍🩹", "SELF-REVIVE", "25 R$ at Sea", "close", function()
		showToast("❤️‍🩹 Available when downed at sea!", Color3.fromRGB(255, 210, 120))
	end)
end

local function refreshShop()
	if shopChip then
		shopChip.Text = `💎 {tonumber(player:GetAttribute("Pearls")) or 0}`
	end
	for _, c in passCards do
		local owned = player:GetAttribute(c.attr) == true
		c.lbl.Text = if owned then "✓ OWNED" else `R$ {c.price}`
		c.btn.BackgroundColor3 = if owned then Color3.fromRGB(78, 108, 92) else Color3.fromRGB(70, 190, 100)
	end
end

-- ============================================================================================================
-- WIRING: HudBus, Physical Marina Prompts, Server Results, Controller B/Esc
-- ============================================================================================================
HudBus.Register("Shop", function()
	refreshShop()
	openModal("Shop")
end)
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
	elseif attr == "Pearls" or attr == "Pass_DoublePearls" or attr == "Pass_VipSupporter" then
		refreshShop()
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
