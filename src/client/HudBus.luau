--!strict
-- Client-only link between the HUD's buttons and the panels / actions (design.md §8).
-- A panel calls HudBus.Register("Craft", toggle) once; a button (or its key) calls HudBus.Toggle("Craft").
-- Nothing here talks to the server: panels still send their own requests, and the server checks them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))

-- Down or dead: no action buttons (CanAct; the downed screen has its own). Build mode and the emote row shut
-- themselves (RaftBuild / Emotes.client).
local function handsFree(): boolean
	local player = Players.LocalPlayer
	return player == nil or CanAct.Check(player)
end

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

-- True when the player plays with a controller (Xbox, PlayStation or any other gamepad).
function HudBus.IsGamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

-- Aim at the nearest thing / where you face instead of the mouse: phones and controllers have no mouse pointer.
function HudBus.AutoAim(): boolean
	return HudBus.IsTouch() or HudBus.IsGamepad()
end

-- The one "use" action that fits right now (Chop, Fish, Hit, Hook, Grab, Drop or nil). MobileHud sets the picker;
-- the phone's big button and the controller's trigger both use it.
local mainPicker: (() -> string?)? = nil
function HudBus.SetMainPicker(fn: () -> string?)
	mainPicker = fn
end
function HudBus.MainAction(): string?
	return if mainPicker then mainPicker() else nil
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
	if fn and down and not handsFree() then
		return true -- swallowed: a release (down = false) still goes through so a held button lets go
	end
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
