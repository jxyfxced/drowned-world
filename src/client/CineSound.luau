--!strict
-- The film's sound (A-AI 2026-12-12, cinema-1; the boss: "walking, running, breathe, grunts, clothing, water, all sfx
-- perfectly cinematic"). Its own little mixer on the Audio API, apart from the game's mix, so a film can do what
-- films do: every sound on one bus -> a low-pass filter (under water everything goes dull and far) -> a fader that
-- dips while someone speaks (dialogue stays clear) -> your speakers. Sounds are Config.CINE_OPENING.Sounds; footsteps
-- reuse Config.FOOTSTEPS (wood, stone, sand, water). Client only, looks/sounds only.
--   CineSound.Play(name, volume?, pitch?)        one shot (a fresh player each time, so they can overlap)
--   CineSound.Step(surface, volume?, pitch?)     a footstep: "Stone" | "Wood" | "Sand" | "Water" | "Soft" | "Metal"
--   CineSound.Loop(name, level, fade?)           a loop to level (0..1 of its Config volume; 0 = off), fading
--   CineSound.Under(on, seconds?)                muffle everything (under water)
--   CineSound.Music(level, fade?, track?)        the cutscene music (Cutscene.client's sound): level 0..1, new track
--   CineSound.StopAll(fade?)                     every loop off, muffle off (the film ended or was skipped)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Voice = require(script.Parent:WaitForChild("Voice"))

local CFG = Config.CINE_OPENING
local SOUNDS = CFG.Sounds :: { [string]: { Id: string, Volume: number, Pitch: number?, Loop: boolean? } }

local CineSound = {}

local folder = Instance.new("Folder")
folder.Name = "CineSound"
folder.Parent = SoundService

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = from
end

local filter = Instance.new("AudioFilter")
filter.Name = "UnderWater"
filter.FilterType = Enum.AudioFilterType.Lowpass12dB
filter.Frequency = 20000
filter.Parent = folder
-- The place's air: a little reverb that fits where the shot is (a street between houses, open sea, under water).
local reverb = Instance.new("AudioReverb")
reverb.Name = "Space"
reverb.Parent = folder
local fader = Instance.new("AudioFader")
fader.Name = "Bus"
fader.Volume = CFG.BusVolume
fader.Parent = folder
local masterFader = Instance.new("AudioFader")
masterFader.Name = "Master"
masterFader.Parent = folder
local function syncSounds()
	local lp = Players.LocalPlayer
	masterFader.Volume = if not lp or lp:GetAttribute("SetSounds") ~= false then 1 else 0
end
if Players.LocalPlayer then
	Players.LocalPlayer:GetAttributeChangedSignal("SetSounds"):Connect(syncSounds)
end
syncSounds()
local out = Instance.new("AudioDeviceOutput")
out.Name = "Out"
out.Parent = folder
wire(filter, reverb)
wire(reverb, fader)
wire(fader, masterFader)
wire(masterFader, out)

-- 3D: sounds that happen somewhere (a car alarm down the street, the rig far out at sea, Mom on the porch) come from
-- there, quieter with distance; our own ears on the camera hear only the film's emitters (group "Cine3D").
local ears = Instance.new("AudioListener")
ears.Name = "CineEars"
ears.AudioInteractionGroup = "Cine3D"
wire(ears, filter)
local function placeEars()
	ears.Parent = workspace.CurrentCamera or folder
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(placeEars)
placeEars()

-- Spaces: DecayTime (s) and WetLevel (dB) of the place (Config.CINE_OPENING.Spaces).
function CineSound.Space(name: string)
	local s = (CFG.Spaces :: any)[name]
	if s then
		pcall(function()
			reverb.DecayTime = s.Decay
			reverb.WetLevel = s.Wet
			reverb.DryLevel = 0
		end)
	end
end
CineSound.Space("Street")

local lineNow: AudioPlayer? = nil -- the recorded take playing now (CineSound.Line)
local lineHolder: Instance? = nil
local lineToken = 0

-- Dialogue first: while a line plays the film's sounds dip (Voice already dips the game's own groups).
local active = 0
RunService.Heartbeat:Connect(function(dt)
	if active <= 0 then
		return
	end
	local want = CFG.BusVolume * (if Voice.IsSpeaking() or lineNow ~= nil then CFG.DuckUnderLine else 1)
	fader.Volume += (want - fader.Volume) * math.min(1, dt * 6)
end)

local function newPlayer(asset: string, volume: number, pitch: number, looped: boolean): AudioPlayer
	local p = Instance.new("AudioPlayer")
	p.Asset = asset
	p.Volume = volume
	p.PlaybackSpeed = pitch
	p.Looping = looped
	p.Parent = folder
	wire(p, filter)
	return p
end

function CineSound.Play(name: string, volume: number?, pitch: number?)
	local def = SOUNDS[name]
	if not def then
		return
	end
	local p = newPlayer(def.Id, def.Volume * (volume or 1), (def.Pitch or 1) * (pitch or 1), false)
	p:Play()
	task.delay(12, function()
		p:Destroy()
	end)
end

-- One shot from a place in the world (3D, distance falloff). `at` = a point or a part to follow.
function CineSound.PlayAt(name: string, at: Vector3 | BasePart, volume: number?, pitch: number?)
	local def = SOUNDS[name]
	if not def then
		return
	end
	local holder: BasePart
	if typeof(at) == "Instance" then
		holder = at
	else
		local p = Instance.new("Part")
		p.Name = "CineSoundAt"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.CFrame = CFrame.new(at :: Vector3)
		p.Parent = workspace
		holder = p
		task.delay(12, function()
			p:Destroy()
		end)
	end
	local emitter = Instance.new("AudioEmitter")
	emitter.AudioInteractionGroup = "Cine3D"
	pcall(function()
		emitter:SetDistanceAttenuation(CFG.Falloff)
	end)
	emitter.Parent = holder
	local p = Instance.new("AudioPlayer")
	p.Asset = def.Id
	p.Volume = def.Volume * (volume or 1)
	p.PlaybackSpeed = (def.Pitch or 1) * (pitch or 1)
	p.Parent = emitter
	wire(p, emitter)
	p:Play()
	task.delay(12, function()
		emitter:Destroy()
	end)
end

function CineSound.Step(surface: string, volume: number?, pitch: number?)
	local fs = Config.FOOTSTEPS
	local set = fs.Sets[surface] or fs.Sets[fs.Default]
	if not set then
		return
	end
	local id = set.Ids[math.random(#set.Ids)]
	-- a touch of random pitch and level, so no two steps are the same
	local p = newPlayer(id, fs.Volume * 2.2 * (set.Volume or 1) * (volume or 1) * (0.85 + math.random() * 0.3),
		(set.Pitch or 1) * (pitch or 1) * (0.93 + math.random() * 0.14), false)
	p:Play()
	task.delay(3, function()
		p:Destroy()
	end)
end

local loops: { [string]: AudioPlayer } = {}
local fades: { [string]: Tween } = {}
function CineSound.Loop(name: string, level: number, fade: number?)
	local def = SOUNDS[name]
	if not def then
		return
	end
	local p = loops[name]
	if not p then
		if level <= 0 then
			return
		end
		p = newPlayer(def.Id, 0, def.Pitch or 1, true)
		loops[name] = p
		;(p :: AudioPlayer).TimePosition = 0
		;(p :: AudioPlayer):Play()
	end
	local player = p :: AudioPlayer
	if fades[name] then
		fades[name]:Cancel()
	end
	local t = TweenService:Create(player, TweenInfo.new(fade or 0.6), { Volume = def.Volume * level })
	fades[name] = t
	t:Play()
	if level <= 0 then
		t.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and loops[name] == player then
				loops[name] = nil
				player:Destroy()
			end
		end)
	end
end

function CineSound.Under(on: boolean, seconds: number?)
	TweenService:Create(filter, TweenInfo.new(seconds or 0.25), { Frequency = if on then CFG.UnderCutoff else 20000 }):Play()
end

local function music(): Sound?
	return SoundService:FindFirstChild("CutsceneMusic") :: Sound?
end

function CineSound.Music(level: number, fade: number?, track: string?)
	local m = music()
	if not m then
		return
	end
	if track and m.SoundId ~= track then
		m.PlaybackSpeed = 1
		m.SoundId = track
		m.TimePosition = 0
		m.Volume = 0
		m:Play()
	end
	TweenService:Create(m, TweenInfo.new(fade or 1), { Volume = Config.CUTSCENE_MUSIC_VOLUME * level }):Play()
end

-- The tune sags like a music box running down (the ice cream truck jingle when the ground starts to shake).
function CineSound.Warble(speed: number, fade: number)
	local m = music()
	if m then
		TweenService:Create(m, TweenInfo.new(fade, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { PlaybackSpeed = speed }):Play()
	end
end

-- Recorded voice lines (Config.CINEMA.Voice, ElevenLabs takes): their own path, a touch of the same place reverb,
-- never dipped by the film's dialogue duck. A line with a take for the player's story voice (_F/_M/_N) uses that one.
local StoryWords = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StoryWords")) :: any
local lineVerb = Instance.new("AudioReverb")
lineVerb.Name = "LineSpace"
lineVerb.Parent = folder
pcall(function()
	lineVerb.DecayTime, lineVerb.WetLevel, lineVerb.DryLevel = 0.6, -24, 0
end)
wire(lineVerb, masterFader)
local lineEars = Instance.new("AudioListener")
lineEars.Name = "CineLineEars"
lineEars.AudioInteractionGroup = "CineLine"
wire(lineEars, lineVerb)
local function placeLineEars()
	lineEars.Parent = workspace.CurrentCamera or folder
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(placeLineEars)
placeLineEars()

function CineSound.Take(id: string): string?
	local voices = (Config.CINEMA :: any).Voice
	local g = StoryWords.Of(game:GetService("Players").LocalPlayer)
	local a = voices[id .. "_" .. tostring(g)] or voices[id]
	return if typeof(a) == "string" and a ~= "" then a else nil
end


-- Static click (CUTSCENE_SFX.Radio, the same burst the TTS radio voices use), short: a radio keyed on / off.
local function radioClick(seconds: number)
	local def = Config.CUTSCENE_SFX and Config.CUTSCENE_SFX.Radio
	if not def then
		return
	end
	local p = newPlayer(def.Id, def.Volume, 1, false)
	p:Play()
	task.delay(seconds, function()
		TweenService:Create(p, TweenInfo.new(0.15), { Volume = 0 }):Play()
		task.delay(0.2, function()
			p:Destroy()
		end)
	end)
end

-- A radio's sound on a recorded take: high-pass + low-pass (a 350-3200 Hz band), a little middle honk, grit.
-- Returns the last node to wire on from (Config.CINEMA.Radio).
local function radioChain(p: AudioPlayer, parent: Instance): Instance
	local R = (Config.CINEMA :: any).Radio or {}
	local hp = Instance.new("AudioFilter")
	hp.Name = "RadioLow"
	hp.FilterType = Enum.AudioFilterType.Highpass24dB
	hp.Frequency = R.Low or 350
	hp.Parent = parent
	local lp = Instance.new("AudioFilter")
	lp.Name = "RadioHigh"
	lp.FilterType = Enum.AudioFilterType.Lowpass24dB
	lp.Frequency = R.High or 3200
	lp.Parent = parent
	local honk = Instance.new("AudioEqualizer")
	honk.Name = "RadioHonk"
	honk.MidRange = NumberRange.new(800, 2000)
	honk.LowGain, honk.MidGain, honk.HighGain = 0, R.Honk or 3, 0
	honk.Parent = parent
	local grit = Instance.new("AudioDistortion")
	grit.Name = "RadioGrit"
	grit.Level = R.Drive or 0.15
	grit.Parent = parent
	wire(p, hp)
	wire(hp, lp)
	wire(lp, honk)
	wire(honk, grit)
	return grit
end

-- Plays line `id` if it has a recorded take (from `at`, in 3D, when given); false = no take, use text-to-speech.
-- radio = heard through a radio: band-pass + grit, a static click in and out. Music and effects dip while it plays.
function CineSound.Line(id: string, at: BasePart?, radio: boolean?): boolean
	local asset = CineSound.Take(id)
	if not asset then
		return false
	end
	CineSound.StopLine()
	lineToken += 1
	local token = lineToken
	local p = Instance.new("AudioPlayer")
	p.Asset = asset
	p.Volume = ((Config.CINEMA :: any).VoiceVolume or 1) * (if radio then ((Config.CINEMA :: any).Radio or {}).Gain or 1 else 1)
	local holder: Instance
	if at then
		local emitter = Instance.new("AudioEmitter")
		emitter.AudioInteractionGroup = "CineLine"
		pcall(function()
			emitter:SetDistanceAttenuation(CFG.Falloff)
		end)
		emitter.Parent = at
		p.Parent = emitter
		holder = emitter
		wire(if radio then radioChain(p, emitter) else p, emitter)
	else
		p.Parent = folder
		holder = p
		wire(if radio then radioChain(p, p) else p, lineVerb)
	end
	lineNow, lineHolder = p, holder
	Voice.Hold(true)
	if radio then
		radioClick(0.35)
	end
	local function finish()
		if token ~= lineToken then
			return
		end
		lineToken += 1
		if lineNow == p then
			lineNow, lineHolder = nil, nil
		end
		Voice.Hold(false)
		if radio then
			radioClick(0.3)
		end
		task.delay(0.5, function()
			holder:Destroy()
		end)
	end
	p.Ended:Once(finish)
	task.delay(radio and 0.12 or 0, function() -- the click first, then her voice
		if token == lineToken then
			p:Play()
		end
	end)
	task.delay(20, finish) -- a take that never loads must not hold the music down
	return true
end

function CineSound.LinePlaying(): boolean
	return lineNow ~= nil
end

function CineSound.StopLine()
	if lineHolder then
		lineHolder:Destroy()
	end
	lineNow, lineHolder = nil, nil
	if lineToken > 0 then
		lineToken += 1
		Voice.Hold(false)
	end
end

-- A film holds the mixer while it plays (Begin/End pairs), so the dialogue dip only runs then.
function CineSound.Begin()
	active += 1
end

function CineSound.StopAll(fade: number?)
	for name in loops do
		CineSound.Loop(name, 0, fade or 0.8)
	end
	CineSound.Under(false, 0.3)
end

function CineSound.End(fade: number?)
	active = math.max(active - 1, 0)
	CineSound.StopAll(fade)
	local m = music()
	if m then
		m.PlaybackSpeed = 1 -- a skip mid-warble must not leave the next cutscene's music slow
	end
end

return CineSound
