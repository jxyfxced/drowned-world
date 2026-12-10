--!strict
-- Iguanas (IguanaService): V bonks the nearest one in range (the mobile Hit button does the same through HudBus
-- "IguanaHit"); the server checks everything. Shows a "hsss!" bubble when one hisses (its tell), a red flash when it
-- nips, and a short toast when it flops into the water.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("IguanaRequest") :: RemoteEvent

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Iguanas")

local gui = Instance.new("ScreenGui")
gui.Name = "Iguana"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Same row as the mimic hint (Mimic.client.luau); both never show at once in practice (mimics are at night).
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -224)
hint.Size = UDim2.fromOffset(220, 26)
hint.BackgroundTransparency = 0.4
hint.BackgroundColor3 = Color3.fromRGB(20, 50, 20)
hint.TextColor3 = Color3.fromRGB(220, 255, 210)
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.Text = "V: bonk the iguana"
hint.Visible = false
hint.Parent = gui

local toast = hint:Clone()
toast.Position = UDim2.new(0.5, 0, 1, -257)
toast.TextColor3 = Color3.fromRGB(255, 230, 120)
toast.Parent = gui

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(1.4, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local function nearest(): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local best: Model? = nil
	local bestDist = Config.IGUANA_HIT_RANGE
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart and child:GetAttribute("State") ~= "Flop" then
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
	hint.Visible = near and not HudBus.IsTouch()
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("IguanaNear", near) -- MobileHud shows its Hit button
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		hit()
	end
end)

HudBus.RegisterAction("IguanaHit", function(down: boolean)
	if down then
		hit()
	end
end)

requestEvent.OnClientEvent:Connect(function(action: string, ok: boolean, reason: string)
	if action ~= "Hit" then
		return
	end
	if ok and reason == "flopped" then
		showToast("The iguana flopped into the water")
		Audio.Play("Splash", nil, 1.2)
	elseif not ok and reason == "too far" then
		showToast("Too far away")
	end
end)

-- Looks: hiss bubble and nip flash, per iguana.
local function watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local head = model:WaitForChild("Head", 5)
	if not (head and head:IsA("BasePart")) then
		return
	end
	local bubble = Instance.new("BillboardGui")
	bubble.Size = UDim2.fromOffset(70, 26)
	bubble.StudsOffset = Vector3.new(0, 2, 0)
	bubble.AlwaysOnTop = true
	bubble.Enabled = false
	bubble.Adornee = head
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	text.TextColor3 = Color3.fromRGB(200, 40, 40)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.Text = "❗" -- a warning sign, not a written sound: the hiss is a real sound
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = text
	text.Parent = bubble
	bubble.Parent = model
	local wasHiss = false
	local function onState()
		local hiss = model:GetAttribute("State") == "Hiss"
		bubble.Enabled = hiss
		if hiss and not wasHiss then
			Audio.Play("Hiss", (head :: BasePart).Position)
		end
		wasHiss = hiss
	end
	model:GetAttributeChangedSignal("State"):Connect(onState)
	onState()
	model:GetAttributeChangedSignal("Nips"):Connect(function()
		local flash = Instance.new("Highlight")
		flash.FillColor = Color3.fromRGB(255, 60, 60)
		flash.FillTransparency = 0.4
		flash.OutlineTransparency = 1
		flash.Parent = model
		task.delay(0.15, function()
			flash:Destroy()
		end)
	end)
end

folder.ChildAdded:Connect(watch)
for _, child in folder:GetChildren() do
	task.spawn(watch, child)
end
