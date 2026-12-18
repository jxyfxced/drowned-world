--!strict
-- HUD layout (design.md §8). Display only; everything it shows comes from replicated state.
--   Top row: icon buttons Bag (G), Fish book (H), Ship's log (J); right side under the counters: Bottle (N),
--   Crew (P) → HudBus.
--   Bottom-centre: the tool bar (Toolbar.client.luau). Top-left: objective card (ObjectiveCard.client.luau).
--   Top-left under the Roblox bar: crew portraits with health. Night: no screen edges (Glowjaw has its own).
-- The day counter is Main.client.luau; survival bars are SurvivalBars.client.luau.
-- The compass strip (Last City / next harbor) is Compass.client.luau.
-- Touch devices: action arc + one menu button instead of the right-edge column (MobileHud.client.luau).
-- TODO(brother): Blood Tide timer (Stage 2), final art (docs/art-needed.md).

local Players = game:GetService("Players")

-- Roblox's player list (the top-right leaderboard) starts hidden (brother A 2026-12-11: "leaderboard is auto hidden"):
-- the mini map has that corner. Tab still shows / hides it on a keyboard.
do
	local StarterGui = game:GetService("StarterGui")
	local function setList(on: boolean)
		for _ = 1, 10 do
			if pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, on)
			end) then
				return
			end
			task.wait(0.5)
		end
	end
	task.spawn(setList, false)
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end) then
				return
			end
			task.wait(0.5)
		end
	end)
	local listOn = false
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Tab and not processed then
			listOn = not listOn
			setList(listOn)
		end
	end)
end
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))

local DARK = Color3.fromRGB(25, 25, 31)
local LIGHT = Color3.fromRGB(235, 245, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "HudLayout"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 8 -- above passive HUD layers (Minimap=7, GunEmpty=6, MobileHud=3) so menu buttons are never covered
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

-- Left button row (brother A 2026-12-09: "move UI from the side to the top and left, not right") -------------

type MenuButton = { Name: string, Word: string, Text: string, Key: Enum.KeyCode?, Pad: Enum.KeyCode?, Kind: string }
local BUTTONS: { MenuButton } = {
	-- An icon first (young kids read pictures), the key small under it. Build is the hammer in the tool bar now;
	-- the Map button comes back when there is a map (cut, not shown greyed out). No Craft button: you craft at the
	-- Workbench (brother A 2026-12-09: "craft should only be accessible when opening workbench").
	{ Name = "Inventory", Word = "Backpack", Text = "Backpack", Key = Enum.KeyCode.G, Pad = Enum.KeyCode.ButtonSelect, Kind = "info" }, -- pad: hold View / Create opens this row
	-- No Fish button: the fish book is the Fish tab in the Log (brother A 2026-12-10). H still opens it.
	-- The kid's spiral notebook (brother A 2026-12-12: "rename the button to Notebook with a notebook icon").
	{ Name = "ShipsLog", Word = "Notebook", Text = "📖", Key = Enum.KeyCode.J, Kind = "purple" },
	-- No Bottle button (brother A 2026-12-11: "remove the bottle tab on ui"): players don't throw bottles any more;
	-- a bottle you hook shows its note and is kept in the Log.
	{ Name = "Crew", Word = "Crew", Text = "👥", Key = Enum.KeyCode.P, Kind = "go" },
	-- No Controls button: Controls live only in ⚙️ Settings (brother A 2026-12-11: "controls are only in settings"), and
	-- Settings (music, sounds, codes, Controls) opens at sea too.
	{ Name = "Settings", Word = "Settings", Text = "Gear", Kind = "info" }, -- LobbyExtras.client.luau
}
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
local BUTTON_SIZE = 48

-- Where the menu buttons sit (brother A 2026-12-09, drawn on a screenshot): the bag, fish book and ship's log in a
-- row along the top (right of the day), the bottle and crew in a short column on the right under the counters.
-- The left edge stays clear for the objective card and crew portraits.
-- 2026-12-10 brother A: "on pc bag, fish, log is too close to [the compass]": all four go in the right column now.
local TOP_COUNT = 0
local function group(name: string, fill: Enum.FillDirection, count: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	local gap = if fill == Enum.FillDirection.Horizontal then 22 else 20 -- room for the word under / beside each button
	f.Size = if fill == Enum.FillDirection.Horizontal then UDim2.fromOffset(count * (BUTTON_SIZE + gap), BUTTON_SIZE)
		else UDim2.fromOffset(BUTTON_SIZE, count * (BUTTON_SIZE + gap))
	f.Parent = gui
	local l = Instance.new("UIListLayout")
	l.FillDirection = fill
	l.Padding = UDim.new(0, gap)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = f
	return f
end
local column = group("Buttons", Enum.FillDirection.Horizontal, TOP_COUNT) -- top row (name kept: ObjectiveCard looks here)
column.Position = UDim2.new(0.5, 80, 0, 4) -- right of the day: the Roblox chat box covers the top-left and eats clicks there
-- The menu buttons: one row in the top-right corner under the mini map and the places/bosses counter (brother A
-- 2026-12-11: "when on controller right side of screen is cluttered organize better"; the old column ran down into the
-- controller's R2 chip and off the bottom of a phone). Its top follows the mini map's size (Config.MinimapPx).
local side = group("Buttons2", Enum.FillDirection.Horizontal, #BUTTONS - TOP_COUNT)
side.AnchorPoint = Vector2.new(1, 0)
local function hudFactor(): number -- the same shrink HudScale.client gives HUD pieces on short screens
	local cam = workspace.CurrentCamera
	return math.clamp((if cam then cam.ViewportSize.Y else 720) / 560, 0.7, 1)
end
local function sideTop(): number
	local cam = workspace.CurrentCamera
	local px = (Config :: any).MinimapPx(if cam then cam.ViewportSize.Y else 720)
	local goalsBottom = Config.MINIMAP.Top + px + (if px > 0 then 8 else 0) + 44 * hudFactor() -- RunGoals' bar
	return math.floor(goalsBottom + 10)
end
local function sideHome(): UDim2
	return UDim2.new(1, -14, 0, sideTop())
end
side.Position = sideHome()

for i, info in BUTTONS do
	local button = Instance.new("TextButton")
	button.Name = info.Name
	button.LayoutOrder = i
	button.Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 24
	button.TextColor3 = LIGHT
	button.Text = info.Text
	-- the key in the corner: G on PC, the D-pad picture on a controller, none on a phone (KeyHint)
	local keyChip = KeyHint.Chip(button, info.Key, info.Pad, 20, 13).Frame
	keyChip.AnchorPoint = Vector2.new(1, 1)
	keyChip.Position = UDim2.new(1, 0, 1, 0)
	Icons.Put(button, info.Text, 5)
	if info.Name == "ShipsLog" then -- a drawn spiral notebook instead of the book picture
		local pic = button:FindFirstChild("Pic")
		if pic then
			pic:Destroy()
		end
		button.Text = ""
		require(script.Parent:WaitForChild("NotebookIcon")).Draw(button)
	end
	button.Parent = if i <= TOP_COUNT then column else side
	-- one short word under the picture, so nobody has to guess what a ✉️ or 👥 button is
	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 0)
	word.Position = UDim2.new(0.5, 0, 1, 1)
	word.Size = UDim2.fromOffset(BUTTON_SIZE + 20, 18)
	word.Text = info.Word
	UiTheme.Word(word, 14)
	word.TextScaled = true
	local wCap = Instance.new("UITextSizeConstraint")
	wCap.MaxTextSize = 13
	wCap.MinTextSize = 9
	wCap.Parent = word
	word.Parent = button
	-- Just the picture and its word, no box (brother A 2026-12-10: "transparent, no outline").
	UiTheme.IconButton(button)
	button.Activated:Connect(function()
		HudBus.Toggle(info.Name)
	end)
end

-- A small tab after the top row slides both groups off the screen edges and back (the keys still work while hidden).
UiTheme.HideTab(gui, { { column, UDim2.fromOffset(0, -(BUTTON_SIZE + 90)) }, { side, UDim2.fromOffset(side.Size.X.Offset + 40, 0), sideHome } },
	0, UDim2.new(1, 0, 0, 0), 34, "▶", "◀")
local hideTab = gui:FindFirstChild("HideTab") :: GuiObject
-- The tab sits just left of the row, level with the buttons.
local function placeSide()
	local f = hudFactor()
	if player:GetAttribute("SetHideButtons") ~= true then
		side.Position = sideHome()
	end
	hideTab.Position = UDim2.new(1, -14 - side.Size.X.Offset * f - 40, 0, sideTop() + math.floor((BUTTON_SIZE * f - 30) / 2))
end
placeSide()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeSide)
end

-- Touch: these menus fold into one expandable button (MobileHud.client.luau), so the column hides.
local UserInputService = game:GetService("UserInputService")
local function updateColumn()
	column.Visible = not HudBus.IsTouch()
	side.Visible = column.Visible
	hideTab.Visible = column.Visible
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateColumn)
player:GetAttributeChangedSignal("ForceMobileHud"):Connect(updateColumn)
updateColumn()

-- Hotbar: the tool bar (Hook / Build / Fish) is Toolbar.client.luau.

-- Objective: a card top-left (ObjectiveCard.client.luau, ideas.md #3). Crew portraits move down under it while it shows.

local OBJECTIVE_CARD_SPACE = 92 -- px the objective card takes above the crew portraits

-- Crew portraits (top-left, under the Roblox bar) -------------------------------------------------
-- Shown when your crew has 2+ people. TODO(brother): avatar pictures + alliance badge (Stage 2).

local crewFrame = Instance.new("Frame")
crewFrame.Name = "Crew"
crewFrame.Position = UDim2.fromOffset(16, 70)
crewFrame.Size = UDim2.fromOffset(180, Config.HUD_CREW_MAX_SHOWN * 40)
crewFrame.BackgroundTransparency = 1
crewFrame.Parent = gui

type Portrait = { frame: Frame, name: TextLabel, fill: Frame }
local portraits: { Portrait } = {}
for i = 1, Config.HUD_CREW_MAX_SHOWN do
	local frame = Instance.new("Frame")
	frame.Name = `Member{i}`
	frame.Position = UDim2.fromOffset(0, (i - 1) * 40)
	frame.Size = UDim2.fromOffset(180, 34)
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = 0.4
	frame.Visible = false
	frame.Parent = crewFrame
	corner(frame, 6)

	local name = Instance.new("TextLabel")
	name.Position = UDim2.fromOffset(8, 2)
	name.Size = UDim2.new(1, -16, 0, 18)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.GothamBold
	name.TextSize = 13
	name.TextColor3 = LIGHT
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Parent = frame

	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(8, 22)
	back.Size = UDim2.new(1, -16, 0, 6)
	back.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
	back.BorderSizePixel = 0
	back.Parent = frame

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
	fill.BorderSizePixel = 0
	fill.Parent = back

	portraits[i] = { frame = frame, name = name, fill = fill }
end

local function refreshCrew()
	local crewId = player:GetAttribute("CrewId")
	local members: { Player } = {}
	if crewId ~= nil then
		for _, other in Players:GetPlayers() do
			if other:GetAttribute("CrewId") == crewId then
				table.insert(members, other)
			end
		end
	end
	table.sort(members, function(a, b)
		if a == player or b == player then
			return a == player -- you first
		end
		return a.UserId < b.UserId
	end)
	local show = #members >= 2
	for i, portrait in portraits do
		local member = if show then members[i] else nil
		portrait.frame.Visible = member ~= nil
		if member then
			local leader = member:GetAttribute("CrewLeaderId") == member.UserId
			portrait.name.Text = (if leader then "★ " else "") .. member.DisplayName
			local character = member.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local fraction = if humanoid and humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
			portrait.fill.Size = UDim2.fromScale(fraction, 1)
		end
	end
end

task.spawn(function()
	while true do
		refreshCrew()
		task.wait(0.3)
	end
end)

local function refreshCrewSpot()
	local step = player:GetAttribute("ObjectiveStep")
	local cardShown = typeof(step) == "number" and step > 0
	-- under the card and the survival bars (SurvivalBars: 3 bars, 94 px)
	crewFrame.Position = UDim2.fromOffset(16, 70 + (if cardShown then OBJECTIVE_CARD_SPACE else 0) + 142) -- under the bars and the fire flames
end
player:GetAttributeChangedSignal("ObjectiveStep"):Connect(refreshCrewSpot)
refreshCrewSpot()

-- Top Backpack button: sits at the very top between the Roblox mic/menu area and the Compass (both PC and mobile).
do
	local GuiService = game:GetService("GuiService")
	local bagGui = Instance.new("ScreenGui")
	bagGui.Name = "TopBackpack"
	bagGui.ResetOnSpawn = false
	bagGui.IgnoreGuiInset = true
	bagGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bagGui.DisplayOrder = 9
	bagGui.Parent = player:WaitForChild("PlayerGui")

	local bagBtn = Instance.new("TextButton")
	bagBtn.Name = "BackpackBtn"
	bagBtn.AnchorPoint = Vector2.new(0, 0)
	bagBtn.Size = UDim2.fromOffset(42, 42)
	bagBtn.BackgroundColor3 = DARK
	bagBtn.BackgroundTransparency = 0.25
	bagBtn.Text = ""
	bagBtn.AutoButtonColor = true
	bagBtn.Parent = bagGui
	corner(bagBtn, 12)
	UiTheme.Outline(bagBtn, Color3.fromRGB(255, 210, 90), 2)
	UiTheme.Pressable(bagBtn)
	Icons.Put(bagBtn, "Backpack", 4)

	local function placeTopBag()
		local cam = workspace.CurrentCamera
		local vw = if cam then cam.ViewportSize.X else 1280
		local inset = GuiService.TopbarInset
		local minLeft = math.max(inset.Min.X + 8, 176)
		local compassLeft = math.floor(vw * 0.5 - Config.COMPASS_WIDTH / 2)
		local idealX = compassLeft - 50
		local x = math.clamp(idealX, minLeft, math.max(minLeft, compassLeft - 46))
		local y = math.max(6, Config.COMPASS_TOP or 8)
		bagBtn.Position = UDim2.fromOffset(x, y)
	end

	local function refreshTopBagVis()
		local v = player:GetAttribute("InLobby")
		local inLobby = if v == nil then (Config.LOBBY.Enabled == true) else (v == true)
		bagGui.Enabled = not inLobby and player:GetAttribute("InCutscene") == nil
	end

	bagBtn.Activated:Connect(function()
		HudBus.Toggle("Inventory")
	end)

	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeTopBag)
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeTopBag)
	end
	player:GetAttributeChangedSignal("InLobby"):Connect(refreshTopBagVis)
	player:GetAttributeChangedSignal("InCutscene"):Connect(refreshTopBagVis)
	placeTopBag()
	refreshTopBagVis()
end

-- Night: no darker screen edges any more (brother A 2026-12-11: "remove the vignette at night it should come on only
-- when unkillable monster is close"). Glowjaw's own red danger edges (NightHunter.client) are the one night
-- vignette now. The old full-screen CanvasGroup switched on at nightfall was also the likely phone hitch then.
