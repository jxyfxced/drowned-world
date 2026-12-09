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

-- Tickets, bottom-left (like the hits' gem counter). Boardwalk arcade prize tickets washed up all over the flooded town
-- (brother A 2026-12-09: not Pearls, something that makes sense in a flooded city). Saved under the old name "Pearls".
local pearls = Instance.new("TextLabel")
pearls.Name = "Pearls"
pearls.AnchorPoint = Vector2.new(0, 1)
pearls.Position = UDim2.new(0, 14, 1, -14)
pearls.Size = UDim2.fromOffset(150, 50)
pearls.BackgroundColor3 = Color3.fromRGB(120, 80, 170)
pearls.Font = UiTheme.TITLE_FONT
pearls.TextSize = 28
pearls.TextColor3 = UiTheme.TEXT
pearls.Text = "🎟️ 0"
pearls.Parent = gui
corner(pearls, 16)
UiTheme.Outline(pearls, UiTheme.INK, 3)
UiTheme.Text(pearls, 28)
local function refreshPearls()
	pearls.Text = `🎟️ {tonumber(player:GetAttribute("Pearls")) or 0}` -- shown as Tickets (saved as "Pearls")
end
player:GetAttributeChangedSignal("Pearls"):Connect(refreshPearls)
refreshPearls()

-- Right side: three big square buttons.
local panels: { [string]: Frame } = {}
local function openOnly(name: string?)
	for n, p in panels do
		p.Visible = n == name and not p.Visible
	end
end
local buttons: { [string]: TextButton } = {}
for i, b in { { "Quests", "📜" }, { "Badges", "🏅" }, { "Settings", "⚙️" } } do
	local btn = Instance.new("TextButton")
	btn.Name = b[1] .. "Button"
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -14, 0.3, (i - 1) * 74)
	btn.Size = UDim2.fromOffset(66, 66)
	btn.Text = ""
	btn.Parent = gui
	UiTheme.Button(btn, "plain")
	text(btn, b[2], UDim2.fromScale(0.12, 0.04), UDim2.fromScale(0.76, 0.62))
	text(btn, b[1], UDim2.fromScale(0.04, 0.66), UDim2.fromScale(0.92, 0.3))
	btn.Activated:Connect(function()
		openOnly(b[1])
	end)
	buttons[b[1]] = btn
end
-- The Quests button glows when a quest is ready to claim.
local glow = Instance.new("TextLabel")
glow.Name = "Ready"
glow.AnchorPoint = Vector2.new(0.5, 0.5)
glow.Position = UDim2.new(0, 6, 0, 6)
glow.Size = UDim2.fromOffset(26, 26)
glow.BackgroundColor3 = Color3.fromRGB(235, 60, 60)
glow.Font = UiTheme.TITLE_FONT
glow.TextSize = 18
glow.TextColor3 = UiTheme.TEXT
glow.Text = "!"
glow.ZIndex = 5
glow.Visible = false
glow.Parent = buttons.Quests
corner(glow, 13)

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
	panels[name] = f
	return f
end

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
	back.BackgroundColor3 = Color3.fromRGB(16, 30, 48)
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

-- 🏅 Badges: a grid, grey until earned.
local badgePanel = panel("Badges", "🏅", 560, 400)
local grid = Instance.new("Frame")
grid.BackgroundTransparency = 1
grid.Position = UDim2.new(0, 16, 0, 34)
grid.Size = UDim2.new(1, -32, 1, -50)
grid.Parent = badgePanel
local gl = Instance.new("UIGridLayout")
gl.CellSize = UDim2.new(0.25, -8, 0.333, -8)
gl.CellPadding = UDim2.fromOffset(8, 8)
gl.SortOrder = Enum.SortOrder.LayoutOrder
gl.Parent = grid
local badgeCells: { [string]: Frame } = {}
for i, b in Config.BADGES do
	local cell = Instance.new("Frame")
	cell.Name = b.Id
	cell.LayoutOrder = i
	cell.Parent = grid
	UiTheme.Row(cell)
	local icon = text(cell, b.Icon, UDim2.fromScale(0.2, 0.03), UDim2.fromScale(0.6, 0.31))
	icon.Name = "Icon"
	-- How hard, 1..5 stars (99 Nights' badge stars).
	local stars = text(cell, string.rep("★", b.Stars) .. string.rep("☆", 5 - b.Stars), UDim2.fromScale(0.02, 0.33), UDim2.fromScale(0.96, 0.21), Color3.fromRGB(255, 205, 60))
	stars.Name = "Stars"
	stars.Font = Enum.Font.GothamBlack
	local title = text(cell, b.Title, UDim2.fromScale(0.05, 0.54), UDim2.fromScale(0.9, 0.22))
	title.Name = "Title"
	local how = text(cell, b.Text, UDim2.fromScale(0.05, 0.76), UDim2.fromScale(0.9, 0.2), UiTheme.SOFT)
	how.Name = "How"
	how.Font = Enum.Font.GothamBold
	badgeCells[b.Id] = cell
end

-- ⚙️ Settings: music, sounds, a code box.
local setPanel = panel("Settings", "⚙️", 460, 300)
local toggles: { [string]: TextButton } = {}
for i, name in { "Music", "Sounds" } do
	local r = Instance.new("Frame")
	r.Position = UDim2.new(0, 16, 0, 36 + (i - 1) * 70)
	r.Size = UDim2.new(1, -32, 0, 60)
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
codeRow.Position = UDim2.new(0, 16, 0, 180)
codeRow.Size = UDim2.new(1, -32, 0, 60)
codeRow.Parent = setPanel
UiTheme.Row(codeRow)
local box = Instance.new("TextBox")
box.Position = UDim2.fromScale(0.03, 0.14)
box.Size = UDim2.fromScale(0.6, 0.72)
box.BackgroundColor3 = Color3.fromRGB(240, 245, 250)
box.Font = UiTheme.TITLE_FONT
box.TextScaled = true
box.TextColor3 = Color3.fromRGB(30, 40, 60)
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
local codeSays = text(setPanel, "", UDim2.new(0, 16, 1, -50), UDim2.new(1, -32, 0, 30), UiTheme.SOFT)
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
end
player:GetAttributeChangedSignal("SetMusic"):Connect(applySettings)
player:GetAttributeChangedSignal("SetSounds"):Connect(applySettings)
applySettings()

-- The boards in the world that differ per player.
local function setText(board: Instance, name: string, t: string)
	local l = board:FindFirstChild(name, true)
	if l and l:IsA("TextLabel") then
		l.Text = t
	end
end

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
				row.claim.Text = `Get 🎟️{q.Pearls}`
				UiTheme.Button(row.claim, "go")
				ready += 1
			else
				row.claim.Text = `🎟️{q.Pearls}`
				UiTheme.Button(row.claim, "off")
			end
		end
	end
	glow.Visible = ready > 0
	for _, board in CollectionService:GetTagged("LobbyQuests") do
		for i = 1, Config.QUESTS_PER_DAY do
			local q = s.Quests[i]
			setText(board, `Quest{i}`, if q then `{q.Icon} {q.Text}  {if q.Claimed then "✓" else `{q.Have}/{q.Goal}`}` else "")
		end
	end
	-- Badges panel + board
	for _, b in Config.BADGES do
		local got = s.Badges[b.Id] == true
		local cell = badgeCells[b.Id]
		if cell then
			cell.BackgroundColor3 = if got then Color3.fromRGB(70, 140, 90) else UiTheme.ROW
			local icon = cell:FindFirstChild("Icon") :: TextLabel?
			if icon then
				icon.TextTransparency = if got then 0 else 0.7
			end
			local stars = cell:FindFirstChild("Stars") :: TextLabel?
			if stars then
				stars.TextColor3 = if got then Color3.fromRGB(255, 205, 60) else Color3.fromRGB(215, 222, 230)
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
	elseif kind == "Code" then
		codeSays.Text = if a == true then `🎉 +{b} Tickets!` else `❌ {tostring(b)}`
		if a == true then
			box.Text = ""
		end
	end
end)

local function onLobby()
	local inLobby = player:GetAttribute("InLobby") == true
	gui.Enabled = inLobby
	if not inLobby then
		openOnly(nil)
		for _, p in panels do
			p.Visible = false
		end
	end
end
player:GetAttributeChangedSignal("InLobby"):Connect(onLobby)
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
task.spawn(function()
	remote:FireServer("Hello")
	task.wait(5)
	remote:FireServer("Hello") -- in case the save loaded after the first ask
end)
