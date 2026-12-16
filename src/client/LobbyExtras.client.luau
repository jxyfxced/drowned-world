--!strict
-- Lobby v2 extras (A-AI 2026-12-09; design.md §4c): Pearls counter, 📜 Quests / 🏅 Badges / ⚙️ Settings buttons and
-- panels on the Dock, the boards that differ per player (⭐ Your Stats, 📜 Daily Quests, 🏅 Badges; LobbyWorld tags
-- LobbyMyStats / LobbyQuests / LobbyBadges), a "New badge!" toast anywhere, and the Music / Sounds settings.
-- Display only: ProgressService (Remotes.Progress) decides quests, badges and codes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Progress") :: RemoteEvent
local playerGui = player:WaitForChild("PlayerGui")

type Quest = { Id: string, Icon: string, Text: string, Goal: number, Pearls: number, Have: number, Claimed: boolean }
type State = { Day: number, Quests: { Quest }, Badges: { [string]: boolean }, Stats: { [string]: number }, Music: boolean, Sounds: boolean }
local state: State? = nil

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyExtras"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 6
gui.Enabled = false
gui.Parent = playerGui

local function corner(o: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = o
end

local function text(parent: Instance, t: string, pos: UDim2, size: UDim2, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Font = UiTheme.TITLE_FONT
	l.TextScaled = true
	l.TextColor3 = color or UiTheme.TEXT
	l.TextStrokeTransparency = 0.6
	l.Text = t
	l.Parent = parent
	return l
end

-- Diamonds 💎 (saved as "Pearls"; was Sea Glass, before that Tickets). Bottom-left corner (brother A 2026-12-10:
-- "diamonds go on bottom left corner with + button"). Boss 2026-12-13: "the new diamond icon with no background on the
-- ui background and just a plus sign next to it like the popular games": the Blender face-Diamond picture
-- (Config.DAILY_CHEST.Icon, art/blender/scripts/real/diamond.py) straight on the screen, the count, a small green +
-- that opens the Diamonds panel (daily chest + what Diamonds buy). No plate behind it.
local DIAMOND_ICON = Config.DAILY_CHEST.Icon
local HAS_DIAMOND_ICON = DIAMOND_ICON ~= "" and DIAMOND_ICON ~= "rbxassetid://0"
local pearls = Instance.new("TextLabel")
pearls.Name = "Pearls"
pearls.AnchorPoint = Vector2.new(0, 1)
pearls.Position = UDim2.new(0, 14, 1, -14)
pearls.Size = UDim2.fromOffset(170, 52)
pearls.BackgroundTransparency = 1
pearls.TextXAlignment = Enum.TextXAlignment.Left
pearls.Font = UiTheme.TITLE_FONT
pearls.TextSize = 40
pearls.TextColor3 = UiTheme.TEXT
pearls.Text = "0"
pearls.Parent = gui
UiTheme.Text(pearls, 40, 3)
do
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 82) -- room for the Diamond picture (and its + badge)
	pad.Parent = pearls
	local icon: GuiObject
	if HAS_DIAMOND_ICON then
		local img = Instance.new("ImageLabel")
		img.Image = DIAMOND_ICON
		img.ScaleType = Enum.ScaleType.Fit
		icon = img
	else
		local t = Instance.new("TextLabel")
		t.Text = "💎"
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		icon = t
	end
	icon.Name = "DiamondIcon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0, 0.5)
	-- boss 2026-12-14: "the diamond logo should be a bit bigger", the + small on its bottom-right corner
	icon.Position = UDim2.new(0, -86, 0.5, -4)
	icon.Size = UDim2.fromOffset(74, 74)
	icon.ZIndex = pearls.ZIndex + 1
	icon.Parent = pearls
end
-- The + is a small badge on the Diamond's bottom-right corner (boss 2026-12-14), inside an invisible 52 px tap area
-- so it is still easy to hit on a phone.
local morePearls = Instance.new("TextButton")
morePearls.Name = "More"
morePearls.AnchorPoint = Vector2.new(0.5, 0.5)
morePearls.Position = UDim2.new(0, -20, 0.5, 22) -- the icon's bottom-right corner
morePearls.Size = UDim2.fromOffset(52, 52)
morePearls.BackgroundTransparency = 1
morePearls.Text = ""
morePearls.ZIndex = pearls.ZIndex + 2
morePearls.Parent = pearls
UiTheme.Pressable(morePearls)
local plusBadge = Instance.new("Frame")
plusBadge.Name = "Badge"
plusBadge.AnchorPoint = Vector2.new(0.5, 0.5)
plusBadge.Position = UDim2.fromScale(0.5, 0.5)
plusBadge.Size = UDim2.fromOffset(26, 26)
plusBadge.BackgroundColor3 = Color3.fromRGB(80, 200, 90)
plusBadge.ZIndex = morePearls.ZIndex
plusBadge.Parent = morePearls
do
	local k = UiTheme.KINDS.go
	UiTheme.Gloss(plusBadge, k[1], k[2])
	UiTheme.Outline(plusBadge, k[3], 2)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = plusBadge
	local plus = Instance.new("TextLabel")
	plus.BackgroundTransparency = 1
	plus.Size = UDim2.fromScale(1, 1)
	plus.Position = UDim2.fromOffset(0, -1)
	plus.Font = Enum.Font.GothamBlack
	plus.TextSize = 20
	plus.TextColor3 = UiTheme.TEXT
	plus.Text = "+"
	plus.ZIndex = plusBadge.ZIndex + 1
	plus.Parent = plusBadge
end
do -- a red dot on the + while today's chest is waiting
	local dot = Instance.new("Frame")
	dot.Name = "Ready"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, 0, 0, 0)
	dot.Size = UDim2.fromOffset(12, 12)
	dot.BackgroundColor3 = Color3.fromRGB(235, 50, 50)
	dot.ZIndex = morePearls.ZIndex + 3
	dot.Parent = plusBadge
	corner(dot, 6)
	UiTheme.Outline(dot, Color3.new(1, 1, 1), 2)
	local function show()
		dot.Visible = player:GetAttribute("ChestReady") == true
	end
	player:GetAttributeChangedSignal("ChestReady"):Connect(show)
	show()
end
local function refreshPearls()
	pearls.Text = tostring(tonumber(player:GetAttribute("Pearls")) or 0)
end
player:GetAttributeChangedSignal("Pearls"):Connect(refreshPearls)
refreshPearls()

-- Right side: big buttons in two columns (like the hits), each with a red count dot when something waits there.
local panels: { [string]: Frame } = {}
local function openOnly(name: string?)
	for n, p in panels do
		local show = n == name and not p.Visible
		p.Visible = show
	end
end
local buttons: { [string]: TextButton } = {}
local dots: { [string]: TextLabel } = {}
local rightBox = Instance.new("Frame") -- holds the buttons so the hide tab can slide them off the right edge
rightBox.Name = "RightButtons"
rightBox.BackgroundTransparency = 1
rightBox.Size = UDim2.fromScale(1, 1)
rightBox.Parent = gui
for i, b in { { "Quests", "📜" }, { "Badges", "🏅" }, { "Calendar", "🎄" }, { "Settings", "⚙️" } } do
	local btn = Instance.new("TextButton")
	btn.Name = b[1] .. "Button"
	btn.AnchorPoint = Vector2.new(1, 0.5)
	local col, row = (i - 1) % 2, (i - 1) // 2
	btn.Position = UDim2.new(1, -14 - (1 - col) * 92, 0.36, row * 96)
	btn.Size = UDim2.fromOffset(84, 84)
	btn.Text = ""
	btn.Parent = rightBox
	UiTheme.IconButton(btn) -- no box, no outline: the picture and its word
	local pic = text(btn, "", UDim2.fromScale(0.12, 0.04), UDim2.fromScale(0.76, 0.62))
	UiTheme.Word(pic)
	Icons.Put(pic, if b[1] == "Settings" then "Gear" else b[2], 0) -- a real picture with a dark outline
	UiTheme.Word(text(btn, b[1], UDim2.fromScale(0.04, 0.66), UDim2.fromScale(0.92, 0.3)))
	btn.Activated:Connect(function()
		if b[1] == "Calendar" then
			openOnly(nil)
			HudBus.Toggle("DailyLogin")
		else
			openOnly(b[1])
		end
	end)
	buttons[b[1]] = btn
	local dot = Instance.new("TextLabel")
	dot.Name = "Ready"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -4, 0, 4)
	dot.Size = UDim2.fromOffset(28, 28)
	dot.BackgroundColor3 = Color3.fromRGB(235, 50, 50)
	dot.Font = UiTheme.TITLE_FONT
	dot.TextSize = 18
	dot.TextColor3 = UiTheme.TEXT
	dot.Text = "1"
	dot.ZIndex = 5
	dot.Visible = false
	dot.Parent = btn
	corner(dot, 14)
	UiTheme.Outline(dot, Color3.new(1, 1, 1), 2)
	dots[b[1]] = dot
end
buttons.Calendar.Visible = true -- Daily Login / Gift Calendar on the right-side icon group
morePearls.Activated:Connect(function()
	openOnly("Diamonds") -- the Diamonds panel: daily chest + what they buy
end)
-- A small tab under the buttons slides them off the right edge and back; a red dot on it when something waits.
local setTabDot = UiTheme.HideTab(gui, { { rightBox, UDim2.fromOffset(220, 0) } }, 1, UDim2.new(1, -14, 0.36, 96 + 42 + 8), 64, ">", "<")
-- Phones (brother A 2026-12-10: "put lobby ui higher for mobile"): on a short screen the lower row sat on Roblox's
-- jump button, so the buttons start higher and stack closer; the hide tab follows them.
local function fitButtons()
	local cam = workspace.CurrentCamera
	local short = cam ~= nil and cam.ViewportSize.Y < 500
	-- phones: the grid starts at the very top (brother A 2026-12-10 "move up, it's all over the jump button") and the
	-- buttons shrink a bit
	local y, step = if short then 0 else 0.36, if short then 78 else 96
	local first = if short then 42 else 0
	for i, name in { "Quests", "Badges", "Calendar", "Settings" } do
		local col, row = (i - 1) % 2, (i - 1) // 2
		buttons[name].Size = if short then UDim2.fromOffset(74, 74) else UDim2.fromOffset(84, 84)
		buttons[name].Position = UDim2.new(1, -14 - (1 - col) * (if short then 80 else 92), y, first + row * step)
	end
	-- down in the corner on phones too (brother A 2026-12-10: "lower diamonds a lot more in bottom left corner"; it
	-- sat 116 px up to clear the thumbstick). The label lets touches through, so the stick still works around it.
	pearls.Position = UDim2.new(0, if short then 10 else 14, 1, if short then -10 else -14)
	-- the hide tab sat on the jump button; on a phone the buttons no longer cover anything, so it goes
	local tab = gui:FindFirstChild("HideTab")
	if tab and tab:IsA("GuiObject") then
		tab.Position = UDim2.new(1, -14, y, step + 42 + 8)
		tab.Visible = not short
	end
end
fitButtons()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitButtons)
end
local glow = dots.Quests

local function panel(name: string, icon: string, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.52)
	f.Size = UDim2.fromOffset(w, h)
	f.Visible = false
	f.Parent = gui
	UiTheme.Skin(gui, f, name, icon, function()
		f.Visible = false
	end)
	UiTheme.Story(f, "cork") -- the marina's notice board (UiTheme.Story)
	panels[name] = f
	return f
end

-- 💎 Diamonds panel (the + by the counter; boss 2026-12-13): two big cards, very few words. The daily chest (Ready! or
-- the time left; tap: a glowing trail to it, DailyChest.client "DailyChestGuide") and what Diamonds buy (Crew Jobs; tap:
-- the job picker, LobbyHud "JobPicker"). Room on the right for a Robux card later (the brothers' call, not built).
local diamondPanel = panel("Diamonds", "💎", 460, 290)
local function diamondCard(name: string, xs: number, color: Color3, icon: string): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.Position = UDim2.new(xs, 0, 0, 40)
	b.Size = UDim2.fromOffset(190, 220)
	b.BackgroundColor3 = color
	b.Text = ""
	b.Parent = diamondPanel
	corner(b, 18)
	UiTheme.Outline(b, UiTheme.INK, 3)
	UiTheme.Pressable(b)
	local pic = text(b, icon, UDim2.fromScale(0.12, 0.05), UDim2.fromScale(0.76, 0.52))
	pic.Font = Enum.Font.GothamBold
	pic.Name = "Pic"
	local word = text(b, "", UDim2.fromScale(0.05, 0.62), UDim2.fromScale(0.9, 0.3))
	word.Name = "Word"
	UiTheme.Word(word)
	return b, word
end
local chestCard, chestWord = diamondCard("DailyChest", 0.27, Color3.fromRGB(70, 195, 215), "🧰")
local jobsCard, jobsWord = diamondCard("Jobs", 0.73, Color3.fromRGB(255, 150, 60), "🎣")
jobsWord.Text = "Jobs"
do -- a little Diamond on each card: "Diamonds here"
	for _, card in { chestCard, jobsCard } do
		local g: GuiObject
		if HAS_DIAMOND_ICON then
			local img = Instance.new("ImageLabel")
			img.Image = DIAMOND_ICON
			img.ScaleType = Enum.ScaleType.Fit
			g = img
		else
			local t = Instance.new("TextLabel")
			t.Text = "💎"
			t.TextScaled = true
			g = t
		end
		g.BackgroundTransparency = 1
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.new(1, -16, 0, 16)
		g.Size = UDim2.fromOffset(54, 54)
		g.ZIndex = card.ZIndex + 3
		g.Parent = card
	end
end
local function refreshChestCard()
	if player:GetAttribute("ChestReady") == true then
		chestWord.Text = "Ready!"
		chestWord.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		local left = 86400 - (os.time() % 86400)
		local h = math.floor(left / 3600)
		chestWord.Text = if h >= 1 then `⏰ {h}h` else `⏰ {math.max(1, math.ceil(left / 60))}m`
		chestWord.TextColor3 = UiTheme.SOFT
	end
end
player:GetAttributeChangedSignal("ChestReady"):Connect(refreshChestCard)
diamondPanel:GetPropertyChangedSignal("Visible"):Connect(refreshChestCard)
refreshChestCard()
chestCard.Activated:Connect(function()
	diamondPanel.Visible = false
	HudBus.Toggle("DailyChestGuide")
end)
jobsCard.Activated:Connect(function()
	diamondPanel.Visible = false
	HudBus.Toggle("JobPicker")
end)

-- 📜 Quests: 3 rows, a bar each, Claim when done.
local questPanel = panel("Quests", "📜", 520, 330)
type Row = { frame: Frame, icon: TextLabel, label: TextLabel, bar: Frame, count: TextLabel, claim: TextButton }
local rows: { Row } = {}
for i = 1, Config.QUESTS_PER_DAY do
	local r = Instance.new("Frame")
	r.Position = UDim2.new(0, 16, 0, 36 + (i - 1) * 86)
	r.Size = UDim2.new(1, -32, 0, 76)
	r.Parent = questPanel
	UiTheme.Row(r)
	local icon = text(r, "", UDim2.fromScale(0.02, 0.1), UDim2.fromScale(0.13, 0.8))
	local label = text(r, "", UDim2.fromScale(0.16, 0.08), UDim2.fromScale(0.52, 0.42))
	label.TextXAlignment = Enum.TextXAlignment.Left
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.16, 0.58)
	back.Size = UDim2.fromScale(0.4, 0.26)
	back.BackgroundColor3 = Color3.fromRGB(31, 31, 37)
	back.Parent = r
	corner(back, 8)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(90, 220, 120)
	bar.Parent = back
	corner(bar, 8)
	local count = text(r, "", UDim2.fromScale(0.57, 0.52), UDim2.fromScale(0.12, 0.38), UiTheme.SOFT)
	local claim = Instance.new("TextButton")
	claim.AnchorPoint = Vector2.new(1, 0.5)
	claim.Position = UDim2.new(1, -8, 0.5, 0)
	claim.Size = UDim2.fromScale(0.28, 0.72)
	claim.TextScaled = true
	claim.Parent = r
	UiTheme.Button(claim, "off")
	table.insert(rows, { frame = r, icon = icon, label = label, bar = bar, count = count, claim = claim })
end
local questNote = text(questPanel, "New quests every day!", UDim2.new(0, 16, 1, -36), UDim2.new(1, -32, 0, 26), UiTheme.SOFT)
questNote.Font = Enum.Font.GothamBold

-- 🏅 Medallion Badges Book: Crew-matched weathered-wood coastal modal with ocean-blue banner, recessed wood tray,
-- crisp white/gold-bordered medallion cards with outlined Icons.Put stickers, and chunky SHOW OFF nameplate pin.
local badgePanel = panel("Badges", "🏅", 700, 480)
UiTheme.Story(badgePanel, "wood")
local _, _, badgeChip = UiTheme.CrewBanner(badgePanel, "SUNNY BAY MEDALLIONS", "0 / 0")
local CREAM_CARD = Color3.fromRGB(255, 248, 230)
local TRAY_WOOD = Color3.fromRGB(90, 56, 30)
local INK_DARK = Color3.fromRGB(48, 28, 14)
local selectedBadgeTab = Config.BADGE_GROUPS[1].Id
local selectedBadgeId = Config.BADGES[1].Id

local side = Instance.new("Frame")
side.Position = UDim2.new(0, 18, 0, 82)
side.Size = UDim2.new(0, 174, 1, -98)
side.BackgroundColor3 = TRAY_WOOD
side.BackgroundTransparency = 0.25
side.ZIndex = 2
side.Parent = badgePanel
corner(side, 14)
UiTheme.Outline(side, Color3.fromRGB(255, 226, 160), 2)

local badgeCount = badgeChip or text(side, "0 / 0", UDim2.new(0, 8, 0, 8), UDim2.new(1, -16, 0, 26))
local countBack = Instance.new("Frame")
countBack.Position = UDim2.new(0, 12, 0, 12)
countBack.Size = UDim2.new(1, -24, 0, 14)
countBack.BackgroundColor3 = UiTheme.WOOD_INK
countBack.ZIndex = 3
countBack.Parent = side
corner(countBack, 7)
local countBar = Instance.new("Frame")
countBar.Size = UDim2.fromScale(0, 1)
countBar.BackgroundColor3 = Color3.fromRGB(255, 205, 70)
countBar.ZIndex = 4
countBar.Parent = countBack
corner(countBar, 7)

local tabButtons: { [string]: TextButton } = {}
for gi, g in Config.BADGE_GROUPS do
	local tb = Instance.new("TextButton")
	tb.Name = "Tab_" .. g.Id
	tb.Position = UDim2.new(0, 10, 0, 38 + (gi - 1) * 48)
	tb.Size = UDim2.new(1, -20, 0, 40)
	tb.TextScaled = true
	tb.Text = g.Title
	tb.ZIndex = 3
	tb.Parent = side
	UiTheme.Chunky(tb, if gi == 1 then "main" else "info")
	tabButtons[g.Id] = tb
end

-- SHOW OFF button at bottom of left sidebar: pins selected earned badge onto player's overhead lobby nameplate
local showOffBtn = Instance.new("TextButton")
showOffBtn.Name = "ShowOff"
showOffBtn.AnchorPoint = Vector2.new(0.5, 1)
showOffBtn.Position = UDim2.new(0.5, 0, 1, -10)
showOffBtn.Size = UDim2.new(1, -20, 0, 46)
showOffBtn.TextScaled = true
showOffBtn.Text = "SHOW OFF"
showOffBtn.ZIndex = 3
showOffBtn.Parent = side
UiTheme.Chunky(showOffBtn, "go")

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.new(0, 202, 0, 82)
list.Size = UDim2.new(1, -220, 1, -98)
list.BackgroundColor3 = TRAY_WOOD
list.BackgroundTransparency = 0.28
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = Color3.fromRGB(255, 212, 74)
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ZIndex = 2
list.Parent = badgePanel
corner(list, 14)
UiTheme.Outline(list, Color3.fromRGB(255, 226, 160), 2)
local lpad = Instance.new("UIPadding")
lpad.PaddingLeft, lpad.PaddingRight, lpad.PaddingTop, lpad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10)
lpad.Parent = list
local gl = Instance.new("UIGridLayout")
gl.CellSize = UDim2.new(0.333, -8, 0, 158)
gl.CellPadding = UDim2.fromOffset(8, 8)
gl.SortOrder = Enum.SortOrder.LayoutOrder
gl.Parent = list

local badgeCells: { [string]: TextButton } = {}
local function refreshBadgeSelection()
	local got = state ~= nil and state.Badges[selectedBadgeId] == true
	local pinned = player:GetAttribute("PinnedBadge") == selectedBadgeId
	for id, cell in badgeCells do
		local st = cell:FindFirstChild("SelStroke") :: UIStroke?
		if st then
			st.Color = if id == selectedBadgeId then Color3.fromRGB(255, 208, 64) else UiTheme.WOOD_INK
			st.Thickness = if id == selectedBadgeId then 4 else 3
		end
	end
	if not got then
		showOffBtn.Text = "LOCKED"
		UiTheme.Chunky(showOffBtn, "off")
	elseif pinned then
		showOffBtn.Text = "PINNED"
		UiTheme.Chunky(showOffBtn, "main")
	else
		showOffBtn.Text = "SHOW OFF"
		UiTheme.Chunky(showOffBtn, "go")
	end
end

local function selectBadgeTab(groupId: string)
	selectedBadgeTab = groupId
	for id, tb in tabButtons do
		UiTheme.Chunky(tb, if id == groupId then "main" else "info")
	end
	for _, b in Config.BADGES do
		local cell = badgeCells[b.Id]
		if cell then
			cell.Visible = b.Group == groupId
		end
	end
end

for i, b in Config.BADGES do
	local cell = Instance.new("TextButton")
	cell.Name = b.Id
	cell.LayoutOrder = i
	cell.BackgroundColor3 = CREAM_CARD
	cell.Text = ""
	cell.AutoButtonColor = false
	cell.ZIndex = 3
	cell.Parent = list
	corner(cell, 12)
	UiTheme.Pressable(cell)
	local selStroke = Instance.new("UIStroke")
	selStroke.Name = "SelStroke"
	selStroke.Color = UiTheme.WOOD_INK
	selStroke.Thickness = 3
	selStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	selStroke.Parent = cell

	local medal = Instance.new("Frame")
	medal.Name = "Medal"
	medal.AnchorPoint = Vector2.new(0.5, 0)
	medal.Position = UDim2.new(0.5, 0, 0, 8)
	medal.Size = UDim2.fromOffset(72, 72)
	medal.BackgroundColor3 = Color3.fromRGB(96, 128, 152)
	medal.ZIndex = 4
	medal.Parent = cell
	corner(medal, 36)
	UiTheme.Outline(medal, UiTheme.WOOD_INK, 3.5)
	local icon = text(medal, "", UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.76, 0.76))
	icon.Name = "Icon"
	icon.ZIndex = 5
	Icons.Put(icon, b.Icon, 0)
	local dotsLbl = text(cell, string.rep("★", b.Stars) .. string.rep("☆", math.max(0, 5 - b.Stars)), UDim2.new(0, 4, 0, 84), UDim2.new(1, -8, 0, 16), Color3.fromRGB(214, 142, 18))
	dotsLbl.Name = "Dots"
	dotsLbl.ZIndex = 4
	dotsLbl.TextStrokeTransparency = 1
	local title = text(cell, b.Title, UDim2.new(0, 4, 0, 102), UDim2.new(1, -8, 0, 22), INK_DARK)
	title.Name = "Title"
	title.ZIndex = 4
	title.TextStrokeTransparency = 1
	local how = text(cell, b.Text, UDim2.new(0, 6, 0, 124), UDim2.new(1, -12, 0, 26), Color3.fromRGB(82, 58, 36))
	how.Name = "How"
	how.Font = Enum.Font.GothamBold
	how.TextWrapped = true
	how.ZIndex = 4
	how.TextStrokeTransparency = 1
	cell.Activated:Connect(function()
		selectedBadgeId = b.Id
		refreshBadgeSelection()
	end)
	badgeCells[b.Id] = cell
end

for id, tb in tabButtons do
	tb.Activated:Connect(function()
		selectBadgeTab(id)
	end)
end
showOffBtn.Activated:Connect(function()
	if not state or state.Badges[selectedBadgeId] ~= true then
		return
	end
	local pinned = player:GetAttribute("PinnedBadge") == selectedBadgeId
	remote:FireServer("PinBadge", if pinned then "" else selectedBadgeId)
end)
player:GetAttributeChangedSignal("PinnedBadge"):Connect(refreshBadgeSelection)
selectBadgeTab(selectedBadgeTab)
HudBus.Register("Badges", function()
	openOnly("Badges")
	refreshBadgeSelection()
end)
HudBus.Register("Quests", function()
	openOnly("Quests")
end)

-- 🎄 Christmas calendar (December): 24 doors; the next one glows OPEN once a day (ProgressService "Advent").
local calPanel = panel("Calendar", "🎄", 640, 380)
UiTheme.Wood(calPanel)
local doorsFrame = Instance.new("Frame")
doorsFrame.Position = UDim2.new(0, 16, 0, 36)
doorsFrame.Size = UDim2.new(1, -32, 1, -96)
doorsFrame.BackgroundColor3 = UiTheme.WOOD_INK
doorsFrame.Parent = calPanel
corner(doorsFrame, 12)
local dgl = Instance.new("UIGridLayout")
dgl.CellSize = UDim2.new(0.125, -6, 0.333, -6)
dgl.CellPadding = UDim2.fromOffset(6, 6)
dgl.SortOrder = Enum.SortOrder.LayoutOrder
dgl.Parent = doorsFrame
local dpad = Instance.new("UIPadding")
dpad.PaddingLeft, dpad.PaddingTop, dpad.PaddingRight, dpad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 2), UDim.new(0, 2)
dpad.Parent = doorsFrame
local doors: { TextButton } = {}
for d = 1, #Config.ADVENT.Tickets do
	local door = Instance.new("TextButton")
	door.Name = `Door{d}`
	door.LayoutOrder = d
	door.Text = ""
	door.AutoButtonColor = false
	door.BackgroundColor3 = if d == #Config.ADVENT.Tickets then Color3.fromRGB(215, 50, 60) else Color3.fromRGB(230, 240, 250)
	door.Parent = doorsFrame
	corner(door, 8)
	UiTheme.Outline(door, UiTheme.WOOD_INK, 3)
	local num = text(door, tostring(d), UDim2.fromScale(0.1, 0.06), UDim2.fromScale(0.8, 0.5), Color3.fromRGB(255, 205, 70))
	num.Name = "Num"
	num.TextStrokeTransparency = 0
	local sub = text(door, "", UDim2.fromScale(0.05, 0.58), UDim2.fromScale(0.9, 0.36))
	sub.Name = "Sub"
	sub.TextStrokeTransparency = 0.3
	door.Activated:Connect(function()
		remote:FireServer("Advent")
	end)
	doors[d] = door
end
local calNote = text(calPanel, "Come back every day!", UDim2.new(0, 16, 1, -52), UDim2.new(1, -32, 0, 34), Color3.fromRGB(255, 240, 210))
calNote.Name = "Note"

-- ⚙️ Settings: music, sounds, a code box, 🎥 first / third person (CameraView.client), and the 🎮 Controls screen (the only way to it: brother A 2026-12-11
-- "controls are only in settings").
local setPanel = panel("Settings", "⚙️", 430, 512)
local toggles: { [string]: TextButton } = {}
for i, name in { "Music", "Sounds" } do
	local r = Instance.new("Frame")
	r.Position = UDim2.new(0, 16, 0, 32 + (i - 1) * 60)
	r.Size = UDim2.new(1, -32, 0, 52)
	r.Parent = setPanel
	UiTheme.Row(r)
	local l = text(r, if name == "Music" then "🎵 Music" else "🔊 Sounds", UDim2.fromScale(0.04, 0.15), UDim2.fromScale(0.5, 0.7))
	l.TextXAlignment = Enum.TextXAlignment.Left
	local t = Instance.new("TextButton")
	t.AnchorPoint = Vector2.new(1, 0.5)
	t.Position = UDim2.new(1, -8, 0.5, 0)
	t.Size = UDim2.fromScale(0.3, 0.76)
	t.TextScaled = true
	t.Parent = r
	UiTheme.Button(t, "go")
	t.Activated:Connect(function()
		local on = player:GetAttribute("Set" .. name) ~= false
		remote:FireServer("Setting", name, not on)
	end)
	toggles[name] = t
end
local codeRow = Instance.new("Frame")
codeRow.Position = UDim2.new(0, 16, 0, 152)
codeRow.Size = UDim2.new(1, -32, 0, 52)
codeRow.Parent = setPanel
UiTheme.Row(codeRow)
local box = Instance.new("TextBox")
box.Position = UDim2.fromScale(0.03, 0.14)
box.Size = UDim2.fromScale(0.6, 0.72)
box.BackgroundColor3 = Color3.fromRGB(240, 245, 250)
box.Font = UiTheme.TITLE_FONT
box.TextScaled = true
box.TextColor3 = Color3.fromRGB(43, 43, 49)
box.PlaceholderText = "Code"
box.Text = ""
box.ClearTextOnFocus = false
box.Parent = codeRow
corner(box, 10)
local redeem = Instance.new("TextButton")
redeem.AnchorPoint = Vector2.new(1, 0.5)
redeem.Position = UDim2.new(1, -8, 0.5, 0)
redeem.Size = UDim2.fromScale(0.32, 0.76)
redeem.TextScaled = true
redeem.Text = "Use"
redeem.Parent = codeRow
UiTheme.Button(redeem, "go")
-- 🎥 Camera: one button that flips between "3rd person" (the default) and "1st person"; saved (ProgressService).
local viewRow = Instance.new("Frame")
viewRow.Position = UDim2.new(0, 16, 0, 212)
viewRow.Size = UDim2.new(1, -32, 0, 52)
viewRow.Parent = setPanel
UiTheme.Row(viewRow)
local viewWord = text(viewRow, "🎥 Camera", UDim2.fromScale(0.04, 0.15), UDim2.fromScale(0.45, 0.7))
viewWord.TextXAlignment = Enum.TextXAlignment.Left
local viewButton = Instance.new("TextButton")
viewButton.AnchorPoint = Vector2.new(1, 0.5)
viewButton.Position = UDim2.new(1, -8, 0.5, 0)
viewButton.Size = UDim2.fromScale(0.45, 0.76)
viewButton.TextScaled = true
viewButton.Parent = viewRow
UiTheme.Button(viewButton, "go")
viewButton.Activated:Connect(function()
	local first = player:GetAttribute("SetFirstPerson") ~= true
	player:SetAttribute("SetFirstPerson", first) -- change it now; the server saves it and sets the same value
	remote:FireServer("Setting", "FirstPerson", first)
end)
local controlsRow = Instance.new("Frame")
controlsRow.Position = UDim2.new(0, 16, 0, 272)
controlsRow.Size = UDim2.new(1, -32, 0, 52)
controlsRow.Parent = setPanel
UiTheme.Row(controlsRow)
local controlsWord = text(controlsRow, "🎮 Controls", UDim2.fromScale(0.04, 0.15), UDim2.fromScale(0.5, 0.7))
controlsWord.TextXAlignment = Enum.TextXAlignment.Left
local controlsOpen = Instance.new("TextButton")
controlsOpen.AnchorPoint = Vector2.new(1, 0.5)
controlsOpen.Position = UDim2.new(1, -8, 0.5, 0)
controlsOpen.Size = UDim2.fromScale(0.3, 0.76)
controlsOpen.TextScaled = true
controlsOpen.Text = "Open"
controlsOpen.Parent = controlsRow
UiTheme.Button(controlsOpen, "go")
controlsOpen.Activated:Connect(function()
	setPanel.Visible = false -- the Controls screen sits under the lobby panels
	HudBus.Toggle("Controls")
end)
-- 🗣️ Story voice: three picture buttons (girl / boy / kid). Your pick picks the story words and voices and is saved;
-- tap it again to go back to automatic (StoryVoiceService guesses from your avatar; the guess is never shown).
local voiceRow = Instance.new("Frame")
voiceRow.Position = UDim2.new(0, 16, 0, 332)
voiceRow.Size = UDim2.new(1, -32, 0, 52)
voiceRow.Parent = setPanel
UiTheme.Row(voiceRow)
local voiceWord = text(voiceRow, "🗣️ Voice", UDim2.fromScale(0.04, 0.15), UDim2.fromScale(0.34, 0.7))
voiceWord.TextXAlignment = Enum.TextXAlignment.Left
local voiceButtons: { [string]: TextButton } = {}
for i, pick in { { "F", "👧" }, { "M", "👦" }, { "N", "🧒" } } do
	local b = Instance.new("TextButton")
	b.Name = "Voice" .. pick[1]
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -8 - (3 - i) * 60, 0.5, 0)
	b.Size = UDim2.new(0, 52, 0.8, 0)
	b.TextScaled = true
	b.Text = pick[2]
	b.Parent = voiceRow
	UiTheme.Button(b, "off")
	b.Activated:Connect(function()
		local now = player:GetAttribute("SetStoryVoice")
		local want = if now == pick[1] then "" else pick[1]
		player:SetAttribute("SetStoryVoice", want) -- shows now; the server saves it and sets the same value
		remote:FireServer("Setting", "StoryVoice", want)
	end)
	voiceButtons[pick[1]] = b
end
-- 🎬 Scenes: ON = when you go down or get up you see yourself from outside for a moment (first-person players too);
-- OFF = you stay in first person (boss 2026-12-13). Same ON / OFF button as Music and Sounds; saved (ProgressService).
do
	local r = Instance.new("Frame")
	r.Position = UDim2.new(0, 16, 0, 392)
	r.Size = UDim2.new(1, -32, 0, 52)
	r.Parent = setPanel
	UiTheme.Row(r)
	local l = text(r, "🎬 Scenes", UDim2.fromScale(0.04, 0.15), UDim2.fromScale(0.5, 0.7))
	l.TextXAlignment = Enum.TextXAlignment.Left
	local t = Instance.new("TextButton")
	t.Name = "Scenes"
	t.AnchorPoint = Vector2.new(1, 0.5)
	t.Position = UDim2.new(1, -8, 0.5, 0)
	t.Size = UDim2.fromScale(0.3, 0.76)
	t.TextScaled = true
	t.Parent = r
	UiTheme.Button(t, "go")
	t.Activated:Connect(function()
		local on = player:GetAttribute("SetScenes") ~= false
		player:SetAttribute("SetScenes", not on) -- now; the server saves it and sets the same value
		remote:FireServer("Setting", "Scenes", not on)
	end)
	toggles.Scenes = t
end
-- At sea the lobby screen is off, so the ⚙️ HUD button shows the same panel on a screen of its own.
local seaGui = Instance.new("ScreenGui")
seaGui.Name = "SettingsAtSea"
seaGui.ResetOnSpawn = false
seaGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
seaGui.DisplayOrder = 10
seaGui.Parent = playerGui
HudBus.Register("Settings", function()
	if setPanel.Visible then
		setPanel.Visible = false
		return
	end
	if gui.Enabled then
		openOnly("Settings")
	else
		setPanel.Parent = seaGui
		setPanel.Visible = true
	end
end)
local codeSays = text(setPanel, "", UDim2.new(0, 16, 1, -44), UDim2.new(1, -32, 0, 28), UiTheme.SOFT)
redeem.Activated:Connect(function()
	if #box.Text > 0 then
		remote:FireServer("Code", box.Text)
	end
end)

-- Settings take effect everywhere (not only on the Dock).
local function applySettings()
	local music = player:GetAttribute("SetMusic") ~= false
	local sounds = player:GetAttribute("SetSounds") ~= false
	for _, g in { "Music", "Story" } do
		Audio.Group(g).Volume = if music then Config.AUDIO_GROUPS[g] or 1 else 0
	end
	for _, g in { "Ambience", "Sfx", "Voice" } do
		Audio.Group(g).Volume = if sounds then Config.AUDIO_GROUPS[g] or 1 else 0
	end
	for name, t in toggles do
		local on = player:GetAttribute("Set" .. name) ~= false
		t.Text = if on then "ON" else "OFF"
		UiTheme.Button(t, if on then "go" else "off")
	end
	viewButton.Text = if player:GetAttribute("SetFirstPerson") == true then "1st person" else "3rd person"
	local pick = player:GetAttribute("SetStoryVoice")
	for key, b in voiceButtons do
		UiTheme.Button(b, if pick == key then "go" else "off")
	end
end
player:GetAttributeChangedSignal("SetFirstPerson"):Connect(applySettings)
player:GetAttributeChangedSignal("SetMusic"):Connect(applySettings)
player:GetAttributeChangedSignal("SetSounds"):Connect(applySettings)
player:GetAttributeChangedSignal("SetStoryVoice"):Connect(applySettings)
player:GetAttributeChangedSignal("SetScenes"):Connect(applySettings)
applySettings()

-- The boards in the world that differ per player.
local function setText(board: Instance, name: string, t: string)
	local l = board:FindFirstChild(name, true)
	if l and l:IsA("TextLabel") then
		l.Text = t
	end
end

-- The note under the doors: "Tap the green door!" or a countdown to the next door (UTC midnight), like the hits.
local calReady = false
local function updateCalNote()
	if calReady then
		calNote.Text = "Tap the green door!"
		return
	end
	local t = os.date("!*t")
	local left = 86400 - (t.hour * 3600 + t.min * 60 + t.sec)
	calNote.Text = `🔒 Next door in {left // 3600}h {(left % 3600) // 60}m`
end
task.spawn(function()
	while true do
		task.wait(20)
		if calPanel.Visible then
			updateCalNote()
		end
	end
end)

local function refresh()
	local s = state
	if not s then
		return
	end
	-- Quests panel + board
	local ready = 0
	for i, row in rows do
		local q = s.Quests[i]
		row.frame.Visible = q ~= nil
		if q then
			local done = q.Have >= q.Goal
			row.icon.Text = q.Icon
			row.label.Text = q.Text
			row.count.Text = `{q.Have}/{q.Goal}`
			row.bar.Size = UDim2.fromScale(q.Have / math.max(q.Goal, 1), 1)
			if q.Claimed then
				row.claim.Text = "✓ Done"
				UiTheme.Button(row.claim, "off")
			elseif done then
				row.claim.Text = `Get 💎{q.Pearls}`
				UiTheme.Button(row.claim, "go")
				ready += 1
			else
				row.claim.Text = `💎{q.Pearls}`
				UiTheme.Button(row.claim, "off")
			end
		end
	end
	glow.Visible = ready > 0
	glow.Text = tostring(ready)
	for _, board in CollectionService:GetTagged("LobbyQuests") do
		for i = 1, Config.QUESTS_PER_DAY do
			local q = s.Quests[i]
			local txt = if q then `{q.Icon} {q.Text}  ({q.Have}/{q.Goal})  +{q.Pearls} 💎{if q.Claimed then " ✓" else ""}` else ""
			setText(board, `Quest{i}`, txt)
			setText(board, `Line{i}`, txt)
			local fill = board:FindFirstChild(`Fill{i}`, true)
			if fill and fill:IsA("Frame") and q then
				fill.Size = UDim2.fromScale(math.clamp(q.Have / math.max(q.Goal, 1), 0, 1), 1)
			end
		end
	end
	-- Badges panel + board
	for _, b in Config.BADGES do
		local got = s.Badges[b.Id] == true
		local cell = badgeCells[b.Id]
		if cell then
			local medal = cell:FindFirstChild("Medal") :: Frame
			medal.BackgroundColor3 = if got then Color3.fromRGB(255, 196, 70) else Color3.fromRGB(112, 98, 82)
			local icon = medal:FindFirstChild("Icon") :: TextLabel?
			if icon then
				icon.TextTransparency = if got then 0 else 0.55
			end
		end
		for _, board in CollectionService:GetTagged("LobbyBadges") do
			local l = board:FindFirstChild(b.Id, true)
			if l and l:IsA("TextLabel") then
				l.TextTransparency = if got then 0 else 0.75
				l.BackgroundColor3 = if got then Color3.fromRGB(70, 140, 90) else Color3.fromRGB(40, 20, 50)
			end
		end
	end
	refreshBadgeSelection()
	local nGot, nAll = 0, #Config.BADGES
	for _, b in Config.BADGES do
		if s.Badges[b.Id] then
			nGot += 1
		end
	end
	badgeCount.Text = `{nGot} / {nAll}`
	countBar.Size = UDim2.fromScale(nGot / math.max(nAll, 1), 1)
	-- Daily Login / Gift Calendar indicator on the right-side Calendar button
	local adv = (s :: any).Advent
	local nextGiftAt = tonumber(player:GetAttribute("DailyGiftNextAt")) or 0
	local dailyReady = nextGiftAt <= os.time()
	buttons.Calendar.Visible = true
	dots.Calendar.Visible = dailyReady or (adv ~= nil and adv.Ready == true)
	dots.Calendar.Text = if dailyReady then "!" else "1"
	setTabDot(glow.Visible or dots.Calendar.Visible)
	if adv then
		for d, door in doors do
			local opened = d <= adv.Opened
			local isNext = d == adv.Opened + 1 and adv.Ready
			local num = door:FindFirstChild("Num") :: TextLabel
			local sub = door:FindFirstChild("Sub") :: TextLabel
			num.Text = tostring(d)
			if opened then
				door.BackgroundColor3 = Color3.fromRGB(90, 70, 50)
				sub.Text = `💎{Config.ADVENT.Tickets[d]}`
				num.TextTransparency = 0.5
			elseif isNext then
				door.BackgroundColor3 = Color3.fromRGB(80, 200, 90)
				sub.Text = "OPEN"
				num.TextTransparency = 0
			else
				-- locked (like the hits' calendars): a padlock, the big last door shows its gift
				door.BackgroundColor3 = if d == #Config.ADVENT.Tickets then Color3.fromRGB(190, 45, 55) else Color3.fromRGB(150, 40, 48)
				sub.Text = if d == #Config.ADVENT.Tickets then "🎁" else "🔒"
				num.TextTransparency = 0.25
			end
		end
		calReady = adv.Ready == true
		updateCalNote()
	end
	-- Your stats board
	local st = s.Stats
	for _, board in CollectionService:GetTagged("LobbyMyStats") do
		setText(board, "Line1", `📅 Best day: {st.BestDay or 0}`)
		setText(board, "Line2", `👑 Wins: {st.Wins or 0}`)
		setText(board, "Line3", `🐟 Fish caught: {st.Fish or 0}`)
		setText(board, "Line4", `👾 Monsters beaten: {st.Monsters or 0}`)
		setText(board, "Line5", `🌙 Nights survived: {st.Nights or 0}`)
		setText(board, "Line6", `🏅 Badges: {st.Badges or 0}/{#Config.BADGES}`)
	end
end

for i, row in rows do
	row.claim.Activated:Connect(function()
		local q = state and state.Quests[i]
		if q and q.Have >= q.Goal and not q.Claimed then
			remote:FireServer("Claim", q.Id)
		end
	end)
end

-- "New badge!" toast (works in the game too).
local toastGui = Instance.new("ScreenGui")
toastGui.Name = "BadgeToast"
toastGui.ResetOnSpawn = false
toastGui.DisplayOrder = 30
toastGui.Parent = playerGui
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, -80)
toast.Size = UDim2.fromOffset(380, 60)
toast.BackgroundColor3 = Color3.fromRGB(120, 70, 170)
toast.Font = UiTheme.TITLE_FONT
toast.TextSize = 28
toast.TextColor3 = UiTheme.TEXT
toast.Text = ""
toast.Visible = false
toast.Parent = toastGui
corner(toast, 18)
UiTheme.Outline(toast, UiTheme.EDGE, 3)
UiTheme.Text(toast, 28)
local function showBadge(id: string)
	for _, b in Config.BADGES do
		if b.Id == id then
			toast.Text = `🏅 New badge! {b.Icon} {b.Title}`
			toast.Visible = true
			TweenService:Create(toast, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 90) }):Play()
			Audio.Play("Coin", nil, 1.3)
			task.delay(3.5, function()
				local t = TweenService:Create(toast, TweenInfo.new(0.4), { Position = UDim2.new(0.5, 0, 0, -80) })
				t.Completed:Once(function()
					toast.Visible = false
				end)
				t:Play()
			end)
		end
	end
end

remote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if kind == "State" and typeof(a) == "table" then
		-- a quest just claimed: a coin sound
		local before = state
		if before then
			for i, q in (a :: State).Quests do
				local old = before.Quests[i]
				if q.Claimed and old and old.Id == q.Id and not old.Claimed then
					Audio.Play("Coin")
				end
			end
		end
		state = a :: State
		refresh()
	elseif kind == "Badge" and typeof(a) == "string" then
		showBadge(a)
	elseif kind == "Advent" and typeof(b) == "number" then
		Audio.Play("Chest")
		Audio.Play("Coin", nil, 1.2)
		toast.Text = `🎄 Door {a}: +{b} 💎`
		toast.Visible = true
		TweenService:Create(toast, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 90) }):Play()
		task.delay(2.5, function()
			local t = TweenService:Create(toast, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -80) })
			t.Completed:Once(function()
				toast.Visible = false
			end)
			t:Play()
		end)
	elseif kind == "Code" then
		codeSays.Text = if a == true then `🎉 +{b} 💎!` else `❌ {tostring(b)}`
		if a == true then
			box.Text = ""
		end
	end
end)

local function syncLobbyChrome()
	local inLobby = player:GetAttribute("InLobby") == true
	local panelOpen = player:GetAttribute("PanelOpen") == true
	rightBox.Visible = inLobby and not panelOpen
	local tab = gui:FindFirstChild("HideTab")
	if tab and tab:IsA("GuiObject") then
		local cam = workspace.CurrentCamera
		local short = cam ~= nil and cam.ViewportSize.Y < 500
		tab.Visible = inLobby and not panelOpen and not short
	end
end

local function onLobby()
	local inLobby = player:GetAttribute("InLobby") == true
	gui.Enabled = inLobby
	syncLobbyChrome()
	if inLobby then
		setPanel.Parent = gui -- back on the lobby screen
	else
		-- Leaving the lobby: close lobby panels only (never clobber at-sea panels on PanelOpen changes!)
		openOnly(nil)
		for _, p in panels do
			p.Visible = false
		end
		setPanel.Parent = seaGui
	end
end
player:GetAttributeChangedSignal("InLobby"):Connect(onLobby)
player:GetAttributeChangedSignal("PanelOpen"):Connect(syncLobbyChrome)
-- Stepping into a dome closes any open panel (the countdown card shows instead).
player:GetAttributeChangedSignal("LobbyBoat"):Connect(function()
	if player:GetAttribute("LobbyBoat") ~= nil then
		openOnly(nil)
	end
end)
onLobby()
-- Boards stream in after the world is built: fill them when they appear.
for _, tag in { "LobbyQuests", "LobbyBadges", "LobbyMyStats" } do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function()
		task.defer(refresh)
	end)
end
local function hookQuestPrompt(p: Instance)
	if p:IsA("ProximityPrompt") then
		p.Triggered:Connect(function()
			openOnly("Quests")
		end)
	end
end
for _, p in CollectionService:GetTagged("LobbyQuestsPrompt") do
	hookQuestPrompt(p)
end
CollectionService:GetInstanceAddedSignal("LobbyQuestsPrompt"):Connect(hookQuestPrompt)
task.spawn(function()
	remote:FireServer("Hello")
	task.wait(5)
	remote:FireServer("Hello") -- in case the save loaded after the first ask
end)
