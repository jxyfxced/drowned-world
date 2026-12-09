--!strict
-- Inventory panel on G (design.md §8 "Inventory (G)"). Display only: lists every item you hold,
-- read from the Player attributes "Item_<Name>" that InventoryService sets on the server.
-- B-AI bag slots: the title shows "Bag used/slots" (Player attributes BagUsed / BagSlots); each row has a 🗑 button
-- that asks the server to throw the stack away (Remotes.BagRequest "Drop"); toasts for "Bag full!" (BagFullCount)
-- and for a backpack found (Config.BAG_PACKS).
-- TODO(brother): item icons and final panel art (docs/art-needed.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local bagRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BagRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local ROW_H = 30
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
panel.Size = UDim2.fromOffset(320, 70 + MAX_ROWS * ROW_H)
panel.Parent = gui
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo"))
UiTheme.Skin(gui, panel, "Bag", "🎒", function()
	gui.Enabled = false
end)
-- Weapons and armor are worn (GearService): shown with "worn", no throw-away button.
local worn: { [string]: boolean } = {}
for _, list in { Config.GEAR_WEAPONS, Config.GEAR_ARMOR } :: { { any } } do
	for _, g in list do
		worn[g.Name] = true
	end
end

local title = Instance.new("TextLabel")
title.Position = UDim2.fromOffset(0, 26) -- under the ribbon: "Bag 5/14"
title.Size = UDim2.new(1, 0, 0, 22)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.TextColor3 = UiTheme.SOFT
title.Text = "Inventory (G)"
title.Parent = panel

local list = Instance.new("Frame")
list.Name = "List"
list.Position = UDim2.fromOffset(16, 54)
list.Size = UDim2.new(1, -32, 1, -62)
list.BackgroundTransparency = 1
list.Parent = panel

local empty = Instance.new("TextLabel")
empty.Size = UDim2.new(1, 0, 0, ROW_H * 2)
empty.BackgroundTransparency = 1
empty.Font = Enum.Font.Gotham
empty.TextSize = 16
empty.TextColor3 = Color3.fromRGB(220, 235, 245)
empty.TextXAlignment = Enum.TextXAlignment.Left
empty.TextYAlignment = Enum.TextYAlignment.Top
empty.TextWrapped = true
empty.Text = "Empty. Hook debris from the sea (aim + F)."
empty.Parent = list

local packs: { [string]: { Title: string, Icon: string, Slots: number } } = {}
for _, pack in Config.BAG_PACKS do
	packs[pack.Item] = pack
end

-- Toast under the middle of the screen (outside the panel, so it shows with the panel closed).
local toastGui = Instance.new("ScreenGui")
toastGui.Name = "BagToast"
toastGui.ResetOnSpawn = false
toastGui.DisplayOrder = 5
toastGui.Parent = player:WaitForChild("PlayerGui")
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, -290)
toast.Size = UDim2.fromOffset(360, 34)
toast.BackgroundColor3 = Color3.fromRGB(10, 25, 40)
toast.BackgroundTransparency = 0.25
toast.Font = Enum.Font.GothamBold
toast.TextSize = 18
toast.TextColor3 = Color3.fromRGB(255, 230, 120)
toast.Visible = false
toast.Parent = toastGui
Instance.new("UICorner").Parent = toast
local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(2.5, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local rows: { Frame } = {}
local function refresh()
	local used = player:GetAttribute("BagUsed")
	local slots = player:GetAttribute("BagSlots")
	title.Text = if typeof(used) == "number" and typeof(slots) == "number"
		then `{used} of {slots} slots used`
		else ""
	local items = {}
	for attribute, value in player:GetAttributes() do
		if attribute:sub(1, 5) == "Item_" and typeof(value) == "number" and value > 0 then
			table.insert(items, { name = attribute:sub(6), count = value })
		end
	end
	table.sort(items, function(a, b)
		-- packs first, then by name
		if (packs[a.name] ~= nil) ~= (packs[b.name] ~= nil) then
			return packs[a.name] ~= nil
		end
		return a.name < b.name
	end)
	for _, row in rows do
		row:Destroy()
	end
	table.clear(rows)
	empty.Visible = #items == 0
	for i, item in items do
		if i > MAX_ROWS then
			break
		end
		local pack = packs[item.name]
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, ROW_H - 4)
		row.Position = UDim2.fromOffset(0, (i - 1) * ROW_H)
		row.Parent = list
		UiTheme.Row(row)
		local label = Instance.new("TextLabel")
		label.Position = UDim2.fromOffset(8, 0)
		label.Size = UDim2.new(1, -44, 1, 0)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 16
		label.TextColor3 = if pack then Color3.fromRGB(255, 230, 120) else Color3.fromRGB(220, 235, 245)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = if pack then `{pack.Icon} {pack.Title} (no slot)`
			elseif worn[item.name] then `{ItemInfo.Label(item.name)}  (worn)`
			else `{ItemInfo.Label(item.name)}  ×{item.count}`
		label.Parent = row
		if not pack and not worn[item.name] then
			local drop = Instance.new("TextButton")
			drop.Name = "Drop"
			drop.AnchorPoint = Vector2.new(1, 0.5)
			drop.Position = UDim2.new(1, 0, 0.5, 0)
			drop.Size = UDim2.fromOffset(28, ROW_H - 4)
			drop.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
			drop.Font = Enum.Font.GothamBold
			drop.TextSize = 14
			drop.TextColor3 = Color3.fromRGB(255, 235, 235)
			drop.Text = "🗑"
			drop.Parent = row
			Instance.new("UICorner").Parent = drop
			local armed = false
			drop.Activated:Connect(function()
				if not armed then -- first tap arms it, second tap throws the stack away
					armed = true
					drop.Text = "?"
					drop.BackgroundColor3 = Color3.fromRGB(170, 50, 50)
					task.delay(2, function()
						if drop.Parent then
							armed = false
							drop.Text = "🗑"
							drop.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
						end
					end)
					return
				end
				bagRequest:FireServer("Drop", item.name)
			end)
		end
		table.insert(rows, row)
	end
end

player.AttributeChanged:Connect(function(attribute)
	if attribute == "BagFullCount" then
		showToast("🎒 Bag full! Throw something away (G)")
		return
	end
	local name = attribute:sub(6)
	if attribute:sub(1, 5) == "Item_" and packs[name] and (player:GetAttribute(attribute) :: number?) == 1 then
		showToast(`{packs[name].Icon} Found a {packs[name].Title}! Bag: {packs[name].Slots} slots`)
	end
	if gui.Enabled and (attribute:sub(1, 5) == "Item_" or attribute == "BagUsed" or attribute == "BagSlots") then
		refresh()
	end
end)
bagRequest.OnClientEvent:Connect(function(action, ok, info)
	if action == "Drop" and ok and typeof(info) == "string" then
		showToast(`Threw away the {info}`)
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
