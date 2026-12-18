--!strict
-- Shared boss-fight rules (brother A 2026-12-11: "boss fights and all fights are boring", "I don't want static
-- fighting"; Config.BOSS_LIFE). Used by BossService, HoodBossService, NightHunterService and AlienService. Not a
-- service (no Init/Start): a small helper library.
--   BossKit.CanHurt(humanoid)   false while that player dodge-rolls (player attribute Dodging = true).
--   BossKit.Tell(part, seconds) marks a red warning part (tag "BossTell", attributes TellAt = server time,
--                               TellSeconds). BossLife.client fills it from the middle and plays the warning and the
--                               impact sound. Returns the seconds to wait (never under BOSS_LIFE.MinTell).
--   BossKit.Mood(model, mood)   attributes Mood + MoodAt (server time): "Taunt" | "Roar" | "Stagger" | "Brow" |
--                               "Windup"; the clients pose the boss (BossSwing: landmarks, BossLife: Sal + saucer).
--   BossKit.Wave(model, from, radius, seconds)  attributes WaveFrom/WaveRadius/WaveSeconds/WaveAt: BossLife.client
--                               draws a ring spreading out (look only; the caller does the hits).
--   BossKit.Combo() / ComboHit(c) / ComboReset(c)  hits in a row; ComboHit is true on the hit that makes a stagger
--                               (once until ComboReset, called when a new weak spot window opens).
--   BossKit.StageOf(share)      1..3 from the share of health left; BossKit.Speed(stage) = gap multiplier.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local L = Config.BOSS_LIFE

local BossKit = {}

-- Note (review 2026-12-11): nothing sets Dodging yet (there is no dodge roll). A future roll must set it on the
-- SERVER only (with its own cooldown and a short window); a client-set attribute never reaches the server.
function BossKit.CanHurt(humanoid: Humanoid): boolean
	local char = humanoid.Parent
	local player = if char and char:IsA("Model") then Players:GetPlayerFromCharacter(char) else nil
	if player and (player:GetAttribute("Dodging") == true or player:GetAttribute("InCutscene") ~= nil) then
		return false
	end
	return true
end

function BossKit.Tell(part: BasePart, seconds: number): number
	local s = math.max(seconds, L.MinTell)
	part:SetAttribute("TellAt", workspace:GetServerTimeNow())
	part:SetAttribute("TellSeconds", s)
	CollectionService:AddTag(part, "BossTell")
	return s
end

function BossKit.Mood(model: Instance, mood: string)
	if not model.Parent then
		return
	end
	model:SetAttribute("Mood", mood)
	model:SetAttribute("MoodAt", workspace:GetServerTimeNow())
end

function BossKit.Wave(model: Instance, from: Vector3, radius: number, seconds: number)
	model:SetAttribute("WaveFrom", from)
	model:SetAttribute("WaveRadius", radius)
	model:SetAttribute("WaveSeconds", seconds)
	model:SetAttribute("WaveAt", workspace:GetServerTimeNow())
end

export type Combo = { n: number, last: number, used: boolean }

function BossKit.Combo(): Combo
	return { n = 0, last = 0, used = false }
end

function BossKit.ComboHit(c: Combo): boolean
	local now = os.clock()
	if now - c.last > L.Combo.Window then
		c.n = 0
	end
	c.last = now
	c.n += 1
	if c.n >= L.Combo.Hits and not c.used then
		c.used = true
		c.n = 0
		return true
	end
	return false
end

function BossKit.ComboReset(c: Combo)
	c.n = 0
	c.used = false
end

function BossKit.StageOf(share: number): number
	local stage = 1
	for i, s in L.Phases do
		if share <= s then
			stage = i + 1
		end
	end
	return stage
end

function BossKit.Speed(stage: number): number
	return L.PhaseSpeed[stage] or L.PhaseSpeed[#L.PhaseSpeed] or 1
end

-- Exact vertical distance from a scaled model's pivot down to its world bounding-box bottom.
function BossKit.GroundOffset(model: Model): number
	local cf, size = model:GetBoundingBox()
	local pivotY = model:GetPivot().Position.Y
	return pivotY - (cf.Position.Y - size.Y * 0.5)
end

-- Raycasts downward against walkable floor instances to find the exact top surface Y, clamped >= fallbackY.
function BossKit.FloorY(pos: Vector3, floors: { Instance }, fallbackY: number, castUp: number?, castDown: number?): number
	if #floors == 0 then
		return fallbackY
	end
	local up = castUp or 12
	local down = castDown or 24
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = floors
	local origin = Vector3.new(pos.X, fallbackY + up, pos.Z)
	local hit = workspace:Raycast(origin, Vector3.new(0, -(up + down), 0), params)
	if hit then
		return math.max(fallbackY, hit.Position.Y)
	end
	return fallbackY
end

return BossKit
