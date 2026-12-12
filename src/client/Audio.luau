--!strict
-- The one sound mixer (brother A 2026-12-09: "fix all audio levels and use high quality audio like popular games").
-- Sound groups in SoundService (Music / Ambience / Sfx / Voice, volumes in Config.AUDIO_GROUPS) so every sound sits in
-- one balanced mix. Audio.Play("Hammer") plays a Config.AUDIO_SFX sound; pass a position to hear it from there.
-- Audio.Group("Music") gives a group so other scripts can put their sounds in it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Audio = {}

local groups: { [string]: SoundGroup } = {}
function Audio.Group(name: string): SoundGroup
	local g = groups[name]
	if g then
		return g
	end
	local found = SoundService:FindFirstChild("Mix_" .. name)
	if found and found:IsA("SoundGroup") then
		g = found
	else
		local made = Instance.new("SoundGroup")
		made.Name = "Mix_" .. name
		made.Volume = (Config.AUDIO_GROUPS :: { [string]: number })[name] or 1
		made.Parent = SoundService
		g = made
	end
	groups[name] = g :: SoundGroup
	return g :: SoundGroup
end

local templates: { [string]: Sound } = {}
local function template(name: string): Sound?
	local t = templates[name]
	if t then
		return t
	end
	local def = (Config.AUDIO_SFX :: { [string]: any })[name]
	if not def then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "Sfx_" .. name
	s.SoundId = def.Id
	s.Volume = def.Volume
	s.PlaybackSpeed = def.Pitch or 1
	s.SoundGroup = Audio.Group(def.Group or "Sfx")
	s.Parent = SoundService
	templates[name] = s
	return s
end

-- A random take (Config.AUDIO_SFX Ids) and the cut-off (Seconds) for one play.
local function dress(name: string, s: Sound)
	local def = (Config.AUDIO_SFX :: { [string]: any })[name]
	if def and def.Ids then
		s.SoundId = def.Ids[math.random(#def.Ids)]
	end
	if def and def.Seconds then
		local secs = def.Seconds / math.max(0.1, s.PlaybackSpeed)
		task.delay(secs, function()
			if s.Parent then
				local fade = game:GetService("TweenService"):Create(s, TweenInfo.new(0.15), { Volume = 0 })
				fade:Play()
				fade.Completed:Once(function()
					s:Stop()
					local holder = s.Parent -- a sound heard from a spot sits in its own attachment: remove both
					if holder and holder:IsA("Attachment") then
						holder:Destroy()
					else
						s:Destroy()
					end
				end)
			end
		end)
	end
end

-- Plays a one-shot. at = a world position (heard from there, fades with distance) or nil (heard everywhere).
function Audio.Play(name: string, at: Vector3?, pitch: number?)
	local t = template(name)
	if not t then
		return
	end
	if not at then
		local s = t:Clone()
		s.PlaybackSpeed = (pitch or t.PlaybackSpeed) * (0.95 + math.random() * 0.1)
		dress(name, s)
		s.Parent = SoundService
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		return
	end
	local holder = Instance.new("Attachment")
	holder.WorldPosition = at :: Vector3
	holder.Parent = workspace.Terrain
	local s = t:Clone()
	s.PlaybackSpeed = (pitch or t.PlaybackSpeed) * (0.95 + math.random() * 0.1)
	dress(name, s)
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 140
	s.Parent = holder
	s:Play()
	s.Ended:Once(function()
		holder:Destroy()
	end)
end

-- Loads a one-shot ahead of time, so its first play doesn't have to fetch and decode it at that moment (phones).
function Audio.Warm(name: string)
	local t = template(name)
	if t then
		task.spawn(function()
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync({ t })
			end)
		end)
	end
end

return Audio
