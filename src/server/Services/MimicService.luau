--!strict
-- One basic night mimic. The server runs all of its AI; clients only ask to hit it.
--
-- Each night (workspace attribute IsNight from DayCycleService), MIMIC_SPAWN_DELAY seconds in, MIMIC_PER_RAFT
-- mimics appear MIMIC_SPAWN_DISTANCE studs from every raft that someone plays on (RaftService.GetPlayRaft).
-- A mimic starts disguised as a floating plank and drifts toward the raft. Within MIMIC_REVEAL_DISTANCE of a
-- raft piece (or when hit) it shows itself: it goes for the nearest living player within MIMIC_AGGRO_RANGE
-- (as long as that player is within MIMIC_LEASH of the raft core), else the nearest raft piece
-- (RaftService.Damage; the core never breaks). At dawn every mimic sinks away. Health and damage grow by
-- MIMIC_ACT_SCALE for each Act past the first (raft owner's "Act" Player attribute, SaveService).
--
-- Mimics are Models in workspace.Mimics with attributes Health, MaxHealth, Revealed; PrimaryPart "Body".
--
-- Client requests: ReplicatedStorage.Remotes.MimicRequest:FireServer("Hit", mimicModel, aim?)
--   aim = where the client's camera ray met it (hit marker spot + weak-spot check, HitMarkerService.Contact).
--   The server checks: alive, cooldown (MIMIC_HIT_COOLDOWN), a live mimic, within MIMIC_HIT_RANGE.
--   It answers MimicRequest:FireClient(player, "Hit", ok, reason)  -- reason: "hit" | "killed" | why not.
--   The killing hit gives Config.MIMIC_DROP to that player (InventoryService).
--
-- Server API:
--   MimicService.SpawnAt(raft, at?): Model? -- sends one mimic at a raft now (night or not); at = where it
--                                            comes out of the water (default: MIMIC_SPAWN_DISTANCE away)
--   MimicService.ClearAll()                 -- every mimic sinks away
--   MimicService.Remove(model): boolean     -- that one mimic sinks away (e.g. a random event's fog lifts)
--   MimicService.GetCount(): number
--   MimicService.MimicKilled               -- signal (player, mimicModel)
--   MimicService.LootStolen                -- signal (raft, item, amount): a raider got away with a loose thing
--   MimicService.SpawnGuard(home, at, scale, leash, windup?): Model? -- a raider that guards a spot (RaiderNestService):
--       stays within `leash` studs of `at`, rears up for `windup` s (default 0.8, the tell) then bites players who
--       are still close (never one with "Dodging"), is never
--       cleared at dawn; it sinks when `home` (a Model with OriginX/Y/Z attributes) leaves the world.
-- Raider boats come from raft attribute "RaidAngle" (radians, dir = cos, sin) when set (the evening warning).
--
-- Revealed look: Config.MIMIC_MESH_ID crate mesh (Studio AI) + code-built eyes/mouth/teeth/lid; if the mesh
-- doesn't load it falls back to a plain purple box.
-- TODO(brother): animations and sounds (design.md §8: no HUD element, darker screen edges
-- and sound at night); see docs/art-needed.md. Mobile "Attack" button (Stage 3).

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local WaterLook = require(ReplicatedStorage.Shared:WaitForChild("WaterLook"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local SolidService = require(script.Parent:WaitForChild("SolidService"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local MutationService = require(script.Parent:WaitForChild("MutationService"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light"))
local RaidDays = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaidDays"))

type Mimic = {
	model: Model,
	body: BasePart,
	raft: Model,
	health: number,
	maxHealth: number,
	scale: number,
	revealed: boolean,
	nextAttack: number,
	strikeAt: number?,
	poseOff: Vector3?,
	dead: boolean,
	bar: Frame?,
	raid: boolean, -- a raid-night mimic: ignores the light, steals loose things, puts out the fire
	loot: BasePart?, -- the loose thing it has grabbed (dropped again if it is beaten)
	guard: Vector3?, -- a nest guard's post (SpawnGuard); nil for every other mimic
	leash: number?,
	windup: number?, -- a guard rears back this long before it bites (a clear tell)
	windAt: number?, -- os.clock() its current wind-up began
	lungeAt: number?, -- when its current lunge at the light's edge began (Config.MIMIC_LUNGE)
	lungeBit: boolean?, -- its current lunge already snapped
	nextLunge: number?, -- no new lunge before this
	speedMult: number, -- a mutation's Speed (Config.MUTATIONS), else 1
	healthMult: number, -- a mutation's Health, else 1
}

local MimicService = {}

local killedEvent = Instance.new("BindableEvent")
MimicService.MimicKilled = killedEvent.Event
local stolenEvent = Instance.new("BindableEvent")
MimicService.LootStolen = stolenEvent.Event

local BODY_SIZE = Vector3.new(3, 3.5, 3)
local DISGUISE_SIZE = Vector3.new(3.4, 0.7, 2.5) -- same as a floating plank (PlankLook mesh)
local PlankLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlankLook"))
local DISGUISE_COLOR = Color3.fromRGB(140, 105, 70)
local BODY_COLOR = Color3.fromRGB(92, 52, 120) -- deep purple: reads against the indigo night sea (quality pass)
local TOOTH_COLOR = Color3.fromRGB(250, 245, 225)
local EYE_COLOR = Color3.fromRGB(255, 70, 50)

local folder: Folder
local requestEvent: RemoteEvent
local mimics: { [Model]: Mimic } = {}
local lastHit: { [Player]: number } = {}
local nightToken = 0
local meshTemplate: MeshPart? = nil -- Config.MIMIC_MESH_ID, loaded once in Start; nil = old box look
local MESH_SIZE = Vector3.new(4, 3.22, 3.15) * 1.1 -- the Studio AI toothy crate (makeover round 2), its own proportions

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Where a revealed mimic's body centre goes (boss 2026-12-13: "never walk on the water"): standing on whatever solid
-- is under it (a raft floor, a roof, a shoal above the sea), else swimming low in the sea with only its top out.
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Exclude
groundRay.IgnoreWater = true
local function bodyY(at: Vector3): number
	local sea = Config.RAFT_DECK_Y + 0.2 -- the terrain sea rounds up to the deck's middle
	local filter: { Instance } = { workspace:FindFirstChild("Mimics") :: Instance }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(filter, p.Character)
		end
	end
	groundRay.FilterDescendantsInstances = filter
	local from = Vector3.new(at.X, sea + Config.MIMIC_STEP_UP, at.Z)
	local hit = workspace:Raycast(from, Vector3.new(0, -Config.MIMIC_STEP_UP - 1, 0), groundRay)
	if hit and hit.Position.Y > sea - 0.3 then
		return hit.Position.Y + BODY_SIZE.Y / 2
	end
	return sea + BODY_SIZE.Y / 2 - Config.MIMIC_SWIM_SINK
end

local function coreOf(raft: Model): Vector3
	return Vector3.new(
		(raft:GetAttribute("OriginX") :: number?) or 0,
		(raft:GetAttribute("OriginY") :: number?) or Config.RAFT_DECK_Y,
		(raft:GetAttribute("OriginZ") :: number?) or 0
	)
end

-- Act of the raft's owner (crew leader); 1 if unknown.
local function actOf(raft: Model): number
	local userId = raft:GetAttribute("OwnerUserId")
	local owner = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	local act = owner and owner:GetAttribute("Act")
	if typeof(act) == "number" and act == act and act >= 1 then
		return math.floor(act)
	end
	return 1
end

-- Every raft somebody is playing on right now (no mimics at empty or offline rafts).
-- The crew's own day on this raft (highest RunDay aboard; raid days count on it, not the server's day).
local function crewDay(raft: Model): number
	local best = 0
	for _, p in Players:GetPlayers() do
		local d = p:GetAttribute("RunDay")
		if typeof(d) == "number" and d > best and RaftService.GetPlayRaft(p) == raft then
			best = d
		end
	end
	return if best > 0 then best else (workspace:GetAttribute("ServerDay") :: number?) or 1
end

-- Tell the crew on this raft (Shop.client pops "Raid!"): Player attribute RaidNight / DayRaid.
local function markCrew(raft: Model, attribute: string, value: boolean?)
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			p:SetAttribute(attribute, value)
		end
	end
end

local function playRafts(): { Model }
	local seen: { [Model]: boolean } = {}
	local list: { Model } = {}
	for _, player in Players:GetPlayers() do
		local raft = RaftService.GetPlayRaft(player)
		if raft and raft.Parent and not seen[raft] then
			seen[raft] = true
			table.insert(list, raft)
		end
	end
	return list
end

-- Nearest raft piece to a point. Pieces other than the core come first; the core only if nothing else is left.
local function nearestPiece(raft: Model, from: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDist = math.huge
	local core: BasePart? = nil
	for _, child in raft:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute("GridX") ~= nil then
			if child:GetAttribute("PieceType") == "Core" then
				core = child
			else
				local d = (flat(child.Position) - flat(from)).Magnitude
				if d < bestDist then
					best, bestDist = child, d
				end
			end
		end
	end
	return best or core
end

-- Story (story.md §1): mimics come from the dark of the Hollow and love heat and light. While the crew's campfire
-- burns, they swim to it and attack the fire's floor first (brother A 2026-12-09: "meanings behind things").
local function firePiece(raft: Model): BasePart?
	local fuel = raft:GetAttribute("FireFuel")
	if not Config.MIMIC_SEEK_FIRE or typeof(fuel) ~= "number" or fuel <= 0 then
		return nil
	end
	local cell = Config.RAFT_HEARTH_CELL
	for _, d in raft:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("GridX") == cell[1] and d:GetAttribute("GridZ") == cell[2] then
			return d
		end
	end
	return nil
end

local function aliveRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end

local function makeBar(body: BasePart): Frame
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = UDim2.fromOffset(70, 8)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 80
	gui.Parent = body
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = EYE_COLOR
	fill.BorderSizePixel = 0
	fill.Parent = back
	return fill
end

local function updateBar(m: Mimic)
	m.model:SetAttribute("Health", m.health)
	if m.bar then
		m.bar.Size = UDim2.fromScale(math.clamp(m.health / m.maxHealth, 0, 1), 1)
	end
end

local function reveal(m: Mimic)
	if m.revealed or m.dead then
		return
	end
	m.revealed = true
	m.model:SetAttribute("Revealed", true)
	local body = m.body
	local pos = flat(body.Position) + Vector3.new(0, bodyY(body.Position), 0)
	PlankLook.Remove(body)
	body.Size = BODY_SIZE
	body.Color = BODY_COLOR
	body.Material = Enum.Material.SmoothPlastic
	body.CFrame = CFrame.lookAt(pos, pos + body.CFrame.LookVector * Vector3.new(1, 0, 1))
	-- AI art pass 4: a purple crate mesh over the Body (look only). The Body stays the part that is hit and moved.
	local front = -BODY_SIZE.Z / 2
	if meshTemplate then
		local mesh = meshTemplate:Clone()
		mesh.Name = "CrateMesh"
		mesh.Size = MESH_SIZE
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.CanQuery = false
		mesh.CFrame = body.CFrame
		mesh.Parent = m.model
		body.Transparency = 1
		front = -MESH_SIZE.Z / 2
	end
	-- Quality pass: a box with a glowing mouth, teeth and its plank "lid" still on top, so a kid sees at once
	-- that the plank was a monster. These only look; the Body stays the one part that is hit and moved.
	local function deco(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		if meshTemplate and (name == "Mouth" or name == "Tooth" or name == "Lid") then
			return -- the crate mesh has its own teeth, tongue and lid
		end
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CFrame = body.CFrame * cf
		p.Parent = m.model
	end
	deco("Mouth", Vector3.new(2.2, 0.35, 0.1), CFrame.new(0, -0.5, front - 0.02), EYE_COLOR, Enum.Material.Neon)
	for i = 0, 3 do
		deco("Tooth", Vector3.new(0.3, 0.35, 0.12), CFrame.new(-0.825 + i * 0.55, -0.2, front - 0.04), TOOTH_COLOR, Enum.Material.SmoothPlastic)
	end
	deco(
		"Lid",
		Vector3.new(BODY_SIZE.X + 0.4, 0.3, BODY_SIZE.Z + 0.6),
		CFrame.new(0, BODY_SIZE.Y / 2 + 0.35, 0.4) * CFrame.Angles(math.rad(-18), 0, 0),
		DISGUISE_COLOR,
		Enum.Material.WoodPlanks
	)
	for _, side in { -0.6, 0.6 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.6, 0.6, 0.6)
		eye.Material = Enum.Material.Neon
		eye.Color = EYE_COLOR
		eye.Anchored = true
		eye.CanCollide = false
		eye.CanTouch = false
		eye.CFrame = body.CFrame * CFrame.new(side, 0.8, front)
		eye.Parent = m.model
	end
	-- Weak spot (WEAK_SPOTS): a glowing bulb on top, like a lure (hit it for more damage).
	local topY = (if meshTemplate then MESH_SIZE.Y else BODY_SIZE.Y) / 2
	HitMarkerService.AddWeakGlow(body, CFrame.new(0, topY + 0.55, 0.3), 1.1, m.model, false)
	m.bar = makeBar(body)
	updateBar(m)
	-- Clean water wake & reveal splash for swimming water mimics
	if not m.guard then
		local wake = Instance.new("ParticleEmitter")
		wake.Name = "WaterWake"
		WaterLook.Spray(wake)
		wake.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.08) })
		wake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		wake.Lifetime = NumberRange.new(0.35, 0.6)
		wake.Speed = NumberRange.new(5, 11)
		wake.SpreadAngle = Vector2.new(65, 65)
		wake.Acceleration = Vector3.new(0, -28, 0)
		wake.EmissionDirection = Enum.NormalId.Top
		wake.Rate = 10
		local inWater = body.Position.Y <= Config.RAFT_DECK_Y + 0.2 + BODY_SIZE.Y / 2 - 0.1
		wake.Enabled = inWater
		wake.Parent = body
		if inWater then
			wake:Emit(20)
		end
	end
	-- Its first attack comes a moment after it shows itself, so players can react.
	m.nextAttack = os.clock() + Config.MIMIC_ATTACK_COOLDOWN
end

local function despawn(m: Mimic)
	if m.dead then
		return
	end
	m.dead = true
	mimics[m.model] = nil
	local model = m.model
	if m.loot then
		CarryService.Release(m.loot, m.body.Position) -- beaten: it lets your thing go
		m.loot = nil
	end
	for _, part in model:GetDescendants() do
		if part:IsA("ParticleEmitter") then
			part.Enabled = false
		elseif part:IsA("BasePart") then
			TweenService:Create(part, TweenInfo.new(1.2), {
				CFrame = part.CFrame - Vector3.new(0, 8, 0),
				Transparency = 1,
			}):Play()
		end
	end
	task.delay(1.3, function()
		model:Destroy()
	end)
end

local function spawnAt(raft: Model, at: Vector3?, raid: boolean?): Model?
	if not raft.Parent then
		return nil
	end
	local act = actOf(raft)
	local scale = 1 + (act - 1) * Config.MIMIC_ACT_SCALE
	local angle = math.random() * math.pi * 2
	local core = coreOf(raft)
	local pos = Vector3.new(
		core.X + math.cos(angle) * Config.MIMIC_SPAWN_DISTANCE,
		Config.RAFT_DECK_Y + (Config.DEBRIS_FLOAT_OFFSET or 0),
		core.Z + math.sin(angle) * Config.MIMIC_SPAWN_DISTANCE
	)
	if at then
		pos = Vector3.new(at.X, pos.Y, at.Z)
	end

	local model = Instance.new("Model")
	model.Name = "Mimic"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = DISGUISE_SIZE
	body.Color = DISGUISE_COLOR
	body.Material = Enum.Material.WoodPlanks
	PlankLook.Apply(body) -- looks just like a real floating plank
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = true
	body.CFrame = CFrame.lookAt(pos, Vector3.new(core.X, pos.Y, core.Z))
	body.Parent = model
	model.PrimaryPart = body

	-- a mutated mimic (MutationService rolls: more often far out and at night): tougher and/or faster
	local mut = MutationService.Apply(model, "Mimic", pos)
	local healthMult = (mut and mut.Health) or 1
	local maxHealth = math.floor(Config.MIMIC_MAX_HEALTH * scale * healthMult + 0.5)
	model:SetAttribute("Health", maxHealth)
	model:SetAttribute("MaxHealth", maxHealth)
	model:SetAttribute("Revealed", false)
	model:SetAttribute("RaftName", raft.Name)
	model.Parent = folder

	mimics[model] = {
		model = model,
		body = body,
		raft = raft,
		health = maxHealth,
		maxHealth = maxHealth,
		scale = scale,
		revealed = false,
		nextAttack = 0,
		dead = false,
		bar = nil,
		raid = raid == true,
		loot = nil,
		speedMult = (mut and mut.Speed) or 1,
		healthMult = healthMult,
	}
	model:SetAttribute("Raider", raid == true)
	return model
end

-- The bite (brother A 2026-12-10: "all enemies have attack animations"): a quick hop forward with the front tipped
-- down, then it settles back. Drawn on top of where it really is (poseOff), so it never drifts.
local function strikePose(m: Mimic): CFrame
	local windAt, windup = m.windAt, m.windup
	if windAt and windup and windup > 0 then
		-- the tell: it rears up and back, lid side high, and shivers before it lunges
		local k = math.clamp((os.clock() - windAt) / windup, 0, 1)
		local e = math.sin(k * math.pi / 2)
		local shake = if k > 0.5 then math.sin(os.clock() * 60) * 0.12 * k else 0
		return CFrame.new(shake, 0.9 * e, 0.9 * e) * CFrame.Angles(math.rad(24) * e, 0, 0)
	end
	local since = os.clock() - (m.strikeAt or -math.huge)
	if since >= 0.4 then
		return CFrame.identity
	end
	local k = if since < 0.08 then since / 0.08 else 1 - (since - 0.08) / 0.32
	local e = math.sin(k * math.pi / 2)
	return CFrame.new(0, 0.7 * e, -1.8 * e) * CFrame.Angles(-math.rad(18) * e, 0, 0)
end

-- An attack happened: wait for the next one, lunge, and tell clients (HitSounds plays the whoosh).
local function struck(m: Mimic, now: number)
	m.nextAttack = now + Config.MIMIC_ATTACK_COOLDOWN
	m.strikeAt = os.clock()
	m.model:SetAttribute("Strike", (m.model:GetAttribute("Strike") or 0) + 1)
end

-- Moves the mimic toward `target` (flat), stopping `stopAt` studs short. Faces the target.
local function moveToward(m: Mimic, target: Vector3, speed: number, stopAt: number, dt: number)
	speed *= m.speedMult
	local body = m.body
	local here = body.Position - (m.poseOff or Vector3.zero)
	local offset = flat(target) - flat(here)
	local dist = offset.Magnitude
	local newPos = Vector3.new(here.X, here.Y, here.Z)
	if dist > stopAt and dist > 1e-3 then
		local step = math.min(speed * dt, dist - stopAt)
		newPos += offset.Unit * step
		-- never through a wall (boss 2026-12-13, SolidService): a ledge it can climb (MIMIC_STEP_UP) is fine, a taller
		-- wall stops it or it slides along it
		local feet = Vector3.new(here.X, here.Y - BODY_SIZE.Y / 2, here.Z)
		local slid = SolidService.Slide(feet, Vector3.new(newPos.X, feet.Y, newPos.Z), {
			ignore = { m.model },
			climb = Config.MIMIC_STEP_UP,
			knee = BODY_SIZE.Y * 0.5,
			radius = BODY_SIZE.X / 2,
		})
		newPos = Vector3.new(slid.X, newPos.Y, slid.Z)
	end
	local y = here.Y
	if m.revealed then -- climbs onto floors and roofs, drops back into the sea to swim (eased, no pop)
		y += (bodyY(newPos) - here.Y) * math.min(1, dt * Config.MIMIC_CLIMB_RATE)
		newPos = Vector3.new(newPos.X, y, newPos.Z)
	end
	local look = if dist > 1e-3 then Vector3.new(target.X, y, target.Z) else newPos + body.CFrame.LookVector
	local cf = CFrame.lookAt(newPos, look) * strikePose(m)
	m.poseOff = cf.Position - newPos
	m.model:PivotTo(cf)
	local wake = body:FindFirstChild("WaterWake")
	if wake and wake:IsA("ParticleEmitter") then
		wake.Enabled = m.revealed and y <= Config.RAFT_DECK_Y + 0.2 + BODY_SIZE.Y / 2 - 0.1
	end
end

-- The light (shared Light.luau): the campfire's big circle ("SafeRadius") and a small circle round every torch.
-- Mimics love it but can't come in: they swim to its edge, circle there and only hit players and floors in the dark
-- (brother A 2026-12-09: torches protect the dark parts of the boat). Raiders ignore it.
local function safeOf(raft: Model): number
	local r = raft:GetAttribute("SafeRadius")
	return if typeof(r) == "number" then r else 0
end

-- Nearest EDGE floor in the dark (nil if the light covers the whole edge). Random mimics stay in the water
-- (brother A 2026-12-10: "no random monsters get on base"), so they only reach the outside floors.
local function nearestOutside(raft: Model, from: Vector3, circles: { Light.Circle }): BasePart?
	local best: BasePart? = nil
	local bestDist = math.huge
	for _, child in Light.EdgePieces(raft) do
		if not Light.IsLit(raft, child.Position, circles) then
			local d = (flat(child.Position) - flat(from)).Magnitude
			if d < bestDist then
				best, bestDist = child, d
			end
		end
	end
	return best
end

-- Random mimics never stand on a floor: push the body out over the water, away from the core.
local function offDeck(m: Mimic)
	local raft = m.raft
	local here = m.body.Position
	local out = flat(here) - flat(coreOf(raft))
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.new(1, 0, 0)
	local p = flat(here)
	for _ = 1, 16 do
		local on = false
		for _, c in raft:GetChildren() do
			if c:IsA("BasePart") and c:GetAttribute("GridX") ~= nil then
				local d = p - flat(c.Position)
				if math.abs(d.X) < c.Size.X / 2 + 1.5 and math.abs(d.Z) < c.Size.Z / 2 + 1.5 then
					on = true
					break
				end
			end
		end
		if not on then
			break
		end
		p += out * 3
	end
	local move = p - flat(here)
	if move.Magnitude > 1e-3 then
		m.model:PivotTo(m.model:GetPivot() + move)
	end
end

-- How far out the torch ring reaches (the farthest floor + a torch circle).
local function ringRadius(raft: Model, core: Vector3): number
	local far = 0
	for _, c in raft:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("GridX") ~= nil then
			far = math.max(far, (flat(c.Position) - flat(core)).Magnitude)
		end
	end
	return far + Config.RAFT_CELL_SIZE / 2 + Config.TORCH_KINDS.Torch.Radius
end

-- A point on the fire light's edge, a little round from where the mimic is (it circles the light).
local function edgePoint(core: Vector3, here: Vector3, safe: number, turn: number): Vector3
	local dir = flat(here) - flat(core)
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(1, 0, 0)
	local rotated = CFrame.Angles(0, turn, 0):VectorToWorldSpace(dir)
	return core + rotated * (safe + Config.LIGHT_EDGE_GAP)
end

-- Never inside a light: push the body back out to the edge.
local function keepOut(m: Mimic, circles: { Light.Circle })
	if #circles == 0 then
		return
	end
	local body = m.body
	local pos = Light.PushOut(m.raft, body.Position, Config.LIGHT_EDGE_GAP, circles)
	if pos then
		m.model:PivotTo(m.model:GetPivot() + (pos - body.Position))
	end
end

local function nearestPlayer(here: Vector3, core: Vector3, range: number, ok: (Vector3) -> boolean): (BasePart?, Humanoid?)
	local targetRoot: BasePart? = nil
	local targetHumanoid: Humanoid? = nil
	local bestDist = range
	for _, player in Players:GetPlayers() do
		local root, humanoid = aliveRoot(player)
		if root and humanoid and ok(root.Position) then
			local d = (flat(root.Position) - flat(here)).Magnitude
			if d <= bestDist and (flat(root.Position) - flat(core)).Magnitude <= Config.MIMIC_LEASH + 40 then
				targetRoot, targetHumanoid, bestDist = root, humanoid, d
			end
		end
	end
	return targetRoot, targetHumanoid
end

-- Raid night (brother A 2026-12-09 "when enemies raid they try to put out the fire and steal valuables that are
-- loose"): grab the nearest loose thing and swim off with it, else go for the fire and put it out. Hits players in
-- the way. Beat it before it gets away and it drops your thing.
local function raidStep(m: Mimic, dt: number, now: number, core: Vector3)
	local raft = m.raft
	if not m.revealed then
		reveal(m)
	end
	local here = m.body.Position
	if m.loot then
		if not m.loot.Parent then
			m.loot = nil
		else
			local away = flat(here) - flat(core)
			away = if away.Magnitude > 1e-3 then away.Unit else Vector3.new(1, 0, 0)
			moveToward(m, core + away * (Config.MIMIC_RAID_FLEE + 5), Config.MIMIC_SPEED, 0, dt)
			if (flat(m.body.Position) - flat(core)).Magnitude >= Config.MIMIC_RAID_FLEE then
				local loot = m.loot
				m.loot = nil
				local item, amount = loot:GetAttribute("Item"), loot:GetAttribute("Amount")
				if typeof(item) == "string" then -- RaiderNestService keeps it in the nest's chest
					stolenEvent:Fire(raft, item, if typeof(amount) == "number" then amount else 1)
				end
				loot:Destroy() -- gone with your thing
				despawn(m)
			end
			return
		end
	end
	local reach = Config.MIMIC_ATTACK_RANGE
	-- 1) loose things
	local best: BasePart? = nil
	local bestDist = math.huge
	for _, p in CarryService.LooseFor(raft) do
		local d = (flat(p.Position) - flat(here)).Magnitude
		if d < bestDist then
			best, bestDist = p, d
		end
	end
	local root, humanoid = nearestPlayer(here, core, reach, function()
		return true
	end)
	if root and humanoid and now >= m.nextAttack and math.abs(root.Position.Y - here.Y) <= 10 then
		GearService.Hurt(humanoid, Config.MIMIC_PLAYER_DAMAGE * m.scale)
		struck(m, now)
	end
	if best then
		moveToward(m, best.Position, Config.MIMIC_CHASE_SPEED, 1, dt)
		if (flat(best.Position) - flat(m.body.Position)).Magnitude <= 3.5 and best:GetAttribute("StolenBy") == nil then
			CarryService.Steal(best, m.model)
			m.loot = best
		end
		return
	end
	-- 2) the fire
	local fire = firePiece(raft)
	if fire then
		moveToward(m, fire.Position, Config.MIMIC_CHASE_SPEED, reach * 0.6, dt)
		if now >= m.nextAttack and (flat(fire.Position) - flat(m.body.Position)).Magnitude <= reach then
			local fuel = (raft:GetAttribute("FireFuel") :: number?) or 0
			raft:SetAttribute("FireFuel", math.max(0, fuel - Config.MIMIC_RAID_DOUSE))
			struck(m, now)
		end
		return
	end
	-- 3) fire out, nothing loose: bite the nearest floor
	local piece = nearestPiece(raft, here)
	if piece then
		moveToward(m, piece.Position, Config.MIMIC_CHASE_SPEED, reach * 0.6, dt)
		if now >= m.nextAttack and (flat(piece.Position) - flat(m.body.Position)).Magnitude <= reach then
			local gx, gz = piece:GetAttribute("GridX"), piece:GetAttribute("GridZ")
			if typeof(gx) == "number" and typeof(gz) == "number" then
				RaftService.Damage(raft, gx, gz, Config.MIMIC_RAFT_DAMAGE * m.scale)
			end
			struck(m, now)
		end
	end
end

-- A nest guard (RaiderNestService): waits at its post, goes for the nearest player who comes within its leash, never
-- strays further than that, and never hurts a player who is dodging.
local function guardStep(m: Mimic, dt: number, now: number)
	local home = m.guard :: Vector3
	local leash = m.leash or 40
	local here = m.body.Position
	local best: BasePart? = nil
	local bestHumanoid: Humanoid? = nil
	local bestDist = Config.MIMIC_AGGRO_RANGE * 1.6
	for _, player in Players:GetPlayers() do
		local root, humanoid = aliveRoot(player)
		if root and humanoid and (flat(root.Position) - flat(home)).Magnitude <= leash then
			local d = (flat(root.Position) - flat(here)).Magnitude
			if d <= bestDist then
				best, bestHumanoid, bestDist = root, humanoid, d
			end
		end
	end
	local reach = Config.MIMIC_ATTACK_RANGE
	if best and bestHumanoid then
		local windAt = m.windAt
		if windAt then
			-- rearing up (the tell): it stays put, facing them; the bite lands only if they are still in reach
			moveToward(m, best.Position, 0, reach * 0.6, dt)
			if now - windAt >= (m.windup or 0) then
				m.windAt = nil
				local close = (flat(best.Position) - flat(m.body.Position)).Magnitude <= reach * 1.2
				local victim = Players:GetPlayerFromCharacter(bestHumanoid.Parent)
				if close and math.abs(best.Position.Y - m.body.Position.Y) <= 10 and not (victim and victim:GetAttribute("Dodging") == true) then
					GearService.Hurt(bestHumanoid, Config.MIMIC_PLAYER_DAMAGE * m.scale)
				end
				struck(m, now)
			end
		else
			moveToward(m, best.Position, Config.MIMIC_CHASE_SPEED, reach * 0.6, dt)
			local close = (flat(best.Position) - flat(m.body.Position)).Magnitude <= reach
			if now >= m.nextAttack and close and math.abs(best.Position.Y - m.body.Position.Y) <= 10 then
				m.windAt = now
				m.model:SetAttribute("WindUp", (m.model:GetAttribute("WindUp") or 0) + 1)
			end
		end
	else
		m.windAt = nil
		moveToward(m, home, Config.MIMIC_SPEED, 1, dt)
	end
	local off = flat(m.body.Position) - flat(home)
	if off.Magnitude > leash then
		m.model:PivotTo(m.model:GetPivot() - off.Unit * (off.Magnitude - leash))
	end
end

-- The lunge (fixes-9: "it circles out of reach so V does nothing from the deck"): while it waits outside the light,
-- it swims to the bit of the edge nearest a player, rears up (the WindUp tell) and surges in at them for a moment,
-- into hitting range, then the light drives it back out. The light still protects: the snap only hurts a player
-- standing in the dark. That surge is the clear moment to hit it with V.
local function lungeStep(m: Mimic, dt: number, now: number, core: Vector3, safe: number, circles: { Light.Circle }): boolean
	local L = Config.MIMIC_LUNGE
	local here = m.body.Position
	local best: BasePart? = nil
	local bestHumanoid: Humanoid? = nil
	local bestDist = L.Range
	for _, player in Players:GetPlayers() do
		local root, humanoid = aliveRoot(player)
		if root and humanoid and math.abs(root.Position.Y - here.Y) <= 10 then
			local d = (flat(root.Position) - flat(here)).Magnitude
			if d < bestDist then
				best, bestHumanoid, bestDist = root, humanoid, d
			end
		end
	end
	if not best or not bestHumanoid then
		m.lungeAt = nil
		return false
	end
	local lungeAt = m.lungeAt
	if lungeAt then
		local e = now - lungeAt
		if e < L.Windup then
			moveToward(m, best.Position, 0, 1, dt) -- rearing up at the edge, facing them
			keepOut(m, circles)
		elseif e < L.Windup + L.Surge then
			moveToward(m, best.Position, L.Speed, Config.MIMIC_ATTACK_RANGE * 0.6, dt) -- in at them, light or not
			if not m.lungeBit and (flat(best.Position) - flat(m.body.Position)).Magnitude <= Config.MIMIC_ATTACK_RANGE * 1.2 then
				m.lungeBit = true
				local victim = Players:GetPlayerFromCharacter(bestHumanoid.Parent)
				local lit = Light.IsLit(m.raft, best.Position, circles)
				if not lit and not (victim and victim:GetAttribute("Dodging") == true) then
					GearService.Hurt(bestHumanoid, Config.MIMIC_PLAYER_DAMAGE * m.scale)
				end
			end
		else
			m.lungeAt = nil
			m.nextLunge = now + L.Gap
			keepOut(m, circles)
		end
		offDeck(m)
		return true
	end
	if now < (m.nextLunge or 0) then
		return false
	end
	local spot = edgePoint(core, best.Position, safe, 0)
	if (flat(spot) - flat(here)).Magnitude > 3 then
		moveToward(m, spot, Config.MIMIC_CHASE_SPEED, 1, dt)
		keepOut(m, circles)
		offDeck(m)
		return true
	end
	m.lungeAt, m.lungeBit = now, false
	m.model:SetAttribute("WindUp", (m.model:GetAttribute("WindUp") or 0) + 1)
	return true
end

local function step(m: Mimic, dt: number, now: number)
	local raft = m.raft
	if not raft.Parent then
		despawn(m)
		return
	end
	if m.guard then
		guardStep(m, dt, now)
		return
	end
	local here = m.body.Position
	local core = coreOf(raft)
	if m.raid then
		raidStep(m, dt, now, core)
		return
	end
	local safe = safeOf(raft)
	local circles = Light.Circles(raft)
	local function dark(pos: Vector3): boolean
		return not Light.IsLit(raft, pos, circles)
	end

	if raft:GetAttribute("Sealed") == true then
		-- Torches all the way round (LightService): it can't get in. It circles outside the ring and waits.
		if lungeStep(m, dt, now, core, math.max(safe, ringRadius(raft, core)), circles) then
			return
		end
		moveToward(m, edgePoint(core, here, math.max(safe, ringRadius(raft, core)), 0.35), Config.MIMIC_SPEED, 0, dt)
		keepOut(m, circles)
		offDeck(m)
		return
	end

	if not m.revealed then
		-- Drawn to the light: the fire (or nearest floor) if it's outside the light, else the light's edge.
		local piece = firePiece(raft) or nearestPiece(raft, here)
		if not piece then
			despawn(m)
			return
		end
		local goal = if dark(piece.Position) then piece.Position else edgePoint(core, here, safe, 0)
		if (flat(goal) - flat(here)).Magnitude <= Config.MIMIC_REVEAL_DISTANCE + Config.RAFT_CELL_SIZE / 2 then
			reveal(m)
		else
			moveToward(m, goal, Config.MIMIC_SPEED, 0, dt)
			keepOut(m, circles)
			offDeck(m)
		end
		return
	end

	-- Revealed: nearest living player close to it and outside the light, else the nearest floor outside the light,
	-- else it circles the edge and waits.
	local targetRoot, targetHumanoid = nearestPlayer(here, core, Config.MIMIC_AGGRO_RANGE, dark)
	-- PlayersOnly (a boss's half-time helpers, Config.BOSS_HITS_RAFT): never bites floors, only players.
	local piece = if targetRoot or m.model:GetAttribute("PlayersOnly") == true then nil else nearestOutside(raft, here, circles)

	local targetPos: Vector3
	if targetRoot then
		targetPos = targetRoot.Position
	elseif piece then
		targetPos = piece.Position
	else
		if lungeStep(m, dt, now, core, safe, circles) then
			return
		end
		moveToward(m, edgePoint(core, here, safe, 0.35), Config.MIMIC_SPEED, 0, dt)
		keepOut(m, circles)
		offDeck(m)
		return
	end

	-- It bites from the water: a floor from beside it, a player only when they stand near the edge.
	local reach = Config.MIMIC_ATTACK_RANGE + (if piece then Config.RAFT_CELL_SIZE / 2 else 0)
	moveToward(m, targetPos, Config.MIMIC_CHASE_SPEED, if piece then Config.RAFT_CELL_SIZE / 2 + 1 else reach * 0.6, dt)
	keepOut(m, circles)
	offDeck(m)

	if now < m.nextAttack then
		return
	end
	local distNow = (flat(targetPos) - flat(m.body.Position)).Magnitude
	if distNow > reach then
		return
	end
	if targetRoot and targetHumanoid then
		if math.abs(targetRoot.Position.Y - m.body.Position.Y) > 10 then
			return
		end
		GearService.Hurt(targetHumanoid, Config.MIMIC_PLAYER_DAMAGE * m.scale)
	elseif piece then
		local gx = piece:GetAttribute("GridX")
		local gz = piece:GetAttribute("GridZ")
		if typeof(gx) == "number" and typeof(gz) == "number" then
			RaftService.Damage(raft, gx, gz, Config.MIMIC_RAFT_DAMAGE * m.scale)
		end
	end
	struck(m, now)
end

-- Raiders come on a boat (brother A 2026-12-10: "unless the random raiders come on their boats ... splashes on edges
-- when enemies come on boats"): a dark dinghy rows in from the sea to the raft's edge, a big splash, and the raiders
-- climb aboard there. The boat waits at the edge until dawn (clearAll) as the sign of where they came from.
local boats: { Model } = {}
local function raiderBoat(raft: Model, count: number)
	local core = coreOf(raft)
	-- from the side the evening warning showed (RaiderNestService: toward their nest), else anywhere
	local told = raft:GetAttribute("RaidAngle")
	local angle = if typeof(told) == "number" and told == told then told else math.random() * math.pi * 2
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local surface = Config.RAFT_DECK_Y + 0.25
	local halfBow = 13 -- BowProw extends 11.8 studs ahead of hull center; keep strictly outside ringRadius(raft, core) + halfBow
	local stopDist = math.max(18, ringRadius(raft, core) + halfBow)
	local from = Vector3.new(core.X, surface, core.Z) + dir * (Config.RAIDER_BOAT_FROM + halfBow)
	local edge = Vector3.new(core.X, surface, core.Z) + dir * stopDist

	local m = Instance.new("Model")
	m.Name = "RaiderBoat"

	-- Real multi-part Raider War Canoe / Skiff (tapered bow & stern, ribbed gunwales, benches, mast, lantern & visible raiders)
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(6.2, 1.4, 14)
	hull.Color = Color3.fromRGB(78, 52, 36)
	hull.Material = Enum.Material.WoodPlanks
	hull.Anchored = true
	hull.CanCollide = false
	hull.CanTouch = false
	hull.CanQuery = false
	hull.CFrame = CFrame.lookAt(from, edge)
	hull.Parent = m

	local function attach(name: string, size: Vector3, off: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat or Enum.Material.Wood
		if shape then
			p.Shape = shape
		end
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = hull.CFrame * off
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = hull
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- Tapered bow (-Z faces travel direction) & stern (+Z)
	attach("BowProw", Vector3.new(6.0, 2.2, 5.2), CFrame.new(0, 0.4, -9.2) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(68, 44, 30), Enum.Material.WoodPlanks, Enum.PartType.Wedge)
	attach("Stern", Vector3.new(6.0, 1.9, 4.0), CFrame.new(0, 0.25, 8.8), Color3.fromRGB(68, 44, 30), Enum.Material.WoodPlanks, Enum.PartType.Wedge)
	-- Side gunwales + ribs
	for _, sx in { -2.85, 2.85 } do
		attach("Gunwale", Vector3.new(0.65, 1.5, 14.2), CFrame.new(sx, 0.95, 0), Color3.fromRGB(98, 66, 44), Enum.Material.WoodPlanks)
		attach("Oar", Vector3.new(0.32, 0.32, 8.5), CFrame.new(sx * 1.45, 0.8, -1.2) * CFrame.Angles(0, math.rad(if sx < 0 then 64 else -64), math.rad(if sx < 0 then -22 else 22)), Color3.fromRGB(134, 96, 58), Enum.Material.Wood)
	end
	-- Cross benches
	for _, bz in { -3.8, 0.5, 4.5 } do
		attach("Bench", Vector3.new(5.2, 0.45, 1.4), CFrame.new(0, 0.85, bz), Color3.fromRGB(116, 78, 48), Enum.Material.WoodPlanks)
	end
	-- Raider mast, tattered crimson sail & glowing bow lantern
	attach("Mast", Vector3.new(0.55, 8.5, 0.55), CFrame.new(0, 4.6, 1.5), Color3.fromRGB(64, 46, 32), Enum.Material.Wood)
	attach("YardArm", Vector3.new(6.2, 0.35, 0.35), CFrame.new(0, 7.6, 1.3), Color3.fromRGB(64, 46, 32), Enum.Material.Wood)
	attach("TatteredSail", Vector3.new(5.6, 4.8, 0.18), CFrame.new(0, 5.2, 1.15), Color3.fromRGB(154, 38, 38), Enum.Material.Fabric)
	local bowLamp = attach("BowLantern", Vector3.new(0.9, 1.1, 0.9), CFrame.new(0, 2.2, -10.5), Color3.fromRGB(255, 140, 62), Enum.Material.Neon)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 130, 58)
	pl.Range = 28
	pl.Brightness = 1.6
	pl.Shadows = false
	pl.Parent = bowLamp

	-- Visible raider crew riding in the canoe so it never looks like an empty plank
	local passengers: { BasePart } = {}
	local nCrew = math.clamp(count, 1, 3)
	for ci = 1, nCrew do
		local zOff = -3.8 + (ci - 1) * 4.0
		local torso = attach("RaiderTorso", Vector3.new(1.9, 2.2, 1.3), CFrame.new((ci % 2 - 0.5) * 1.4, 2.2, zOff), Color3.fromRGB(62, 54, 48), Enum.Material.Fabric)
		local head = attach("RaiderHead", Vector3.new(1.4, 1.4, 1.4), CFrame.new((ci % 2 - 0.5) * 1.4, 3.8, zOff), Color3.fromRGB(84, 96, 78), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		table.insert(passengers, torso)
		table.insert(passengers, head)
	end

	local splash = Instance.new("ParticleEmitter")
	WaterLook.Spray(splash) -- real-looking water beads, no soft mist
	splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.12) })
	splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
	splash.Lifetime = NumberRange.new(0.5, 0.8)
	splash.Speed = NumberRange.new(14, 24)
	splash.SpreadAngle = Vector2.new(50, 50)
	splash.Acceleration = Vector3.new(0, -40, 0)
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Rate = 12
	splash.Parent = hull
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1
			TweenService:Create(part, TweenInfo.new(Config.RAIDER_BOAT_FADE), { Transparency = 0 }):Play()
		end
	end
	m.Parent = workspace
	table.insert(boats, m)
	local seconds = (from - edge).Magnitude / Config.RAIDER_BOAT_SPEED
	TweenService:Create(hull, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(edge, Vector3.new(core.X, surface, core.Z)) }):Play()
	task.delay(seconds, function()
		if not m.Parent or not raft.Parent then
			return
		end
		splash.Rate = 0
		splash:Emit(60) -- raiders leap ashore
		for _, p in passengers do
			p:Destroy()
		end
		local tangent = Vector3.new(-dir.Z, 0, dir.X)
		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		local excl: { Instance } = { folder, m }
		for _, pl in Players:GetPlayers() do
			if pl.Character then
				table.insert(excl, pl.Character)
			end
		end
		overlapParams.FilterDescendantsInstances = excl
		for i = 1, count do
			local cand = edge + tangent * ((i - (count + 1) / 2) * 3.5) + dir * 1.5
			for _ = 1, 4 do
				local checkPos = Vector3.new(cand.X, bodyY(cand), cand.Z)
				local blocked = false
				for _, hitPart in workspace:GetPartBoundsInBox(CFrame.new(checkPos), BODY_SIZE * 0.85, overlapParams) do
					if hitPart.CanCollide then
						blocked = true
						break
					end
				end
				if not blocked then
					break
				end
				cand += dir * 3
			end
			local spawned = spawnAt(raft, cand, true)
			if spawned then
				local rec = mimics[spawned]
				if rec then
					reveal(rec)
				end
			end
		end
	end)
end

local function spawnForRaft(raft: Model)
	if raft:GetAttribute("StormNight") == true then
		return -- B-AI: a storm night instead of mimics (StormNightService)
	end
	-- set raid nights per crew (RaidDays, Config.RAID_DAYS.Raiders)
	local raid = RaidDays.Night(crewDay(raft)) == "Raiders"
	markCrew(raft, "RaidNight", if raid then true else nil)
	local aboard = 0
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			aboard += 1
		end
	end
	-- a big crew (Everyone runs, up to 25) gets a bigger night: one more mimic per MIMIC_PLAYERS_EACH players
	local total = Config.MIMIC_PER_RAFT + math.floor(math.max(0, aboard - 1) / Config.MIMIC_PLAYERS_EACH)
		+ (if raid then Config.MIMIC_RAID_EXTRA else 0)
	local raiders = if raid then math.ceil(total / 2) else 0
	-- On a raid night half of them are raiders (on their boat); the rest still hunt in the dark.
	for _ = 1, total - raiders do
		spawnAt(raft, nil, false)
	end
	if raiders > 0 then
		raiderBoat(raft, raiders)
	end
end

local function spawnForAllRafts()
	local token = nightToken
	for _, raft in playRafts() do
		-- a fresh crew (sailed just before dusk) is safe until its first-day grace runs out (Config.FIRST_DAY_GRACE)
		local wait = RaftService.GraceLeft(raft)
		if wait > 0 then
			task.delay(wait, function()
				if token == nightToken and workspace:GetAttribute("IsNight") == true and raft.Parent then
					spawnForRaft(raft)
				end
			end)
		else
			spawnForRaft(raft)
		end
	end
end

local function clearAll()
	local list = {}
	for _, m in mimics do
		if not m.guard then -- nest guards stay until their nest is cleared or replaced
			table.insert(list, m)
		end
	end
	for _, m in list do
		despawn(m)
	end
	for _, b in boats do
		b:Destroy()
	end
	table.clear(boats)
end

local function onNightChanged()
	nightToken += 1
	local token = nightToken
	if workspace:GetAttribute("IsNight") == true then
		task.delay(Config.MIMIC_SPAWN_DELAY, function()
			if token == nightToken and workspace:GetAttribute("IsNight") == true then
				spawnForAllRafts()
			end
		end)
	else
		for _, p in Players:GetPlayers() do
			p:SetAttribute("RaidNight", nil)
		end
		clearAll()
		-- Some raids come by day (brother A 2026-12-10: "some raids don't happen at night, some happen during day"):
		-- on set crew days (Config.RAID_DAYS.DayBoat) a raider boat rows in at midday.
		task.delay(Config.DAY_SECONDS * Config.MIMIC_DAY_RAID_AT, function()
			if token ~= nightToken or workspace:GetAttribute("IsNight") == true then
				return
			end
			for _, raft in playRafts() do
				if RaidDays.DayBoat(crewDay(raft)) then
					markCrew(raft, "DayRaid", true)
					raiderBoat(raft, Config.MIMIC_DAY_RAID_SIZE)
					task.delay(30, function()
						markCrew(raft, "DayRaid", nil)
					end)
				end
			end
		end)
	end
end

local function reply(player: Player, ok: boolean, reason: string)
	requestEvent:FireClient(player, "Hit", ok, reason)
end

local function onRequest(player: Player, action: any, target: any, aim: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action ~= "Hit" then
		return
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	local last = lastHit[player]
	if not gun and last and now - last < Config.MIMIC_HIT_COOLDOWN then
		reply(player, false, "too fast")
		return
	end
	if not gun then
		lastHit[player] = now
	end

	local root = aliveRoot(player)
	if not root then
		reply(player, false, "dead")
		return
	end
	if typeof(target) ~= "Instance" then
		reply(player, false, "no mimic")
		return
	end
	local model: Instance = target
	if model:IsA("BasePart") and model.Parent then
		model = model.Parent
	end
	local m = if model:IsA("Model") then mimics[model] else nil
	if not m or m.dead then
		reply(player, false, "no mimic")
		return
	end
	if not gun and (root.Position - m.body.Position).Magnitude > Config.MIMIC_HIT_RANGE then
		reply(player, false, "too far")
		return
	end

	reveal(m)
	-- where the swing met it (the hit marker pops there) and whether that was the glowing bulb (server-checked)
	local at, aimed = HitMarkerService.Contact(player, m.model, aim)
	local weak = aimed and HitMarkerService.WeakHit(m.model, at)
	local damage = GearService.Damage(player, Config.MIMIC_HIT_DAMAGE, "Mimic") -- better weapon, bigger hit
	if weak then
		damage *= Config.WEAK_SPOTS.Multiplier
		HitMarkerService.WeakPulse(m.model)
	end
	m.health -= damage
	updateBar(m)
	HitMarkerService.Show(player, at, damage, nil, weak)
	local body = m.body
	body.Color = Color3.fromRGB(200, 60, 60)
	-- The Body is invisible under the crate mesh (AI art pass 4): flash the whole model with a Highlight too.
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.fromRGB(255, 60, 60)
	flash.FillTransparency = 0.35
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Parent = m.model
	task.delay(0.15, function()
		flash:Destroy()
		if body.Parent then
			body.Color = BODY_COLOR
		end
	end)

	if m.health <= 0 then
		despawn(m)
		for item, amount in Config.MIMIC_DROP do
			InventoryService.Add(player, item, amount)
		end
		MutationService.Beaten(m.model, player) -- a mutated one's extra loot
		killedEvent:Fire(player, m.model)
		reply(player, true, "killed")
	elseif gun and gun.KnockOff and not m.guard then
		despawn(m) -- Water Cannon / Pipe Blaster: knocked off the raft into the sea (no loot: it swims off)
		reply(player, true, "knocked")
	else
		reply(player, true, "hit")
	end
end

-- Studio-only test hook: ServerStorage.MimicServiceDebug:Invoke("Spawn" | "Clear" | "List").
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "MimicServiceDebug"
	hook.OnInvoke = function(command: string): any
		if command == "Spawn" then
			local n = 0
			for _, raft in playRafts() do
				if spawnAt(raft) then
					n += 1
				end
			end
			return n
		elseif command == "Clear" then
			clearAll()
			return true
		elseif command == "List" then
			local out = {}
			for _, m in mimics do
				table.insert(out, {
					health = m.health,
					revealed = m.revealed,
					raft = m.raft.Name,
					pos = m.body.Position,
				})
			end
			return out
		end
		return nil
	end
	hook.Parent = ServerStorage
end

-- Public API ---------------------------------------------------------------

function MimicService.SpawnAt(raft: Model, at: Vector3?): Model?
	return spawnAt(raft, at)
end

function MimicService.SpawnGuard(home: Model, at: Vector3, scale: number, leash: number, windup: number?): Model?
	local model = spawnAt(home, at, false)
	local m = model and mimics[model]
	if not model or not m then
		return nil
	end
	m.guard = Vector3.new(at.X, 0, at.Z)
	m.leash = leash
	m.windup = windup or 0.8
	m.scale = scale
	m.maxHealth = math.floor(Config.MIMIC_MAX_HEALTH * scale * m.healthMult + 0.5)
	m.health = m.maxHealth
	model:SetAttribute("MaxHealth", m.maxHealth)
	model:SetAttribute("Guard", true)
	reveal(m)
	return model
end

function MimicService.ClearAll()
	clearAll()
end

function MimicService.Remove(model: Model): boolean
	local m = mimics[model]
	if not m or m.dead then
		return false
	end
	despawn(m)
	return true
end

function MimicService.GetCount(): number
	local n = 0
	for _ in mimics do
		n += 1
	end
	return n
end

function MimicService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Mimics"
	folder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "MimicRequest"
	requestEvent.Parent = remotes
	-- Shooters (GunService): a shot that hits a mimic lands like a swing.
	ShotNow.Register("Mimic", function(inst: Instance): Instance?
		return if inst:IsA("Model") and mimics[inst] then inst else nil
	end, function(player: Player, target: Instance, at: Vector3)
		onRequest(player, "Hit", target, at)
	end)
end

-- Loads the revealed-mimic crate mesh once (yields, so it runs in its own thread). Failure keeps the box look.
local function loadMesh()
	local id = Config.MIMIC_MESH_ID
	if type(id) ~= "string" or id == "" then
		return
	end
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(id))
	end)
	if ok and result then
		local mesh = result :: MeshPart
		if type(Config.MIMIC_TEXTURE_ID) == "string" then
			mesh.TextureID = Config.MIMIC_TEXTURE_ID
		end
		meshTemplate = mesh
	else
		warn("[MimicService] mimic mesh did not load, using the box look:", result)
		LookRetry.Later("Mimic", loadMesh) -- try again later (a new asset can still be processing)
	end
end

function MimicService.Start()
	task.spawn(loadMesh)
	requestEvent.OnServerEvent:Connect(onRequest)
	workspace:GetAttributeChangedSignal("IsNight"):Connect(onNightChanged)
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
	end)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
	if workspace:GetAttribute("IsNight") == true then
		onNightChanged()
	end

	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulated += dt
		if accumulated < Config.MIMIC_TICK_SECONDS then
			return
		end
		local stepDt = math.min(accumulated, 0.5)
		accumulated = 0
		local now = os.clock()
		local list = {}
		for _, m in mimics do
			table.insert(list, m)
		end
		for _, m in list do
			if not m.dead then
				step(m, stepDt, now)
			end
		end
	end)
end

return MimicService
