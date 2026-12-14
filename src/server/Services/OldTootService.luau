--!strict
-- Old Toot, the tugboat mimic boss in the middle of every big Raider Nest (story.md "Old Toot"; Config OLD_TOOT;
-- decisions.md 2026-12-13). RaiderNestService builds a big nest every 3rd time with an empty "NestHeart" in the middle
-- (a ring of buoys); this service puts Old Toot under it and runs his fight. One Toot per nest, so one per crew.
--
--   Sleep  - deep under the buoy ring (a dark shape + bubbles). The nest chest stays locked (HoldChest) while he lives.
--   Wake   - all the nest's guards beaten and a crew player within WakeRange of the heart: the crew sees the intro
--            cutscene and he rises with a splash (State "Rise"), then State "Fight".
--   Moves  - every one shows a red warning first (BossKit.Tell; BossLife.client fills it):
--            Honk (glides near a player, a red lane from his bow, then a horn blast shoves everyone in it back),
--            Toss (tyre bumpers onto red circles: 1, or Angry in stage 3), Ram (a red lane across the ring, he
--            charges down it and bonks the deck edge), Ring (from stage 2: he spins, a red circle round him, a wake wave).
--   Window - after a Honk or a Ram he is out of puff: his smokestack top (part "StackTop", tag BossWeakSpot,
--            attribute Open) glows OpenSeconds. Hit it (V / click / mobile Hit / a gun shot). Three hits in a row
--            make him reel (BOSS_LIFE.Combo): the stack stays open longer.
--   Stages - BOSS_LIFE.Phases (66 % / 33 %): he roars (Mood "Roar"), comes faster; stage 3 = angry: sparks from his
--            stack, three tyres a toss.
--   Win    - a sad little toot, loot pops out to each fighter, Ship's Log line, he spins slowly and sinks away
--            backwards (silly, not hurt), the chest unlocks. Lose: no crew in the fight for LeaveGrace s: he sinks back
--            to sleep at full health and can be woken again after RetrySeconds.
--
-- Replicated: workspace.OldToots.<raft name> (Model, tag BossBar): BossName, Health, MaxHealth, Difficulty, RaftName,
--   BossActive, State ("Sleep"|"Rise"|"Fight"|"Won"), Stage, Attack + AttackAt (server time the red warning starts),
--   AttackTell (seconds), Mood + MoodAt (BossKit.Mood). Parts: "Body" (invisible anchored box, -Z = bow; the look
--   pieces are welded to it), "StackTop" (the weak spot). Look pieces carry attribute TootLook (the client hides them
--   when the Blender tug has loaded).
-- Remotes.OldToot: client -> server "Hit". Server -> client "Hit" ok, reason; "Push" velocity; "Honk" at;
--   "Fountain" at, reward; "Won" line.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CanAct = require(Shared:WaitForChild("CanAct"))
local BossVoices = require(Shared:WaitForChild("BossVoices"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService"))
local RaiderNestService = require(Services:WaitForChild("RaiderNestService"))
local InventoryService = require(Services:WaitForChild("InventoryService"))
local ShipsLogService = require(Services:WaitForChild("ShipsLogService"))
local CutsceneService = require(Services:WaitForChild("CutsceneService"))
local HitMarkerService = require(Services:WaitForChild("HitMarkerService"))
local GearService = require(Services:WaitForChild("GearService"))
local BossVoiceService = require(Services:WaitForChild("BossVoiceService"))
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow"))
local BossKit = require((Services.Parent :: Instance):WaitForChild("BossKit"))

local OldTootService = {}

local C = Config.OLD_TOOT
local L = Config.BOSS_LIFE
local RED = Color3.fromRGB(255, 40, 30)
local STACK_ON = Color3.fromRGB(255, 200, 60)
local STACK_OFF = Color3.fromRGB(45, 45, 50)
local SEA = Config.RAFT_DECK_Y
local FOOT = SEA + Config.RAFT_PIECE_THICKNESS / 2 + 0.15 -- the red warnings lie on the deck tops

type Toot = {
	raft: Model,
	nest: Model,
	heart: Model,
	model: Model,
	body: BasePart,
	stack: BasePart,
	smoke: ParticleEmitter,
	sparks: ParticleEmitter,
	centre: Vector3, -- the heart at the sea line
	face: Vector3, -- flat unit: toward the crew raft (his rest facing)
	state: string,
	health: number,
	maxHealth: number,
	stage: number,
	openUntil: number,
	nextAttack: number,
	emptySince: number?,
	retryAt: number,
	busy: boolean, -- an attack is running
	saidLow: boolean,
	sinceOpen: number, -- attacks since the stack last opened
	combo: BossKit.Combo,
	tells: { BasePart },
	gone: boolean,
}

local folder: Folder
local remote: RemoteEvent
local toots: { [Model]: Toot } = {} -- by nest model
local lastHit: { [Player]: number } = {}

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

local function crewOf(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			table.insert(list, p)
		end
	end
	return list
end

local function fighters(t: Toot): { Player }
	local list = {}
	for _, p in crewOf(t.raft) do
		local root = aliveRoot(p)
		if root and (flat(root.Position) - flat(t.centre)).Magnitude <= C.LeashRange then
			table.insert(list, p)
		end
	end
	return list
end

local function say(t: Toot, moment: string)
	BossVoiceService.Say("OldToot", moment, t.body)
end

local function hurt(t: Toot, hum: Humanoid, amount: number)
	if not BossKit.CanHurt(hum) then
		return
	end
	local was = hum.Health
	GearService.Hurt(hum, amount)
	if was > 0 and hum.Health <= 0 then
		say(t, "PlayerDown")
	end
end

-- Where he floats: the box middle over the heart, bow toward `dir` (flat unit).
local function poseAt(at: Vector3, dir: Vector3, y: number): CFrame
	local p = Vector3.new(at.X, y, at.Z)
	return CFrame.lookAt(p, p + dir)
end

local function upY(): number
	return SEA + C.Float
end

local function setStack(t: Toot, open: boolean)
	t.stack:SetAttribute("Open", open)
	t.stack.Color = if open then STACK_ON else STACK_OFF
	t.stack.Material = if open then Enum.Material.Neon else Enum.Material.Metal
	local light = t.stack:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = open
	end
end

local function setState(t: Toot, state: string)
	t.state = state
	t.model:SetAttribute("State", state)
	t.model:SetAttribute("Health", t.health)
	t.model:SetAttribute("BossActive", if state == "Fight" or state == "Rise" then true else nil)
	t.smoke.Enabled = state ~= "Sleep"
end

local function telegraph(t: Toot, size: Vector3, cf: CFrame, shape: Enum.PartType, tell: number): (BasePart, number)
	local part = Instance.new("Part")
	local wait = BossKit.Tell(part, tell)
	part.Name = "Telegraph"
	part.Shape = shape
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = RED
	part.Transparency = 0.45
	part.Parent = t.model
	table.insert(t.tells, part)
	return part, wait
end

local function clearTells(t: Toot)
	for _, p in t.tells do
		p:Destroy()
	end
	table.clear(t.tells)
end

local function circle(t: Toot, at: Vector3, radius: number, tell: number): (BasePart, number)
	return telegraph(t, Vector3.new(0.3, radius * 2, radius * 2), CFrame.new(at.X, FOOT, at.Z) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder, tell)
end

local function stamp(t: Toot, move: string, tell: number)
	t.model:SetAttribute("Attack", move)
	t.model:SetAttribute("AttackTell", tell)
	t.model:SetAttribute("AttackAt", workspace:GetServerTimeNow())
end

-- A look piece of the plain-part tug, welded to the body (the client hides them under the Blender tug).
local function piece(t: { model: Model, body: BasePart }, name: string, size: Vector3, rel: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Anchored = false
	p.Massless = true
	p.CFrame = t.body.CFrame * rel
	p:SetAttribute("TootLook", true)
	local w = Instance.new("WeldConstraint")
	w.Part0 = t.body
	w.Part1 = p
	w.Parent = p
	p.Parent = t.model
	return p
end

local function build(raft: Model, nest: Model, heart: Model): Toot?
	local spot = heart.PrimaryPart
	if not spot then
		return nil
	end
	local centre = Vector3.new(spot.Position.X, SEA, spot.Position.Z)
	-- his rest facing: toward the nest's front (the chest side faces the crew raft)
	local chest = nest:FindFirstChild("Chest")
	local toward = if chest and chest:IsA("Model") then flat(chest:GetPivot().Position - centre) else Vector3.zAxis
	local face = if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis
	local model = Instance.new("Model")
	model.Name = raft.Name
	-- body + stack top + look pieces stream in together, so the client's Blender tug always has its weak spot over it
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = C.Size
	body.Transparency = 1
	body.Anchored = true
	body.CanCollide, body.CanTouch = false, false
	body.CanQuery = true
	body.CFrame = poseAt(centre, face, SEA - C.Under)
	body.Parent = model
	model.PrimaryPart = body
	local S = C.Size
	local hold = { model = model, body = body }
	-- The plain-part tug (his look until the Blender tug loads): red hull, white cabin, black stack, tyre bumpers, eyes.
	local RED_HULL = Color3.fromRGB(205, 50, 45)
	piece(hold, "Hull", Vector3.new(S.X, S.Y * 0.42, S.Z), CFrame.new(0, -S.Y * 0.29, 0), RED_HULL)
	piece(hold, "Bow", Vector3.new(S.X * 0.72, S.Y * 0.42, S.X * 0.72), CFrame.new(0, -S.Y * 0.29, -S.Z / 2) * CFrame.Angles(0, math.rad(45), 0), RED_HULL)
	piece(hold, "Stripe", Vector3.new(S.X + 0.1, 0.5, S.Z + 0.1), CFrame.new(0, -S.Y * 0.1, 0), Color3.fromRGB(250, 248, 240))
	piece(hold, "Cabin", Vector3.new(S.X * 0.7, S.Y * 0.36, S.Z * 0.38), CFrame.new(0, S.Y * 0.1, S.Z * 0.05), Color3.fromRGB(250, 248, 240))
	piece(hold, "Roof", Vector3.new(S.X * 0.8, 0.4, S.Z * 0.44), CFrame.new(0, S.Y * 0.3, S.Z * 0.05), Color3.fromRGB(40, 90, 160))
	local stackRel = CFrame.new(C.StackAt - Vector3.new(0, 1.1, 0)) -- the stack pipe; its top (the weak spot) at StackAt
	piece(hold, "Stack", Vector3.new(2.2, 1.8, 1.8), stackRel * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(30, 30, 34), Enum.Material.Metal, Enum.PartType.Cylinder)
	piece(hold, "StackBand", Vector3.new(0.5, 1.95, 1.95), stackRel * CFrame.new(0, S.Y * 0.08, 0) * CFrame.Angles(0, 0, math.pi / 2), RED_HULL, nil, Enum.PartType.Cylinder)
	for i, side in { -1, 1 } do
		piece(hold, "Eye" .. i, Vector3.new(1.5, 1.5, 0.4), CFrame.new(side * S.X * 0.18, S.Y * 0.12, -S.Z * 0.15 - 0.1), Color3.new(1, 1, 1), nil, Enum.PartType.Ball)
		piece(hold, "Pupil" .. i, Vector3.new(0.7, 0.7, 0.3), CFrame.new(side * S.X * 0.18, S.Y * 0.1, -S.Z * 0.15 - 0.45), Color3.fromRGB(20, 20, 25), nil, Enum.PartType.Ball)
	end
	for i = 0, 2 do -- tyre bumpers along each side and one on the bow (his "lips")
		for _, side in { -1, 1 } do
			piece(hold, "Tyre", Vector3.new(0.9, 2.2, 2.2), CFrame.new(side * (S.X / 2 + 0.3), -S.Y * 0.2, -S.Z * 0.3 + i * S.Z * 0.3), Color3.fromRGB(25, 25, 25), nil, Enum.PartType.Cylinder)
		end
	end
	piece(hold, "Tyre", Vector3.new(0.9, 2.6, 2.6), CFrame.new(0, -S.Y * 0.25, -S.Z / 2 - S.X * 0.32) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(25, 25, 25), nil, Enum.PartType.Cylinder)
	-- The weak spot: the stack top (not a look piece: it stays over the Blender tug's stack too).
	local stack = Instance.new("Part")
	stack.Name = "StackTop"
	stack.Shape = Enum.PartType.Cylinder
	stack.Size = Vector3.new(0.7, 2.4, 2.4)
	stack.CanCollide, stack.CanTouch = false, false
	stack.CanQuery = true
	stack.Anchored = false
	stack.Massless = true
	stack.CFrame = body.CFrame * CFrame.new(C.StackAt) * CFrame.Angles(0, 0, math.pi / 2)
	local sw = Instance.new("WeldConstraint")
	sw.Part0 = body
	sw.Part1 = stack
	sw.Parent = stack
	local light = Instance.new("PointLight")
	light.Color = STACK_ON
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = stack
	CollectionService:AddTag(stack, "BossWeakSpot")
	stack.Parent = model
	-- smoke puffs from the stack (on while he is up), sparks when angry
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(235, 235, 240))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1.4, 2.2)
	smoke.Speed = NumberRange.new(5, 8)
	smoke.Rate = 6
	smoke.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	smoke.Enabled = false
	smoke.Parent = stack
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 110, 30))
	sparks.LightEmission = 0.8
	sparks.Size = NumberSequence.new(0.4, 0)
	sparks.Lifetime = NumberRange.new(0.5, 1)
	sparks.Speed = NumberRange.new(6, 10)
	sparks.SpreadAngle = Vector2.new(40, 40)
	sparks.EmissionDirection = Enum.NormalId.Right
	sparks.Rate = 25
	sparks.Enabled = false
	sparks.Parent = stack
	local bubbles = Instance.new("ParticleEmitter") -- at the heart: something big breathes down there
	bubbles.Name = "Bubbles"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	bubbles.Size = NumberSequence.new(0.6, 0.2)
	bubbles.Transparency = NumberSequence.new(0.2, 0.8)
	bubbles.Lifetime = NumberRange.new(0.6, 1)
	bubbles.Speed = NumberRange.new(2, 4)
	bubbles.Rate = 5
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = spot

	local crew = math.max(1, #crewOf(raft))
	local maxHealth = C.HpPerPlayer * crew
	model:SetAttribute("BossName", C.Name)
	model:SetAttribute("MaxHealth", maxHealth)
	model:SetAttribute("Difficulty", C.Difficulty)
	model:SetAttribute("RaftName", raft.Name)
	CollectionService:AddTag(model, "BossBar")
	local t: Toot = {
		raft = raft,
		nest = nest,
		heart = heart,
		model = model,
		body = body,
		stack = stack,
		smoke = smoke,
		sparks = sparks,
		centre = centre,
		face = face,
		state = "Sleep",
		health = maxHealth,
		maxHealth = maxHealth,
		stage = 1,
		openUntil = 0,
		nextAttack = 0,
		emptySince = nil,
		retryAt = 0,
		busy = false,
		saidLow = false,
		sinceOpen = 0,
		combo = BossKit.Combo(),
		tells = {},
		gone = false,
	}
	setStack(t, false)
	setState(t, "Sleep")
	return t
end

local function moveTo(t: Toot, cf: CFrame, seconds: number, style: Enum.EasingStyle?)
	local tw = TweenService:Create(t.body, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = cf })
	tw:Play()
	return tw
end

local function openStack(t: Toot)
	t.openUntil = os.clock() + C.OpenSeconds
	t.sinceOpen = 0
	BossKit.ComboReset(t.combo)
	setStack(t, true)
end

-- Honk: he glides near a player, a red lane runs from his bow toward them, then TOOOT: everyone in the lane is
-- shoved back. Out of puff after it: the stack glows.
local function honk(t: Toot, target: Player)
	local root = aliveRoot(target)
	if not root then
		return
	end
	local H = C.Honk
	local dir = flat(root.Position - t.centre)
	dir = if dir.Magnitude > 1 then dir.Unit else t.face
	local near = t.centre + dir * H.Near
	moveTo(t, poseAt(near, dir, upY()), 0.8).Completed:Wait()
	if t.state ~= "Fight" then
		return
	end
	say(t, "Attack")
	local from = flat(t.body.Position) + dir * (C.Size.Z / 2)
	local mid = Vector3.new(from.X, FOOT, from.Z) + dir * (H.Length / 2)
	local laneCF = CFrame.lookAt(mid, mid + dir)
	stamp(t, "Honk", H.Tell)
	local _, wait = telegraph(t, Vector3.new(H.Width, 0.3, H.Length), laneCF, Enum.PartType.Block, H.Tell)
	t.smoke.Rate = 30 -- puffing up for the big toot
	task.wait(wait)
	t.smoke.Rate = 6
	clearTells(t)
	if t.state ~= "Fight" then
		return
	end
	for _, p in crewOf(t.raft) do
		remote:FireClient(p, "Honk", t.stack.Position)
	end
	BossKit.Wave(t.model, mid, H.Width, 0.3)
	for _, p in fighters(t) do
		local r, hum = aliveRoot(p)
		if r and hum then
			local rel = laneCF:PointToObjectSpace(r.Position)
			if math.abs(rel.X) <= H.Width / 2 and math.abs(rel.Z) <= H.Length / 2 and rel.Y < 10 and BossKit.CanHurt(hum) then
				hurt(t, hum, H.Damage)
				remote:FireClient(p, "Push", dir * H.Push + Vector3.new(0, 14, 0))
			end
		end
	end
	openStack(t)
end

-- Toss: tyre bumpers fly onto red circles at the crew (stage 3: Angry of them).
local function toss(t: Toot, target: Player)
	local T = C.Toss
	local spots: { Vector3 } = {}
	local root = aliveRoot(target)
	if root then
		table.insert(spots, root.Position)
	end
	if t.stage >= 3 then
		for _, p in fighters(t) do
			local r = aliveRoot(p)
			if p ~= target and r and #spots < T.Angry then
				table.insert(spots, r.Position)
			end
		end
		while #spots > 0 and #spots < T.Angry do
			local a = math.random() * math.pi * 2
			table.insert(spots, spots[1] + Vector3.new(math.cos(a), 0, math.sin(a)) * T.Radius * 2.2)
		end
	end
	if #spots == 0 then
		return
	end
	say(t, "Attack")
	local dir = flat(spots[1] - t.body.Position)
	if dir.Magnitude > 1 then
		moveTo(t, poseAt(t.body.Position, dir.Unit, upY()), 0.3)
	end
	stamp(t, "Toss", T.Tell)
	local wait = T.Tell
	for _, s in spots do
		local _, w = circle(t, s, T.Radius, T.Tell)
		wait = w
	end
	task.wait(math.max(0, wait - T.Fly))
	if t.state ~= "Fight" then
		clearTells(t)
		return
	end
	local tyres: { BasePart } = {}
	for _, s in spots do
		local tyre = Instance.new("Part")
		tyre.Name = "TyreToss"
		tyre.Shape = Enum.PartType.Cylinder
		tyre.Size = Vector3.new(1.1, 2.8, 2.8)
		tyre.Color = Color3.fromRGB(25, 25, 25)
		tyre.Anchored = true
		tyre.CanCollide, tyre.CanTouch, tyre.CanQuery = false, false, false
		tyre.CFrame = t.stack.CFrame
		tyre.Parent = t.model
		table.insert(tyres, tyre)
		TweenService:Create(tyre, TweenInfo.new(T.Fly, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(s.X, FOOT + 0.6, s.Z) * CFrame.Angles(0, math.random() * 6, math.pi / 2),
		}):Play()
	end
	task.wait(T.Fly)
	clearTells(t)
	if t.state ~= "Fight" then
		for _, ty in tyres do
			ty:Destroy()
		end
		return
	end
	for _, p in fighters(t) do
		local r, hum = aliveRoot(p)
		if r and hum then
			for _, s in spots do
				if (flat(r.Position) - flat(s)).Magnitude <= T.Radius and math.abs(r.Position.Y - s.Y) < 8 then
					hurt(t, hum, T.Damage)
					break
				end
			end
		end
	end
	task.delay(2, function()
		for _, ty in tyres do
			ty:Destroy()
		end
	end)
end

-- Ram: a red lane across the ring toward a player's deck; the engine revs (smoke), he charges down it and bonks the
-- deck edge (dizzy: the stack glows), then backs into the middle when the window ends.
local function ram(t: Toot, target: Player)
	local root = aliveRoot(target)
	if not root then
		return
	end
	local R = C.Ram
	local dir = flat(root.Position - t.centre)
	dir = if dir.Magnitude > 1 then dir.Unit else t.face
	-- he backs up to the far side of the ring first, then charges through the middle
	local start = t.centre - dir * 6
	moveTo(t, poseAt(start, dir, upY()), 0.6).Completed:Wait()
	if t.state ~= "Fight" then
		return
	end
	say(t, "Attack")
	local stopAt = t.centre + dir * R.Stop
	local laneFrom = flat(start)
	local laneTo = flat(stopAt) + dir * (C.Size.Z / 2 + 6) -- the bow's reach, a bit onto the deck
	local mid = (laneFrom + laneTo) / 2
	local laneCF = CFrame.lookAt(Vector3.new(mid.X, FOOT, mid.Z), Vector3.new(mid.X, FOOT, mid.Z) + dir)
	local len = (laneTo - laneFrom).Magnitude
	stamp(t, "Ram", R.Tell)
	local _, wait = telegraph(t, Vector3.new(R.Width, 0.3, len), laneCF, Enum.PartType.Block, R.Tell)
	t.smoke.Rate = 25
	task.wait(wait)
	t.smoke.Rate = 6
	clearTells(t)
	if t.state ~= "Fight" then
		return
	end
	moveTo(t, poseAt(stopAt, dir, upY()), R.Seconds, Enum.EasingStyle.Back).Completed:Wait()
	if t.state ~= "Fight" then
		return
	end
	BossKit.Wave(t.model, stopAt + dir * (C.Size.Z / 2), R.Width, 0.3)
	for _, p in fighters(t) do
		local r, hum = aliveRoot(p)
		if r and hum then
			local rel = laneCF:PointToObjectSpace(r.Position)
			if math.abs(rel.X) <= R.Width / 2 and math.abs(rel.Z) <= len / 2 and rel.Y < 10 and BossKit.CanHurt(hum) then
				hurt(t, hum, R.Damage)
				remote:FireClient(p, "Push", dir * R.Push + Vector3.new(0, 14, 0))
			end
		end
	end
	BossKit.Mood(t.model, "Stagger") -- bonk: dizzy
	openStack(t)
end

-- Ring (stage 2+): he spins once in place; a red circle round him fills, then a wake wave rolls out over the decks.
local function ring(t: Toot)
	local G = C.Ring
	say(t, "Attack")
	moveTo(t, poseAt(t.centre, flat(t.body.CFrame.LookVector), upY()), 0.4).Completed:Wait()
	if t.state ~= "Fight" then
		return
	end
	stamp(t, "Ring", G.Tell)
	local _, wait = circle(t, t.centre, G.Radius, G.Tell)
	-- the spin, over the warning
	local cf0 = t.body.CFrame
	local t0 = os.clock()
	while os.clock() - t0 < wait and t.state == "Fight" do
		local k = (os.clock() - t0) / wait
		t.body.CFrame = cf0 * CFrame.Angles(0, k * k * math.pi * 2, 0)
		task.wait(0.05)
	end
	t.body.CFrame = cf0
	clearTells(t)
	if t.state ~= "Fight" then
		return
	end
	BossKit.Wave(t.model, t.centre, G.Radius, 0.45)
	for _, p in fighters(t) do
		local r, hum = aliveRoot(p)
		if r and hum then
			local d = flat(r.Position) - flat(t.centre)
			if d.Magnitude <= G.Radius and math.abs(r.Position.Y - FOOT) < 8 and BossKit.CanHurt(hum) then
				hurt(t, hum, G.Damage)
				local out = if d.Magnitude > 0.5 then d.Unit else t.face
				remote:FireClient(p, "Push", out * G.Push + Vector3.new(0, 14, 0))
			end
		end
	end
end

local function checkStage(t: Toot): boolean
	local stage = BossKit.StageOf(t.health / t.maxHealth)
	if stage <= t.stage then
		return false
	end
	t.stage = stage
	t.model:SetAttribute("Stage", stage)
	BossKit.Mood(t.model, "Roar")
	t.sparks.Enabled = stage >= 3 -- angry: sparks from his stack
	t.nextAttack = math.max(t.nextAttack, os.clock() + L.RoarSeconds + 0.6)
	return true
end

-- Sinks to sleep at full health (lost fight) or away for good (won). Always the same silly backwards sink.
local function sink(t: Toot, forGood: boolean)
	clearTells(t)
	setStack(t, false)
	t.sparks.Enabled = false
	local down = poseAt(t.centre, t.face, SEA - C.Under)
	if forGood then
		-- a slow happy spin, nose up, then backwards under (not hurt: he goes back to sleep on the bottom)
		local cf0 = t.body.CFrame
		local spin = TweenService:Create(t.body, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { CFrame = cf0 * CFrame.Angles(math.rad(25), math.pi, 0) })
		spin:Play()
		spin.Completed:Wait()
		local tw = TweenService:Create(t.body, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = t.body.CFrame * CFrame.new(0, -C.Under - 6, 4) * CFrame.Angles(math.rad(20), 0, 0),
		})
		tw:Play()
		tw.Completed:Wait()
		t.smoke.Enabled = false
	else
		moveTo(t, down, 2.2).Completed:Wait()
	end
end

local function reset(t: Toot)
	t.health = t.maxHealth
	t.stage = 1
	t.saidLow = false
	t.sinceOpen = 0
	t.emptySince = nil
	BossKit.ComboReset(t.combo)
	t.model:SetAttribute("Stage", nil)
	t.model:SetAttribute("Attack", nil)
	setState(t, "Sleep")
	t.retryAt = os.clock() + C.RetrySeconds
	task.spawn(sink, t, false)
end

local function win(t: Toot)
	local players = fighters(t)
	clearTells(t)
	setStack(t, false)
	setState(t, "Won")
	t.model:SetAttribute("BossActive", nil)
	say(t, "Beaten")
	for _, p in players do
		for item, n in C.Reward do
			InventoryService.Add(p, item, n)
		end
		ShipsLogService.AddEntry(p, C.LogEntry)
		remote:FireClient(p, "Won", C.WinLine)
		remote:FireClient(p, "Fountain", t.stack.Position, C.Reward)
	end
	RaiderNestService.HoldChest(t.raft, false) -- the chest opens now
	task.spawn(sink, t, true)
end

local function fightLoop(t: Toot)
	while t.state == "Fight" and not t.gone do
		local list = fighters(t)
		local now = os.clock()
		if #list == 0 then
			t.emptySince = t.emptySince or now
			if now - (t.emptySince :: number) >= C.LeaveGrace and not t.busy then
				reset(t)
				return
			end
		else
			t.emptySince = nil
		end
		if t.stack:GetAttribute("Open") == true and now > t.openUntil then
			setStack(t, false)
			if t.state == "Fight" and not t.busy then
				moveTo(t, poseAt(t.centre, flat(t.body.CFrame.LookVector), upY()), 1.2) -- back to the middle
			end
		end
		if #list > 0 and not t.busy and now >= t.nextAttack and t.stack:GetAttribute("Open") ~= true then
			t.busy = true
			local target = list[math.random(1, #list)]
			-- the stack opens at least every 2nd attack (a Honk or a Ram), so the fight never drags
			local roll = math.random()
			local ok, err = pcall(function()
				if t.sinceOpen >= 1 or roll < 0.45 then
					if math.random() < 0.5 then
						honk(t, target)
					else
						ram(t, target)
					end
				elseif t.stage >= C.Ring.FromStage and roll < 0.75 then
					t.sinceOpen += 1
					ring(t)
				else
					t.sinceOpen += 1
					toss(t, target)
				end
			end)
			if not ok then
				warn("[OldTootService] attack failed", err)
				clearTells(t)
			end
			t.busy = false
			t.nextAttack = os.clock() + C.Gap * BossKit.Speed(t.stage)
			if t.state == "Fight" and t.stack:GetAttribute("Open") ~= true and math.random() < L.TauntChance then
				task.delay(0.5, function()
					if t.state == "Fight" and not t.busy then
						BossKit.Mood(t.model, "Taunt")
					end
				end)
			end
		end
		task.wait(0.2)
	end
end

local function wake(t: Toot, by: Player)
	if t.state ~= "Sleep" or os.clock() < t.retryAt or t.gone then
		return
	end
	setState(t, "Rise")
	t.health = t.maxHealth
	t.model:SetAttribute("Health", t.health)
	CutsceneService.PlayForCrew(by, C.IntroCutscene, CFrame.lookAt(t.centre, t.centre + t.face))
	task.delay(C.RiseAt or 1.4, function()
		if t.state ~= "Rise" or t.gone then
			return
		end
		moveTo(t, poseAt(t.centre, t.face, upY()), C.RiseSeconds, Enum.EasingStyle.Back)
		BossKit.Wave(t.model, t.centre, 14, 0.6)
		say(t, "Wake")
	end)
	task.delay(C.NoticeDelay, function()
		if t.state ~= "Rise" or t.gone then
			return
		end
		t.nextAttack = os.clock() + C.FirstAttackDelay
		t.sinceOpen = 1 -- the first attack opens the stack: show the kids the weak spot at once
		setState(t, "Fight")
		task.spawn(fightLoop, t)
	end)
end

local function onRequest(player: Player, action: any)
	if action ~= "Hit" or not CanAct.Check(player) then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local t: Toot? = nil
	for _, x in toots do
		if x.raft == raft then
			t = x
		end
	end
	if not t or t.state ~= "Fight" then
		return
	end
	local gun = ShotNow.Gun(player)
	local now = os.clock()
	if not gun and now - (lastHit[player] or 0) < C.HitCooldown then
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
	if t.stack:GetAttribute("Open") ~= true then
		remote:FireClient(player, "Hit", false, "closed")
		return
	end
	if not gun and (root.Position - t.stack.Position).Magnitude > C.HitRange then
		remote:FireClient(player, "Hit", false, "too far")
		return
	end
	local damage = GearService.Damage(player, C.HitDamage, "Boss")
	t.health = math.max(0, t.health - damage)
	t.model:SetAttribute("Health", t.health)
	HitMarkerService.Show(player, t.stack.Position, damage)
	remote:FireClient(player, "Hit", true, "hit")
	if t.health <= 0 then
		win(t)
		return
	end
	if not checkStage(t) and BossKit.ComboHit(t.combo) then
		t.openUntil += L.Combo.ExtraOpen
		t.nextAttack = math.max(t.nextAttack, t.openUntil + 0.5)
		BossKit.Mood(t.model, "Stagger")
	end
	if not t.saidLow and t.health <= t.maxHealth * BossVoices.LowShare then
		t.saidLow = true
		say(t, "Low")
	else
		say(t, "Hurt")
	end
end

local function remove(nest: Model)
	local t = toots[nest]
	if not t then
		return
	end
	toots[nest] = nil
	t.gone = true
	t.state = "Gone"
	if t.model.Parent then
		t.model:Destroy()
	end
end

-- One Toot per nest, guarded (the Big Sal double-spawn lesson, docs/lessons.md): a nest that already has one, or
-- any Toot model left for this raft, is never given a second.
local function add(raft: Model, nest: Model, heart: Model?)
	if not heart or toots[nest] or not nest.Parent then
		return
	end
	for other, t in toots do -- a crew has one nest at a time: a Toot of an older nest goes
		if t.raft == raft and other ~= nest then
			remove(other)
		end
	end
	local t = build(raft, nest, heart)
	if not t or toots[nest] or not nest.Parent then
		if t then
			t.model:Destroy()
		end
		return
	end
	for _, m in folder:GetChildren() do
		if m:GetAttribute("RaftName") == raft.Name then
			m:Destroy()
		end
	end
	toots[nest] = t
	t.model.Parent = folder
	RaiderNestService.HoldChest(raft, true) -- the chest stays locked while he lives
	nest.AncestryChanged:Connect(function()
		if not nest:IsDescendantOf(workspace) then
			remove(nest)
		end
	end)
end

function OldTootService.Init()
	if not C.Enabled then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "OldToots"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "OldToot"
	remote.Parent = remotes
	-- Shooters (GunService): a shot on his glowing stack top lands like a swing (his own crew's Toot only).
	ShotNow.Register("OldToot", function(inst: Instance): Instance?
		for _, t in toots do
			if t.stack == inst then
				return inst
			end
		end
		return nil
	end, function(player: Player, target: Instance, _at: Vector3)
		local raft = RaftService.GetPlayRaft(player)
		for _, t in toots do
			if t.stack == target and t.raft == raft then
				onRequest(player, "Hit")
			end
		end
	end)
end

function OldTootService.Start()
	if not C.Enabled then
		return
	end
	remote.OnServerEvent:Connect(onRequest)
	RaiderNestService.NestAppeared:Connect(function(raft: Model, nest: Model, heart: Model?)
		task.defer(add, raft, nest, heart)
	end)
	-- nests made before this service started (none in a normal run; Studio restarts)
	for _, nest in CollectionService:GetTagged("RaiderNest") do
		local raftName = nest:GetAttribute("RaftName")
		local raft = typeof(raftName) == "string" and workspace:FindFirstChild("Rafts") and (workspace :: any).Rafts:FindFirstChild(raftName)
		local heart = nest:FindFirstChild("NestHeart")
		if raft and heart and heart:IsA("Model") and nest:IsA("Model") then
			add(raft, nest, heart)
		end
	end
	-- Wake: guards all beaten and a crew player close to the heart.
	task.spawn(function()
		while true do
			task.wait(0.5)
			for nest, t in toots do
				if t.state == "Sleep" and not t.gone and os.clock() >= t.retryAt then
					local guards = nest:GetAttribute("Guards")
					if typeof(guards) ~= "number" or guards <= 0 then
						for _, p in crewOf(t.raft) do
							local root = aliveRoot(p)
							if root and (flat(root.Position) - flat(t.centre)).Magnitude <= C.WakeRange then
								wake(t, p)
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
	end)
	-- Studio-only test hook: ServerStorage.OldTootDebug:Invoke("Wake" | "Open" | "Win")
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "OldTootDebug"
		hook.OnInvoke = function(command: string): any
			local n = 0
			for _, t in toots do
				local by = crewOf(t.raft)[1]
				if command == "Wake" and by then
					t.retryAt = 0
					wake(t, by)
					n += 1
				elseif command == "Open" and t.state == "Fight" then
					openStack(t)
					n += 1
				elseif command == "Win" and t.state == "Fight" then
					t.health = 0
					win(t)
					n += 1
				end
			end
			return n
		end
		hook.Parent = ServerStorage
	end
end

return OldTootService
