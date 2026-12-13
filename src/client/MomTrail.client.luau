--!strict
-- Mom's trail (A-AI 2026-12-12; docs/story.md "Mom's story", brother A: "Mix 1 and 2"). Display only.
-- When your crew reaches a place in Config.MOM.Trail (Remotes.Discovery "Found", DiscoveryService), the thing Mom left
-- there pops up as a paper card (big picture + a few words), and her radio line plays in her voice (Voice "Mom").
-- The ❤️ count in the goals bar (RunGoals, raft attribute MomTrail) goes up at the same time. When the whole trail is
-- found, she says Config.MOM.Done. Cards wait while a cutscene plays.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local Voice = require(script.Parent:WaitForChild("Voice"))

local player = Players.LocalPlayer
local rafts = workspace:WaitForChild("Rafts")
local M = Config.MOM

local total = 0
for _ in M.Trail do
	total += 1
end

local gui = Instance.new("ScreenGui")
gui.Name = "MomTrail"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 7
gui.Parent = player:WaitForChild("PlayerGui")

-- A paper card, a little crooked, like a note pinned up (things look like what they are)
local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.3)
card.Size = UDim2.fromScale(0.42, 0.18)
card.Rotation = -3
card.BackgroundColor3 = Color3.fromRGB(252, 243, 220)
card.Visible = false
card.Parent = gui
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(460, 150)
limit.MinSize = Vector2.new(260, 90)
limit.Parent = card
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = card
local edge = Instance.new("UIStroke")
edge.Color = Color3.fromRGB(200, 170, 120)
edge.Thickness = 3
edge.Parent = card
local scale = Instance.new("UIScale")
scale.Parent = card

local pic = Instance.new("TextLabel")
pic.Name = "Pic"
pic.BackgroundTransparency = 1
pic.Position = UDim2.fromScale(0.03, 0.08)
pic.Size = UDim2.fromScale(0.25, 0.84)
pic.TextScaled = true
pic.Font = Enum.Font.GothamBold
pic.Parent = card

local function words(name: string, y: number, h: number, color: Color3, font: Enum.Font): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromScale(0.3, y)
	t.Size = UDim2.fromScale(0.67, h)
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Font = font
	t.TextColor3 = color
	t.Parent = card
	return t
end
local thing = words("Thing", 0.1, 0.48, Color3.fromRGB(200, 40, 70), Enum.Font.FredokaOne)
local said = words("Said", 0.6, 0.3, Color3.fromRGB(70, 55, 40), Enum.Font.GothamBold)

local queue: { { any } } = {}
local busy = false

local function crewRaft(): Instance?
	local leaderId = player:GetAttribute("CrewLeaderId")
	return (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
end

local function show(icon: string, text: string, line: string)
	while player:GetAttribute("InCutscene") ~= nil do
		task.wait(0.5)
	end
	pic.Text = icon
	thing.Text = text
	said.Text = "📻 Mom: " .. Voice.Fill(line)
	card.Visible = true
	scale.Scale = 0.5
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	Voice.Say("Mom", line, { priority = 3, maxWait = 6 })
	task.wait(M.CardSeconds)
	card.Visible = false
	task.wait(0.4)
end

local function pump()
	if busy then
		return
	end
	busy = true
	while #queue > 0 do
		local item = table.remove(queue, 1) :: { any }
		show(item[1], item[2], item[3])
	end
	busy = false
end

-- Mom's "all found" line once per run (a/npc-voices: it replayed on every later find)
local doneShown = false

local function onFound(title: string)
	local k = M.Trail[title]
	if not k then
		return
	end
	table.insert(queue, { k.Icon, k.Thing, k.Line })
	task.delay(0.3, function()
		local raft = crewRaft()
		local count = if raft then tonumber(raft:GetAttribute("MomTrail")) or 0 else 0
		if count < total then
			doneShown = false -- a new run
		elseif not doneShown then
			doneShown = true
			table.insert(queue, { "❤️", "Mom's trail: all found!", M.Done })
		end
		task.spawn(pump)
	end)
end

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Discovery", 30)
if remote and remote:IsA("RemoteEvent") then
	remote.OnClientEvent:Connect(function(kind: any, data: any)
		if kind == "Found" and typeof(data) == "table" and typeof(data.Title) == "string" then
			onFound(data.Title)
		end
	end)
end
