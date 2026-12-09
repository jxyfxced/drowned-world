--!strict
-- HUD mobile buttons (design.md §8 "Mobile"). Shown only on touch devices (HudBus.IsTouch()).
--   Action arc around Roblox's jump button (bottom-right): Fish (hold to reel), Hook, Hit (when a mimic is out),
--   Build, Gull (when you have a pet). In build mode the arc becomes Place / Remove / Repair / Next / Done;
--   tap the deck first to pick the cell (RaftBuild.client.luau).
--   Menu: one expandable button at the top-left with Bag, Craft, Fish log, Ship's log, Bottle, Crew
--   (replaces the right-edge column, which HudLayout hides on touch).
-- Buttons call the same code paths as the keys (HudBus actions / toggles), so every request still goes through
-- the same RemoteEvents and the server checks it. Nothing new on the server.
-- Test on PC: set Player attribute ForceMobileHud = true on the client.
-- TODO(brother): real icons for the buttons (docs/art-needed.md); try it on a real phone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local mimicEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MimicRequest") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera
local mimicsFolder = workspace:WaitForChild("Mimics")

local DARK = Color3.fromRGB(10, 25, 40)
local LIGHT = Color3.fromRGB(235, 245, 255)
local GOLD = Color3.fromRGB(255, 210, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "MobileHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.IgnoreGuiInset = true -- screen pixels, like the fallback jump spot below; matched to the TouchGui when it exists
gui.Enabled = false
gui.Parent = playerGui

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

-- Action buttons ------------------------------------------------------------------------------------

type Action = { Name: string, Text: string, Action: string?, Toggle: string? }

local NORMAL: { Action } = {
	{ Name = "Fish", Text = "Fish", Action = "Fish" },
	{ Name = "Hook", Text = "Hook", Action = "Hook" },
	{ Name = "Hit", Text = "Hit", Action = "Hit" },
	{ Name = "Run", Text = "Run", Action = "Sprint" }, -- toggles running (Sprint.client.luau)
	{ Name = "Gull", Text = "Gull", Action = "Pet" }, -- Build = the hammer in the tool bar (Toolbar.client.luau)
}
local BUILDING: { Action } = {
	{ Name = "Place", Text = "Place", Action = "BuildPlace" },
	{ Name = "Remove", Text = "Remove", Action = "BuildRemove" },
	{ Name = "Repair", Text = "Repair", Action = "BuildRepair" },
	{ Name = "Next", Text = "Next\npiece", Action = "BuildNext" },
	{ Name = "Done", Text = "Done", Toggle = "Build" },
}

local FISH_TEXT: { [string]: string } = { Idle = "Fish", Waiting = "Reel\nin", Bite = "HOOK!", Reeling = "Hold" }

local arc = Instance.new("Frame")
arc.Name = "Arc"
arc.Size = UDim2.fromScale(1, 1)
arc.BackgroundTransparency = 1
arc.Parent = gui

local buttons: { [string]: TextButton } = {}
local held: { [InputObject]: string } = {} -- input → action name, to release a hold even if the finger slides off
local infoByName: { [string]: Action } = {}

local function makeButton(info: Action): TextButton
	local size = Config.MOBILE_HUD_BUTTON_SIZE
	local button = Instance.new("TextButton")
	button.Name = info.Name
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = DARK
	button.BackgroundTransparency = 0.25
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.TextColor3 = LIGHT
	button.Text = info.Text
	button.Visible = false
	button.Parent = arc
	corner(button, UDim.new(0.5, 0))
	local stroke = Instance.new("UIStroke")
	stroke.Color = LIGHT
	stroke.Transparency = 0.6
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button

	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if info.Toggle then
			HudBus.Toggle(info.Toggle)
		elseif info.Action then
			held[input] = info.Action
			HudBus.Action(info.Action, true)
		end
	end)
	infoByName[info.Name] = info
	return button
end

for _, info in NORMAL do
	buttons[info.Name] = makeButton(info)
end
for _, info in BUILDING do
	buttons[info.Name] = makeButton(info)
end

UserInputService.InputEnded:Connect(function(input: InputObject)
	local action = held[input]
	if action then
		held[input] = nil
		HudBus.Action(action, false)
	end
end)

-- "Hit": the same pick as V in Mimic.client.luau (nearest mimic in range); MimicService checks everything
-- and Mimic.client.luau shows the reply.
HudBus.RegisterAction("Hit", function(down: boolean)
	if not down then
		return
	end
	HudBus.SetState("Swing", os.clock()) -- Weapon.client.luau swings your weapon
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local best: Model? = nil
	local bestDist = Config.MIMIC_HIT_RANGE
	for _, child in mimicsFolder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart then
			local d = (child.PrimaryPart.Position - root.Position).Magnitude
			if d <= bestDist then
				best, bestDist = child, d
			end
		end
	end
	if best then
		mimicEvent:FireServer("Hit", best)
	elseif HudBus.GetState("IguanaNear") == true then
		HudBus.Action("IguanaHit", true) -- an iguana in range (Iguana.client.luau)
	else
		HudBus.Action("BossHit", true) -- no mimic near: an open boss weak spot (Boss.client.luau)
		HudBus.Action("HoodHit", true) -- or Big Sal's glowing valve (HoodBoss.client.luau)
	end
end)

-- Where Roblox's jump button is (centre, size). Falls back to Roblox's default spots if it isn't there yet.
local function jumpButton(): (Vector2, number)
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
		return jump.AbsolutePosition + jump.AbsoluteSize / 2, jump.AbsoluteSize.X
	end
	local view = camera.ViewportSize
	local small = math.min(view.X, view.Y) <= 500
	local size = if small then 70 else 120
	local fromEdge = if small then Vector2.new(95, 90) else Vector2.new(170, 210)
	return Vector2.new(view.X - fromEdge.X + size / 2, view.Y - fromEdge.Y + size / 2), size
end

local function hasMimicOut(): boolean
	for _, child in mimicsFolder:GetChildren() do
		if child:IsA("Model") then
			return true
		end
	end
	return false
end

-- Visible buttons, spread evenly on an arc from left of jump (170°) to just right of straight up (290°).
local ARC_FROM, ARC_TO = 170, 290

local function layout()
	local building = HudBus.GetState("Building") == true
	local shown: { TextButton } = {}
	local list = if building then BUILDING else NORMAL
	for _, b in buttons do
		b.Visible = false
	end
	for _, info in list do
		local ok = true
		local tool = HudBus.GetState("Tool")
		if info.Name == "Hook" then
			ok = tool == "Hook" -- only the tool in hand shows its button
		elseif info.Name == "Fish" then
			ok = tool == "Rod" or (HudBus.GetState("FishState") or "Idle") ~= "Idle"
		elseif info.Name == "Hit" then
			ok = hasMimicOut() or HudBus.GetState("IguanaNear") == true
		elseif info.Name == "Run" then
			ok = Config.SPRINT ~= nil and Config.SPRINT.Enabled
		elseif info.Name == "Gull" then
			ok = player:GetAttribute("HasPet") == true
		end
		if ok then
			table.insert(shown, buttons[info.Name])
		end
	end
	local centre, jumpSize = jumpButton()
	local size = Config.MOBILE_HUD_BUTTON_SIZE
	local radius = jumpSize / 2 + Config.MOBILE_HUD_ARC_GAP + size / 2
	if #shown > 1 then
		-- Far enough out that neighbours don't touch: chord between them >= size + 6.
		local step = math.rad(ARC_TO - ARC_FROM) / (#shown - 1)
		radius = math.max(radius, (size + 6) / (2 * math.sin(step / 2)))
	end
	for i, b in shown do
		local t = if #shown == 1 then 0.5 else (i - 1) / (#shown - 1)
		local angle = math.rad(ARC_FROM + (ARC_TO - ARC_FROM) * t)
		local p = centre + Vector2.new(math.cos(angle), math.sin(angle)) * radius
		b.Position = UDim2.fromOffset(math.round(p.X), math.round(p.Y))
		b.Visible = true
	end
	gui:SetAttribute("Shown", #shown) -- for tests
end

local function updateFishText()
	local state = HudBus.GetState("FishState")
	local button = buttons.Fish
	button.Text = FISH_TEXT[if typeof(state) == "string" then state else "Idle"] or "Fish"
	button.TextColor3 = if state == "Bite" then GOLD else LIGHT
end

-- Menu: one expandable button ------------------------------------------------------------------------

local MENUS = {
	{ Name = "Inventory", Text = "Bag" },
	{ Name = "Craft", Text = "Craft" },
	{ Name = "Logbook", Text = "Fish" },
	{ Name = "ShipsLog", Text = "Log" },
	{ Name = "Bottle", Text = "Bottle" },
	{ Name = "Crew", Text = "Crew" },
}

-- Top-left under Roblox's top bar, above the objective card; the list opens as a row to its right. The right side
-- stays free for the camera thumb (brother A 2026-12-09: "not right, they have to look around in that side").
local menuSize = Config.MOBILE_HUD_MENU_SIZE
local MENU_TOP = game:GetService("GuiService"):GetGuiInset().Y + 8 -- screen pixels (this gui ignores the inset)
local menuButton = Instance.new("TextButton")
menuButton.Name = "Menu"
menuButton.AnchorPoint = Vector2.new(0, 0)
menuButton.Position = UDim2.new(0, 16, 0, MENU_TOP)
menuButton.Size = UDim2.fromOffset(menuSize, menuSize)
menuButton.BackgroundColor3 = DARK
menuButton.BackgroundTransparency = 0.25
menuButton.Font = Enum.Font.GothamBold
menuButton.TextSize = 14
menuButton.TextColor3 = LIGHT
menuButton.Text = "Menu"
menuButton.Parent = gui
corner(menuButton, UDim.new(0, 8))

local menuList = Instance.new("Frame")
menuList.Name = "MenuList"
menuList.AnchorPoint = Vector2.new(0, 0)
menuList.Position = UDim2.new(0, 16 + menuSize + 6, 0, MENU_TOP)
menuList.Size = UDim2.fromOffset(#MENUS * (menuSize + 6), menuSize)
menuList.BackgroundTransparency = 1
menuList.Visible = false
menuList.Parent = gui

local listLayout = Instance.new("UIListLayout")
listLayout.FillDirection = Enum.FillDirection.Horizontal
listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
listLayout.Padding = UDim.new(0, 6)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = menuList

local function setMenuOpen(open: boolean)
	menuList.Visible = open
	menuButton.Text = if open then "Close" else "Menu"
end

for i, info in MENUS do
	local entry = Instance.new("TextButton")
	entry.Name = info.Name
	entry.LayoutOrder = i
	entry.Size = UDim2.fromOffset(menuSize, menuSize)
	entry.BackgroundColor3 = DARK
	entry.BackgroundTransparency = 0.3
	entry.Font = Enum.Font.GothamBold
	entry.TextSize = 14
	entry.TextColor3 = LIGHT
	entry.Text = info.Text
	entry.Parent = menuList
	corner(entry, UDim.new(0, 8))
	entry.Activated:Connect(function()
		setMenuOpen(false)
		HudBus.Toggle(info.Name)
	end)
end

menuButton.Activated:Connect(function()
	setMenuOpen(not menuList.Visible)
end)

-- Show / hide and keep the arc in place ---------------------------------------------------------------

local function refresh()
	local on = Config.MOBILE_HUD_ENABLED and HudBus.IsTouch()
	gui.Enabled = on
	if not on then
		setMenuOpen(false)
		return
	end
	-- Match the TouchGui's inset setting so the arc lines up with the jump button.
	local touchGui = playerGui:FindFirstChild("TouchGui")
	if touchGui and touchGui:IsA("ScreenGui") then
		gui.IgnoreGuiInset = touchGui.IgnoreGuiInset
	end
	layout()
	updateFishText()
end

HudBus.StateChanged:Connect(function(key: string)
	if key == "Sprinting" then
		buttons.Run.TextColor3 = if HudBus.GetState("Sprinting") == true then GOLD else LIGHT
		return
	end
	if key == "Building" or key == "Tool" then
		refresh()
	elseif key == "FishState" or key == "IguanaNear" then
		updateFishText()
		layout()
	end
end)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
player:GetAttributeChangedSignal("ForceMobileHud"):Connect(refresh)
player:GetAttributeChangedSignal("HasPet"):Connect(refresh)
mimicsFolder.ChildAdded:Connect(refresh)
mimicsFolder.ChildRemoved:Connect(refresh)
camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
refresh()

-- Studio only, for tests: gui.TestPress:Fire("Hook", true) presses a button the way a finger does
-- (arc button names; "Menu" opens/closes the menu; a menu entry name like "Craft" taps that entry).
if RunService:IsStudio() then
	local testPress = Instance.new("BindableEvent")
	testPress.Name = "TestPress"
	testPress.Parent = gui
	testPress.Event:Connect(function(name: string, down: boolean)
		local info = infoByName[name]
		if info and info.Toggle then
			HudBus.Toggle(info.Toggle)
		elseif info and info.Action then
			HudBus.Action(info.Action, down)
		elseif name == "Menu" then
			setMenuOpen(not menuList.Visible)
		elseif menuList:FindFirstChild(name) then
			setMenuOpen(false)
			HudBus.Toggle(name)
		end
	end)
end

-- The TouchGui (and its jump button) can show up or move after we start: check now and then.
task.spawn(function()
	while true do
		task.wait(1)
		if gui.Enabled then
			layout()
		end
	end
end)
