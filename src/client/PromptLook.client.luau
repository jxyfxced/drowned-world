--!strict
-- Our own look for every "E to use" prompt (brother A 2026-12-10: "better E to interact ui, less clutter"). The
-- Roblox box (key, action, object name on a dark panel) becomes what the hits show: one round key bubble and one
-- outlined word next to it. On a phone the bubble shows a hand and is a button: tap it.
-- Hold prompts (HoldDuration > 0) look different at a glance (brother A 2026-12-11: "can barely see it filling up
-- not knowing to hold or press"): a thick dark ring around the key. Holding sweeps a bright yellow ring around it like
-- a clock hand and the key turns yellow; letting go empties it. Press prompts keep the plain bubble.
-- Every prompt reacts while its key / button / bubble is down (brother A 2026-12-12: "make the interact button have a
-- reaction showing it was/is being pressed"): the key bubble squashes and its rim flashes yellow until you let go.
-- Only the look changes: ProximityPromptService still decides which prompt shows (one at a time, TapToUse) and the
-- server still runs Triggered.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local KeyHint = require(script.Parent:WaitForChild("KeyHint"))

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local INK = Color3.fromRGB(20, 16, 12)
local FILL = Color3.fromRGB(255, 210, 60)
local KEY = 52 -- key bubble size (px)
local RING = 80 -- hold ring size (px): a ~11 px band shows around the key
-- one hard edge: the first half of the gradient shows, the second half is see-through
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})

-- The ring that fills around a hold key: a dark track and two yellow half-discs, each shown through a half-width clip.
-- Turning each disc's hard-edged gradient sweeps the yellow clockwise from 12 o'clock (right half 0->180, then left
-- half 180->360). Only tweens run while a hold is going; nothing runs per frame otherwise.
local function makeRing(parent: Instance): (UIGradient, UIGradient)
	local ring = Instance.new("Frame")
	ring.Name = "HoldRing"
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundColor3 = INK
	ring.BackgroundTransparency = 0.2
	ring.ZIndex = 1
	ring.Parent = parent
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	local edge = Instance.new("UIStroke") -- white rim so the ring reads on dark water and at night
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Thickness = 2.5
	edge.Color = Color3.new(1, 1, 1)
	edge.Parent = ring
	local grads: { UIGradient } = {}
	for i, side in { 1, 0 } do -- right half, then left half
		local clip = Instance.new("Frame")
		clip.Name = if side == 1 then "Right" else "Left"
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Position = UDim2.fromScale(side * 0.5, 0)
		clip.Size = UDim2.fromScale(0.5, 1)
		clip.Parent = ring
		local disc = Instance.new("Frame")
		disc.BackgroundColor3 = FILL
		disc.BorderSizePixel = 0
		disc.Position = UDim2.fromScale(-side, 0)
		disc.Size = UDim2.fromScale(2, 1)
		disc.Parent = clip
		local dc = Instance.new("UICorner")
		dc.CornerRadius = UDim.new(0.5, 0)
		dc.Parent = disc
		local g = Instance.new("UIGradient")
		g.Transparency = HALF
		g.Rotation = if i == 1 then 0 else 180
		g.Parent = disc
		grads[i] = g
	end
	return grads[1], grads[2]
end

local function custom(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Style = Enum.ProximityPromptStyle.Custom
	end
end
for _, d in workspace:GetDescendants() do
	custom(d)
end
workspace.DescendantAdded:Connect(custom)

-- The text in the bubble: a hand on a phone (the bubble is the button), the key letter on PC (KeyHint). A controller
-- gets Roblox's own button picture instead (padGlyph below); this text is only its fallback.
local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	return KeyHint.KeyText(prompt.KeyboardKeyCode)
end

local shown: { [ProximityPrompt]: GuiBase2d } = {}

-- A boat's Drive / Ride prompt (BoatService) does not float in the world: on the seat it sat over your own character
-- as you stepped up to the boat (brother A: "Ride button must not cover the player"). It shows at a fixed side spot
-- instead: on a phone above-left of the big action button (clear of jump, Run / Gull and the stick), else at the
-- bottom middle above the tool bar, where the driving card shows once you sit. Same bubble, same tap / key.
local boatScreen = Instance.new("ScreenGui")
boatScreen.Name = "BoatPrompt"
boatScreen.ResetOnSpawn = false
boatScreen.DisplayOrder = 4
boatScreen.Parent = playerGui

local function isBoatPrompt(prompt: ProximityPrompt): boolean
	local seat = prompt.Parent
	local boat = seat and seat.Parent
	if not ((prompt.Name == "DrivePrompt" or prompt.Name == "RidePrompt") and boat ~= nil and boat:GetAttribute("Boat") ~= nil) then
		return false
	end
	-- already sitting in a boat: the driving card / gauge has the side spot, so another boat's prompt stays on its seat
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local mine = hum and hum.SeatPart
	local myBoat = mine and mine.Parent
	return not (myBoat ~= nil and myBoat:GetAttribute("Boat") ~= nil)
end

-- Drive (E) and Ride (R) show together by the boat: each takes its own row at the side spot so they never overlap.
local boatSlots: { [number]: ProximityPrompt } = {}
local function takeSlot(prompt: ProximityPrompt): number
	local i = 0
	while boatSlots[i] ~= nil do
		i += 1
	end
	boatSlots[i] = prompt
	return i
end
local function freeSlot(prompt: ProximityPrompt)
	for i, p in boatSlots do
		if p == prompt then
			boatSlots[i] = nil
		end
	end
end

-- Where the phone's bubble goes (screen pixels of the TouchGui), from Roblox's jump button like MobileHud's arc.
local function phoneSpot(bubble: number): Vector2
	local touchGui = playerGui:FindFirstChild("TouchGui")
	if touchGui and touchGui:IsA("ScreenGui") then
		boatScreen.IgnoreGuiInset = touchGui.IgnoreGuiInset
	end
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	local centre: Vector2, size: number
	if jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
		centre, size = jump.AbsolutePosition + jump.AbsoluteSize / 2, jump.AbsoluteSize.X
	else
		local view = workspace.CurrentCamera.ViewportSize
		local small = math.min(view.X, view.Y) <= 500
		size = if small then 70 else 120
		local fromEdge = if small then Vector2.new(95, 90) else Vector2.new(170, 210)
		centre = Vector2.new(view.X - fromEdge.X + size / 2, view.Y - fromEdge.Y + size / 2)
	end
	-- the big main button sits straight left of jump (MobileHud); this goes up and left of it
	local big = math.round(Config.MOBILE_HUD_BUTTON_SIZE * 1.45)
	local mainX = centre.X - (size / 2 + Config.MOBILE_HUD_ARC_GAP + big / 2)
	return Vector2.new(mainX - 30, centre.Y - (big / 2 + 12 + bubble / 2))
end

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
	local hold = prompt.HoldDuration > 0
	local box = if hold then RING else KEY + 4 -- the key area: ring + key for hold, just the key for press
	local onBoat = isBoatPrompt(prompt)
	local gui: GuiBase2d
	if onBoat then
		local spot = Instance.new("Frame") -- a fixed side spot on the screen, never over the player (see isBoatPrompt)
		spot.Name = "PromptLook"
		spot.BackgroundTransparency = 1
		local high = math.max(box, 60)
		spot.Size = UDim2.fromOffset(box + 136, high)
		local rise = takeSlot(prompt) * (high + 6) -- a 2nd boat prompt sits one row higher
		if touch then
			local at = phoneSpot(box)
			spot.AnchorPoint = Vector2.new(1, 0.5) -- the bubble's centre on the spot, the word to its left (below)
			spot.Position = UDim2.fromOffset(math.round(at.X + box / 2), math.round(at.Y - rise))
		else
			spot.AnchorPoint = Vector2.new(0.5, 1)
			spot.Position = UDim2.new(0.5, 0, 1, -100 - rise)
		end
		spot.Destroying:Connect(function()
			freeSlot(prompt)
		end)
		gui = spot
	else
		local bb = Instance.new("BillboardGui")
		bb.Name = "PromptLook"
		bb.Adornee = adorneeOf(prompt)
		bb.AlwaysOnTop = true
		bb.Active = touch
		bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		bb.Size = UDim2.fromOffset(box + 136, math.max(box, 60))
		bb.SizeOffset = Vector2.new(0.32, 0) -- the bubble sits on the thing, the word to its right
		bb.StudsOffset = Vector3.new(0, 1.2, 0)
		bb.ResetOnSpawn = false
		gui = bb
	end

	local holder = Instance.new("Frame") -- ring + key pop together
	holder.Name = "KeyArea"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5) -- centre anchor: the hold swell and the pop grow evenly, not onto the word
	holder.Position = UDim2.new(0, box / 2, 0.5, 0)
	holder.Size = UDim2.fromOffset(box, box)
	holder.Parent = gui
	local rightGrad: UIGradient?, leftGrad: UIGradient? = nil, nil
	if hold then
		rightGrad, leftGrad = makeRing(holder)
	end

	local bubble = Instance.new("TextButton")
	bubble.Name = "Key"
	bubble.AutoButtonColor = false
	bubble.Active = touch
	bubble.AnchorPoint = Vector2.new(0.5, 0.5)
	bubble.Size = UDim2.fromOffset(KEY, KEY)
	bubble.Position = UDim2.fromScale(0.5, 0.5)
	bubble.BackgroundColor3 = Color3.new(1, 1, 1)
	bubble.Font = Enum.Font.FredokaOne
	bubble.TextSize = if touch then 26 else 30
	bubble.TextColor3 = INK
	bubble.Text = keyText(prompt, inputType)
	bubble.ZIndex = 2
	bubble.Parent = holder
	-- Controller: the real button picture inside the bubble; it follows a switch between keyboard and controller
	-- while the prompt is up (a phone prompt keeps its hand: it is tapped).
	local padGlyph = Instance.new("ImageLabel")
	padGlyph.Name = "Pad"
	padGlyph.BackgroundTransparency = 1
	padGlyph.AnchorPoint = Vector2.new(0.5, 0.5)
	padGlyph.Position = UDim2.fromScale(0.5, 0.5)
	padGlyph.Size = UDim2.fromScale(0.8, 0.8)
	padGlyph.ScaleType = Enum.ScaleType.Fit
	padGlyph.ZIndex = 3
	padGlyph.Visible = false
	padGlyph.Parent = bubble
	local stopWatch = KeyHint.Watch(function()
		if touch then
			return
		end
		local mode = KeyHint.Mode()
		local img = if mode == "Gamepad" then KeyHint.PadImage(prompt.GamepadKeyCode) else ""
		padGlyph.Image = img
		padGlyph.Visible = img ~= ""
		bubble.Text = if img ~= "" then ""
			else keyText(prompt, if mode == "Gamepad" then Enum.ProximityPromptInputType.Gamepad else Enum.ProximityPromptInputType.Keyboard)
	end)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = bubble
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Thickness = 3.5
	ring.Color = INK
	ring.Parent = bubble

	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0, 0.5)
	word.Position = UDim2.new(0, box + 6, 0.5, 0)
	word.Size = UDim2.new(1, -(box + 8), 0, 44)
	word.Font = Enum.Font.FredokaOne
	word.TextSize = 28
	word.TextXAlignment = Enum.TextXAlignment.Left
	word.TextColor3 = Color3.new(1, 1, 1)
	word.Text = prompt.ActionText
	word.Parent = gui
	if onBoat and touch then
		-- phone: the bubble on the spot, the word to its LEFT (the right side has Run / Gull and jump)
		holder.Position = UDim2.new(1, -box / 2, 0.5, 0)
		word.AnchorPoint = Vector2.new(0, 0.5)
		word.Position = UDim2.fromScale(0, 0.5)
		word.TextXAlignment = Enum.TextXAlignment.Right
		bubble.Text = if prompt.Name == "DrivePrompt" then "🚤" else "🪑"
	end
	local ink = Instance.new("UIStroke")
	ink.Thickness = 3
	ink.Color = INK
	ink.Parent = word

	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = holder
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	local holdTweens: { Tween } = {}
	local poppedAt = -1
	local function stopHold()
		for _, t in holdTweens do
			t:Cancel()
		end
		table.clear(holdTweens)
	end
	local c1 = prompt.PromptButtonHoldBegan:Connect(function()
		stopHold()
		local d = math.max(prompt.HoldDuration, 0.05)
		local half = TweenInfo.new(d / 2, Enum.EasingStyle.Linear)
		if rightGrad and leftGrad then
			rightGrad.Rotation = 0
			leftGrad.Rotation = 180
			table.insert(holdTweens, TweenService:Create(rightGrad, half, { Rotation = 180 }))
			table.insert(holdTweens, TweenService:Create(leftGrad, TweenInfo.new(d / 2, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, d / 2), { Rotation = 360 }))
		end
		table.insert(holdTweens, TweenService:Create(bubble, TweenInfo.new(d, Enum.EasingStyle.Linear), { BackgroundColor3 = FILL }))
		table.insert(holdTweens, TweenService:Create(scale, TweenInfo.new(d, Enum.EasingStyle.Quad), { Scale = 1.12 }))
		for _, t in holdTweens do
			t:Play()
		end
	end)
	local c2 = prompt.PromptButtonHoldEnded:Connect(function()
		stopHold()
		-- empty it quickly instead of snapping, so a let-go reads as "keep holding"
		local back = TweenInfo.new(0.15, Enum.EasingStyle.Quad)
		if rightGrad and leftGrad then
			TweenService:Create(rightGrad, back, { Rotation = 0 }):Play()
			TweenService:Create(leftGrad, back, { Rotation = 180 }):Play()
		end
		TweenService:Create(bubble, back, { BackgroundColor3 = Color3.new(1, 1, 1) }):Play()
		if os.clock() - poppedAt > 0.1 then -- a finished hold ends right after Triggered: keep its pop
			TweenService:Create(scale, back, { Scale = 1 }):Play()
		end
	end)
	-- Press reaction: its own UIScale on the bubble (the holder's UIScale is the hold grow / pop).
	local pressScale = Instance.new("UIScale")
	pressScale.Parent = bubble
	local pressRim = Instance.new("UIStroke")
	pressRim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pressRim.Color = FILL
	pressRim.Thickness = 0
	pressRim.Parent = bubble
	local pressFast = TweenInfo.new(0.06, Enum.EasingStyle.Quad)
	local function pressed(down: boolean)
		TweenService:Create(pressScale, if down then pressFast else TweenInfo.new(0.18, Enum.EasingStyle.Back), {
			Scale = if down then 0.82 else 1,
		}):Play()
		pressRim.Thickness = if down then 5 else 0
	end
	local function isKey(input: InputObject): boolean
		return input.KeyCode ~= Enum.KeyCode.Unknown
			and (input.KeyCode == prompt.KeyboardKeyCode or input.KeyCode == prompt.GamepadKeyCode)
	end
	local c5 = UserInputService.InputBegan:Connect(function(input: InputObject)
		if isKey(input) and prompt.Enabled then
			pressed(true)
		end
	end)
	local c6 = UserInputService.InputEnded:Connect(function(input: InputObject)
		if isKey(input) then
			pressed(false)
		end
	end)
	local c3 = prompt.Triggered:Connect(function()
		poppedAt = os.clock()
		scale.Scale = 1.25
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	local c4 = prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
		word.Text = prompt.ActionText
	end)
	if touch then
		bubble.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				pressed(true)
				prompt:InputHoldBegin()
			end
		end)
		bubble.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				pressed(false)
				prompt:InputHoldEnd()
			end
		end)
	end
	gui.Destroying:Connect(function()
		stopHold()
		c1:Disconnect()
		c2:Disconnect()
		c3:Disconnect()
		c4:Disconnect()
		c5:Disconnect()
		c6:Disconnect()
		stopWatch()
	end)
	gui.Parent = if onBoat then boatScreen else playerGui
	shown[prompt] = gui
end)

ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
	local gui = shown[prompt]
	shown[prompt] = nil
	if gui then
		gui:Destroy()
	end
end)
