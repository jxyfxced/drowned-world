--!strict
-- One look for every key hint on the screen (brother A 2026-12-11: "controls review across all platforms, with button
-- icons"). It follows the device in use, live (UserInputService.PreferredInput):
--   PC: the key letter ("G", "1", "Shift").  Controller: Roblox's own picture of the button (Xbox or PlayStation look,
--   UserInputService:GetImageForKeyCode).  Phone: nothing; the button itself is tapped.
-- Used by HudLayout, Toolbar, BoatHud, PromptLook, Binoculars and Gamepad. Display only.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))
local PadMap = require(script.Parent:WaitForChild("PadMap"))

local KeyHint = {}

export type Mode = "Keyboard" | "Gamepad" | "Touch"
export type Chip = {
	Frame: Frame,
	Set: (key: Enum.KeyCode?, pad: Enum.KeyCode?) -> (),
	Refresh: () -> (),
}

-- Which kind of hint to draw right now.
function KeyHint.Mode(): Mode
	if HudBus.IsTouch() then
		return "Touch"
	elseif HudBus.IsGamepad() then
		return "Gamepad"
	end
	return "Keyboard"
end

-- Roblox's picture of a controller button ("" if there is none). Not cached: the player can swap Xbox for PlayStation.
function KeyHint.PadImage(key: Enum.KeyCode): string
	local ok, id = pcall(function()
		return UserInputService:GetImageForKeyCode(key)
	end)
	return if ok and typeof(id) == "string" then id else ""
end

local NAMES: { [string]: string } = {
	LeftShift = "Shift", RightShift = "Shift", LeftControl = "Ctrl", RightControl = "Ctrl", Space = "Space",
	Return = "Enter", Tab = "Tab", Escape = "Esc", Backspace = "Back",
	Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Minus = "-",
}

-- The short text printed on a keyboard key ("G", "1", "Shift"), in the player's own keyboard layout for letters.
function KeyHint.KeyText(key: Enum.KeyCode): string
	local named = NAMES[key.Name]
	if named then
		return named
	end
	if #key.Name == 1 then
		local ok, s = pcall(function()
			return UserInputService:GetStringForKeyCode(key)
		end)
		if ok and typeof(s) == "string" and #s == 1 then
			return string.upper(s)
		end
	end
	return key.Name
end

-- The same hint as plain text, for a line of words ("E", "RT" / "R2"); nil on a phone, where the button is tapped.
function KeyHint.Text(key: Enum.KeyCode?, pad: Enum.KeyCode?): string?
	local mode = KeyHint.Mode()
	if mode == "Keyboard" and key then
		return KeyHint.KeyText(key)
	elseif mode == "Gamepad" and pad then
		return PadMap.Short(pad)
	end
	return nil
end

-- Runs fn now and whenever the device in use changes. Returns a function that stops it.
function KeyHint.Watch(fn: () -> ()): () -> ()
	local player = Players.LocalPlayer
	local a = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fn)
	local b = player:GetAttributeChangedSignal("ForceMobileHud"):Connect(fn)
	fn()
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

-- A small hint in a button's corner: key letter on PC, button picture on a controller, hidden on a phone (and hidden
-- when that device has no key for it). Size is the square in pixels; place it with chip.Frame's Position / AnchorPoint.
function KeyHint.Chip(parent: Instance, key: Enum.KeyCode?, pad: Enum.KeyCode?, size: number, textSize: number?): Chip
	local frame = Instance.new("Frame")
	frame.Name = "KeyHint"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(size, size)
	frame.ZIndex = 4
	local text = Instance.new("TextLabel")
	text.Name = "Key"
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextSize = textSize or 13
	text.TextColor3 = Color3.new(1, 1, 1)
	text.ZIndex = 4
	text.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = Color3.fromRGB(30, 30, 46)
	stroke.Thickness = 2
	stroke.Parent = text
	local image = Instance.new("ImageLabel")
	image.Name = "Pad"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ScaleType = Enum.ScaleType.Fit -- stays round when a caller makes the chip taller than wide
	image.ZIndex = 4
	image.Parent = frame
	frame.Parent = parent

	local keyNow, padNow = key, pad
	local function refresh()
		local mode = KeyHint.Mode()
		local shown = false
		text.Text, image.Image = "", ""
		if mode == "Keyboard" and keyNow then
			text.Text = KeyHint.KeyText(keyNow)
			shown = true
		elseif mode == "Gamepad" and padNow then
			local id = KeyHint.PadImage(padNow)
			if id ~= "" then
				image.Image = id
			else
				text.Text = PadMap.Short(padNow) -- no picture for it: the button's printed name
			end
			shown = true
		end
		text.Visible = text.Text ~= ""
		image.Visible = image.Image ~= ""
		frame.Visible = shown
	end
	local stop = KeyHint.Watch(refresh)
	frame.Destroying:Connect(stop)

	return {
		Frame = frame,
		Set = function(k: Enum.KeyCode?, p: Enum.KeyCode?)
			keyNow, padNow = k, p
			refresh()
		end,
		Refresh = refresh,
	}
end

return KeyHint
