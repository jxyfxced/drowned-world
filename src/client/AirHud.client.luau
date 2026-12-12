--!strict
-- Your air underwater (AirService owns it; this only draws it). A ring of bubbles beside your head, shown only while
-- the air is not full: one bubble pops per tenth used, no numbers (2026-12-11 diving: "a bubble ring near the
-- character"). Under Config.DIVE.LowAir the bubbles turn red and an edge cue at the top says swim up (EdgeWarn);
-- with no air left the screen edge pulses red while you lose health.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))

local player = Players.LocalPlayer
local COUNT = 10
local BLUE = Color3.fromRGB(150, 225, 255)
local RED = Color3.fromRGB(255, 95, 85)
local RED_PULSE = Color3.fromRGB(255, 70, 60)

local board = Instance.new("BillboardGui")
board.Name = "AirRing"
board.Size = UDim2.fromOffset(70, 70)
board.StudsOffset = Vector3.new(2.4, 0.6, 0)
board.AlwaysOnTop = true
board.LightInfluence = 0
board.ResetOnSpawn = false
board.Enabled = false
board.Parent = player:WaitForChild("PlayerGui")

local bubbles: { Frame } = {}
local pops: { [Frame]: Tween } = {} -- a bubble's pop, cancelled if the air comes back first
for i = 1, COUNT do
	-- Bubble 1 at the top, going round clockwise; they pop from the last one back to the first.
	local a = math.rad(-90 + (i - 1) * 360 / COUNT)
	local b = Instance.new("Frame")
	b.Name = "Bubble" .. i
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(0.5, math.cos(a) * 26, 0.5, math.sin(a) * 26)
	b.Size = UDim2.fromOffset(15, 15)
	b.BackgroundColor3 = BLUE
	b.BackgroundTransparency = 0.15
	b.Parent = board
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(1, 1, 1)
	s.Thickness = 2
	s.Parent = b
	local shine = Instance.new("Frame") -- the little white glint that makes it read as a bubble
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.Position = UDim2.fromScale(0.22, 0.18)
	shine.Size = UDim2.fromScale(0.32, 0.32)
	shine.Parent = b
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(1, 0)
	sc.Parent = shine
	table.insert(bubbles, b)
end

local shown = COUNT
local low = false
local empty = false

local function attach()
	local char = player.Character
	board.Adornee = char and char:FindFirstChild("Head") :: BasePart?
end
player.CharacterAdded:Connect(function(char)
	char:WaitForChild("Head", 10)
	attach()
end)
attach()

-- Red pulse at the edges every 1.5 s while you have no air (the server is taking health).
task.spawn(function()
	while true do
		task.wait(1.5)
		if empty and player:GetAttribute("InCutscene") == nil then
			EdgeWarn.Pulse(RED_PULSE)
		end
	end
end)

local function update()
	local air = player:GetAttribute("Air")
	local max = player:GetAttribute("AirMax")
	if typeof(air) ~= "number" or typeof(max) ~= "number" or max <= 0 then
		board.Enabled = false
		return
	end
	local share = math.clamp(air / max, 0, 1)
	board.Enabled = share < 0.999 and board.Adornee ~= nil
	local want = math.ceil(share * COUNT - 0.001)
	if want ~= shown then
		for i, b in bubbles do
			if i <= want then
				local t = pops[b]
				if t then
					t:Cancel()
					pops[b] = nil
				end
				b.Visible = true
				b.Size = UDim2.fromOffset(15, 15)
			elseif i <= shown then
				-- pop: grow a little and vanish (unless the air came back meanwhile)
				local t = TweenService:Create(b, TweenInfo.new(0.15), { Size = UDim2.fromOffset(22, 22) })
				pops[b] = t
				t:Play()
				task.delay(0.15, function()
					if pops[b] == t then
						pops[b] = nil
					end
					if i > shown then
						b.Visible = false
					end
				end)
			end
		end
		shown = want
	end
	local nowLow = share < Config.DIVE.LowAir and player:GetAttribute("Underwater") == true
	if nowLow ~= low then
		low = nowLow
		for _, b in bubbles do
			b.BackgroundColor3 = if low then RED else BLUE
		end
		if low then
			-- no place in the world: sits at the top edge, where the surface is
			EdgeWarn.Show("AirLow", { icon = "⬆️", color = Color3.fromRGB(120, 220, 255), topIfLost = true, word = "Swim up", pulse = RED_PULSE })
		else
			EdgeWarn.Hide("AirLow")
		end
	end
	empty = share <= 0 and player:GetAttribute("Underwater") == true
end
player:GetAttributeChangedSignal("Air"):Connect(update)
player:GetAttributeChangedSignal("AirMax"):Connect(update)
player:GetAttributeChangedSignal("Underwater"):Connect(update)
update()
