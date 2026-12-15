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

-- Looks like a real note (brother A 2026-12-10: "if there's a note make the ui look like an actual note"): lined paper
-- with a red margin, a strip of tape on top, a soft shadow, handwriting, tilted a little.
local holder = Instance.new("Frame")
holder.Name = "Note"
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromScale(0.5, 0.45)
holder.Size = UDim2.fromOffset(420, 230)
holder.BackgroundTransparency = 1
holder.Rotation = -2
holder.Visible = false
holder.Parent = gui

local shadow = Instance.new("Frame")
shadow.Size = UDim2.fromScale(1, 1)
shadow.Position = UDim2.fromOffset(7, 8)
shadow.BackgroundColor3 = Color3.new(0, 0, 0)
shadow.BackgroundTransparency = 0.72
shadow.BorderSizePixel = 0
shadow.Parent = holder

local card = Instance.new("TextButton")
card.Name = "Card"
card.AutoButtonColor = false
card.Text = ""
card.Size = UDim2.fromScale(1, 1)
card.BackgroundColor3 = Color3.fromRGB(252, 247, 228)
card.BorderSizePixel = 0
card.ClipsDescendants = true
card.Parent = holder
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 3)
local paperEdge = Instance.new("UIStroke")
paperEdge.Color = Color3.fromRGB(200, 184, 150)
paperEdge.Thickness = 1
paperEdge.Parent = card
-- ruled lines + the red margin (a rotated frame doesn't clip, so show() hides the lines below the paper)
local lines: { Frame } = {}
for i = 1, 14 do
	local line = Instance.new("Frame")
	line.BorderSizePixel = 0
	line.BackgroundColor3 = Color3.fromRGB(160, 196, 228)
	line.BackgroundTransparency = 0.25
	line.Position = UDim2.fromOffset(0, 48 + i * 26)
	line.Size = UDim2.new(1, 0, 0, 1)
	line.Parent = card
	table.insert(lines, line)
end
local margin = Instance.new("Frame")
margin.BorderSizePixel = 0
margin.BackgroundColor3 = Color3.fromRGB(232, 120, 120)
margin.Position = UDim2.fromOffset(40, 0)
margin.Size = UDim2.new(0, 2, 1, 0)
margin.Parent = card

local tape = Instance.new("Frame")
tape.AnchorPoint = Vector2.new(0.5, 0.5)
tape.Position = UDim2.new(0.5, 0, 0, 2)
tape.Size = UDim2.fromOffset(110, 28)
tape.Rotation = 5
tape.BackgroundColor3 = Color3.fromRGB(246, 230, 160)
tape.BackgroundTransparency = 0.2
tape.BorderSizePixel = 0
tape.ZIndex = 3
tape.Parent = holder

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(52, 22)
title.Size = UDim2.new(1, -70, 0, 34)
title.Font = Enum.Font.PermanentMarker
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(40, 50, 90)
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 2
title.Parent = card

local body = Instance.new("TextLabel")
body.BackgroundTransparency = 1
body.Position = UDim2.fromOffset(52, 54)
body.Size = UDim2.new(1, -70, 1, -64)
body.Font = Enum.Font.PatrickHand
body.TextSize = 23
body.LineHeight = 1.05
body.TextWrapped = true
body.TextColor3 = Color3.fromRGB(35, 45, 85)
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
body.ZIndex = 2
body.Parent = card

local token = 0
local function show(t: string, text: string, seconds: number, height: number?)
	local h = height or 230
	token += 1
	local mine = token
	title.Text = t
	body.Text = text
	for i, line in lines do
		line.Visible = 48 + i * 26 < h - 10
	end
	holder.Visible = true
	holder.Size = UDim2.fromOffset(380, h - 30)
	holder.Rotation = -6
	TweenService:Create(holder, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(420, h), Rotation = -2 }):Play()
	task.delay(seconds, function()
		if token == mine then
			holder.Visible = false
		end
	end)
end
card.Activated:Connect(function()
	holder.Visible = false
end)

remote.OnClientEvent:Connect(function(kind: any, a: any, b: any)
	if kind == "Note" and typeof(a) == "string" and typeof(b) == "string" then
		show(a, b, 12)
	elseif kind == "Spotted" and typeof(a) == "table" then
		local lines = {}
		for _, s in a do
			if typeof(s) == "string" then
				table.insert(lines, s)
			end
		end
		-- Not over the binocular view (boss 2026-12-14: "no note at the same time"): the list comes right after you
		-- put them down. ("Spotted" comes just before "Scope"; Binoculars.client sets LensUp as the view cuts in.)
		local token0 = token
		task.spawn(function()
			task.wait(0.3)
			while player:GetAttribute("LensUp") ~= nil do
				player:GetAttributeChangedSignal("LensUp"):Wait()
			end
			task.wait(0.3) -- after the lower blink
			if token == token0 then -- (a newer note took the card meanwhile: keep that one)
				show("You spot:", if #lines > 0 then table.concat(lines, "\n") else "Nothing new out there.", 6, 80 + 26 * math.max(1, #lines))
			end
		end)
	end
end)
