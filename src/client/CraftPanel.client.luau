--!strict
-- Craft panel on C (design.md §8 "Craft (C)"). Lists Config.CRAFT_RECIPES with cost, what you hold and the
-- bench tier each needs. "Craft" asks the server; the server checks bench, items and cooldown.
-- Reads Player attributes "Item_<Name>" and "BenchTier" (set by CraftingService).
-- TODO(brother): item icons and final panel art (docs/art-needed.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CraftRequest") :: RemoteEvent

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))

-- Weapons and armor show their icon and real name (docs/gear.md), e.g. "🔩 Crowbar".
local function gearTitle(item: string): string
	for _, list in { Config.GEAR_WEAPONS, Config.GEAR_ARMOR } :: { { any } } do
		for _, g in list do
			if g.Name == item then
				return `{g.Icon} {g.Title}`
			end
		end
	end
	return item
end

type Recipe = { Name: string, Tier: number, Amount: number, Cost: { [string]: number } }
local recipes = Config.CRAFT_RECIPES :: { Recipe }

local TIER_TEXT = { [0] = "hand", [1] = "🔥 Lv 1", [2] = "🔥 Lv 2", [3] = "🔥 Lv 3", [4] = "🔥 Lv 4", [5] = "🔥 Lv 5", [6] = "🔥 Lv 6" }
local ROW_H = 44

local gui = Instance.new("ScreenGui")
gui.Name = "CraftPanel"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(460, 96 + #recipes * ROW_H)
panel.BackgroundColor3 = Color3.fromRGB(30, 36, 40)
panel.BackgroundTransparency = 0.1
panel.BorderSizePixel = 0
panel.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 32)
title.BackgroundTransparency = 1
title.Text = "Craft  (C)"
title.TextColor3 = Color3.fromRGB(230, 240, 245)
title.Font = Enum.Font.GothamBlack
title.TextSize = 20
title.Parent = panel

local benchLabel = Instance.new("TextLabel")
benchLabel.Position = UDim2.fromOffset(0, 30)
benchLabel.Size = UDim2.new(1, 0, 0, 22)
benchLabel.BackgroundTransparency = 1
benchLabel.TextColor3 = Color3.fromRGB(200, 215, 225)
benchLabel.Font = Enum.Font.Gotham
benchLabel.TextSize = 14
benchLabel.Parent = panel

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0, 1)
status.Position = UDim2.new(0, 0, 1, -6)
status.Size = UDim2.new(1, 0, 0, 24)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(255, 220, 140)
status.Font = Enum.Font.GothamBold
status.TextSize = 15
status.Text = ""
status.Parent = panel

local function have(item: string): number
	local v = player:GetAttribute("Item_" .. item)
	local c = player:GetAttribute("Chest_" .. item) -- the Supply Chest, while you stand at your bench
	return (if typeof(v) == "number" then v else 0) + (if typeof(c) == "number" then c else 0)
end

local rows: { { recipe: Recipe, info: TextLabel, button: TextButton } } = {}

for i, recipe in recipes do
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(10, 58 + (i - 1) * ROW_H)
	row.Size = UDim2.new(1, -20, 0, ROW_H - 4)
	row.BackgroundColor3 = Color3.fromRGB(45, 54, 60)
	row.BorderSizePixel = 0
	row.Parent = panel

	local name = Instance.new("TextLabel")
	name.Position = UDim2.fromOffset(8, 2)
	name.Size = UDim2.new(1, -110, 0, 20)
	name.BackgroundTransparency = 1
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = Color3.fromRGB(240, 245, 250)
	name.Font = Enum.Font.GothamBold
	name.TextSize = 16
	name.Text = `{gearTitle(recipe.Name)}  ·  {TIER_TEXT[recipe.Tier] or "?"}`
	name.Parent = row

	local info = Instance.new("TextLabel")
	info.Position = UDim2.fromOffset(8, 21)
	info.Size = UDim2.new(1, -110, 0, 16)
	info.BackgroundTransparency = 1
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextColor3 = Color3.fromRGB(185, 200, 210)
	info.Font = Enum.Font.Gotham
	info.TextSize = 13
	info.Parent = row

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -6, 0.5, 0)
	button.Size = UDim2.fromOffset(90, 30)
	button.BackgroundColor3 = Color3.fromRGB(70, 130, 90)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.Text = "Craft"
	button.Parent = row
	button.Activated:Connect(function()
		requestEvent:FireServer("Craft", recipe.Name)
	end)

	table.insert(rows, { recipe = recipe, info = info, button = button })
end

-- Display only: the server checks all of this again.
local function refresh()
	local bench = player:GetAttribute("BenchTier")
	local tier = if typeof(bench) == "number" then bench else 0
	benchLabel.Text = if tier > 0 then `Supply Bench · {TIER_TEXT[tier] or tier}` else "Go to the Supply Bench for more"
	for _, row in rows do
		local parts = {}
		local canPay = true
		for item, n in row.recipe.Cost do
			local h = have(item)
			canPay = canPay and h >= n
			table.insert(parts, `{item} {h}/{n}`)
		end
		table.sort(parts)
		row.info.Text = table.concat(parts, "  ·  ") .. `   (have {have(row.recipe.Name)})`
		local ready = canPay and tier >= row.recipe.Tier
		row.button.BackgroundColor3 = if ready then Color3.fromRGB(70, 130, 90) else Color3.fromRGB(80, 80, 85)
	end
end

player.AttributeChanged:Connect(function(attribute)
	if gui.Enabled and (attribute == "BenchTier" or attribute:sub(1, 5) == "Item_" or attribute:sub(1, 6) == "Chest_") then
		refresh()
	end
end)

local function toggle()
	gui.Enabled = not gui.Enabled
	status.Text = ""
	if gui.Enabled then
		refresh()
	end
end
HudBus.Register("Craft", toggle)
-- The Workbench's "Craft" prompt (SupplyBenchService) opens this panel.
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CraftPrompt" and not gui.Enabled then
		toggle()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.C then
		toggle()
	end
end)

requestEvent.OnClientEvent:Connect(function(_action: string, ok: boolean, detail: string?)
	status.Text = if ok then `Crafted {detail or ""}` else `Can't craft: {detail or "no"}`
end)
