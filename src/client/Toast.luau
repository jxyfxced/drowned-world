--!strict
-- One short toast at a time, just above the tool bar (brother A 2026-12-12 phone test: "Your gull is already out"
-- showed at the same time as "Gull: flying out..."; "show one at a time: a short toast that blinks once and fades
-- (about 1 second), like the hits do"). A new toast replaces the one showing; Queue waits its turn instead (crew
-- finds on a phone). Pops in, blinks once, fades. Display only.
--   Toast.Show(text, seconds?, color?)   -- now, replacing what shows
--   Toast.Queue(text, seconds?, color?)  -- after the ones before it
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local UI = (Config :: any).UI_PHONE

local Toast = {}

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "Toast"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 8
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Name = "Toast"
label.AnchorPoint = Vector2.new(0.5, 1)
label.Size = UDim2.fromOffset(300, 30)
label.AutomaticSize = Enum.AutomaticSize.X
label.BackgroundColor3 = Color3.fromRGB(28, 26, 34)
label.BackgroundTransparency = 0.25
label.Font = Enum.Font.FredokaOne
label.TextSize = 20
label.TextColor3 = Color3.new(1, 1, 1)
label.Visible = false
label.Parent = gui
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 14)
pad.PaddingRight = UDim.new(0, 14)
pad.Parent = label
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = label
local stroke = Instance.new("UIStroke")
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Color = Color3.fromRGB(255, 215, 90)
stroke.Thickness = 2
stroke.Parent = label
local scale = Instance.new("UIScale")
scale.Parent = label

-- Just above the tool bar (Toolbar.client "Hotbar"), else above the bottom; smaller on a short screen.
local function place()
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local bottom = vp.Y - 96
	local tb = player.PlayerGui:FindFirstChild("Toolbar")
	local bar = tb and tb:FindFirstChild("Hotbar")
	if bar and bar:IsA("GuiObject") and bar.Visible and bar.AbsolutePosition.Y > vp.Y * 0.5 then
		bottom = bar.AbsolutePosition.Y + game:GetService("GuiService"):GetGuiInset().Y * (if (tb :: ScreenGui).IgnoreGuiInset then 0 else 1)
	end
	-- never over buttons tagged "ToastAvoid" (the trader's Give / Bye, fixes-10): sit just above them instead
	for _, o in CollectionService:GetTagged("ToastAvoid") do
		if o:IsA("GuiObject") and o.Visible and o:FindFirstAncestorOfClass("PlayerGui") then
			local sg = o:FindFirstAncestorOfClass("ScreenGui")
			local top = o.AbsolutePosition.Y + (if sg and not sg.IgnoreGuiInset then game:GetService("GuiService"):GetGuiInset().Y else 0)
			if top < bottom then
				bottom = top - 8 + UI.ToastGap
			end
		end
	end
	label.Position = UDim2.fromOffset(vp.X / 2, bottom - UI.ToastGap)
	local short = vp.Y < UI.ShortHeight
	label.TextSize = if short then 16 else 20
	label.Size = UDim2.fromOffset(0, if short then 26 else 32)
end

local token = 0
local queue: { { text: string, seconds: number, color: Color3? } } = {}
local busyUntil = 0

local function play(text: string, seconds: number, color: Color3?)
	token += 1
	local mine = token
	place()
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextTransparency = 0
	label.BackgroundTransparency = 0.25
	stroke.Transparency = 0
	label.Visible = true
	busyUntil = os.clock() + seconds
	-- pop in, blink once (a quick bright flash), then fade
	scale.Scale = 0.7
	TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	label.BackgroundColor3 = Color3.fromRGB(255, 225, 120)
	TweenService:Create(label, TweenInfo.new(0.22), { BackgroundColor3 = Color3.fromRGB(28, 26, 34) }):Play()
	task.delay(math.max(0.3, seconds - 0.35), function()
		if token ~= mine then
			return
		end
		local info = TweenInfo.new(0.35)
		TweenService:Create(label, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		task.delay(0.36, function()
			if token == mine then
				label.Visible = false
				local nextOne = table.remove(queue, 1)
				if nextOne then
					play(nextOne.text, nextOne.seconds, nextOne.color)
				end
			end
		end)
	end)
end

-- a tagged frame opening or closing while a toast shows moves the toast
local function watchAvoid(o: Instance)
	if o:IsA("GuiObject") then
		o:GetPropertyChangedSignal("Visible"):Connect(function()
			if label.Visible then
				place()
			end
		end)
	end
end
CollectionService:GetInstanceAddedSignal("ToastAvoid"):Connect(watchAvoid)
for _, o in CollectionService:GetTagged("ToastAvoid") do
	watchAvoid(o)
end

function Toast.Show(text: string, seconds: number?, color: Color3?)
	play(text, seconds or UI.ToastSeconds, color)
end

function Toast.Queue(text: string, seconds: number?, color: Color3?)
	if os.clock() >= busyUntil and #queue == 0 then
		play(text, seconds or UI.ToastSeconds, color)
	elseif #queue < 4 then
		table.insert(queue, { text = text, seconds = seconds or UI.ToastSeconds, color = color })
	end
end

function Toast.IsShort(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and cam.ViewportSize.Y < UI.ShortHeight
end

return Toast
