--!strict
-- Fish logbook on H (design.md §8 "Logbook/Fish Index (H)"). Every species is listed; ones you have
-- never caught show as "???" (Fisch-style). "Eat" asks the server to eat one raw fish.
-- Reads Player attributes "Fish_<Name>" (times caught) and "Item_<Name>" (how many you hold).
-- TODO(brother): fish pictures, waterlogged-journal look (docs/ideas.md #2 "Ship's log").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FishingRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))

type FishType = { Weight: number, Food: number, Time: string }
local fishTypes = Config.FISH_TYPES :: { [string]: FishType }

-- Common first.
local order = {}
for name in fishTypes do
	table.insert(order, name)
end
table.sort(order, function(a, b)
	return fishTypes[a].Weight > fishTypes[b].Weight
end)

local gui = Instance.new("ScreenGui")
gui.Name = "FishLogbook"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(400, 70 + #order * 40)
panel.Parent = gui
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
UiTheme.Skin(gui, panel, "Fish Book", "🐟", function()
	gui.Enabled = false
end)
UiTheme.Story(panel, "tide") -- looks like the real thing in the story (UiTheme.Story)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 36)
title.BackgroundTransparency = 1
title.Text = "Fish Logbook  (H)"
title.Visible = false -- the ribbon shows the name
title.TextColor3 = Color3.fromRGB(245, 225, 180)
title.Font = Enum.Font.GothamBlack
title.TextSize = 20
title.Parent = panel

local rows: { [string]: { name: TextLabel, info: TextLabel, eat: TextButton } } = {}

for i, fishName in order do
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(14, 34 + (i - 1) * 40)
	row.Size = UDim2.new(1, -28, 0, 36)
	UiTheme.Row(row)
	row.Parent = panel

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Position = UDim2.fromOffset(8, 0)
	nameLabel.Size = UDim2.new(0, 110, 1, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextColor3 = Color3.fromRGB(245, 235, 210)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 16
	nameLabel.Parent = row

	local info = Instance.new("TextLabel")
	info.Position = UDim2.fromOffset(120, 0)
	info.Size = UDim2.new(1, -200, 1, 0)
	info.BackgroundTransparency = 1
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextColor3 = Color3.fromRGB(200, 190, 165)
	info.Font = Enum.Font.Gotham
	info.TextSize = 14
	info.Parent = row

	local eat = Instance.new("TextButton")
	eat.AnchorPoint = Vector2.new(1, 0.5)
	eat.Position = UDim2.new(1, -4, 0.5, 0)
	eat.Size = UDim2.fromOffset(70, 24)
	eat.BackgroundColor3 = Color3.fromRGB(90, 140, 70)
	eat.TextColor3 = Color3.fromRGB(255, 255, 255)
	eat.Font = Enum.Font.GothamBold
	eat.TextSize = 14
	eat.Parent = row
	eat.Activated:Connect(function()
		requestEvent:FireServer("Eat", fishName)
	end)

	rows[fishName] = { name = nameLabel, info = info, eat = eat }
end

local function count(attr: string): number
	local v = player:GetAttribute(attr)
	return if typeof(v) == "number" then v else 0
end

local function refresh()
	for fishName, row in rows do
		local caught = count("Fish_" .. fishName)
		local have = count("Item_" .. fishName)
		local fish = fishTypes[fishName]
		local when = if fish.Time == "Any" then "day + night" else fish.Time:lower()
		if caught > 0 then
			row.name.Text = ItemInfo.Get(fishName).Title
			row.info.Text = ("caught %d · %s · +%d food"):format(caught, when, fish.Food)
		else
			row.name.Text = "???"
			row.info.Text = "not caught yet · " .. when
		end
		row.eat.Visible = have > 0
		row.eat.Text = ("Eat (%d)"):format(have)
	end
end

player.AttributeChanged:Connect(function(attr)
	if attr:sub(1, 5) == "Fish_" or attr:sub(1, 5) == "Item_" then
		refresh()
	end
end)
refresh()

local function toggle()
	gui.Enabled = not gui.Enabled
end
HudBus.Register("Logbook", toggle)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.H then
		toggle()
	end
end)
