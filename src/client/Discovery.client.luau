--!strict
-- Crew discovery feed (DiscoveryService). "🏢 You found Palmetto Courts!" / "🏢 Sam found Palmetto Courts!",
-- on the right side, a few seconds each, then fades. Only your crew's finds reach you (the server picks who).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Discovery") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "DiscoveryFeed"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local list = Instance.new("Frame")
list.Name = "List"
list.AnchorPoint = Vector2.new(1, 0)
list.Position = UDim2.new(1, -16, 0, Config.DISCOVERY_FEED_TOP)
list.Size = UDim2.fromOffset(340, 200)
list.BackgroundTransparency = 1
list.Parent = gui
local layout = Instance.new("UIListLayout")
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 4)
layout.Parent = list

local order = 0
remote.OnClientEvent:Connect(function(kind: string, info: any)
	if kind ~= "Found" or typeof(info) ~= "table" then
		return
	end
	order += 1
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.LayoutOrder = order
	line.Size = UDim2.fromOffset(340, 26)
	line.BackgroundTransparency = 1
	line.Font = Enum.Font.FredokaOne
	line.TextSize = 20
	line.TextXAlignment = Enum.TextXAlignment.Right
	line.TextColor3 = if info.Mine then Color3.fromRGB(255, 226, 120) else Color3.new(1, 1, 1)
	line.TextStrokeColor3 = Color3.fromRGB(20, 40, 70)
	line.TextStrokeTransparency = 0.35
	line.Text = string.format("%s %s found %s!", tostring(info.Icon or "📍"), if info.Mine then "You" else tostring(info.By), tostring(info.Title))
	line.Parent = list
	local kids = list:GetChildren()
	local lines = {}
	for _, c in kids do
		if c:IsA("TextLabel") then
			table.insert(lines, c)
		end
	end
	if #lines > 4 then
		table.sort(lines, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
	task.delay(Config.DISCOVERY_FEED_SECONDS, function()
		if line.Parent then
			local t = TweenService:Create(line, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 })
			t:Play()
			t.Completed:Wait()
			line:Destroy()
		end
	end)
end)
