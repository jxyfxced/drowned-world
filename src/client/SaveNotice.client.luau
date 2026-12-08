--!strict
-- Placeholder toast for saves: "Harbor reached — run saved" (Remotes.SaveNotice from SaveService).
-- Sits under the day counter at the top-centre. Final look is brother B's (HUD, design.md §8).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local notice = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SaveNotice") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "SaveNotice"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Name = "Toast"
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, 88) -- under the objective line (HudLayout)
label.Size = UDim2.fromOffset(420, 34)
label.BackgroundTransparency = 0.3
label.BackgroundColor3 = Color3.fromRGB(20, 60, 45)
label.TextColor3 = Color3.fromRGB(235, 255, 240)
label.Font = Enum.Font.GothamBold
label.TextScaled = true
label.Visible = false
label.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = label

local ROMAN = { "I", "II", "III", "IV", "V", "VI" }
local shownAt = 0

local function show(text: string, seconds: number)
	shownAt += 1
	local mine = shownAt
	label.Text = text
	label.Visible = true
	task.delay(seconds, function()
		if shownAt == mine then
			label.Visible = false
		end
	end)
end

notice.OnClientEvent:Connect(function(kind: any, a: any, b: any)
	if kind == "Harbor" and typeof(a) == "number" and typeof(b) == "number" then
		show(`⚓ Harbor reached on day {a} — run saved. Act {ROMAN[b] or tostring(b)} begins.`, 6)
	elseif kind == "Loaded" then
		show(if a == true then "New run started" else "Run loaded", 3)
	end
end)
