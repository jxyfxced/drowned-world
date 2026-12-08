--!strict
-- Client-only link between the HUD's right-edge buttons and the panels (design.md §8).
-- A panel calls HudBus.Register("Craft", toggle) once; a button (or its key) calls HudBus.Toggle("Craft").
-- Nothing here talks to the server: panels still send their own requests, and the server checks them.

local HudBus = {}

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

return HudBus
