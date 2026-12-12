--!strict
-- "Look, you got something!" pop (helpers pulling things from the water, the gull dropping its catch): a burst of
-- gold sparkles and the item's icon bouncing up out of the spot, then fading. Looks only; the server already decided.
--   ItemPop.Show(item, at, amount?)
--   ItemPop.Parse("<item>|<x>,<y>,<z>|<n>|<counter>") -> (item, at, amount)?  (the attribute the server sets)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ItemInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemInfo")) :: any
local Audio = require(script.Parent:WaitForChild("Audio")) :: any

local ItemPop = {}

function ItemPop.Parse(value: any): (string?, Vector3?, number)
	if typeof(value) ~= "string" then
		return nil, nil, 0
	end
	local parts = string.split(value, "|")
	local xyz = string.split(parts[2] or "", ",")
	local x, y, z = tonumber(xyz[1]), tonumber(xyz[2]), tonumber(xyz[3])
	if not (parts[1] and parts[1] ~= "" and x and y and z) then
		return nil, nil, 0
	end
	return parts[1], Vector3.new(x, y, z), tonumber(parts[3]) or 1
end

function ItemPop.Show(item: string, at: Vector3, amount: number?)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Position = at + Vector3.new(0, 1, 0)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 140))
	e.LightEmission = 0.8
	e.Size = NumberSequence.new(0.9, 0)
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Speed = NumberRange.new(5, 10)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = p
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(10, 10)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.LightInfluence = 0
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextStrokeTransparency = 0.2
	label.TextColor3 = Color3.new(1, 1, 1)
	local info = ItemInfo.Get(item)
	local icon = if info and info.Icon then info.Icon else "✨"
	label.Text = if amount and amount > 1 then `{icon}+{amount}` else icon
	label.Parent = gui
	p.Parent = workspace
	e:Emit(28)
	Audio.Play("Sparkle", at)
	-- bounce up big, hang a moment, then float off and fade
	TweenService:Create(gui, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(78, 78) }):Play()
	TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = at + Vector3.new(0, 3.2, 0) }):Play()
	task.delay(1.1, function()
		if not p.Parent then
			return
		end
		TweenService:Create(p, TweenInfo.new(0.6), { Position = at + Vector3.new(0, 4.6, 0) }):Play()
		TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	task.delay(2, function()
		p:Destroy()
	end)
end

return ItemPop
