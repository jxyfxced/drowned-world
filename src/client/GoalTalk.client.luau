--!strict
-- People on the way, client side (GoalTalkService decides everything; this only plays it). A line is the recorded
-- take when Config.CINEMA.Voice has one (CineSound.Line, 3D from the speaker's head), else text-to-speech, with a
-- short caption (<= 8 words) and the speaker's name. A trader's offer shows two big buttons: Give (the item's icon)
-- and Bye; the server checks the trade.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Voice = require(script.Parent:WaitForChild("Voice")) :: any
local CineSound = require(script.Parent:WaitForChild("CineSound")) :: any
local UiTheme = require(script.Parent:WaitForChild("UiTheme")) :: any

local player = Players.LocalPlayer
local G = Config.GOAL_TALK :: any
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GoalTalk") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "GoalTalk"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0.5, 1)
box.Position = UDim2.new(0.5, 0, 1, -150)
box.Size = UDim2.new(0.7, 0, 0, 58)
box.BackgroundTransparency = 1
box.Parent = gui
local who = Instance.new("TextLabel")
who.Size = UDim2.new(1, 0, 0, 20)
who.BackgroundTransparency = 1
who.Font = Enum.Font.GothamBold
who.TextSize = 16
who.TextColor3 = Color3.fromRGB(255, 220, 120)
who.TextStrokeTransparency = 0.4
who.TextTransparency = 1
who.TextStrokeColor3 = Color3.new(0, 0, 0)
who.Parent = box
local said = Instance.new("TextLabel")
said.Position = UDim2.new(0, 0, 0, 20)
said.Size = UDim2.new(1, 0, 0, 36)
said.BackgroundTransparency = 1
said.Font = Enum.Font.GothamBold
said.TextScaled = true
said.TextColor3 = Color3.new(1, 1, 1)
said.TextStrokeTransparency = 0.3
said.TextStrokeColor3 = Color3.new(0, 0, 0)
said.TextTransparency = 1
said.Parent = box
local sizeCap = Instance.new("UITextSizeConstraint")
sizeCap.MaxTextSize = 28
sizeCap.Parent = said

local token = 0
local function caption(name: string, text: string, seconds: number)
	token += 1
	local mine = token
	who.Text, said.Text = name, text
	who.TextTransparency, said.TextTransparency = 0, 0
	task.delay(seconds, function()
		if token == mine then
			TweenService:Create(who, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			TweenService:Create(said, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end)
end

local function hasTake(id: string): boolean
	local a = (Config.CINEMA :: any).Voice[id]
	return typeof(a) == "string" and a ~= ""
end

local function onSay(id: string, at: BasePart?, opts: any)
	local line = G.Lines[id]
	if not line then
		return
	end
	opts = opts or {}
	local g = if opts.g == "F" or opts.g == "M" then opts.g else "N"
	local cast = opts.cast or line.Cast
	if cast == "Player" then
		cast = "Player_" .. g
	end
	-- the recorded take: the helper's own (opts.take), the speaker's story voice (_F/_M/_N), or the plain id
	local keys: { string } = {}
	if opts.take then
		table.insert(keys, opts.take)
	end
	table.insert(keys, id .. "_" .. g)
	table.insert(keys, id)
	local played = false
	for _, key in keys do
		if hasTake(key) then
			Voice.Stop()
			played = CineSound.Line(key, at, line.Radio == true)
			if played then
				break
			end
		end
	end
	if not played then
		CineSound.StopLine()
		Voice.Say(cast, Voice.Fill(line.Say), { priority = 2, at = at, crackle = line.Radio == true, maxWait = 3 })
	end
	local name = if line.Radio then (if cast == "Lou" then "Captain Lou" else cast) .. " · radio" else opts.who or ""
	local words = #string.split(line.Say, " ")
	caption(name, Voice.Fill(line.Text), words / G.WordsPerSecond + 0.6)
end

-- Give / Bye ------------------------------------------------------------------------------------------------------
local offer = Instance.new("Frame")
offer.AnchorPoint = Vector2.new(0.5, 1)
offer.Position = UDim2.new(0.5, 0, 1, -240)
offer.Size = UDim2.new(0, 300, 0, 70)
offer.BackgroundTransparency = 1
offer.Visible = false
offer.Parent = gui
game:GetService("CollectionService"):AddTag(offer, "ToastAvoid") -- toasts sit above Give / Bye (Toast.luau)
local function button(text: string, x: number, kind: string): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 140, 0, 64)
	b.Position = UDim2.new(0, x, 0, 0)
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.Parent = offer
	pcall(UiTheme.Button, b, kind)
	return b
end
local give = button("Give", 0, "go")
local bye = button("Bye", 160, "off")
local offerNpc: Model? = nil
local offerToken = 0

local function closeOffer()
	offer.Visible = false
	offerNpc = nil
	if GuiService.SelectedObject == give or GuiService.SelectedObject == bye then
		GuiService.SelectedObject = nil
	end
end
give.Activated:Connect(function()
	if offerNpc then
		remote:FireServer("Give", offerNpc)
	end
	closeOffer()
end)
bye.Activated:Connect(closeOffer)

local function onOffer(npc: Model, icon: string)
	offerNpc = npc
	give.Text = icon .. " Give"
	offer.Visible = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = give -- controller: A gives, move right for Bye
	end
	offerToken += 1
	local mine = offerToken
	task.spawn(function() -- walks away or waits too long: the offer goes
		local t = os.clock()
		while offer.Visible and offerToken == mine do
			local root = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
			local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not (root and me) or (root.Position - me.Position).Magnitude > G.TradeDistance or os.clock() - t > 12 then
				closeOffer()
				break
			end
			task.wait(0.3)
		end
	end)
end

remote.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any)
	if what == "Say" then
		onSay(a, b, c)
	elseif what == "Offer" then
		onOffer(a, b)
	end
end)
