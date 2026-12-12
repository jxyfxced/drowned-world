--!strict
-- Mutants (MutantService): V (or a click with your weapon out) hits the nearest one in range; the phone Hit button
-- does the same through HudBus "MutantHit". The server checks everything. A short toast when one turns back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MutantRequest") :: RemoteEvent

local C = Config.MUTANTS
local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Mutants")

local gui = Instance.new("ScreenGui")
gui.Name = "Mutant"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -224)
hint.Size = UDim2.fromOffset(200, 26)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(20, 50, 40)
hint.TextColor3 = Color3.fromRGB(210, 255, 235)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Text = "V: hit!"
hint.Visible = false
hint.Parent = gui

local toast = hint:Clone()
toast.Position = UDim2.new(0.5, 0, 1, -257)
toast.Size = UDim2.fromOffset(260, 26)
toast.TextColor3 = Color3.fromRGB(255, 230, 120)
toast.Parent = gui

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(1.6, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

-- Its body size counts: a Tank Crab can be hit from further away than a Snapper.
local function reachOf(m: Model): number
	local root = m.PrimaryPart
	if not root then
		return C.HitRange
	end
	local s = root.Size
	return C.HitRange + math.max(s.X, s.Z) / 2
end

local function nearest(): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local best: Model? = nil
	local bestDist = math.huge
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart and child:GetAttribute("State") ~= "Beaten" then
			local d = (child.PrimaryPart.Position - root.Position).Magnitude
			if d <= reachOf(child) and d < bestDist then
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
		requestEvent:FireServer("Hit", target, require(script.Parent:WaitForChild("AimPoint")).On(target))
	end
end

local wasNear = false
RunService.RenderStepped:Connect(function()
	local near = nearest() ~= nil
	hint.Visible = near and not HudBus.IsTouch()
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("MutantNear", near) -- MobileHud shows its Hit button
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V or (input.UserInputType == Enum.UserInputType.MouseButton1 and HudBus.GetState("Tool") == "Weapon") then
		hit()
	end
end)

HudBus.RegisterAction("MutantHit", function(down: boolean)
	if down then
		hit()
	end
end)

requestEvent.OnClientEvent:Connect(function(action: string, ok: boolean, reason: string)
	if action ~= "Hit" then
		return
	end
	if ok and reason == "beaten" then
		showToast("The water let go! They're OK now")
	elseif not ok and reason == "too far" then
		showToast("Too far away")
	end
end)
