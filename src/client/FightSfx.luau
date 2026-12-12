--!strict
-- Fight sounds with manners (2026-12-11, brother A: "fights first ... better sfx"). FightSfx.Cue("HitShell", at, owner)
-- plays a Config.AUDIO_SFX sound through Audio.Play with a little random pitch (repeats never sound robotic) and two
-- cooldowns from Config.FIGHT_SFX: Gap = the same sound on the same enemy (owner), NameGap = the same sound anywhere.
-- Sounds further than HearRange from the camera are skipped (LiteMode: half), so a big fight never piles up on phones.
-- Names other scripts can use (new boss attacks, the dodge roll): BossRoar, BossSlam, TellWarn, WeakSpotOpen, BossPhase,
-- BossBeaten, Dodge, HitFlesh / HitShell / HitWood / HitMetal, HitFinisher, HitCrit, Bite, ClawSnap, EnemyPoof,
-- GlowjawGrowl, GlowjawBite, DogYelp, DeeplingSqueak, GatorHiss, KnockDown, SwingLight / SwingHeavy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(script.Parent:WaitForChild("Audio"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local F = Config.FIGHT_SFX
local GAP = F.Gap :: { [string]: number }
local NAME_GAP_BY = F.NameGapBy :: { [string]: number }

local FightSfx = {}

local lastByName: { [string]: number } = {}
local lastByOwner: { [Instance]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

-- at = where it happens (nil = heard everywhere, e.g. your own swing). owner = the enemy it belongs to (for Gap).
-- pitch = a base pitch instead of the sound's own. Returns true when it played.
function FightSfx.Cue(name: string, at: Vector3?, owner: Instance?, pitch: number?): boolean
	local def = (Config.AUDIO_SFX :: { [string]: any })[name]
	if not def then
		return false
	end
	local now = os.clock()
	if now - (lastByName[name] or -math.huge) < (NAME_GAP_BY[name] or F.NameGap) then
		return false
	end
	if owner then
		local per = lastByOwner[owner]
		if per and now - (per[name] or -math.huge) < (GAP[name] or 0.15) then
			return false
		end
	end
	if at then
		local cam = workspace.CurrentCamera
		local range = F.HearRange * (if workspace:GetAttribute("LiteMode") == true then 0.5 else 1)
		if cam and (cam.CFrame.Position - (at :: Vector3)).Magnitude > range then
			return false
		end
	end
	lastByName[name] = now
	if owner then
		local per: { [string]: number } = lastByOwner[owner] or {}
		lastByOwner[owner] = per
		per[name] = now
	end
	local base = pitch or def.Pitch or 1
	Audio.Play(name, at, base * (1 + (math.random() * 2 - 1) * F.Wobble))
	return true
end

-- Loads the fight sounds ahead so the first hit of a fight isn't silent on a phone.
function FightSfx.Warm()
	for _, name in { "HitFlesh", "HitShell", "HitWood", "HitMetal", "TellWarn", "EnemyPoof", "Swing", "SwingLight", "SwingHeavy" } do
		Audio.Warm(name)
	end
end

return FightSfx
