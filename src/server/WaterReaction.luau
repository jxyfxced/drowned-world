--!strict
-- Shared ocean/water reaction for land animals & monsters:
--   "Swim"  (iguanas, aquatic): swims smoothly at 1.15x speed with water wake.
--   "Drown" (dogs, mutants): struggles at 0.55x speed, takes periodic drowning damage, and takes 1.5x damage from players.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local WaterReaction = {}

local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local function isInDeepWater(model: Model, body: BasePart): boolean
	if body.Position.Y > SURFACE + 0.9 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true
	local hit = workspace:Raycast(body.Position + Vector3.new(0, 2.0, 0), Vector3.new(0, -4.5, 0), params)
	if hit and hit.Instance then
		if hit.Instance ~= workspace.Terrain then
			return false -- standing on a raft deck, pier, or solid structure
		end
		if hit.Position.Y >= SURFACE - 1.2 then
			return false -- shallow shore/sandbar
		end
	end
	return true
end

function WaterReaction.Step(model: Model, body: BasePart, dt: number, kind: "Drown" | "Swim"): (number, number)
	if not model.Parent or not body.Parent then
		return 1.0, 0
	end
	local inWater = isInDeepWater(model, body)
	if not inWater then
		if model:GetAttribute("WaterState") ~= nil then
			model:SetAttribute("WaterState", nil)
		end
		local emitter = body:FindFirstChild("WaterSplash")
		if emitter and emitter:IsA("ParticleEmitter") then
			emitter.Enabled = false
		end
		return 1.0, 0
	end

	local state = if kind == "Swim" then "Swimming" else "Drowning"
	if model:GetAttribute("WaterState") ~= state then
		model:SetAttribute("WaterState", state)
	end

	local emitter = body:FindFirstChild("WaterSplash")
	if not emitter then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "WaterSplash"
		pe.Rate = if kind == "Drown" then 18 else 8
		pe.Lifetime = NumberRange.new(0.35, 0.65)
		pe.Speed = NumberRange.new(4, 9)
		pe.SpreadAngle = Vector2.new(55, 55)
		pe.Size = NumberSequence.new(0.35, 0.08)
		pe.Color = ColorSequence.new(Color3.fromRGB(210, 240, 255))
		pe.Parent = body
	elseif emitter:IsA("ParticleEmitter") then
		emitter.Enabled = true
	end

	if kind == "Swim" then
		return 1.15, 0
	end
	local maxHp = model:GetAttribute("MaxHealth")
	local drownDmg = if typeof(maxHp) == "number" then maxHp * 0.05 * dt else 4 * dt
	return 0.55, drownDmg
end

function WaterReaction.DamageMult(model: Model): number
	if model:GetAttribute("WaterState") == "Drowning" then
		return 1.5
	end
	return 1.0
end

return WaterReaction
