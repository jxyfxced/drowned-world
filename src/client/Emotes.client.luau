--!strict
-- Emotes (row 31 gap list, B-AI 2026-12-10). C (or the 💃 entry in the phone Menu) opens a row of round buttons at
-- the bottom; tap one and your character waves, points, cheers, laughs or dances. Moving, jumping, sitting or
-- swimming stops it. Only cosmetic: the animation plays on your own character's Animator, which Roblox replicates
-- to everyone by itself, so there is no RemoteEvent and nothing for the server to decide.
-- Animations are Roblox's own default R15 emotes (ids in Config.EMOTES). R6 avatars skip them.
-- TODO(brother): our own emote animations / icons (docs/art-needed.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local E = Config.EMOTES
local player = Players.LocalPlayer

local DARK = Color3.fromRGB(30, 30, 36)
local LIGHT = Color3.fromRGB(235, 240, 245)

local gui = Instance.new("ScreenGui")
gui.Name = "Emotes"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local SIZE = E.ButtonSize
local row = Instance.new("Frame")
row.Name = "EmoteRow"
row.AnchorPoint = Vector2.new(0.5, 1)
row.Position = UDim2.new(0.5, 0, 1, -E.BottomOffset)
row.Size = UDim2.fromOffset(#E.List * (SIZE + 8), SIZE + 20)
row.BackgroundTransparency = 1
row.Visible = false
row.Parent = gui

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = row

-- Playing -------------------------------------------------------------------------------------------

local current: AnimationTrack? = nil
local startedAt = 0
local cache: { [Animator]: { [string]: AnimationTrack } } = setmetatable({}, { __mode = "k" }) :: any

local function stop()
	if current then
		current:Stop(0.25)
		current = nil
	end
end

local function play(info: { Name: string, Id: string, Loop: boolean })
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 or not CanAct.Check(player) then
		return
	end
	local state = humanoid:GetState()
	if humanoid.Sit or state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Freefall then
		return
	end
	stop()
	local tracks = cache[animator]
	if not tracks then
		tracks = {}
		cache[animator] = tracks
	end
	local track = tracks[info.Name]
	if not track then
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. info.Id
		track = animator:LoadAnimation(anim)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = info.Loop
		tracks[info.Name] = track
	end
	local t = track :: AnimationTrack
	t:Play(0.2)
	current = t
	startedAt = os.clock()
	player:SetAttribute("Emote", info.Name) -- for tests and other client scripts; the server never reads it
	t.Stopped:Once(function()
		if current == t then
			current = nil
		end
		if current == nil then
			player:SetAttribute("Emote", nil)
		end
	end)
end

-- Moving / jumping / sitting / swimming / dying ends the emote (a short grace so the tap itself doesn't).
RunService.Heartbeat:Connect(function()
	if not current then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		stop()
		return
	end
	if os.clock() - startedAt < 0.15 then
		return
	end
	local state = humanoid:GetState()
	if humanoid.MoveDirection.Magnitude > 0.1 or humanoid.Jump or humanoid.Sit
		or state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Freefall then
		stop()
	end
end)

player.CharacterAdded:Connect(function()
	current = nil
	player:SetAttribute("Emote", nil)
end)

-- Buttons -------------------------------------------------------------------------------------------

local function setOpen(open: boolean)
	if open and HudBus.GetState("Swimming") == true then
		open = false -- in the water C / L2 dive instead (Dive.client)
	end
	if open and not CanAct.Check(player) then
		open = false -- down or dead: no emotes
	end
	row.Visible = open
end

for i, info in E.List do
	local holder = Instance.new("Frame")
	holder.Name = info.Name
	holder.LayoutOrder = i
	holder.Size = UDim2.fromOffset(SIZE, SIZE + 18)
	holder.BackgroundTransparency = 1
	holder.Parent = row

	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Size = UDim2.fromOffset(SIZE, SIZE)
	button.BackgroundColor3 = DARK
	button.BackgroundTransparency = 0.25
	button.Font = Enum.Font.GothamBold
	button.TextSize = math.floor(SIZE * 0.45)
	button.TextColor3 = LIGHT
	button.Text = info.Icon
	button.Parent = holder
	UiTheme.Chunky(button, "info")
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = button

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 16, 0, 16)
	label.Position = UDim2.new(0.5, 0, 0, SIZE + 2)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = LIGHT
	label.Text = info.Name
	label.Parent = holder
	UiTheme.Text(label)

	button.Activated:Connect(function()
		play(info)
		if E.CloseOnPick then
			setOpen(false)
		end
	end)
end

HudBus.Register("Emotes", function()
	setOpen(not row.Visible)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == E.Key then
		setOpen(not row.Visible)
	end
end)

-- Going down: the dance stops and the row closes.
player:GetAttributeChangedSignal("Downed"):Connect(function()
	if player:GetAttribute("Downed") ~= nil then
		stop()
		setOpen(false)
	end
end)
