--!strict
-- Story intro + radio broadcasts, client side (display only). Listens to Remotes.Story from StoryService:
--   "Intro"       -> full-screen panels from Config.STORY_INTRO_PANELS (Next / Skip)
--   "Radio", act  -> a radio card top-centre with Config.STORY_RADIO[act] (closes itself, or on click)
-- The server decides when either plays.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Voice = require(script.Parent:WaitForChild("Voice")) -- panels and broadcasts are spoken too

type Beat = { Title: string, Text: string, Speaker: string?, Next: string? }

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Story") :: RemoteEvent

local panels = Config.STORY_INTRO_PANELS :: { Beat }
local radio = Config.STORY_RADIO :: { [number]: Beat }

local INK = Color3.fromRGB(235, 228, 210)
local SEA = Color3.fromRGB(22, 22, 28)
local GOLD = Color3.fromRGB(230, 190, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "Story"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10 -- above every HUD piece
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function text(parent: Instance, name: string, font: Enum.Font, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.TextColor3 = INK
	l.Font = font
	l.TextSize = size
	l.TextWrapped = true
	l.Parent = parent
	return l
end

local function button(parent: Instance, name: string, label: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(130, 40)
	b.BackgroundColor3 = color
	b.TextColor3 = SEA
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.Text = label
	b.Parent = parent
	corner(b, 8)
	return b
end

-- Intro --------------------------------------------------------------------------------------------

local intro = Instance.new("Frame")
intro.Name = "Intro"
intro.Size = UDim2.fromScale(1, 1)
intro.BackgroundColor3 = SEA
intro.BackgroundTransparency = 0.05
intro.Visible = false
intro.Active = true -- swallow clicks so the world behind isn't clicked
intro.Parent = gui

local introBox = Instance.new("Frame")
introBox.Name = "Box"
introBox.AnchorPoint = Vector2.new(0.5, 0.5)
introBox.Position = UDim2.fromScale(0.5, 0.5)
introBox.Size = UDim2.fromOffset(620, 300)
introBox.BackgroundTransparency = 1
introBox.Parent = intro
local introSize = Instance.new("UISizeConstraint")
introSize.MaxSize = Vector2.new(620, 300)
introSize.Parent = introBox

local introTitle = text(introBox, "Title", Enum.Font.Antique, 44)
introTitle.Size = UDim2.new(1, 0, 0, 60)
introTitle.TextColor3 = GOLD

local introText = text(introBox, "Text", Enum.Font.Gotham, 22)
introText.Position = UDim2.fromOffset(0, 76)
introText.Size = UDim2.new(1, 0, 0, 120)
introText.TextYAlignment = Enum.TextYAlignment.Top

local introDots = text(introBox, "Dots", Enum.Font.GothamBold, 18)
introDots.Position = UDim2.fromOffset(0, 200)
introDots.Size = UDim2.new(1, 0, 0, 24)

local nextButton = button(introBox, "Next", "Next ▶", GOLD)
nextButton.AnchorPoint = Vector2.new(1, 1)
nextButton.Position = UDim2.fromScale(1, 1)

local skipButton = button(introBox, "Skip", "Skip", Color3.fromRGB(120, 130, 140))
skipButton.AnchorPoint = Vector2.new(0, 1)
skipButton.Position = UDim2.fromScale(0, 1)

local page = 0

local function showPage(i: number)
	page = i
	local beat = panels[i]
	introTitle.Text = beat.Title
	introText.Text = Voice.Fill(beat.Text)
	Voice.Say(Voice.CastFor(beat.Speaker), beat.Text, { interrupt = true })
	local dots = {}
	for j = 1, #panels do
		table.insert(dots, if j == i then "●" else "○")
	end
	introDots.Text = table.concat(dots, "  ")
	nextButton.Text = if i == #panels then "Set sail" else "Next ▶"
	introText.TextTransparency = 1
	introTitle.TextTransparency = 1
	local info = TweenInfo.new(0.6)
	TweenService:Create(introTitle, info, { TextTransparency = 0 }):Play()
	TweenService:Create(introText, info, { TextTransparency = 0 }):Play()
end

local function closeIntro()
	page = 0
	Voice.Stop()
	intro.Visible = false
end

local function openIntro()
	if #panels == 0 then
		return
	end
	intro.Visible = true
	showPage(1)
end

nextButton.Activated:Connect(function()
	if page >= #panels then
		closeIntro()
	else
		showPage(page + 1)
	end
end)
skipButton.Activated:Connect(closeIntro)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not intro.Visible then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return then
		if page >= #panels then
			closeIntro()
		else
			showPage(page + 1)
		end
	end
end)

-- Radio card ---------------------------------------------------------------------------------------

local card = Instance.new("TextButton") -- a button so a click closes it
card.Name = "Radio"
card.AutoButtonColor = false
card.Text = ""
card.AnchorPoint = Vector2.new(0.5, 0)
card.Position = UDim2.new(0.5, 0, 0, 120) -- under the day label
card.Size = UDim2.fromOffset(460, 160) -- radio log + "what now" line
card.BackgroundColor3 = SEA
card.BackgroundTransparency = 0.1
card.Visible = false
card.Parent = gui
corner(card, 10)
local cardStroke = Instance.new("UIStroke")
cardStroke.Color = GOLD
cardStroke.Thickness = 2
cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
cardStroke.Parent = card

local cardTitle = text(card, "Title", Enum.Font.GothamBold, 18)
cardTitle.Position = UDim2.fromOffset(14, 8)
cardTitle.Size = UDim2.new(1, -28, 0, 24)
cardTitle.TextXAlignment = Enum.TextXAlignment.Left
cardTitle.TextColor3 = GOLD

local cardText = text(card, "Text", Enum.Font.Gotham, 16)
cardText.Position = UDim2.fromOffset(14, 36)
cardText.Size = UDim2.new(1, -28, 1, -44)
cardText.TextXAlignment = Enum.TextXAlignment.Left
cardText.TextYAlignment = Enum.TextYAlignment.Top

local showing = 0 -- bumps every time a card opens, so an old timer can't close a newer card

local function openRadio(act: number)
	local beat = radio[act]
	if not beat then
		return
	end
	showing += 1
	local mine = showing
	cardTitle.Text = `📻  {beat.Title}`
	local body = if beat.Next then `{beat.Text}\n\n▶ {beat.Next}` else beat.Text
	body = Voice.Fill(body)
	-- Juno reads it over the radio (static, band-pass), then what to do next
	Voice.Say("Juno", if beat.Next then `{beat.Text} {beat.Next}` else beat.Text, { interrupt = true, maxWait = 3 })
	cardText.Text = body
	cardText.MaxVisibleGraphemes = 0
	card.Visible = true
	-- Typewriter: the broadcast comes in a few letters at a time.
	task.spawn(function()
		local total = utf8.len(body) or #body
		for n = 1, total, 2 do
			if showing ~= mine then
				return
			end
			cardText.MaxVisibleGraphemes = n
			task.wait(0.03)
		end
		cardText.MaxVisibleGraphemes = -1
	end)
	task.delay(Config.STORY_RADIO_SECONDS, function()
		if showing == mine then
			card.Visible = false
		end
	end)
end

card.Activated:Connect(function()
	showing += 1
	card.Visible = false
end)

remote.OnClientEvent:Connect(function(action: any, act: any)
	if action == "Intro" then
		if player:GetAttribute("InLobby") == true then
			return -- at the Dock the comic pop-up tells it (StoryBoard.client); the movie plays when you reach the raft
		end
		openIntro()
	elseif action == "Radio" and typeof(act) == "number" then
		openRadio(act)
	end
end)
