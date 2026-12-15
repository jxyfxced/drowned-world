--!strict
-- Controllers: Xbox, PlayStation and any other gamepad (brother A 2026-12-10). Each button in PadMap calls the same
-- HudBus action or panel toggle that a key or phone button calls, so every request still goes through the same
-- RemoteEvents and the server checks it. Nothing new on the server.
--   Roblox's own: left stick walks, right stick looks, A / ✕ jumps, X / □ uses a prompt; Sprint.client: push the
--   left stick to run (twice fast: roll); CameraView.client: push the right stick for near / far view; Carry.client:
--   R2 while holding something lets go (or bags it with the sack out).
--   Menus open only by HOLDING their button (PadMap Hold = true) for Config.CONTROLS.MenuHoldSeconds: a ring fills
--   above the tool bar; let go early and nothing opens (brother A 2026-12-12: "make opening menus more intentional").
--   A menu opened from the pad gets its first button picked, so the D-pad and A / ✕ work inside it.
--   Closing is easy: B / ○, the same button again, or Start always closes it.
--   A small chip at the bottom right shows what the trigger does right now ("RT 🪓 Chop"), like the phone's big button;
--   it squashes while R2 is down (and the B chip while B is down) so a press always shows.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local PAD_TYPES = {
	[Enum.UserInputType.Gamepad1] = true, [Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true, [Enum.UserInputType.Gamepad4] = true,
}

local function binds(): { PadMap.Bind }
	return if HudBus.GetState("Building") == true then PadMap.BUILDING else PadMap.NORMAL
end

-- Panels -----------------------------------------------------------------------------------------------

local function shown(o: GuiObject): boolean
	local p: Instance? = o
	while p and p:IsA("GuiObject") do
		if not p.Visible then
			return false
		end
		p = p.Parent
	end
	return true
end

local function visibleButtons(): { [GuiButton]: boolean }
	local set: { [GuiButton]: boolean } = {}
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "GamepadHint" then
			for _, d in g:GetDescendants() do
				if d:IsA("GuiButton") and d.Selectable and shown(d) then
					set[d] = true
				end
			end
		end
	end
	return set
end

local openName: string? = nil -- the panel the pad opened ("Menu" = the HudLayout menu row)
local openButtons: { GuiButton } = {}

-- After a toggle: pick the top-left new button so the D-pad and A work in the panel.
-- already = the buttons on screen before someone else opened it (a menu-row button pressed with A): only pick into it.
local function toggle(name: string, already: { [GuiButton]: boolean }?)
	local before = already or visibleButtons()
	if not already then
		HudBus.Toggle(name)
	end
	task.wait(0.3)
	local fresh: { GuiButton } = {}
	local best: GuiButton? = nil
	for b in visibleButtons() do
		if not before[b] and b.AbsoluteSize.X > 0 then
			table.insert(fresh, b)
			local p, q = b.AbsolutePosition, best and best.AbsolutePosition
			if b.Name == "Close" then
				best = best or b -- the panel's X only when it has nothing else
			elseif not q or (best :: GuiButton).Name == "Close" or p.Y < q.Y - 6 or (math.abs(p.Y - q.Y) <= 6 and p.X < q.X) then
				best = b
			end
		end
	end
	if best then
		openName, openButtons = name, fresh
		GuiService.SelectedObject = best
	else
		openName, openButtons = nil, {}
		GuiService.SelectedObject = nil
	end
end

-- Close what the pad opened (B, the same button again, Start). True if something was open.
local function closeOpen(): boolean
	if not openName then
		return false
	end
	local name = openName :: string
	openName = nil
	local still = false
	for _, b in openButtons do
		if b.Parent and shown(b) then
			still = true
			break
		end
	end
	openButtons = {}
	if still and name ~= "Menu" then -- the menu row is only a selection: nothing to toggle
		HudBus.Toggle(name)
	end
	GuiService.SelectedObject = nil
	return true
end

-- B / ○ clears Roblox's selection: if the panel the pad opened is still up, close it too.
GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
	if GuiService.SelectedObject == nil and openName then
		closeOpen()
	end
end)

-- The menu row (HudLayout "Buttons2": Bag, Log, Crew, Settings): hold View to pick its first button; A on one opens
-- that panel (HudLayout toggles it) and the pad picks into the panel.
local function menuRow(): { GuiButton }
	local hud = playerGui:FindFirstChild("HudLayout")
	local row = hud and hud:FindFirstChild("Buttons2")
	local list: { GuiButton } = {}
	if row then
		for _, b in row:GetChildren() do
			if b:IsA("GuiButton") and shown(b) then
				table.insert(list, b)
			end
		end
	end
	table.sort(list, function(a: GuiButton, b: GuiButton): boolean
		return a.LayoutOrder < b.LayoutOrder
	end)
	return list
end
local hooked: { [GuiButton]: boolean } = {}
local rowBefore: { [GuiButton]: boolean } = {} -- what was on screen when the row was picked
local function openMenuRow()
	local list = menuRow()
	if #list == 0 then
		return
	end
	for _, b in list do
		if not hooked[b] then
			hooked[b] = true
			b.Activated:Connect(function()
				if openName == "Menu" and HudBus.IsGamepad() then
					openName, openButtons = nil, {}
					task.spawn(toggle, b.Name, rowBefore)
				end
			end)
		end
	end
	rowBefore = visibleButtons()
	openName, openButtons = "Menu", list
	GuiService.SelectedObject = list[1]
end

-- Open a menu after its button was held long enough.
local function openMenu(name: string)
	if name == "Menu" then
		openMenuRow()
	else
		task.spawn(toggle, name)
	end
end

-- Buttons ----------------------------------------------------------------------------------------------

local held: { [Enum.KeyCode]: string } = {} -- key -> action pressed, released on the same key

-- Hold-to-open: the button being held, when it started, and the menu it opens.
local holdKey: Enum.KeyCode? = nil
local holdName = ""
local holdStart = 0

local function press(key: Enum.KeyCode)
	if key == Enum.KeyCode.ButtonStart then
		closeOpen() -- Start always closes our menu (Roblox's own menu opens over it as usual)
		return
	end
	-- under the binocular lens (Binoculars.client owns every button: RT / RB zoom, B closes) nothing else runs:
	-- RB / LB used to switch tools and RT used them, B grabbed, while you only meant to zoom or close
	if player:GetAttribute("InCutscene") ~= nil or player:GetAttribute("LensUp") ~= nil then
		return
	end
	if key == Enum.KeyCode.ButtonR2 and player:GetAttribute("Carrying") ~= nil then
		return -- Carry.client lets go (or bags it)
	end
	for _, bind in binds() do
		if bind.Key == key then
			if bind.Toggle and bind.Hold then
				local name = bind.Toggle :: string
				if openName == name or (openName ~= nil and name == "Menu") then
					closeOpen() -- the same button again closes it
				elseif player:GetAttribute("Downed") == nil then
					holdKey, holdName, holdStart = key, name, os.clock()
				end
			elseif bind.Toggle then
				task.spawn(toggle, bind.Toggle)
			elseif bind.Action then
				held[key] = bind.Action
				HudBus.Action(bind.Action, true)
			end
			return
		end
	end
end

local function release(key: Enum.KeyCode)
	if holdKey == key then
		holdKey = nil -- let go too early: nothing opens
	end
	local action = held[key]
	if action then
		held[key] = nil
		HudBus.Action(action, false)
	end
end

-- View / Create and Start are often taken by Roblox first (processed): still ours for the menu and closing.
local ALWAYS: { [Enum.KeyCode]: boolean } = { [Enum.KeyCode.ButtonSelect] = true, [Enum.KeyCode.ButtonStart] = true }
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if PAD_TYPES[input.UserInputType] and (not processed or ALWAYS[input.KeyCode]) then
		press(input.KeyCode)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	release(input.KeyCode)
end)

-- The trigger chip -------------------------------------------------------------------------------------

local MAIN: { [string]: string } = {
	Eat = "🍽 Eat", Chop = "🪓 Chop", Hit = "⚔️ Hit", Hook = "🥅 Throw", Drop = "👐 Drop", Grab = "✊ Grab", Shoot = "💥 Shoot",
}
local FISH: { [string]: string } = { Idle = "🎣 Fish", Waiting = "🎣 Reel", Bite = "❗ HOOK!", Reeling = "🎣 Hold" }

local gui = Instance.new("ScreenGui")
gui.Name = "GamepadHint"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.Parent = playerGui

local function chip(name: string, y: number): (Frame, TextLabel, ImageLabel)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(1, 1)
	f.Position = UDim2.new(1, -24, 1, y)
	f.Size = UDim2.fromOffset(190, 52)
	f.BackgroundColor3 = UiTheme.BODY
	f.BackgroundTransparency = 0.15
	f.Visible = false
	f.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 26)
	c.Parent = f
	UiTheme.Outline(f, UiTheme.INK, 3)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Position = UDim2.fromOffset(8, 6)
	img.Size = UDim2.fromOffset(40, 40)
	img.Parent = f
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(54, 0)
	t.Size = UDim2.new(1, -60, 1, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Parent = f
	UiTheme.Text(t, 24)
	return f, t, img
end

-- Bottom-right corner, beside the tool bar (brother A 2026-12-11: on a phone with a controller the chip at -150 rode up
-- over the Backpack button and the counters; the menu buttons are a row at the top now).
local mainChip, mainText, mainImg = chip("Main", -18)
-- Second chip: B grabs a loose thing in reach while R2 does your tool (Carry.client "Drop" grabs with empty hands).
local helpChip, helpText, helpImg = chip("Grab", -96)
helpText.Text = "✊ Grab"

-- Press reaction: the chip squashes and its rim flashes yellow while its button is down.
local function squash(f: Frame): (boolean) -> ()
	local s = Instance.new("UIScale")
	s.Parent = f
	local stroke = f:FindFirstChild("ThemeStroke")
	return function(down: boolean)
		TweenService:Create(s, TweenInfo.new(if down then 0.06 else 0.18, if down then Enum.EasingStyle.Quad else Enum.EasingStyle.Back), {
			Scale = if down then 0.86 else 1,
		}):Play()
		if stroke and stroke:IsA("UIStroke") then
			stroke.Color = if down then Color3.fromRGB(255, 210, 60) else UiTheme.INK
		end
	end
end
local mainPress = squash(mainChip)
local helpPress = squash(helpChip)
UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonR2 then
		mainPress(true)
	elseif input.KeyCode == Enum.KeyCode.ButtonB then
		helpPress(true)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonR2 then
		mainPress(false)
	elseif input.KeyCode == Enum.KeyCode.ButtonB then
		helpPress(false)
	end
end)

-- The hold ring: above the tool bar while a menu button is held; it fills, then the menu opens.
local MENU_ICON: { [string]: string } = { Menu = "📋" }
local HOLD = Config.CONTROLS.MenuHoldSeconds
local ring = Instance.new("Frame")
ring.Name = "HoldRing"
ring.AnchorPoint = Vector2.new(0.5, 1)
ring.Position = UDim2.new(0.5, 0, 1, -110)
ring.Size = UDim2.fromOffset(72, 72)
ring.BackgroundColor3 = UiTheme.BODY
ring.BackgroundTransparency = 0.2
ring.Visible = false
ring.Parent = gui
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = ring
end
UiTheme.Outline(ring, Color3.new(1, 1, 1), 3)
local ringFill = Instance.new("Frame") -- a yellow disc that grows out to the rim
ringFill.AnchorPoint = Vector2.new(0.5, 0.5)
ringFill.Position = UDim2.fromScale(0.5, 0.5)
ringFill.Size = UDim2.fromScale(0, 0)
ringFill.BackgroundColor3 = Color3.fromRGB(255, 210, 60)
ringFill.Parent = ring
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = ringFill
end
local ringIcon = Instance.new("TextLabel")
ringIcon.BackgroundTransparency = 1
ringIcon.Size = UDim2.fromScale(1, 1)
ringIcon.TextSize = 34
ringIcon.ZIndex = 2
ringIcon.Parent = ring
local ringPad = Instance.new("ImageLabel") -- the held button's picture, small at the bottom
ringPad.BackgroundTransparency = 1
ringPad.AnchorPoint = Vector2.new(0.5, 0.5)
ringPad.Position = UDim2.new(0.5, 0, 1, 2)
ringPad.Size = UDim2.fromOffset(28, 28)
ringPad.ZIndex = 3
ringPad.Parent = ring

RunService.Heartbeat:Connect(function()
	local key = holdKey
	if not key then
		ring.Visible = false
		return
	end
	local t = (os.clock() - holdStart) / HOLD
	if t >= 1 then
		holdKey = nil
		ring.Visible = false
		openMenu(holdName)
		return
	end
	if not ring.Visible then
		ring.Visible = true
		ringIcon.Text = MENU_ICON[holdName] or "📋"
		ringPad.Image = KeyHint.PadImage(key)
	end
	ringFill.Size = UDim2.fromScale(t, t)
end)

-- Roblox's own picture of the button on the controller in your hands (Xbox or PlayStation look).
local function glyph(img: ImageLabel, key: Enum.KeyCode)
	img.Image = KeyHint.PadImage(key)
end

local function onPreferred()
	if HudBus.IsGamepad() then
		glyph(mainImg, Enum.KeyCode.ButtonR2)
		glyph(helpImg, Enum.KeyCode.ButtonB)
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(onPreferred)
onPreferred()

task.spawn(function()
	while true do
		task.wait(0.2)
		local pad = HudBus.IsGamepad() and player:GetAttribute("InCutscene") == nil
		local text: string? = nil
		local action: string? = nil
		if pad then
			if HudBus.GetState("Building") == true then
				text = "🧱 Place"
			else
				action = HudBus.MainAction()
				if action == "Fish" then
					text = FISH[HudBus.GetState("FishState") or "Idle"] or FISH.Idle
				elseif action then
					text = MAIN[action]
				end
			end
		end
		mainChip.Visible = text ~= nil
		mainText.Text = text or ""
		helpChip.Visible = pad and HudBus.GetState("GrabNear") == true and player:GetAttribute("Carrying") == nil
			and HudBus.GetState("Building") ~= true and text ~= nil and action ~= "Grab"
	end
end)

-- Studio only, for tests: gui.TestPad:Fire("ButtonR2", true) presses a controller button the way a pad does.
if game:GetService("RunService"):IsStudio() then
	local test = Instance.new("BindableEvent")
	test.Name = "TestPad"
	test.Parent = gui
	test.Event:Connect(function(name: string, down: boolean)
		local key = (Enum.KeyCode :: any)[name]
		if down then
			press(key)
		else
			release(key)
		end
	end)
end
