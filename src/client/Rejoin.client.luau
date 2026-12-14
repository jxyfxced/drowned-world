--!strict
-- Rejoin after a disconnect (RejoinService, Remotes.Rejoin). Display only; the server decides everything.
--   "Back" / "CrewBack": green toast.  "Failed": red toast.
--   "Offer": a card "Your crew is still sailing! Rejoin your crew?" with Rejoin / New run buttons.
-- Remotes.Resume (ResumeService): the same card as "Your raft is waiting! Day N" (Rejoin / New run) when you left a
-- run alone and came back in time; "Done" = a green "Welcome back!" toast.
-- Placeholder look (TODO(brother): art, docs/art-needed.md), bright per docs/art-style.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Rejoin") :: RemoteEvent
local resume = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Resume") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "Rejoin"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 132)
toast.Size = UDim2.fromOffset(440, 40)
toast.BackgroundTransparency = 0.15
toast.TextColor3 = Color3.fromRGB(255, 255, 255)
toast.Font = Enum.Font.GothamBold
toast.TextScaled = true
toast.Visible = false
toast.Parent = gui
corner(toast, 10)

local shownAt = 0
local function show(text: string, color: Color3, seconds: number)
	shownAt += 1
	local mine = shownAt
	toast.Text = text
	toast.BackgroundColor3 = color
	toast.Visible = true
	task.delay(seconds, function()
		if shownAt == mine then
			toast.Visible = false
		end
	end)
end

local GREEN = Color3.fromRGB(40, 160, 90)
local RED = Color3.fromRGB(200, 60, 60)

-- Offer card -------------------------------------------------------------------

local card = Instance.new("Frame")
card.Name = "Offer"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.45)
card.Size = UDim2.fromOffset(420, 210)
card.BackgroundColor3 = Color3.fromRGB(255, 244, 222)
card.Visible = false
card.Parent = gui
corner(card, 16)
local stroke = Instance.new("UIStroke")
stroke.Thickness = 4
stroke.Color = Color3.fromRGB(40, 150, 170)
stroke.Parent = card

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 14)
title.Size = UDim2.new(1, -32, 0, 44)
title.Font = Enum.Font.GothamBlack
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(77, 77, 83)
title.Text = "Your crew is still sailing!"
title.Parent = card

local body = Instance.new("TextLabel")
body.BackgroundTransparency = 1
body.Position = UDim2.fromOffset(16, 62)
body.Size = UDim2.new(1, -32, 0, 56)
body.Font = Enum.Font.Gotham
body.TextScaled = true
body.TextWrapped = true
body.TextColor3 = Color3.fromRGB(70, 60, 50)
body.Text = "Rejoin your crew on their raft?"
body.Parent = card

local function button(name: string, text: string, color: Color3, x: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = UDim2.new(x, 0, 1, -76)
	b.Size = UDim2.new(0.42, 0, 0, 58) -- big enough for a thumb
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = text
	b.Parent = card
	corner(b, 12)
	return b
end

local yes = button("Rejoin", "Rejoin", GREEN, 0.05)
local no = button("Stay", "Stay here", Color3.fromRGB(120, 130, 150), 0.53)

local offerId = 0
local offerKind = "Crew" -- "Crew" (RejoinService) or "Raft" (ResumeService)
local confirming = false -- "New run" / "Stay here" asks "Are you sure?" once first (boss 2026-12-14)
local function closeOffer()
	offerId += 1
	card.Visible = false
	confirming = false
	yes.Text = "Rejoin"
end

yes.Activated:Connect(function()
	closeOffer()
	if offerKind == "Raft" then
		resume:FireServer("Yes")
	else
		remote:FireServer("Accept")
		show("Sailing back to your crew…", GREEN, 6)
	end
end)
no.Activated:Connect(function()
	if not confirming then
		confirming = true
		title.Text = "Are you sure?"
		body.Text = if offerKind == "Raft" then "Your raft and your day will be gone for good." else "You won't be able to rejoin your crew."
		no.Text = "Yes, I'm sure"
		yes.Text = "Go back in"
		return
	end
	closeOffer()
	if offerKind == "Raft" then
		resume:FireServer("No")
	else
		remote:FireServer("Decline")
	end
end)

local function openOffer(kind: string, seconds: number)
	offerKind = kind
	confirming = false
	yes.Text = "Rejoin"
	offerId += 1
	local mine = offerId
	card.Visible = true
	task.delay(seconds, function()
		if offerId == mine then
			card.Visible = false
		end
	end)
end

resume.OnClientEvent:Connect(function(kind: any, day: any, seconds: any)
	if kind == "Offer" and typeof(day) == "number" and typeof(seconds) == "number" then
		title.Text = "Your raft is waiting!"
		body.Text = `☀ Day {day}. Keep going?`
		no.Text = "New run"
		openOffer("Raft", seconds)
	elseif kind == "Done" and typeof(day) == "number" then
		show(`Welcome back! Day {day}`, GREEN, 5)
	end
end)

remote.OnClientEvent:Connect(function(kind: any, a: any)
	if kind == "Back" and typeof(a) == "string" then
		show(`Welcome back! You're on {a}'s raft again.`, GREEN, 5)
	elseif kind == "CrewBack" and typeof(a) == "string" then
		show(`{a} is back on the raft`, GREEN, 4)
	elseif kind == "Failed" and typeof(a) == "string" then
		show(a, RED, 5)
	elseif kind == "Offer" and typeof(a) == "number" then
		title.Text = "Your crew is still sailing!"
		body.Text = "Rejoin your crew on their raft?"
		no.Text = "Stay here"
		openOffer("Crew", a)
	end
end)
