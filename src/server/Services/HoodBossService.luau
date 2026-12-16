--!strict
-- Big Sal, "the Super": the apartment boss of Seashell Apartments (story.md "Seashell Apartments"; brother A 2026-12-09:
-- "a hood with a hood boss adapt to story"; renamed 2026-12-12: friendly beach-town name, "apartment boss"). One Sal per crew raft, standing on his roof in that crew's copy of the
-- town (the place is drawn by each client; Sal is a server model so everyone sees the same fight).
--
-- Wakes when a crew player breaks into one of the Courts' buildings (his crates) or walks right up to him.
-- Fight (every attack shows a red telegraph first, HOOD_BOSS.Telegraph seconds):
--   Toss  - a red circle on a player, then a barnacled trash can lands there (damage in the circle).
--   Spray - a red strip from Sal toward a player, then his hose shoves everyone in it back (damage + push),
--           and the valve on his water tank glows for ValveOpenSeconds: the weak spot.
--   Stomp - (alive fight 2026-12-11) he rises on his toes while a red circle round his feet fills, then a shockwave.
-- Alive fight (Config.BOSS_LIFE, server/BossKit.luau): every red warning fills up; at 66 % / 33 % health he roars
-- (model Mood "Roar", attribute Stage) and comes faster; from stage 3 a toss throws two cans; between attacks he
-- shakes his fist or wipes his brow (Mood "Taunt" / "Brow"); 3 valve hits in a row make him reel (Mood "Stagger") and
-- the valve stays open longer. A dodge-rolling player (attribute Dodging) is never hurt or pushed.
-- Win: hit the glowing valve (HitDamage a hit, as often as HitCooldown lets you while it glows) until his
-- Health is 0. Sal sits down, tired and normal again; each fighter gets the reward and
-- the aid-drop list in the Ship's Log. Lose: no crew player alive near him; he goes back to his roof and can be
-- woken again after RetrySeconds. Beaten Sal stays beaten for that raft this server.
--
-- Replicated: workspace.HoodBosses.<raft name> (Model "BigSal") attributes BossName, State ("Sleep"|"Fight"|"Won"),
--   Health, MaxHealth, Difficulty, BossActive (tag "BossBar"); its part "Valve" attribute Open (bool).
-- Remotes.HoodBoss: client -> server FireServer("Hit")  (server checks: crew of that raft, alive, cooldown, valve
--   open, within HitRange of the valve). Server -> client: "Push", velocity: Vector3 (the client moves itself);
--   "Won", line: string; "Hit", ok: boolean, reason: string.
-- Config: HOOD_BOSS.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LookRetry = require(Shared:WaitForChild("LookRetry"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Places = require(Shared:WaitForChild("Places"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService"))
local InventoryService = require(Services:WaitForChild("InventoryService"))
local ShipsLogService = require(Services:WaitForChild("ShipsLogService"))
local CutsceneService = require(Services:WaitForChild("CutsceneService"))
local HitMarkerService = require(Services:WaitForChild("HitMarkerService"))
local GearService = require(Services:WaitForChild("GearService"))
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow")) -- shooters (GunService)
local BossVoiceService = require(Services:WaitForChild("BossVoiceService"))
local BossVoices = require(Shared:WaitForChild("BossVoices"))
local BossKit = require((Services.Parent :: Instance):WaitForChild("BossKit")) -- alive fights (Config.BOSS_LIFE)
local SalLair = require((Services.Parent :: Instance):WaitForChild("SalLair")) -- his roof (Config HOOD_BOSS.Lair)

local HoodBossService = {}
local L = Config.BOSS_LIFE

local C = Config.HOOD_BOSS
local RED = Color3.fromRGB(255, 40, 30)
local GLOW_ON = Color3.fromRGB(110, 255, 200)
local GLOW_OFF = Color3.fromRGB(70, 90, 90)

type Sal = {
	raft: Model,
	model: Model,
	body: BasePart,
	valve: BasePart,
	home: CFrame,
	state: string,
	health: number,
	openUntil: number,
	nextAttack: number,
	sprays: number,
	saidLow: boolean?,
	risen: boolean?, -- came back once (Config HOOD_BOSS.Comeback)
	rising: boolean?, -- the comeback is playing: no attacks, no hits
	attackEvery: number?,
	telegraphs: { BasePart },
	retryAt: number,
	waking: boolean?, -- the intro is playing: he is still busy, then spots you (wake)
	tracks: { [string]: AnimationTrack }?, -- his animations when he is the rigged body (C.Rig)
	combo: BossKit.Combo, -- hits in a row on the open valve (3 = he reels, the valve stays open longer)
	stage: number, -- 1..3 by health left (BOSS_LIFE.Phases); never goes back down in one fight
	sinceSpray: number, -- attacks since his last spray (C.SprayEvery)
	lair: Model?, -- his roof (SalLair; workspace.SalLairs.<raft name>)
	bounds: SalLair.Bounds?, -- the walkable part of it, in home space (charges stay on it)
}

local folder: Folder
local lairFolder: Folder? = nil
local remote: RemoteEvent
local sals: { [Model]: Sal } = {}
local activeFighters: { [Sal]: { [Player]: boolean } } = {}
local lastHit: { [Player]: number } = {}
-- The valve on his tank, from his middle (remake-sal: Config ValveUp / ValveBack put it on the Blender tank's flange).
local VALVE_UP: number = C.ValveUp or C.Size.Y * 0.12
local VALVE_BACK: number = C.ValveBack or (C.Size.Z / 2 + 0.4)
local meshCache: MeshPart? = nil
local canCache: MeshPart? = nil
local rigTemplate: Model? = nil
local rigTried = false

-- Big Sal's rigged body (makeover 2026-12-10): built from Shared.Rigs.BigSalRig (a Studio AI avatar), scaled so his
-- root sits where the old mesh's middle was (C.Size.Y / 2 over his spot), so every attack position stays the same.
-- nil if any mesh fails: then the old single mesh is used.
local function buildRig(): Model?
	local R = require(Shared:WaitForChild("Rigs"):WaitForChild("BigSalRig")) :: any
	local model = Instance.new("Model")
	model.Name = "Rig"
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = R.RootSize
	hrp.Transparency = 1
	hrp.Anchored = true
	hrp.CanCollide, hrp.CanTouch, hrp.CanQuery = false, false, false
	local ra = Instance.new("Attachment")
	ra.Name = "RootRigAttachment"
	ra.CFrame = R.RootAttachment
	ra.Parent = hrp
	hrp.Parent = model
	for name, def in R.Parts do
		local ok, mp = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(def.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if not ok or not mp then
			warn("[HoodBossService] rig mesh failed", name, mp)
			return nil
		end
		local part = mp :: MeshPart
		part.Name = name
		part.Size = def.Size
		part.TextureContent = Content.fromUri(def.Texture)
		part.Anchored = false
		part.Massless = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		for an, cf in def.Attachments do
			local a = Instance.new("Attachment")
			a.Name = an
			a.CFrame = cf
			a.Parent = part
		end
		part.Parent = model
	end
	local h = Instance.new("Humanoid")
	h.RigType = Enum.HumanoidRigType.R15
	h.HipHeight = R.HipHeight
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	h.Parent = model
	Instance.new("Animator").Parent = h
	model.PrimaryPart = hrp
	h:BuildRigFromAttachments()
	local scale = (C.Size.Y / 2) / (R.HipHeight + R.RootSize.Y / 2)
	model:ScaleTo(scale)
	return model
end

-- Plays one of his animations (C.Anims) on the rigged body; looped ones keep going until another plays.
local function anim(sal: Sal, name: string, looped: boolean?)
	-- remake-sal: the Blender skin on each client (HoodBoss.client) plays its own clip for this move
	sal.model:SetAttribute("Move", name)
	sal.model:SetAttribute("MoveAt", workspace:GetServerTimeNow())
	local tracks = sal.tracks
	if not tracks then
		return
	end
	local track = tracks[name]
	if not track then
		local id = C.Anims[name]
		local h = sal.model:FindFirstChildOfClass("Humanoid")
		local animator = h and h:FindFirstChildOfClass("Animator")
		if not id or not animator then
			return
		end
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. id
		local ok, t = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if not (ok and t) then
			return
		end
		track = t
		tracks[name] = t
	end
	local tr = track :: AnimationTrack
	tr.Looped = looped == true
	tr.Priority = if looped then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
	if looped then
		for other, t in tracks do
			if other ~= name and t.Looped then
				t:Stop(0.3)
			end
		end
	end
	tr:Play(0.25)
end

local function entry(): Places.Entry?
	for _, e in Places.List() do
		if e.Name == C.Place then
			return e
		end
	end
	return nil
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

local function fighters(sal: Sal): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == sal.raft then
			local root = aliveRoot(p)
			if root and (flat(root.Position) - flat(sal.home.Position)).Magnitude <= C.LeashRange then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function clearFighters(sal: Sal)
	local set = activeFighters[sal]
	if not set then
		return
	end
	local raftName = sal.raft.Name
	for p in set do
		if p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
			p:SetAttribute("ActiveBossRaft", nil)
		end
	end
	activeFighters[sal] = nil
end

local function syncFighters(sal: Sal)
	if sal.state ~= "Fight" then
		clearFighters(sal)
		return
	end
	local raftName = sal.raft.Name
	local current: { [Player]: boolean } = {}
	for _, p in fighters(sal) do
		current[p] = true
		if p:GetAttribute("ActiveBossRaft") ~= raftName then
			p:SetAttribute("ActiveBossRaft", raftName)
		end
	end
	local prev = activeFighters[sal]
	if prev then
		for p in prev do
			if not current[p] and p.Parent and p:GetAttribute("ActiveBossRaft") == raftName then
				p:SetAttribute("ActiveBossRaft", nil)
			end
		end
	end
	activeFighters[sal] = current
end

local function loadMesh(meshId: string, texId: string): MeshPart?
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. meshId))
	end)
	if not ok or not result then
		warn("[HoodBossService] mesh failed", meshId, result)
		return nil
	end
	local m = result :: MeshPart
	m.TextureContent = Content.fromUri("rbxassetid://" .. texId)
	return m
end

-- Where Sal stands: the "SalSpot" part of the place template, moved to this raft's town.
local function homeFor(raft: Model): CFrame?
	local e = entry()
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if not e or typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	local LA = C.Lair
	local centre = (Places.TownOf(raft) or Vector3.new(x, 0, z)) + Places.Offset(e.Bearing, e.Distance)
	local toRaft = flat(Vector3.new(x, 0, z) - centre)
	toRaft = if toRaft.Magnitude > 1 then toRaft.Unit else Vector3.zAxis
	local spot = Places.PointOf(e, C.SpotName)
	local at: Vector3
	if spot then
		at = centre + spot.Position
	elseif LA and LA.Enabled then
		-- no SalSpot in this place (a test place): his roof at the back of the place, away from the raft
		at = centre - toRaft * LA.FallbackBack
	else
		return nil
	end
	if LA and LA.Enabled then
		at = Vector3.new(at.X, LA.DeckY, at.Z) -- on his dry roof, never under the sea line (the place sinks 15)
	end
	-- Face the raft side so the crew sees his front as they come in.
	local toward = flat(Vector3.new(x, 0, z) - at)
	return CFrame.lookAt(at, at + (if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis))
end

-- Removes one Sal and his roof from the world.
local function drop(sal: Sal)
	clearFighters(sal)
	sal.state = "Gone"
	sal.model:Destroy()
	if sal.lair then
		sal.lair:Destroy()
	end
end

local function setValve(sal: Sal, open: boolean)
	sal.valve:SetAttribute("Open", open)
	sal.valve.Color = if open then GLOW_ON else GLOW_OFF
	sal.valve.Material = if open then Enum.Material.Neon else Enum.Material.Metal
	local light = sal.valve:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = open
	end
end

local function setState(sal: Sal, state: string)
	if state == "Sleep" and sal.state ~= "Sleep" or sal.tracks and next(sal.tracks) == nil and state == "Sleep" then
		task.defer(anim, sal, "Busy", true) -- watering his plants until someone comes
	elseif state == "Fight" and sal.tracks and sal.tracks.Busy then
		sal.tracks.Busy:Stop(0.4)
	end
	sal.state = state
	local active = if state == "Fight" then true else nil
	sal.model:SetAttribute("State", state)
	sal.model:SetAttribute("Health", sal.health)
	sal.model:SetAttribute("BossActive", active)
	if sal.lair then
		sal.lair:SetAttribute("BossActive", active)
	end
	if state == "Fight" then
		syncFighters(sal)
	else
		clearFighters(sal)
	end
end

local function build(raft: Model): Sal?
	local home = homeFor(raft)
	if not home then
		return nil
	end
	if C.Rig and not rigTried then
		rigTried = true
		rigTemplate = buildRig()
		if not rigTemplate then
			LookRetry.Later("SalRig", function() -- let a later Sal try the rig again (a new asset can still be processing)
				rigTried = false
			end)
		end
	end
	if not meshCache and not rigTemplate then
		meshCache = loadMesh(C.MeshId, C.TextureId)
	end
	local model = Instance.new("Model")
	model.Name = "BigSal"
	local body: BasePart
	local isRig = false
	if rigTemplate then
		local rig = rigTemplate:Clone()
		for _, d in rig:GetChildren() do
			d.Parent = model
		end
		rig:Destroy()
		body = model:FindFirstChild("HumanoidRootPart") :: BasePart
		isRig = true
	elseif meshCache then
		body = meshCache:Clone()
		body.Size = C.Size
	else
		local p = Instance.new("Part")
		p.Size = C.Size
		p.Color = Color3.fromRGB(60, 110, 170)
		body = p
	end
	if not isRig then
		body.Name = "Body"
	end
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.CFrame = home * CFrame.new(0, C.Size.Y / 2, 0)
	body.Parent = model
	-- The valve wheel on his tank (his back = +Z of his look): the weak spot.
	local valve = Instance.new("Part")
	valve.Name = "Valve"
	valve.Shape = Enum.PartType.Cylinder
	valve.Size = Vector3.new(0.6, 2.6, 2.6)
	valve.Anchored = true
	valve.CanCollide = false
	valve.CFrame = home * CFrame.new(0, C.Size.Y * 0.5 + VALVE_UP, VALVE_BACK) * CFrame.Angles(0, math.rad(90), 0)
	local light = Instance.new("PointLight")
	light.Color = GLOW_ON
	light.Range = 14
	light.Brightness = 3
	light.Parent = valve
	valve.Parent = model
	model.PrimaryPart = body
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- body + valve arrive together (HoodBoss.client waits for both)
	model:SetAttribute("BossName", C.Name)
	model:SetAttribute("MaxHealth", C.Health)
	model:SetAttribute("Difficulty", C.Difficulty)
	CollectionService:AddTag(model, "BossBar")
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("BossFightRaft", raft.Name)
	model.Name = raft.Name -- parented by ensure() once it knows this is the one Sal for the raft (double-spawn fix)
	local sal: Sal = {
		raft = raft,
		model = model,
		body = body,
		valve = valve,
		home = home,
		state = "Sleep",
		health = C.Health,
		openUntil = 0,
		nextAttack = 0,
		sprays = 0,
		telegraphs = {},
		retryAt = 0,
		tracks = if isRig then {} else nil,
		combo = BossKit.Combo(),
		stage = 1,
		sinceSpray = 0,
	}
	model:SetAttribute("LifeKind", "Sal") -- BossLife.client poses him (moods, flinch, flash)
	if C.Lair and C.Lair.Enabled then
		local lair, bounds = SalLair.Build(home, C.Lair.DeckY)
		lair.Name = raft.Name
		lair:SetAttribute("RaftName", raft.Name)
		lair:SetAttribute("BossFightRaft", raft.Name)
		lair:SetAttribute("Home", home) -- AftermathService puts the aid shed on the roof next door (Config AFTERMATH.Aid.NextToLair)
		sal.lair = lair
		sal.bounds = bounds
	end
	setValve(sal, false)
	setState(sal, "Sleep")
	return sal
end

local function telegraph(sal: Sal, size: Vector3, cf: CFrame, shape: Enum.PartType, tell: number?): BasePart
	local part = Instance.new("Part")
	if tell then
		BossKit.Tell(part, tell) -- fills up until it lands (BossLife.client)
	end
	part.Name = "Telegraph"
	part.Shape = shape
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = RED
	part.Transparency = 0.45
	part:SetAttribute("RaftName", sal.raft.Name)
	part.Parent = sal.model
	table.insert(sal.telegraphs, part)
	return part
end

local function clearTelegraph(sal: Sal, part: BasePart)
	local i = table.find(sal.telegraphs, part)
	if i then
		table.remove(sal.telegraphs, i)
	end
	part:Destroy()
end

local function faceTo(sal: Sal, at: Vector3)
	local pos = sal.body.Position
	local dir = flat(at - pos)
	if dir.Magnitude > 0.5 then
		sal.body.CFrame = CFrame.lookAt(pos, pos + dir.Unit)
		local back = sal.body.CFrame * CFrame.new(0, VALVE_UP, VALVE_BACK) * CFrame.Angles(0, math.rad(90), 0)
		sal.valve.CFrame = back
	end
end

local function say(sal: Sal, moment: string)
	BossVoiceService.Say("BigSal", moment, sal.body)
end

local function hurt(sal: Sal, hum: Humanoid, amount: number)
	local targetPlayer = Players:GetPlayerFromCharacter(hum.Parent)
	if not targetPlayer or RaftService.GetPlayRaft(targetPlayer) ~= sal.raft then
		return
	end
	if not BossKit.CanHurt(hum) then
		return -- mid dodge roll
	end
	local was = hum.Health
	GearService.Hurt(hum, amount)
	if was > 0 and hum.Health <= 0 then
		say(sal, "PlayerDown")
	end
end

local function toss(sal: Sal, target: Player)
	local root = aliveRoot(target)
	if not root then
		return
	end
	say(sal, "Attack")
	anim(sal, "Toss")
	local at = root.Position - Vector3.new(0, 2.8, 0)
	faceTo(sal, at)
	-- Stage 3 (BOSS_LIFE.Phases): he throws two cans, the second at another crewmate (or beside the first one).
	local spots = { at }
	if sal.stage >= C.DoubleTossStage then
		local other: Vector3? = nil
		for _, p in fighters(sal) do
			local r = aliveRoot(p)
			if p ~= target and r then
				other = r.Position - Vector3.new(0, 2.8, 0)
				break
			end
		end
		local a = math.random() * math.pi * 2
		table.insert(spots, other or (at + Vector3.new(math.cos(a), 0, math.sin(a)) * (C.TossRadius * 2.2)))
	end
	local rings: { BasePart } = {}
	for _, spot in spots do
		table.insert(rings, telegraph(sal, Vector3.new(0.3, C.TossRadius * 2, C.TossRadius * 2), CFrame.new(spot) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder, C.Telegraph + 0.45))
	end
	task.wait(C.Telegraph)
	if sal.state ~= "Fight" then
		for _, ring in rings do
			clearTelegraph(sal, ring)
		end
		return
	end
	if not canCache then
		canCache = loadMesh(C.CanMeshId, C.CanTextureId)
	end
	local cans: { BasePart } = {}
	local tween: Tween? = nil
	for _, spot in spots do
		local can: BasePart = if canCache then canCache:Clone() else Instance.new("Part")
		can.Name = "TrashCan"
		can.Size = Vector3.new(3, 4, 3)
		can.Anchored = true
		can.CanCollide = false
		can.CFrame = sal.body.CFrame * CFrame.new(0, C.Size.Y / 2 + 2, 0)
		can.Parent = sal.model
		table.insert(cans, can)
		local tw = TweenService:Create(can, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(spot + Vector3.new(0, 2, 0)) * CFrame.Angles(0, math.random() * 6, 0.3),
		})
		tw:Play()
		tween = tw
	end
	if tween then
		tween.Completed:Wait()
	end
	for _, ring in rings do
		clearTelegraph(sal, ring)
	end
	for _, p in fighters(sal) do
		local r, hum = aliveRoot(p)
		if r and hum then
			for _, spot in spots do
				if (flat(r.Position) - flat(spot)).Magnitude <= C.TossRadius and math.abs(r.Position.Y - spot.Y) < 8 then
					hurt(sal, hum, C.TossDamage)
					break
				end
			end
		end
	end
	task.delay(2.5, function()
		for _, can in cans do
			can:Destroy()
		end
	end)
end

-- Stomp (Config HOOD_BOSS.StompRadius): he rises on his toes (Mood "Windup") while a red circle round his feet fills,
-- then crashes down: a shockwave hurts everyone in the circle. Walk out (or roll) to dodge it.
local function stomp(sal: Sal)
	say(sal, "Attack")
	local feet = sal.body.Position - Vector3.new(0, C.Size.Y / 2 - 0.2, 0)
	BossKit.Mood(sal.model, "Windup")
	local ring = telegraph(sal, Vector3.new(0.3, C.StompRadius * 2, C.StompRadius * 2), CFrame.new(feet) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder, C.StompTell)
	task.wait(math.max(C.StompTell, L.MinTell))
	clearTelegraph(sal, ring)
	if sal.state ~= "Fight" then
		return
	end
	BossKit.Wave(sal.model, feet, C.StompRadius, 0.35)
	for _, p in fighters(sal) do
		local r, hum = aliveRoot(p)
		if r and hum and (flat(r.Position) - flat(feet)).Magnitude <= C.StompRadius and math.abs(r.Position.Y - feet.Y) < 8 then
			hurt(sal, hum, C.StompDamage)
		end
	end
end

-- Belly Charge (Config HOOD_BOSS.Charge*; lair 2026-12-14: "fights that move, not static"): a red lane from him to a
-- player (kept on his roof, at most ChargeMax long) and a ring where he lands. He crouches (Mood "Windup": his Stomp
-- clip, which slams at 1.4 s), then thunders along the lane and lands with a shockwave. He stays where he lands.
local function charge(sal: Sal, target: Player)
	local root = aliveRoot(target)
	if not root then
		return
	end
	local from = sal.body.Position
	local feetY = from.Y - C.Size.Y / 2
	local dir = flat(root.Position - from)
	if dir.Magnitude < 4 then
		return
	end
	local dest = from + dir.Unit * math.min(dir.Magnitude, C.ChargeMax)
	local b = sal.bounds
	if b then -- stay on his roof
		local rel = sal.home:PointToObjectSpace(dest)
		rel = Vector3.new(math.clamp(rel.X, b.minX + 2, b.maxX - 2), 0, math.clamp(rel.Z, b.minZ + 2, b.maxZ - 2))
		dest = sal.home:PointToWorldSpace(rel)
	end
	dest = Vector3.new(dest.X, from.Y, dest.Z)
	local lane = flat(dest - from)
	if lane.Magnitude < 4 then
		return
	end
	say(sal, "Attack")
	faceTo(sal, dest)
	BossKit.Mood(sal.model, "Windup")
	local fy = feetY + 0.2
	local mid = Vector3.new((from.X + dest.X) / 2, fy, (from.Z + dest.Z) / 2)
	local laneCF = CFrame.lookAt(mid, mid + lane.Unit)
	local strip = telegraph(sal, Vector3.new(C.ChargeWidth, 0.3, lane.Magnitude), laneCF, Enum.PartType.Block, C.ChargeTell)
	local ring = telegraph(sal, Vector3.new(0.3, C.ChargeRadius * 2, C.ChargeRadius * 2), CFrame.new(dest.X, fy, dest.Z) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder, C.ChargeTell)
	task.wait(math.max(C.ChargeTell - C.ChargeSeconds, L.MinTell))
	if sal.state ~= "Fight" or sal.rising then
		clearTelegraph(sal, strip)
		clearTelegraph(sal, ring)
		return
	end
	-- the run: a heavy low hop along the lane
	local hit: { [Player]: boolean } = {}
	local t0 = os.clock()
	local look = CFrame.lookAt(Vector3.zero, lane.Unit)
	while sal.state == "Fight" and sal.model.Parent do
		local k = math.min(1, (os.clock() - t0) / C.ChargeSeconds)
		local pos = from:Lerp(dest, k) + Vector3.new(0, math.sin(k * math.pi) * 1.6, 0)
		sal.body.CFrame = CFrame.new(pos) * look
		sal.valve.CFrame = sal.body.CFrame * CFrame.new(0, VALVE_UP, VALVE_BACK) * CFrame.Angles(0, math.rad(90), 0)
		for _, p in fighters(sal) do
			local r, hum = aliveRoot(p)
			if r and hum and not hit[p] then
				local rel = laneCF:PointToObjectSpace(r.Position)
				local done = (rel.Z + lane.Magnitude / 2) / lane.Magnitude -- 0 at his start, 1 at the end
				if math.abs(rel.X) <= C.ChargeWidth / 2 and math.abs(rel.Y) < 8 and done <= k + 0.1 and done >= k - 0.35 then
					hit[p] = true
					hurt(sal, hum, C.ChargeDamage)
					if BossKit.CanHurt(hum) then
						remote:FireClient(p, "Push", lane.Unit * 30 + Vector3.new(0, 16, 0))
					end
				end
			end
		end
		if k >= 1 then
			break
		end
		task.wait()
	end
	clearTelegraph(sal, strip)
	clearTelegraph(sal, ring)
	if sal.state ~= "Fight" then
		return
	end
	sal.body.CFrame = CFrame.new(dest) * look
	sal.valve.CFrame = sal.body.CFrame * CFrame.new(0, VALVE_UP, VALVE_BACK) * CFrame.Angles(0, math.rad(90), 0)
	local land = Vector3.new(dest.X, feetY, dest.Z)
	BossKit.Wave(sal.model, land, C.ChargeRadius, 0.3)
	for _, p in fighters(sal) do
		local r, hum = aliveRoot(p)
		if r and hum and not hit[p] and (flat(r.Position) - flat(land)).Magnitude <= C.ChargeRadius and math.abs(r.Position.Y - land.Y) < 8 then
			hurt(sal, hum, C.ChargeDamage)
		end
	end
end

local function spray(sal: Sal, target: Player)
	local root = aliveRoot(target)
	if not root then
		return
	end
	say(sal, "Attack")
	anim(sal, "Spray")
	local from = sal.body.Position - Vector3.new(0, C.Size.Y / 2 - 0.3, 0)
	local dir = flat(root.Position - from)
	if dir.Magnitude < 1 then
		return
	end
	dir = dir.Unit
	faceTo(sal, from + dir)
	local y = root.Position.Y - 2.8
	local mid = Vector3.new(from.X, y, from.Z) + dir * (C.SprayLength / 2)
	local strip = telegraph(sal, Vector3.new(C.SprayWidth, 0.3, C.SprayLength), CFrame.lookAt(mid, mid + dir), Enum.PartType.Block, C.Telegraph)
	task.wait(C.Telegraph)
	clearTelegraph(sal, strip)
	if sal.state ~= "Fight" then
		return
	end
	-- The water: a quick white-blue jet along the strip.
	local jet = Instance.new("Part")
	jet.Name = "Hose"
	jet.Anchored = true
	jet.CanCollide = false
	jet.CanQuery = false
	jet.Material = Enum.Material.Glass
	jet.Color = Color3.fromRGB(190, 235, 255)
	jet.Transparency = 0.3
	jet.Size = Vector3.new(1.6, 1.6, C.SprayLength)
	jet.CFrame = CFrame.lookAt(mid + Vector3.new(0, 2.5, 0), mid + Vector3.new(0, 2.5, 0) + dir)
	jet.Parent = sal.model
	task.delay(0.6, function()
		jet:Destroy()
	end)
	local stripCF = CFrame.lookAt(mid, mid + dir)
	for _, p in fighters(sal) do
		local r, hum = aliveRoot(p)
		if r and hum then
			local rel = stripCF:PointToObjectSpace(r.Position)
			if math.abs(rel.X) <= C.SprayWidth / 2 and math.abs(rel.Z) <= C.SprayLength / 2 and math.abs(rel.Y) < 8
				and BossKit.CanHurt(hum) then -- a dodge roll slips under the jet (no push either)
				hurt(sal, hum, C.SprayDamage)
				remote:FireClient(p, "Push", dir * C.SprayPush + Vector3.new(0, 18, 0))
			end
		end
	end
	-- After a spray his tank is open: hit the glowing valve.
	sal.openUntil = os.clock() + C.ValveOpenSeconds
	BossKit.ComboReset(sal.combo)
	setValve(sal, true)
end

-- Between attacks (BOSS_LIFE.TauntChance): he shakes his fist (his Notice animation) or wipes his brow (BossLife.client).
local function taunt(sal: Sal)
	if math.random() < 0.5 then
		BossKit.Mood(sal.model, "Taunt")
		anim(sal, "Notice")
	else
		BossKit.Mood(sal.model, "Brow")
	end
	say(sal, "Taunt")
end

-- Health stages (BOSS_LIFE.Phases): at 66 % and 33 % he roars (no attack for RoarSeconds), then comes faster.
local function checkStage(sal: Sal): boolean
	local stage = BossKit.StageOf(sal.health / C.Health)
	if stage <= sal.stage then
		return false
	end
	sal.stage = stage
	sal.model:SetAttribute("Stage", stage)
	BossKit.Mood(sal.model, "Roar")
	sal.nextAttack = math.max(sal.nextAttack, os.clock() + L.RoarSeconds + 0.6)
	return true
end

local function reset(sal: Sal)
	for _, t in table.clone(sal.telegraphs) do
		clearTelegraph(sal, t)
	end
	sal.health = C.Health
	sal.saidLow = false
	sal.risen = false
	sal.rising = false
	sal.attackEvery = C.AttackEvery
	sal.stage = 1
	sal.sinceSpray = 0
	BossKit.ComboReset(sal.combo)
	sal.model:SetAttribute("Stage", nil)
	sal.model:SetAttribute("Phase", nil)
	sal.model:SetAttribute("Health", C.Health)
	for _, n in { "Surge", "SurgeSparks" } do
		local x = sal.body:FindFirstChild(n)
		if x then
			x:Destroy()
		end
	end
	sal.openUntil = 0
	setValve(sal, false)
	sal.body.CFrame = sal.home * CFrame.new(0, C.Size.Y / 2, 0)
	faceTo(sal, sal.home.Position + sal.home.LookVector)
	setState(sal, "Sleep")
	sal.retryAt = os.clock() + C.RetrySeconds
end

local function win(sal: Sal)
	local players = fighters(sal)
	for _, t in table.clone(sal.telegraphs) do
		clearTelegraph(sal, t)
	end
	setValve(sal, false)
	setState(sal, "Won")
	sal.model:SetAttribute("Phase", nil)
	sal.raft:SetAttribute("Beat_BigSal", true) -- run goal 👑 (Config.RUN_GOAL_BOSSES)
	local surge = sal.body:FindFirstChild("Surge")
	if surge then
		surge:Destroy()
	end
	local sparks = sal.body:FindFirstChild("SurgeSparks")
	if sparks then
		sparks:Destroy()
	end
	say(sal, "Beaten")
	-- He sits down: lower and a little smaller, tired.
	TweenService:Create(sal.body, TweenInfo.new(1.2), { CFrame = sal.body.CFrame * CFrame.new(0, -C.Size.Y * 0.18, 0) }):Play()
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") ~= true and RaftService.GetPlayRaft(p) == sal.raft then
			GearService.GrantPostBossShield(p)
		end
	end
	for _, p in players do
		for item, n in C.Reward do
			InventoryService.Add(p, item, n)
		end
		ShipsLogService.AddEntry(p, C.LogEntry)
		remote:FireClient(p, "Won", C.WinLine)
		-- Loot fountain (story.md §4-up idea 6): his reward bursts out of him and flies to you (BossHitArrow.client).
		remote:FireClient(p, "Fountain", sal.body.Position + Vector3.new(0, C.Size.Y / 2, 0), C.Reward)
	end
end

-- Comeback: he drinks from his tank, glows orange, shakes and gets back up while the orange bar fills.
-- The crew sees a short cutscene; after it (or after Skip) he is still getting up, then the fight goes on faster.
local function comeback(sal: Sal, by: Player)
	sal.risen = true
	sal.rising = true
	sal.saidLow = false
	for _, t in table.clone(sal.telegraphs) do
		clearTelegraph(sal, t)
	end
	setValve(sal, false)
	sal.model:SetAttribute("Phase", 2)
	say(sal, "Comeback")
	CutsceneService.PlayForCrew(by, C.ComebackCutscene, sal.home)
	local glow = Instance.new("PointLight")
	glow.Name = "Surge"
	glow.Color = Color3.fromRGB(255, 140, 40)
	glow.Range = 22
	glow.Brightness = 4
	glow.Parent = sal.body
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "SurgeSparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 110, 30))
	sparks.LightEmission = 0.8
	sparks.Size = NumberSequence.new(0.5, 0)
	sparks.Lifetime = NumberRange.new(0.6, 1.2)
	sparks.Rate = 40
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Parent = sal.body
	local start = sal.body.CFrame
	local target = math.floor(C.Health * C.ComebackShare)
	local t0 = os.clock()
	while sal.state == "Fight" and sal.model.Parent do
		local k = math.min(1, (os.clock() - t0) / C.ComebackRegenSeconds)
		sal.health = math.floor(target * k)
		sal.model:SetAttribute("Health", sal.health)
		-- Shaking and rising a little, like he's pulling himself up.
		local t = os.clock()
		sal.body.CFrame = start * CFrame.new(math.sin(t * 38) * 0.2 * (1 - k), math.sin(k * math.pi) * 1.4, 0)
		if k >= 1 then
			break
		end
		task.wait(0.05)
	end
	sal.body.CFrame = start
	sparks.Rate = 10
	sal.attackEvery = C.AttackEvery * C.ComebackFaster
	sal.nextAttack = os.clock() + 1.5
	sal.rising = false
end

local function fightLoop(sal: Sal)
	while sal.state == "Fight" and sal.model.Parent do
		local list = fighters(sal)
		if #list == 0 then
			reset(sal)
			return
		end
		syncFighters(sal)
		local now = os.clock()
		if sal.valve:GetAttribute("Open") == true and now > sal.openUntil then
			setValve(sal, false)
		end
		if now >= sal.nextAttack and not sal.rising and sal.valve:GetAttribute("Open") ~= true then
			local target = list[math.random(1, #list)]
			-- Three attacks (alive fight 2026-12-11): the spray opens the valve and comes at least every SprayEvery
			-- attacks (first attack too), so a fight is never too long; otherwise a toss or a stomp.
			-- Lair (2026-12-14): a Belly Charge moves him round his roof (more often when the target keeps away).
			local roll = math.random()
			local troot = aliveRoot(target)
			local far = troot ~= nil and (flat(troot.Position) - flat(sal.body.Position)).Magnitude > C.StompRadius + 4
			local chargeShare = if sal.bounds then (if far then C.ChargeChance * 1.6 else C.ChargeChance) else 0
			if sal.sprays == 0 or sal.sinceSpray + 1 >= C.SprayEvery or roll < 0.3 then
				sal.sprays += 1
				sal.sinceSpray = 0
				spray(sal, target)
			elseif math.random() < chargeShare then
				sal.sinceSpray += 1
				charge(sal, target)
			elseif roll < 0.65 or far then
				sal.sinceSpray += 1
				toss(sal, target)
			else
				sal.sinceSpray += 1
				stomp(sal)
			end
			local gap = (sal.attackEvery or C.AttackEvery) * BossKit.Speed(sal.stage)
			sal.nextAttack = os.clock() + gap
			if sal.state == "Fight" and math.random() < L.TauntChance and sal.valve:GetAttribute("Open") ~= true then
				task.delay(math.min(0.6, gap * 0.25), function()
					if sal.state == "Fight" and not sal.rising and sal.valve:GetAttribute("Open") ~= true then
						taunt(sal)
					end
				end)
			end
		end
		task.wait(0.2)
	end
end

-- Brother A 2026-12-10: "make boss look busy until spotting avatar in cut scene". The intro opens on Sal still
-- watering his plants (Busy); NoticeDelay seconds in (the cutscene's close-up) he spots the crew: the Notice
-- animation (jumps, points, stomps), a ❗ over him (CreatureLife.client) and his wake line, then the fight starts.
local function wake(sal: Sal, by: Player?)
	if sal.state ~= "Sleep" or sal.waking or os.clock() < sal.retryAt then
		return
	end
	sal.waking = true
	if by then
		CutsceneService.PlayForCrew(by, C.IntroCutscene, sal.home)
	end
	task.delay(if by then C.NoticeDelay else 0, function()
		sal.waking = nil
		if not sal.model.Parent or sal.state ~= "Sleep" then
			return
		end
		if by then
			local root = aliveRoot(by)
			if root then
				faceTo(sal, root.Position)
			end
		end
		anim(sal, "Notice")
		sal.sprays = 0
		sal.nextAttack = os.clock() + C.FirstAttackDelay
		setState(sal, "Fight")
		say(sal, "Wake")
		task.spawn(fightLoop, sal)
	end)
end

local function isFiniteVec3(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6
end

local function isValidSalPart(sal: Sal, part: any): boolean
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part:IsDescendantOf(sal.model) then
		return false
	end
	local n = part.Name
	return n ~= "Telegraph" and n ~= "TrashCan" and n ~= "Hose"
end

local function onRequest(player: Player, action: any, hitPart: any?, hitPos: any?)
	if typeof(action) ~= "string" or action ~= "Hit" then
		return
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or not CanAct.Check(player) then
		return -- lobby, cutscene, down, or dead: hands off
	end
	local raft = RaftService.GetPlayRaft(player)
	local sal = raft and sals[raft]
	if not sal or sal.state ~= "Fight" then
		return
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	if not gun and now - (lastHit[player] or -math.huge) < C.HitCooldown then
		return
	end
	if not gun then
		lastHit[player] = now
	end
	local root = aliveRoot(player)
	if not root then
		remote:FireClient(player, "Hit", false, "dead")
		return
	end
	if sal.rising then
		remote:FireClient(player, "Hit", false, "closed")
		return
	end
	local bodyPos = sal.model:GetPivot().Position
	local validPart: BasePart? = if isValidSalPart(sal, hitPart) then (hitPart :: BasePart) else nil
	local hitAt: Vector3
	if gun then
		hitAt = if isFiniteVec3(hitPos) then (hitPos :: Vector3) else (if validPart then validPart.Position else bodyPos)
	else
		-- Never trust client-sent hitPos (prevents spoofed headshot height or NaN/Inf payloads)
		hitAt = if validPart then validPart.Position else bodyPos
	end
	if not gun and (root.Position - bodyPos).Magnitude > C.HitRange + 8 and (root.Position - hitAt).Magnitude > C.HitRange + 8 then
		remote:FireClient(player, "Hit", false, "too far")
		return
	end
	-- Direct body, limb & headshot crit combat (zero weak-spot circle waiting):
	local isHead = (validPart ~= nil and string.find(string.lower(validPart.Name), "head") ~= nil)
		or (gun ~= nil and hitAt.Y > bodyPos.Y + 4.5)
	local baseDmg = GearService.Damage(player, C.HitDamage, "Boss", 2)
	local damage = math.round(baseDmg * (if isHead then 1.5 else 1))
	sal.health = math.max(0, sal.health - damage)
	sal.model:SetAttribute("Health", sal.health)
	HitMarkerService.Show(player, hitAt, damage, nil, isHead)
	remote:FireClient(player, "Hit", true, if isHead then "crit" else "hit")
	if sal.health > 0 then
		-- Sustained damage or interrupting his wind-up staggers him with recoil & brief stun
		local interrupting = sal.model:GetAttribute("Mood") == "Windup"
		if not checkStage(sal) and (interrupting or BossKit.ComboHit(sal.combo)) then
			local CB = L.Combo
			sal.nextAttack = math.max(sal.nextAttack, os.clock() + CB.StaggerSeconds)
			BossKit.Mood(sal.model, "Stagger")
		end
	end
	if sal.health <= 0 and C.Comeback and not sal.risen then
		task.spawn(comeback, sal, player)
	elseif sal.health <= 0 then
		win(sal)
	elseif not sal.saidLow and sal.health <= C.Health * BossVoices.LowShare then
		sal.saidLow = true
		say(sal, "Low")
	else
		say(sal, "Hurt")
	end
end

-- Watching: make Sal for each raft once its origin is known; wake him on a break-in or when someone walks up.
-- One Sal per raft, guarded (double-spawn fix 2026-12-13, docs/lessons.md): build() yields (his rig meshes load
-- with CreateMeshPartAsync), and ensure() runs from both the deferred first look and the raft's OriginZ change.
-- Two calls used to pass the "no Sal yet" check and both built one. Now: only one build per raft at a time
-- (building), a build that finishes after the raft moved or went away is thrown out (gens), and before the new
-- Sal goes into the world any other Sal model for that raft is removed.
local building: { [Model]: boolean } = {}
local gens: { [Model]: number } = {}

local function ensure(raft: Model)
	if sals[raft] or building[raft] or not raft.Parent then
		return
	end
	building[raft] = true
	local myGen = gens[raft] or 0
	local ok, sal = pcall(build, raft)
	building[raft] = nil
	if not ok then
		warn("[HoodBossService] build failed", sal)
		return
	end
	if not sal then
		return
	end
	if sals[raft] or not raft.Parent or (gens[raft] or 0) ~= myGen then
		drop(sal)
		if raft.Parent and not sals[raft] then
			task.defer(ensure, raft) -- his home moved while he was being built: build him at the new one
		end
		return
	end
	for _, m in folder:GetChildren() do
		if m:GetAttribute("RaftName") == raft.Name then
			m:Destroy()
		end
	end
	sals[raft] = sal
	-- Scale up Big Sal (~1.38x) so he feels genuinely towering on his scaled-up roof lair
	pcall(function()
		sal.model:ScaleTo(sal.model:GetScale() * 1.38)
	end)
	sal.model.Parent = folder
	if sal.lair and lairFolder then
		for _, m in lairFolder:GetChildren() do
			if m:GetAttribute("RaftName") == raft.Name then
				m:Destroy()
			end
		end
		sal.lair.Parent = lairFolder
	end
end

function HoodBossService.Init()
	if not C.Enabled then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "HoodBosses"
	folder.Parent = workspace
	if C.Lair and C.Lair.Enabled then
		local lf = Instance.new("Folder")
		lf.Name = "SalLairs" -- his roof per crew raft (SalLair)
		lf.Parent = workspace
		lairFolder = lf
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "HoodBoss"
	remote.Parent = remotes
	-- Direct hit detection on ANY part of Big Sal's body, head, or limbs (guns, Blorp Blaster, melee)
	ShotNow.Register("HoodBoss", function(inst: Instance): Instance?
		for _, sal in sals do
			if inst:IsDescendantOf(sal.model) then
				return inst
			end
		end
		return nil
	end, function(player: Player, target: Instance, at: Vector3)
		local raft = RaftService.GetPlayRaft(player)
		local sal = raft and sals[raft]
		if sal and target:IsDescendantOf(sal.model) then
			onRequest(player, "Hit", target, at)
		end
	end)
end

function HoodBossService.Start()
	if not C.Enabled then
		return
	end
	remote.OnServerEvent:Connect(function(player: Player, action: any, hitPart: any)
		onRequest(player, action, hitPart, nil)
	end)
	local rafts = workspace:WaitForChild("Rafts")
	local function watch(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.defer(ensure, raft)
		raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
			gens[raft :: Model] = (gens[raft :: Model] or 0) + 1
			local old = sals[raft :: Model]
			if old then
				drop(old)
				sals[raft :: Model] = nil
			end
			ensure(raft :: Model)
		end)
	end
	for _, r in rafts:GetChildren() do
		watch(r)
	end
	rafts.ChildAdded:Connect(watch)
	rafts.ChildRemoved:Connect(function(r)
		gens[r :: Model] = (gens[r :: Model] or 0) + 1
		local sal = sals[r :: Model]
		if sal then
			drop(sal)
			sals[r :: Model] = nil
		end
	end)
	-- A break-in at the Courts wakes him (his crates).
	local spots = workspace:WaitForChild("LootSpots")
	local function watchSpot(spot: Instance)
		if spot:GetAttribute("Place") ~= C.Place then
			return
		end
		spot:GetAttributeChangedSignal("HitCount"):Connect(function()
			local raft = workspace.Rafts:FindFirstChild(spot:GetAttribute("RaftName") :: string)
			local sal = raft and sals[raft :: Model]
			if sal then
				local by: Player? = nil
				for _, p in Players:GetPlayers() do
					if RaftService.GetPlayRaft(p) == raft then
						local root = aliveRoot(p)
						if root and (root.Position - (spot :: BasePart).Position).Magnitude < 40 then
							by = p
						end
					end
				end
				wake(sal, by)
			end
		end)
	end
	for _, s in spots:GetChildren() do
		watchSpot(s)
	end
	spots.ChildAdded:Connect(watchSpot)
	-- Walking right up to him wakes him too.
	task.spawn(function()
		while true do
			task.wait(0.5)
			for raft, sal in sals do
				if sal.state == "Sleep" then
					for _, p in Players:GetPlayers() do
						if RaftService.GetPlayRaft(p) == raft then
							local root = aliveRoot(p)
							if root and (root.Position - sal.body.Position).Magnitude <= C.WakeRange then
								wake(sal, p)
								break
							end
						end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
		for _, set in activeFighters do
			set[p] = nil
		end
	end)
end

return HoodBossService
