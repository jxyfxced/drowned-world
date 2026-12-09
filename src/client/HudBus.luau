--!strict
-- Client-only link between the HUD's buttons and the panels / actions (design.md §8).
-- A panel calls HudBus.Register("Craft", toggle) once; a button (or its key) calls HudBus.Toggle("Craft").
-- Nothing here talks to the server: panels still send their own requests, and the server checks them.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local HudBus = {}

-- True when the player plays by touch (phone/tablet): show the mobile buttons, aim at the nearest thing.
-- Player attribute ForceMobileHud = true (set on the client) turns it on with a mouse, for tests.
function HudBus.IsTouch(): boolean
	local player = Players.LocalPlayer
	if player and player:GetAttribute("ForceMobileHud") == true then
		return true
	end
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local toggles: { [string]: () -> () } = {}

function HudBus.Register(name: string, toggle: () -> ())
	toggles[name] = toggle
end

-- Returns false if no panel with that name is loaded (yet).
function HudBus.Toggle(name: string): boolean
	local toggle = toggles[name]
	if toggle then
		task.spawn(toggle)
		return true
	end
	return false
end

-- Actions (mobile buttons, design.md §8): a script calls HudBus.RegisterAction("Hook", fn) once and a
-- button calls HudBus.Action("Hook", true) on press and HudBus.Action("Hook", false) on release:
-- the same path its key takes. Client only; the server still checks every request.
local actions: { [string]: (down: boolean) -> () } = {}

function HudBus.RegisterAction(name: string, fn: (down: boolean) -> ())
	actions[name] = fn
end

-- Returns false if no script registered that action (yet).
function HudBus.Action(name: string, down: boolean): boolean
	local fn = actions[name]
	if fn then
		task.spawn(fn, down)
		return true
	end
	return false
end

-- Small shared client flags (e.g. "Building" = build mode on) so the mobile buttons can follow them.
local state: { [string]: any } = {}
local stateChanged = Instance.new("BindableEvent")
HudBus.StateChanged = stateChanged.Event -- (key: string, value: any)

function HudBus.SetState(key: string, value: any)
	if state[key] ~= value then
		state[key] = value
		stateChanged:Fire(key, value)
	end
end

function HudBus.GetState(key: string): any
	return state[key]
end

return HudBus
