--!strict
-- In-game BETA watermark: transparent background, vivid red outlined text in the clear top-right gutter.
-- Shifts cleanly beside the circular Minimap during runs and sits in the top-right corner on the Dock so nothing
-- in the middle or on mobile / PC HUD overlaps it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "BetaTag"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None
gui.DisplayOrder = 15
gui.Parent = player:WaitForChild("PlayerGui")

local tag = Instance.new("TextLabel")
tag.Name = "Label"
tag.AnchorPoint = Vector2.new(1, 0)
tag.BackgroundTransparency = 1
tag.BorderSizePixel = 0
tag.Active = false
tag.Selectable = false
tag.Font = Enum.Font.FredokaOne
tag.Text = "BETA"
tag.TextScaled = true
tag.TextColor3 = Color3.fromRGB(255, 48, 48)
tag.TextXAlignment = Enum.TextXAlignment.Right
tag.TextYAlignment = Enum.TextYAlignment.Center
tag.Parent = gui

local outline = Instance.new("UIStroke")
outline.Name = "Outline"
outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
outline.Color = Color3.fromRGB(22, 8, 12)
outline.LineJoinMode = Enum.LineJoinMode.Round
outline.Thickness = 3
outline.Transparency = 0
outline.Parent = tag

local mm = (Config :: any).MINIMAP
local function place()
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local short = vp.Y < 500
	local inLobby = player:GetAttribute("InLobby") == true
	local w = if short then 72 else 96
	local h = if short then 24 else 32
	tag.Size = UDim2.fromOffset(w, h)
	outline.Thickness = if short then 2.4 else 3

	if not inLobby and mm and mm.Enabled then
		local px = (Config :: any).MinimapPx(vp.Y)
		local rightOff = (mm.Right or 14) + px + (if short then 10 else 14)
		tag.Position = UDim2.new(1, -rightOff, 0, if short then 8 else 12)
	else
		tag.Position = UDim2.new(1, if short then -12 else -16, 0, if short then 8 else 12)
	end
end

place()
player:GetAttributeChangedSignal("InLobby"):Connect(place)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	place()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
end)
