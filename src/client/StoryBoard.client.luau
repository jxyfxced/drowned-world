--!strict
-- "What happened" comic pop-up (brother A 2026-12-10, with a 99 Nights screenshot: "this board should be improved
-- like the reference and it should pop up when game opens like the popular games"). When you arrive at the Dock it
-- opens once per visit: a red banner, four press photos (Config.STORY_BOARD; Blender stills since 2026-12-13) that pop in one by one,
-- one short line under each, and a round X that closes it. Tapping the news wall on the Dock (its
-- "Read" prompt) opens it again. Display only.
-- Less in the way (B-AI's playtest 2026-12-10: "covers the Dock, PLAY and the raft at once"): only once per session
-- (not on every return to the Dock), tap anywhere to close, it closes by itself after Config.STORY_BOARD_SECONDS, and
-- the card is a bit smaller so the Dock shows round it.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local player = Players.LocalPlayer
local board = Config.STORY_BOARD :: { Title: string, Panels: { { Image: string, Text: string } } }

local gui = Instance.new("ScreenGui")
gui.Name = "StoryBoard"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 70
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local dim = Instance.new("TextButton") -- tap anywhere closes it
dim.Text = ""
dim.AutoButtonColor = false
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = Color3.new(0, 0, 0)
dim.BackgroundTransparency = 0.35
dim.Parent = gui

local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.53)
card.Size = UDim2.fromScale(0.76, 0.62)
card.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
card.BackgroundTransparency = 0.05
card.Parent = gui
local cc = Instance.new("UICorner")
cc.CornerRadius = UDim.new(0, 14)
cc.Parent = card
local ratio = Instance.new("UIAspectRatioConstraint")
ratio.AspectRatio = 3.1 -- wide card: the 4 square pictures and their lines fill it, no empty band
ratio.Parent = card

local banner = Instance.new("TextLabel")
banner.Name = "Banner"
banner.AnchorPoint = Vector2.new(0.5, 1)
banner.Position = UDim2.new(0.5, 0, 0, 10)
banner.Size = UDim2.fromScale(0.78, 0.13)
banner.BackgroundColor3 = Color3.fromRGB(12, 12, 14)
banner.Font = Enum.Font.GothamBlack
banner.TextScaled = true
banner.TextColor3 = Color3.fromRGB(235, 40, 40)
banner.Text = board.Title
banner.Parent = card
local bp = Instance.new("UIPadding")
bp.PaddingTop = UDim.new(0.12, 0)
bp.PaddingBottom = UDim.new(0.12, 0)
bp.PaddingLeft = UDim.new(0.02, 0)
bp.PaddingRight = UDim.new(0.02, 0)
bp.Parent = banner

local row = Instance.new("Frame")
row.Name = "Panels"
row.Position = UDim2.fromScale(0.025, 0.12)
row.Size = UDim2.fromScale(0.95, 0.84)
row.BackgroundTransparency = 1
row.Parent = card
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.Padding = UDim.new(0.025, 0)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = row

local panels: { Frame } = {}
for i, p in board.Panels do
	local f = Instance.new("Frame")
	f.Name = "Panel" .. i
	f.LayoutOrder = i
	f.Size = UDim2.fromScale(0.23, 1)
	f.BackgroundTransparency = 1
	f.Parent = row
	local frameHolder = Instance.new("Frame") -- keeps the picture square and lets it pop without moving the row
	frameHolder.Size = UDim2.fromScale(1, 0.7)
	frameHolder.BackgroundTransparency = 1
	frameHolder.Parent = f
	local pic = Instance.new("ImageLabel")
	pic.Name = "Pic"
	pic.AnchorPoint = Vector2.new(0.5, 0.5)
	pic.Position = UDim2.fromScale(0.5, 0.5)
	pic.Size = UDim2.fromScale(1, 1)
	pic.BackgroundColor3 = Color3.new(1, 1, 1)
	pic.Image = p.Image
	pic.ScaleType = Enum.ScaleType.Crop
	pic.Parent = frameHolder
	local pa = Instance.new("UIAspectRatioConstraint")
	pa.Parent = pic
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.new(1, 1, 1)
	edge.Thickness = 3
	edge.Parent = pic
	local cap = Instance.new("TextLabel")
	cap.Name = "Caption"
	cap.Position = UDim2.fromScale(-0.02, 0.73)
	cap.Size = UDim2.fromScale(1.04, 0.27)
	cap.BackgroundTransparency = 1
	cap.Font = Enum.Font.Gotham
	cap.RichText = true
	cap.TextScaled = true
	cap.TextWrapped = true
	cap.TextYAlignment = Enum.TextYAlignment.Top
	cap.TextColor3 = Color3.fromRGB(240, 240, 240)
	cap.Text = p.Text
	cap.Parent = f
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 22
	tc.Parent = cap
	panels[i] = f
end

-- A round red X on the card's corner (brother A 2026-12-10: "there's two [Play buttons] when spawning in lobby,
-- replace with close button"): the Dock's own PLAY is the only Play button.
local play = Instance.new("TextButton")
play.Name = "Close"
play.AnchorPoint = Vector2.new(0.5, 0.5)
play.Position = UDim2.new(1, -8, 0, 8)
play.Size = UDim2.fromOffset(46, 46)
play.BackgroundColor3 = Color3.fromRGB(235, 70, 70)
play.TextSize = 24
play.Text = "X"
play.TextColor3 = Color3.new(1, 1, 1)
play.ZIndex = 5
play.Parent = card
UiTheme.Chunky(play, "close")
play.Font = Enum.Font.GothamBlack -- FredokaOne has no X weight that reads at this size
local pc = Instance.new("UICorner")
pc.CornerRadius = UDim.new(0.5, 0)
pc.Parent = play

local open = false
local token = 0

local function close(why: string?)
	if not open then
		return
	end
	open = false
	token += 1
	local t = TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, 1.6) })
	TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	t:Play()
	t.Completed:Once(function()
		if not open then
			gui.Enabled = false
		end
	end)
end
play.Activated:Connect(function() close("X") end)
-- Safety net for the same thing: if anything switches this screen on while the board is closed, switch it off.
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled and not open then
		gui.Enabled = false
	end
end)
dim.Activated:Connect(function() close("tap") end)
UiTheme.Modal(gui, card, function() close("key") end, { backdrop = false }) -- B / Backspace / Esc + close hint

-- "Watch the film" (brother A 2026-12-11, cutscene idea 6): later runs only get the 6-second opening, so the whole
-- film is here for anyone who wants it again. Under the card's right corner (the Dock's PLAY is in the middle).
local storyRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Story", 10) :: RemoteEvent?
local watch = Instance.new("TextButton")
watch.Name = "WatchFilm"
watch.AnchorPoint = Vector2.new(1, 0)
watch.Position = UDim2.new(1, 0, 1, 10)
watch.Size = UDim2.fromScale(0.26, 0.13)
watch.BackgroundColor3 = Color3.fromRGB(60, 170, 255)
watch.TextColor3 = Color3.new(1, 1, 1)
watch.TextScaled = true
watch.Text = "🎬 Watch the film"
watch.ZIndex = 5
watch.Parent = card
UiTheme.Chunky(watch, "purple")
watch.Activated:Connect(function()
	close("film")
	-- Off right now, not after the closing slide (brother A 2026-12-11: "screen stuck after watching film in lobby").
	-- The film starts while this board is still sliding shut; Cutscene.client hides every screen that is on and
	-- turns them all back on when the film ends. That brought this board back closed: card off screen, and its
	-- see-through full-screen "tap to close" button on top of everything, eating every tap.
	gui.Enabled = false
	if storyRemote then
		storyRemote:FireServer("Replay")
	end
end)

local tapHint = Instance.new("TextLabel")
tapHint.Name = "TapHint"
tapHint.AnchorPoint = Vector2.new(0.5, 1)
tapHint.Position = UDim2.new(0.5, 0, 1, -6) -- inside the card's bottom edge (below it sat on the Dock's "Press PLAY")
tapHint.Size = UDim2.new(0.5, 0, 0.07, 0)
tapHint.TextColor3 = Color3.fromRGB(170, 170, 175)
tapHint.BackgroundTransparency = 1
tapHint.Font = Enum.Font.GothamBold
tapHint.TextScaled = true
tapHint.Text = "Tap anywhere to close"
tapHint.Parent = card

local function show()
	if open then
		return
	end
	open = true
	token += 1
	local my = token
	gui.Enabled = true
	dim.BackgroundTransparency = 1
	TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
	card.Position = UDim2.fromScale(0.5, 0.6)
	TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.53) }):Play()
	for _, f in panels do
		local pic = f:FindFirstChild("Pic", true) :: ImageLabel
		local cap = f:FindFirstChild("Caption") :: TextLabel
		pic.Size = UDim2.fromScale(0, 0)
		cap.TextTransparency = 1
	end
	task.spawn(function()
		for _, f in panels do
			task.wait(0.35)
			if token ~= my then
				return
			end
			local pic = f:FindFirstChild("Pic", true) :: ImageLabel
			local cap = f:FindFirstChild("Caption") :: TextLabel
			TweenService:Create(pic, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromScale(1, 1) }):Play()
			TweenService:Create(cap, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
		end
		task.wait(Config.STORY_BOARD_SECONDS)
		if token == my then
			close("timer")
		end
	end)
end

-- Once per session, a moment after you first reach the Dock (not over a movie). Later visits: the news wall.
local shownThisSession = false
local function maybeShow()
	if player:GetAttribute("InLobby") ~= true then
		close("left lobby")
		return
	end
	if shownThisSession then
		return
	end
	shownThisSession = true
	task.delay(1.2, function()
		for _ = 1, 60 do
			if player:GetAttribute("InCutscene") == nil then
				break
			end
			task.wait(0.5)
		end
		if player:GetAttribute("InLobby") == true then
			show()
		end
	end)
end
player:GetAttributeChangedSignal("InLobby"):Connect(maybeShow)
maybeShow()

-- The news wall on the Dock opens it again.
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
	if who == player and prompt.Name == "ReadStory" then
		show()
	end
end)
