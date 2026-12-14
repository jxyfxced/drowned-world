--!strict
-- The one voice for every spoken line in the game (A-AI 2026-12-12; brother A: "voices in game, clear, high quality,
-- clean; story voices adapt to the player's gender"). Roblox text-to-speech, mixed like a real voice-over:
--   AudioTextToSpeech -> AudioEqualizer "Mud" (cut 180-450 Hz, rumble off) -> AudioEqualizer "Air" (lift above 2.5 kHz;
--   or a 350-3200 Hz band-pass for radio) -> AudioCompressor (even level) -> [AudioDistortion: radio grit]
--   -> [AudioReverb: a touch of room, outdoors / bosses] -> AudioFader -> the voice bus -> AudioDeviceOutput,
--   or -> an AudioEmitter on the speaker (3D, heard by our own AudioListener on the camera, group "Voice3D").
-- One line at a time for the whole game (a queue by priority, stale lines dropped); music, story music, ambience and
-- effects dip while a line plays (EQ dips on the Audio.luau sound groups, so the Settings volumes stay untouched).
-- Sounds OFF in Settings mutes voices too. Cast and chains: Config.VOICES / VOICE_PRESETS (docs/story.md "Voices").
--
-- API (client scripts only; the server never speaks, it sends lines to clients):
--   Voice.Say(cast, text, opts?)  queue a line. cast = a Config.VOICES key ("Juno", "Lou", "Helper_Rosa", "Boss_BigSal"),
--       or "Narrator" / "Player" (picked F/M/N from the player's StoryVoice). text: {they} {them} {their} {kid} filled in.
--       opts = {
--         priority: number?   3 story/cutscene (default), 2 boss, 1 small talk. Higher cuts a lower line short.
--         at: Instance?       a BasePart or Attachment: heard from there in 3D (else in your ears, like a narrator)
--         range: number?      3D: studs until silent (default Config.VOICE_3D.Range)
--         interrupt: boolean? stop the line playing now and drop queued lines of the same or lower priority
--         maxWait: number?    seconds the line may wait in the queue before it is dropped (default 4)
--         crackle: boolean?   radio chains: a burst of static first (default true)
--         volume: number?     extra loudness (default 1)
--       }
--   Voice.Prefetch(list)  { { cast, text } } loads lines ahead (cutscenes), so they start on time.
--   Voice.CastFor(speaker) -> cast key for a caption's speaker line ("Juno · Last City radio" -> "Juno"; unknown -> "Narrator").
--   Voice.Fill(text) -> text with the story words filled in for this player (use it on captions you show).
--   Voice.Stop()          stop the line playing and clear the queue (e.g. a skipped cutscene).
--   Voice.IsSpeaking() -> boolean
--   Voice.Hold(on)        dip the game's music/effects while a recorded take plays (CineSound.Line), back up after.
--   Voice.Grunt(cast, text, at) -> boolean  a short enemy sound in 3D (Config.ENEMY_VOICE caps); false = skipped.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local StoryWords = require(Shared:WaitForChild("StoryWords"))
local BossVoices = require(Shared:WaitForChild("BossVoices"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local player = Players.LocalPlayer

type CastDef = { VoiceId: string, Pitch: number, Speed: number, Preset: string }
type Item = {
	cast: string,
	text: string,
	prio: number,
	at: Instance?,
	range: number,
	expires: number,
	crackle: boolean,
	volume: number,
	seq: number,
	stopped: boolean,
}

local Voice = {}

-- Bus: every line ends here -----------------------------------------------------------------------------------------
local root = Instance.new("Folder")
root.Name = "Voices"
root.Parent = SoundService
local cacheFolder = Instance.new("Folder")
cacheFolder.Name = "Loaded"
cacheFolder.Parent = root

local bus = Instance.new("AudioFader")
bus.Name = "VoiceBus"
bus.Parent = root
local device = Instance.new("AudioDeviceOutput")
device.Name = "VoiceOut"
device.Parent = root

local function wire(from: Instance, to: Instance, parent: Instance): Wire
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = parent
	return w
end
wire(bus, device, root)

local function busVolume()
	local on = player:GetAttribute("SetSounds") ~= false
	bus.Volume = if on then (Config.AUDIO_GROUPS.Voice or 1) else 0
end
player:GetAttributeChangedSignal("SetSounds"):Connect(busVolume)
busVolume()

-- 3D: our own listener on the camera hears only voice emitters (interaction group "Voice3D"), so it never doubles the
-- game's other sounds or voice chat.
local listener = Instance.new("AudioListener")
listener.Name = "VoiceEars"
listener.AudioInteractionGroup = "Voice3D"
wire(listener, bus, root)
local function placeListener()
	listener.Parent = workspace.CurrentCamera or root
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(placeListener)
placeListener()

-- Ducking: an EQ dip on each sound group while someone speaks ---------------------------------------------------------
local dips: { [string]: EqualizerSoundEffect } = {}
local ducked = false
local held = false -- a recorded line (CineSound.Line) is playing: keep the dip until it ends
local function setDuck(on: boolean)
	if on == ducked or (not on and held) then
		return
	end
	ducked = on
	for group, db in Config.VOICE_DUCK :: { [string]: number } do
		local eq = dips[group]
		if not eq then
			local made = Instance.new("EqualizerSoundEffect")
			made.Name = "VoiceDuck"
			made.Priority = -10
			made.LowGain, made.MidGain, made.HighGain = 0, 0, 0
			made.Parent = Audio.Group(group)
			dips[group] = made
			eq = made
		end
		local g = if on then db else 0
		TweenService:Create(eq :: EqualizerSoundEffect, TweenInfo.new(if on then 0.25 else 0.8), { LowGain = g, MidGain = g, HighGain = g }):Play()
	end
end

-- Cast --------------------------------------------------------------------------------------------------------------
local function storyVoice(): string
	return StoryWords.Of(player)
end

function Voice.Fill(text: string): string
	return StoryWords.Fill(text, storyVoice())
end

local function defOf(cast: string): CastDef?
	local voices = Config.VOICES :: { [string]: CastDef }
	if cast == "Narrator" or cast == "Player" then
		return voices[`{cast}_{storyVoice()}`] or voices[`{cast}_N`]
	end
	local d = voices[cast]
	if d then
		return d
	end
	local bossKey = string.match(cast, "^Boss_(.+)$")
	local boss = bossKey and BossVoices.Bosses[bossKey]
	if boss then
		return { VoiceId = boss.VoiceId, Pitch = boss.Pitch, Speed = boss.Speed, Preset = "Boss" }
	end
	return nil
end

local helperKeys: { [string]: string } = {}
for _, h in (Config.CAMP and Config.CAMP.Helpers or {}) :: { any } do
	if typeof(h.Name) == "string" then
		helperKeys[string.lower(h.Name)] = "Helper_" .. string.gsub(h.Name, "[^%w]", "")
	end
end

function Voice.CastFor(speaker: string?): string
	local who = string.lower(speaker or "")
	if who == "" or who == "your raft" or who == "what now" then
		return "Narrator"
	end
	if who == "you" then
		return "Player"
	end
	-- a cast entry named like the speaker ("Rex" -> VOICES.Rex): new characters only need a Config.VOICES line
	local exact = string.gsub(speaker or "", "[^%w]", "")
	if (Config.VOICES :: { [string]: any })[exact] then
		return exact
	end
	if string.find(who, "alert", 1, true) then
		return "Alert"
	end
	if string.find(who, "news", 1, true) then
		return "News"
	end
	if string.match(who, "^mom%f[%W]") then -- "Mom · Last City radio": Mom's voice, before the radio rule (Juno)
		return "Mom"
	end
	if string.find(who, "radio", 1, true) or string.find(who, "juno", 1, true) then
		return "Juno"
	end
	if string.find(who, "lou", 1, true) then
		return "Lou"
	end
	if string.find(who, "gus", 1, true) then
		return "OldGus"
	end
	for name, key in helperKeys do
		if string.find(who, name, 1, true) then
			return key
		end
	end
	for key, boss in BossVoices.Bosses do
		if string.find(who, string.lower(boss.Name), 1, true) then
			return "Boss_" .. key
		end
	end
	return "Narrator"
end

-- Loading (with Roblox's limits in mind) ----------------------------------------------------------------------------
local loads: { number } = {} -- times of recent requests
local lastLoad = 0
local backoffUntil = 0
local cache: { [string]: AudioTextToSpeech } = {}
local cacheOrder: { string } = {}
local busy: { [AudioTextToSpeech]: boolean } = {}

local function recentLoads(): number
	local now = os.clock()
	while loads[1] and now - loads[1] > 60 do
		table.remove(loads, 1)
	end
	return #loads
end

local function mayLoad(prio: number): boolean
	if prio >= 3 then
		return true
	end
	if os.clock() < backoffUntil then
		return false
	end
	local cap = Config.VOICE_PER_MINUTE :: number
	return recentLoads() < (if prio >= 2 then cap else cap - 3)
end

local function keyOf(def: CastDef, text: string): string
	return `{def.VoiceId}|{def.Pitch}|{def.Speed}|{text}`
end

local function remember(key: string, tts: AudioTextToSpeech)
	local had = cache[key]
	if had and had.Parent then
		return -- already kept (this copy is thrown away after use)
	end
	cache[key] = tts
	table.insert(cacheOrder, key)
	while #cacheOrder > (Config.VOICE_CACHE :: number) do
		local old = table.remove(cacheOrder, 1) :: string
		local t = cache[old]
		if t and not busy[t] then
			cache[old] = nil
			t:Destroy()
		elseif t then
			table.insert(cacheOrder, old) -- still playing: keep it a little longer
			break
		end
	end
end

-- A loaded speech object for this line (from the cache, or a new request). nil = not now.
-- noCopy: when the cached copy is playing right now, give up instead of loading a second copy (enemy sounds).
local function load(def: CastDef, text: string, prio: number, noCopy: boolean?): AudioTextToSpeech?
	local key = keyOf(def, text)
	local hit = cache[key]
	if hit and hit.Parent and hit.IsLoaded and not busy[hit] then
		return hit
	end
	if noCopy and hit and hit.Parent then
		return nil
	end
	if not mayLoad(prio) then
		return nil
	end
	-- 4 requests a second per player: keep them apart
	local gap = lastLoad + 0.3 - os.clock()
	if gap > 0 then
		task.wait(gap)
	end
	lastLoad = os.clock()
	table.insert(loads, os.clock())
	local tts = Instance.new("AudioTextToSpeech")
	tts.Name = "Line"
	tts.AutoLocalize = true
	tts.Text = text
	tts.VoiceId = def.VoiceId
	tts.Pitch = math.clamp(def.Pitch, -12, 12)
	tts.Speed = math.clamp(def.Speed, 0.5, 2)
	tts.Volume = math.clamp((Config.VOICE_TRIM :: { [string]: number })[def.VoiceId] or 1, 0, 3)
	tts.Parent = cacheFolder
	local ok, status = pcall(function()
		return tts:LoadAsync()
	end)
	if not ok or status ~= Enum.AssetFetchStatus.Success then
		tts:Destroy()
		backoffUntil = os.clock() + (Config.VOICE_BACKOFF :: number)
		warn("[Voice] text-to-speech didn't load:", if ok then status else "error")
		return nil
	end
	remember(key, tts)
	return tts
end

-- What is spoken: story words filled in, no rich-text tags, no arrows / dots / emoji (lines are plain English), max 300.
local function clean(text: string): string
	local line = Voice.Fill(text)
	line = string.gsub(line, "<[^>]+>", "")
	line = string.gsub(line, "[\128-\255]+", " ")
	if #line > 300 then
		line = string.sub(line, 1, 300)
	end
	return line
end

function Voice.Prefetch(list: { { string } })
	task.spawn(function()
		for _, pair in list do
			local def = defOf(pair[1])
			if def and pair[2] and string.find(pair[2], "%w") then
				local text = clean(pair[2])
				local key = keyOf(def, text)
				if not cache[key] then
					if recentLoads() >= (Config.VOICE_PER_MINUTE :: number) then
						return -- leave the budget for lines as they come
					end
					local t = load(def, text, 3)
					if t and cache[key] ~= t then
						t:Destroy()
					end
				end
			end
		end
	end)
end

-- The chain --------------------------------------------------------------------------------------------------------
local function crackle()
	local def = Config.CUTSCENE_SFX and Config.CUTSCENE_SFX.Radio
	if not def then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume
	s.SoundGroup = Audio.Group("Story")
	s.Parent = SoundService
	s:Play()
	task.delay(def.Seconds or 0.9, function()
		s:Destroy()
	end)
end

-- Builds the effects for one line; returns the folder (destroy it to tear everything down).
local function chain(tts: AudioTextToSpeech, preset: any, item: Item): Folder
	local f = Instance.new("Folder")
	f.Name = "Chain"
	local mud = Instance.new("AudioEqualizer")
	mud.Name = "Mud"
	local air = Instance.new("AudioEqualizer")
	air.Name = "Air"
	if preset.Radio then
		mud.MidRange = NumberRange.new(350, 3200)
		mud.LowGain, mud.MidGain, mud.HighGain = -40, 2, -40
		air.MidRange = NumberRange.new(800, 2000)
		air.LowGain, air.MidGain, air.HighGain = 0, 2, 0 -- a little honk: radios are all middle
	else
		mud.MidRange = NumberRange.new(180, 450)
		mud.LowGain, mud.MidGain, mud.HighGain = -6, preset.Mud or -3, 0
		air.MidRange = NumberRange.new(450, 2500)
		air.LowGain, air.MidGain, air.HighGain = 0, 0, preset.Air or 2
	end
	mud.Parent = f
	air.Parent = f
	local comp = Instance.new("AudioCompressor")
	local C = Config.VOICE_COMPRESSOR
	comp.Threshold, comp.Ratio, comp.Attack, comp.Release, comp.MakeupGain = C.Threshold, C.Ratio, C.Attack, C.Release, C.MakeupGain
	comp.Parent = f
	wire(tts, mud, f)
	wire(mud, air, f)
	wire(air, comp, f)
	local last: Instance = comp
	if preset.Drive then
		local d = Instance.new("AudioDistortion")
		d.Level = preset.Drive
		d.Parent = f
		wire(last, d, f)
		last = d
	end
	if preset.Room then
		local r = Instance.new("AudioReverb")
		r.DecayTime = preset.Decay or 0.6
		r.WetLevel = preset.Room
		r.DryLevel = 0
		r.EarlyDelayTime = 0.01
		r.LateDelayTime = 0.02
		r.HighCutFrequency = 6000
		r.Parent = f
		wire(last, r, f)
		last = r
	end
	local fader = Instance.new("AudioFader")
	fader.Volume = math.clamp(item.volume, 0, 3)
	fader.Parent = f
	wire(last, fader, f)
	local at = item.at
	if at and at.Parent and (at:IsA("BasePart") or at:IsA("Attachment")) then
		local e = Instance.new("AudioEmitter")
		e.AudioInteractionGroup = "Voice3D"
		local V = Config.VOICE_3D
		local range = math.max(item.range, V.Half + 1)
		e:SetDistanceAttenuation({ [0] = 1, [V.Full] = 1, [V.Half] = 0.5, [range] = 0 })
		e.Parent = at
		wire(fader, e, f)
		e.Destroying:Once(function()
			item.stopped = true
		end)
		f.Destroying:Once(function()
			e:Destroy()
		end)
	else
		wire(fader, bus, f)
	end
	f.Parent = root
	return f
end

-- The queue --------------------------------------------------------------------------------------------------------
local queue: { Item } = {}
local current: Item? = nil
local seq = 0

local function speak(item: Item)
	local def = defOf(item.cast)
	if not def then
		return
	end
	local tts = load(def, item.text, item.prio)
	if not tts or item.stopped or os.clock() > item.expires + 2 then
		return
	end
	busy[tts] = true
	local preset = (Config.VOICE_PRESETS :: any)[def.Preset] or (Config.VOICE_PRESETS :: any).Clean
	if preset.Radio and item.crackle then
		crackle()
	end
	local f = chain(tts, preset, item)
	player:SetAttribute("LastVoiceLine", item.text) -- for tests
	setDuck(true)
	tts.TimePosition = 0
	tts:Play()
	local done = false
	local conn = tts.Ended:Connect(function()
		done = true
	end)
	local deadline = os.clock() + math.max(tts.TimeLength / math.max(tts.Speed, 0.5), 0.5) + 1 -- never blocks the queue
	while not done and not item.stopped and os.clock() < deadline do
		task.wait()
	end
	conn:Disconnect()
	if tts.IsPlaying then
		tts:Pause()
	end
	f:Destroy()
	busy[tts] = nil
	if cache[keyOf(def, item.text)] ~= tts then
		tts:Destroy() -- a second copy of a line that was already playing
	end
	if #queue == 0 then
		setDuck(false)
	end
end

local function nextItem(): Item?
	local now = os.clock()
	local best, bestIndex = nil, 0
	for i = #queue, 1, -1 do
		local it = queue[i]
		if it.stopped or now > it.expires then
			table.remove(queue, i)
		end
	end
	for i, it in queue do
		if not best or it.prio > best.prio or (it.prio == best.prio and it.seq < best.seq) then
			best, bestIndex = it, i
		end
	end
	if best then
		table.remove(queue, bestIndex)
	end
	return best
end

task.spawn(function()
	while true do
		local it = nextItem()
		if it then
			current = it
			local ok, err = pcall(speak, it)
			if not ok then
				warn("[Voice]", err)
			end
			current = nil
			if #queue == 0 then
				setDuck(false)
			end
		else
			setDuck(false) -- the queue only held stale lines: music back up
			task.wait(0.05)
		end
	end
end)

function Voice.Say(cast: string, text: string, opts: {
	priority: number?,
	at: Instance?,
	range: number?,
	interrupt: boolean?,
	maxWait: number?,
	crackle: boolean?,
	volume: number?,
}?)
	local o = opts or {}
	local line = clean(text)
	if not string.find(line, "%w") then
		return
	end
	seq += 1
	local item: Item = {
		cast = cast,
		text = line,
		prio = o.priority or 3,
		at = o.at,
		range = o.range or Config.VOICE_3D.Range,
		expires = os.clock() + (o.maxWait or 4),
		crackle = o.crackle ~= false,
		volume = o.volume or 1,
		seq = seq,
		stopped = false,
	}
	if o.interrupt then
		for _, q in queue do
			if q.prio <= item.prio then
				q.stopped = true
			end
		end
	end
	local cur = current
	if cur and (item.prio > cur.prio or (o.interrupt and item.prio >= cur.prio)) then
		cur.stopped = true
	end
	table.insert(queue, item)
end

-- Enemy sounds (brother A 2026-12-12: "Enemies and bosses too"): short groans, shouts, gurgles and giggles. They skip
-- the story queue and never dip the music; at most Config.ENEMY_VOICE.MaxAtOnce play together, only from enemies
-- within Range of the camera, in 3D from the enemy. Lines already loaded replay for free; new ones need room in the
-- small-talk budget, else the sound is skipped (the game goes on the same).
local gruntsPlaying = 0
function Voice.Grunt(cast: string, text: string, at: Instance): boolean
	local E = Config.ENEMY_VOICE
	if gruntsPlaying >= E.MaxAtOnce or player:GetAttribute("InCutscene") ~= nil or not at.Parent then
		return false
	end
	local pos = if at:IsA("BasePart") then (at :: BasePart).Position elseif at:IsA("Attachment") then (at :: Attachment).WorldPosition else nil
	local cam = workspace.CurrentCamera
	if not pos or not cam or (cam.CFrame.Position - pos).Magnitude > E.Range then
		return false
	end
	local def = defOf(cast)
	if not def then
		return false
	end
	gruntsPlaying += 1
	task.spawn(function()
		local ok, err = pcall(function()
			local tts = load(def, text, 1, true)
			if not tts or not at.Parent then
				return
			end
			busy[tts] = true
			local item: Item = {
				cast = cast,
				text = text,
				prio = 0,
				at = at,
				range = E.Range,
				expires = os.clock() + 2,
				crackle = false,
				volume = E.Volume,
				seq = 0,
				stopped = false,
			}
			local preset = (Config.VOICE_PRESETS :: any)[def.Preset] or (Config.VOICE_PRESETS :: any).Clean
			local f = chain(tts, preset, item)
			local done = false
			local conn = tts.Ended:Connect(function()
				done = true
			end)
			tts.TimePosition = 0
			tts:Play()
			local deadline = os.clock() + math.min(math.max(tts.TimeLength / math.max(tts.Speed, 0.5), 0.3) + 0.3, E.MaxSeconds)
			while not done and not item.stopped and os.clock() < deadline do
				task.wait()
			end
			conn:Disconnect()
			if tts.IsPlaying then
				tts:Pause()
			end
			f:Destroy()
			busy[tts] = nil
		end)
		gruntsPlaying -= 1
		if not ok then
			warn("[Voice] enemy sound:", err)
		end
	end)
	return true
end

function Voice.Stop()
	for _, q in queue do
		q.stopped = true
	end
	table.clear(queue)
	local cur = current
	if cur then
		cur.stopped = true
	end
end

-- A recorded take (CineSound.Line) holds the same dip as a spoken line: music, story music, ambience and effects go
-- down while it plays and come back after (unless a text-to-speech line is still talking).
function Voice.Hold(on: boolean)
	held = on
	if on then
		setDuck(true)
	elseif current == nil and #queue == 0 then
		setDuck(false)
	end
end

function Voice.IsSpeaking(): boolean
	return current ~= nil
end

return Voice
