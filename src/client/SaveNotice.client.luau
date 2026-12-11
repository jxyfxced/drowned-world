--!strict
-- Run notices from SaveService (Remotes.SaveNotice): toasts under the day counter (harbor, dawn Pearls, new run)
-- and the big "YOU WIN! 100 DAYS" card with KEEP GOING / BACK TO DOCK (captain only; Remotes.RunChoice).
-- Final look is brother B's (HUD, design.md §8; B-AI: pops/sparkles in "First 5 minutes").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local notice = remotes:WaitForChild("SaveNotice") :: RemoteEvent
local runChoice = remotes:WaitForChild("RunChoice") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "SaveNotice"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Name = "Toast"
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, 88) -- top-centre, under the day counter
label.Size = UDim2.fromOffset(420, 34)
label.BackgroundTransparency = 0.3
label.BackgroundColor3 = Color3.fromRGB(20, 60, 45)
label.TextColor3 = Color3.fromRGB(235, 255, 240)
label.Font = Enum.Font.GothamBold
label.TextScaled = true
label.Visible = false
label.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = label

local ROMAN = { "I", "II", "III", "IV", "V", "VI" }
local shownAt = 0

local function show(text: string, seconds: number)
	shownAt += 1
	local mine = shownAt
	label.Text = text
	label.Visible = true
	task.delay(seconds, function()
		if shownAt == mine then
			label.Visible = false
		end
	end)
end

-- The win card: big, bright, at most 2 buttons (CLAUDE.md: simple for young kids).
local card = Instance.new("Frame")
card.Name = "WinCard"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.45)
card.Size = UDim2.fromOffset(440, 270)
card.BackgroundColor3 = Color3.fromRGB(255, 244, 222)
card.Visible = false
card.Parent = gui
local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 18)
cardCorner.Parent = card
local cardStroke = Instance.new("UIStroke")
cardStroke.Thickness = 5
cardStroke.Color = Color3.fromRGB(255, 190, 40)
cardStroke.Parent = card

local function text(name: string, y: number, height: number, font: Enum.Font, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.new(0, 16, 0, y)
	t.Size = UDim2.new(1, -32, 0, height)
	t.Font = font
	t.TextScaled = true
	t.TextColor3 = color
	t.Parent = card
	return t
end

local winTitle = text("Title", 14, 64, Enum.Font.GothamBlack, Color3.fromRGB(235, 140, 20))
local winDays = text("Days", 80, 36, Enum.Font.GothamBold, Color3.fromRGB(77, 77, 83))
local winPearls = text("Pearls", 120, 30, Enum.Font.GothamBold, Color3.fromRGB(120, 80, 160))
local winWait = text("Wait", 186, 40, Enum.Font.GothamBold, Color3.fromRGB(70, 60, 50))
winWait.Text = "Captain picks!"

local function button(name: string, label: string, color: Color3, x: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0, 1)
	b.Position = UDim2.new(x, 0, 1, -16)
	b.Size = UDim2.new(0.44, 0, 0, 64) -- big enough for a thumb
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.Text = label
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Parent = card
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 14)
	c.Parent = b
	return b
end

local keep = button("KeepGoing", "KEEP GOING", Color3.fromRGB(40, 170, 90), 0.04)
local dock = button("BackToDock", "BACK TO DOCK", Color3.fromRGB(40, 130, 200), 0.52)

local cardToken = 0
local function hideCard()
	cardToken += 1
	card.Visible = false
end

local function showCard(title: string, days: string, pearls: number, captain: boolean, seconds: number)
	cardToken += 1
	local mine = cardToken
	winTitle.Text = title
	winDays.Text = days
	winPearls.Text = `+{pearls} 💎 Sea Glass`
	keep.Visible = captain
	dock.Visible = captain
	winWait.Visible = not captain
	card.Visible = true
	task.delay(seconds, function()
		if cardToken == mine then
			card.Visible = false -- no answer: the crew keeps going (the server does the same)
		end
	end)
end

keep.Activated:Connect(function()
	runChoice:FireServer("Keep")
	hideCard()
end)
dock.Activated:Connect(function()
	runChoice:FireServer("Dock")
	hideCard()
end)

notice.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any)
	if kind == "Harbor" and typeof(a) == "number" and typeof(b) == "number" then
		show(`⚓ Harbor! Day {a}. Act {ROMAN[b] or tostring(b)} next.`, 6)
	elseif kind == "Dawn" and typeof(a) == "number" and typeof(b) == "number" then
		-- raid days are set (MimicService): say so at dawn, so the crew can get ready
		local function on(first: number, every: number): boolean
			return a >= first and (a - first) % every == 0
		end
		local raid = if on(Config.MIMIC_RAID_FIRST, Config.MIMIC_RAID_EVERY) then "   ⚠️ Raid tonight!"
			elseif on(Config.MIMIC_DAY_RAID_FIRST, Config.MIMIC_DAY_RAID_EVERY) then "   🚤 Raiders today!"
			else ""
		show(`☀ DAY {a}!   +{b} 💎{raid}`, if raid ~= "" then 6 else 4)
	elseif kind == "Win" and typeof(a) == "number" and typeof(b) == "number" then
		showCard("YOU WIN!", `{a} DAYS`, b, c == true, Config.RUN_CHOICE_SECONDS)
	elseif kind == "Ending" and typeof(b) == "number" then
		showCard("THE LAST CITY!", "YOU MADE IT!", b, false, 8)
		winWait.Text = "New voyage soon!"
	elseif kind == "NewRun" then
		hideCard()
		winWait.Text = "Captain picks!"
		show("⛵ New voyage! Day 1", 4)
	elseif kind == "Loaded" then
		show("⛵ New voyage! Day 1", 3)
	end
end)
