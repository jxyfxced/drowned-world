--!strict
-- The one switch for the held update bosses (Config.UPDATE_BOSSES). Every piece of their code (services, client
-- scripts, map pins, model loading) asks UpdateBosses.On() first and does nothing when it is false.
-- On = Config.UPDATE_BOSSES.Enabled, or (Studio only) workspace attribute "UpdateBosses" = true for testing.
local RunService = game:GetService("RunService")
local Config = require(script.Parent.Config)

local UpdateBosses = {}

UpdateBosses.BOSS_SCALE = 2.05 -- ~1.52x larger Update Bosses (Cartzilla, Gulp, Pelly, Putt-Putt, Big Red, Keeper)
UpdateBosses.GROUND_CLEARANCE = 0.25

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

-- Exact vertical distance from a scaled model's pivot down to the bottom of its world bounding box.
function UpdateBosses.BottomOffset(model: Model): number
	local cf, size = model:GetBoundingBox()
	local pivotY = model:GetPivot().Position.Y
	return pivotY - (cf.Position.Y - size.Y * 0.5)
end

-- Returns a CFrame with the same XZ and rotation as baseCF, lifted so the model's feet rest cleanly on floorTopY.
function UpdateBosses.GroundedCFrame(baseCF: CFrame, floorTopY: number, bottomOffset: number, clearance: number?): CFrame
	local y = floorTopY + bottomOffset + (clearance or UpdateBosses.GROUND_CLEARANCE)
	return CFrame.new(baseCF.Position.X, y, baseCF.Position.Z) * baseCF.Rotation
end

return UpdateBosses
