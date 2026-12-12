--!strict
-- Bottles between servers: N (or the HUD "Bottle" button) opens a panel of preset messages; click one to throw it.
-- Hooking a drifting bottle shows its note card. BottleService on the server decides everything (cost, cooldown,
-- which bottle drifts in); this only asks and shows. Messages come from Config, never typed by players.
-- TODO(brother): note-paper art, bottle splash sound (docs/art-needed.md); on touch it is in the Menu button (MobileHud.client.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local bottleEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Bottle") :: RemoteEvent

local player = Players.LocalPlayer

local DARK = Color3.fromRGB(30, 30, 36)
local LIGHT = Color3.fromRGB(235, 240, 245)
local PAPER = Color3.fromRGB(238, 226, 196)
local INK = Color3.fromRGB(60, 45, 30)

local gui = Instance.new("ScreenGui")
gui.Name = "Bottle"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4 -- like the other panels: above the objective card (2), under the story intro (10)
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

-- Throw panel ---------------------------------------------------------------------------------------

local panel = Instance.new("Frame")
panel.Name = "ThrowPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(440, 470)
panel.Visible = false
panel.Parent = gui
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local closeBottle: () -> () = function()
	panel.Visible = false
end
UiTheme.Skin(gui, panel, "Bottle", "✉️", function()
	closeBottle()
end)
UiTheme.Story(panel, "paper") -- looks like the real thing in the story (UiTheme.Story)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -60, 0, 34)
title.Position = UDim2.fromOffset(14, 8)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 20
title.TextColor3 = LIGHT
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Message in a bottle"
title.Visible = false -- the ribbon shows the name
title.Parent = panel

local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.new(1, -8, 0, 8)
closeButton.Size = UDim2.fromOffset(32, 32)
closeButton.BackgroundColor3 = Color3.fromRGB(70, 40, 40)
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 16
closeButton.TextColor3 = LIGHT
closeButton.Text = "X"
closeButton.Visible = false -- the theme's round X closes it
closeButton.Parent = panel
corner(closeButton, 6)

local costParts = {}
for item, amount in Config.BOTTLE_COST do
	table.insert(costParts, `{amount} {item}`)
end
local info = Instance.new("TextLabel")
info.Size = UDim2.new(1, -28, 0, 36)
info.Position = UDim2.fromOffset(14, 42)
info.BackgroundTransparency = 1
info.Font = Enum.Font.Gotham
info.TextSize = 13
info.TextWrapped = true
info.TextColor3 = Color3.fromRGB(180, 195, 210)
info.TextXAlignment = Enum.TextXAlignment.Left
info.Text = `Pick a note. It floats to a raft on another server. Costs {table.concat(costParts, ", ")}.`
info.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "Messages"
list.Position = UDim2.fromOffset(14, 82)
list.Size = UDim2.new(1, -28, 1, -128)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 5)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list

local status = Instance.new("TextLabel")
status.Name = "Status"
status.AnchorPoint = Vector2.new(0, 1)
status.Position = UDim2.new(0, 14, 1, -10)
status.Size = UDim2.new(1, -28, 0, 28)
status.BackgroundTransparency = 1
status.Font = Enum.Font.GothamBold
status.TextSize = 15
status.TextColor3 = Color3.fromRGB(255, 225, 140)
status.Text = ""
status.Parent = panel

local cooldownUntil = 0

local REASONS: { [string]: string } = {
	["bad message"] = "That note can't be sent.",
	["too soon"] = "Wait a bit before the next bottle.",
	["not loaded"] = "Your save is still loading.",
}

for i, text in Config.BOTTLE_MESSAGES do
	local button = Instance.new("TextButton")
	button.Name = `Message{i}`
	button.LayoutOrder = i
	button.Size = UDim2.new(1, -8, 0, 36)
	button.BackgroundColor3 = Color3.fromRGB(60, 60, 66)
	button.AutoButtonColor = true
	button.Font = Enum.Font.Gotham
	button.TextSize = 14
	button.TextWrapped = true
	button.TextColor3 = LIGHT
	button.Text = text
	button.Parent = list
	corner(button, 6)
	button.Activated:Connect(function()
		if os.clock() < cooldownUntil then
			status.Text = `Next bottle in {math.ceil(cooldownUntil - os.clock())} s`
			return
		end
		status.Text = "Throwing…"
		bottleEvent:FireServer("Throw", i)
	end)
end

local function setOpen(open: boolean)
	panel.Visible = open
	if open then
		status.Text = if os.clock() < cooldownUntil
			then `Next bottle in {math.ceil(cooldownUntil - os.clock())} s`
			else ""
	end
end
closeBottle = function()
	setOpen(false)
end

closeButton.Activated:Connect(function()
	setOpen(false)
end)
HudBus.Register("Bottle", function()
	setOpen(not panel.Visible)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.N and Config.BOTTLE_PLAYER_THROWS then -- off: only story/tip bottles (2026-12-11)
		setOpen(not panel.Visible)
	end
end)

-- Note card (when you hook a bottle) -----------------------------------------------------------------

local card = Instance.new("TextButton") -- click anywhere on it to close
card.Name = "NoteCard"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.42)
card.Size = UDim2.fromOffset(380, 210)
card.BackgroundColor3 = PAPER
card.AutoButtonColor = false
card.Text = ""
card.Visible = false
card.Rotation = 2 -- a real rolled-up note, a bit crooked (brother A 2026-12-10: notes look like real notes)
card.Parent = gui
corner(card, 2)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(190, 160, 110)
stroke.Thickness = 1
stroke.Parent = card
-- curled ends of the rolled paper (top and bottom) and a bit of string
for _, y in { 0, 1 } do
	local curl = Instance.new("Frame")
	curl.AnchorPoint = Vector2.new(0.5, 0.5)
	curl.Position = UDim2.fromScale(0.5, y)
	curl.Size = UDim2.new(1, 16, 0, 14)
	curl.BackgroundColor3 = Color3.fromRGB(226, 205, 160)
	curl.BorderSizePixel = 0
	curl.Parent = card
	corner(curl, 7)
end

local function cardLabel(name: string, y: number, h: number, font: Enum.Font, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = UDim2.fromOffset(20, y)
	label.Size = UDim2.new(1, -40, 0, h)
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextSize = size
	label.TextWrapped = true
	label.TextColor3 = INK
	label.Parent = card
	return label
end
local cardTitle = cardLabel("Title", 14, 22, Enum.Font.PermanentMarker, 16)
local cardBody = cardLabel("Body", 40, 110, Enum.Font.PatrickHand, 22)
local cardSign = cardLabel("Sign", 152, 22, Enum.Font.PatrickHand, 18)
cardSign.TextXAlignment = Enum.TextXAlignment.Right
local cardHint = cardLabel("Hint", 182, 18, Enum.Font.Gotham, 12)
cardHint.TextColor3 = Color3.fromRGB(130, 110, 85)
cardHint.Text = "Saved in your ship's log (J) · click to close"

local cardToken = 0
card.Activated:Connect(function()
	card.Visible = false
end)

local function romanAct(act: any): string
	local numerals = { "I", "II", "III", "IV", "V" }
	return if typeof(act) == "number" and numerals[act] then numerals[act] else "?"
end

bottleEvent.OnClientEvent:Connect(function(action: string, a: any, b: any, c: any, d: any)
	if action == "Read" and a == "Gift" then
		-- The daily gift bottle (Config.DAILY_BOTTLE): a short note and the gift as a big picture.
		local gift = Config.DAILY_BOTTLE.Gifts[b]
		if not gift then
			return
		end
		local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo")) :: any
		local notes = Config.DAILY_BOTTLE.Notes
		cardTitle.Text = "🎁 A gift bottle!"
		cardBody.Text = `{notes[((if typeof(c) == "number" then c else 1) % #notes) + 1]}\n{ItemInfo.Get(gift.Item).Icon} x{gift.Amount}`
		cardSign.Text = "— a friend at sea"
		card.Visible = true
		cardToken += 1
		local mine = cardToken
		task.delay(8, function()
			if cardToken == mine then
				card.Visible = false
			end
		end)
	elseif action == "Read" then
		local isOld = a == "Old"
		local text = if isOld then Config.BOTTLE_OLD_MESSAGES[b] else Config.BOTTLE_MESSAGES[b]
		if typeof(text) ~= "string" then
			return
		end
		cardTitle.Text = if isOld then "An old bottle, from before the flood" else "A bottle from another raft"
		cardBody.Text = `“{text}”`
		cardSign.Text = if isOld
			then "— someone, once"
			else `— a crew in Act {romanAct(c)}, day {if typeof(d) == "number" then d else "?"}`
		card.Visible = true
		cardToken += 1
		local mine = cardToken
		task.delay(12, function()
			if cardToken == mine then
				card.Visible = false
			end
		end)
	elseif action == "Throw" then
		if a == true then
			status.Text = "Thrown! It's drifting away…"
		else
			local reason = if typeof(b) == "string" then b else ""
			status.Text = REASONS[reason]
				or (if reason:sub(1, 5) == "need " then `You need {reason:sub(6)} (an empty bottle).` else "Can't throw now.")
		end
	elseif action == "Thrown" then
		cooldownUntil = os.clock() + (if typeof(b) == "number" then b else 0)
	end
end)
