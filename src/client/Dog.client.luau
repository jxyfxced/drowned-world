--!strict
-- Stray dogs (DogService). V hits the nearest wild dog in range (the mobile Hit button does the same through HudBus
-- "DogHit"); the server checks everything. Bubbles over each dog: "grrr!" while it growls (its tell; the server also
-- turns its eyes red), "sniff?" while it smells your fish, hearts when it's tamed. While you own a dog, three buttons
-- on the right: Follow / Stay / Attack (Remotes.DogRequest "Cmd").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DogRequest") :: RemoteEvent

local D = Config.DOGS
local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Dogs")

local gui = Instance.new("ScreenGui")
gui.Name = "Dogs"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, -290)
toast.Size = UDim2.fromOffset(300, 28)
toast.BackgroundTransparency = 0.35
toast.BackgroundColor3 = Color3.fromRGB(40, 28, 16)
toast.TextColor3 = Color3.fromRGB(255, 230, 150)
toast.Font = Enum.Font.GothamBold
toast.TextScaled = true
toast.Visible = false
toast.Parent = gui
local toastCorner = Instance.new("UICorner")
toastCorner.CornerRadius = UDim.new(0, 8)
toastCorner.Parent = toast

local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(1.8, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

-- Follow / Stay buttons: a small row in the top-right corner under the places/bosses counter (not the mid-right
-- camera side, not the bottom thumbs, not the left menu column or the objective card; lessons.md HUD line).
local panel = Instance.new("Frame")
panel.Name = "DogButtons"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -12, 0, 120)
panel.Size = UDim2.fromOffset(268, 42)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui
-- Left of the mini map (top-right corner is the mini map's, brother A 2026-12-11).
local function besideMap()
	local cam = workspace.CurrentCamera
	local px = (Config :: any).MinimapPx(if cam then cam.ViewportSize.Y else 720)
	panel.Position = UDim2.new(1, -(Config.MINIMAP.Right + px + (if px > 0 then 12 else 0)), panel.Position.Y.Scale, panel.Position.Y.Offset)
end
besideMap()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(besideMap)
end
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.Padding = UDim.new(0, 8)
list.Parent = panel

local function makeButton(name: string, text: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.new(0, 84, 1, 0)
	b.Text = text
	b.TextScaled = true
	b.Parent = panel
	UiTheme.Button(b, "plain")
	return b
end
local followBtn = makeButton("Follow", "🐾 Follow")
local stayBtn = makeButton("Stay", "✋ Stay")
local attackBtn = makeButton("Attack", "⚔ Attack")

local function refreshPanel()
	local owned = (player:GetAttribute("Dogs") :: number?) or 0
	panel.Visible = owned > 0 and player:GetAttribute("InLobby") ~= true
	local mode = player:GetAttribute("DogMode")
	UiTheme.Button(followBtn, if mode ~= "Stay" and mode ~= "Attack" then "go" else "plain")
	UiTheme.Button(stayBtn, if mode == "Stay" then "go" else "plain")
	UiTheme.Button(attackBtn, if mode == "Attack" then "go" else "plain")
end
player:GetAttributeChangedSignal("Dogs"):Connect(refreshPanel)
player:GetAttributeChangedSignal("DogMode"):Connect(refreshPanel)
player:GetAttributeChangedSignal("InLobby"):Connect(refreshPanel)
refreshPanel()

followBtn.Activated:Connect(function()
	requestEvent:FireServer("Cmd", "Follow")
end)
stayBtn.Activated:Connect(function()
	requestEvent:FireServer("Cmd", "Stay")
end)
attackBtn.Activated:Connect(function()
	requestEvent:FireServer("Cmd", "Attack")
end)

-- Hitting wild dogs.
local function nearest(): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local best: Model? = nil
	local bestDist = D.HitRange
	for _, child in folder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart and child:GetAttribute("Owner") == nil
			and child:GetAttribute("State") ~= "Flee" then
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
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("DogNear", near) -- MobileHud's main button becomes Hit
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		hit()
	end
end)

HudBus.RegisterAction("DogHit", function(down: boolean)
	if down then
		hit()
	end
end)

requestEvent.OnClientEvent:Connect(function(action: string, ok: boolean, reason: string)
	if action == "Tame" then
		if ok then
			showToast("❤ The dog is yours! It follows you")
		elseif reason == "max" then
			showToast(`You already have {D.MaxPerPlayer} dogs`)
		elseif reason == "no food" then
			showToast("It wants a grilled fish in your hand 🍖")
		end
	elseif action == "Hit" then
		if ok and reason == "fled" then
			showToast("Yelp! The dog jumped in the sea and swam off")
		elseif not ok and reason == "too far" then
			showToast("Too far away")
		end
	elseif action == "Cmd" and ok then
		showToast(if reason == "Stay" then "✋ Your dogs stay here"
			elseif reason == "Attack" then "⚔ Your dogs chase off strays and lizards"
			else "🐾 Your dogs follow you")
	end
end)

-- Bubbles per dog.
-- Signs, not written sounds (the growl and sniff are real sounds).
local BUBBLE: { [string]: string } = { Growl = "❗", Sniff = "❓" }
local SOUND: { [string]: string } = { Growl = "Growl", Sniff = "Sniff" }

local function watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local body = model:WaitForChild("Body", 5)
	if not (body and body:IsA("BasePart")) then
		return
	end
	local bubble = Instance.new("BillboardGui")
	bubble.Size = UDim2.fromOffset(72, 26)
	bubble.StudsOffset = Vector3.new(0, 2.6, 0)
	bubble.AlwaysOnTop = true
	bubble.Enabled = false
	bubble.Adornee = body
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = text
	text.Parent = bubble
	bubble.Parent = model
	local hearts = false
	local lastState = ""
	local function onState()
		if hearts then
			return
		end
		local state = (model:GetAttribute("State") :: string?) or ""
		local word = BUBBLE[state]
		bubble.Enabled = word ~= nil
		if word then
			text.Text = word
			text.TextColor3 = if state == "Growl" then Color3.fromRGB(200, 40, 40) else Color3.fromRGB(120, 80, 40)
		end
		if SOUND[state] and state ~= lastState then
			Audio.Play(SOUND[state], (body :: BasePart).Position)
		end
		lastState = state
	end
	model:GetAttributeChangedSignal("State"):Connect(onState)
	onState()
	model:GetAttributeChangedSignal("Owner"):Connect(function()
		hearts = true
		text.Text = "❤ ❤ ❤"
		text.TextColor3 = Color3.fromRGB(230, 60, 90)
		bubble.Enabled = true
		task.delay(2, function()
			hearts = false
			bubble.Enabled = false
		end)
	end)
	model:GetAttributeChangedSignal("Bites"):Connect(function()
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
