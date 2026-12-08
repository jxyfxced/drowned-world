--!strict
-- Inventory panel on G (design.md §8 "Inventory (G)"). Display only: lists every item you hold,
-- read from the Player attributes "Item_<Name>" that InventoryService sets on the server.
-- TODO(brother): item icons and final panel art (docs/art-needed.md).

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local ROW_H = 26
local MAX_ROWS = 14

local gui = Instance.new("ScreenGui")
gui.Name = "InventoryPanel"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(280, 48 + MAX_ROWS * ROW_H)
panel.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
panel.BackgroundTransparency = 0.15
panel.Parent = gui
Instance.new("UICorner").Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 32)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 18
title.TextColor3 = Color3.fromRGB(235, 245, 255)
title.Text = "Inventory (G)"
title.Parent = panel

local list = Instance.new("TextLabel")
list.Name = "List"
list.Position = UDim2.fromOffset(16, 40)
list.Size = UDim2.new(1, -32, 1, -48)
list.BackgroundTransparency = 1
list.Font = Enum.Font.Gotham
list.TextSize = 16
list.LineHeight = ROW_H / 16
list.TextColor3 = Color3.fromRGB(220, 235, 245)
list.TextXAlignment = Enum.TextXAlignment.Left
list.TextYAlignment = Enum.TextYAlignment.Top
list.TextWrapped = true
list.Parent = panel

local function refresh()
	local items = {}
	for attribute, value in player:GetAttributes() do
		if attribute:sub(1, 5) == "Item_" and typeof(value) == "number" and value > 0 then
			table.insert(items, { name = attribute:sub(6), count = value })
		end
	end
	table.sort(items, function(a, b)
		return a.name < b.name
	end)
	local lines = {}
	for i, item in items do
		if i > MAX_ROWS then
			break
		end
		table.insert(lines, `{item.name}  ×{item.count}`)
	end
	list.Text = if #lines > 0 then table.concat(lines, "\n") else "Empty. Hook debris from the sea (aim + F)."
end

player.AttributeChanged:Connect(function(attribute)
	if gui.Enabled and attribute:sub(1, 5) == "Item_" then
		refresh()
	end
end)
refresh()

local function toggle()
	gui.Enabled = not gui.Enabled
	if gui.Enabled then
		refresh()
	end
end
HudBus.Register("Inventory", toggle)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.G then
		toggle()
	end
end)
