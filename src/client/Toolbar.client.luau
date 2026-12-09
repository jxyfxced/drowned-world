--!strict
-- Tool hotbar (bottom-centre, brother A 2026-12-09: "things don't show up unless the item you're using is selected").
-- Slots: 1 Hook (always), 2 Hammer = build (always), 3 Rod (once you have a FishingRod), 4 Fight = your best
-- weapon (always; icon follows player attribute "Weapon", Weapon.client.luau swings it).
-- Pick with 1/2/3 or a tap/click; the same key again puts the tool away. HudBus state "Tool" = "Hook" | "Hammer" |
-- "Rod" | nil. Hook.client, Fishing.client, RaftBuild.client and MobileHud follow it: only the selected tool's
-- hints and buttons show. Client only; the server still checks every hook, cast and build request.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

type Tool = { Name: string, Icon: string, Label: string, Key: Enum.KeyCode, Needs: string? }
local TOOLS: { Tool } = {
	{ Name = "Hook", Icon = "⚓", Label = "Hook", Key = Enum.KeyCode.One },
	{ Name = "Hammer", Icon = "🔨", Label = "Build", Key = Enum.KeyCode.Two },
	{ Name = "Rod", Icon = "🎣", Label = "Fish", Key = Enum.KeyCode.Three, Needs = "Item_FishingRod" },
	{ Name = "Weapon", Icon = "🛶", Label = "Fight", Key = Enum.KeyCode.Four },
}

local SLOT = 64
local GAP = 8
local DARK = Color3.fromRGB(10, 25, 40)
local GOLD = Color3.fromRGB(255, 210, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "Toolbar"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.Name = "Hotbar"
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -12)
bar.Size = UDim2.fromOffset(#TOOLS * SLOT + (#TOOLS - 1) * GAP, SLOT)
bar.BackgroundTransparency = 1
bar.Parent = gui
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.Padding = UDim.new(0, GAP)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = bar

type Slot = { tool: Tool, button: TextButton, stroke: UIStroke }
local slots: { Slot } = {}

local function owned(tool: Tool): boolean
	if not tool.Needs then
		return true
	end
	local v = player:GetAttribute(tool.Needs)
	return typeof(v) == "number" and v >= 1
end

local function refresh()
	local current = HudBus.GetState("Tool")
	for i, slot in slots do
		local has = owned(slot.tool)
		slot.button.Visible = has
		local on = current == slot.tool.Name
		slot.stroke.Enabled = on
		slot.button.BackgroundTransparency = if on then 0.05 else 0.35
		slot.button.Size = UDim2.fromOffset(SLOT, if on then SLOT + 6 else SLOT)
	end
end

local function selectTool(name: string?)
	if HudBus.GetState("Tool") == name then
		name = nil -- the same tool again puts it away
	end
	HudBus.SetState("Tool", name)
end

for i, tool in TOOLS do
	local button = Instance.new("TextButton")
	button.Name = tool.Name
	button.LayoutOrder = i
	button.Size = UDim2.fromOffset(SLOT, SLOT)
	button.BackgroundColor3 = DARK
	button.AutoButtonColor = true
	button.Text = ""
	button.Parent = bar
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.new(1, 0, 0.62, 0)
	icon.Position = UDim2.fromOffset(0, 4)
	icon.Text = tool.Icon
	icon.TextScaled = true
	icon.Font = Enum.Font.GothamBold
	icon.Parent = button
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 1)
	label.Position = UDim2.new(0, 0, 1, -3)
	label.Size = UDim2.new(1, 0, 0, 16)
	label.Text = tool.Label
	label.TextColor3 = Color3.fromRGB(235, 245, 255)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 14
	label.Parent = button
	local key = Instance.new("TextLabel")
	key.BackgroundTransparency = 1
	key.Position = UDim2.fromOffset(5, 2)
	key.Size = UDim2.fromOffset(12, 12)
	key.Text = tostring(i)
	key.TextColor3 = Color3.fromRGB(235, 245, 255)
	key.TextTransparency = 0.35
	key.Font = Enum.Font.GothamBold
	key.TextSize = 11
	key.Parent = button
	button.Activated:Connect(function()
		selectTool(tool.Name)
	end)
	table.insert(slots, { tool = tool, button = button, stroke = stroke })
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	for _, tool in TOOLS do
		if input.KeyCode == tool.Key and owned(tool) then
			selectTool(tool.Name)
			return
		end
	end
end)

HudBus.StateChanged:Connect(function(key: string)
	if key == "Tool" then
		refresh()
	end
end)
-- The Fight slot shows the weapon you have now.
local function weaponIcon()
	local name = player:GetAttribute("Weapon")
	for _, w in Config.GEAR_WEAPONS :: { any } do
		if w.Name == name then
			for _, slot in slots do
				if slot.tool.Name == "Weapon" then
					(slot.button:FindFirstChild("Icon") :: TextLabel).Text = w.Icon
				end
			end
		end
	end
end
weaponIcon()

player.AttributeChanged:Connect(function(attribute)
	if attribute == "Weapon" then
		weaponIcon()
	elseif attribute == "Item_FishingRod" then
		local rod = TOOLS[3]
		if HudBus.GetState("Tool") == "Rod" and not owned(rod) then
			HudBus.SetState("Tool", "Hook")
		end
		refresh()
	end
end)

-- New players start holding the hook: the first thing to do is catch planks.
HudBus.SetState("Tool", "Hook")
refresh()
