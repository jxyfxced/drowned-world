--!strict
-- UI feel (tasks.md row 31 gap list, B-AI): "pickup/click sounds" + "item icon flies to the bag".
-- Look and sound only, no server, no remote.
--   * Every button in your screen UI ticks when you press it (and a softer tick when the mouse moves onto it).
--     A button with attribute NoClickSound = true stays quiet.
--   * When an item lands in your bag (Player attribute Item_<Name> goes up), its picture (or name) pops up where you
--     stand and flies to the Backpack button, which bumps. The pickup pop itself stays in AudioMix.client.
-- Numbers: Config.UI_FEEL.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Icons = require(Shared:WaitForChild("Icons"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))

local FEEL = Config.UI_FEEL
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

-- Button sounds ---------------------------------------------------------------------------------------------------

local lastClick, lastHover = 0, 0
local hooked: { [GuiButton]: boolean } = {}

local function hook(d: Instance)
	if not d:IsA("GuiButton") or hooked[d] then
		return
	end
	local b = d :: GuiButton
	hooked[b] = true
	b.Activated:Connect(function()
		if b:GetAttribute("NoClickSound") == true or os.clock() - lastClick < FEEL.ClickGap then
			return
		end
		lastClick = os.clock()
		Audio.Play("UiClick")
	end)
	b.MouseEnter:Connect(function()
		if b:GetAttribute("NoClickSound") == true or os.clock() - lastHover < FEEL.HoverGap then
			return
		end
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			return -- a tap also "enters": the click tick is enough
		end
		lastHover = os.clock()
		Audio.Play("UiHover")
	end)
	b.Destroying:Once(function()
		hooked[b] = nil
	end)
end

for _, d in playerGui:GetDescendants() do
	hook(d)
end
playerGui.DescendantAdded:Connect(hook)

-- Item flies to the bag ------------------------------------------------------------------------------------------

local flyGui = Instance.new("ScreenGui")
flyGui.Name = "UiFeel"
flyGui.ResetOnSpawn = false
flyGui.IgnoreGuiInset = true
flyGui.DisplayOrder = 40
flyGui.Parent = playerGui

-- Where the bag is on screen: the Backpack button (keyboard/mouse) or the phone menu button.
local function bagButton(): GuiObject?
	local names = if HudBus.IsTouch() then { { "MobileHud", "Menu" }, { "HudLayout", "Inventory" } }
		else { { "HudLayout", "Inventory" }, { "MobileHud", "Menu" } }
	for _, pair in names do
		local g = playerGui:FindFirstChild(pair[1])
		local b = g and g:FindFirstChild(pair[2], true)
		if b and b:IsA("GuiObject") and b.Visible and b.AbsoluteSize.X > 0 then
			return b
		end
	end
	return nil
end

local function startPoint(): Vector2
	local cam = workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if cam and root then
		local p, onScreen = cam:WorldToViewportPoint(root.Position + Vector3.new(0, 2, 0))
		if onScreen then
			return Vector2.new(p.X, p.Y)
		end
	end
	local size = flyGui.AbsoluteSize
	return Vector2.new(size.X / 2, size.Y * 0.55)
end

local bumping: { [GuiObject]: boolean } = {}
local function bump(b: GuiObject)
	if bumping[b] then
		return
	end
	bumping[b] = true
	local scale = b:FindFirstChild("UiFeelBump") :: UIScale?
	if not scale then
		local s = Instance.new("UIScale")
		s.Name = "UiFeelBump"
		s.Parent = b
		scale = s
	end
	local s = scale :: UIScale
	local up = TweenService:Create(s, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = FEEL.BagBump })
	up:Play()
	up.Completed:Once(function()
		local down = TweenService:Create(s, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		down:Play()
		down.Completed:Once(function()
			bumping[b] = nil
		end)
	end)
end

local flying = 0
local function fly(item: string, gained: number)
	if flying >= FEEL.MaxFlying then
		return
	end
	flying += 1
	local size = FEEL.IconSize
	local card = Instance.new("TextLabel")
	card.Name = "Fly_" .. item
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Size = UDim2.fromOffset(size, size)
	card.BackgroundTransparency = 1
	card.Font = Enum.Font.FredokaOne
	card.TextScaled = true
	card.TextColor3 = Color3.new(1, 1, 1)
	card.TextStrokeTransparency = 0.2
	card.Text = if Icons.Image(item) then "" else item
	local from = startPoint() + Vector2.new(math.random(-20, 20), math.random(-10, 10))
	card.Position = UDim2.fromOffset(from.X, from.Y)
	if Icons.Image(item) then
		Icons.Put(card, item)
	end
	local count = Instance.new("TextLabel")
	count.Name = "Count"
	count.BackgroundTransparency = 1
	count.AnchorPoint = Vector2.new(0.5, 0)
	count.Position = UDim2.new(0.5, 0, 1, -4)
	count.Size = UDim2.new(1.6, 0, 0.45, 0)
	count.Font = Enum.Font.FredokaOne
	count.TextScaled = true
	count.TextColor3 = Color3.fromRGB(255, 235, 140)
	count.TextStrokeTransparency = 0.1
	count.Text = `+{gained}`
	count.Parent = card
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = card
	card.Parent = flyGui

	-- Pop up, hang a moment, then fly.
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local rise = from - Vector2.new(0, FEEL.Rise)
	TweenService:Create(card, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(rise.X, rise.Y) }):Play()
	task.delay(0.2 + FEEL.Hang, function()
		local target = bagButton()
		local to = if target then target.AbsolutePosition + target.AbsoluteSize / 2 else Vector2.new(60, 60)
		-- A gui that keeps the top bar inset measures from under it; this gui ignores it, so add it back.
		if target then
			local holder = target:FindFirstAncestorOfClass("ScreenGui")
			if holder and not holder.IgnoreGuiInset then
				local inset = GuiService:GetGuiInset()
				to += inset
			end
		end
		local t = TweenService:Create(card, TweenInfo.new(FEEL.FlySeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.fromOffset(to.X, to.Y) })
		TweenService:Create(scale, TweenInfo.new(FEEL.FlySeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.45 }):Play()
		t:Play()
		t.Completed:Once(function()
			card:Destroy()
			flying -= 1
			if target then
				bump(target)
			end
		end)
	end)
end

local last: { [string]: number } = {}
for name, v in player:GetAttributes() do
	if typeof(v) == "number" then
		last[name] = v
	end
end
local ready = false
task.delay(FEEL.StartQuiet, function()
	ready = true -- the save loads in a burst at join: don't fly the whole bag
end)
player.AttributeChanged:Connect(function(name)
	if name:sub(1, 5) ~= "Item_" then
		return
	end
	local v = player:GetAttribute(name)
	if typeof(v) ~= "number" then
		return
	end
	local before = last[name] or 0
	last[name] = v
	local item = name:sub(6)
	if not ready or v <= before or FEEL.Skip[item] then
		return
	end
	fly(item, v - before)
end)
