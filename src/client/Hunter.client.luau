--!strict
-- Canal Alligator client (HunterService): V or mobile Hit bonks the nearest gator in melee range,
-- shows a red-eye warning hint, and plays a bonk toast.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HunterRequest") :: RemoteEvent

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Gators")

local gui = Instance.new("ScreenGui")
gui.Name = "HunterGator"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -224)
hint.Size = UDim2.fromOffset(236, 26)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(24, 52, 24)
hint.TextColor3 = Color3.fromRGB(220, 255, 210)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Text = "V: bonk gator nose!"
hint.Visible = false
hint.Parent = gui

local function nearest(): Model?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local best: Model? = nil
	local bestDist = 11
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart and child:GetAttribute("Dead") ~= true then
			local d = (child.PrimaryPart.Position - root.Position).Magnitude
			if d <= bestDist then
				best, bestDist = child, d
			end
		end
	end
	return best
end

local function hit()
	local target = nearest()
	if target then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		requestEvent:FireServer("Hit", target)
	end
end

local wasNear = false
RunService.RenderStepped:Connect(function()
	local near = nearest() ~= nil
	hint.Visible = near and not HudBus.IsTouch() and player:GetAttribute("InCutscene") == nil
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("GatorNear", near)
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		hit()
	end
end)

HudBus.RegisterAction("GatorHit", function(down: boolean)
	if down then
		hit()
	end
end)
