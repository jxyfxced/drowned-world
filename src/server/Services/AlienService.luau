--!strict
-- The Deep Lights (aliens; story.md "The Deep Lights"; brother A 2026-12-10: "popular monsters that most of the popular
-- games have (like aliens) should be added"; Config.ALIENS). On set nights (Config.RAID_DAYS.Aliens, shared RaidDays) a
-- glowing saucer rises out of the sea near a crew raft, flies over the deck and:
--   Hover: a cyan beam shines down and drops Deeplings (MutantService line "Deepling") onto the deck, up to MaxAliens.
--   Tell:  its core turns red and it shakes for TellSeconds ...
--   Dip:   ... then it drops low over the deck for DipSeconds: hit its core with your weapon (Remotes.Alien "Hit").
--   Alive fight (2026-12-11, Config.BOSS_LIFE): while it hovers it also attacks between drops: Zap (a red circle
--   follows a crewmate, then a beam), Laser (a red strip across the deck, then a laser), Rain (stage 3: a zap circle on
--   everyone). At 66 % / 33 % health Mood "Roar"; 3 hits in a row Mood "Stagger" and it stays dipped longer; taunts
--   (Mood "Taunt") between attacks. Model attribute LifeKind = "Saucer" (BossLife.client poses it).
-- At 0 health it wobbles off into the sky and every crewmate on the raft gets Coins. At dawn it leaves and its
-- Deeplings go back into the sea. The server moves it (anchored parts, tweened) in workspace.Aliens; attributes:
-- RaftName, State ("Rise" | "Hover" | "Tell" | "Dip" | "Beaten" | "Leave"), Health, MaxHealth.
-- Remotes.Alien  client -> server: ("Hit", saucer)   server -> client: ("Arrive", saucer) | ("Hit", ok, what)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local AssetService = game:GetService("AssetService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local RaidDays = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidDays"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local MutantService = require(script.Parent:WaitForChild("MutantService"))
local CutsceneService = require(script.Parent:WaitForChild("CutsceneService")) :: any
local BossKit = require(((script.Parent :: Instance).Parent :: Instance):WaitForChild("BossKit")) -- alive fights (Config.BOSS_LIFE)

local AlienService = {}

local A = Config.ALIENS
local L = Config.BOSS_LIFE
-- Per saucer (alive fight 2026-12-11): hits in a row, its health stage, extra dip seconds from a stagger, and no
-- attack before pauseUntil (a roar or a stagger).
type Life = { combo: BossKit.Combo, stage: number, bonus: number, pauseUntil: number }
local lives: { [Model]: Life } = {}
local function lifeOf(m: Model): Life
	local l = lives[m]
	if not l then
		l = { combo = BossKit.Combo(), stage = 1, bonus = 0, pauseUntil = 0 }
		lives[m] = l
		m:SetAttribute("LifeKind", "Saucer") -- BossLife.client poses it (moods, flinch, blinking lights)
		m.Destroying:Connect(function()
			lives[m] = nil
		end)
	end
	return l :: Life
end
local remote: RemoteEvent
local folder: Folder
local saucers: { [Model]: Model } = {} -- raft -> saucer
local rolled: { [Model]: boolean } = {} -- raft -> this night's roll is done
local lastHit: { [Player]: number } = {}
local meshTemplate: MeshPart? | false = nil
local motherTemplate: MeshPart? | false = nil
local motherships: { [Model]: Model } = {} -- raft -> its mothership in the sky this night
local escorts: { [Model]: { Model } } = {} -- raft -> this night's three saucers (the one over the deck too)
local orbit: { [Model]: { centre: Vector3, slot: number } } = {} -- saucers circling a raft right now

local CYAN = Color3.fromRGB(90, 235, 255)
local RED = Color3.fromRGB(255, 70, 60)

local function crewOf(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft and p:GetAttribute("InLobby") ~= true then -- the Dock is safe
			table.insert(list, p)
		end
	end
	return list
end

local function centreOf(raft: Model): Vector3?
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) == "number" and typeof(oz) == "number" then
		return Vector3.new(ox, Config.RAFT_DECK_Y + Config.RAFT_PIECE_THICKNESS / 2, oz)
	end
	return nil
end

local function look(): BasePart
	if meshTemplate == nil and A.Mesh ~= "" then
		local ok, m = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. A.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and m then
			if A.Texture ~= "" then
				m.TextureContent = Content.fromUri("rbxassetid://" .. A.Texture)
			end
			m.Size = A.Size
			meshTemplate = m
		else
			meshTemplate = false
			LookRetry.Later("Alien", function() -- try again later (a new asset can still be processing)
				if meshTemplate == false then
					meshTemplate = nil
				end
			end)
		end
	end
	if meshTemplate then
		return (meshTemplate :: MeshPart):Clone()
	end
	local disc = Instance.new("Part") -- stand-in: a flat teal disc
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(3, A.Size.X, A.Size.Z)
	disc.Color = Color3.fromRGB(40, 110, 120)
	disc.Material = Enum.Material.Metal
	return disc
end

-- The mothership (brother A 2026-12-10 "include mothership too"): a huge glowing jellyfish ship that sinks out of
-- the clouds far off over the bay, turns slowly and sends the saucer out of its hatch. Anchored look only.
local function makeMother(raft: Model, at: Vector3): Model
	local M = A.Mother
	if motherTemplate == nil then
		local ok, m = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. M.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and m then
			m.TextureContent = Content.fromUri("rbxassetid://" .. M.Texture)
			motherTemplate = m
		else
			motherTemplate = false
			LookRetry.Later("Mother", function() -- try again later (a new asset can still be processing)
				if motherTemplate == false then
					motherTemplate = nil
				end
			end)
		end
	end
	local model = Instance.new("Model")
	model.Name = "Mothership"
	local body: BasePart
	if motherTemplate then
		body = (motherTemplate :: MeshPart):Clone()
	else
		body = Instance.new("Part")
		body.Shape = Enum.PartType.Cylinder
		body.Color = Color3.fromRGB(70, 60, 120)
		body.Material = Enum.Material.Metal
	end
	body.Name = "Body"
	body.Size = M.Size
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch = true, false, false, false
	body.CastShadow = false
	body.CFrame = CFrame.new(at + Vector3.new(0, 220, 0))
	body.Parent = model
	local hatch = Instance.new("Part")
	hatch.Name = "Hatch"
	hatch.Shape = Enum.PartType.Ball
	hatch.Size = Vector3.one * M.Size.X * 0.18
	hatch.Material = Enum.Material.Neon
	hatch.Color = CYAN
	hatch.Anchored, hatch.CanCollide, hatch.CanQuery, hatch.CanTouch = true, false, false, false
	hatch.CFrame = body.CFrame * CFrame.new(0, -M.Size.Y * 0.42, 0)
	hatch.Parent = model
	local glow = Instance.new("PointLight")
	glow.Color = CYAN
	glow.Range = 60
	glow.Brightness = 4
	glow.Parent = hatch
	model.PrimaryPart = body
	model:SetAttribute("RaftName", raft.Name)
	model.Parent = folder
	return model
end

local function make(raft: Model, at: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "DeepLight"
	local body = look()
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CFrame = CFrame.new(at)
	body.Parent = m
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.one * 3.4
	core.Material = Enum.Material.Neon
	core.Color = CYAN
	core.Anchored = true
	core.CanCollide = false
	core.CFrame = body.CFrame * CFrame.new(0, -A.Size.Y / 2 + 0.6, 0)
	core.Parent = m
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = CYAN
	light.Range = 40
	light.Brightness = 3
	light.Parent = core
	local beam = Instance.new("Part")
	beam.Name = "Beam"
	beam.Shape = Enum.PartType.Cylinder
	beam.Material = Enum.Material.Neon
	beam.Color = CYAN
	beam.Transparency = 1
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CastShadow = false
	beam.Size = Vector3.new(A.Height, 14, 14)
	beam.CFrame = core.CFrame * CFrame.new(0, -A.Height / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
	beam.Parent = m
	local hum = Instance.new("Sound")
	hum.Name = "Hum"
	hum.SoundId = A.HumSound
	hum.Looped = true
	hum.Volume = 0.5
	hum.PlaybackSpeed = 0.6
	hum.RollOffMaxDistance = 220
	hum.Parent = body
	m.PrimaryPart = body
	m:SetAttribute("RaftName", raft.Name)
	local hp = A.Health + A.HealthPerCrew * math.max(0, #crewOf(raft) - 1)
	m:SetAttribute("Health", hp)
	m:SetAttribute("MaxHealth", hp)
	m.Parent = folder
	lifeOf(m)
	hum:Play()
	return m
end

-- Moves the whole saucer (body, core, beam) to `to` over `seconds`.
local function fly(m: Model, to: Vector3, seconds: number, style: Enum.EasingStyle?)
	local v = Instance.new("CFrameValue")
	v.Value = m:GetPivot()
	local conn = v.Changed:Connect(function(cf: CFrame)
		if m.Parent then
			m:PivotTo(cf)
		end
	end)
	local t = TweenService:Create(v, TweenInfo.new(seconds, style or Enum.EasingStyle.Sine), { Value = CFrame.new(to) * CFrame.Angles(0, os.clock() % 6, 0) })
	t:Play()
	t.Completed:Wait()
	conn:Disconnect()
	v:Destroy()
end

local function setState(m: Model, state: string)
	m:SetAttribute("State", state)
	local core = m:FindFirstChild("Core") :: BasePart?
	local beam = m:FindFirstChild("Beam") :: BasePart?
	if core then
		core.Color = if state == "Tell" or state == "Dip" then RED else CYAN
		local glow = core:FindFirstChild("Glow") :: PointLight?
		if glow then
			glow.Color = core.Color
		end
	end
	if beam then
		beam.Transparency = if state == "Hover" then 0.78 else 1
	end
end

local function alive(m: Model): boolean
	return m.Parent ~= nil and m:GetAttribute("State") ~= "Beaten" and m:GetAttribute("State") ~= "Leave"
end

local function stageFor(raft: Model): number
	local day = 1
	for _, p in crewOf(raft) do
		local d = p:GetAttribute("RunDay")
		if typeof(d) == "number" then
			day = math.max(day, d)
		end
	end
	local top = if day >= A.Stage3Day then 3 elseif day >= A.Stage2Day then 2 else 1
	return math.random(1, top)
end

-- Takes one saucer home: back into the mothership's hatch (or up into the sky) and gone.
local function sendHome(raft: Model, m: Model)
	orbit[m] = nil
	local mother = motherships[raft]
	task.spawn(function()
		local p = m:GetPivot().Position
		if mother and mother.Parent then
			local hatch = mother:FindFirstChild("Hatch") :: BasePart?
			fly(m, if hatch then hatch.Position else mother:GetPivot().Position, 4, Enum.EasingStyle.Quad)
		else
			fly(m, p + Vector3.new(math.random(-40, 40), 140, math.random(-40, 40)), 2.5, Enum.EasingStyle.Quad)
		end
		m:Destroy()
	end)
end

-- The mothership pulls back up into the clouds once none of its saucers are left.
local function motherLeave(raft: Model)
	local mother = motherships[raft]
	if not mother then
		return
	end
	motherships[raft] = nil
	task.spawn(function()
		task.wait(4.2) -- the last saucer gets home first
		local from = mother:GetPivot()
		for i = 1, 40 do
			mother:PivotTo(from * CFrame.new(0, i * i * 0.15, 0))
			task.wait(0.05)
		end
		mother:Destroy()
	end)
end

-- One saucer is done (beaten, or dawn): it goes home and its Deeplings go back into the sea.
local function leave(raft: Model, m: Model, why: string)
	setState(m, why)
	MutantService.Clear("Alien_" .. raft.Name)
	sendHome(raft, m)
	if saucers[raft] == m then
		saucers[raft] = nil
	end
end

-- The whole raid ends (dawn, raft gone): every saucer and the mothership leave.
local function endRaid(raft: Model)
	local m = saucers[raft]
	if m then
		leave(raft, m, "Leave")
	end
	for _, e in escorts[raft] or {} do
		if e.Parent and alive(e) then
			setState(e, "Leave")
			sendHome(raft, e)
		end
	end
	escorts[raft] = nil
	motherLeave(raft)
end

-- Where a circling saucer wants to be: its slot on a ring round the raft, the ring slowly turning.
local function slotPos(o: { centre: Vector3, slot: number }, now: number): Vector3
	local a = o.slot * math.pi * 2 / A.Trio.Count + now * A.Trio.Spin
	return o.centre + Vector3.new(math.cos(a) * A.Trio.Radius, A.Height + math.sin(now * 1.4 + o.slot * 2) * 1.5, math.sin(a) * A.Trio.Radius)
end

-- Its attacks (alive fight 2026-12-11; Config.ALIENS Zap*/Laser*). Red warnings lie in workspace.Aliens (loose parts,
-- so moving the saucer never drags them) and fill up (BossKit.Tell). Crew on the raft in the shape get hurt, unless
-- they dodge-roll.
local function tellPart(size: Vector3, cf: CFrame, shape: Enum.PartType, seconds: number, sound: string?): BasePart
	local p = Instance.new("Part")
	p.Name = "SaucerTell"
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 40, 30)
	p.Transparency = 0.45
	BossKit.Tell(p, seconds)
	if sound then
		p:SetAttribute("TellSound", sound) -- the landing sound (BossLife.client), instead of the thump
	end
	p.Parent = folder
	return p
end

local function hurtIf(raft: Model, inside: (Vector3) -> boolean, damage: number)
	for _, p in crewOf(raft) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and hum and hum.Health > 0 and inside(root.Position) and BossKit.CanHurt(hum) then
			GearService.Hurt(hum, damage)
		end
	end
end

local function circleAt(at: Vector3, deckY: number): CFrame
	return CFrame.new(at.X, deckY + 0.15, at.Z) * CFrame.Angles(0, 0, math.pi / 2)
end

-- A cyan beam from the core down to a spot for a moment (look only).
local function beamTo(m: Model, at: Vector3)
	local core = m:FindFirstChild("Core") :: BasePart?
	local from = if core then core.Position else m:GetPivot().Position
	local b = Instance.new("Part")
	b.Name = "Zap"
	b.Anchored, b.CanCollide, b.CanTouch, b.CanQuery, b.CastShadow = true, false, false, false, false
	b.Material = Enum.Material.Neon
	b.Color = Color3.fromRGB(150, 250, 255)
	b.Transparency = 0.15
	b.Size = Vector3.new(1.6, 1.6, math.max((at - from).Magnitude, 1))
	b.CFrame = CFrame.lookAt((from + at) / 2, at)
	b.Parent = folder
	task.delay(0.3, function()
		b:Destroy()
	end)
end

-- Zap: a red circle follows one crewmate, stops, fills; then the beam. Rain (stage 3): a circle on everyone at once.
local function zap(raft: Model, m: Model, centre: Vector3, rain: boolean)
	local crew = {}
	for _, p in crewOf(raft) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and r:IsA("BasePart") and (r.Position - centre).Magnitude < 80 then
			table.insert(crew, p)
		end
	end
	if #crew == 0 then
		return
	end
	local targets = if rain then crew else { crew[math.random(1, #crew)] }
	local spots: { Vector3 } = {}
	local tells: { BasePart } = {}
	for i, p in targets do
		local r = (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
		spots[i] = r.Position
		tells[i] = tellPart(Vector3.new(0.2, A.ZapRadius * 2, A.ZapRadius * 2), circleAt(r.Position, centre.Y), Enum.PartType.Cylinder, A.ZapTell, "BossZap")
	end
	if not rain then -- the single zap follows its target, then stops: step out
		local p = targets[1]
		local t0 = os.clock()
		while os.clock() - t0 < A.ZapTrack and alive(m) do
			task.wait(0.05)
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				spots[1] = r.Position
				tells[1].CFrame = circleAt(r.Position, centre.Y)
			end
		end
		task.wait(math.max(A.ZapTell - A.ZapTrack, L.MinTell * 0.5))
	else
		task.wait(math.max(A.ZapTell, L.MinTell))
	end
	for _, t in tells do
		t:Destroy()
	end
	if not alive(m) then
		return
	end
	for _, at in spots do
		beamTo(m, Vector3.new(at.X, centre.Y, at.Z))
	end
	hurtIf(raft, function(pos: Vector3): boolean
		for _, at in spots do
			if Vector3.new(pos.X - at.X, 0, pos.Z - at.Z).Magnitude <= A.ZapRadius and math.abs(pos.Y - centre.Y) < 10 then
				return true
			end
		end
		return false
	end, A.ZapDamage)
end

-- Laser: a red strip across the deck fills up, then a red-hot laser burns along it for LaserSeconds.
local function laser(raft: Model, m: Model, centre: Vector3)
	local a = math.random() * math.pi
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	local length = math.max(A.DeckHalf.X, A.DeckHalf.Y) * 2 + 12
	local mid = Vector3.new(centre.X, centre.Y + 0.15, centre.Z)
	local strip = tellPart(Vector3.new(A.LaserWidth, 0.2, length), CFrame.lookAt(mid, mid + dir), Enum.PartType.Block, A.LaserTell, "BossZap")
	task.wait(math.max(A.LaserTell, L.MinTell))
	strip:Destroy()
	if not alive(m) then
		return
	end
	local burn = Instance.new("Part")
	burn.Name = "Laser"
	burn.Anchored, burn.CanCollide, burn.CanTouch, burn.CanQuery, burn.CastShadow = true, false, false, false, false
	burn.Material = Enum.Material.Neon
	burn.Color = Color3.fromRGB(255, 90, 110)
	burn.Transparency = 0.1
	burn.Size = Vector3.new(A.LaserWidth * 0.4, 2, length)
	burn.CFrame = CFrame.lookAt(mid + Vector3.new(0, 1, 0), mid + Vector3.new(0, 1, 0) + dir)
	burn.Parent = folder
	beamTo(m, mid)
	local hit: { [Player]: boolean } = {}
	local t0 = os.clock()
	while os.clock() - t0 < A.LaserSeconds and alive(m) do
		for _, p in crewOf(raft) do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hit[p] and root and root:IsA("BasePart") and hum and hum.Health > 0 and BossKit.CanHurt(hum) then
				local rel = Vector3.new(root.Position.X - mid.X, 0, root.Position.Z - mid.Z)
				local along = rel:Dot(dir)
				if math.abs(along) <= length / 2 and (rel - dir * along).Magnitude <= A.LaserWidth / 2
					and math.abs(root.Position.Y - centre.Y) < 10 then
					hit[p] = true
					GearService.Hurt(hum, A.LaserDamage)
				end
			end
		end
		task.wait(0.05)
	end
	burn:Destroy()
end

local function waitPause(m: Model)
	local l = lifeOf(m)
	while alive(m) and os.clock() < l.pauseUntil do
		task.wait(0.1)
	end
end

-- The active saucer's fight over the deck: drop Deeplings, warn, dip, rise; until beaten or dawn.
local function fight(raft: Model, m: Model, centre: Vector3, dropNow: boolean)
	local group = "Alien_" .. raft.Name
	local area = { cf = CFrame.new(centre), half = A.DeckHalf }
	local function drop()
		if MutantService.Alive(group) < A.MaxAliens then
			local at = Vector2.new((math.random() * 2 - 1) * A.DeckHalf.X * 0.6, (math.random() * 2 - 1) * A.DeckHalf.Y * 0.6)
			MutantService.Spawn("Deepling", stageFor(raft), area, group, at)
		end
	end
	saucers[raft] = m
	orbit[m] = nil
	for _, p in crewOf(raft) do
		remote:FireClient(p, "Arrive", m)
	end
	if dropNow then -- skipped the cutscene: straight over the deck, first alien at once
		m:PivotTo(CFrame.new(centre + Vector3.new(0, A.Height, 0)))
	else
		setState(m, "Rise")
		fly(m, centre + Vector3.new(0, A.Height, 0), 2)
	end
	if alive(m) then
		setState(m, "Hover")
		drop() -- the first alien (the cutscene's last shot)
		task.wait(A.DropEvery)
	end
	local life = lifeOf(m)
	local turn = 0
	while alive(m) and workspace:GetAttribute("IsNight") == true and raft.Parent do
		setState(m, "Hover")
		local hoverEnd = os.clock() + A.HoverSeconds
		while os.clock() < hoverEnd and alive(m) do
			drop()
			waitPause(m)
			if not alive(m) then break end
			-- An attack between drops (alive fight): zap, laser, and from stage 3 sometimes a rain of zaps.
			turn += 1
			if life.stage >= 3 and turn % 3 == 0 then
				zap(raft, m, centre, true)
			elseif turn % 2 == 1 then
				zap(raft, m, centre, false)
			else
				laser(raft, m, centre)
			end
			if alive(m) and math.random() < L.TauntChance then
				BossKit.Mood(m, "Taunt") -- it wobbles like it's laughing, lights blink
			end
			task.wait(A.DropEvery * BossKit.Speed(life.stage))
		end
		if not alive(m) then break end
		setState(m, "Tell")
		local p0 = m:GetPivot()
		for i = 1, math.floor(A.TellSeconds / 0.1) do
			if not alive(m) then break end
			m:PivotTo(p0 * CFrame.new(math.sin(i * 2.2) * 0.4, 0, math.cos(i * 1.7) * 0.4))
			task.wait(0.1)
		end
		if not alive(m) then break end
		fly(m, centre + Vector3.new(0, A.DipHeight, 0), 0.8, Enum.EasingStyle.Back)
		setState(m, "Dip")
		local dipEnd = os.clock() + A.DipSeconds
		life.bonus = 0
		BossKit.ComboReset(life.combo)
		while os.clock() < dipEnd + life.bonus and alive(m) do
			task.wait(0.2)
		end
		if not alive(m) then break end
		setState(m, "Rise")
		fly(m, centre + Vector3.new(0, A.Height, 0), 1.2)
	end
end

-- An alien night (brother A 2026-12-10, story.md 4e "The arrival cutscene"): the crew watches the mothership come
-- down and drop three saucers that circle the raft; the first one comes over the deck and drops the first alien.
-- Skipping (the whole crew) jumps straight to that drop. Then the saucers take turns over the deck.
local function run(raft: Model)
	local centre = centreOf(raft)
	if not centre or saucers[raft] or escorts[raft] then
		return
	end
	local a = math.random() * math.pi * 2
	local mAt = centre + Vector3.new(math.cos(a) * A.Mother.Dist, A.Mother.Height, math.sin(a) * A.Mother.Dist)
	local crew = crewOf(raft)
	local skipped = false
	local token: number? = nil
	local conn: RBXScriptConnection? = nil
	if A.Cutscene and #crew > 0 then
		-- anchor: the raft, its front (-Z) facing the mothership
		token = CutsceneService.Play(crew, "AlienArrive", CFrame.lookAt(centre, Vector3.new(mAt.X, centre.Y, mAt.Z)))
		if token then
			conn = CutsceneService.Ended:Connect(function(t: number)
				if t == token then
					skipped = true
				end
			end)
		end
	end
	local function hold(seconds: number) -- wait, unless the crew skipped
		local untilT = os.clock() + seconds
		while os.clock() < untilT and not skipped do
			task.wait(0.1)
		end
	end
	-- 1. the mothership sinks out of the clouds (5 s)
	local mother = motherships[raft] or makeMother(raft, mAt)
	motherships[raft] = mother
	local v = Instance.new("CFrameValue")
	v.Value = mother:GetPivot()
	v.Changed:Connect(function(cf: CFrame)
		if mother.Parent then
			mother:PivotTo(cf)
		end
	end)
	local t = TweenService:Create(v, TweenInfo.new(5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = CFrame.new(mAt) })
	t:Play()
	hold(5)
	t:Cancel()
	v:Destroy()
	mother:PivotTo(CFrame.new(mAt))
	-- 2. three saucers drop out of the hatch, one after another, and glide into a ring round the raft
	local hatch = mAt - Vector3.new(0, A.Mother.Size.Y * 0.45, 0)
	local trio = {}
	escorts[raft] = trio
	local hp = math.ceil((A.Health + A.HealthPerCrew * math.max(0, #crew - 1)) * A.Trio.HealthMult)
	for i = 1, A.Trio.Count do
		local m = make(raft, hatch)
		m:SetAttribute("Health", hp)
		m:SetAttribute("MaxHealth", hp)
		setState(m, "Circle")
		orbit[m] = { centre = centre, slot = i - 1 }
		table.insert(trio, m)
		hold(A.Trio.ReleaseGap)
	end
	-- 3. they circle the raft
	hold(A.Trio.GlideSeconds + A.Trio.CircleSeconds)
	if conn then
		conn:Disconnect()
	end
	if skipped then -- jump them into the ring
		local now = os.clock()
		for _, m in trio do
			local o = orbit[m]
			if o and m.Parent then
				m:PivotTo(CFrame.new(slotPos(o, now)))
			end
		end
	end
	-- 4. one at a time, each saucer comes over the deck; the first one drops the first alien
	for n, m in trio do
		if workspace:GetAttribute("IsNight") ~= true or not raft.Parent or escorts[raft] ~= trio then
			break
		end
		if m.Parent and alive(m) then
			fight(raft, m, centre, skipped and n == 1)
			if saucers[raft] == m then -- still over the deck: dawn came
				break
			end
		end
	end
	if escorts[raft] == trio then
		endRaid(raft)
	end
end

local function onHit(player: Player, target: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	local now = os.clock()
	if now - (lastHit[player] or 0) < A.HitCooldown then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local m = raft and saucers[raft]
	if not m or target ~= m or m:GetAttribute("State") ~= "Dip" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local core = m:FindFirstChild("Core") :: BasePart?
	if not (root and root:IsA("BasePart") and core) then
		return
	end
	if (root.Position - core.Position).Magnitude > A.HitRange then
		remote:FireClient(player, "Hit", false, "too far")
		return
	end
	lastHit[player] = now
	local hp = ((m:GetAttribute("Health") :: number?) or 0) - GearService.Damage(player, A.HitBase, "Alien")
	m:SetAttribute("Health", math.max(0, hp))
	CombatFeelService.Landed(player, core.Position) -- hit-stop + spark on your screen
	if hp > 0 then
		local life = lifeOf(m)
		local max = (m:GetAttribute("MaxHealth") :: number?) or hp
		local stage = BossKit.StageOf(hp / math.max(max, 1))
		if stage > life.stage then
			-- New stage (66 % / 33 %): it shakes and flashes, no attack for RoarSeconds, then attacks faster.
			life.stage = stage
			life.pauseUntil = math.max(life.pauseUntil, now + L.RoarSeconds)
			BossKit.Mood(m, "Roar")
		elseif BossKit.ComboHit(life.combo) then
			-- 3 hits in a row: knocked crooked, it stays dipped longer.
			life.bonus += L.Combo.ExtraOpen
			life.pauseUntil = math.max(life.pauseUntil, now + L.Combo.StaggerSeconds)
			BossKit.Mood(m, "Stagger")
		end
		remote:FireClient(player, "Hit", true, "hit")
		return
	end
	for _, p in crewOf(raft :: Model) do
		InventoryService.Add(p, "Coins", A.Coins)
		remote:FireClient(p, "Hit", true, "beaten")
	end
	(raft :: Model):SetAttribute("Seen_SaucerWin", true) -- saved run flag: Neon can show up now (Config.NEON.AfterFlag)
	-- Specimen X (Config.FIRE_BOSSES.SpecimenX): the aliens' Hatchery shows after the crew's 3rd saucer win
	local wins = ((raft :: Model):GetAttribute("SaucerWins") or 0) :: number + 1
	;(raft :: Model):SetAttribute("SaucerWins", wins)
	local spec = (Config.FIRE_BOSSES :: any).SpecimenX
	if spec and wins >= spec.SaucerWinsNeeded then
		(raft :: Model):SetAttribute("Seen_SaucerWin3", true)
	end
	leave(raft :: Model, m, "Beaten")
end

function AlienService.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = Instance.new("RemoteEvent")
	remote.Name = "Alien"
	remote.Parent = remotes
	folder = Instance.new("Folder")
	folder.Name = "Aliens"
	folder.Parent = workspace
end

function AlienService.Start()
	remote.OnServerEvent:Connect(function(player: Player, action: any, target: any)
		if action == "Hit" then
			onHit(player, target)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
	end)
	-- Studio test hook: ServerStorage.AlienDebug:Invoke(player) sends a saucer to that player's raft now.
	if game:GetService("RunService"):IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "AlienDebug"
		hook.OnInvoke = function(player: Player)
			local raft = RaftService.GetPlayRaft(player)
			if raft then
				task.spawn(run, raft)
			end
			return raft ~= nil
		end
		hook.Parent = game:GetService("ServerStorage")
	end
	task.spawn(function() -- motherships turn slowly and bob
		while true do
			local dt = task.wait(0.1)
			for _, mm in motherships do
				if mm.Parent then
					mm:PivotTo(mm:GetPivot() * CFrame.Angles(0, dt * 0.12, 0))
				end
			end
		end
	end)
	-- circling saucers glide to their slot on the ring and spin (smooth: every frame)
	game:GetService("RunService").Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		local k = 1 - math.exp(-dt * A.Trio.Glide)
		for m, o in orbit do
			if not m.Parent then
				orbit[m] = nil
				continue
			end
			local p = m:GetPivot().Position:Lerp(slotPos(o, now), k)
			m:PivotTo(CFrame.new(p) * CFrame.Angles(0, now * 1.2 + o.slot, 0))
		end
	end)
	task.spawn(function()
		local nightSince = 0
		while true do
			task.wait(1)
			local night = workspace:GetAttribute("IsNight") == true
			if not night or not A.Enabled then
				nightSince = 0
				table.clear(rolled)
				for raft in escorts do
					endRaid(raft)
				end
				for raft, m in saucers do
					leave(raft, m, "Leave")
				end
				continue
			end
			if nightSince == 0 then
				nightSince = os.clock()
			end
			if os.clock() - nightSince < A.StartDelay then
				continue
			end
			for _, p in Players:GetPlayers() do
				local raft = RaftService.GetPlayRaft(p)
				if raft and raft.Parent and not rolled[raft] and raft:GetAttribute("StormNight") ~= true -- B-AI: no saucer in a storm
					and p:GetAttribute("InLobby") ~= true then -- nobody out at sea: no raid
					rolled[raft] = true
					local day = p:GetAttribute("RunDay")
					if typeof(day) == "number" and RaidDays.Night(day) == "Aliens" then -- set nights (Config.RAID_DAYS)
						task.spawn(run, raft)
					end
				end
			end
		end
	end)
end



return AlienService
