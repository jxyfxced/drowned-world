--!strict
-- Controllers: Xbox, PlayStation and any other gamepad (brother A 2026-12-10). Each button in PadMap calls the same
-- HudBus action or panel toggle that a key or phone button calls, so every request still goes through the same
-- RemoteEvents and the server checks it. Nothing new on the server.
--   Roblox's own: left stick walks, right stick looks, A / ✕ jumps, X / □ uses a prompt; Sprint.client: push the
--   left stick to run; Carry.client: R2 while holding something lets go (or bags it with the sack out).
--   A panel opened from the pad gets its first button picked, so the D-pad and A / ✕ work inside it; B / ○ backs
--   out and closes it.
--   A small chip at the bottom right shows what the trigger does right now ("RT 🪓 Chop"), like the phone's big button.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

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

local openName: string? = nil -- the panel the pad opened
local openButtons: { GuiButton } = {}

-- After a toggle: pick the top-left new button so the D-pad and A work in the panel.
local function toggle(name: string)
	local before = visibleButtons()
	HudBus.Toggle(name)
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

-- B / ○ clears Roblox's selection: if the panel the pad opened is still up, close it too.
GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
	if GuiService.SelectedObject ~= nil or not openName then
		return
	end
	local name = openName :: string
	openName = nil
	for _, b in openButtons do
		if b.Parent and shown(b) then
			HudBus.Toggle(name)
			break
		end
	end
	openButtons = {}
end)

-- Buttons ----------------------------------------------------------------------------------------------

local held: { [Enum.KeyCode]: string } = {} -- key -> action pressed, released on the same key

local function press(key: Enum.KeyCode)
	if player:GetAttribute("InCutscene") ~= nil then
		return
	end
	if key == Enum.KeyCode.ButtonR2 and player:GetAttribute("Carrying") ~= nil then
		return -- Carry.client lets go (or bags it)
	end
	for _, bind in binds() do
		if bind.Key == key then
			if bind.Toggle then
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
	local action = held[key]
	if action then
		held[key] = nil
		HudBus.Action(action, false)
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and PAD_TYPES[input.UserInputType] then
		press(input.KeyCode)
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	release(input.KeyCode)
end)

-- The trigger chip -------------------------------------------------------------------------------------

local MAIN: { [string]: string } = {
	Eat = "🍽 Eat", Chop = "🪓 Chop", Hit = "⚔️ Hit", Hook = "🥅 Throw", Drop = "👐 Drop", Grab = "✊ Grab",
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

-- Roblox's own picture of the button on the controller in your hands (Xbox or PlayStation look).
local KeyHint = require(script.Parent:WaitForChild("KeyHint"))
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
