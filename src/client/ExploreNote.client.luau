--!strict
-- Landmark notes and binoculars (ExploreService): a paper card with a dated note when you "Read" one at the top of a
-- landmark, and a short "You spot:" list when you look through the water tower's binoculars (their ❓ then show on
-- the compass). Tap / click anywhere on the card, or wait, to close it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Explore") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "ExploreNote"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")

local card = Instance.new("TextButton")
card.Name = "Card"
card.AutoButtonColor = false
card.Text = ""
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.45)
card.Size = UDim2.fromOffset(420, 230)
card.BackgroundColor3 = Color3.fromRGB(246, 236, 205)
card.Visible = false
card.Parent = gui
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
local edge = Instance.new("UIStroke")
edge.Color = Color3.fromRGB(120, 86, 50)
edge.Thickness = 3
edge.Parent = card
local size = Instance.new("UISizeConstraint")
size.MaxSize = Vector2.new(9999, 9999)
size.Parent = card

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(18, 12)
title.Size = UDim2.new(1, -36, 0, 34)
title.Font = Enum.Font.FredokaOne
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(110, 60, 30)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = card

local body = Instance.new("TextLabel")
body.BackgroundTransparency = 1
body.Position = UDim2.fromOffset(18, 52)
body.Size = UDim2.new(1, -36, 1, -66)
body.Font = Enum.Font.Gotham
body.TextSize = 20
body.TextWrapped = true
body.TextColor3 = Color3.fromRGB(70, 46, 24)
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
body.Parent = card

local token = 0
local function show(t: string, text: string, seconds: number, height: number?)
	local h = height or 230
	token += 1
	local mine = token
	title.Text = t
	body.Text = text
	card.Visible = true
	card.Size = UDim2.fromOffset(380, h - 30)
	TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(420, h) }):Play()
	task.delay(seconds, function()
		if token == mine then
			card.Visible = false
		end
	end)
end
card.Activated:Connect(function()
	card.Visible = false
end)

remote.OnClientEvent:Connect(function(kind: any, a: any, b: any)
	if kind == "Note" and typeof(a) == "string" and typeof(b) == "string" then
		show(`📜 {a}`, b, 12)
	elseif kind == "Spotted" and typeof(a) == "table" then
		local lines = {}
		for _, s in a do
			if typeof(s) == "string" then
				table.insert(lines, s)
			end
		end
		show("🔭 You spot:", if #lines > 0 then table.concat(lines, "\n") else "Nothing new out there.", 6, 80 + 26 * math.max(1, #lines))
	end
end)
