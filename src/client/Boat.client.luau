--!strict
-- Boat hint (BoatService): while you sit in a crew boat, a small card at the bottom says how to drive and get out.
-- Display only.
local Players = game:GetService("Players")

local HudBus = require(script.Parent:WaitForChild("HudBus"))

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "BoatHint"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local card = Instance.new("TextLabel")
card.AnchorPoint = Vector2.new(0.5, 1)
card.Position = UDim2.new(0.5, 0, 1, -110)
card.Size = UDim2.fromOffset(300, 38)
card.BackgroundColor3 = Color3.fromRGB(20, 40, 70)
card.BackgroundTransparency = 0.25
card.TextColor3 = Color3.new(1, 1, 1)
card.Font = Enum.Font.FredokaOne
card.TextScaled = true
card.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = card
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 10)
pad.PaddingRight = UDim.new(0, 10)
pad.PaddingTop = UDim.new(0, 4)
pad.PaddingBottom = UDim.new(0, 4)
pad.Parent = card

local function watch(char: Model)
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
		local seat = hum.SeatPart
		local boat = seat and seat.Parent
		local inBoat = boat ~= nil and boat:GetAttribute("Boat") ~= nil
		gui.Enabled = inBoat
		if inBoat and seat then
			local driver = seat.Name == "DriverSeat"
			if HudBus.IsTouch() then
				card.Text = if driver then "🕹️ Stick to drive · ⬆ Jump out" else "🚤 Riding! ⬆ Jump out"
			else
				card.Text = if driver then "🚤 W S go · A D turn · Space out" else "🚤 Riding! Space to get out"
			end
		end
	end)
end
if player.Character then
	task.spawn(watch, player.Character)
end
player.CharacterAdded:Connect(watch)
