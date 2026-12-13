--!strict
-- Neon, the giant glowing jellyfish (story.md "Neon, the jelly on the mall sign"; brother A 2026-12-11: "there should
-- be underwater bosses too", "way more events and personality wise animations ... I don't want static fighting").
-- Config.NEON. One Neon per crew raft, under the water in front of that crew's Sunny Bay Mall, wrapped round the mall's
-- sunken neon sign. It never leaves its lair (no raids). Open from day 1.
--
-- The server owns every number: an invisible body box (Body, the model's PrimaryPart) that drifts round the sign, the
-- weak spot (Top), the switch, the baby jellies, all timing and all damage. Neon.client draws the jointed jelly
-- (CreatureParts.Neon) on the box, the sign's flicker, the rings and the tells, from the attributes below.
--
-- Fight: a crew swimmer comes within WakeRange -> a short intro (CutsceneService "NeonIntro") -> attacks, each with a
-- tell first:
--   Zap    - its arms glow yellow and a yellow beam shows the line for ZapTell s, then a zap down it (swim out of the
--            line, or burst-kick through it: a kick sets Dodging, and Dodging players are never hurt here)
--   Ring   - a glowing ring spreads out flat at a swimmer's height: swim up or down over it
--   Suck   - it pulls the water in for SuckSeconds (the client pulls its own body); close to its mouth stings
--   Babies - it drops little jellies that drift after you and sting a little; one hit pops one
-- Weak spot: hold the switch on the sign (ProximityPrompt; checked here: fight on, your crew, alive, ready) -> the
-- sign blasts light, Neon is stunned and its Top glows pink for OpenSeconds: hit it (Remotes.Neon "Hit"). Stages
-- at 66% / 33% health: angrier, faster, more babies. A broken pipe by the sign (tag AirVent, SwimService) refills air.
-- Win: rewards, Ship's Log, raft Beat_Neon (run goal + TrophyService). Lose (no crew left in the lair): it calms down
-- and can be woken again after RetrySeconds. A beaten Neon stays gone for that raft this server.
--
-- Replicated: workspace.NeonBoss.<raft name> (Model, tag BossBar): BossName, RaftName, Health, MaxHealth, Difficulty,
--   BossActive, State ("Sleep"|"Fight"|"Won"), Mood ("Calm"|"Angry"|"Hurt"|"Stunned"), Stage (1-3), Scale,
--   Attack ("Zap"|"Ring"|"Suck"|"Babies"|nil), RingAt (server time the ring starts), RingY, RingCentre (Vector3),
--   SuckAt (server time the pull starts), Flash (server time of the last switch pull), Open (bool), SwitchReady (bool).
--   Children: Body (box), Top (weak spot, tag BossWeakSpot, attribute Open), Lair (Model: the sign, switch, pipe).
-- workspace.NeonBabies: baby jelly Parts (invisible; Neon.client draws them), attribute RaftName.
-- Remotes.Neon: client -> server ("Hit") | ("Baby", part). Server -> client ("Hit", ok, reason) | ("Won", line) |
--   ("Fountain", from, reward).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Places = require(Shared:WaitForChild("Places"))
local SunkenTown = require(Shared:WaitForChild("SunkenTown")) :: any
local BossVoices = require(Shared:WaitForChild("BossVoices"))

local Services = script.Parent
local RaftService = require(Services:WaitForChild("RaftService")) :: any
local InventoryService = require(Services:WaitForChild("InventoryService")) :: any
local ShipsLogService = require(Services:WaitForChild("ShipsLogService")) :: any
local CutsceneService = require(Services:WaitForChild("CutsceneService")) :: any
local HitMarkerService = require(Services:WaitForChild("HitMarkerService")) :: any
local GearService = require(Services:WaitForChild("GearService")) :: any
local ShotNow = require((Services.Parent :: Instance):WaitForChild("ShotNow")) -- shooters (GunService)
local BossVoiceService = require(Services:WaitForChild("BossVoiceService")) :: any

local NeonService = {}

local C = Config.NEON
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local YELLOW = Color3.fromRGB(255, 230, 60)
local ZAP = Color3.fromRGB(220, 250, 255)
local TOP_Y = 3.2 -- studs (at generation size, x Scale) from Neon's middle up to the weak spot: just over the crown of the Blender jelly (neon.py, crown 6.6 studs at Scale 2.2; the old CreatureParts bell was 4.25)

type Baby = { part: BasePart, born: number, stingAt: number, vel: Vector3 }
type Ring = { start: number, centre: Vector3, y: number, hit: { [Player]: boolean } }
type Neon = {
	raft: Model,
	model: Model,
	box: BasePart,
	top: BasePart,
	handle: BasePart,
	hinge: CFrame,
	prompt: ProximityPrompt,
	lair: CFrame, -- the sign's foot on the sea floor, -Z toward the raft
	rest: Vector3, -- where Neon floats over the sign
	state: string,
	health: number,
	max: number,
	stage: number,
	nextAttack: number,
	openUntil: number,
	switchAt: number,
	retryAt: number,
	waking: boolean,
	attackId: number,
	saidLow: boolean,
	lastAttack: string?,
	forceNext: string?,
	babies: { Baby },
	tells: { BasePart },
	ring: Ring?,
	suckUntil: number,
	suckNext: number,
	face: Vector3, -- flat direction it turns toward
	hurtUntil: number,
}

local folder: Folder
local babyFolder: Folder
local remote: RemoteEvent
local neons: { [Model]: Neon } = {}
local lastHit: { [Player]: number } = {}
local onSwitch: (Neon, Player) -> () -- set below (the switch prompt on the sign)

-- Helpers ------------------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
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

-- Crew of this raft, alive, in the lair (flat LeashRange from the sign) and in the water (not standing on a raft deck or
-- a mall roof above it: they would keep the fight going and catch zaps without ever diving).
local function fighters(n: Neon): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == n.raft then
			local root = aliveRoot(p)
			if root and (flat(root.Position) - flat(n.lair.Position)).Magnitude <= C.LeashRange and root.Position.Y < SURFACE + C.InWaterAbove then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function say(n: Neon, moment: string)
	BossVoiceService.Say("Neon", moment, n.box)
end

-- Damage to one player: never while Dodging (a burst kick or roll), never while Downed; armour, cutscenes and the
-- spawn shield are GearService.Hurt's job.
local function hurt(n: Neon, player: Player, amount: number)
	if player:GetAttribute("Dodging") == true or player:GetAttribute("Downed") ~= nil then
		return
	end
	local _, hum = aliveRoot(player)
	if not hum then
		return
	end
	local was = hum.Health
	GearService.Hurt(hum, amount)
	if was > 0 and hum.Health <= 0 then
		say(n, "PlayerDown")
	end
end

local function floorAt(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	-- from high up, so land or a shallow bank above the sea shows as high ground (a ray that starts inside terrain misses it)
	local hit = workspace:Raycast(Vector3.new(x, SURFACE + 80, z), Vector3.new(0, -Config.LOOK_WATER_DEPTH - 110, 0), params)
	return if hit then hit.Position.Y else SunkenTown.Floor()
end

-- Where the sign stands for this raft: the Mall's optional "NeonSign" part, else just past the mall's edge on the side
-- facing the raft, else (no Mall) a set bearing from the raft. On the sea floor, -Z facing the raft.
local function lairFor(raft: Model): CFrame?
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return nil
	end
	local origin = Vector3.new(ox, 0, oz)
	local town = Places.TownOf(raft) or origin
	local at: Vector3
	local e = Places.Get(C.Place)
	if e then
		local centre = town + Places.Offset(e.Bearing, e.Distance)
		local spot = Places.PointOf(e, C.SpotName)
		if spot then
			at = centre + Vector3.new(spot.X, 0, spot.Z)
		else
			local toward = flat(origin - centre)
			local dir = if toward.Magnitude > 1 then toward.Unit else -Places.NORTH
			at = centre + dir * (Places.Radius(e) + C.FromPlace)
		end
	else
		at = origin + Places.Offset(C.FallbackBearing, C.FallbackDistance)
	end
	-- too shallow there (a bank or an island by the mall)? step toward the raft until the water is deep enough to fight in
	local toward0 = flat(origin - at)
	local stepDir = if toward0.Magnitude > C.DeepStep then toward0.Unit else Vector3.zero
	local y = floorAt(at.X, at.Z)
	for _ = 1, C.DeepTries do
		if y <= SURFACE - C.MinDepth or stepDir == Vector3.zero then
			break
		end
		at += stepDir * C.DeepStep
		y = floorAt(at.X, at.Z)
	end
	local foot = Vector3.new(at.X, math.min(y, SURFACE - C.MinDepth), at.Z)
	local toward = flat(origin - foot)
	return CFrame.lookAt(foot, foot + (if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis))
end

-- The lair (code-built, the same everywhere) -----------------------------------------------------------------------

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material,
	shape: Enum.PartType?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function signText(board: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Letters" .. face.Name
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(0.92, 0.8)
	label.Position = UDim2.fromScale(0.04, 0.1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = "SUNNY BAY MALL"
	label.TextColor3 = Color3.fromRGB(255, 120, 200)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(110, 235, 255)
	stroke.Thickness = 4
	stroke.Parent = label
end

-- A burst water main by the sign, bubbling (tag AirVent: SwimService refills your air in the column above it).
local function buildPipe(parent: Instance, base: CFrame)
	local m = Instance.new("Model")
	m.Name = "BrokenPipe"
	local rust = Color3.fromRGB(205, 110, 60)
	local up = CFrame.Angles(0, 0, math.rad(90))
	part(m, "Main", Vector3.new(9, 2, 2), base * CFrame.new(-3, 1, 0), rust, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	part(m, "Riser", Vector3.new(3.4, 2, 2), base * CFrame.new(1.4, 2.2, 0) * up, rust, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	part(m, "Flange", Vector3.new(0.5, 2.8, 2.8), base * CFrame.new(1.4, 3.9, 0) * up, Color3.fromRGB(230, 150, 70), Enum.Material.Metal, Enum.PartType.Cylinder)
	local glow = part(m, "Glow", Vector3.new(0.3, 3.1, 3.1), base * CFrame.new(1.4, 4.2, 0) * up, Color3.fromRGB(90, 240, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
	glow.Transparency = 0.35
	local mouth = part(m, "Mouth", Vector3.new(1.4, 1.4, 1.4), base * CFrame.new(1.4, 4.4, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	mouth.Transparency = 1
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Texture = "rbxasset://textures/particles/smoke_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(225, 250, 255))
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.6) })
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(2.5, 4)
	bubbles.Rate = 24
	bubbles.Speed = NumberRange.new(8, 12)
	bubbles.SpreadAngle = Vector2.new(12, 12)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.LightEmission = 0.35
	bubbles.Parent = mouth
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(110, 235, 255)
	light.Range = 12
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = glow
	local sfx = (Config.AUDIO_SFX :: any).Bubbles
	if sfx then
		local s = Instance.new("Sound")
		s.Name = "Bubbling"
		s.SoundId = sfx.Id
		s.Volume = sfx.Volume * 0.6
		s.Looped = true
		s.RollOffMaxDistance = 40
		s.RollOffMinDistance = 6
		s.Parent = mouth
		s:Play()
	end
	m.PrimaryPart = mouth
	m.Parent = parent
	CollectionService:AddTag(mouth, "AirVent") -- SwimService: the bubbles come out here
end

-- A sunk shopping cart on its side (the mall's, it belongs here).
local function buildCart(parent: Instance, base: CFrame)
	local metal = Color3.fromRGB(175, 190, 200)
	local side = base * CFrame.Angles(0, 0, math.rad(80))
	local basket = part(parent, "CartBasket", Vector3.new(2.4, 1.8, 3.4), side * CFrame.new(0, 1.3, 0), metal, Enum.Material.DiamondPlate)
	basket.Transparency = 0.35
	part(parent, "CartHandle", Vector3.new(2.4, 0.3, 0.3), side * CFrame.new(0, 2.5, 1.9), Color3.fromRGB(220, 60, 60), Enum.Material.SmoothPlastic)
	part(parent, "CartFrame", Vector3.new(1.8, 0.25, 3), side * CFrame.new(0, 0.2, 0), metal, Enum.Material.Metal)
end

local function buildLair(n: Neon)
	local lair = Instance.new("Model")
	lair.Name = "Lair"
	local L = n.lair
	local post = Color3.fromRGB(70, 80, 105)
	-- two posts and the big board, leaning a little where the ground gave way
	local lean = L * CFrame.Angles(math.rad(-5), 0, math.rad(4))
	for _, x in { -11, 11 } do
		part(lair, "Post", Vector3.new(16, 2.4, 2.4), lean * CFrame.new(x, 8, 0) * CFrame.Angles(0, 0, math.rad(90)), post, Enum.Material.Metal, Enum.PartType.Cylinder, true)
	end
	local board = part(lair, "Board", Vector3.new(28, 8, 1.6), lean * CFrame.new(0, 12, 0), Color3.fromRGB(35, 40, 80), Enum.Material.SmoothPlastic, nil, true)
	signText(board, Enum.NormalId.Front)
	signText(board, Enum.NormalId.Back)
	local light = Instance.new("PointLight")
	light.Name = "SignLight"
	light.Color = Color3.fromRGB(255, 120, 200)
	light.Range = 34
	light.Brightness = 2
	light.Shadows = false
	light.Parent = board
	-- the cyan neon tube round the board (Neon.client flickers every part named Tube)
	local bc = board.CFrame
	part(lair, "Tube", Vector3.new(28.6, 0.5, 0.5), bc * CFrame.new(0, 4.2, -0.9), Color3.fromRGB(110, 235, 255), Enum.Material.Neon)
	part(lair, "Tube", Vector3.new(28.6, 0.5, 0.5), bc * CFrame.new(0, -4.2, -0.9), Color3.fromRGB(110, 235, 255), Enum.Material.Neon)
	part(lair, "Tube", Vector3.new(0.5, 8.9, 0.5), bc * CFrame.new(-14.3, 0, -0.9), Color3.fromRGB(110, 235, 255), Enum.Material.Neon)
	part(lair, "Tube", Vector3.new(0.5, 8.9, 0.5), bc * CFrame.new(14.3, 0, -0.9), Color3.fromRGB(110, 235, 255), Enum.Material.Neon)
	-- a fallen arrow from the top of the sign, half in the sand
	part(lair, "Arrow", Vector3.new(9, 2.4, 0.8), L * CFrame.new(-7, 0.9, -7) * CFrame.Angles(math.rad(-70), math.rad(20), 0), Color3.fromRGB(255, 200, 60), Enum.Material.SmoothPlastic)
	-- the power box on the right post with its big switch (the weak-spot trigger)
	local box = part(lair, "SwitchBox", Vector3.new(2.6, 3.2, 1.2), L * CFrame.new(11, 4.5, -1.8), Color3.fromRGB(240, 200, 60), Enum.Material.Metal, nil, true)
	local stripe = part(lair, "SwitchStripe", Vector3.new(2.7, 0.4, 1.25), box.CFrame * CFrame.new(0, 1.1, 0), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
	stripe.CastShadow = false
	n.hinge = box.CFrame * CFrame.new(0, -0.2, -0.75)
	local handle = part(lair, "Switch", Vector3.new(0.5, 2.4, 0.5), n.hinge * CFrame.Angles(math.rad(-30), 0, 0) * CFrame.new(0, 1.1, 0), Color3.fromRGB(80, 80, 90), Enum.Material.Metal)
	local knob = part(lair, "SwitchKnob", Vector3.new(0.9, 0.9, 0.9), handle.CFrame * CFrame.new(0, 1.2, 0), Color3.fromRGB(230, 50, 50), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	local weld = Instance.new("WeldConstraint") -- the knob rides the handle when it is moved
	weld.Part0 = handle
	weld.Part1 = knob
	weld.Parent = handle
	knob.Anchored = false
	knob.Massless = true
	n.handle = handle
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SwitchPrompt"
	prompt.ActionText = "Pull"
	prompt.ObjectText = ""
	prompt.HoldDuration = C.SwitchHold
	prompt.MaxActivationDistance = C.SwitchRange
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = box
	n.prompt = prompt
	buildPipe(lair, L * CFrame.new(-17, 0, -9) * CFrame.Angles(0, math.rad(35), 0))
	buildCart(lair, L * CFrame.new(8, 0, -10) * CFrame.Angles(0, math.rad(-25), 0))
	lair.Parent = n.model
end

-- State -----------------------------------------------------------------------------------------------------------

local function setMood(n: Neon, mood: string)
	n.model:SetAttribute("Mood", mood)
end

local function setState(n: Neon, state: string)
	n.state = state
	n.model:SetAttribute("State", state)
	n.model:SetAttribute("Health", n.health)
	n.model:SetAttribute("MaxHealth", n.max)
	n.model:SetAttribute("BossActive", if state == "Fight" then true else nil)
end

local function setTop(n: Neon, open: boolean)
	n.top:SetAttribute("Open", open)
	n.model:SetAttribute("Open", open)
	n.top.Transparency = if open then 0.25 else 1
	local glow = n.top:FindFirstChildOfClass("PointLight")
	if glow then
		glow.Enabled = open
	end
end

local function setHandle(n: Neon, down: boolean, ready: boolean)
	n.handle.CFrame = n.hinge * CFrame.Angles(math.rad(if down then -150 else -30), 0, 0) * CFrame.new(0, 1.1, 0)
	n.handle.Material = if ready then Enum.Material.Neon else Enum.Material.Metal
	n.handle.Color = if ready then YELLOW else Color3.fromRGB(80, 80, 90)
end

local function clearTells(n: Neon)
	for _, t in n.tells do
		t:Destroy()
	end
	table.clear(n.tells)
end

local function clearBabies(n: Neon)
	for _, b in n.babies do
		b.part:Destroy()
	end
	table.clear(n.babies)
end

-- Stops whatever attack is running (its task sees the new id and quits).
local function stopAttack(n: Neon)
	n.attackId += 1
	clearTells(n)
	n.ring = nil
	n.suckUntil = 0
	n.model:SetAttribute("Attack", nil)
	n.model:SetAttribute("RingAt", nil)
	n.model:SetAttribute("SuckAt", nil)
end

local function healthFor(n: Neon): number
	local crew = 0
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == n.raft then
			crew += 1
		end
	end
	return C.Health + C.HealthPerCrew * math.max(0, crew - 1)
end

local function build(raft: Model): Neon?
	local lair = lairFor(raft)
	if not lair then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = raft.Name
	-- body, weak spot and sign stream in together (Neon.client needs them all; "Neon's model sometimes wasn't drawn")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local y = math.min(lair.Y + C.HoverOverFloor, SURFACE - C.CeilingGap)
	local rest = Vector3.new(lair.X, math.max(y, lair.Y + 12), lair.Z)
	local box = part(model, "Body", C.BoxSize, CFrame.lookAt(rest, rest + lair.LookVector), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	box.Transparency = 1
	box.CanQuery = true
	model.PrimaryPart = box
	local top = part(model, "Top", Vector3.new(5, 5, 5), box.CFrame * CFrame.new(0, TOP_Y * C.Scale, 0), C.Pink, Enum.Material.Neon, Enum.PartType.Ball)
	top.CanQuery = true
	local glow = Instance.new("PointLight")
	glow.Color = C.Pink
	glow.Range = 24
	glow.Brightness = 4
	glow.Shadows = false
	glow.Parent = top
	CollectionService:AddTag(top, "BossWeakSpot")
	top:SetAttribute("Index", 1)
	local n: Neon = {
		raft = raft,
		model = model,
		box = box,
		top = top,
		handle = box, -- set by buildLair
		hinge = CFrame.identity,
		prompt = (nil :: any) :: ProximityPrompt, -- set by buildLair
		lair = lair,
		rest = rest,
		state = "Sleep",
		health = C.Health,
		max = C.Health,
		stage = 1,
		nextAttack = 0,
		openUntil = 0,
		switchAt = 0,
		retryAt = 0,
		waking = false,
		attackId = 0,
		saidLow = false,
		babies = {},
		tells = {},
		suckUntil = 0,
		suckNext = 0,
		face = flat(lair.LookVector),
		hurtUntil = 0,
	}
	buildLair(n)
	setTop(n, false)
	setHandle(n, false, false)
	model:SetAttribute("BossName", C.Name)
	model:SetAttribute("Difficulty", C.Difficulty)
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("Scale", C.Scale)
	model:SetAttribute("Stage", 1)
	model:SetAttribute("SwitchReady", false)
	setMood(n, "Calm")
	setState(n, "Sleep")
	CollectionService:AddTag(model, "BossBar")
	model.Parent = folder
	n.prompt.Triggered:Connect(function(player: Player)
		onSwitch(n, player)
	end)
	return n
end

-- Attacks --------------------------------------------------------------------------------------------------------

local function stillOn(n: Neon, id: number): boolean
	return n.state == "Fight" and n.attackId == id and n.model.Parent ~= nil
end

-- Waits `seconds` unless the attack was stopped (switch pulled, fight over). True = still on.
local function hold(n: Neon, id: number, seconds: number): boolean
	local untilT = os.clock() + seconds
	while os.clock() < untilT do
		if not stillOn(n, id) then
			return false
		end
		task.wait(0.05)
	end
	return stillOn(n, id)
end

local function zap(n: Neon, id: number, target: Player)
	local root = aliveRoot(target)
	if not root then
		return
	end
	local from = n.box.Position
	local off = root.Position - from
	if off.Magnitude < 1 then
		return
	end
	local dir = off.Unit
	n.face = flat(dir)
	n.model:SetAttribute("Attack", "Zap")
	say(n, "Attack")
	local mid = from + dir * (C.ZapLength / 2)
	local cf = CFrame.lookAt(mid, mid + dir)
	local beam = part(n.model, "ZapTell", Vector3.new(C.ZapLength, C.ZapWidth, C.ZapWidth), cf * CFrame.Angles(0, math.rad(90), 0), YELLOW, Enum.Material.Neon, Enum.PartType.Cylinder)
	beam.Transparency = 0.85
	table.insert(n.tells, beam)
	TweenService:Create(beam, TweenInfo.new(C.ZapTell, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 0.45 }):Play()
	if not hold(n, id, C.ZapTell) then
		return
	end
	-- the zap: the line goes white-blue for a moment and stings everyone in it
	beam.Color = ZAP
	beam.Transparency = 0.15
	beam.Size = Vector3.new(C.ZapLength, C.ZapWidth * 0.6, C.ZapWidth * 0.6)
	for _, p in fighters(n) do
		local r = aliveRoot(p)
		if r then
			local rel = cf:PointToObjectSpace(r.Position)
			if math.abs(rel.X) <= C.ZapWidth / 2 + 1 and math.abs(rel.Y) <= C.ZapWidth / 2 + 1.5 and math.abs(rel.Z) <= C.ZapLength / 2 then
				hurt(n, p, C.ZapDamage)
			end
		end
	end
	task.wait(0.3)
	local i = table.find(n.tells, beam)
	if i then
		table.remove(n.tells, i)
	end
	beam:Destroy()
	if n.attackId == id then
		n.model:SetAttribute("Attack", nil)
	end
end

local function ring(n: Neon, id: number, target: Player)
	local root = aliveRoot(target)
	if not root then
		return
	end
	local centre = n.box.Position
	local y = math.clamp(root.Position.Y, n.lair.Y + 2, SURFACE - 1)
	n.model:SetAttribute("RingCentre", centre)
	n.model:SetAttribute("RingY", y)
	n.model:SetAttribute("RingAt", serverNow() + C.RingTell)
	n.model:SetAttribute("Attack", "Ring")
	say(n, "Attack")
	if not hold(n, id, C.RingTell) then
		return
	end
	n.ring = { start = os.clock(), centre = centre, y = y, hit = {} }
	hold(n, id, C.RingMax / C.RingSpeed)
	if n.attackId == id then
		n.ring = nil
		n.model:SetAttribute("Attack", nil)
		n.model:SetAttribute("RingAt", nil)
	end
end

local function suck(n: Neon, id: number)
	n.model:SetAttribute("SuckAt", serverNow() + C.SuckTell)
	n.model:SetAttribute("Attack", "Suck")
	say(n, "Attack")
	if not hold(n, id, C.SuckTell) then
		return
	end
	n.suckUntil = os.clock() + C.SuckSeconds
	n.suckNext = os.clock() + C.SuckTick
	hold(n, id, C.SuckSeconds)
	if n.attackId == id then
		n.suckUntil = 0
		n.model:SetAttribute("Attack", nil)
		n.model:SetAttribute("SuckAt", nil)
	end
end

local function dropBabies(n: Neon, id: number)
	n.model:SetAttribute("Attack", "Babies")
	if not hold(n, id, 1) then -- its bell flutters fast (the tell), then they drop out
		return
	end
	local count = C.Babies[n.stage] or 3
	for i = 1, count do
		if #n.babies >= C.BabyMax then
			break
		end
		local a = (i / count) * math.pi * 2 + math.random() * 0.6
		local out = Vector3.new(math.cos(a), -0.4, math.sin(a))
		local p = Instance.new("Part")
		p.Name = "BabyJelly"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(2.6, 2.6, 2.6)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = true
		p.CFrame = CFrame.new(n.box.Position + Vector3.new(0, -2, 0) + out * 3)
		p:SetAttribute("RaftName", n.raft.Name)
		p.Parent = babyFolder
		table.insert(n.babies, { part = p, born = os.clock(), stingAt = os.clock() + 1.2, vel = out * 8 })
	end
	if n.attackId == id then
		n.model:SetAttribute("Attack", nil)
	end
end

local function pickAttack(n: Neon): string
	local forced = n.forceNext
	if forced then
		n.forceNext = nil
		return forced
	end
	local options = { "Zap", "Zap", "Ring", "Ring", "Suck" }
	if #n.babies < C.BabyMax - 1 then
		table.insert(options, "Babies")
	end
	for _ = 1, 4 do
		local pick = options[math.random(1, #options)]
		if pick ~= n.lastAttack then
			return pick
		end
	end
	return options[1]
end

local function attack(n: Neon)
	local list = fighters(n)
	if #list == 0 then
		return
	end
	local target = list[math.random(1, #list)]
	local kind = pickAttack(n)
	n.lastAttack = kind
	local id = n.attackId
	task.spawn(function()
		if kind == "Zap" then
			zap(n, id, target)
		elseif kind == "Ring" then
			ring(n, id, target)
		elseif kind == "Suck" then
			suck(n, id)
		else
			dropBabies(n, id)
		end
	end)
	-- the next one comes after this one is done
	local long = if kind == "Ring" then C.RingTell + C.RingMax / C.RingSpeed elseif kind == "Suck" then C.SuckTell + C.SuckSeconds
		elseif kind == "Zap" then C.ZapTell + 0.3 else 1
	n.nextAttack = os.clock() + long + (C.AttackEvery[n.stage] or 3)
end

-- Fight flow -----------------------------------------------------------------------------------------------------

local function reset(n: Neon)
	stopAttack(n)
	clearBabies(n)
	n.health = n.max
	n.stage = 1
	n.saidLow = false
	n.openUntil = 0
	n.forceNext = nil
	setTop(n, false)
	n.prompt.Enabled = false
	setHandle(n, false, false)
	n.model:SetAttribute("SwitchReady", false)
	n.model:SetAttribute("Stage", 1)
	n.box.CFrame = CFrame.lookAt(n.rest, n.rest + n.lair.LookVector)
	n.face = flat(n.lair.LookVector)
	setMood(n, "Calm")
	setState(n, "Sleep")
	n.retryAt = os.clock() + C.RetrySeconds
end

local function win(n: Neon)
	local players = fighters(n)
	stopAttack(n)
	clearBabies(n)
	setTop(n, false)
	n.prompt.Enabled = false
	setHandle(n, false, false)
	n.model:SetAttribute("SwitchReady", false)
	setMood(n, "Calm")
	setState(n, "Won")
	n.raft:SetAttribute("Beat_Neon", true) -- run goal 👑 (Config.RUN_GOAL_BOSSES), trophy (TrophyService)
	say(n, "Beaten")
	for _, p in players do
		for item, count in C.Reward do
			InventoryService.Add(p, item, count)
		end
		ShipsLogService.AddEntry(p, C.LogEntry)
		remote:FireClient(p, "Won", C.WinLine)
		remote:FireClient(p, "Fountain", n.top.Position, C.Reward)
	end
	-- it lets go of the sign and drifts up and away out to sea (the client fades the look out on the way)
	local away = flat(-n.lair.LookVector)
	local to = n.box.Position + away * 70 + Vector3.new(0, math.max(0, SURFACE - 8 - n.box.Position.Y) * 0.5, 0)
	TweenService:Create(n.box, TweenInfo.new(8, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(to, to + away) }):Play()
end

-- The switch on the sign: the sign blasts light and Neon is stunned, its top open.
local function open(n: Neon)
	stopAttack(n)
	n.openUntil = os.clock() + (C.OpenSeconds[n.stage] or 3)
	n.prompt.Enabled = false
	n.model:SetAttribute("SwitchReady", false)
	setHandle(n, true, false)
	n.model:SetAttribute("Flash", serverNow())
	setTop(n, true)
	setMood(n, "Stunned")
end

local function close(n: Neon)
	n.openUntil = 0
	n.hurtUntil = 0
	setTop(n, false)
	setHandle(n, false, false)
	setMood(n, "Angry")
	n.switchAt = os.clock() + C.SwitchCooldown
	n.nextAttack = math.max(n.nextAttack, os.clock() + 1.2)
end

onSwitch = function(n: Neon, player: Player)
	if n.state ~= "Fight" or n.waking or n.openUntil > 0 or os.clock() < n.switchAt then
		return
	end
	if RaftService.GetPlayRaft(player) ~= n.raft or player:GetAttribute("Downed") ~= nil then
		return
	end
	local root = aliveRoot(player)
	if not root or (root.Position - n.handle.Position).Magnitude > C.SwitchRange + 4 then
		return
	end
	open(n)
end

local function stageOf(n: Neon): number
	local share = n.health / math.max(1, n.max)
	if share <= C.Stages[2] then
		return 3
	elseif share <= C.Stages[1] then
		return 2
	end
	return 1
end

local function wake(n: Neon, by: Player)
	if n.state ~= "Sleep" or n.waking or os.clock() < n.retryAt then
		return
	end
	n.waking = true
	n.max = healthFor(n)
	n.health = n.max
	n.model:SetAttribute("Health", n.health)
	n.model:SetAttribute("MaxHealth", n.max)
	CutsceneService.PlayForCrew(by, C.IntroCutscene, n.lair)
	task.delay(C.NoticeDelay, function()
		n.waking = false
		if not n.model.Parent or n.state ~= "Sleep" then
			return
		end
		n.stage = 1
		n.model:SetAttribute("Stage", 1)
		n.nextAttack = os.clock() + C.FirstAttackDelay
		n.switchAt = os.clock() + 1.5
		setMood(n, "Angry")
		setState(n, "Fight")
		say(n, "Wake")
	end)
end

-- One step of every fight: movement, rings, the pull, babies, the switch, the weak-spot window. Every 0.05 s.
local function step(n: Neon, dt: number, now: number)
	local list = fighters(n)
	if #list == 0 and not n.waking then
		reset(n)
		return
	end
	-- the weak-spot window
	if n.openUntil > 0 and now >= n.openUntil then
		close(n)
	end
	local ready = n.openUntil == 0 and now >= n.switchAt
	if n.prompt.Enabled ~= ready then
		n.prompt.Enabled = ready
		n.model:SetAttribute("SwitchReady", ready)
		setHandle(n, false, ready)
	end
	if n.hurtUntil > 0 and now >= n.hurtUntil then
		n.hurtUntil = 0
		setMood(n, if n.openUntil > 0 then "Stunned" else "Angry")
	end
	-- moving: it sways round the sign; stunned it sinks a little and hangs still
	local t = os.clock()
	local want: Vector3
	if n.openUntil > 0 then
		want = n.rest - Vector3.new(0, 3, 0)
	else
		local d = C.Drift * (0.8 + 0.2 * n.stage)
		want = n.rest + Vector3.new(math.cos(t * 0.35) * d, math.sin(t * 0.9) * 1.5, math.sin(t * 0.35) * d * 0.6)
	end
	local pos = n.box.Position:Lerp(want, math.min(1, dt * 1.5))
	local face = n.face
	if n.model:GetAttribute("Attack") == nil and n.openUntil == 0 then
		-- between attacks it turns to the nearest swimmer
		local best, bestD = nil :: BasePart?, math.huge
		for _, p in list do
			local r = aliveRoot(p)
			if r and (r.Position - pos).Magnitude < bestD then
				best, bestD = r, (r.Position - pos).Magnitude
			end
		end
		if best then
			local f = flat(best.Position - pos)
			if f.Magnitude > 1 then
				face = f.Unit
			end
		end
	end
	local cur = flat(n.box.CFrame.LookVector)
	local look = if cur.Magnitude > 0.1 then cur.Unit:Lerp(face, math.min(1, dt * 2)) else face
	if look.Magnitude < 0.05 then
		look = face
	end
	n.box.CFrame = CFrame.lookAt(pos, pos + look)
	n.top.CFrame = n.box.CFrame * CFrame.new(0, TOP_Y * C.Scale, 0)
	-- the ring spreading out
	local r = n.ring
	if r then
		local radius = (t - r.start) * C.RingSpeed
		for _, p in list do
			local root = aliveRoot(p)
			if root and not r.hit[p] then
				local d = (flat(root.Position) - flat(r.centre)).Magnitude
				if math.abs(d - radius) <= C.RingBand and math.abs(root.Position.Y - r.y) <= C.RingHalf then
					r.hit[p] = true
					hurt(n, p, C.RingDamage)
				end
			end
		end
	end
	-- the pull (each client pulls its own body); stings close to its mouth
	if n.suckUntil > 0 and t < n.suckUntil and t >= n.suckNext then
		n.suckNext = t + C.SuckTick
		for _, p in list do
			local root = aliveRoot(p)
			if root and (root.Position - n.box.Position).Magnitude <= C.SuckCore then
				hurt(n, p, C.SuckDamage)
			end
		end
	end
	-- the next attack
	if n.openUntil == 0 and t >= n.nextAttack then
		attack(n)
	end
end

local function stepBabies(n: Neon, dt: number)
	local t = os.clock()
	local list = if n.state == "Fight" then fighters(n) else {}
	for i = #n.babies, 1, -1 do
		local b = n.babies[i]
		if not b.part.Parent or t - b.born > C.BabyLife then
			b.part:Destroy()
			table.remove(n.babies, i)
			continue
		end
		local pos = b.part.Position
		local best, bestD = nil :: Player?, 60
		for _, p in list do
			local root = aliveRoot(p)
			if root and (root.Position - pos).Magnitude < bestD then
				best, bestD = p, (root.Position - pos).Magnitude
			end
		end
		local goal = Vector3.zero
		local bestRoot = if best then aliveRoot(best) else nil
		if best and bestRoot then
			local off = bestRoot.Position - pos
			if off.Magnitude > 0.5 then
				goal = off.Unit * C.BabySpeed
			end
			if bestD <= C.BabyStingRange and t >= b.stingAt then
				b.stingAt = t + 1.5
				hurt(n, best, C.BabySting)
				b.vel = -off.Unit * 10 -- bounce back after a sting
			end
		end
		b.vel = b.vel:Lerp(goal, math.min(1, dt * 1.2))
		local nextPos = pos + b.vel * dt + Vector3.new(0, math.sin(t * 3 + i) * 0.6 * dt, 0)
		nextPos = Vector3.new(nextPos.X, math.clamp(nextPos.Y, n.lair.Y + 2, SURFACE - 2), nextPos.Z)
		b.part.CFrame = CFrame.new(nextPos)
	end
end

-- Hits -----------------------------------------------------------------------------------------------------------

local function onHit(player: Player)
	local raft = RaftService.GetPlayRaft(player)
	local n = raft and neons[raft]
	if not n or n.state ~= "Fight" then
		return
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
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
	if n.openUntil == 0 then
		remote:FireClient(player, "Hit", false, "closed")
		return
	end
	if not gun and (root.Position - n.top.Position).Magnitude > C.HitRange then
		remote:FireClient(player, "Hit", false, "too far")
		return
	end
	local damage = GearService.Damage(player, C.HitDamage, "Boss")
	n.health = math.max(0, n.health - damage)
	n.model:SetAttribute("Health", n.health)
	HitMarkerService.Show(player, n.top.Position, damage)
	remote:FireClient(player, "Hit", true, "hit")
	setMood(n, "Hurt") -- purple and curled up for a moment (Neon.client)
	n.hurtUntil = now + 0.5
	if n.health <= 0 then
		win(n)
		return
	end
	local stage = stageOf(n)
	if stage > n.stage then
		-- angrier: a big flash and new babies straight after this window
		n.stage = stage
		n.model:SetAttribute("Stage", stage)
		n.forceNext = "Babies"
		say(n, "Angry")
	elseif not n.saidLow and n.health <= n.max * BossVoices.LowShare then
		n.saidLow = true
		say(n, "Low")
	else
		say(n, "Hurt")
	end
end

local function onBaby(player: Player, target: any)
	local raft = RaftService.GetPlayRaft(player)
	local n = raft and neons[raft]
	if not n or typeof(target) ~= "Instance" then
		return
	end
	local now = os.clock()
	if now - (lastHit[player] or 0) < C.HitCooldown then
		return
	end
	local root = aliveRoot(player)
	if not root then
		return
	end
	for i, b in n.babies do
		if b.part == target then
			if (root.Position - b.part.Position).Magnitude > C.BabyHitRange then
				remote:FireClient(player, "Hit", false, "too far")
				return
			end
			lastHit[player] = now
			HitMarkerService.Show(player, b.part.Position, GearService.Damage(player, C.HitDamage, "Boss"))
			b.part:Destroy()
			table.remove(n.babies, i)
			remote:FireClient(player, "Hit", true, "baby")
			return
		end
	end
end

-- Setup ----------------------------------------------------------------------------------------------------------

local function drop(raft: Model)
	local n = neons[raft]
	if n then
		n.state = "Gone"
		n.attackId += 1
		clearBabies(n)
		n.model:Destroy()
		neons[raft] = nil
	end
end

local function ensure(raft: Model)
	if neons[raft] or not raft.Parent then
		return
	end
	local flag = C.AfterFlag
	if typeof(flag) == "string" and raft:GetAttribute(flag) ~= true then
		return -- not happened yet for this crew (Config AfterFlag)
	end
	local n = build(raft)
	if n then
		neons[raft] = n
	end
end

function NeonService.Init()
	if not C.Enabled then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "NeonBoss"
	folder.Parent = workspace
	babyFolder = Instance.new("Folder")
	babyFolder.Name = "NeonBabies"
	babyFolder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
		remotes = f
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Neon"
	remote.Parent = remotes
	-- Shooters (GunService): a shot on Neon's open top lands like a swing (your own raft's Neon only).
	ShotNow.Register("Neon", function(inst: Instance): Instance?
		for _, n in neons do
			if n.top == inst then
				return inst
			end
		end
		return nil
	end, function(player: Player, target: Instance, _at: Vector3)
		local raft = RaftService.GetPlayRaft(player)
		local n = raft and neons[raft]
		if n and n.top == target then
			onHit(player)
		end
	end)
end

function NeonService.Start()
	if not C.Enabled then
		return
	end
	remote.OnServerEvent:Connect(function(player: Player, action: any, target: any)
		if action == "Hit" then
			onHit(player)
		elseif action == "Baby" then
			onBaby(player, target)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
	end)
	local rafts = workspace:WaitForChild("Rafts")
	local function watch(raft: Instance)
		if not raft:IsA("Model") then
			return
		end
		task.defer(ensure, raft)
		local flag = C.AfterFlag
		if typeof(flag) == "string" then
			raft:GetAttributeChangedSignal(flag):Connect(function()
				ensure(raft)
			end)
		end
		raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
			drop(raft)
			ensure(raft)
		end)
	end
	for _, r in rafts:GetChildren() do
		watch(r)
	end
	rafts.ChildAdded:Connect(watch)
	rafts.ChildRemoved:Connect(function(r)
		if r:IsA("Model") then
			drop(r)
		end
	end)
	-- Studio test hook: ServerStorage.NeonDebug:Invoke(player) puts that player by the sign, under water.
	if game:GetService("RunService"):IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "NeonDebug"
		hook.OnInvoke = function(player: Player)
			local raft = RaftService.GetPlayRaft(player)
			local n = raft and neons[raft]
			local root = aliveRoot(player)
			if n and root then
				root.CFrame = n.lair * CFrame.new(0, 14, -30)
				return true
			end
			return false
		end
		hook.Parent = game:GetService("ServerStorage")
	end
	task.spawn(function()
		local last = os.clock()
		local wakeCheck = 0
		while true do
			task.wait(0.05)
			local now = os.clock()
			local dt = now - last
			last = now
			wakeCheck += dt
			local checkWake = wakeCheck >= 0.5
			if checkWake then
				wakeCheck = 0
			end
			for raft, n in neons do
				if not n.model.Parent then
					continue
				end
				if n.state == "Fight" then
					step(n, dt, now)
				elseif n.state == "Sleep" and checkWake and not n.waking and now >= n.retryAt then
					for _, p in Players:GetPlayers() do
						if RaftService.GetPlayRaft(p) == raft and p:GetAttribute("Underwater") == true then
							local root = aliveRoot(p)
							if root and (root.Position - n.box.Position).Magnitude <= C.WakeRange then
								wake(n, p)
								break
							end
						end
					end
				end
				if #n.babies > 0 then
					stepBabies(n, dt)
				end
			end
		end
	end)
end

return NeonService
