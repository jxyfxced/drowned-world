--!strict
-- Ping wheel (PingService, B-AI). Tap T = a "Look" pin where the mouse aims; hold T = a wheel of 4 pins: move the
-- mouse toward one and let go (or click one). Phones: the 📍 button opens the wheel; the pin goes where the camera
-- looks. This script only asks (Remotes.Ping) and draws what the server sends back: ("Show", userId, name, kind, at).
-- Pins live in workspace.LocalPings (this client only); one pin per player, it fades after Config.PING.Seconds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local HudBus = require(script.Parent:WaitForChild("HudBus")) :: any

local P = Config.PING
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Ping") :: RemoteEvent

local folder = Instance.new("Folder")
folder.Name = "LocalPings"
folder.Parent = workspace

local pins: { [number]: Model } = {}

local function round(obj: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = obj
end

-- Where the player aims: from the camera through a screen point; the first thing hit, else far along the ray.
local function aimAt(screen: Vector2): Vector3
	local camera = workspace.CurrentCamera
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { folder }
	if player.Character then
		table.insert(skip, player.Character)
	end
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = false
	local reach = P.MaxRange - 10
	local hit = workspace:Raycast(ray.Origin, ray.Direction * reach, params)
	if hit then
		return hit.Position
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local far = ray.Origin + ray.Direction * math.min(reach, 150)
	if root and root:IsA("BasePart") and (far - root.Position).Magnitude > reach then
		far = root.Position + (far - root.Position).Unit * reach
	end
	return far
end

local function send(kind: string, at: Vector3)
	remote:FireServer(kind, at)
end

---------------------------------------------------------------- pins

local function showPin(userId: number, name: string, kind: string, at: Vector3)
	local info = P.Kinds[kind]
	if not info then
		return
	end
	local old = pins[userId]
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Ping_" .. userId
	local anchor = Instance.new("Part")
	anchor.Name = "Spot"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = at
	anchor.Parent = model
	-- a thin glowing post so the pin is easy to find on the open sea
	local beam = Instance.new("Part")
	beam.Name = "Beam"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = info.Color
	beam.Transparency = 0.35
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(10, 0.35, 0.35)
	beam.CFrame = CFrame.new(at + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Parent = model
	local ring = Instance.new("Part")
	ring.Name = "Ring"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = info.Color
	ring.Transparency = 0.4
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.15, 3, 3)
	ring.CFrame = CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = model

	local board = Instance.new("BillboardGui")
	board.Name = "Pin"
	board.AlwaysOnTop = true
	board.Size = UDim2.fromOffset(140, 72)
	board.StudsOffset = Vector3.new(0, 12, 0)
	board.LightInfluence = 0
	board.Adornee = anchor
	board.Parent = anchor
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.new(1, 0, 0, 32)
	icon.Font = Enum.Font.GothamBold
	icon.TextScaled = true
	icon.Text = info.Icon
	icon.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	-- plain outlined text, the house style for in-world labels (A-AI's UiStyle.client)
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(0, 34)
	label.Size = UDim2.new(1, 0, 0, 36)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = name .. ": " .. info.Label
	label.Parent = board
	model.Parent = folder
	pins[userId] = model

	Audio.Play("Pickup", nil, 1.5)

	local born = os.clock()
	task.spawn(function()
		while model.Parent and os.clock() - born < P.Seconds do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				label.Text = string.format("%s: %s\n%d m", name, info.Label, math.floor((root.Position - at).Magnitude / 3.5))
			end
			task.wait(0.2)
		end
		if not model.Parent then
			return
		end
		local fade = TweenInfo.new(0.6)
		TweenService:Create(beam, fade, { Transparency = 1 }):Play()
		TweenService:Create(ring, fade, { Transparency = 1 }):Play()
		TweenService:Create(icon, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.6)
		if pins[userId] == model then
			pins[userId] = nil
		end
		model:Destroy()
	end)
end

remote.OnClientEvent:Connect(function(what: string, userId: number, name: string, kind: string, at: Vector3)
	if what == "Show" and typeof(at) == "Vector3" and typeof(userId) == "number" then
		showPin(userId, tostring(name), kind, at)
	end
end)

---------------------------------------------------------------- the wheel

local gui = Instance.new("ScreenGui")
gui.Name = "PingWheel"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")

local wheel = Instance.new("Frame")
wheel.Name = "Wheel"
wheel.AnchorPoint = Vector2.new(0.5, 0.5)
wheel.Size = UDim2.fromOffset(220, 220)
wheel.BackgroundTransparency = 1
wheel.Visible = false
wheel.Parent = gui

local OFFSETS = { Vector2.new(0, -72), Vector2.new(72, 0), Vector2.new(0, 72), Vector2.new(-72, 0) }
local wheelButtons: { [string]: TextButton } = {}
local aim: Vector3? = nil -- the spot chosen when the wheel opened

local function closeWheel()
	wheel.Visible = false
	aim = nil
end

local function choose(kind: string)
	local spot = aim
	closeWheel()
	if spot then
		send(kind, spot)
	end
end

for i, kind in P.Order do
	local info = P.Kinds[kind]
	local b = Instance.new("TextButton")
	b.Name = kind
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(0.5, OFFSETS[i].X, 0.5, OFFSETS[i].Y)
	b.Size = UDim2.fromOffset(66, 66)
	b.BackgroundColor3 = Color3.fromRGB(25, 35, 45)
	b.BackgroundTransparency = 0.2
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = info.Icon .. "\n" .. info.Label
	b.Parent = wheel
	round(b)
	local stroke = Instance.new("UIStroke")
	stroke.Color = info.Color
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	b.Activated:Connect(function()
		choose(kind)
	end)
	wheelButtons[kind] = b
end

local cancel = Instance.new("TextButton")
cancel.Name = "Cancel"
cancel.AnchorPoint = Vector2.new(0.5, 0.5)
cancel.Position = UDim2.fromScale(0.5, 0.5)
cancel.Size = UDim2.fromOffset(40, 40)
cancel.BackgroundColor3 = Color3.fromRGB(25, 35, 45)
cancel.BackgroundTransparency = 0.3
cancel.Font = Enum.Font.GothamBold
cancel.TextSize = 18
cancel.TextColor3 = Color3.new(1, 1, 1)
cancel.Text = "✕"
cancel.Parent = wheel
round(cancel)
cancel.Activated:Connect(closeWheel)

local function openWheel(at: Vector2, spot: Vector3)
	aim = spot
	wheel.Position = UDim2.fromOffset(at.X, at.Y)
	wheel.Visible = true
end

-- Which wheel button the mouse points at (from the wheel's middle), or nil near the middle.
local function pointed(): string?
	local m = UserInputService:GetMouseLocation()
	local c = wheel.AbsolutePosition + wheel.AbsoluteSize / 2
	local d = m - c
	if d.Magnitude < 25 then
		return nil
	end
	if math.abs(d.X) > math.abs(d.Y) then
		return if d.X > 0 then P.Order[2] else P.Order[4]
	end
	return if d.Y < 0 then P.Order[1] else P.Order[3]
end

local function busy(): boolean
	return not P.Enabled or player:GetAttribute("InCutscene") ~= nil
end

-- PC: T
local downAt: number? = nil
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or input.KeyCode ~= P.Key or busy() then
		return
	end
	local stamp = os.clock()
	downAt = stamp
	local mouse = UserInputService:GetMouseLocation()
	local spot = aimAt(mouse)
	aim = spot
	task.delay(P.HoldSeconds, function()
		if downAt == stamp then
			openWheel(mouse, spot)
		end
	end)
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode ~= P.Key or downAt == nil then
		return
	end
	downAt = nil
	if wheel.Visible then
		local kind = pointed()
		if kind then
			choose(kind)
		else
			closeWheel()
		end
	elseif aim then
		local spot = aim
		aim = nil
		send(P.Order[1], spot)
	end
end)

-- Phones: a 📍 button opens the wheel in the middle of the screen; the pin goes where the camera looks.
local phoneButton = Instance.new("TextButton")
phoneButton.Name = "PingButton"
phoneButton.AnchorPoint = Vector2.new(1, 0)
-- Left of the mini map, level with its top, so it never covers the map (boss 2026-12-11: "pin is over map").
local function placePhone()
	local M = (Config :: any).MINIMAP
	local cam = workspace.CurrentCamera
	local px = if M and M.Enabled then (Config :: any).MinimapPx(if cam then cam.ViewportSize.Y else 720) else 0
	if px > 0 then
		-- this gui ignores the top-bar inset and the mini map's does not: add the inset to land level with the map
		local inset = game:GetService("GuiService"):GetGuiInset().Y
		phoneButton.Position = UDim2.new(1, -(M.Right + px + (M.PinGap or 10)), 0, math.max(4, inset + M.Top + 6))
	else
		phoneButton.Position = UDim2.new(1, -12, 0, 8)
	end
end
placePhone()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placePhone)
end
phoneButton.Size = UDim2.fromOffset(48, 48)
phoneButton.BackgroundColor3 = Color3.fromRGB(25, 35, 45)
phoneButton.BackgroundTransparency = 0.25
phoneButton.Font = Enum.Font.GothamBold
phoneButton.TextSize = 24
phoneButton.Text = "📍"
phoneButton.Parent = gui
round(phoneButton)

local function refreshPhone()
	phoneButton.Visible = P.Enabled
		and HudBus.IsTouch()
		and player:GetAttribute("InCutscene") == nil
		and player:GetAttribute("InLobby") ~= true -- the Dock has no crew to ping (it sat under the Badges button)
end
player:GetAttributeChangedSignal("InLobby"):Connect(refreshPhone)
phoneButton.Activated:Connect(function()
	if busy() then
		return
	end
	if wheel.Visible then
		closeWheel()
		return
	end
	local size = workspace.CurrentCamera.ViewportSize
	local middle = Vector2.new(size.X / 2, size.Y / 2)
	openWheel(middle, aimAt(middle))
end)
player:GetAttributeChangedSignal("InCutscene"):Connect(function()
	refreshPhone()
	if busy() then
		closeWheel()
	end
end)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshPhone)
player:GetAttributeChangedSignal("ForceMobileHud"):Connect(refreshPhone)
refreshPhone()
