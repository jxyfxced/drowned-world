--!strict
-- Goals card (A-AI 2026-12-09; brother A's 99 Nights screenshots: a black screen fades in "Survive 99 Nights").
-- Start of a run (the boss 2026-12-13: "the countdown fades the screen black"): the dome's last seconds darken the
-- screen (server player attribute "SailBlack" = the server time it is fully black, the same for the whole boat), the
-- card (Config.INTRO_GOALS) shows on the black, and the black holds until the film (or the wake-up) is on screen.
-- No moving and no menus meanwhile (controls off, touch controls hidden, the black catches every tap).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local INK = Color3.fromRGB(205, 140, 130) -- soft rose on black, like an old film card

local gui = Instance.new("ScreenGui")
gui.Name = "IntroGoals"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000 -- over every HUD and menu
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local back = Instance.new("TextButton")
back.Name = "Back"
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.new(0, 0, 0)
back.Text = ""
back.AutoButtonColor = false
back.Parent = gui

local list = Instance.new("Frame")
list.Name = "Lines"
list.AnchorPoint = Vector2.new(0.5, 0.5)
list.Position = UDim2.fromScale(0.5, 0.48)
list.Size = UDim2.fromScale(0.8, 0.66)
list.BackgroundTransparency = 1
list.Parent = back
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0.06, 0)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local token = 0

local function close()
	token += 1
	local t = TweenService:Create(back, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
	for _, l in list:GetChildren() do
		if l:IsA("TextLabel") then
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end
	t:Play()
	t.Completed:Once(function()
		if not back:GetAttribute("Open") then
			gui.Enabled = false
		end
	end)
	back:SetAttribute("Open", nil)
end
back.Activated:Connect(function()
	if not back:GetAttribute("Sail") then -- never during the start-of-run black: under it is the Dock
		close()
	end
end)

local function line(text: string, size: number, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Line" .. order
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, size)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.Merriweather
	l.TextColor3 = INK
	l.TextTransparency = 1
	l.Parent = list
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = if size > 0.2 then 46 else 34
	c.Parent = l
	return l
end

local function show(fadeIn: number?, gap: number?)
	token += 1
	local my = token
	for _, l in list:GetChildren() do
		if l:IsA("TextLabel") then
			l:Destroy()
		end
	end
	local labels = {}
	for i, g in Config.INTRO_GOALS do
		table.insert(labels, line(`• {g.Text}`, 0.17, i * 2))
		if g.Sub then
			table.insert(labels, line(g.Sub, 0.11, i * 2 + 1))
		end
	end
	back.BackgroundTransparency = if fadeIn then 1 else 0
	back:SetAttribute("Open", true)
	gui.Enabled = true
	if fadeIn then
		TweenService:Create(back, TweenInfo.new(fadeIn, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
	end
	task.spawn(function()
		if fadeIn then
			task.wait(fadeIn)
		end
		for _, l in labels do
			task.wait(gap or 0.9)
			if token ~= my then
				return
			end
			TweenService:Create(l, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
		end
		if back:GetAttribute("Sail") then
			return -- the start-of-run black closes itself (below)
		end
		task.wait(Config.INTRO_GOALS_SECONDS)
		if token == my then
			close()
		end
	end)
end

-- Start of a run: fade with the countdown, the card on black, hold until the run is on screen.
local controls: any = nil
local playerScripts = player:WaitForChild("PlayerScripts")
local playerModule = playerScripts:WaitForChild("PlayerModule", 10)
if playerModule and playerModule:IsA("ModuleScript") then
	local ok, module = pcall(require, playerModule)
	if ok and typeof(module) == "table" and typeof(module.GetControls) == "function" then
		local controlsOk, result = pcall(function()
			return module:GetControls()
		end)
		if controlsOk then
			controls = result
		else
			warn("[IntroGoals] Could not get movement controls:", result)
		end
	else
		warn("[IntroGoals] PlayerModule did not provide GetControls:", module)
	end
else
	warn("[IntroGoals] PlayerModule was not available; movement lock is unavailable.")
end
local function lockInput(on: boolean)
	if controls then
		local ok, err = pcall(function()
			if on then
				controls:Disable()
			else
				controls:Enable()
			end
		end)
		if not ok then
			warn("[IntroGoals] Could not update movement controls:", err)
		end
	end
	GuiService.TouchControlsEnabled = not on
	if on then
		GuiService.SelectedObject = nil
	end
end
local sailing = 0
player:GetAttributeChangedSignal("SailBlack"):Connect(function()
	local black = player:GetAttribute("SailBlack")
	if typeof(black) ~= "number" then
		return
	end
	sailing += 1
	local mine = sailing
	local C = Config.INTRO_CARD
	back:SetAttribute("Sail", true)
	lockInput(true)
	show(math.clamp(black - workspace:GetServerTimeNow(), 0.2, C.FadeAt), C.Lines)
	task.spawn(function()
		local t0 = os.clock()
		local cardEnd = t0 + math.max(black - workspace:GetServerTimeNow(), 0) + C.Seconds
		-- hold: the card's time, then until the film is on screen, or you are off the Dock and the wake-up's own
		-- black cover has taken over (no film on a later run); never past Timeout
		while os.clock() - t0 < C.Timeout and sailing == mine do
			local now = os.clock()
			if now >= cardEnd then
				if player:GetAttribute("InCutscene") ~= nil then
					break
				end
				if player:GetAttribute("InLobby") == false and now >= cardEnd + 2.5 then
					break
				end
			end
			task.wait(0.05)
		end
		if sailing ~= mine then
			return
		end
		back:SetAttribute("Sail", nil)
		lockInput(false)
		close()
	end)
end)
