--!strict
-- Glowjaw, the night hunter (Config.NIGHT_HUNTER; story.md §4d). At night one comes to every raft somebody plays on,
-- picks a crewmate standing in the dark (outside every light circle, shared Light.luau) and follows them; it cannot
-- enter light (Light.PushOut). In reach its lure turns red for TellSeconds, then it bites (GearService.Hurt). Hit it
-- (Remotes.NightHunter "Hit") to take your weapon's Power off its health; at 0 it goes under for UnderSeconds and
-- the hitter gets a few coins. It leaves when day comes.
-- The server moves one invisible part per hunter in workspace.NightHunters (attributes RaftName, State =
-- "Hunt"|"Tell"|"Under", Health, MaxHealth, TargetId); NightHunter.client draws it.
-- Alive fight (2026-12-11, Config.BOSS_LIFE + NIGHT_HUNTER Lunge*/Splash*/Circle*): three attacks, each warned by a red
-- shape that fills up (a child part of the hunter, tag BossTell): Bite (circle round it, hits its target), Splash
-- (every SplashEvery-th, a wider circle, hits everyone in it), Lunge (from further out, a red strip, then it dashes).
-- After an attack State "Circle" (it circles you, lure wiggling). At 66 % / 33 % health State "Roar" (it thrashes, then
-- hunts faster); 3 hits in a row State "Stagger" (stunned). Attribute Move = the warned attack. Players in the light or
-- dodge-rolling (attribute Dodging) are never hurt.
-- Stronger every night (glowjaw-scale 2026-12-14, NIGHT_HUNTER.Scale): health, damage, speed and shorter pauses grow
-- with the crew's night (highest RunDay); more crew = a bit more health. It flees once at 35 % health. From night 20
-- a big tail Wave (red strip); from night 50 small helpers (parts named "Glowjaw" with attributes Helper, Scale).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Light = require(Shared:WaitForChild("Light"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local BossKit = require(((script.Parent :: Instance).Parent :: Instance):WaitForChild("BossKit")) -- alive fights (Config.BOSS_LIFE)
local ShotNow = require(((script.Parent :: Instance).Parent :: Instance):WaitForChild("ShotNow")) -- shooters (GunService)
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local CutsceneService = require(script.Parent:WaitForChild("CutsceneService")) :: any
local Cutscenes = require(Shared:WaitForChild("Cutscenes"))
-- Glowjaw's intro (Cutscenes "Glowjaw", a/boss-origins): each player sees it the first night they meet one this visit
local seenIntro: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local NightHunterService = {}

local H = Config.NIGHT_HUNTER
local L = Config.BOSS_LIFE
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local GROUND = math.max(SURFACE, Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2) + 0.15 -- where red warnings lie

-- An attack being warned about (alive fight 2026-12-11): Bite / Splash = a red circle round it, Lunge = a red strip.
type Attack = { kind: string, at: number, tell: number, part: BasePart, from: Vector3, dir: Vector3 }

type Hunter = {
	part: BasePart, raft: Model, health: number, target: Player?, lastBite: number, underUntil: number, returns: number,
	attack: Attack?, -- the warned attack (state "Tell")
	dash: { from: Vector3, to: Vector3, at: number }?, -- a lunge in progress
	lastLunge: number,
	n: number, -- attacks in reach so far (every SplashEvery-th is a tail splash)
	circleUntil: number, circleAngle: number, -- after an attack it circles you (the taunt)
	pauseUntil: number, pauseState: string, -- a roar (new stage) or a stagger (3 hits in a row): it stops
	stage: number,
	combo: BossKit.Combo,
	-- night scaling (NIGHT_HUNTER.Scale)
	night: number, maxHealth: number, dmgMult: number, speedMult: number, pauseMult: number,
	fled: boolean, -- already fled once this time round (next time it can be beaten)
	wasUnder: boolean, -- to bring its helpers up when it surfaces
	helpers: { Helper },
}

type Helper = { part: BasePart, health: number, lastBite: number, tellAt: number, tell: BasePart? }

local S = Config.NIGHT_HUNTER.Scale

local folder: Folder
local remote: RemoteEvent
local hunters: { [Model]: Hunter } = {}
local lastHit: { [Player]: number } = {}
local nightSince = 0
local rng = Random.new()

local function rootOf(p: Player): BasePart?
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Only crew out at sea: someone back on the Dock (InLobby) still has a raft but is safe there (brother A 2026-12-10,
-- phone: "monsters in lobby at night").
local function crewOf(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft and p:GetAttribute("InLobby") ~= true then
			table.insert(list, p)
		end
	end
	return list
end

-- The crewmate in the dark closest to where the hunter is (or anyone in the dark when it has no spot yet).
local function pickTarget(h: Hunter, circles: { Light.Circle }): Player?
	local best, bestD = nil, math.huge
	for _, p in crewOf(h.raft) do
		local root = rootOf(p)
		if root and not Light.IsLit(h.raft, root.Position, circles) then
			local d = (root.Position - h.part.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

local function setState(h: Hunter, state: string)
	if h.part:GetAttribute("State") ~= state then
		h.part:SetAttribute("State", state)
	end
end

-- Anti-clipping check: prevents Glowjaw from lunging or swimming through solid sandbar islands or terrain!
local function isSolidLand(pos: Vector3): boolean
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }
	rp.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(pos.X, SURFACE + 18, pos.Z), Vector3.new(0, -24, 0), rp)
	if hit and hit.Position.Y > SURFACE - 3.5 then
		return true
	end
	return false
end

local function steerAroundLand(fromPos: Vector3, wantPos: Vector3): Vector3
	if not isSolidLand(wantPos) then
		return wantPos
	end
	local delta = Vector3.new(wantPos.X - fromPos.X, 0, wantPos.Z - fromPos.Z)
	if delta.Magnitude < 0.05 then
		return fromPos
	end
	local step = delta.Magnitude
	local dir = delta.Unit
	-- Try orbiting left or right tangentially around the sandbar island
	for _, ang in { math.rad(55), math.rad(-55), math.rad(95), math.rad(-95) } do
		local c, s = math.cos(ang), math.sin(ang)
		local alt = Vector3.new(fromPos.X + (dir.X * c - dir.Z * s) * step, wantPos.Y, fromPos.Z + (dir.X * s + dir.Z * c) * step)
		if not isSolidLand(alt) then
			return alt
		end
	end
	return fromPos
end

local function spawnNear(h: Hunter, at: Vector3)
	local baseAngle = rng:NextNumber(0, math.pi * 2)
	for i = 0, 7 do
		local a = baseAngle + (i * math.pi * 0.25)
		local cand = Vector3.new(at.X + math.cos(a) * 45, SURFACE + 0.5, at.Z + math.sin(a) * 45)
		if not isSolidLand(cand) then
			h.part.CFrame = CFrame.new(cand)
			return
		end
	end
	h.part.CFrame = CFrame.new(at.X + math.cos(baseAngle) * 45, SURFACE + 0.5, at.Z + math.sin(baseAngle) * 45)
end

-- Night scaling (NIGHT_HUNTER.Scale): the crew's night (highest RunDay, 1..MaxNight) and crew size set its max health,
-- damage, speed and pauses. Called when it first comes and each time it is beaten (crew may have changed).
local function rescale(h: Hunter)
	local night = 1
	local crew = crewOf(h.raft)
	for _, p in crew do
		local d = p:GetAttribute("RunDay")
		if typeof(d) == "number" and d == d then
			night = math.max(night, d)
		end
	end
	night = math.clamp(math.floor(night), 1, S.MaxNight)
	local n = night - 1
	h.night = night
	h.maxHealth = H.Health * (1 + S.HealthPerNight * n) * (1 + S.CrewHealth * math.max(0, #crew - 1))
	h.dmgMult = math.min(S.DamageMaxMult, 1 + S.DamagePerNight * n)
	h.speedMult = math.min(S.SpeedMaxMult, 1 + S.FasterPerNight * n)
	h.pauseMult = math.max(S.PauseMinMult, 1 - S.PausePerNight * n)
	h.health = h.maxHealth
	h.part:SetAttribute("MaxHealth", h.maxHealth)
	h.part:SetAttribute("Health", h.health)
	h.part:SetAttribute("Night", night)
end

local function make(raft: Model): Hunter
	local p = Instance.new("Part")
	p.Name = "Glowjaw"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.Transparency = 1
	p.Size = Vector3.new(4, 3, 10)
	p:SetAttribute("RaftName", raft.Name)
	p:SetAttribute("Health", H.Health)
	p:SetAttribute("MaxHealth", H.Health)
	p:SetAttribute("State", "Under")
	p:SetAttribute("Submerged", true)
	-- Subtle underwater bubble/ripple wake cues while stalking beneath the surface
	local wake = Instance.new("ParticleEmitter")
	wake.Name = "SubmergeWake"
	wake.Color = ColorSequence.new(Color3.fromRGB(190, 240, 255), Color3.fromRGB(110, 210, 240))
	wake.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.05) })
	wake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	wake.Lifetime = NumberRange.new(0.8, 1.5)
	wake.Rate = 12
	wake.Speed = NumberRange.new(0.8, 2.2)
	wake.EmissionDirection = Enum.NormalId.Top
	wake.Enabled = false
	wake.Parent = p
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = folder
	local h: Hunter = { part = p, raft = raft, health = H.Health, target = nil, lastBite = 0, underUntil = 0, returns = 0,
		lastLunge = 0, n = 0, circleUntil = 0, circleAngle = 0, pauseUntil = 0, pauseState = "Hunt", stage = 1, combo = BossKit.Combo(),
		night = 1, maxHealth = H.Health, dmgMult = 1, speedMult = 1, pauseMult = 1, fled = false, wasUnder = true, helpers = {} }
	rescale(h)
	hunters[raft] = h
	local watchers = {}
	for _, pl in crewOf(raft) do
		if not seenIntro[pl] and pl:GetAttribute("InCutscene") == nil then
			seenIntro[pl] = true
			table.insert(watchers, pl)
		end
	end
	if #watchers > 0 and Cutscenes.Length("Glowjaw") > 0 then
		local pv = raft:GetPivot().Position
		CutsceneService.Play(watchers, "Glowjaw", CFrame.new(pv.X, SURFACE, pv.Z))
		h.underUntil = os.clock() + Cutscenes.Length("Glowjaw") + 1 -- stays under while they watch
	end
	return h
end

-- Helpers (night HelperNight+): small glowing Glowjaws that come up with it and only bite. -----------------------
local function clearHelpers(h: Hunter)
	for _, hp in h.helpers do
		hp.part:Destroy()
	end
	table.clear(h.helpers)
end

local function spawnHelpers(h: Hunter)
	clearHelpers(h)
	local count = if h.night >= S.TwoHelpersNight then 2 elseif h.night >= S.HelperNight then 1 else 0
	for i = 1, count do
		local p = Instance.new("Part")
		p.Name = "Glowjaw" -- same name: guns (ShotNow) and the client treat it as a Glowjaw; Scale makes it small
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, true
		p.Transparency = 1
		p.Size = Vector3.new(2, 1.5, 4)
		local hp = h.maxHealth * S.HelperHealth
		p:SetAttribute("RaftName", h.raft.Name)
		p:SetAttribute("Helper", true)
		p:SetAttribute("Scale", S.HelperScale)
		p:SetAttribute("Health", hp)
		p:SetAttribute("MaxHealth", hp)
		p:SetAttribute("State", "Hunt")
		local a = rng:NextNumber(0, math.pi * 2)
		local at = h.part.Position + Vector3.new(math.cos(a) * 8, 0, math.sin(a) * 8)
		p.CFrame = CFrame.new(at.X, SURFACE + 0.4, at.Z)
		p.Parent = folder
		table.insert(h.helpers, { part = p, health = hp, lastBite = os.clock() + i, tellAt = 0, tell = nil })
	end
end

local function helperCancel(hp: Helper)
	if hp.tell then
		hp.tell:Destroy()
		hp.tell = nil
	end
end

-- Each helper swims at the hunted crewmate (never into light or onto floors); in reach: a red circle, then a bite.
local function stepHelpers(h: Hunter, dt: number, now: number, circles: { Light.Circle }, target: Player?, root: BasePart?)
	for _, hp in h.helpers do
		local part = hp.part
		part:SetAttribute("TargetId", if target then target.UserId else 0)
		if hp.tell then
			part:SetAttribute("State", "Tell")
			if now - hp.tellAt >= S.HelperTell then
				local from = (hp.tell :: BasePart).Position
				helperCancel(hp)
				hp.lastBite = now
				part:SetAttribute("Bite", now)
				local hum = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
				if root and hum and Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z).Magnitude <= S.HelperReach + 1
					and math.abs(root.Position.Y - GROUND) < 10 and not Light.IsLit(h.raft, root.Position, circles) and BossKit.CanHurt(hum) then
					GearService.Hurt(hum, S.HelperDamage * h.dmgMult)
				end
			end
			continue
		end
		if not root then
			part:SetAttribute("State", "Wait")
			continue
		end
		part:SetAttribute("State", "Hunt")
		local here = part.Position
		local flat = Vector3.new(root.Position.X - here.X, 0, root.Position.Z - here.Z)
		local dist = flat.Magnitude
		if dist <= S.HelperReach and now - hp.lastBite >= S.HelperCooldown * h.pauseMult then
			local t = Instance.new("Part")
			t.Name = "GlowjawTell"
			t.Anchored, t.CanCollide, t.CanTouch, t.CanQuery, t.CastShadow = true, false, false, false, false
			t.Material = Enum.Material.Neon
			t.Color = Color3.fromRGB(255, 40, 30)
			t.Transparency = 0.45
			t.Shape = Enum.PartType.Cylinder
			t.Size = Vector3.new(0.2, (S.HelperReach + 1) * 2, (S.HelperReach + 1) * 2)
			t.CFrame = CFrame.new(here.X, GROUND, here.Z) * CFrame.Angles(0, 0, math.pi / 2)
			BossKit.Tell(t, S.HelperTell)
			t.Parent = part
			hp.tell = t
			hp.tellAt = now
			part:SetAttribute("Move", "Bite")
			continue
		end
		local stopAt = S.HelperReach - 1.5
		local move = if dist > stopAt and dist > 0.05 then flat.Unit * math.min(dist - stopAt, S.HelperSpeed * h.speedMult * dt) else Vector3.zero
		local nextPos = Vector3.new(here.X + move.X, SURFACE + 0.4, here.Z + move.Z)
		local pushed = Light.PushOut(h.raft, nextPos, 1, circles)
		if pushed then
			nextPos = Vector3.new(pushed.X, nextPos.Y, pushed.Z)
		end
		nextPos = Light.OffFloors(h.raft, nextPos, 1)
		local lookTarget = Vector3.new(root.Position.X, nextPos.Y, root.Position.Z)
		part.CFrame = if (lookTarget - nextPos).Magnitude > 0.1 then CFrame.lookAt(nextPos, lookTarget)
			else CFrame.new(nextPos) * part.CFrame.Rotation
	end
end

local function remove(raft: Model)
	local h = hunters[raft]
	if h then
		clearHelpers(h)
		h.part:Destroy()
		hunters[raft] = nil
	end
end

-- Attacks (alive fight 2026-12-11) -------------------------------------------------------------------------------
-- The red warning lies under its part (a child of the hunter part, so NightHunter.client never takes it for a hunter).
local function cancelAttack(h: Hunter)
	local a = h.attack
	if a then
		h.attack = nil
		a.part:Destroy()
	end
end

local function startAttack(h: Hunter, kind: string, goal: Vector3)
	BossKit.ComboReset(h.combo)
	local here = Vector3.new(h.part.Position.X, GROUND, h.part.Position.Z)
	local dir = Vector3.new(goal.X - here.X, 0, goal.Z - here.Z)
	dir = if dir.Magnitude > 0.1 then dir.Unit else h.part.CFrame.LookVector
	local p = Instance.new("Part")
	p.Name = "GlowjawTell"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 40, 30)
	p.Transparency = 0.45
	local tell: number
	if kind == "Lunge" then
		tell = H.LungeTell
		p.Size = Vector3.new(H.LungeWidth, 0.2, H.LungeLength)
		p.CFrame = CFrame.lookAt(here + dir * (H.LungeLength / 2), here + dir * H.LungeLength)
	elseif kind == "Wave" then -- the big tail wave (night WaveNight+): a wide red strip toward you
		tell = S.WaveTell
		p.Size = Vector3.new(S.WaveWidth, 0.2, S.WaveLength)
		p.CFrame = CFrame.lookAt(here + dir * (S.WaveLength / 2), here + dir * S.WaveLength)
	else
		local r = if kind == "Splash" then H.SplashRadius else H.Reach + 2
		tell = if kind == "Splash" then H.SplashTell else H.TellSeconds
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.2, r * 2, r * 2)
		p.CFrame = CFrame.new(here) * CFrame.Angles(0, 0, math.pi / 2)
	end
	tell = BossKit.Tell(p, tell)
	p.Parent = h.part
	h.attack = { kind = kind, at = os.clock(), tell = tell, part = p, from = here, dir = dir }
	h.part:SetAttribute("Move", kind)
end

-- The warned attack lands. Only crew in the dark (not lit) and not dodge-rolling are hurt.
local function land(h: Hunter, a: Attack, circles: { Light.Circle })
	cancelAttack(h)
	local now = os.clock()
	h.lastBite = now
	h.part:SetAttribute("Bite", now) -- the snap / splash / lunge look (NightHunter.client)
	local function hits(pos: Vector3): boolean
		local rel = Vector3.new(pos.X - a.from.X, 0, pos.Z - a.from.Z)
		if a.kind == "Lunge" then
			local along = rel:Dot(a.dir)
			local side = (rel - a.dir * along).Magnitude
			return along >= -2 and along <= H.LungeLength + 1 and side <= H.LungeWidth / 2 + 1
		elseif a.kind == "Wave" then
			local along = rel:Dot(a.dir)
			local side = (rel - a.dir * along).Magnitude
			return along >= -2 and along <= S.WaveLength + 1 and side <= S.WaveWidth / 2 + 1
		elseif a.kind == "Splash" then
			return rel.Magnitude <= H.SplashRadius
		end
		return rel.Magnitude <= H.Reach + 2
	end
	local damage = (if a.kind == "Lunge" then H.LungeDamage elseif a.kind == "Splash" then H.SplashDamage
		elseif a.kind == "Wave" then S.WaveDamage else H.Damage) * h.dmgMult -- stronger each night (Scale)
	local victims: { Player } = {}
	if a.kind ~= "Bite" then
		victims = crewOf(h.raft)
	elseif h.target then
		victims = { h.target :: Player }
	end
	for _, p in victims do
		local root = rootOf(p)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if root and hum and hits(root.Position) and math.abs(root.Position.Y - GROUND) < 10
			and not Light.IsLit(h.raft, root.Position, circles) and BossKit.CanHurt(hum) then
			GearService.Hurt(hum, damage)
		end
	end
	if a.kind == "Lunge" then
		h.dash = { from = h.part.Position, to = h.part.Position + a.dir * H.LungeLength, at = now }
	else
		h.circleUntil = now + H.CircleSeconds * h.pauseMult
		local tr = if h.target then rootOf(h.target) else nil
		if tr then -- start circling from where it is now, round the crewmate it hunts
			h.circleAngle = math.atan2(h.part.Position.Z - tr.Position.Z, h.part.Position.X - tr.Position.X)
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	for raft, h in hunters do
		if not raft.Parent then
			remove(raft)
			continue
		end
		-- A burning flare close by (Flare Gun, GunService): it dives away for a while.
		local flares = workspace:FindFirstChild("Flares")
		if flares and now >= h.underUntil and h.part.Position.Y > SURFACE - 10 then
			for _, f in flares:GetChildren() do
				local scare = f:GetAttribute("Scare") -- the raft Flare Launcher scares from further (DECK_DEFENSE)
				if f:IsA("BasePart") and (f.Position - h.part.Position).Magnitude <= (if typeof(scare) == "number" then scare else Config.GUNS.ScareRadius) then
					h.underUntil = now + Config.GUNS.ScareSeconds
					h.target = nil
					break
				end
			end
		end
		if now < h.underUntil then
			cancelAttack(h)
			h.dash = nil
			if #h.helpers > 0 then
				clearHelpers(h)
			end
			h.wasUnder = true
			setState(h, "Under")
			h.part:SetAttribute("Submerged", true)
			local wake = h.part:FindFirstChild("SubmergeWake")
			if wake and wake:IsA("ParticleEmitter") then
				wake.Enabled = false
			end
			h.part.CFrame = CFrame.new(h.part.Position.X, SURFACE - 30, h.part.Position.Z)
			continue
		end
		if h.wasUnder then -- it just came up: its helpers come with it (night HelperNight+)
			h.wasUnder = false
			spawnHelpers(h)
		end
		local circles = Light.Circles(raft)
		local target = h.target
		local root = target and rootOf(target)
		if not root or RaftService.GetPlayRaft(target :: Player) ~= raft or (target :: Player):GetAttribute("InLobby") == true
			or Light.IsLit(raft, root.Position, circles) then
			-- Lost them (back in the light, gone, dead): find someone else in the dark.
			target = pickTarget(h, circles)
			root = target and rootOf(target)
			h.target = target
			cancelAttack(h)
			h.dash = nil
			if root and h.part.Position.Y < SURFACE - 10 then
				spawnNear(h, root.Position)
			end
		end
		h.part:SetAttribute("TargetId", if target then target.UserId else 0)
		if #h.helpers > 0 then
			stepHelpers(h, dt, now, circles, target, root)
		end
		-- A roar (new stage) or a stagger (3 hits in a row): it stops and thrashes; no attack, no move.
		if now < h.pauseUntil then
			setState(h, h.pauseState)
			continue
		end
		if not root then
			-- Nobody in the dark: glide quietly underwater out at sea, lure glowing beneath the surface.
			cancelAttack(h)
			setState(h, "Wait")
			h.part:SetAttribute("Submerged", true)
			local wake = h.part:FindFirstChild("SubmergeWake")
			if wake and wake:IsA("ParticleEmitter") then
				wake.Enabled = true
			end
			local waitY = SURFACE - 5.8 + math.sin(now * 1.6) * 0.7
			local p0 = h.part.Position
			local nextWaitY = p0.Y + (waitY - p0.Y) * math.min(1, dt * 3.0)
			h.part.CFrame = CFrame.new(p0.X, nextWaitY, p0.Z) * h.part.CFrame.Rotation
			continue
		end
		local here = h.part.Position
		local goal = root.Position
		local flat = Vector3.new(goal.X - here.X, 0, goal.Z - here.Z)
		local dist = flat.Magnitude
		local attack = h.attack
		if attack then
			-- The warning (lure red, the red shape filling up): hold still, then it lands.
			setState(h, "Tell")
			if now - attack.at >= attack.tell then
				land(h, attack, circles)
			end
			continue
		end
		local dash = h.dash
		if dash then
			-- The lunge: fast swim along the strip, never into light, onto raft floors, or clipping through solid sandbar islands!
			local k = math.clamp((now - dash.at) / H.LungeSeconds, 0, 1)
			local want = dash.from:Lerp(dash.to, k * k)
			if isSolidLand(want) then
				-- Deflect cleanly into circling orbit around the sandbar instead of clipping into terrain
				h.dash = nil
				h.circleUntil = now + H.CircleSeconds * h.pauseMult
				continue
			end
			local nextPos = Light.OffFloors(raft, Light.PushOut(raft, want, 1, circles) or want, 1.5)
			local dashDir = dash.to - dash.from
			local lookDir = if dashDir.Magnitude > 0.05 then dashDir.Unit else h.part.CFrame.LookVector
			h.part.CFrame = CFrame.lookAt(nextPos, nextPos + lookDir)
			if k >= 1 then
				h.dash = nil
				h.circleUntil = now + H.CircleSeconds * h.pauseMult
			end
			continue
		end
		local speed = H.Speed * h.speedMult * (1 + h.returns * H.AngrierPerReturn) / BossKit.Speed(h.stage)
		local wantPos: Vector3
		if now < h.circleUntil then
			-- The taunt: it circles you just out of reach, lure wiggling (NightHunter.client), then comes in again.
			setState(h, "Circle")
			h.circleAngle += H.CircleSpeed * dt
			wantPos = goal + Vector3.new(math.cos(h.circleAngle), 0, math.sin(h.circleAngle)) * H.CircleRadius
		else
			setState(h, "Hunt")
			local cool = H.BiteCooldown * BossKit.Speed(h.stage) * h.pauseMult
			if now - h.lastBite >= cool then
				if (goal - here).Magnitude <= H.Reach then
					h.n += 1
					local kind = if h.night >= S.WaveNight and h.n % S.WaveEvery == 0 then "Wave"
						elseif h.n % H.SplashEvery == 0 then "Splash" else "Bite"
					startAttack(h, kind, goal)
					continue
				elseif dist <= H.LungeRange and dist > H.Reach + 2 and now - h.lastLunge >= H.LungeCooldown * h.pauseMult then
					h.lastLunge = now
					startAttack(h, "Lunge", goal)
					continue
				end
			end
			wantPos = goal
		end
		local toWant = Vector3.new(wantPos.X - here.X, 0, wantPos.Z - here.Z)
		local stopAt = if now < h.circleUntil then 0 else H.Reach - 2 -- stops at biting distance, never on top of you
		local rawMove = if toWant.Magnitude > stopAt and toWant.Magnitude > 0.05
			then toWant.Unit * math.min(toWant.Magnitude - stopAt, speed * dt)
			else Vector3.zero
		local steered = steerAroundLand(here, here + rawMove)
		local move = Vector3.new(steered.X - here.X, 0, steered.Z - here.Z)
		-- Nighttime sea monster genuinely submerges deep underwater between strikes (full 26-stud body below waterline),
		-- dives down to track underwater swimmers, and breaches upward only when closing in to strike!
		local targetDeep = goal.Y < SURFACE - 2.5
		local stalkingUnder = targetDeep or (now < h.circleUntil) or (dist > H.Reach + 4 and h.attack == nil and h.dash == nil)
		h.part:SetAttribute("Submerged", stalkingUnder)
		local wake = h.part:FindFirstChild("SubmergeWake")
		if wake and wake:IsA("ParticleEmitter") then
			wake.Enabled = stalkingUnder
		end
		local y = if targetDeep
			then math.clamp(goal.Y, SURFACE - 24, SURFACE - 3.2)
			elseif stalkingUnder then (SURFACE - 6.5 + math.sin(now * 2.2) * 1.1)
			else (SURFACE - 0.15)
		local nextPos = Vector3.new(here.X + move.X, here.Y + (y - here.Y) * math.min(1, dt * 4.2), here.Z + move.Z)
		-- It cannot come into the light: stop at the edge.
		local pushed = Light.PushOut(raft, nextPos, 1, circles)
		if pushed then
			nextPos = Vector3.new(pushed.X, nextPos.Y, pushed.Z)
		end
		nextPos = Light.OffFloors(raft, nextPos, 1.5)
		local lookTarget = Vector3.new(goal.X, nextPos.Y, goal.Z)
		local face = if (lookTarget - nextPos).Magnitude > 0.1 then lookTarget else nextPos + h.part.CFrame.LookVector
		h.part.CFrame = CFrame.lookAt(nextPos, face)
	end
end

local function keepUp()
	local night = workspace:GetAttribute("IsNight") == true
	if not night or not H.Enabled then
		nightSince = 0
		for raft in hunters do
			remove(raft)
		end
		return
	end
	if nightSince == 0 then
		nightSince = os.clock()
	end
	if os.clock() - nightSince < H.StartDelay then
		return
	end
	local seen = {}
	for _, p in Players:GetPlayers() do
		local raft = RaftService.GetPlayRaft(p)
		if raft and raft.Parent and p:GetAttribute("InLobby") ~= true and (hunters[raft] or RaftService.GraceLeft(raft) <= 0) then
			seen[raft] = true
			if not hunters[raft] then
				make(raft)
			end
		end
	end
	for raft in hunters do
		if not seen[raft] then
			remove(raft)
		end
	end
end

local function onRequest(player: Player, action: any, target: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action ~= "Hit" or typeof(target) ~= "Instance" then
		return
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	if not gun and now - (lastHit[player] or 0) < H.HitCooldown then
		return
	end
	if not gun then
		lastHit[player] = now
	end
	local raft = RaftService.GetPlayRaft(player)
	local h = raft and hunters[raft]
	local root = rootOf(player)
	if not h or not root or now < h.underUntil then
		return
	end
	if h.part ~= target then
		-- one of its small helpers (night HelperNight+)?
		for i, hp in h.helpers do
			if hp.part == target then
				if not gun and (root.Position - hp.part.Position).Magnitude > H.HitRange then
					remote:FireClient(player, "Hit", false, "too far")
					return
				end
				local hdmg = GearService.WeaponOf(player).Power * GearService.FoeMult(player, "Glowjaw") * CombatFeelService.CountHit(player)
				if gun then
					HitMarkerService.Show(player, (HitMarkerService.Contact(player, hp.part)), if hdmg > 0 then math.max(1, math.floor(hdmg + 0.5)) else 0)
				end
				hp.health -= hdmg
				CombatFeelService.Landed(player, hp.part.Position)
				helperCancel(hp)
				hp.part:SetAttribute("Health", math.max(0, hp.health))
				if hp.health <= 0 then
					hp.part:Destroy()
					table.remove(h.helpers, i)
					InventoryService.Add(player, "Coins", S.HelperCoins)
					remote:FireClient(player, "Hit", true, "under")
				else
					remote:FireClient(player, "Hit", true, "hit")
				end
				return
			end
		end
		return
	end
	if not gun and (root.Position - h.part.Position).Magnitude > H.HitRange then
		remote:FireClient(player, "Hit", false, "too far")
		return
	end
	local dmg = GearService.WeaponOf(player).Power * GearService.FoeMult(player, "Glowjaw") * CombatFeelService.CountHit(player)
	if gun then
		HitMarkerService.Show(player, (HitMarkerService.Contact(player, h.part)), if dmg > 0 then math.max(1, math.floor(dmg + 0.5)) else 0)
		if gun.Flare then
			dmg = h.health -- a flare in the face: it dives away at once (Config.GUNS)
		end
	end
	h.health -= dmg
	CombatFeelService.Landed(player, h.part.Position) -- hit-stop + spark on your screen
	cancelAttack(h) -- a hit stops a bite (or a splash / lunge being warned)
	h.part:SetAttribute("Health", math.max(0, h.health))
	if h.health > 0 then
		local stage = BossKit.StageOf(h.health / h.maxHealth)
		if stage > h.stage then
			-- New stage (66 % / 33 %): it thrashes and roars, then hunts faster.
			h.stage = stage
			h.pauseUntil = now + L.RoarSeconds
			h.pauseState = "Roar"
			h.dash = nil
		elseif BossKit.ComboHit(h.combo) then
			-- 3 hits in a row: stunned (belly up), free hits until it shakes it off.
			h.pauseUntil = now + L.Combo.StaggerSeconds
			h.pauseState = "Stagger"
			h.dash = nil
		end
	end
	if not h.fled and h.health <= h.maxHealth * S.RetreatAt then
		-- Hurt badly the first time: it flees (dives away), heals a bit and comes back later (NIGHT_HUNTER.Scale).
		h.fled = true
		h.underUntil = now + S.RetreatSeconds
		h.health = math.min(h.maxHealth, math.max(0, h.health) + h.maxHealth * S.RetreatHeal)
		h.pauseUntil = 0
		BossKit.ComboReset(h.combo)
		h.part:SetAttribute("Health", h.health)
		h.target = nil
		InventoryService.Add(player, "Coins", S.RetreatCoins)
		remote:FireClient(player, "Hit", true, "under")
	elseif h.health <= 0 then
		h.underUntil = now + H.UnderSeconds
		h.returns += 1
		h.stage = 1
		h.pauseUntil = 0
		h.fled = false
		BossKit.ComboReset(h.combo)
		rescale(h) -- back to full (crew size may have changed)
		h.target = nil
		InventoryService.Add(player, "Coins", H.Coins)
		remote:FireClient(player, "Hit", true, "under")
	else
		remote:FireClient(player, "Hit", true, "hit")
	end
end

function NightHunterService.Init()
	folder = Instance.new("Folder")
	folder.Name = "NightHunters"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "NightHunter"
	remote.Parent = remotes
	-- Shooters (GunService): a shot that hits Glowjaw lands like a swing (a flare sends it under at once).
	ShotNow.Register("Glowjaw", function(inst: Instance): Instance?
		return if inst:IsA("BasePart") and inst.Name == "Glowjaw" and inst.Parent == folder then inst else nil
	end, function(player: Player, target: Instance, _at: Vector3)
		onRequest(player, "Hit", target)
	end)
end

function NightHunterService.Start()
	remote.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			step(acc)
			acc = 0
		end
	end)
	while true do
		task.wait(1)
		keepUp()
	end
end

return NightHunterService
