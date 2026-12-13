--!strict
-- Boss upgrade idea 3 (story.md §4-up, brother A 2026-12-11 "yes for better bosses plan"): when a weak spot opens,
-- a huge bouncing "HIT!" arrow over it, so kids always know when and where to swing. A landed hit flashes the
-- screen and gives a small shake.
-- Weak spots: parts tagged BossWeakSpot with attribute Open (BossService: the Scoreboard's fuse boxes, Iggy Rex's
-- throat and tongue) and Big Sal's "Valve" (HoodBossService, workspace.HoodBosses). Display only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local GOLD = Color3.fromRGB(255, 214, 40)
local RED = Color3.fromRGB(235, 50, 40)

local function openSpots(): { BasePart }
	local out = {}
	for _, p in CollectionService:GetTagged("BossWeakSpot") do
		if p:IsA("BasePart") and p:GetAttribute("Open") == true and p:IsDescendantOf(workspace) then
			table.insert(out, p)
		end
	end
	local hood = workspace:FindFirstChild("HoodBosses")
	for _, sal in if hood then hood:GetChildren() else {} do
		local valve = sal:FindFirstChild("Valve", true)
		if valve and valve:IsA("BasePart") and valve:GetAttribute("Open") == true then
			table.insert(out, valve)
		end
	end
	return out
end

local function makeArrow(part: BasePart): BillboardGui
	local b = Instance.new("BillboardGui")
	b.Name = "HitArrow"
	b.Adornee = part
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Size = UDim2.fromOffset(150, 170)
	b.StudsOffsetWorldSpace = Vector3.new(0, part.Size.Y / 2 + 4, 0)
	b.MaxDistance = 400
	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.Size = UDim2.fromScale(1, 0.45)
	word.Text = "HIT!"
	word.Font = Enum.Font.FredokaOne
	word.TextScaled = true
	word.TextColor3 = GOLD
	word.TextStrokeColor3 = RED
	word.TextStrokeTransparency = 0
	word.Parent = b
	local arrow = Instance.new("TextLabel")
	arrow.Name = "Arrow"
	arrow.BackgroundTransparency = 1
	arrow.Position = UDim2.fromScale(0, 0.4)
	arrow.Size = UDim2.fromScale(1, 0.6)
	arrow.Text = "▼"
	arrow.Font = Enum.Font.GothamBlack
	arrow.TextScaled = true
	arrow.TextColor3 = GOLD
	arrow.TextStrokeColor3 = RED
	arrow.TextStrokeTransparency = 0
	arrow.Parent = b
	b.Parent = player:WaitForChild("PlayerGui")
	return b
end

local arrows: { [BasePart]: BillboardGui } = {}
local lastScan = -math.huge
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if now - lastScan >= 0.2 then
		lastScan = now
		local open: { [BasePart]: boolean } = {}
		for _, p in openSpots() do
			open[p] = true
			if not arrows[p] then
				arrows[p] = makeArrow(p)
			end
		end
		for p, b in arrows do
			if not open[p] then
				b:Destroy()
				arrows[p] = nil
			end
		end
	end
	-- bounce: up and down, and a little bigger/smaller
	local t = now * 6
	local bob = math.abs(math.sin(t))
	for p, b in arrows do
		b.StudsOffsetWorldSpace = Vector3.new(0, p.Size.Y / 2 + 3 + bob * 3, 0)
		local s = 1 + bob * 0.15
		b.Size = UDim2.fromOffset(150 * s, 170 * s)
	end
end)

-- A landed hit: a white flash and a short shake.
local flashGui = Instance.new("ScreenGui")
flashGui.Name = "HitFlash"
flashGui.IgnoreGuiInset = true
flashGui.ResetOnSpawn = false
flashGui.DisplayOrder = 15
flashGui.Parent = player:WaitForChild("PlayerGui")
local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(255, 250, 220)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.Parent = flashGui

local shakeUntil = 0
local function landed()
	flash.BackgroundTransparency = 0.45
	TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	shakeUntil = os.clock() + 0.25
end
RunService:BindToRenderStep("BossHitShake", Enum.RenderPriority.Camera.Value + 1, function()
	local left = shakeUntil - os.clock()
	local cam = workspace.CurrentCamera
	if left > 0 and cam then
		local a = left * 1.2
		cam.CFrame *= CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
	end
end)

-- Loot fountain (story.md §4-up idea 6): ("Fountain", from: Vector3, reward: {item = amount}). Each item bursts up out
-- of the boss as a glowing token with its picture, lands on the deck, then flies to you and pops. Display only: the
-- server already put the items in the bag.
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local function fountain(from: Vector3, reward: { [string]: number })
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local tokens = {}
	for item, amount in reward do
		for _ = 1, math.clamp(math.floor(amount), 1, 4) do
			table.insert(tokens, item)
		end
	end
	for i, item in tokens do
		if i > 18 then
			break
		end
		task.delay(i * 0.08, function()
			local p = Instance.new("Part")
			p.Name = "LootToken"
			p.Size = Vector3.new(0.5, 0.5, 0.5)
			p.Transparency = 1 -- the token is its picture (a white badge with a gold rim), not a ball
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Position = from
			p.Parent = workspace
			local b = Instance.new("BillboardGui")
			b.Size = UDim2.fromOffset(54, 54)
			b.AlwaysOnTop = true
			b:SetAttribute("KeepBox", true) -- UiStyle keeps the white badge
			b.Adornee = p
			b.Parent = p
			local pic = Instance.new("TextLabel")
			pic.Size = UDim2.fromScale(1, 1)
			pic.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			pic.Text = ""
			pic.TextScaled = true
			pic.Parent = b
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = pic
			local rim = Instance.new("UIStroke")
			rim.Color = GOLD
			rim.Thickness = 3
			rim.Parent = pic
			Icons.Put(pic, item, 6)
			-- up and out in a fountain, down onto the deck around you
			local land = root.Position + Vector3.new(math.random(-9, 9), -2, math.random(-9, 9))
			local up = 1.1
			local t0 = os.clock()
			while os.clock() - t0 < up do
				local a = (os.clock() - t0) / up
				p.Position = from:Lerp(land, a) + Vector3.new(0, math.sin(a * math.pi) * 22, 0)
				RunService.RenderStepped:Wait()
			end
			task.wait(0.5 + math.random() * 0.4)
			-- then to you
			local start = p.Position
			t0 = os.clock()
			while os.clock() - t0 < 0.35 and root.Parent do
				p.Position = start:Lerp(root.Position, (os.clock() - t0) / 0.35)
				RunService.RenderStepped:Wait()
			end
			p:Destroy()
		end)
	end
end

local function onReply(action: any, ok: any, extra: any)
	if action == "Hit" and ok == true then
		landed()
	elseif action == "Fountain" and typeof(ok) == "Vector3" and typeof(extra) == "table" then
		fountain(ok, extra)
	end
end
local boss = remotes:WaitForChild("BossRequest", 30)
if boss and boss:IsA("RemoteEvent") then
	boss.OnClientEvent:Connect(onReply)
end
task.spawn(function()
	local hood = remotes:WaitForChild("HoodBoss", 30)
	if hood and hood:IsA("RemoteEvent") then
		hood.OnClientEvent:Connect(onReply)
	end
end)
task.spawn(function()
	local lid = remotes:WaitForChild("BigLid", 30) -- Big Lid's keyhole (BigLidService)
	if lid and lid:IsA("RemoteEvent") then
		lid.OnClientEvent:Connect(onReply)
	end
end)
task.spawn(function() -- Old Toot's stack (OldTootService): same Hit / Fountain replies
	local toot = remotes:WaitForChild("OldToot", 30)
	if toot and toot:IsA("RemoteEvent") then
		toot.OnClientEvent:Connect(onReply)
	end
end)
task.spawn(function() -- Neon, the underwater jelly (NeonService): same Hit / Fountain replies
	local neon = remotes:WaitForChild("Neon", 30)
	if neon and neon:IsA("RemoteEvent") then
		neon.OnClientEvent:Connect(onReply)
	end
end)

-- New phase (landmark attribute Phase goes up): a long shake, a red edge pulse and an angry cue at the screen edge on
-- the boss's side (EdgeWarn; brother A 2026-12-11: no big words mid-screen, it was "ANGRY!").
-- A helper steps in (landmark attribute HelperSaid): a speech card under the boss bar for a few seconds.
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))

local said = Instance.new("TextLabel")
said.Name = "HelperSaid"
said.AnchorPoint = Vector2.new(0.5, 0)
said.Position = UDim2.new(0.5, 0, 0, 215)
said.Size = UDim2.fromOffset(420, 40)
said.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
said.TextColor3 = Color3.fromRGB(40, 40, 50)
said.Font = Enum.Font.FredokaOne
said.TextScaled = true
said.Visible = false
said.Parent = flashGui
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0)
round.Parent = said
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 14)
pad.PaddingRight = UDim.new(0, 14)
pad.PaddingTop = UDim.new(0, 4)
pad.PaddingBottom = UDim.new(0, 4)
pad.Parent = said

local saidToken = 0
local function showSaid(text: string)
	saidToken += 1
	local mine = saidToken
	said.Text = text
	said.Visible = true
	task.delay(3.5, function()
		if saidToken == mine then
			said.Visible = false
		end
	end)
end

local function angry(m: Model)
	shakeUntil = os.clock() + 1.2
	EdgeWarn.Show("BossAngry", {
		icon = "💢",
		color = RED,
		at = function(): Vector3?
			return if m.Parent then m:GetPivot().Position else nil
		end,
		pulse = RED,
		seconds = 2.5,
	})
end

local function watch(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local phase = (m:GetAttribute("Phase") :: number?) or 1
	m:GetAttributeChangedSignal("Phase"):Connect(function()
		local now = (m:GetAttribute("Phase") :: number?) or 1
		if now > phase and m:GetAttribute("BossState") == "Fight" then
			angry(m :: Model)
		end
		phase = now
	end)
	m:GetAttributeChangedSignal("HelperSaidN"):Connect(function()
		local text = m:GetAttribute("HelperSaid")
		if typeof(text) == "string" and text ~= "" then
			showSaid(text)
		end
	end)
end
local setPieces = workspace:WaitForChild("SetPieces")
setPieces.ChildAdded:Connect(watch)
for _, m in setPieces:GetChildren() do
	watch(m)
end
