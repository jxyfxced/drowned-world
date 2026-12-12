--!strict
-- Where on an enemy you are aiming (brother A 2026-12-12: hit markers where you really hit, weak spots): a ray from
-- the camera through the mouse (PC) or the middle of the screen (phone / controller, HudBus.AutoAim), against that
-- enemy only. The hit request sends it along; the server checks it (HitMarkerService.Contact / WeakHit) and falls
-- back to the point closest to you when it is missing or doesn't fit. nil = the ray misses the enemy.
local UserInputService = game:GetService("UserInputService")

local HudBus = require(script.Parent:WaitForChild("HudBus"))

local AimPoint = {}

local RANGE = 200

function AimPoint.On(target: Instance): Vector3?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local at = if HudBus.AutoAim() then cam.ViewportSize / 2 else UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(at.X, at.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { target }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * RANGE, params)
	return if hit then hit.Position else nil
end

return AimPoint
