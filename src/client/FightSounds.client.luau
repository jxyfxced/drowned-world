--!strict
-- Fight sounds (2026-12-11, brother A: "boss fights and all fights are boring ... better sfx", "Fights first").
-- Only listens to what the server already changed (Health, State, Strike, Bite, Attack, Open, Phase, BossState,
-- Downed, Dodging) and plays the matching FightSfx cue where it happened. No loops: everything is event-driven.
--   hit lands      : a thud by what was hit (flesh / crab shell / mimic wood / boss metal), + a big thud on a combo finisher
--   beaten         : a poof (bosses: the victory fanfare)
--   wind-up (tell) : a warning ding (+ Glowjaw's growl); boss attacks: ding + roar, then the slam when it lands
--   enemy attacks  : claw snap / chomp / heavy whoosh by kind; dogs yelp when hit
--   bosses         : roar when the fight starts, angry sting on a new phase, a chime when a weak spot opens
--   you            : a body thud when knocked down, a whoosh when you dodge (attribute "Dodging")
-- Creature voices (grunts, groans, clicks) stay in HitSounds.client; the hurt flash/sparks in CreatureHurt.client.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FightSfx = require(script.Parent:WaitForChild("FightSfx"))

local F = Config.FIGHT_SFX
local HIT_BY_FOLDER = F.HitByFolder :: { [string]: string }
local HIT_BY_LINE = F.HitByLine :: { [string]: string }
local STRIKE_BY_LINE = F.StrikeByLine :: { [string]: string }
local BOSS_IMPACT = F.BossImpact :: { [string]: string }

local player = Players.LocalPlayer
FightSfx.Warm()

local function where(x: Instance): Vector3?
	if x:IsA("Model") then
		return x:GetPivot().Position
	elseif x:IsA("BasePart") then
		return x.Position
	end
	return nil
end

-- A sting heard everywhere (no position) only plays for players near that boss: another crew's boss far away stays quiet.
local function nearBoss(at: Vector3?): boolean
	local cam = workspace.CurrentCamera
	return at ~= nil and cam ~= nil and (cam.CFrame.Position - (at :: Vector3)).Magnitude <= F.BossNear
end

-- Your combo finisher swing just now (Weapon.client sets ComboFin + LastSwing): the hit gets the big finisher thud too.
local function finisherNow(): boolean
	local last = player:GetAttribute("LastSwing")
	return player:GetAttribute("ComboFin") == true and typeof(last) == "number" and os.clock() - last <= F.FinisherWindow
end

-- Hits and beaten: anything in a fight folder with a Health attribute.
local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- Returns true the first time x is watched (so its other listeners are hooked only once).
local function watchHealth(x: Instance, folderName: string): boolean
	if watched[x] or not (x:IsA("Model") or x:IsA("BasePart")) then
		return false
	end
	watched[x] = true
	local last = x:GetAttribute("Health")
	x:GetAttributeChangedSignal("Health"):Connect(function()
		local hp = x:GetAttribute("Health")
		local was = last
		last = hp
		if typeof(hp) ~= "number" or typeof(was) ~= "number" or hp >= was then
			return -- first value, a heal or a reset
		end
		local at = where(x)
		if not at then
			return
		end
		local line = x:GetAttribute("Line")
		local hit = (if typeof(line) == "string" then HIT_BY_LINE[line] else nil) or HIT_BY_FOLDER[folderName] or "HitFlesh"
		FightSfx.Cue(hit, at, x)
		if finisherNow() then
			FightSfx.Cue("HitFinisher", at, x)
		end
		if folderName == "Dogs" then
			FightSfx.Cue("DogYelp", at, x)
		elseif line == "Deepling" then
			FightSfx.Cue("DeeplingSqueak", at, x)
		end
		if hp <= 0 and was > 0 then
			FightSfx.Cue(if folderName == "HoodBosses" or folderName == "Boss" then "BossSlam" else "EnemyPoof", at, x)
		end
	end)
	return true
end

-- Kind-specific moments on one enemy.
local function watchKind(x: Instance, folderName: string)
	if folderName == "Mutants" then
		x:GetAttributeChangedSignal("Strike"):Connect(function()
			local line = x:GetAttribute("Line")
			local cue = if typeof(line) == "string" then STRIKE_BY_LINE[line] else nil
			local at = where(x)
			if cue and at then
				FightSfx.Cue(cue, at, x)
			end
		end)
		x:GetAttributeChangedSignal("State"):Connect(function()
			local at = where(x)
			if at and x:GetAttribute("State") == "Tell" then
				FightSfx.Cue("TellWarn", at, x)
			end
		end)
	elseif folderName == "NightHunters" then
		x:GetAttributeChangedSignal("State"):Connect(function()
			local at = where(x)
			if at and x:GetAttribute("State") == "Tell" then
				FightSfx.Cue("TellWarn", at, x)
				FightSfx.Cue("GlowjawGrowl", at, x)
			end
		end)
		x:GetAttributeChangedSignal("Bite"):Connect(function()
			local at = where(x)
			if at then
				FightSfx.Cue("GlowjawBite", at, x)
			end
		end)
	elseif folderName == "Dogs" then
		local function bite()
			local at = where(x)
			if at then
				FightSfx.Cue("Bite", at, x, 1.1)
			end
		end
		x:GetAttributeChangedSignal("Bites"):Connect(bite)
		x:GetAttributeChangedSignal("AttackBites"):Connect(bite)
		x:GetAttributeChangedSignal("State"):Connect(function()
			local at = where(x)
			if at and x:GetAttribute("State") == "Growl" then
				FightSfx.Cue("TellWarn", at, x)
			end
		end)
	elseif folderName == "Iguanas" then
		x:GetAttributeChangedSignal("Nips"):Connect(function()
			local at = where(x)
			if at then
				FightSfx.Cue("Bite", at, x, 1.4)
			end
		end)
		x:GetAttributeChangedSignal("State"):Connect(function()
			local at = where(x)
			local state = x:GetAttribute("State")
			if at and state == "Hiss" then
				FightSfx.Cue("TellWarn", at, x)
			elseif at and state == "Flop" then -- iguanas have no health bar: a hit knocks them flopping
				FightSfx.Cue("HitFlesh", at, x, 1.2)
			end
		end)
	elseif folderName == "HoodBosses" then
		-- Big Sal: wakes up roaring, angry sting on his comeback, a ding + whoosh on each throw / spray (his animations).
		x:GetAttributeChangedSignal("State"):Connect(function()
			local at = where(x)
			local state = x:GetAttribute("State")
			if not at then
				return
			end
			if state == "Fight" then
				FightSfx.Cue("BossRoar", at, x, 1.15)
			elseif state == "Won" and nearBoss(at) then
				FightSfx.Cue("BossBeaten", nil, x)
			end
		end)
		x:GetAttributeChangedSignal("Phase"):Connect(function()
			local at = where(x)
			if at and x:GetAttribute("Phase") == 2 and nearBoss(at) then
				FightSfx.Cue("BossPhase", nil, x)
				FightSfx.Cue("BossRoar", at, x, 1.1)
			end
		end)
		task.spawn(function()
			local animator: Instance? = nil
			for _ = 1, 20 do -- the rig may be built a moment later
				animator = x:FindFirstChildWhichIsA("Animator", true)
				if animator or not x.Parent then
					break
				end
				task.wait(1)
			end
			if not animator or not animator:IsA("Animator") then
				return
			end
			local anim = animator :: Animator
			local anims = Config.HOOD_BOSS.Anims
			local attack: { [string]: boolean } = {
				["rbxassetid://" .. anims.Toss] = true,
				["rbxassetid://" .. anims.Spray] = true,
			}
			anim.AnimationPlayed:Connect(function(track: AnimationTrack)
				local id = track.Animation and track.Animation.AnimationId or ""
				local at = where(x)
				if attack[id] and at then
					FightSfx.Cue("TellWarn", at, x)
					task.delay(Config.HOOD_BOSS.Telegraph, function()
						local now = where(x)
						if now and x:GetAttribute("State") == "Fight" then
							FightSfx.Cue("SwingHeavy", now, x)
						end
					end)
				end
			end)
		end)
	end
end

local FOLDERS = { "Mutants", "Mimics", "Iguanas", "Dogs", "NightHunters", "HoodBosses" }
for _, name in FOLDERS do
	task.spawn(function()
		local folder = workspace:WaitForChild(name, math.huge)
		if not folder then
			return
		end
		local function add(x: Instance)
			-- Health / Line / Strike are set right after the model is parented: look a moment later.
			task.defer(function()
				if watchHealth(x, name) then
					watchKind(x, name)
				end
			end)
		end
		for _, x in folder:GetChildren() do
			add(x)
		end
		folder.ChildAdded:Connect(add)
	end)
end

-- Boss set pieces (BossService landmarks with BossName in workspace.SetPieces).
local function watchBoss(lm: Instance)
	if not lm:IsA("Model") or lm:GetAttribute("BossName") == nil then
		return
	end
	local landmark = lm :: Model
	if not watchHealth(landmark, "Boss") then
		return
	end
	local function at(): Vector3
		return landmark:GetPivot().Position
	end
	landmark:GetAttributeChangedSignal("AttackAt"):Connect(function()
		local kind = landmark:GetAttribute("Attack")
		FightSfx.Cue("TellWarn", at(), landmark)
		FightSfx.Cue("BossRoar", at(), landmark, 0.9 + math.random() * 0.25)
		local impact = if typeof(kind) == "string" then BOSS_IMPACT[kind] else nil
		if impact then
			task.delay(Config.BOSS_TELEGRAPH_SECONDS, function()
				if landmark.Parent and landmark:GetAttribute("BossState") == "Fight" then
					FightSfx.Cue(impact, at(), landmark)
				end
			end)
		end
	end)
	landmark:GetAttributeChangedSignal("Phase"):Connect(function()
		local p = landmark:GetAttribute("Phase")
		if typeof(p) == "number" and p >= 2 and nearBoss(at()) then
			FightSfx.Cue("BossPhase", nil, landmark)
			FightSfx.Cue("BossRoar", at(), landmark, 0.8)
		end
	end)
	landmark:GetAttributeChangedSignal("BossState"):Connect(function()
		local s = landmark:GetAttribute("BossState")
		-- "Intro" is set in the same frame the landmark appears, so a client only ever sees the change to "Fight"
		-- (after the intro cutscene): the boss wakes up roaring then.
		if s == "Fight" then
			FightSfx.Cue("BossRoar", at(), landmark)
		elseif s == "Won" and nearBoss(at()) then
			FightSfx.Cue("BossBeaten", nil, landmark)
		end
	end)
end
task.spawn(function()
	local setPieces = workspace:WaitForChild("SetPieces", math.huge)
	if not setPieces then
		return
	end
	for _, c in setPieces:GetChildren() do
		watchBoss(c)
	end
	setPieces.ChildAdded:Connect(function(c)
		task.defer(watchBoss, c)
	end)
end)

-- Weak spots open (boss fuses, Big Sal's valve): a bright chime, "hit it now!".
local function watchSpot(part: Instance, isNew: boolean?)
	if not part:IsA("BasePart") then
		return
	end
	if isNew and part:GetAttribute("Open") == true then -- tagged already open (Iggy's tongue tip): chime now
		FightSfx.Cue("WeakSpotOpen", part.Position, part)
	end
	part:GetAttributeChangedSignal("Open"):Connect(function()
		if part:GetAttribute("Open") == true then
			FightSfx.Cue("WeakSpotOpen", part.Position, part)
		end
	end)
end
for _, p in CollectionService:GetTagged("BossWeakSpot") do
	watchSpot(p)
end
CollectionService:GetInstanceAddedSignal("BossWeakSpot"):Connect(function(p: Instance)
	watchSpot(p, true)
end)
task.spawn(function()
	local hood = workspace:WaitForChild("HoodBosses", math.huge)
	if not hood then
		return
	end
	local function valveIn(m: Instance)
		local valve = m:WaitForChild("Valve", 10)
		if valve then
			watchSpot(valve)
		end
	end
	for _, m in hood:GetChildren() do
		task.spawn(valveIn, m)
	end
	hood.ChildAdded:Connect(valveIn)
end)

-- You: knocked down (a body thud under the "down" sting), and the dodge roll whoosh.
player:GetAttributeChangedSignal("Downed"):Connect(function()
	if player:GetAttribute("Downed") ~= nil then
		FightSfx.Cue("KnockDown", nil, player)
	end
end)
player:GetAttributeChangedSignal("Dodging"):Connect(function()
	if player:GetAttribute("Dodging") == true then
		FightSfx.Cue("Dodge", nil, player)
	end
end)
-- Crewmates' dodges, heard from where they are.
local function watchOther(p: Player)
	if p == player then
		return
	end
	p:GetAttributeChangedSignal("Dodging"):Connect(function()
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if p:GetAttribute("Dodging") == true and root and root:IsA("BasePart") then
			FightSfx.Cue("Dodge", root.Position, p)
		end
	end)
end
for _, p in Players:GetPlayers() do
	watchOther(p)
end
Players.PlayerAdded:Connect(watchOther)
