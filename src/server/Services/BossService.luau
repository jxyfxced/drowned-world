--!strict
-- Landmark bosses (story.md §4). Each boss is a `Landmark` template (MapService) with a BossId and a row in
-- Config.BOSSES (name, health, attack patterns, reward, win cutscene).
--   * Iggy Rex (BossId "Iggy", the water tower; story.md "Day 100 boss"): comes on day 100 (SaveService.HarborReached);
--     beating him wins the run (SaveService listens to BossBeaten). Config.BOSS_DAY100.
--   * The Scoreboard (BossId "Boss1", the stadium): the mid-game boss, comes on day BOSS_MIDGAME.Day.
-- The landmark drifts in around the crew raft, the boss intro cutscene (id = BossId) plays for the crew, then the
-- boss runs its attack pattern (Config.BOSSES[id].Patterns, one per phase). One fight per raft: only players whose
-- play raft is that raft take part (other crews can't join or steal it).
--
-- Iggy Rex's attacks (Config.IGGY; he only goes for players, never the raft):
--   TailSweep  - a red strip across the raft, the tail whips along it low: jump it. Then he lays his chin on the raft
--                edge and his throat flap glows (the weak spot, one of 3 = one per phase) for IGGY.PuffSeconds.
--   ClawSnap   - a red strip from his side of the raft toward one player, the crab claw snaps along it.
--   TongueGrab - a red circle follows one player; the tongue shoots out. Caught: you're held at the tongue tip
--                (hit it IGGY.TongueHits times, you or your crew, to get free) or spat into the sea.
--   TowerShake - (phase 2+) coconuts fall on red circles and little iguanas climb onto the raft.
-- Phase 3 he turns red (a Highlight) and attacks faster (IGGY.AngrySpeed). Beaten: he shrinks back down (Rex is a
-- man again, in the win cutscene).
--
-- Act I attacks (every one shows a red telegraph for BOSS_TELEGRAPH_SECONDS first):
--   Sweep    - a red circle follows one player, stops, then the floodlight beam hits it.
--   Slam     - a light-pole arm falls across the raft along a red strip: damages players under it (raft pieces only
--              if Config.BOSS_HITS_RAFT: bosses don't raid).
--              The arm then stays in the deck BOSS1_STUCK_SECONDS with its fuse box open (the weak spot).
--   Halftime - 2–3 night mimics come out of the water at the BossSpawn parts (MimicService.SpawnAt).
--   Wave     - (phase 2+) a red circle fills in the middle of the deck, then a water ring spreads out: jump it.
-- Alive fights (2026-12-11, Config.BOSS_LIFE, server/BossKit.luau): every red warning fills up (BossLife.client); a new
-- phase = a roar beat (landmark Mood "Roar", no attack for RoarSeconds) then shorter gaps (PhaseSpeed); between attacks
-- a taunt (Mood "Taunt"); 3 hits in a row on the open spot = Mood "Stagger" + the spot stays open ExtraOpen s longer.
-- Nobody whose attribute Dodging is true (the dodge roll) is ever hurt or grabbed.
-- Win: every fuse box broken. Lose: nobody in the fight is alive; the boss sinks, players respawn at
-- BOSS_WAKE_HEALTH and the boss comes back after BOSS_RETRY_SECONDS.
--
-- Replicated state:
--   raft attribute BossFight = BossId while a fight runs (raids skip it: Config.BOSS_RAID_SAFE)
--   landmark clone (workspace.SetPieces): attributes BossName, BossId, BossState ("Intro"|"Fight"|"Won"|"Lost"),
--     FusesLeft, FusesTotal, RaftName
--   each weak spot part: attributes Open (bool), Broken (bool), Health, MaxHealth
-- Client requests: Remotes.BossRequest:FireServer("Hit", weakSpotPart)
--   server checks: in that raft's fight, alive, cooldown, the part is a weak spot of that fight, open, not broken,
--   within BOSS_HIT_RANGE. Reply: BossRequest:FireClient(player, "Hit", ok, reason)  reason: "hit"|"broken"|why not.
--   Server -> crew: BossRequest:FireClient(player, "End", bossId, won)
--
-- Server API:
--   BossService.StartFight(raft, bossId): boolean -- starts that boss at a raft (false if none / running);
--                                                    a number = that Act's first landmark (old way)
--   BossService.IsInFight(raft): boolean
--   BossService.BossBeaten: RBXScriptSignal       -- (raft, act, players, bossId)
-- TODO(brother): boss sounds (beam hum, slam crash, fuse pop), real floodlight beam effect; see docs/art-needed.md.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Cutscenes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cutscenes"))
local Services = script.Parent
local CutsceneService = require(Services:WaitForChild("CutsceneService"))
local HitMarkerService = require(Services:WaitForChild("HitMarkerService"))
local GearService = require(Services:WaitForChild("GearService"))
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow")) -- shooters (GunService)
local BossVoiceService = require(Services:WaitForChild("BossVoiceService"))
local BossVoices = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BossVoices"))
local InventoryService = require(Services:WaitForChild("InventoryService"))
local MapService = require(Services:WaitForChild("MapService"))
local MimicService = require(Services:WaitForChild("MimicService"))
local RaftService = require(Services:WaitForChild("RaftService"))
local SaveService = require(Services:WaitForChild("SaveService"))
local ShipsLogService = require(Services:WaitForChild("ShipsLogService"))
local BossKit = require((Services.Parent :: Instance):WaitForChild("BossKit")) -- alive fights: tells, moods, combos (Config.BOSS_LIFE)

type Fuse = {
	part: BasePart,
	arm: Model?,
	glow: BasePart?,
	index: number,
	health: number,
	maxHealth: number,
	open: boolean,
	broken: boolean,
}

type Fight = {
	raft: Model,
	act: number,
	bossId: string,
	landmark: Model,
	anchor: BasePart,
	fuses: { Fuse },
	saidLow: boolean?,
	glitch: number?, -- "6 7" egg: bumps each spin so an older spin stops
	adds: { Model },
	state: string,
	telegraphs: { BasePart },
	def: any, -- Config.BOSSES[bossId]
	phase: number, -- 1 + weak spots broken
	stars: number, -- 1 = first fight; 2-3 = a rematch (Config.BOSS_CALL.Stars), harder and more loot
	body: Model?, -- the boss's moving body (Config.BOSSES[id].Body), moved by the server
	bodyHome: CFrame?, -- the body's fight spot, relative to the anchor
	tongue: { tip: BasePart, line: BasePart, target: Player?, root: BasePart?, hits: number }?,
	combo: BossKit.Combo, -- hits in a row on the open weak spot (3 = a big stagger)
	bonus: number, -- extra seconds the open weak spot stays open (a stagger adds BOSS_LIFE.Combo.ExtraOpen)
	pauseUntil: number, -- os.clock(): no new attack before this (a roar or a stagger)
}

local BossService = {}

local beatenEvent = Instance.new("BindableEvent")
BossService.BossBeaten = beatenEvent.Event

local requestEvent: RemoteEvent
local fights: { [Model]: Fight } = {}
local activeFighters: { [Fight]: { [Player]: boolean } } = {}
local helpersJoin: (Fight) -> () -- Coach Dale's throws (below onRequest)
local retryAt: { [Model]: number } = {}
local lastHit: { [Player]: number } = {}
local wakeHalf: { [Player]: number } = {} -- player -> os.clock() until which a respawn comes back at half health

local TELEGRAPH_COLOR = Color3.fromRGB(255, 40, 30)
local GLOW_ON = Color3.fromRGB(255, 230, 90)
local GLOW_OFF = Color3.fromRGB(60, 50, 30)

-- Helpers -------------------------------------------------------------------

local function coreOf(raft: Model): Vector3
	return Vector3.new(
		(raft:GetAttribute("OriginX") :: number?) or 0,
		Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2,
		(raft:GetAttribute("OriginZ") :: number?) or 0
	)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function aliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end

-- Players whose play raft is this raft (the crew), in the server.
local function crewOn(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			table.insert(list, p)
		end
	end
	return list
end

-- Crew players who are alive and near the raft: the ones actually fighting.
local function fighters(fight: Fight): { Player }
	local core = coreOf(fight.raft)
	local list = {}
	for _, p in crewOn(fight.raft) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(core)).Magnitude <= Config.BOSS_LEASH then
			table.insert(list, p)
		end
	end
	return list
end

local function clearFighters(fight: Fight)
	local set = activeFighters[fight]
	if not set then
		return
	end
	local raftName = fight.raft.Name
	for p in set do
		if p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
			p:SetAttribute("ActiveBossRaft", nil)
		end
	end
	activeFighters[fight] = nil
end

local function syncFighters(fight: Fight)
	if fight.state ~= "Fight" then
		clearFighters(fight)
		return
	end
	local raftName = fight.raft.Name
	local current: { [Player]: boolean } = {}
	for _, p in fighters(fight) do
		current[p] = true
		if p:GetAttribute("ActiveBossRaft") ~= raftName then
			p:SetAttribute("ActiveBossRaft", raftName)
		end
	end
	local prev = activeFighters[fight]
	if prev then
		for p in prev do
			if not current[p] and p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
				p:SetAttribute("ActiveBossRaft", nil)
			end
		end
	end
	activeFighters[fight] = current
end

local function running(fight: Fight): boolean
	return fights[fight.raft] == fight and fight.state == "Fight" and fight.raft.Parent ~= nil
end

-- tell = seconds until the attack lands: the red warning fills up over that time (BossKit.Tell, BossLife.client).
local function makeTelegraph(fight: Fight, size: Vector3, cframe: CFrame, shape: Enum.PartType, tell: number?): BasePart
	local part = Instance.new("Part")
	if tell then
		BossKit.Tell(part, tell)
	end
	part.Name = "BossTelegraph"
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = TELEGRAPH_COLOR
	part.Transparency = 0.45
	part:SetAttribute("RaftName", fight.raft.Name)
	part.Parent = fight.landmark
	table.insert(fight.telegraphs, part)
	return part
end

local function removeTelegraph(fight: Fight, part: BasePart)
	local i = table.find(fight.telegraphs, part)
	if i then
		table.remove(fight.telegraphs, i)
	end
	part:Destroy()
end

local function circleCFrame(at: Vector3): CFrame
	-- A Cylinder's axis is its X: turn it so the disc lies flat on the deck.
	return CFrame.new(at.X, Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2 + 0.1, at.Z) * CFrame.Angles(0, 0, math.pi / 2)
end

-- One health number for the whole boss (all weak spots together) for the boss bar (BossBar.client, tag "BossBar").
local function updateBossHealth(fight: Fight)
	local hp, max = 0, 0
	for _, f in fight.fuses do
		hp += math.max(f.health, 0)
		max += f.maxHealth
	end
	fight.landmark:SetAttribute("Health", hp)
	fight.landmark:SetAttribute("MaxHealth", max)
end

local function setGlow(fuse: Fuse, on: boolean)
	local glow = fuse.glow or fuse.part
	glow.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	glow.Color = if on then GLOW_ON else GLOW_OFF
	fuse.part:SetAttribute("Open", on)
end

local function setLabels(fight: Fight, text: string?)
	for _, d in fight.landmark:GetDescendants() do
		if d:IsA("TextLabel") and (d.Name == "HomeScore" or d.Name == "GuestScore") then
			d.Text = text or string.format("%02d", math.random(0, 99))
		end
	end
end

-- "6 7" egg (Config.BOSS_SIX_SEVEN): a hit makes the numbers spin, and sometimes they stop on 6 - 7.
local function glitchScore(fight: Fight)
	local egg = Config.BOSS_SIX_SEVEN
	if not egg or (egg.Chance or 0) <= 0 then
		return
	end
	local token = (fight.glitch or 0) + 1
	fight.glitch = token
	task.spawn(function()
		local stopAt = os.clock() + egg.SpinSeconds
		while os.clock() < stopAt and fight.glitch == token and fight.landmark.Parent and (fight.landmark:GetAttribute("Health") :: number? or 0) > 0 do
			setLabels(fight, nil)
			task.wait(0.08)
		end
		if fight.glitch ~= token or not fight.landmark.Parent or (fight.landmark:GetAttribute("Health") :: number? or 0) <= 0 then
			return
		end
		if math.random() < egg.Chance then
			for _, d in fight.landmark:GetDescendants() do
				if d:IsA("TextLabel") and (d.Name == "HomeScore" or d.Name == "GuestScore") then
					d.Text = if d.Name == "HomeScore" then "6" else "7"
				end
			end
			fight.landmark:SetAttribute("SixSevenAt", workspace:GetServerTimeNow())
			task.delay(egg.HoldSeconds, function()
				if fight.glitch == token and fight.landmark.Parent and (fight.landmark:GetAttribute("Health") :: number? or 0) > 0 then
					setLabels(fight, nil)
				end
			end)
		end
	end)
end

local function eyeOf(fight: Fight): BasePart?
	local eye = fight.landmark:FindFirstChild("Eye", true)
	return if eye and eye:IsA("BasePart") then eye else nil
end

-- Distance in XZ from point p to the segment a-b.
local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local ab = flat(b - a)
	local ap = flat(p - a)
	local len2 = ab:Dot(ab)
	local t = if len2 > 0 then math.clamp(ap:Dot(ab) / len2, 0, 1) else 0
	return (ap - ab * t).Magnitude
end

-- Moves an arm Model (pivoting the whole model) to `target` over `seconds`.
local function moveArm(arm: Model, target: CFrame, seconds: number)
	local start = arm:GetPivot()
	local t = 0
	while t < seconds and arm.Parent do
		t += task.wait()
		local a = math.clamp(t / seconds, 0, 1)
		arm:PivotTo(start:Lerp(target, a * a))
	end
	if arm.Parent then
		arm:PivotTo(target)
	end
end

-- Attacks ---------------------------------------------------------------------

local function say(fight: Fight, moment: string)
	BossVoiceService.Say(fight.def.Voice or "Shellback", moment, fight.anchor)
end

local function hurt(fight: Fight, humanoid: Humanoid, amount: number)
	local targetPlayer = Players:GetPlayerFromCharacter(humanoid.Parent)
	if not targetPlayer or RaftService.GetPlayRaft(targetPlayer) ~= fight.raft then
		return
	end
	if not BossKit.CanHurt(humanoid) then
		return -- mid dodge roll: it missed
	end
	local was = humanoid.Health
	GearService.Hurt(humanoid, amount)
	if was > 0 and humanoid.Health <= 0 then
		say(fight, "PlayerDown")
	end
end

local function sweep(fight: Fight)
	local targets = fighters(fight)
	if #targets == 0 then
		return
	end
	local target = targets[math.random(1, #targets)]
	say(fight, "Attack")
	local root = aliveRoot(target)
	if not root then
		return
	end
	local radius = Config.BOSS1_SWEEP_RADIUS
	local circle = makeTelegraph(fight, Vector3.new(0.2, radius * 2, radius * 2), circleCFrame(root.Position), Enum.PartType.Cylinder,
		Config.BOSS1_SWEEP_TRACK_SECONDS + math.max(Config.BOSS_TELEGRAPH_SECONDS - Config.BOSS1_SWEEP_TRACK_SECONDS, 0.6))
	local spot = root.Position
	local t = 0
	while t < Config.BOSS1_SWEEP_TRACK_SECONDS and running(fight) do
		t += task.wait(0.05)
		local r = aliveRoot(target)
		if r then
			spot = r.Position
			circle.CFrame = circleCFrame(spot)
		end
	end
	-- Locked: the rest of the telegraph time to step out of it.
	task.wait(math.max(Config.BOSS_TELEGRAPH_SECONDS - Config.BOSS1_SWEEP_TRACK_SECONDS, 0.6))
	if not running(fight) then
		removeTelegraph(fight, circle)
		return
	end
	local eye = eyeOf(fight)
	local hitAt = Vector3.new(spot.X, Config.RAFT_DECK_Y, spot.Z)
	if eye then
		local from = eye.Position
		local beam = makeTelegraph(fight, Vector3.new(1.5, 1.5, (hitAt - from).Magnitude), CFrame.lookAt((from + hitAt) / 2, hitAt), Enum.PartType.Block)
		beam.Color = Color3.fromRGB(255, 250, 220)
		beam.Transparency = 0.2
		task.delay(0.4, function()
			removeTelegraph(fight, beam)
		end)
	end
	for _, p in fighters(fight) do
		local r, humanoid = aliveRoot(p)
		if r and humanoid and (flat(r.Position) - flat(hitAt)).Magnitude <= radius and math.abs(r.Position.Y - hitAt.Y) < 12 then
			hurt(fight, humanoid, Config.BOSS1_SWEEP_DAMAGE)
		end
	end
	removeTelegraph(fight, circle)
end

-- Far edge of the raft toward `dir` (studs from the core), only counting pieces within `band` of that line.
local function raftEdge(raft: Model, core: Vector3, dir: Vector3, band: number): number
	local edge = 0
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil then
			local rel = flat(child.Position - core)
			local along = rel:Dot(dir)
			local side = (rel - dir * along).Magnitude
			if side <= band and along > edge then
				edge = along
			end
		end
	end
	return edge
end

local function slam(fight: Fight)
	say(fight, "Attack")
	local choices = {}
	for _, fuse in fight.fuses do
		if not fuse.broken and fuse.arm then
			table.insert(choices, fuse)
		end
	end
	if #choices == 0 then
		return
	end
	local fuse = choices[math.random(1, #choices)]
	local arm = fuse.arm :: Model
	local shoulder = arm.PrimaryPart or fuse.part
	local home = arm:GetPivot()
	local core = coreOf(fight.raft)
	local pivotPos = shoulder.Position

	-- Rotate the arm about its shoulder until the pole (shoulder -> fuse box) lies flat, pointing at the raft core.
	local pole = fuse.part.Position - pivotPos
	local toCore = flat(core - pivotPos)
	if toCore.Magnitude < 1 or pole.Magnitude < 1 then
		return
	end
	local dir = toCore.Unit
	local axis = pole.Unit:Cross(dir)
	local angle = math.acos(math.clamp(pole.Unit:Dot(dir), -1, 1))
	local rotation = if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, angle) else CFrame.identity
	local about = CFrame.new(pivotPos)
	local down = about * rotation * about:Inverse() * home

	-- Slide it along the pole so the fuse box lands over the raft's near edge (players must reach it from the deck).
	local fuseDist = (toCore.Magnitude - pole.Magnitude) -- studs from the core where the fuse box lands
	local edge = raftEdge(fight.raft, core, -dir, Config.BOSS1_SLAM_WIDTH)
	local slide = math.max(fuseDist - edge, 0)
	down = down + dir * slide
	local fuseLand = flat(pivotPos) + dir * (pole.Magnitude + slide)
	local poleLength = 0
	for _, d in arm:GetDescendants() do
		if d:IsA("BasePart") then
			poleLength = math.max(poleLength, (d.Position - pivotPos).Magnitude + d.Size.Magnitude / 2)
		end
	end
	local tipLand = flat(pivotPos) + dir * (math.max(poleLength, pole.Magnitude) + slide)
	local deckY = Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2 + 0.1
	local a = Vector3.new(fuseLand.X, deckY, fuseLand.Z)
	local b = Vector3.new(tipLand.X, deckY, tipLand.Z)
	-- Only the part over the raft and a bit around it gets a strip: from the fuse box to the pole tip.
	local strip = makeTelegraph(
		fight,
		Vector3.new(Config.BOSS1_SLAM_WIDTH, 0.2, math.max((b - a).Magnitude, 1)),
		CFrame.lookAt((a + b) / 2, b),
		Enum.PartType.Block,
		Config.BOSS_TELEGRAPH_SECONDS
	)
	-- Wind-up: the arm leans back a little while the strip shows.
	local back = about * CFrame.fromAxisAngle(if axis.Magnitude > 1e-4 then axis.Unit else Vector3.xAxis, -math.rad(12)) * about:Inverse() * home
	task.spawn(moveArm, arm, back, Config.BOSS_TELEGRAPH_SECONDS * 0.8)
	task.wait(Config.BOSS_TELEGRAPH_SECONDS)
	if not running(fight) then
		removeTelegraph(fight, strip)
		arm:PivotTo(home)
		return
	end
	moveArm(arm, down, 0.35)
	removeTelegraph(fight, strip)

	-- Impact: players and raft pieces in the strip.
	local half = Config.BOSS1_SLAM_WIDTH / 2
	for _, p in fighters(fight) do
		local r, humanoid = aliveRoot(p)
		if r and humanoid and segmentDistance(r.Position, a, b) <= half + 1 and math.abs(r.Position.Y - deckY) < 10 then
			hurt(fight, humanoid, Config.BOSS1_SLAM_DAMAGE)
		end
	end
	local hits = {}
	for _, child in fight.raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil and segmentDistance(child.Position, a, b) <= half + 1 then
			table.insert(hits, { x = child:GetAttribute("GridX") :: number, z = child:GetAttribute("GridZ") :: number })
		end
	end
	if Config.BOSS_HITS_RAFT then -- bosses don't raid: off by default (Config.BOSS_HITS_RAFT)
		for _, h in hits do
			RaftService.Damage(fight.raft, h.x, h.z, Config.BOSS1_SLAM_PIECE_DAMAGE)
		end
	end

	-- Stuck: the fuse box is open.
	fuse.open = true
	setGlow(fuse, true)
	BossKit.ComboReset(fight.combo)
	fight.bonus = 0
	local t = 0
	while t < Config.BOSS1_STUCK_SECONDS + fight.bonus and running(fight) and not fuse.broken do
		t += task.wait(0.1)
	end
	fuse.open = false
	if fuse.broken then
		-- The broken arm sinks into the water.
		moveArm(arm, down - Vector3.new(0, 40, 0), 1.5)
		arm:Destroy()
		fuse.arm = nil
	else
		setGlow(fuse, false)
		moveArm(arm, home, 1)
	end
end

local function halftime(fight: Fight)
	say(fight, "Attack")
	local spots: { Vector3 } = {}
	for _, d in fight.landmark:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, "BossSpawn") then
			table.insert(spots, d.Position)
		end
	end
	local n = Config.BOSS1_HALFTIME_ADDS + (if #fighters(fight) >= 3 then 1 else 0)
	local core = coreOf(fight.raft)
	-- Warning: red rings on the water where they come up.
	local rings = {}
	for i = 1, n do
		local at = if #spots > 0 then spots[(i - 1) % #spots + 1] else nil
		local pos = at or (core + Vector3.new(math.cos(i * 2.1), 0, math.sin(i * 2.1)) * Config.MIMIC_SPAWN_DISTANCE * 0.5)
		table.insert(rings, { pos = pos, part = makeTelegraph(fight, Vector3.new(0.2, 8, 8), circleCFrame(pos), Enum.PartType.Cylinder, Config.BOSS_TELEGRAPH_SECONDS) })
	end
	task.wait(Config.BOSS_TELEGRAPH_SECONDS)
	for _, ring in rings do
		removeTelegraph(fight, ring.part)
		if running(fight) then
			local mimic = MimicService.SpawnAt(fight.raft, ring.pos)
			if mimic then
				if not Config.BOSS_HITS_RAFT then
					mimic:SetAttribute("PlayersOnly", true) -- a boss's helpers fight the crew, not the raft
				end
				table.insert(fight.adds, mimic)
			end
		end
	end
end


-- Iggy Rex (story.md "Day 100 boss"; Config.IGGY) ----------------------------

local IG = Config.IGGY

local function deckTop(): number
	return Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2
end

local function homeOf(fight: Fight): CFrame
	return fight.anchor.CFrame * (fight.bodyHome or CFrame.identity)
end

-- Flat unit vector from the raft core toward the boss.
local function bossDir(fight: Fight): Vector3
	local d = flat(homeOf(fight).Position - coreOf(fight.raft))
	return if d.Magnitude > 1 then d.Unit else Vector3.zAxis
end

-- Keep Iggy over open water, clear of the raft, landmark, and terrain.
local function clearBodyHome(body: Model, raft: Model, anchor: BasePart, desiredHome: CFrame): CFrame?
	local bodyPivot = body:GetPivot()
	local bounds, size = body:GetBoundingBox()
	local boundsOffset = bodyPivot:ToObjectSpace(bounds)
	local localDir = flat(desiredHome.Position)
	if localDir.Magnitude < 1 then
		localDir = flat(anchor.CFrame:VectorToObjectSpace(Vector3.zAxis))
	end
	if localDir.Magnitude < 1 then
		localDir = Vector3.zAxis
	end
	localDir = localDir.Unit
	local worldDir = flat(anchor.CFrame:VectorToWorldSpace(localDir))
	if worldDir.Magnitude < 1 then
		worldDir = Vector3.zAxis
	end
	worldDir = worldDir.Unit

	local core = coreOf(raft)
	local reach = raftEdge(raft, core, worldDir, 14) + Config.RAFT_CELL_SIZE / 2 + IG.ChinGap
	local radius = (math.abs(worldDir:Dot(bounds.RightVector)) * size.X
		+ math.abs(worldDir:Dot(bounds.LookVector)) * size.Z) / 2
	local distance = math.max(flat(desiredHome.Position).Magnitude, reach + radius)
	local exclusions: { Instance } = { body }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclusions, player.Character)
		end
	end
	local overlapParams = OverlapParams.new()
	overlapParams.ExcludeInstances = exclusions
	overlapParams.RespectCanCollide = true
	local raycastParams = RaycastParams.new()
	raycastParams.ExcludeInstances = exclusions
	raycastParams.IgnoreWater = true
	raycastParams.RespectCanCollide = true
	local finalAnchor = CFrame.new(core.X, anchor.Position.Y, core.Z) * (anchor.CFrame - anchor.CFrame.Position)

	for _ = 1, 8 do
		local home = CFrame.new(localDir.X * distance, desiredHome.Position.Y, localDir.Z * distance) * desiredHome.Rotation
		local targetBounds = finalAnchor * home * boundsOffset
		local blocked = #workspace:GetPartBoundsInBox(targetBounds, size, overlapParams) > 0
		if not blocked then
			local right = targetBounds.RightVector * math.max(size.X / 2 - 0.1, 0)
			local back = targetBounds.LookVector * math.max(size.Z / 2 - 0.1, 0)
			for _, offset in { Vector3.zero, right + back, right - back, -right + back, -right - back } do
				local point = targetBounds.Position + offset
				local hit = workspace:Raycast(
					point + Vector3.yAxis * (size.Y / 2 + 0.1),
					Vector3.new(0, -size.Y - 0.2, 0),
					raycastParams
				)
				if hit then
					blocked = true
					break
				end
			end
		end
		if not blocked then
			return home
		end
		distance += Config.RAFT_CELL_SIZE
	end

	warn(`[BossService] no clear water spot for Iggy on {raft.Name}`)
	return nil
end

local function deckPieces(raft: Model): { BasePart }
	local list = {}
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil then
			table.insert(list, child)
		end
	end
	return list
end

local function pickTarget(fight: Fight): (Player?, BasePart?)
	local targets = fighters(fight)
	if #targets == 0 then
		return nil, nil
	end
	local p = targets[math.random(1, #targets)]
	local r = aliveRoot(p)
	return p, r
end

-- After a Tail Sweep: he lays his chin on the raft edge and the next throat flap glows for IGGY.PuffSeconds.
local function puff(fight: Fight)
	local body = fight.body
	local openFuses: { Fuse } = {}
	local anchorFuse: Fuse? = nil
	for _, f in fight.fuses do
		if not f.broken then
			anchorFuse = anchorFuse or f
			if #openFuses < IG.WeakSpotsPerWindow then
				table.insert(openFuses, f)
			end
		end
	end
	if not body or not anchorFuse then
		return
	end
	local core = coreOf(fight.raft)
	local dir = bossDir(fight)
	local edge = raftEdge(fight.raft, core, dir, 14)
	local home = homeOf(fight)
	local throatRel = body:GetPivot():PointToObjectSpace(anchorFuse.part.Position)
	local want = Vector3.new(core.X, deckTop() + IG.ChinHeight, core.Z) + dir * (edge + Config.RAFT_CELL_SIZE / 2 + IG.ChinGap)
	local down = CFrame.new(want - home.Rotation:VectorToWorldSpace(throatRel)) * home.Rotation
	moveArm(body, down, 0.6)
	if not running(fight) then
		return
	end
	for _, fuse in openFuses do
		fuse.open = true
		setGlow(fuse, true)
		if fuse.glow then
			fuse.glow.Transparency = 0.05
		end
	end
	fight.landmark:SetAttribute("Attack", "Puff")
	fight.landmark:SetAttribute("AttackAt", workspace:GetServerTimeNow())
	BossKit.ComboReset(fight.combo)
	fight.bonus = 0
	local t = 0
	while t < IG.PuffSeconds + fight.bonus and running(fight) do
		local allBroken = true
		for _, fuse in openFuses do
			if not fuse.broken then
				allBroken = false
				break
			end
		end
		if allBroken then
			break
		end
		t += task.wait(0.1)
	end
	for _, fuse in openFuses do
		fuse.open = false
		setGlow(fuse, false)
		if fuse.glow then
			fuse.glow.Transparency = 1
		end
	end
	if running(fight) then
		moveArm(body, homeOf(fight), 0.8)
	end
end

local function tailSweep(fight: Fight)
	say(fight, "Attack")
	local core = coreOf(fight.raft)
	local dir = bossDir(fight)
	local side = dir:Cross(Vector3.yAxis).Unit
	local reach = math.max(raftEdge(fight.raft, core, side, 500), raftEdge(fight.raft, core, -side, 500)) + Config.RAFT_CELL_SIZE / 2 + 6
	local y = deckTop()
	local mid = Vector3.new(core.X, y + 0.1, core.Z)
	local a, b = mid - side * reach, mid + side * reach
	local strip = makeTelegraph(fight, Vector3.new(IG.TailWidth, 0.2, reach * 2), CFrame.lookAt(mid, b), Enum.PartType.Block, Config.BOSS_TELEGRAPH_SECONDS)
	task.wait(Config.BOSS_TELEGRAPH_SECONDS)
	removeTelegraph(fight, strip)
	if not running(fight) then
		return
	end
	-- The tail: a green log lying across the strip that whips from one end to the other, low over the deck.
	local tail = Instance.new("Part")
	tail.Name = "IggyTail"
	tail.Shape = Enum.PartType.Cylinder
	tail.Size = Vector3.new(IG.TailWidth + 4, 3.2, 3.2)
	tail.Color = Color3.fromRGB(90, 170, 70)
	tail.Material = Enum.Material.SmoothPlastic
	tail.Anchored, tail.CanCollide, tail.CanTouch, tail.CanQuery = true, false, false, false
	tail.CFrame = CFrame.fromMatrix(a + Vector3.new(0, 1.8, 0), dir, Vector3.yAxis)
	tail.Parent = fight.landmark
	table.insert(fight.telegraphs, tail) -- cleaned up with the telegraphs if the fight ends now
	local hit: { [Player]: boolean } = {}
	local t = 0
	while t < IG.TailSeconds and running(fight) do
		t += task.wait()
		local k = math.clamp(t / IG.TailSeconds, 0, 1)
		local at = a:Lerp(b, k)
		tail.CFrame = CFrame.fromMatrix(at + Vector3.new(0, 1.8, 0), dir, Vector3.yAxis)
		for _, p in fighters(fight) do
			local r, humanoid = aliveRoot(p)
			if r and humanoid and not hit[p] then
				local rel = flat(r.Position - at)
				local across = math.abs(rel:Dot(dir)) -- how far off the strip's middle line
				local along = math.abs(rel:Dot(side)) -- how far from the tail right now
				if across <= IG.TailWidth / 2 + 1 and along <= 4 and r.Position.Y - y < IG.JumpClear then
					hit[p] = true
					hurt(fight, humanoid, IG.TailDamage)
				end
			end
		end
	end
	removeTelegraph(fight, tail)
	if running(fight) then
		puff(fight)
	end
end

local function clawSnap(fight: Fight)
	local _, root = pickTarget(fight)
	local body = fight.body
	if not root or not body then
		return
	end
	say(fight, "Attack")
	local core = coreOf(fight.raft)
	local dir = bossDir(fight)
	local edge = raftEdge(fight.raft, core, dir, 14)
	local y = deckTop() + 0.1
	local start = Vector3.new(core.X, y, core.Z) + dir * (edge + Config.RAFT_CELL_SIZE / 2 + 2)
	local toTarget = flat(root.Position - start)
	local aim = if toTarget.Magnitude > 1 then toTarget.Unit else -dir
	local a, b = start, start + aim * IG.ClawLength
	local strip = makeTelegraph(fight, Vector3.new(IG.ClawWidth, 0.2, IG.ClawLength), CFrame.lookAt((a + b) / 2, b), Enum.PartType.Block, Config.BOSS_TELEGRAPH_SECONDS)
	local home = homeOf(fight)
	task.spawn(moveArm, body, home + dir * 3, Config.BOSS_TELEGRAPH_SECONDS * 0.8) -- wind-up: leans back
	task.wait(Config.BOSS_TELEGRAPH_SECONDS)
	removeTelegraph(fight, strip)
	if not running(fight) then
		return
	end
	moveArm(body, home - dir * 10, 0.18) -- SNAP
	for _, p in fighters(fight) do
		local r, humanoid = aliveRoot(p)
		if r and humanoid and segmentDistance(r.Position, a, b) <= IG.ClawWidth / 2 + 1 and math.abs(r.Position.Y - y) < 10 then
			hurt(fight, humanoid, IG.ClawDamage)
		end
	end
	task.wait(0.3)
	if running(fight) then
		moveArm(body, home, 0.6)
	end
end

local function letGo(fight: Fight, spit: boolean)
	local tg = fight.tongue
	if not tg then
		return
	end
	fight.tongue = nil
	local root = tg.root
	if root and root.Parent then
		if spit then
			-- Spat into the sea beside the raft: swim back.
			local core = coreOf(fight.raft)
			local side = bossDir(fight):Cross(Vector3.yAxis).Unit * (if math.random() < 0.5 then 1 else -1)
			local edge = raftEdge(fight.raft, core, side, 500) + Config.RAFT_CELL_SIZE / 2 + 12
			root.CFrame = CFrame.new(Vector3.new(core.X, deckTop() + 1, core.Z) + side * edge)
		else
			root.CFrame = CFrame.new(root.Position.X, deckTop() + 4, root.Position.Z)
		end
		root.Anchored = false
	end
	for _, part in { tg.tip, tg.line } do
		local i = table.find(fight.telegraphs, part)
		if i then
			table.remove(fight.telegraphs, i)
		end
		part:Destroy()
	end
	if spit and tg.target then
		local _, humanoid = aliveRoot(tg.target)
		if humanoid then
			hurt(fight, humanoid, IG.TongueDamage)
		end
	end
end

local function tongueGrab(fight: Fight)
	local target, root = pickTarget(fight)
	local body = fight.body
	local mouth = body and body:FindFirstChild("Mouth", true)
	if not target or not root or not body or not (mouth and mouth:IsA("BasePart")) then
		return
	end
	say(fight, "Attack")
	local radius = IG.TongueRadius
	local circle = makeTelegraph(fight, Vector3.new(0.2, radius * 2, radius * 2), circleCFrame(root.Position), Enum.PartType.Cylinder,
		IG.TongueTrack + math.max(Config.BOSS_TELEGRAPH_SECONDS - IG.TongueTrack, 0.6))
	local spot = root.Position
	local t = 0
	while t < IG.TongueTrack and running(fight) do
		t += task.wait(0.05)
		local r = aliveRoot(target)
		if r then
			spot = r.Position
			circle.CFrame = circleCFrame(spot)
		end
	end
	task.wait(math.max(Config.BOSS_TELEGRAPH_SECONDS - IG.TongueTrack, 0.6))
	removeTelegraph(fight, circle)
	if not running(fight) then
		return
	end
	local from = (mouth :: BasePart).Position
	local tip = Instance.new("Part")
	tip.Name = "TongueTip"
	tip.Shape = Enum.PartType.Ball
	tip.Size = Vector3.new(3.2, 3.2, 3.2)
	tip.Color = Color3.fromRGB(255, 120, 160)
	tip.Material = Enum.Material.SmoothPlastic
	tip.Anchored, tip.CanCollide, tip.CanTouch = true, false, false
	tip.CFrame = CFrame.new(from)
	local line = tip:Clone()
	line.Name = "Tongue"
	line.Shape = Enum.PartType.Block
	line.Size = Vector3.new(1.4, 0.6, 1)
	line.CanQuery = false
	tip.Parent = fight.landmark
	line.Parent = fight.landmark
	table.insert(fight.telegraphs, tip)
	table.insert(fight.telegraphs, line)
	local function stretch(to: Vector3)
		tip.CFrame = CFrame.new(to)
		local m = (mouth :: BasePart).Position
		local len = math.max((to - m).Magnitude, 0.5)
		line.Size = Vector3.new(1.4, 0.6, len)
		line.CFrame = CFrame.lookAt((m + to) / 2, to)
	end
	local aimAt = Vector3.new(spot.X, deckTop() + 2.5, spot.Z)
	t = 0
	while t < 0.25 and running(fight) do
		t += task.wait()
		stretch(from:Lerp(aimAt, math.clamp(t / 0.25, 0, 1)))
	end
	local r, rHum = aliveRoot(target)
	local caught = r ~= nil and running(fight) and (flat(r.Position) - flat(spot)).Magnitude <= radius + 1 and math.abs(r.Position.Y - aimAt.Y) < 8
		and rHum ~= nil and BossKit.CanHurt(rHum) -- a dodge roll slips the tongue
	if not caught or not r then
		t = 0
		while t < 0.3 and tip.Parent do
			t += task.wait()
			stretch(aimAt:Lerp((mouth :: BasePart).Position, math.clamp(t / 0.3, 0, 1)))
		end
		fight.tongue = { tip = tip, line = line, hits = 0 }
		letGo(fight, false)
		return
	end
	-- Caught: held at the tip while it pulls back; the tip is a weak spot anyone near can hit to get them free.
	r.Anchored = true
	fight.tongue = { tip = tip, line = line, target = target, root = r, hits = 0 }
	CollectionService:AddTag(tip, "BossWeakSpot")
	tip:SetAttribute("Open", true)
	tip:SetAttribute("Tongue", true)
	local start = os.clock()
	while running(fight) and fight.tongue and os.clock() - start < IG.TongueHold do
		local k = math.clamp((os.clock() - start) / IG.TongueHold, 0, 1) * 0.5
		local at = aimAt:Lerp((mouth :: BasePart).Position, k)
		stretch(at)
		if r.Parent and target.Parent then
			r.CFrame = CFrame.new(at - Vector3.new(0, 1.5, 0)) * (r.CFrame - r.CFrame.Position)
		else
			break
		end
		if fight.tongue.hits >= IG.TongueHits then
			letGo(fight, false)
			return
		end
		task.wait()
	end
	letGo(fight, fight.tongue ~= nil and running(fight))
end

local function towerShake(fight: Fight)
	say(fight, "Attack")
	local body = fight.body
	local core = coreOf(fight.raft)
	local y = deckTop()
	local list = fighters(fight)
	local spots: { Vector3 } = {}
	local pieces = deckPieces(fight.raft)
	for i = 1, IG.ShakeDrops + #list do
		local p = list[(i - 1) % math.max(#list, 1) + 1]
		local r = p and aliveRoot(p)
		local base = if r and i <= #list then r.Position
			elseif #pieces > 0 then pieces[math.random(1, #pieces)].Position
			else core
		local jitter = if i <= #list then Vector3.zero else Vector3.new(math.random(-4, 4), 0, math.random(-4, 4))
		table.insert(spots, Vector3.new(base.X, y, base.Z) + jitter)
	end
	local rings = {}
	for _, at in spots do
		table.insert(rings, makeTelegraph(fight, Vector3.new(0.2, IG.ShakeRadius * 2, IG.ShakeRadius * 2), circleCFrame(at), Enum.PartType.Cylinder, Config.BOSS_TELEGRAPH_SECONDS))
	end
	if body then
		task.spawn(function()
			local home = homeOf(fight)
			for i = 1, 8 do
				if not running(fight) then
					break
				end
				body:PivotTo(home * CFrame.new(math.random(-10, 10) / 10, 0, 0) * CFrame.Angles(0, 0, math.rad(math.random(-4, 4))))
				task.wait(Config.BOSS_TELEGRAPH_SECONDS / 8)
			end
			if running(fight) then
				body:PivotTo(home)
			end
		end)
	end
	task.wait(Config.BOSS_TELEGRAPH_SECONDS - 0.45)
	for i, at in spots do
		local nut = Instance.new("Part")
		nut.Name = "Coconut"
		nut.Shape = Enum.PartType.Ball
		nut.Size = Vector3.new(2.6, 2.6, 2.6)
		nut.Color = Color3.fromRGB(120, 80, 45)
		nut.Anchored, nut.CanCollide, nut.CanTouch, nut.CanQuery = true, false, false, false
		nut.CFrame = CFrame.new(at + Vector3.new(0, 40, 0))
		nut.Parent = fight.landmark
		table.insert(fight.telegraphs, nut)
		task.spawn(function()
			local t = 0
			while t < 0.45 and nut.Parent do
				t += task.wait()
				nut.CFrame = CFrame.new(at + Vector3.new(0, 40 * (1 - math.clamp(t / 0.45, 0, 1)) + 1.3, 0))
			end
			removeTelegraph(fight, rings[i])
			if running(fight) then
				for _, p in fighters(fight) do
					local r, humanoid = aliveRoot(p)
					if r and humanoid and (flat(r.Position) - flat(at)).Magnitude <= IG.ShakeRadius and math.abs(r.Position.Y - y) < 10 then
						hurt(fight, humanoid, IG.ShakeDamage)
					end
				end
			end
			task.wait(0.15)
			removeTelegraph(fight, nut)
		end)
	end
	task.wait(0.6)
	-- Little iguanas from the tower climb onto the raft (IguanaService, required late: no load-order loop).
	local mod = script.Parent:FindFirstChild("IguanaService")
	local Iguanas = mod and (require(mod) :: any)
	if Iguanas and running(fight) and #pieces > 0 then
		for _ = 1, IG.ShakeIguanas do
			pcall(Iguanas.SpawnOn, pieces[math.random(1, #pieces)])
		end
	end
end

-- Helpers join the fight (story.md §4-up idea 4, brother A 2026-12-11 "yes for better bosses plan"): rescued helpers
-- standing on this raft (workspace.Camps crew models, attributes Crew / RaftName) help. Config.BOSS_HELPERS.
local function helperOn(raft: Model, name: string): Model?
	local camps = workspace:FindFirstChild("Camps")
	for _, crew in if camps then camps:GetChildren() else {} do
		if crew:IsA("Model") and crew:GetAttribute("RaftName") == raft.Name and crew:GetAttribute("Crew") == name then
			return crew
		end
	end
	return nil
end

local function helperPose(crew: Model, pose: string)
	local ok, Camp = pcall(require, Services:FindFirstChild("CampService") :: ModuleScript)
	local npc = crew:FindFirstChildWhichIsA("Model")
	if ok and Camp and Camp.Pose and npc then
		pcall(Camp.Pose, npc, pose)
	end
end

-- A green sparkle on a healed player for a moment.
local function sparkle(root: BasePart, color: Color3)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.Rate = 60
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(0.6, 0)
	e.Parent = root
	task.delay(1.2, function()
		e.Enabled = false
		task.wait(1)
		e:Destroy()
	end)
end

-- Nurse June: once a phase, everyone fighting gets back to full health.
local function juneHeals(fight: Fight)
	local H = Config.BOSS_HELPERS
	local crew = H and helperOn(fight.raft, H.Healer)
	if not crew then
		return
	end
	helperPose(crew, "Cheer")
	for _, p in fighters(fight) do
		local root, hum = aliveRoot(p)
		if root and hum then
			hum.Health = hum.MaxHealth
			sparkle(root, Color3.fromRGB(110, 255, 140))
		end
	end
	fight.landmark:SetAttribute("HelperSaid", `{H.Healer}: {H.HealLine}`)
	fight.landmark:SetAttribute("HelperSaidN", ((fight.landmark:GetAttribute("HelperSaidN") :: number?) or 0) + 1) -- the same line twice still shows
end

-- A new phase each time a throat flap breaks: a roar, and in the last phase he turns red and gets faster.
local function setPhase(fight: Fight)
	local broken = 0
	for _, f in fight.fuses do
		if f.broken then
			broken += 1
		end
	end
	local phase = math.min(broken + 1, #fight.def.Patterns)
	if phase == fight.phase then
		return
	end
	fight.phase = phase
	fight.landmark:SetAttribute("Phase", phase)
	if phase >= 2 then
		-- The roar beat (Config.BOSS_LIFE): it rears up and roars, no attack for RoarSeconds, then it comes faster.
		BossKit.Mood(fight.landmark, "Roar")
		fight.pauseUntil = math.max(fight.pauseUntil, os.clock() + Config.BOSS_LIFE.RoarSeconds)
		say(fight, "Comeback")
		task.delay(1.5, function()
			if running(fight) then
				juneHeals(fight)
			end
		end)
	end
	local angryOn: Instance = fight.body or fight.landmark -- the Scoreboard has no moving body: the whole set piece glows
	if phase >= 3 and not angryOn:FindFirstChild("Angry") then
		local glow = Instance.new("Highlight")
		glow.Name = "Angry"
		glow.FillColor = Color3.fromRGB(255, 60, 40)
		glow.FillTransparency = 0.65
		glow.OutlineTransparency = 1
		glow.Parent = angryOn
		fight.landmark:SetAttribute("Angry", true)
	end
end

-- The Scoreboard's sea slam (Config.BOSS1_WAVE): a red circle fills in the middle of the deck, then a water ring
-- spreads out over the raft. Players on the deck when it passes them are hit; jumping (or a dodge roll) clears it.
local function wave(fight: Fight)
	local W = Config.BOSS1_WAVE
	say(fight, "Attack")
	local core = coreOf(fight.raft)
	local y = deckTop()
	local tell = makeTelegraph(fight, Vector3.new(0.2, W.TellSize, W.TellSize), circleCFrame(core), Enum.PartType.Cylinder, Config.BOSS_TELEGRAPH_SECONDS)
	task.wait(Config.BOSS_TELEGRAPH_SECONDS)
	removeTelegraph(fight, tell)
	if not running(fight) then
		return
	end
	local centre = Vector3.new(core.X, y + 0.3, core.Z)
	BossKit.Wave(fight.landmark, centre, W.Radius, W.Seconds)
	local hit: { [Player]: boolean } = {}
	local t = 0
	while t < W.Seconds and running(fight) do
		t += task.wait()
		local r = W.Radius * math.clamp(t / W.Seconds, 0, 1)
		for _, p in fighters(fight) do
			local root, humanoid = aliveRoot(p)
			if root and humanoid and not hit[p] then
				local d = (flat(root.Position) - flat(centre)).Magnitude
				if math.abs(d - r) <= W.Width / 2 and root.Position.Y - y < IG.JumpClear and root.Position.Y - y > -6 then
					hit[p] = true
					hurt(fight, humanoid, W.Damage)
				end
			end
		end
	end
end

-- Between attacks (Config.BOSS_LIFE.TauntChance): a short show-off. Shellback claps its claws, Iggy fixes his hard hat
-- and flicks his tongue (BossSwing.client poses it from the landmark's Mood).
local function taunt(fight: Fight)
	BossKit.Mood(fight.landmark, "Taunt")
	say(fight, "Taunt")
end

-- 3 hits in a row on the open weak spot: it reels (Stagger), the spot stays open longer, the next attack waits.
local function stagger(fight: Fight)
	local C = Config.BOSS_LIFE.Combo
	fight.bonus += C.ExtraOpen
	fight.pauseUntil = math.max(fight.pauseUntil, os.clock() + C.StaggerSeconds)
	BossKit.Mood(fight.landmark, "Stagger")
end

local ATTACKS: { [string]: (Fight) -> () } = {
	Wave = wave,
	Sweep = sweep,
	Slam = slam,
	Halftime = halftime,
	TailSweep = tailSweep,
	ClawSnap = clawSnap,
	TongueGrab = tongueGrab,
	TowerShake = towerShake,
}

-- Fight flow ----------------------------------------------------------------

local function cleanup(fight: Fight)
	clearFighters(fight)
	letGo(fight, false) -- never leave a player held by the tongue
	if fight.landmark.Parent then
		fight.landmark:SetAttribute("BossActive", nil)
	end
	for _, mimic in fight.adds do
		MimicService.Remove(mimic)
	end
	table.clear(fight.adds)
	for _, part in table.clone(fight.telegraphs) do
		part:Destroy()
	end
	table.clear(fight.telegraphs)
	for _, fuse in fight.fuses do
		fuse.open = false
		fuse.part:SetAttribute("Open", false)
	end
	if fight.raft.Parent then
		fight.raft:SetAttribute("BossFight", nil)
	end
	if fights[fight.raft] == fight then
		fights[fight.raft] = nil
	end
end

local function endFight(fight: Fight, won: boolean)
	if fight.state == "Won" or fight.state == "Lost" then
		return
	end
	fight.state = if won then "Won" else "Lost"
	fight.landmark:SetAttribute("BossState", fight.state)
	fight.landmark:SetAttribute("BossActive", nil)
	local crew = crewOn(fight.raft)
	cleanup(fight)
	for _, p in crew do
		requestEvent:FireClient(p, "End", fight.bossId, won)
	end

	if won then
		fight.raft:SetAttribute("Beat_" .. fight.bossId, true) -- run goal 👑 (Config.RUN_GOAL_BOSSES)
		say(fight, "Beaten")
		local eye = eyeOf(fight)
		if eye then
			eye.Material = Enum.Material.SmoothPlastic
			eye.Color = Color3.fromRGB(30, 30, 30)
			for _, light in eye:GetDescendants() do
				if light:IsA("Light") then
					light.Enabled = false
				end
			end
		end
		setLabels(fight, "--")
		local body = fight.body
		if body then
			-- Beaten: back to his spot, then he shrinks down (the win cutscene shows Rex, a man again).
			body:PivotTo(homeOf(fight))
			local angry = body:FindFirstChild("Angry")
			if angry then
				angry:Destroy()
			end
			task.spawn(function()
				local t = 0
				while t < IG.ShrinkSeconds and body.Parent do
					t += task.wait()
					pcall(body.ScaleTo, body, math.max(1 - 0.95 * math.clamp(t / IG.ShrinkSeconds, 0, 1), 0.05))
				end
				body:Destroy()
			end)
		end
		local anchorCFrame = fight.anchor.CFrame
		local winId = fight.def.Win or `BossWin{fight.act}`
		CutsceneService.Play(crew, winId, anchorCFrame)
		local more = Config.BOSS_CALL.Stars[fight.stars].Loot
		local reward: { [string]: number } = {}
		for item, amount in fight.def.Reward or Config.BOSS1_REWARD do
			reward[item] = math.floor(amount * more)
		end
		if fight.stars > 1 then
			fight.raft:SetAttribute("Stars_" .. fight.bossId, fight.stars) -- trophy level for this run
		end
		for _, p in crew do
			GearService.GrantPostBossShield(p)
			for item, amount in reward do
				InventoryService.Add(p, item, amount)
			end
			ShipsLogService.AddEntry(p, if fight.stars > 1 then `{string.rep("★", fight.stars)} {fight.def.Name} beaten again!` else fight.def.Log or Config.BOSS1_LOG)
		end
		beatenEvent:Fire(fight.raft, fight.act, crew, fight.bossId)
		-- Loot fountain (story.md §4-up idea 6): after the win scene the reward bursts up from the boss's spot,
		-- lands on the deck and flies to each player (BossHitArrow.client; the items are already in the bag).
		local burstAt = homeOf(fight).Position
		task.delay(Cutscenes.Length(winId) + 0.3, function()
			for _, p in crew do
				if p.Parent == Players then
					requestEvent:FireClient(p, "Fountain", burstAt, reward)
				end
			end
		end)
		local winDef = Cutscenes.Defs[winId]
		task.delay(if winDef and winDef.SinkAt then winDef.SinkAt else Cutscenes.Length(winId) * 0.5, function()
			MapService.Remove(fight.landmark, Config.BOSS_SINK_SECONDS)
		end)
	else
		local untilTime = os.clock() + Config.BOSS_RETRY_SECONDS
		for _, p in crew do
			wakeHalf[p] = untilTime
		end
		MapService.Remove(fight.landmark, Config.BOSS_SINK_SECONDS)
		retryAt[fight.raft] = untilTime
		local raft, bossId = fight.raft, fight.bossId
		task.delay(Config.BOSS_RETRY_SECONDS, function()
			retryAt[raft] = nil
			if raft.Parent and #crewOn(raft) > 0 then
				BossService.StartFight(raft, bossId)
			end
		end)
	end
end

local function fightLoop(fight: Fight)
	local i = 0
	while running(fight) do
		if #fighters(fight) == 0 then
			endFight(fight, false)
			return
		end
		local pattern = fight.def.Patterns[fight.phase] or fight.def.Patterns[1]
		i = i % #pattern + 1
		setLabels(fight, nil)
		local attack = ATTACKS[pattern[i]]
		if attack then
			-- Looks only: BossSwing.client rears the body back and lunges (Config.BOSS_SWING).
			fight.landmark:SetAttribute("Attack", pattern[i])
			fight.landmark:SetAttribute("AttackAt", workspace:GetServerTimeNow())
			attack(fight)
		end
		if not running(fight) then
			return
		end
		-- The gap: shorter each phase (Config.BOSS_LIFE.PhaseSpeed); sometimes a taunt; never during a roar/stagger.
		local gap = Config.BOSS_ATTACK_GAP * BossKit.Speed(fight.phase) * Config.BOSS_CALL.Stars[fight.stars].Gap
		if os.clock() >= fight.pauseUntil and math.random() < Config.BOSS_LIFE.TauntChance then
			task.delay(math.min(0.4, gap * 0.2), function()
				if running(fight) and os.clock() >= fight.pauseUntil then
					taunt(fight)
				end
			end)
		end
		task.wait(gap)
		while running(fight) and os.clock() < fight.pauseUntil do
			task.wait(0.1)
		end
	end
end

local function findFuses(landmark: Model, maxHealth: number): { Fuse }
	local list: { Fuse } = {}
	for _, d in landmark:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, "BossWeakSpot") then
			d.Size *= Config.BOSS_WEAK_SPOT_SCALE
			d.CanQuery = true
			-- The arm = the nearest Model above it that has a PrimaryPart (its Shoulder), not the landmark itself.
			local arm: Model? = nil
			local node = d.Parent
			while node and node ~= landmark do
				if node:IsA("Model") and node.PrimaryPart and node.PrimaryPart ~= d then
					arm = node
					break
				end
				node = node.Parent
			end
			local glow = (if arm then arm:FindFirstChild("FuseGlow", true) else nil) or d:FindFirstChild("FuseGlow", true)
			local index = d:GetAttribute("Index")
			local fuse: Fuse = {
				part = d,
				arm = arm,
				glow = if glow and glow:IsA("BasePart") then glow else nil,
				index = if typeof(index) == "number" then index else #list + 1,
				health = maxHealth,
				maxHealth = maxHealth,
				open = false,
				broken = false,
			}
			d:SetAttribute("Health", maxHealth)
			d:SetAttribute("MaxHealth", maxHealth)
			d:SetAttribute("Broken", false)
			setGlow(fuse, false)
			table.insert(list, fuse)
		end
	end
	table.sort(list, function(x, y)
		return x.index < y.index
	end)
	return list
end

function BossService.StartFight(raft: Model, which: any, stars: number?): boolean
	if fights[raft] or not raft.Parent then
		return false
	end
	if retryAt[raft] and os.clock() < retryAt[raft] then
		return false
	end
	local template = if typeof(which) == "string" then MapService.GetTemplateById("Landmark", which)
		elseif which == 1 then MapService.GetTemplateById("Landmark", "Boss1") -- Act I's old boss (debug hook "Start", 1)
		elseif typeof(which) == "number" then MapService.GetTemplate("Landmark", which)
		else nil
	if not template then
		warn(`[BossService] no Landmark template for {which}`)
		return false
	end
	local bossId = template:GetAttribute("BossId")
	if typeof(bossId) ~= "string" or Cutscenes.Length(bossId) <= 0 then
		warn(`[BossService] landmark {template.Name} has no BossId with a cutscene`)
		return false
	end
	local def = (Config.BOSSES :: any)[bossId]
	if not def then
		warn(`[BossService] no Config.BOSSES entry for {bossId}`)
		return false
	end
	local act = def.Act or 1
	local crew = crewOn(raft)
	if #crew == 0 then
		return false
	end
	if bossId == Config.BOSS_DAY100 then
		for _, member in crew do
			if SaveService.GetRunDay(member) < Config.ACT_LENGTH_DAYS then
				return false
			end
		end
	end

	-- remake-shellback: the boss's look models stream in whole, so the client rig always finds its fit parts, eyes and
	-- arms together ("bosses sometimes weren't drawn"). Set on the template once; every clone keeps it.
	for _, d in template:GetDescendants() do
		if d:IsA("Model") and (d.Name == "Shellback" or d.Name == "Arms" or d.Name == "Scoreboard" or d.Name == def.Body) then
			d.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		end
	end
	local landmark = MapService.PlaceAt(template, raft, Config.BOSS_DRIFT_SECONDS)
	local anchor = MapService.GetAnchor(landmark)
	if not anchor then
		MapService.Remove(landmark)
		return false
	end
	local star = math.clamp(math.floor(stars or 1), 1, 3)
	local fuseHealth = math.floor(def.HpPerPlayer * math.clamp(#crew, 1, Config.CREW_SIZE) * Config.BOSS_CALL.Stars[star].Health)
	local fight: Fight = {
		raft = raft,
		act = act,
		bossId = bossId,
		landmark = landmark,
		anchor = anchor,
		fuses = findFuses(landmark, fuseHealth),
		adds = {},
		state = "Intro",
		telegraphs = {},
		def = def,
		phase = 1,
		stars = star,
		combo = BossKit.Combo(),
		bonus = 0,
		pauseUntil = 0,
	}
	-- A boss with a moving body (Iggy): remember its fight spot, put it on its perch (the tower top) for the intro.
	local body = if def.Body then landmark:FindFirstChild(def.Body, true) else nil
	if body and body:IsA("Model") then
		fight.body = body
		local desiredHome = anchor.CFrame:ToObjectSpace(body:GetPivot())
		local perch = landmark:FindFirstChild("Perch", true)
		if perch and perch:IsA("BasePart") then
			body:PivotTo(CFrame.new(perch.Position) * body:GetPivot().Rotation)
		end
		fight.bodyHome = clearBodyHome(body, raft, anchor, desiredHome)
		if not fight.bodyHome then
			MapService.Remove(landmark)
			return false
		end
		for _, f in fight.fuses do
			if f.glow then
				f.glow.Transparency = 1
			end
		end
	end
	if #fight.fuses == 0 then
		warn("[BossService] landmark has no BossWeakSpot parts")
		MapService.Remove(landmark)
		return false
	end
	fights[raft] = fight
	raft:SetAttribute("BossFight", bossId)
	landmark:SetAttribute("RaftName", raft.Name)
	landmark:SetAttribute("BossFightRaft", raft.Name)
	landmark:SetAttribute("BossId", bossId)
	landmark:SetAttribute("BossName", def.Name)
	landmark:SetAttribute("BossState", "Intro")
	landmark:SetAttribute("FusesTotal", #fight.fuses)
	landmark:SetAttribute("FusesLeft", #fight.fuses)
	landmark:SetAttribute("Difficulty", if star > 1 then star else def.Difficulty)
	landmark:SetAttribute("Stars", star)
	landmark:SetAttribute("Phase", 1)
	updateBossHealth(fight)
	CollectionService:AddTag(landmark, "BossBar")

	task.spawn(function()
		task.wait(Config.BOSS_DRIFT_SECONDS + 0.5)
		if fights[raft] ~= fight then
			return
		end
		local token = CutsceneService.Play(crewOn(raft), bossId, anchor.CFrame)
		if token then
			local done = false
			local conn = CutsceneService.Ended:Connect(function(t: number)
				if t == token then
					done = true
				end
			end)
			local deadline = os.clock() + Cutscenes.Length(bossId) + Config.CUTSCENE_END_GRACE + 1
			while not done and os.clock() < deadline do
				task.wait(0.2)
			end
			conn:Disconnect()
		end
		if fights[raft] ~= fight or not raft.Parent then
			return
		end
		fight.state = "Fight"
		landmark:SetAttribute("BossState", "Fight")
		landmark:SetAttribute("BossActive", true)
		syncFighters(fight)
		-- The boss's own "boat" (story.md Act I "Arrival"): its bleachers turn solid once it has drifted in, so the
		-- crew can jump on and fight from there. Nobody can find or steer one; it leaves with the boss.
		local stands = landmark:FindFirstChild("Bleachers")
		if stands then
			for _, d in stands:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = true
				end
			end
		end
		say(fight, "Wake")
		if fight.body then
			local start = fight.body:GetPivot()
			local home = homeOf(fight)
			local lift = Config.RAFT_CELL_SIZE / 2
			local above = start + Vector3.yAxis * lift
			local clear = CFrame.new(home.Position.X, above.Position.Y, home.Position.Z) * home.Rotation
			moveArm(fight.body, above, 0.2)
			moveArm(fight.body, clear, 0.4)
			moveArm(fight.body, home, 0.6)
		end
		task.spawn(helpersJoin, fight)
		fightLoop(fight)
	end)
	return true
end

-- Call a boss yourself (story.md §4-up ideas 1 and 5; ExploreService: the church bell rung BellRings times wakes the
-- Scoreboard, the water tower siren wakes Iggy Rex). Nothing is locked: any day. Beaten already this run: it comes
-- back as a rematch, one more star each time (★★, ★★★: harder, faster, more loot). Iggy Rex ends the run when beaten,
-- so he has no rematch. Returns a short word for the caller to show: "Coming" | "Busy" | "Beaten" | "Wait".
function BossService.Call(player: Player, bossId: string): string
	if bossId == Config.BOSS_DAY100 and SaveService.GetRunDay(player) < Config.ACT_LENGTH_DAYS then
		return "Wait"
	end
	local raft = RaftService.GetPlayRaft(player)
	if not raft or player:GetAttribute("InLobby") == true then
		return "Wait"
	end
	if fights[raft] then
		return "Busy"
	end
	if retryAt[raft] and os.clock() < retryAt[raft] then
		return "Wait"
	end
	local stars = 1
	if raft:GetAttribute("Beat_" .. bossId) == true then
		if bossId == Config.BOSS_DAY100 then
			return "Beaten"
		end
		stars = math.min(((raft:GetAttribute("Stars_" .. bossId) :: number?) or 1) + 1, 3)
	end
	local mid = Config.BOSS_MIDGAME
	if mid and bossId == mid.Id then
		raft:SetAttribute("Met_" .. mid.Id, true) -- called early: it doesn't come again by itself on its day
	end
	return if BossService.StartFight(raft, bossId, stars) then "Coming" else "Wait"
end

function BossService.IsInFight(raft: Model): boolean
	return fights[raft] ~= nil
end

-- Requests ----------------------------------------------------------------------

local damageFuse: (Fight, Fuse, number) -> string
local function reply(player: Player, ok: boolean, reason: string)
	requestEvent:FireClient(player, "Hit", ok, reason)
end

local function isBossBodyPart(fight: Fight, inst: Instance): boolean
	if not inst:IsA("BasePart") or not inst:IsDescendantOf(fight.landmark) then
		return false
	end
	local name = inst.Name
	if name == "BossTelegraph" or name == "CoachBall" or name == "Coconut" then
		return false
	end
	local bleachers = fight.landmark:FindFirstChild("Bleachers")
	if bleachers and inst:IsDescendantOf(bleachers) then
		return false
	end
	return true
end

local function onRequest(player: Player, action: any, target: any)
	if typeof(action) ~= "string" or action ~= "Hit" then
		return
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or not CanAct.Check(player) then
		return -- lobby, cutscene, down, or dead: hands off
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	if not gun and now - (lastHit[player] or -math.huge) < Config.BOSS_HIT_COOLDOWN then
		reply(player, false, "too fast")
		return
	end
	if not gun then
		lastHit[player] = now
	end
	local raft = RaftService.GetPlayRaft(player)
	local fight = raft and fights[raft]
	if not fight or fight.state ~= "Fight" then
		reply(player, false, "no fight")
		return
	end
	local root = aliveRoot(player)
	if not root then
		reply(player, false, "dead")
		return
	end
	if typeof(target) ~= "Instance" or not target:IsA("BasePart") or target.Parent == nil then
		reply(player, false, "nothing")
		return
	end
	local tg = fight.tongue
	if tg and target == tg.tip then
		if not gun and (root.Position - tg.tip.Position).Magnitude > Config.BOSS_HIT_RANGE + 3 then
			reply(player, false, "too far")
			return
		end
		tg.hits += 1
		HitMarkerService.Show(player, tg.tip.Position, GearService.Damage(player, Config.BOSS_HIT_DAMAGE, "Boss", 3))
		reply(player, true, "hit")
		return
	end
	local fuse: Fuse? = nil
	for _, f in fight.fuses do
		if f.part == target and not f.broken then
			fuse = f
			break
		end
	end
	-- Real direct body/head/limb combat: hitting ANY boss part of the landmark damages its active phase directly
	if not fuse and isBossBodyPart(fight, target) then
		for _, f in fight.fuses do
			if not f.broken then
				fuse = f
				break
			end
		end
	end
	if not fuse or fuse.broken then
		reply(player, false, "closed")
		return
	end
	local hitPos = target.Position
	if not gun and (root.Position - hitPos).Magnitude > Config.BOSS_HIT_RANGE + 14 then
		reply(player, false, "too far")
		return
	end

	local lname = string.lower(target.Name)
	local isHead = lname:find("head") ~= nil or lname:find("jaw") ~= nil or lname:find("eye") ~= nil or lname:find("face") ~= nil
	local baseDmg = GearService.Damage(player, Config.BOSS_HIT_DAMAGE, "Boss", 3)
	local damage = math.round(baseDmg * (if isHead then 1.5 else 1))
	HitMarkerService.Show(player, hitPos, damage, nil, isHead)
	local result = damageFuse(fight, fuse, damage)
	if result == "hit" and (fight.landmark:GetAttribute("Mood") == "Windup" or BossKit.ComboHit(fight.combo)) then
		stagger(fight) -- sustained damage or wind-up interrupt staggers the boss!
	end
	reply(player, true, result)
end

-- Coach Dale: each time a weak spot opens, he throws a football at it after ThrowDelay (one hit's damage).
helpersJoin = function(fight: Fight)
	local H = Config.BOSS_HELPERS
	if not H then
		return
	end
	local thrown: { [Fuse]: boolean } = {}
	while running(fight) do
		task.wait(0.3)
		local coach = helperOn(fight.raft, H.Thrower)
		for _, f in fight.fuses do
			if not (f.open and not f.broken) then
				thrown[f] = nil
			elseif coach and not thrown[f] then
				thrown[f] = true
				task.delay(H.ThrowDelay, function()
					local npc = coach:FindFirstChildWhichIsA("Model")
					local from = if npc then npc:GetPivot().Position + Vector3.new(0, 2, 0) else nil
					if not (running(fight) and f.open and not f.broken and from) then
						return
					end
					helperPose(coach, "Throw")
					local ball = Instance.new("Part")
					ball.Name = "CoachBall"
					ball.Shape = Enum.PartType.Ball
					ball.Size = Vector3.new(1.4, 1.4, 1.4)
					ball.Color = Color3.fromRGB(150, 80, 40)
					ball.Material = Enum.Material.SmoothPlastic
					ball.Anchored = true
					ball.CanCollide = false
					ball.CanQuery = false
					ball.Position = from
					ball.Parent = fight.landmark
					local to = f.part.Position
					local t0 = os.clock()
					while os.clock() - t0 < H.ThrowSeconds do -- an arc
						local a = (os.clock() - t0) / H.ThrowSeconds
						ball.Position = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 8, 0)
						task.wait()
					end
					ball:Destroy()
					if running(fight) and f.open and not f.broken then
						fight.landmark:SetAttribute("HelperSaid", `{H.Thrower}: {H.ThrowLine}`)
						fight.landmark:SetAttribute("HelperSaidN", ((fight.landmark:GetAttribute("HelperSaidN") :: number?) or 0) + 1) -- the same line twice still shows
						damageFuse(fight, f, Config.BOSS_HIT_DAMAGE * H.ThrowShare)
					end
				end)
			end
		end
	end
end

-- Damage a weak spot (a player's hit or a helper's throw). Returns "hit" or "broken" (and ends the phase or fight).
function damageFuse(fight: Fight, fuse: Fuse, damage: number): string
	fuse.health -= damage
	fuse.part:SetAttribute("Health", math.max(fuse.health, 0))
	updateBossHealth(fight)
	glitchScore(fight)
	local max = (fight.landmark:GetAttribute("MaxHealth") :: number?) or 1
	local hp = (fight.landmark:GetAttribute("Health") :: number?) or 0
	if hp > 0 and not fight.saidLow and hp <= max * BossVoices.LowShare then
		fight.saidLow = true
		say(fight, "Low")
	elseif hp > 0 then
		say(fight, "Hurt")
	end
	if fuse.health > 0 then
		return "hit"
	end
	fuse.broken = true
	fuse.open = false
	fuse.part:SetAttribute("Broken", true)
	setGlow(fuse, false)
	local left = 0
	for _, f in fight.fuses do
		if not f.broken then
			left += 1
		end
	end
	fight.landmark:SetAttribute("FusesLeft", left)
	if left == 0 then
		task.defer(endFight, fight, true)
	else
		setPhase(fight)
	end
	return "broken"
end

local function onHarborReached(player: Player, day: number, _nextAct: number)
	local act = math.floor(day / Config.ACT_LENGTH_DAYS)
	local raft = RaftService.GetPlayRaft(player)
	if not raft or fights[raft] then
		return
	end
	if act == 1 and Config.BOSS_DAY100 then
		BossService.StartFight(raft, Config.BOSS_DAY100) -- day 100: Iggy Rex
	elseif act >= 2 and MapService.GetTemplate("Landmark", act) then
		BossService.StartFight(raft, act)
	end
end

-- The mid-game boss (Config.BOSS_MIDGAME): once a run, a little after the dawn of its day. Raft attribute
-- "Met_<id>" = it came this run (cleared when the run starts again at day 1).
local function onRunDay(player: Player)
	local mid = Config.BOSS_MIDGAME
	local raft = RaftService.GetPlayRaft(player)
	if not mid or not raft then
		return
	end
	local day = player:GetAttribute("RunDay")
	if day == 1 then
		raft:SetAttribute("Met_" .. mid.Id, nil)
		return
	end
	if day ~= mid.Day or player:GetAttribute("InLobby") == true or raft:GetAttribute("Met_" .. mid.Id) == true then
		return
	end
	raft:SetAttribute("Met_" .. mid.Id, true)
	task.delay(mid.Delay or 0, function()
		if raft.Parent and not fights[raft] and #crewOn(raft) > 0 then
			BossService.StartFight(raft, mid.Id)
		end
	end)
end

-- Studio-only test hook: ServerStorage.BossServiceDebug:Invoke("Start", bossId | act?) | ("State") | ("OpenAll") | ("Win")
-- | ("Lose") | ("Attack", name) = run one attack now.
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "BossServiceDebug"
	hook.OnInvoke = function(command: string, arg: any): any
		local player = Players:GetPlayers()[1]
		local raft = player and RaftService.GetPlayRaft(player)
		if not raft then
			return "no raft"
		end
		local fight = fights[raft]
		if command == "Start" then
			return BossService.StartFight(raft, if arg ~= nil then arg else 1)
		elseif command == "State" then
			if not fight then
				return { running = false, retry = retryAt[raft] ~= nil }
			end
			local fuses = {}
			for _, f in fight.fuses do
				table.insert(fuses, { index = f.index, health = f.health, open = f.open, broken = f.broken, pos = f.part.Position })
			end
			return { running = true, id = fight.bossId, state = fight.state, phase = fight.phase, adds = #fight.adds, fuses = fuses, held = fight.tongue ~= nil and fight.tongue.target ~= nil }
		elseif command == "OpenAll" and fight then
			for _, f in fight.fuses do
				if not f.broken then
					f.open = true
					setGlow(f, true)
				end
			end
			return true
		elseif command == "Win" and fight then
			endFight(fight, true)
			return true
		elseif command == "Break" and fight then -- break the first open weak spot (as if the crew hit it to 0)
			for _, f in fight.fuses do
				if f.open and not f.broken then
					return damageFuse(fight, f, f.health)
				end
			end
			return "none open"
		elseif command == "Attack" and fight and typeof(arg) == "string" and ATTACKS[arg] then
			fight.landmark:SetAttribute("Attack", arg) -- the looks follow it like a real turn
			fight.landmark:SetAttribute("AttackAt", workspace:GetServerTimeNow())
			task.spawn(ATTACKS[arg], fight)
			return true
		elseif command == "Lose" and fight then
			endFight(fight, false)
			return true
		end
		return nil
	end
	hook.Parent = ServerStorage
end

function BossService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "BossRequest"
	requestEvent.Parent = remotes
	-- Direct body/head/limb hit detection for all landmark bosses (no weak-spot circle requirement)
	ShotNow.Register("Boss", function(inst: Instance): Instance?
		for _, fight in fights do
			if fight.state == "Fight" and isBossBodyPart(fight, inst) then
				return inst
			end
		end
		return nil
	end, function(player: Player, target: Instance, _at: Vector3)
		onRequest(player, "Hit", target)
	end)
end

function BossService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
	SaveService.HarborReached:Connect(onHarborReached)
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
		wakeHalf[player] = nil
		for _, set in activeFighters do
			set[player] = nil
		end
	end)
	-- After a lost fight the crew wakes up on the raft at half health.
	local function watch(player: Player)
		player:GetAttributeChangedSignal("RunDay"):Connect(function()
			onRunDay(player)
		end)
		player.CharacterAdded:Connect(function(character)
			local untilTime = wakeHalf[player]
			if not untilTime or os.clock() > untilTime then
				return
			end
			wakeHalf[player] = nil
			local humanoid = character:WaitForChild("Humanoid", 5)
			task.wait(0.5) -- after SurvivalService sets full health
			if humanoid and humanoid:IsA("Humanoid") and humanoid.Health > 0 then
				humanoid.Health = humanoid.MaxHealth * Config.BOSS_WAKE_HEALTH
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	-- A fight whose raft is gone (crew left) is dropped and its landmark removed.
	-- Everyone down (dead or gone) at the same moment = the fight is lost; checked often, since a solo
	-- player respawns before the next attack would notice.
	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(dt: number)
		sinceCheck += dt
		if sinceCheck < 0.25 then
			return
		end
		sinceCheck = 0
		for raft, fight in fights do
			if not raft.Parent and fight.state ~= "Won" and fight.state ~= "Lost" then
				fight.state = "Lost"
				cleanup(fight)
				MapService.Remove(fight.landmark)
			elseif fight.state == "Fight" then
				syncFighters(fight)
				if #fighters(fight) == 0 then
					endFight(fight, false)
				end
			end
		end
	end)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
end

return BossService
