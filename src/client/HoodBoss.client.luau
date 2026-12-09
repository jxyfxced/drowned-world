--!strict
-- Big Sal fight on this screen (HoodBossService). Shows his name + one pip per valve while your crew fights him,
-- a "hit the valve" hint when it glows, and asks the server to hit (V, a click on the valve, or the mobile Hit
-- button through HudBus action "HoodHit"). The server checks everything; this only shows and asks.
-- Also: the hose shove (the server sends the push, the client moves its own character) and the win line.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

if not Config.HOOD_BOSS.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HoodBoss") :: RemoteEvent
local bosses = workspace:WaitForChild("HoodBosses")
local rafts = workspace:WaitForChild("Rafts")

local gui = Instance.new("ScreenGui")
gui.Name = "HoodBoss"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local bar = Instance.new("TextLabel")
bar.Name = "Bar"
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP + 62)
bar.Size = UDim2.fromOffset(260, 38)
bar.BackgroundColor3 = Color3.fromRGB(30, 60, 90)
bar.BackgroundTransparency = 0.15
bar.TextColor3 = Color3.fromRGB(255, 255, 255)
bar.Font = Enum.Font.FredokaOne
bar.TextSize = 22
bar.Visible = false
bar.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = bar

local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -150)
hint.Size = UDim2.fromOffset(420, 40)
hint.BackgroundTransparency = 1
hint.TextColor3 = Color3.fromRGB(120, 255, 200)
hint.TextStrokeTransparency = 0.2
hint.Font = Enum.Font.FredokaOne
hint.TextSize = 28
hint.Text = if HudBus.IsTouch() then "Hit the glowing valve!" else "V: hit the glowing valve!"
hint.Visible = false
hint.Parent = gui

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP + 110)
toast.Size = UDim2.fromOffset(520, 40)
toast.BackgroundTransparency = 1
toast.TextColor3 = Color3.fromRGB(255, 255, 255)
toast.TextStrokeTransparency = 0.2
toast.Font = Enum.Font.FredokaOne
toast.TextSize = 24
toast.TextWrapped = true
toast.Visible = false
toast.Parent = gui

local function show(text: string, seconds: number)
	toast.Text = text
	toast.Visible = true
	local mine = text
	task.delay(seconds, function()
		if toast.Text == mine then
			toast.Visible = false
		end
	end)
end

local function crewRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return raft and raft.Name
end

local function mySal(): Model?
	local name = crewRaftName()
	local m = name and bosses:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

RunService.Heartbeat:Connect(function()
	local sal = mySal()
	local fighting = sal ~= nil and sal:GetAttribute("State") == "Fight"
	bar.Visible = fighting
	if sal and fighting then
		local left = (sal:GetAttribute("ValvesLeft") :: number?) or 0
		local total = (sal:GetAttribute("ValvesTotal") :: number?) or left
		bar.Text = `{sal:GetAttribute("BossName") or "Big Sal"}  {string.rep("● ", left)}{string.rep("○ ", total - left)}`
		local valve = sal:FindFirstChild("Valve")
		hint.Visible = valve ~= nil and valve:GetAttribute("Open") == true
	else
		hint.Visible = false
	end
end)

local function tryHit(): boolean
	local sal = mySal()
	local valve = sal and sal:FindFirstChild("Valve")
	if valve and valve:GetAttribute("Open") == true then
		remote:FireServer("Hit")
		return true
	end
	return false
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		tryHit()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		-- A click/tap right on the glowing valve hits it too.
		local sal = mySal()
		local valve = sal and sal:FindFirstChild("Valve")
		local cam = workspace.CurrentCamera
		if valve and valve:IsA("BasePart") and cam and valve:GetAttribute("Open") == true then
			local p, on = cam:WorldToViewportPoint(valve.Position)
			if on and (Vector2.new(p.X, p.Y) - Vector2.new(input.Position.X, input.Position.Y)).Magnitude < 70 then
				tryHit()
			end
		end
	end
end)

HudBus.RegisterAction("HoodHit", function(down: boolean)
	if down then
		tryHit()
	end
end)

local REASONS: { [string]: string } = {
	["too far"] = "Get closer to his tank!",
	["closed"] = "Wait for the glow!",
	["dead"] = "You can't fight now",
}

remote.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Push" and typeof(a) == "Vector3" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = a
		end
	elseif action == "Hit" then
		if a == true then
			show("Splash! Valve shut!", 1.5)
		elseif typeof(b) == "string" and REASONS[b] then
			show(REASONS[b], 1.5)
		end
	elseif action == "Won" and typeof(a) == "string" then
		show(a, 6)
	end
end)
