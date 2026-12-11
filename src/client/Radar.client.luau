--!strict
-- Radars (brother A 2026-12-10). Display only, read from the bag (player attributes "Item_Radar" /
-- "Item_MilitaryRadar"; found by breaking into places, Config.LOOT_PLACE_DROPS).
--  * Radar: a round screen on the right with how many people are in this game.
--  * Army Radar (rare): the same screen also shows where everyone is: a dot per player around you (your crew green,
--    others white), turning with your view so "up" is where you look. Further than Config.RADAR_RANGE sits on the edge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local SIZE = 120

local gui = Instance.new("ScreenGui")
gui.Name = "Radar"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local screen = Instance.new("Frame")
screen.AnchorPoint = Vector2.new(0, 0)
screen.Position = UDim2.new(0, 16, 0.43, 0) -- left, under the survival bars (the top-right corner is the mini map's)
screen.Size = UDim2.fromOffset(SIZE, SIZE)
screen.BackgroundColor3 = Color3.fromRGB(14, 46, 32)
screen.BackgroundTransparency = 0.15
screen.ClipsDescendants = true
screen.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = screen
local rim = Instance.new("UIStroke")
rim.Color = Color3.fromRGB(120, 255, 160)
rim.Thickness = 3
rim.Parent = screen
for _, r in { 0.33, 0.66 } do -- range rings
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(r, r)
	ring.BackgroundTransparency = 1
	ring.Parent = screen
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = ring
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(80, 200, 120)
	s.Transparency = 0.5
	s.Parent = ring
end
-- the sweeping beam: a thin bar from the middle that turns
local beam = Instance.new("Frame")
beam.AnchorPoint = Vector2.new(0.5, 1)
beam.Position = UDim2.fromScale(0.5, 0.5)
beam.Size = UDim2.new(0, 3, 0.5, 0)
beam.BackgroundColor3 = Color3.fromRGB(150, 255, 180)
beam.BackgroundTransparency = 0.35
beam.BorderSizePixel = 0
beam.Parent = screen
local pivot = Instance.new("UIGradient") -- fades toward the middle
pivot.Rotation = 90
pivot.Transparency = NumberSequence.new(0, 0.9)
pivot.Parent = beam
local me = Instance.new("TextLabel") -- you: a little arrow in the middle
me.AnchorPoint = Vector2.new(0.5, 0.5)
me.Position = UDim2.fromScale(0.5, 0.5)
me.Size = UDim2.fromOffset(18, 18)
me.BackgroundTransparency = 1
me.Text = "▲"
me.TextColor3 = Color3.fromRGB(255, 230, 90)
me.TextScaled = true
me.Font = Enum.Font.GothamBold
me.ZIndex = 3
me.Parent = screen

local count = Instance.new("TextLabel") -- how many people are here, under the screen
count.AnchorPoint = Vector2.new(0.5, 0)
count.Position = UDim2.new(0.5, 0, 1, 4)
count.Size = UDim2.fromOffset(SIZE, 30)
count.BackgroundTransparency = 1
count.Font = Enum.Font.FredokaOne
count.TextColor3 = Color3.new(1, 1, 1)
count.TextScaled = true
count.Parent = screen
local countStroke = Instance.new("UIStroke")
countStroke.Thickness = 2.5
countStroke.Parent = count
screen.ClipsDescendants = false -- the count sits under the round screen; dots clamp to the rim themselves

local dots: { [Player]: Frame } = {}
local function dotFor(p: Player): Frame
	local d = dots[p]
	if not d then
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(10, 10)
		f.BorderSizePixel = 0
		f.ZIndex = 2
		f.Parent = screen
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		local s = Instance.new("UIStroke")
		s.Thickness = 1.5
		s.Parent = f
		dots[p] = f
		d = f
	end
	return d :: Frame
end
Players.PlayerRemoving:Connect(function(p)
	if dots[p] then
		dots[p]:Destroy()
		dots[p] = nil
	end
end)

local function has(item: string): boolean
	local n = player:GetAttribute("Item_" .. item)
	return typeof(n) == "number" and n > 0
end

local sweep = 0
RunService.RenderStepped:Connect(function(dt)
	local army = has("MilitaryRadar")
	local on = army or has("Radar")
	gui.Enabled = on and player:GetAttribute("InCutscene") == nil
	if not gui.Enabled then
		return
	end
	local all = Players:GetPlayers()
	count.Text = `👥 {#all}`
	sweep = (sweep + dt * 120) % 360
	beam.Rotation = sweep
	local cam = workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-look.Z, 0, look.X)
	local myCrew = player:GetAttribute("CrewId")
	for _, p in all do
		if p == player then
			continue
		end
		local other = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local d = dotFor(p)
		d.Visible = army and root ~= nil and other ~= nil
		if d.Visible and root and other then
			local off = other.Position - root.Position
			local x, y = off:Dot(right), -off:Dot(look) -- screen: right is right, ahead is up
			local v = Vector2.new(x, y) / Config.RADAR_RANGE
			if v.Magnitude > 0.92 then
				v = v.Unit * 0.92
			end
			d.Position = UDim2.fromScale(0.5 + v.X * 0.5, 0.5 + v.Y * 0.5)
			local crew = myCrew ~= nil and p:GetAttribute("CrewId") == myCrew
			d.BackgroundColor3 = if crew then Color3.fromRGB(90, 255, 120) else Color3.new(1, 1, 1)
		end
	end
end)
