--!strict
-- Owner-only test menu for PC, touch and gamepad.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local A = Config.OWNER_ADMIN
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("OwnerAdmin") :: RemoteEvent
local gui = Instance.new("ScreenGui")
gui.Name = "OwnerTestMenu"
gui.ResetOnSpawn = false
gui.DisplayOrder = 120
gui.Parent = player:WaitForChild("PlayerGui")

local openButton = Instance.new("TextButton")
openButton.Name = "Open"
openButton.AnchorPoint = Vector2.new(0, 0)
openButton.Position = UDim2.new(0, 316, 0, 72) -- strictly clear of ObjectiveCard (16..306, 70..158) and TopBackpack
openButton.Size = UDim2.fromOffset(68, 34)
openButton.BackgroundColor3 = Color3.fromRGB(22, 62, 78)
openButton.BackgroundTransparency = 0.1
openButton.Text = "TEST"
openButton.TextColor3 = Color3.new(1, 1, 1)
openButton.TextScaled = true
openButton.Font = Enum.Font.GothamBold
openButton.Visible = false
openButton.Parent = gui
Instance.new("UICorner", openButton).CornerRadius = UDim.new(0.28, 0)
local openStroke = Instance.new("UIStroke")
openStroke.Color = Color3.fromRGB(115, 226, 205)
openStroke.Thickness = 1.5
openStroke.Transparency = 0.25
openStroke.Parent = openButton

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.new(0.92, 0, 0.82, 0)
panel.BackgroundColor3 = Color3.fromRGB(18, 27, 38)
panel.Visible = false
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 14)

local limit = Instance.new("UISizeConstraint")
limit.MinSize = Vector2.new(260, 280)
limit.MaxSize = Vector2.new(480, 650)
limit.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -58, 0, 42)
title.Position = UDim2.fromOffset(12, 6)
title.BackgroundTransparency = 1
title.Text = "OWNER TEST MENU"
title.TextColor3 = Color3.new(1, 1, 1)
title.TextSize = 21
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.new(1, -10, 0, 8)
closeButton.Size = UDim2.fromOffset(42, 38)
closeButton.BackgroundColor3 = Color3.fromRGB(60, 67, 78)
closeButton.Text = "X"
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.TextSize = 19
closeButton.Font = Enum.Font.GothamBold
closeButton.Parent = panel
Instance.new("UICorner", closeButton).CornerRadius = UDim.new(0, 8)

local status = Instance.new("TextLabel")
status.Position = UDim2.new(0, 12, 1, -36)
status.Size = UDim2.new(1, -24, 0, 26)
status.BackgroundTransparency = 1
status.Text = "F2 / View + L1 + R1"
status.TextColor3 = Color3.fromRGB(170, 210, 220)
status.TextSize = 14
status.Font = Enum.Font.GothamMedium
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = panel

local scroll = Instance.new("ScrollingFrame")
scroll.Name = "Actions"
scroll.Position = UDim2.new(0, 10, 0, 52)
scroll.Size = UDim2.new(1, -20, 1, -94)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 8
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.new()
scroll.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = scroll

local order = 0
local function addHeader(text: string)
	order += 1
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, -8, 0, 28)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.fromRGB(115, 226, 205)
	label.TextSize = 16
	label.Font = Enum.Font.GothamBold
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = scroll
end

local function addAction(text: string, action: string, value: any?)
	order += 1
	local button = Instance.new("TextButton")
	button.Name = action .. tostring(value or "")
	button.LayoutOrder = order
	button.Size = UDim2.new(1, -8, 0, 44)
	button.BackgroundColor3 = Color3.fromRGB(43, 56, 71)
	button.Text = text
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 16
	button.TextWrapped = true
	button.Font = Enum.Font.GothamMedium
	button.TextXAlignment = Enum.TextXAlignment.Left
	button.Selectable = true
	button.Parent = scroll
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
	button.Activated:Connect(function()
		status.Text = "Working..."
		remote:FireServer(action, value)
	end)
end

addHeader("RUN")
addAction("Launch solo run now", "LaunchSolo")
for _, day in A.TestDays do
	addAction(`Set day {day}`, "SetDay", day)
end
addHeader("SPAWN")
addAction("Spawn Iggy Rex", "SpawnIggy")
addAction("Spawn gator", "SpawnGator")
addAction("Spawn mutant", "SpawnMutant")
addAction("Spawn dinghy", "SpawnBoat", "Dinghy")
addAction("Spawn jet ski", "SpawnBoat", "JetSki")
addAction("Spawn airboat", "SpawnBoat", "Airboat")
addAction("Spawn salvage sub", "SpawnBoat", "SalvageSub")
addHeader("GEAR AND RESOURCES")
addAction("Give Blorp Blaster", "Give", "AlienBlaster")
addAction("Give binoculars", "Give", "Binoculars")
addAction("Give torch", "Give", "Torch")
addAction("Give garden planter", "Give", "Planter")
addAction(`Give +{A.ScrapGrant} Scrap`, "GiveScrap")
addAction(`Give +{A.PearlGrant} Gems`, "GivePearls")
addHeader("TELEPORT")
addAction("Go to dock", "Teleport", "Dock")
addAction("Go to raft", "Teleport", "Raft")
addAction("Go to underwater garage", "Teleport", "Garage")
addAction("Go to boss area", "Teleport", "Boss")
addHeader("TOGGLES")
addAction("Toggle god mode", "ToggleGod")
addAction("Toggle fast speed", "ToggleFast")
addAction("Toggle infinite ammo", "ToggleAmmo")

local function setOpen(open: boolean)
	if player:GetAttribute("OwnerAdmin") ~= true then
		panel.Visible = false
		return
	end
	panel.Visible = open
	if open then
		task.defer(function()
			for _, child in scroll:GetChildren() do
				if child:IsA("TextButton") then
					GuiService.SelectedObject = child
					break
				end
			end
		end)
	else
		GuiService.SelectedObject = nil
	end
end

local function toggle()
	setOpen(not panel.Visible)
end

openButton.Activated:Connect(toggle)
closeButton.Activated:Connect(function()
	setOpen(false)
end)

local leftShoulder, rightShoulder = false, false
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or player:GetAttribute("OwnerAdmin") ~= true then
		return
	end
	if input.KeyCode == A.MenuKey or input.KeyCode == Enum.KeyCode.ButtonSelect then
		toggle()
	elseif input.KeyCode == Enum.KeyCode.ButtonL1 then
		leftShoulder = true
		if rightShoulder then
			toggle()
		end
	elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
		rightShoulder = true
		if leftShoulder then
			toggle()
		end
	elseif (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) and panel.Visible then
		setOpen(false)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonL1 then
		leftShoulder = false
	elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
		rightShoulder = false
	end
end)

local function refreshAccess()
	local allowed = player:GetAttribute("OwnerAdmin") == true
	local panelOpen = player:GetAttribute("PanelOpen") == true
	openButton.Visible = allowed and not panelOpen
	if not allowed then
		setOpen(false)
	end
end

player:GetAttributeChangedSignal("OwnerAdmin"):Connect(refreshAccess)
player:GetAttributeChangedSignal("PanelOpen"):Connect(refreshAccess)
refreshAccess()

remote.OnClientEvent:Connect(function(kind: string, ok: boolean, message: string)
	if kind == "Result" then
		status.Text = message
		status.TextColor3 = if ok then Color3.fromRGB(145, 245, 180) else Color3.fromRGB(255, 170, 135)
	end
end)
