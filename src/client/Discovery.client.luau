--!strict
-- Crew discovery feed (DiscoveryService). "🏢 You found Seashell Apartments!" / "🏢 Sam found Seashell Apartments!",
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
-- Under the top-right stack: mini map, places/bosses counter, menu button row (brother A 2026-12-11, HudLayout).
local function besideMap()
	local cam = workspace.CurrentCamera
	local h = if cam then cam.ViewportSize.Y else 720
	local f = math.clamp(h / 560, 0.7, 1)
	local px = (Config :: any).MinimapPx(h)
	local inset = if gui.IgnoreGuiInset then game:GetService("GuiService"):GetGuiInset().Y else 0 -- this screen starts under the Roblox bar
	list.Position = UDim2.new(1, -16, 0, math.floor(inset + Config.MINIMAP.Top + px + 8 + 44 * f + 10 + 80 * f + 6))
end
besideMap()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(besideMap)
end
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
	-- Phone (short screen): no feed column on the right (it ran into the action buttons); one toast at a time instead.
	local Toast = require(script.Parent:WaitForChild("Toast"))
	if Toast.IsShort() then
		Toast.Queue(string.format("%s %s found %s!", tostring(info.Icon or "📍"), if info.Mine then "You" else tostring(info.By), tostring(info.Title)),
			2.2, if info.Mine then Color3.fromRGB(255, 226, 120) else nil)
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
	line.TextStrokeColor3 = Color3.fromRGB(43, 43, 49)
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
