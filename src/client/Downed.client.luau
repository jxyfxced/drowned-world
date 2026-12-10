--!strict
-- Downed, not dead (DownedService). Turns this character's Dead state off so health 0 goes to the server's downed
-- rule instead. While you are down: a red edge on the screen, "💀 Wait for help!", the seconds left and, after a
-- moment, one big "🏠 Home" button (respawn on your raft). The red glow and 💀 badge over a downed player come from
-- the server (DownedService), so every player sees them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local D = Config.DOWNED
local requestEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DownedRequest") :: RemoteEvent

local function onCharacter(character: Model)
	local hum = character:WaitForChild("Humanoid", 10)
	if hum and hum:IsA("Humanoid") then
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Your own screen ------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Downed"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local edge = Instance.new("Frame")
edge.AnchorPoint = Vector2.new(0.5, 0.5)
edge.Position = UDim2.fromScale(0.5, 0.5)
edge.Size = UDim2.new(1, -40, 1, -40) -- the stroke draws outside the frame: inset so it shows on screen
edge.BackgroundTransparency = 1
edge.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(220, 30, 30)
stroke.Thickness = 40
stroke.Transparency = 0.35
stroke.Parent = edge

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.22)
title.Size = UDim2.fromOffset(520, 70)
title.BackgroundTransparency = 1
title.Font = Enum.Font.LuckiestGuy
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 90, 80)
title.TextStrokeTransparency = 0
title.Text = "💀 Wait for help!"
title.Parent = gui

local count = title:Clone()
count.Position = UDim2.fromScale(0.5, 0.31)
count.Size = UDim2.fromOffset(200, 60)
count.TextColor3 = Color3.new(1, 1, 1)
count.Text = ""
count.Parent = gui

local home = Instance.new("TextButton")
home.AnchorPoint = Vector2.new(0.5, 0.5)
home.Position = UDim2.fromScale(0.5, 0.75) -- under your character, above the tool bar
home.Size = UDim2.fromOffset(240, 84)
home.BackgroundColor3 = Color3.fromRGB(60, 170, 80)
home.Font = Enum.Font.LuckiestGuy
home.TextScaled = true
home.TextColor3 = Color3.new(1, 1, 1)
home.TextStrokeTransparency = 0.3
home.Text = "🏠 Home"
home.Visible = false
home.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 18)
corner.Parent = home
local hs = Instance.new("UIStroke")
hs.Thickness = 4
hs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
hs.Color = Color3.fromRGB(20, 70, 30)
hs.Parent = home
home.Activated:Connect(function()
	requestEvent:FireServer("Home")
end)

local downSince = 0
local function refreshMine()
	local untilT = player:GetAttribute("Downed")
	gui.Enabled = typeof(untilT) == "number"
	if gui.Enabled then
		downSince = os.clock()
		home.Visible = false
	end
end
player:GetAttributeChangedSignal("Downed"):Connect(refreshMine)
refreshMine()

RunService.RenderStepped:Connect(function()
	if not gui.Enabled then
		return
	end
	local untilT = player:GetAttribute("Downed")
	if typeof(untilT) == "number" then
		count.Text = tostring(math.max(0, math.ceil(untilT - os.time())))
	end
	home.Visible = os.clock() - downSince >= D.RespawnButtonAfter
	stroke.Transparency = 0.35 + 0.25 * math.sin(os.clock() * 4)
end)
