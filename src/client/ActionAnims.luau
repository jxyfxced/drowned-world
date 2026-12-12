--!strict
-- Body animations for what the player does (brother A 2026-12-09: "real animations for everything interactive").
-- Made with Studio's animation AI (generate_animation, R15) and published; ids in Config.ACTION_ANIMS. Played on the
-- local character's Animator, so everyone sees them (the character is the player's own). R6 avatars skip them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))

local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local ActionAnims = {}

-- Who wants to know when an action starts (FirstPersonArms.client moves the first-person hands with it).
-- fn(name, arg): a Play name ("Eat", "Cast", ...), "Strike" (arg = pose) or "Roll" (arg = { dir, seconds }).
local listeners: { (string, any) -> () } = {}
function ActionAnims.OnAction(fn: (string, any) -> ())
	table.insert(listeners, fn)
end
local function tell(name: string, arg: any)
	for _, fn in listeners do
		task.spawn(fn, name, arg)
	end
end

-- Punch (brother A 2026-12-10: "animations smooth, action packed"): a short camera kick that fades out fast, so a
-- hit, a throw or a hammer blow is felt. Rides on top of the normal camera (it rewrites the camera every frame, so
-- the kick never builds up) and stays off during cutscenes.
local kick = 0
RunService:BindToRenderStep("ActionKick", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if kick <= 0.001 then
		return
	end
	if player:GetAttribute("InCutscene") == nil then
		local t = os.clock() * 38
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame * CFrame.Angles(math.noise(t, 1.3) * kick * 0.045, math.noise(t, 7.1) * kick * 0.045, math.noise(t, 4.2) * kick * 0.02)
	end
	kick = math.max(0, kick - dt * 5)
end)

function ActionAnims.Kick(strength: number)
	kick = math.max(kick, strength)
end

-- Recoil (2026-12-11, the net haul): the body snaps back by `degrees` almost at once, then eases upright.
-- Movement.client adds ActionAnims.Lean() to the lean it already puts on the root joint (one writer, no fight).
local leanAmount, leanAt = 0, -math.huge
function ActionAnims.LeanBack(degrees: number)
	leanAmount, leanAt = math.rad(degrees), os.clock()
end
function ActionAnims.Lean(): number
	local t = os.clock() - leanAt
	if t >= 0.6 then
		return 0
	elseif t < 0.07 then
		return leanAmount * (t / 0.07) -- the snap back
	end
	local k = (t - 0.07) / 0.53
	return leanAmount * (1 - k) * (1 - k) -- easing upright
end

-- Dodge roll (CombatFeel.client, 2026-12-11): a full tuck-and-roll on the root joint, forward (dir -1) or backward
-- (dir 1), over `seconds`. Movement.client adds RollPose() to the lean it writes (one writer, no fight).
local rollDir, rollAt, rollLen = 0, -math.huge, 0.3
function ActionAnims.Roll(dir: number, seconds: number)
	rollDir, rollAt, rollLen = dir, os.clock(), math.max(0.05, seconds)
	tell("Roll", { dir, rollLen })
end
-- (extra pitch in radians, extra dip in studs) right now
function ActionAnims.RollPose(): (number, number)
	local t = (os.clock() - rollAt) / rollLen
	if t < 0 or t >= 1 then
		return 0, 0
	end
	local e = t * t * (3 - 2 * t) -- smooth in and out
	return rollDir * e * 2 * math.pi, math.sin(t * math.pi) * 0.5 -- small dip: upside down, a bigger one puts the head in the floor
end

-- Weapon combo moves (Weapon.client, Config.COMBOS Moves[].Pose, 2026-12-11): a body move on the root joint on top of
-- the swing clip. Movement.client adds StrikePose() to what it writes (one writer, no fight).
--   Poke: a quick lean in. Lunge: a deep lean and dip. Smash: rear back, then fold down. Sweep: a wide twist.
--   Spin: a full turn round. Cross: a fast twist one way and back.
local STRIKE_TIME: { [string]: number } = { Poke = 0.22, Lunge = 0.36, Smash = 0.42, Sweep = 0.45, Spin = 0.45, Cross = 0.3 }
local strikeName, strikeAt, strikeLen = "", -math.huge, 0.3
function ActionAnims.Strike(pose: string)
	if STRIKE_TIME[pose] then
		strikeName, strikeAt, strikeLen = pose, os.clock(), STRIKE_TIME[pose]
		tell("Strike", pose)
	end
end
-- (extra pitch, extra yaw in radians, extra dip in studs) right now; forward lean is negative pitch (as Roll's -1)
function ActionAnims.StrikePose(): (number, number, number)
	local t = (os.clock() - strikeAt) / strikeLen
	if t < 0 or t >= 1 then
		return 0, 0, 0
	end
	local s = math.sin(t * math.pi)
	if strikeName == "Poke" then
		return -math.rad(14) * s, 0, 0
	elseif strikeName == "Lunge" then
		return -math.rad(26) * s, 0, 0.35 * s
	elseif strikeName == "Smash" then
		local up = math.sin(math.pi * math.clamp(t / 0.4, 0, 1))
		local down = math.sin(math.pi * math.clamp((t - 0.35) / 0.65, 0, 1))
		return math.rad(10) * up - math.rad(28) * down, 0, 0.6 * down
	elseif strikeName == "Sweep" then
		return -math.rad(6) * s, -math.rad(45) * math.sin(t * 2 * math.pi), 0.2 * s
	elseif strikeName == "Spin" then
		local e = t * t * (3 - 2 * t)
		return 0, e * 2 * math.pi, 0.25 * s
	elseif strikeName == "Cross" then
		return -math.rad(10) * s, math.rad(32) * math.sin(t * 2 * math.pi), 0
	end
	return 0, 0, 0
end

local KICK_OF: { [string]: number } = { Throw = 0.35, Cast = 0.25, Hammer = 0.5, Swing = 0.7 }

local tracks: { [Animator]: { [string]: AnimationTrack } } = {}
local playCount: { [AnimationTrack]: number } = setmetatable({}, { __mode = "k" }) :: any

-- The sound that goes with an action (Config.AUDIO_SFX), played with the animation.
local SOUND_OF: { [string]: string } = { Hammer = "Hammer" }

-- What a downed player may still do (Downed.client: the Revive Shot). Everything else waits until you are up.
local DOWNED_OK: { [string]: boolean } = { Heal = true, StimUp = true }

function ActionAnims.Play(name: string, speed: number?)
	if not DOWNED_OK[name] and not CanAct.Check(player) then
		return
	end
	tell(name, speed)
	if SOUND_OF[name] then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		require(script.Parent:WaitForChild("Audio")).Play(SOUND_OF[name], root and root.Position)
	end
	if KICK_OF[name] then
		task.delay(if name == "Swing" then 0.12 else 0.18, ActionAnims.Kick, KICK_OF[name])
	end
	-- An entry is an id, or { Id, From, To }: play only that part of the clip (the AI clips start and end with a
	-- still pose; the window keeps just the action, so it answers the button at once).
	local entry = (Config.ACTION_ANIMS :: { [string]: any })[name]
	local id: string? = if type(entry) == "table" then entry.Id else entry
	local from: number = if type(entry) == "table" then entry.From or 0 else 0
	local to: number? = if type(entry) == "table" then entry.To else nil
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not id or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 or humanoid.Health <= 0 then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local mine = tracks[animator]
	if not mine then
		mine = {}
		tracks[animator] = mine
		animator.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				tracks[animator] = nil
			end
		end)
	end
	local track = mine[name]
	if not track then
		local anim = Instance.new("Animation")
		anim.AnimationId = id
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if not ok then
			return
		end
		track = loaded
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		mine[name] = track
	end
	local t = track :: AnimationTrack
	local rate = speed or 1
	t:Play(0.15) -- a soft blend in, so actions flow out of walking instead of snapping
	t:AdjustSpeed(rate)
	if from > 0 then
		t.TimePosition = from
	end
	-- a soft blend out just before the end (or the window's end), instead of snapping back to the walk
	local stopAt = to or (if t.Length > 0 then t.Length - 0.1 else nil)
	if stopAt then
		local playId = (playCount[t] or 0) + 1
		playCount[t] = playId
		task.delay(math.max(0.05, (stopAt - from) / rate - 0.1), function()
			if playCount[t] == playId and t.IsPlaying then
				t:Stop(0.3)
			end
		end)
	end
end

-- Stop one action early (e.g. the net throw handing over to the haul).
function ActionAnims.Stop(name: string, fade: number?)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local mine = animator and tracks[animator]
	local track = mine and mine[name]
	if track and track.IsPlaying then
		playCount[track] = (playCount[track] or 0) + 1 -- its pending blend-out no longer applies
		track:Stop(fade or 0.15)
	end
end

-- Load every action clip at start, so the first throw/cast doesn't wait ~0.4 s for the download.
task.spawn(function()
	local list = {}
	for _, entry in Config.ACTION_ANIMS :: { [string]: any } do
		local a = Instance.new("Animation")
		a.AnimationId = if type(entry) == "table" then entry.Id else entry
		table.insert(list, a)
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(list)
	end)
end)

-- A weapon swing for every hit on a monster (the server still decides if it lands). At most one per 0.3 s.
local lastSwing = 0
function ActionAnims.Swing()
	if os.clock() - lastSwing < 0.3 then
		return
	end
	lastSwing = os.clock()
	ActionAnims.Play("Swing", 1.5)
end

-- Eating and drinking can happen from many places (fish log, campfire, purifier): play them when the bar goes up.
local last: { [string]: number } = {}
local function watch(attr: string, anim: string)
	last[attr] = (player:GetAttribute(attr) :: number?) or 0
	player:GetAttributeChangedSignal(attr):Connect(function()
		local now = (player:GetAttribute(attr) :: number?) or 0
		if now > last[attr] + 2 and player:GetAttribute("InCutscene") == nil then
			ActionAnims.Play(anim)
		end
		last[attr] = now
	end)
end
watch("Hunger", "Eat")
watch("Thirst", "Drink")

return ActionAnims
