--!strict
-- How water particles look, shared by the client splashes (WaterFx) and the server boat spray (BoatService).
-- Real-looking water, not icons (2026-12-12, brother A: "it uses bad emoji tear drops for splashes ... a bit
-- realistic"): pictures are shaded water beads and torn splash sheets made by tools/waterfx/make3.py.
-- Each picture is a 2x2 sheet of different drops; every particle shows one of the four, so a splash isn't four
-- hundred copies of the same drop.
local Config = require(script.Parent.Config)

local WaterLook = {}

local PIC = Config.WATER_FX.Pictures

-- Flying water beads with a short streak, pointing the way they fly.
function WaterLook.Spray(e: ParticleEmitter)
	e.Texture = PIC.Spray
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	e.FlipbookMode = Enum.ParticleFlipbookMode.Random
	e.FlipbookFramerate = NumberRange.new(0.001) -- one drop picture per particle, picked at random
	e.FlipbookStartRandom = true
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 238, 250))
	e.LightEmission = 0.05
	e.LightInfluence = 0.6
end

-- The torn sheet of water a splash throws up (its crown), facing the camera.
function WaterLook.Sheet(e: ParticleEmitter)
	e.Texture = PIC.Sheet
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	e.FlipbookMode = Enum.ParticleFlipbookMode.Random
	e.FlipbookFramerate = NumberRange.new(0.001)
	e.FlipbookStartRandom = true
	e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(220, 242, 252))
	e.LightEmission = 0.05
	e.LightInfluence = 0.6
end

return WaterLook
