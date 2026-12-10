--!strict
-- A soft glowing mist around something worth picking up (brother A 2026-12-10: "no sparkling around items unless
-- rare, instead use like a mist essence"). Mist.Add(part, color, rare?) puts a slow, see-through wisp emitter named
-- "Mist" on the part; rare = true also adds sparkles (the only things that sparkle are rare). Config.MIST tunes it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Mist = {}

function Mist.Add(part: BasePart, color: Color3, rare: boolean?, scale: number?): ParticleEmitter
	local M = Config.MIST
	local s = scale or 1
	local e = Instance.new("ParticleEmitter")
	e.Name = "Mist"
	e.Texture = M.Texture
	e.Color = ColorSequence.new(color)
	e.LightEmission = M.Glow
	e.LightInfluence = 0.3
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, M.Size[1] * s),
		NumberSequenceKeypoint.new(1, M.Size[2] * s),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, M.Alpha),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(M.Life[1], M.Life[2])
	e.Speed = NumberRange.new(M.Rise[1], M.Rise[2])
	e.SpreadAngle = Vector2.new(25, 25)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Drag = 0.6
	e.Rate = M.Rate * (if rare then 1.5 else 1)
	e.Parent = part
	if rare then
		local sp = Instance.new("Sparkles")
		sp.Name = "RareSparkle"
		sp.SparkleColor = color
		sp.Parent = part
	end
	return e
end

return Mist
