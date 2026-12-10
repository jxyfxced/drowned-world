--!strict
-- Our own look for every "E to use" prompt (brother A 2026-12-10: "better E to interact ui, less clutter"). The
-- Roblox box (key, action, object name on a dark panel) becomes what the hits show: one round key bubble and one
-- outlined word next to it. Holding fills the bubble. On a phone the bubble shows a hand and is a button: tap it.
-- Only the look changes: ProximityPromptService still decides which prompt shows (one at a time, TapToUse) and the
-- server still runs Triggered.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local INK = Color3.fromRGB(20, 16, 12)
local FILL = Color3.fromRGB(255, 210, 60)

local function custom(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Style = Enum.ProximityPromptStyle.Custom
	end
end
for _, d in workspace:GetDescendants() do
	custom(d)
end
workspace.DescendantAdded:Connect(custom)

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	local name = prompt.KeyboardKeyCode.Name
	return if #name <= 2 then name else UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
end

local shown: { [ProximityPrompt]: BillboardGui } = {}

local function adorneeOf(prompt: ProximityPrompt): Instance?
	local p = prompt.Parent
	if p and p:IsA("Model") then
		return p.PrimaryPart or p:FindFirstChildWhichIsA("BasePart", true)
	end
	return p
end

ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or shown[prompt] then
		return
	end
	local touch = inputType == Enum.ProximityPromptInputType.Touch
	local gui = Instance.new("BillboardGui")
	gui.Name = "PromptLook"
	gui.Adornee = adorneeOf(prompt)
	gui.AlwaysOnTop = true
	gui.Active = touch
	gui.Size = UDim2.fromOffset(190, 60)
	gui.SizeOffset = Vector2.new(0.32, 0) -- the bubble sits on the thing, the word to its right
	gui.StudsOffset = Vector3.new(0, 1.2, 0)
	gui.ResetOnSpawn = false

	local bubble = Instance.new("TextButton")
	bubble.Name = "Key"
	bubble.AutoButtonColor = false
	bubble.Active = touch
	bubble.Size = UDim2.fromOffset(52, 52)
	bubble.Position = UDim2.fromOffset(2, 4)
	bubble.BackgroundColor3 = Color3.new(1, 1, 1)
	bubble.Font = Enum.Font.FredokaOne
	bubble.TextSize = if touch then 26 else 30
	bubble.TextColor3 = INK
	bubble.Text = keyText(prompt, inputType)
	bubble.ZIndex = 3
	bubble.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = bubble
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Thickness = 3.5
	ring.Color = INK
	ring.Parent = bubble

	-- hold: the bubble fills with yellow from the bottom
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0)
	fill.BackgroundColor3 = FILL
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = bubble
	local fr = Instance.new("UICorner")
	fr.CornerRadius = UDim.new(0.5, 0)
	fr.Parent = fill

	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.Position = UDim2.fromOffset(62, 8)
	word.Size = UDim2.new(1, -64, 0, 44)
	word.Font = Enum.Font.FredokaOne
	word.TextSize = 28
	word.TextXAlignment = Enum.TextXAlignment.Left
	word.TextColor3 = Color3.new(1, 1, 1)
	word.Text = prompt.ActionText
	word.Parent = gui
	local ink = Instance.new("UIStroke")
	ink.Thickness = 3
	ink.Color = INK
	ink.Parent = word

	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = bubble
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	local holdTween: Tween? = nil
	local c1 = prompt.PromptButtonHoldBegan:Connect(function()
		holdTween = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		holdTween:Play()
	end)
	local c2 = prompt.PromptButtonHoldEnded:Connect(function()
		if holdTween then
			holdTween:Cancel()
		end
		fill.Size = UDim2.fromScale(1, 0)
	end)
	local c3 = prompt.Triggered:Connect(function()
		scale.Scale = 1.25
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	local c4 = prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
		word.Text = prompt.ActionText
	end)
	if touch then
		bubble.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end)
		bubble.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end)
	end
	gui.Destroying:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
		c3:Disconnect()
		c4:Disconnect()
	end)
	gui.Parent = playerGui
	shown[prompt] = gui
end)

ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
	local gui = shown[prompt]
	shown[prompt] = nil
	if gui then
		gui:Destroy()
	end
end)
