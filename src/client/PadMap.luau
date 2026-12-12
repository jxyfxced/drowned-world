--!strict
-- What every controller button does (brother A 2026-12-10: "add controller controls ... pc, mobile, generic, xbox,
-- ps5"). Gamepad.client.luau follows these lists; the Controls screen (Controls.client.luau) draws them, with the
-- button names of an Xbox, a PlayStation or any other controller, and the PC keys and phone buttons beside them.
-- Every action / toggle is a HudBus name the keys and phone buttons already use, so the server checks it as before.
-- Layout (brother A 2026-12-12, phone + controller test: "a lot is overlapped", "default settings for a simple
-- player"): like the popular games, one job per button in each moment. Menus open only when you HOLD their button
-- (Hold = true, Config.CONTROLS.MenuHoldSeconds, a ring fills); B, the same button again or Start closes any menu.
-- The D-pad only moves inside menus (no D-pad shortcuts that open panels).

local UserInputService = game:GetService("UserInputService")

local PadMap = {}

export type Bind = { Key: Enum.KeyCode, Icon: string, Word: string, Action: string?, Toggle: string?, Hold: boolean? }
export type Row = { Chip: string, Icon: string, Word: string }
export type Label = { Text: string, Color: Color3?, Dot: string? }

local K = Enum.KeyCode

-- Roblox and our other scripts already do these (shown on the Controls screen only).
PadMap.BUILT_IN = {
	{ Key = K.Thumbstick1, Icon = "🚶", Word = "Walk" },
	{ Key = K.Thumbstick2, Icon = "👀", Word = "Look" },
	{ Key = K.ButtonA, Icon = "⬆️", Word = "Jump" },
	{ Key = K.ButtonX, Icon = "💬", Word = "Open / talk" }, -- ProximityPrompt's own controller button
	{ Key = K.ButtonL3, Icon = "🏃", Word = "Run / swim (2× roll)" }, -- Sprint.client: click the stick; twice fast = dodge roll; under water the kick (Swim.client)
	{ Key = K.ButtonR3, Icon = "🎥", Word = "Near / far view" }, -- CameraView.client: first / third person
	{ Key = K.DPadLeft, Icon = "🪑", Word = "Swap seat" }, -- in a boat (Boat.client, Config.BOAT_SEAT_SWAP)
}

-- Playing (Gamepad.client.luau).
PadMap.NORMAL = {
	-- chop / fish / net / hit (weapon out) / eat / grab: what fits now. Hit has no button of its own any more (it was
	-- Y too): pick the weapon and R2 hits, like the phone's one big button.
	{ Key = K.ButtonR2, Icon = "✋", Word = "Use", Action = "Main" },
	{ Key = K.ButtonB, Icon = "✊", Word = "Grab / drop", Action = "Drop" }, -- Carry.client: grabs with empty hands
	{ Key = K.ButtonY, Icon = "📤", Word = "Out of sack", Action = "Unsack" }, -- Carry.client
	{ Key = K.ButtonR1, Icon = "▶️", Word = "Next tool", Action = "ToolNext" }, -- ✋ empty hand is in the cycle
	{ Key = K.ButtonL1, Icon = "◀️", Word = "Last tool", Action = "ToolPrev" },
	-- Hold on land: the dance menu. Swimming: hold to dive instead (Dive.client; Gamepad.client skips the menu).
	{ Key = K.ButtonL2, Icon = "💃", Word = "Hold: dance / dive", Toggle = "Emotes", Hold = true },
	-- Hold: the menu row (Bag, Log, Crew, Settings; HudLayout); the D-pad moves along it and A opens one.
	{ Key = K.ButtonSelect, Icon = "📋", Word = "Hold: menu", Toggle = "Menu", Hold = true },
	-- The gull flies off to fetch (an action, never a menu; the D-pad is free outside menus, and inside one Roblox
	-- uses it to move, so the gull never flies from a menu).
	{ Key = K.DPadDown, Icon = "🐦", Word = "Gull", Action = "Pet" },
	-- No Controls button: Controls open only from ⚙️ Settings (brother A 2026-12-11 "controls are only in settings").
}

-- Holding a raft piece (RaftBuild.client.luau): the same buttons build.
PadMap.BUILDING = {
	{ Key = K.ButtonR2, Icon = "🧱", Word = "Place", Action = "BuildPlace" },
	{ Key = K.ButtonL2, Icon = "❌", Word = "Remove", Action = "BuildRemove" },
	{ Key = K.ButtonY, Icon = "🔧", Word = "Fix", Action = "BuildRepair" },
	{ Key = K.ButtonB, Icon = "✅", Word = "Done", Toggle = "Build" },
	{ Key = K.ButtonR1, Icon = "▶️", Word = "Next tool", Action = "ToolNext" },
	{ Key = K.ButtonL1, Icon = "◀️", Word = "Last tool", Action = "ToolPrev" },
}

-- PC keys (the scripts that own them: Weapon/Mimic V, Carry F, Toolbar 1-9 Q, InventoryPanel G, ShipsLog J, Pet K,
-- Emotes C, Ping T, CrewPanel P, Sprint Shift, CombatFeel R).
PadMap.PC = {
	{ Chip = "W A S D", Icon = "🚶", Word = "Walk" },
	{ Chip = "Space", Icon = "⬆️", Word = "Jump" },
	{ Chip = "Right drag", Icon = "👀", Word = "Look" },
	{ Chip = "Click", Icon = "✋", Word = "Use" },
	{ Chip = "E", Icon = "💬", Word = "Open / talk" },
	{ Chip = "V", Icon = "⚔️", Word = "Hit" },
	{ Chip = "F", Icon = "✊", Word = "Grab / sack" },
	{ Chip = "Shift", Icon = "🏃", Word = "Run / swim dash" }, -- under water: the burst kick (Swim.client)
	{ Chip = "Shift ×2", Icon = "💨", Word = "Roll" }, -- Sprint.client -> CombatFeel.client
	{ Chip = "1 - 9  Q", Icon = "🧰", Word = "Tools (again = ✋)" },
	{ Chip = "-", Icon = "💥", Word = "Shooter (again = next)" }, -- Toolbar Gun slot; click shoots (Gun.client)
	{ Chip = "G", Icon = "🎒", Word = "Bag" },
	{ Chip = "J", Icon = "📖", Word = "Log" },
	{ Chip = "K", Icon = "🐦", Word = "Gull" },
	{ Chip = "C  Ctrl", Icon = "💃", Word = "Dance / dive" }, -- swimming: hold to dive (Dive.client)
	{ Chip = "T", Icon = "📍", Word = "Point" },
	{ Chip = "P", Icon = "👥", Word = "Crew" },
	{ Chip = "Z", Icon = "🪑", Word = "Swap seat" }, -- in a boat (Boat.client, Config.BOAT_SEAT_SWAP)
}

-- Phones and tablets (MobileHud.client.luau + Roblox's own stick and jump button).
PadMap.PHONE = {
	{ Chip = "Left thumb", Icon = "🚶", Word = "Walk" },
	{ Chip = "Right thumb", Icon = "👀", Word = "Look" },
	{ Chip = "⬆️", Icon = "⬆️", Word = "Jump" },
	{ Chip = "Big button", Icon = "✋", Word = "Use" },
	{ Chip = "Tap it", Icon = "💬", Word = "Open / grab" },
	{ Chip = "🏃", Icon = "🏃", Word = "Run" },
	{ Chip = "🏃 ×2", Icon = "💨", Word = "Roll" }, -- Sprint.client: tap twice fast
	{ Chip = "✋", Icon = "✋", Word = "Empty hand" }, -- Toolbar: the ✋ slot (or tap the tool again)
	{ Chip = "🐦", Icon = "🐦", Word = "Gull" },
	{ Chip = "📋", Icon = "🎒", Word = "Bag, log, crew" },
	{ Chip = "🪑↔️", Icon = "🪑", Word = "Swap seat" },
	{ Chip = "🤿", Icon = "🤿", Word = "Dive" }, -- while swimming (Dive.client)
	{ Chip = "⬆ ⬇", Icon = "🌊", Word = "Swim up / down" }, -- under water (MobileHud, Dive.client)
	{ Chip = "💨", Icon = "💨", Word = "Swim dash" }, -- under water: burst kick, dodges too (Swim.client)
}

local XBOX: { [Enum.KeyCode]: Label } = {
	[K.ButtonA] = { Text = "A", Color = Color3.fromRGB(96, 186, 70) },
	[K.ButtonB] = { Text = "B", Color = Color3.fromRGB(235, 70, 70) },
	[K.ButtonX] = { Text = "X", Color = Color3.fromRGB(60, 140, 235) },
	[K.ButtonY] = { Text = "Y", Color = Color3.fromRGB(245, 200, 50) },
	[K.ButtonL1] = { Text = "LB" },
	[K.ButtonR1] = { Text = "RB" },
	[K.ButtonL2] = { Text = "LT" },
	[K.ButtonR2] = { Text = "RT" },
	[K.ButtonL3] = { Text = "Push L" },
	[K.ButtonR3] = { Text = "Push R" },
	[K.ButtonSelect] = { Text = "View" },
}
local PLAYSTATION: { [Enum.KeyCode]: Label } = {
	[K.ButtonA] = { Text = "×", Color = Color3.fromRGB(110, 165, 240) },
	[K.ButtonB] = { Text = "○", Color = Color3.fromRGB(245, 95, 100) },
	[K.ButtonX] = { Text = "□", Color = Color3.fromRGB(225, 135, 215) },
	[K.ButtonY] = { Text = "△", Color = Color3.fromRGB(60, 215, 160) },
	[K.ButtonL1] = { Text = "L1" },
	[K.ButtonR1] = { Text = "R1" },
	[K.ButtonL2] = { Text = "L2" },
	[K.ButtonR2] = { Text = "R2" },
	[K.ButtonL3] = { Text = "L3" },
	[K.ButtonR3] = { Text = "R3" },
	[K.ButtonSelect] = { Text = "Create" },
}
-- Other controllers print different letters on the face buttons, so the screen shows WHERE the button is.
local GENERIC: { [Enum.KeyCode]: Label } = {
	[K.ButtonA] = { Text = "", Dot = "Bottom" },
	[K.ButtonB] = { Text = "", Dot = "Right" },
	[K.ButtonX] = { Text = "", Dot = "Left" },
	[K.ButtonY] = { Text = "", Dot = "Top" },
	[K.ButtonL1] = { Text = "L1" },
	[K.ButtonR1] = { Text = "R1" },
	[K.ButtonL2] = { Text = "L2" },
	[K.ButtonR2] = { Text = "R2" },
	[K.ButtonL3] = { Text = "Push L" },
	[K.ButtonR3] = { Text = "Push R" },
	[K.ButtonSelect] = { Text = "Select" },
}
local SHARED: { [Enum.KeyCode]: Label } = {
	[K.Thumbstick1] = { Text = "L stick" },
	[K.Thumbstick2] = { Text = "R stick" },
	[K.DPadUp] = { Text = "↑" },
	[K.DPadRight] = { Text = "→" },
	[K.DPadDown] = { Text = "↓" },
	[K.DPadLeft] = { Text = "←" },
}
local STYLES: { [string]: { [Enum.KeyCode]: Label } } = { Xbox = XBOX, PlayStation = PLAYSTATION, Other = GENERIC }

-- The connected controller's family: "PlayStation" when Roblox names its bottom button Cross, else "Xbox".
function PadMap.Style(): string
	local ok, name = pcall(function()
		return UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
	end)
	return if ok and name == "ButtonCross" then "PlayStation" else "Xbox"
end

-- How to draw a button for a controller family ("Xbox", "PlayStation" or "Other").
function PadMap.Label(key: Enum.KeyCode, style: string?): Label
	local list = STYLES[style or PadMap.Style()] or XBOX
	return list[key] or SHARED[key] or { Text = (key.Name:gsub("^Button", "")) }
end

-- Short text for hints ("RT", "R2", "△"), in the connected controller's names.
function PadMap.Short(key: Enum.KeyCode): string
	local label = PadMap.Label(key, PadMap.Style())
	return if label.Text ~= "" then label.Text else key.Name
end

return PadMap
