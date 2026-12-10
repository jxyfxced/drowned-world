--!strict
-- Placeholder crew panel (design.md §8: Crew on key P). Lists your crew and the other players,
-- with Invite / Kick / Leave buttons and incoming invites (Accept / Decline).
-- Only sends requests; CrewService on the server decides. Final art: docs/art-needed.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local crewRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CrewRequest") :: RemoteEvent

local pendingInvites: { [number]: boolean } = {} -- inviter UserId -> true

local gui = Instance.new("ScreenGui")
gui.Name = "CrewPanel"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.52)
panel.Size = UDim2.fromOffset(320, 380)
panel.Visible = false
panel.Parent = gui
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
UiTheme.Skin(gui, panel, "Crew", "👥", function()
	panel.Visible = false
end)
UiTheme.Story(panel, "radio") -- looks like the real thing in the story (UiTheme.Story)

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.Position = UDim2.fromOffset(12, 30)
list.Size = UDim2.new(1, -24, 1, -66)
list.BackgroundTransparency = 1
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.ScrollBarThickness = 4
list.Parent = panel
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Position = UDim2.new(0, 8, 1, -32)
status.Size = UDim2.new(1, -16, 0, 24)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(200, 220, 235)
status.Font = Enum.Font.Gotham
status.TextScaled = true
status.Text = "P: crew"
status.Parent = panel

local order = 0
local function row(text: string, buttons: { { any } }?, color: Color3?)
	order += 1
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, 28)
	frame.BackgroundTransparency = 1
	frame.Parent = list
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -(if buttons then #buttons * 72 else 0), 1, 0)
	label.BackgroundTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = color or Color3.fromRGB(235, 245, 255)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = frame
	for i, info in buttons or {} do
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(1, 0)
		button.Position = UDim2.new(1, -(i - 1) * 72, 0, 2)
		button.Size = UDim2.fromOffset(68, 24)
		button.BackgroundColor3 = Color3.fromRGB(83, 83, 89)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Font = Enum.Font.GothamBold
		button.TextScaled = true
		button.Text = info[1]
		button.Activated:Connect(info[2])
		button.Parent = frame
		Instance.new("UICorner").Parent = button
	end
end

local function refresh()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	order = 0
	local myCrew = player:GetAttribute("CrewId")
	local leaderId = player:GetAttribute("CrewLeaderId")
	local iLead = leaderId == player.UserId

	row("YOUR CREW", nil, Color3.fromRGB(150, 200, 230))
	local crewCount = 0
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("CrewId") == myCrew then
			crewCount += 1
			local name = (if other.UserId == leaderId then "★ " else "") .. other.DisplayName
			local buttons = if iLead and other ~= player
				then { { "Kick", function() crewRequest:FireServer("Kick", other.UserId) end } }
				else nil
			local downed = other:GetAttribute("Downed") ~= nil -- DownedService: needs help
			row(if downed then "💀 " .. name else name, buttons, if downed then Color3.fromRGB(255, 80, 70) else nil)
		end
	end
	if crewCount > 1 then
		row("", { { "Leave", function() crewRequest:FireServer("Leave") end } })
	end

	local inviterRows = false
	for inviterId in pendingInvites do
		local inviter = Players:GetPlayerByUserId(inviterId)
		if inviter then
			if not inviterRows then
				row("INVITES", nil, Color3.fromRGB(150, 200, 230))
				inviterRows = true
			end
			row(inviter.DisplayName, {
				{ "Accept", function() pendingInvites[inviterId] = nil; crewRequest:FireServer("Accept", inviterId) end },
				{ "Decline", function() pendingInvites[inviterId] = nil; crewRequest:FireServer("Decline", inviterId) end },
			})
		end
	end

	row("OTHER PLAYERS", nil, Color3.fromRGB(150, 200, 230))
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("CrewId") ~= myCrew then
			row(other.DisplayName, { { "Invite", function() crewRequest:FireServer("Invite", other.UserId) end } })
		end
	end
end

local function watch(other: Player)
	other:GetAttributeChangedSignal("CrewId"):Connect(refresh)
	other:GetAttributeChangedSignal("CrewLeaderId"):Connect(refresh)
end
for _, other in Players:GetPlayers() do
	watch(other)
end
Players.PlayerAdded:Connect(function(other)
	watch(other)
	refresh()
end)
Players.PlayerRemoving:Connect(function(other)
	pendingInvites[other.UserId] = nil
	task.defer(refresh)
end)

crewRequest.OnClientEvent:Connect(function(action: string, a: any, reason: any)
	if action == "Invited" and typeof(a) == "number" then
		pendingInvites[a] = true
		local inviter = Players:GetPlayerByUserId(a)
		status.Text = `{if inviter then inviter.DisplayName else "Someone"} invited you (P)`
	elseif action == "Declined" and typeof(a) == "number" then
		local other = Players:GetPlayerByUserId(a)
		status.Text = `{if other then other.DisplayName else "Someone"} declined`
	else
		status.Text = if a == true then `{action}: done` else `{action}: {reason or "failed"}`
	end
	refresh()
end)

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		refresh()
	end
end
HudBus.Register("Crew", toggle)
-- A crewmate going down (or back up) shows at once while the panel is open.
local function watchDowned(other: Player)
	other:GetAttributeChangedSignal("Downed"):Connect(function()
		if panel.Visible then
			refresh()
		end
	end)
end
Players.PlayerAdded:Connect(watchDowned)
for _, other in Players:GetPlayers() do
	watchDowned(other)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.P then
		toggle()
	end
end)

refresh()
