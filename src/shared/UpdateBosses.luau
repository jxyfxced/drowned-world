--!strict
-- The one switch for the held update bosses (Config.UPDATE_BOSSES). Every piece of their code (services, client
-- scripts, map pins, model loading) asks UpdateBosses.On() first and does nothing when it is false.
-- On = Config.UPDATE_BOSSES.Enabled, or (Studio only) workspace attribute "UpdateBosses" = true for testing.
local RunService = game:GetService("RunService")
local Config = require(script.Parent.Config)

local UpdateBosses = {}

function UpdateBosses.On(): boolean
	local cfg = (Config :: any).UPDATE_BOSSES
	if not cfg then
		return false
	end
	if cfg.Enabled then
		return true
	end
	return RunService:IsStudio() and workspace:GetAttribute(cfg.TestAttribute or "UpdateBosses") == true
end

return UpdateBosses
