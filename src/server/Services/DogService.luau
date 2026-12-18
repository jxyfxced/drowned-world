--!strict
-- Stray dogs (story.md "Stray dogs"; Config.DOGS; B-AI, Dogs v1). The server runs them all.
-- Wild strays live on the roofs of the places in Config.DOGS.Places (same perches as iguanas, IguanaService.PlacePerches),
-- woken when a player comes near. A player close by and level with the roof:
--   * holding a Config.DOGS.TameFoods meal in hand (v2: grilled fish in the Food slot, FoodService) -> State "Sniff" (wags, no attack); its E prompt (hold) feeds it -> tamed.
--   * else -> State "Growl" (eyes turn red: the tell), then "Chase" and bite (GearService.Hurt). Take a grilled fish
--     into your hand while it growls/chases and it calms down to "Sniff" (v2).
-- Hits take GearService.Damage(player, HitBase) off Health; at 0 it jumps into the sea (State "Flee") and goes.
-- Tame dogs (attribute Owner = UserId) leave their roof and trot after their owner ("Follow"), wait ("Stay") or
-- ("Attack", Dogs v2) run at the nearest wild dog / iguana within DOGS.AttackRange of the owner and bite it (wild dog
-- Health - AttackDamage, iguana knocked off its roof); with nothing near, Attack follows like Follow. Never players.
-- They go when the owner leaves or goes back to the Dock (InLobby). Max DOGS.MaxPerPlayer each.
-- Dogs are Models in workspace.Dogs, attributes State, Health, Owner, Bites; tame: Prey (name of what it goes for,
-- Attack only), AttackBites (bites landed); PrimaryPart "Body".
-- Player attributes: Dogs (how many you own), DogMode ("Follow" | "Stay" | "Attack").
-- Client requests: ReplicatedStorage.Remotes.DogRequest:FireServer("Hit", dogModel) | ("Cmd", "Follow" | "Stay" | "Attack")
--   The server checks: a live wild dog, cooldown, range, alive (Hit); a real mode, cooldown, owns a dog (Cmd).
--   Reply DogRequest:FireClient(player, action, ok, reason)  -- Hit: "hit" | "fled" | why not; Cmd: mode | why not;
--   also ("Tame", true, "tamed") after a feed.
-- Server API: DogService.SpawnOn(part: BasePart, kind: string?): Model?  -- one stray on top of a part (tests);
--             kind = a Config.DOGS.Kinds key (nil = rolled by Weight). Model attribute Kind.
--             DogService.Count(): number;  DogService.Owned(player): number

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LookRetry = require(Shared:WaitForChild("LookRetry"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local Places = require(Shared:WaitForChild("Places"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local WaterReaction = require(script.Parent.Parent:WaitForChild("WaterReaction"))
local SolidService = require(script.Parent:WaitForChild("SolidService"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))
local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService"))
local FoodService = require(script.Parent:WaitForChild("FoodService"))
local IguanaService = require(script.Parent:WaitForChild("IguanaService"))

local DogService = {}

local D = Config.DOGS

type Perch = IguanaService.Perch
type Group = {
	key: string,
	place: string?, -- Config place Name (nil = a test group)
	centre: Vector3?,
	perches: { Perch },
	slots: number,
	dogs: { [Model]: boolean },
	nextSpawn: number,
	lastNear: number,
	raft: Model?,
}
type Dog = {
	model: Model,
	body: BasePart,
	eyes: { BasePart },
	prompt: ProximityPrompt,
	group: Group?, -- nil once tamed
	perch: Perch?, -- nil once tamed
	pos: Vector2, -- wild: position on the perch (local X/Z)
	world: Vector3, -- tame: feet position in the world
	yaw: number,
	state: string,
	stateUntil: number,
	wanderTo: Vector2?,
	target: Player?,
	owner: Player?,
	health: number,
	lastBite: number,
	prey: Model?, -- Attack mode: what it is going for
	dead: boolean,
	moving: boolean,
	kind: string, -- Config.DOGS.Kinds key
}

local folder: Folder
local requestEvent: RemoteEvent
local dogs: { [Model]: Dog } = {}
local groups: { [string]: Group } = {}
local lastHit: { [Player]: number } = {}
local lastCmd: { [Player]: number } = {}
local rng = Random.new()
local meshTemplate: MeshPart? = nil

local FUR = Color3.fromRGB(150, 104, 62)
local DARK = Color3.fromRGB(96, 64, 38)
local EYE_RED = Color3.fromRGB(255, 30, 30)
local MODES: { [string]: boolean } = { Follow = true, Stay = true, Attack = true }

-- A dog's number for `key`: its kind's value, else the DOGS default.
local function stat(dog: Dog, key: string): number
	local row = D.Kinds[dog.kind] :: any
	local v = row and row[key]
	return if typeof(v) == "number" then v else (D :: any)[key]
end

local function rollKind(): string
	local total = 0
	for _, row in D.Kinds do
		total += row.Weight
	end
	local pick = rng:NextNumber(0, total)
	for name, row in D.Kinds do
		if row.Weight <= 0 then
			continue -- only placed on purpose (a Lost pet at a home: D.PetPlaces)
		end
		pick -= row.Weight
		if pick <= 0 then
			return name
		end
	end
	return "Mutt"
end

local function count(): number
	local n = 0
	for _ in dogs do
		n += 1
	end
	return n
end

local function ownedBy(player: Player): { Dog }
	local out = {}
	for _, dog in dogs do
		if dog.owner == player and not dog.dead then
			table.insert(out, dog)
		end
	end
	return out
end

local function refreshOwner(player: Player)
	player:SetAttribute("Dogs", #ownedBy(player))
	if player:GetAttribute("DogMode") == nil then
		player:SetAttribute("DogMode", "Follow")
	end
end

-- Look -------------------------------------------------------------------------------------------------------------

local function block(model: Model, name: string, size: Vector3, offset: CFrame, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = name == "Body"
	p.CastShadow = false
	p.CFrame = offset
	p.Parent = model
	return p
end

-- A chunky cartoon dog, pivot at its feet, facing -Z. Blocks are the fallback look; with the mesh loaded they go
-- invisible and Body stays as the hit box. The two Eye parts are always there: invisible, red Neon when angry.
local function buildModel(kind: string): (Model, BasePart, { BasePart })
	local model = Instance.new("Model")
	model.Name = "Dog"
	local body = block(model, "Body", Vector3.new(1.3, 1.1, 2.6), CFrame.new(0, 1.35, 0), FUR)
	block(model, "Head", Vector3.new(1.0, 0.95, 1.0), CFrame.new(0, 2.0, -1.5), FUR)
	block(model, "Snout", Vector3.new(0.6, 0.45, 0.55), CFrame.new(0, 1.8, -2.2), DARK)
	for _, x in { -0.35, 0.35 } do
		block(model, "Ear", Vector3.new(0.25, 0.45, 0.2), CFrame.new(x, 2.6, -1.4), DARK)
	end
	block(model, "Tail", Vector3.new(0.22, 0.22, 1.0), CFrame.new(0, 1.9, 1.6) * CFrame.Angles(math.rad(35), 0, 0), DARK)
	for _, leg in { { -0.45, -0.9 }, { 0.45, -0.9 }, { -0.45, 0.9 }, { 0.45, 0.9 } } do
		block(model, "Leg", Vector3.new(0.35, 0.85, 0.35), CFrame.new(leg[1], 0.42, leg[2]), DARK)
	end
	model.PrimaryPart = body
	body.PivotOffset = CFrame.new(0, -1.35, 0)
	local template = meshTemplate
	if template then
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				part.Transparency = 1
			end
		end
		local mesh = template:Clone()
		mesh.Name = "Look"
		mesh.CFrame = CFrame.new(0, D.MeshSize.Y / 2, 0) * CFrame.Angles(0, math.rad(D.MeshYaw), 0)
		mesh.Parent = model
	end
	local eyes = {}
	for _, sx in { -1, 1 } do
		local eye = block(model, "Eye", Vector3.new(0.2, 0.2, 0.12), CFrame.new(D.Eye.X * sx, D.Eye.Y, D.Eye.Z), EYE_RED)
		eye.Material = Enum.Material.Neon
		eye.Transparency = 1
		table.insert(eyes, eye)
	end
	local row = D.Kinds[kind]
	if row and row.Collar then
		block(model, "Collar", Vector3.new(1.15, 0.3, 0.55), CFrame.new(0, 1.6, -1.0), row.Collar)
	end
	if row and row.Scale ~= 1 then
		model:ScaleTo(row.Scale)
	end
	return model, body, eyes
end

-- Dogs -------------------------------------------------------------------------------------------------------------

local function worldOf(dog: Dog): CFrame
	local perch = dog.perch
	local at = if perch then (perch.cf * CFrame.new(dog.pos.X, 0, dog.pos.Y)).Position else dog.world
	return CFrame.new(at) * CFrame.Angles(0, dog.yaw, 0)
end

local function setState(dog: Dog, state: string, untilTime: number?)
	dog.state = state
	dog.stateUntil = untilTime or 0
	dog.model:SetAttribute("State", state)
	local angry = state == "Growl" or state == "Chase"
	for _, eye in dog.eyes do
		eye.Transparency = if angry then 0 else 1
	end
end

local function removeDog(dog: Dog)
	if dog.dead then
		return
	end
	dog.dead = true
	dogs[dog.model] = nil
	local group = dog.group
	if group then
		group.dogs[dog.model] = nil
	end
	dog.model:Destroy()
	local owner = dog.owner
	if owner and owner.Parent then
		refreshOwner(owner)
	end
end

local function playerRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

-- Dogs v2: only a cooked meal in your hand tames a stray (FoodService's Food slot), not raw fish from the bag.
local function tameFoodOf(player: Player): string?
	return FoodService.HandHas(player, D.TameFoods)
end

local onPrompt: (Dog, Player) -> ()

local function spawnOn(group: Group, perch: Perch, kindName: string?): Model?
	if count() >= D.MaxTotal then
		return nil
	end
	local kind = if kindName and D.Kinds[kindName] then kindName else rollKind()
	local health = D.Kinds[kind].Health or D.Health
	local model, body, eyes = buildModel(kind)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Feed"
	prompt.ObjectText = D.Kinds[kind].Title
	prompt.HoldDuration = D.TameHoldSeconds
	prompt.MaxActivationDistance = D.TameRange
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = body
	local dog: Dog = {
		model = model,
		body = body,
		eyes = eyes,
		prompt = prompt,
		group = group,
		perch = perch,
		pos = Vector2.new(rng:NextNumber(-perch.half.X, perch.half.X), rng:NextNumber(-perch.half.Y, perch.half.Y)),
		world = Vector3.zero,
		yaw = rng:NextNumber(0, math.pi * 2),
		state = "Idle",
		stateUntil = 0,
		wanderTo = nil,
		target = nil,
		owner = nil,
		health = health,
		lastBite = 0,
		dead = false,
		moving = false,
		kind = kind,
	}
	prompt.Triggered:Connect(function(player: Player)
		onPrompt(dog, player)
	end)
	model:SetAttribute("Group", group.key)
	model:SetAttribute("State", "Idle")
	model:SetAttribute("Health", health)
	model:SetAttribute("Kind", kind)
	model:PivotTo(worldOf(dog))
	model.Parent = folder
	dogs[model] = dog
	SolidService.Watch(model, function(cf: CFrame) -- the safety net: a tame dog's spot is dog.world
		if not dog.perch then
			dog.world = cf.Position
		end
	end)
	group.dogs[model] = true
	return model
end

-- Health 0: it yelps, jumps off the roof into the sea and swims away.
local function flee(dog: Dog)
	if dog.dead or dog.state == "Flee" then
		return
	end
	setState(dog, "Flee")
	dog.prompt.Enabled = false
	local group = dog.group
	if group then
		group.nextSpawn = os.clock() + D.RespawnSeconds
	end
	local start = worldOf(dog)
	local dir = -start.LookVector
	local perch = dog.perch
	if perch and dog.pos.Magnitude > 0.1 then
		dir = perch.cf:VectorToWorldSpace(Vector3.new(dog.pos.X, 0, dog.pos.Y).Unit)
	end
	local sea = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET - 1
	task.spawn(function()
		local t0 = os.clock()
		local duration = 1.0
		while os.clock() - t0 < duration and not dog.dead do
			local a = (os.clock() - t0) / duration
			local p = start.Position + dir * (10 * a)
			local y = start.Y + (sea - start.Y) * a * a + 5 * a * (1 - a)
			dog.model:PivotTo(CFrame.lookAt(Vector3.new(p.X, y, p.Z), Vector3.new(p.X, y, p.Z) + dir))
			task.wait()
		end
		local swimStart = os.clock()
		while os.clock() - swimStart < 2 and not dog.dead do
			local p = dog.body.Position + dir * 0.4
			dog.model:PivotTo(CFrame.lookAt(Vector3.new(p.X, sea, p.Z), Vector3.new(p.X, sea, p.Z) + dir))
			task.wait()
		end
		removeDog(dog)
	end)
end

local function tame(dog: Dog, player: Player)
	local group = dog.group
	if group then
		group.dogs[dog.model] = nil
		group.nextSpawn = os.clock() + D.RespawnSeconds
	end
	dog.world = worldOf(dog).Position
	dog.group = nil
	dog.perch = nil
	dog.owner = player
	dog.target = nil
	dog.prompt.Enabled = false
	dog.model:SetAttribute("Owner", player.UserId)
	dog.model:SetAttribute("Group", nil)
	refreshOwner(player)
	local mode = player:GetAttribute("DogMode")
	setState(dog, if typeof(mode) == "string" and MODES[mode] then mode else "Follow")
end

onPrompt = function(dog: Dog, player: Player)
	if dog.dead or dog.owner or dog.state == "Flee" or dog.state == "Chase" or dog.state == "Growl" then
		return
	end
	local root = playerRoot(player)
	if not root or (root.Position - dog.body.Position).Magnitude > D.TameRange + 2 then
		return
	end
	if player:GetAttribute("InLobby") == true then
		return
	end
	if #ownedBy(player) >= D.MaxPerPlayer then
		requestEvent:FireClient(player, "Tame", false, "max")
		return
	end
	if not FoodService.TakeFromHand(player, D.TameFoods) then
		requestEvent:FireClient(player, "Tame", false, "no food")
		return
	end
	tame(dog, player)
	requestEvent:FireClient(player, "Tame", true, "tamed")
end

-- Nearest live player level with the perch within `range` (flat studs).
local function nearestPlayer(dog: Dog, range: number): (Player?, BasePart?)
	local perch = dog.perch :: Perch
	local here = worldOf(dog).Position
	local best, bestRoot, bestD = nil, nil, range
	for _, player in Players:GetPlayers() do
		local root = playerRoot(player)
		if root then
			local dy = root.Position.Y - 3 - perch.cf.Y
			local d = Vector3.new(root.Position.X - here.X, 0, root.Position.Z - here.Z).Magnitude
			if math.abs(dy) <= D.VerticalRange and d <= bestD and IguanaService.OnPerch(perch, root.Position) then
				best, bestRoot, bestD = player, root, d
			end
		end
	end
	return best, bestRoot
end

local function faceWorld(dog: Dog, dir: Vector3)
	if Vector3.new(dir.X, 0, dir.Z).Magnitude > 1e-3 then
		dog.yaw = math.atan2(-dir.X, -dir.Z)
	end
end

local function moveOnPerch(dog: Dog, goal: Vector2, speed: number, dt: number): number
	local perch = dog.perch :: Perch
	local h = perch.half
	goal = Vector2.new(math.clamp(goal.X, -h.X, h.X), math.clamp(goal.Y, -h.Y, h.Y))
	local delta = goal - dog.pos
	local dist = delta.Magnitude
	if dist > 0.05 then
		dog.pos += delta.Unit * math.min(dist, speed * dt)
		dog.moving = true
		faceWorld(dog, perch.cf:VectorToWorldSpace(Vector3.new(delta.X, 0, delta.Y)))
	end
	return dist
end

local function turnToward(dog: Dog, point: Vector3)
	faceWorld(dog, point - worldOf(dog).Position)
end

-- No rig: a trot rock + bob while moving, head down during the growl, a wag (body sway) while sniffing.
local function pose(dog: Dog, now: number): CFrame
	if dog.state == "Growl" then
		return CFrame.Angles(math.rad(-D.GrowlCrouchDegrees), 0, 0)
	elseif dog.moving then
		local rate = if dog.state == "Chase" or dog.state == "Follow" or dog.state == "Attack" then D.TrotRate * 1.4 else D.TrotRate
		local s = math.sin(now * rate)
		return CFrame.new(0, math.abs(s) * D.TrotBob, 0) * CFrame.Angles(0, 0, s * math.rad(D.TrotDegrees))
	elseif dog.state == "Sniff" then
		return CFrame.Angles(0, math.sin(now * 16) * math.rad(8), 0)
	end
	return CFrame.identity
end

local function stepWild(dog: Dog, dt: number, now: number)
	local perch = dog.perch :: Perch
	if perch.part and not perch.part.Parent and dog.state ~= "Flee" then
		flee(dog) -- the deck it stood on is gone (a holdout rebuilt with its town): swim off, don't hang in the air
		return
	end
	-- Dogs v2: pull out a grilled fish while it growls or chases you and it calms down and sniffs (then feed it).
	if (dog.state == "Growl" or dog.state == "Chase") and dog.target and dog.target.Parent and tameFoodOf(dog.target) then
		dog.target = nil
		setState(dog, "Sniff")
		return
	end
	if dog.state == "Growl" then
		local target = dog.target
		local root = target and playerRoot(target)
		if root then
			turnToward(dog, root.Position)
		end
		if now >= dog.stateUntil then
			setState(dog, "Chase")
		end
	elseif dog.state == "Chase" then
		local target = dog.target
		local root, hum = nil, nil
		if target and target.Parent then
			root, hum = playerRoot(target)
		end
		local here = worldOf(dog).Position
		local flatD = if root then Vector3.new(root.Position.X - here.X, 0, root.Position.Z - here.Z).Magnitude else math.huge
		local dy = if root then root.Position.Y - 3 - perch.cf.Y else math.huge
		if not (root and hum) or flatD > D.GiveUpRange or math.abs(dy) > D.VerticalRange
			or not IguanaService.OnPerch(perch, (root :: BasePart).Position) then
			dog.target = nil
			setState(dog, "Idle", now + 2)
		else
			local localP = perch.cf:PointToObjectSpace((root :: BasePart).Position)
			moveOnPerch(dog, Vector2.new(localP.X, localP.Z), stat(dog, "RunSpeed"), dt)
			here = worldOf(dog).Position
			flatD = Vector3.new(root.Position.X - here.X, 0, root.Position.Z - here.Z).Magnitude
			if flatD <= D.BiteRange * D.Kinds[dog.kind].Scale and now - dog.lastBite >= D.BiteCooldown then
				dog.lastBite = now
				GearService.Hurt(hum :: Humanoid, stat(dog, "BiteDamage"))
				dog.model:SetAttribute("Bites", ((dog.model:GetAttribute("Bites") :: number?) or 0) + 1)
			end
		end
	else -- Idle / Sniff
		local player, root = nearestPlayer(dog, D.NoticeRange)
		if player and root then
			turnToward(dog, root.Position)
			if tameFoodOf(player) or D.Kinds[dog.kind].Friendly then
				if dog.state ~= "Sniff" then
					setState(dog, "Sniff")
				end
			else
				dog.target = player
				setState(dog, "Growl", now + D.GrowlSeconds)
			end
			dog.model:PivotTo(worldOf(dog) * pose(dog, now))
			return
		end
		if dog.state == "Sniff" then
			setState(dog, "Idle", now + 1)
		end
		if now >= dog.stateUntil then
			if dog.wanderTo == nil then
				local h = perch.half
				dog.wanderTo = Vector2.new(rng:NextNumber(-h.X, h.X), rng:NextNumber(-h.Y, h.Y))
			end
			if moveOnPerch(dog, dog.wanderTo :: Vector2, D.WalkSpeed, dt) <= 0.1 then
				dog.wanderTo = nil
				dog.stateUntil = now + rng:NextNumber(2, 5) -- lie down a bit
			end
		end
	end
	dog.model:PivotTo(worldOf(dog) * pose(dog, now))
end

-- A tame dog's step (SolidService): walls stop it or it slides along them, its feet stay on the ground (a deck, a
-- roof, the shore); over open water it paddles at the top. Too far behind (a wall between) = CatchUpDistance warps it.
local function solidStep(dog: Dog, to: Vector3): Vector3
	local sea = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET - 0.6
	-- town = true: client-drawn roofs count as ground too (SolidService's ghost town), like people NPCs' feet
	return SolidService.Step(dog.world, to, { ignore = { dog.model }, swimY = sea, town = Config.SOLID.TownGround })
end

-- Attack mode: the nearest wild dog (not fleeing) or iguana (not flopped) within AttackRange of the owner, its feet
-- level with the owner's (AttackVertical). Returns the model and where its feet are.
local function findPrey(dog: Dog, root: BasePart, feetY: number): (Model?, Vector3?)
	local best: Model?, bestAt: Vector3?, bestD = nil, nil, D.AttackRange
	local function consider(model: Model, at: Vector3)
		if math.abs(at.Y - feetY) > D.AttackVertical then
			return
		end
		local d = Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z).Magnitude
		if d <= bestD then
			best, bestAt, bestD = model, at, d
		end
	end
	for model, other in dogs do
		if other ~= dog and not other.owner and not other.dead and other.state ~= "Flee" then
			consider(model, worldOf(other).Position)
		end
	end
	local iguanaFolder = workspace:FindFirstChild("Iguanas")
	if iguanaFolder then
		for _, model in iguanaFolder:GetChildren() do
			if model:IsA("Model") and model.PrimaryPart and model:GetAttribute("State") ~= "Flop" then
				consider(model, model:GetPivot().Position)
			end
		end
	end
	return best, bestAt
end

-- One bite from a tame dog: a wild dog loses AttackDamage (flees at 0), an iguana is knocked into the water.
local function attackBite(dog: Dog, owner: Player, prey: Model)
	local wild = dogs[prey]
	local at: Vector3
	if wild then
		if wild.dead or wild.owner or wild.state == "Flee" then
			return
		end
		at = wild.body.Position
		wild.health = math.max(0, wild.health - stat(dog, "AttackDamage"))
		wild.model:SetAttribute("Health", wild.health)
		if wild.health <= 0 then
			flee(wild)
		end
	else
		at = prey:GetPivot().Position
		if not IguanaService.Knock(prey) then
			return
		end
	end
	HitMarkerService.Show(owner, at, stat(dog, "AttackDamage"), true) -- the pet bit, not you: no hit-stop on your screen
	dog.model:SetAttribute("AttackBites", ((dog.model:GetAttribute("AttackBites") :: number?) or 0) + 1)
end

-- Runs at and bites the prey; false when there is none (then the Follow code moves it).
local function stepAttack(dog: Dog, owner: Player, root: BasePart, feetY: number, dt: number, now: number): boolean
	local ownerFlat = Vector3.new(root.Position.X - dog.world.X, 0, root.Position.Z - dog.world.Z).Magnitude
	local prey: Model?, at: Vector3? = nil, nil
	if ownerFlat <= D.CatchUpDistance then
		prey, at = findPrey(dog, root, feetY)
	end
	if dog.prey ~= prey then
		dog.prey = prey
		dog.model:SetAttribute("Prey", if prey then prey.Name else nil)
	end
	if not prey or not at then
		return false
	end
	local flat = Vector3.new(at.X - dog.world.X, 0, at.Z - dog.world.Z)
	local dist = flat.Magnitude
	local y = dog.world.Y + (at.Y - dog.world.Y) * math.min(1, dt * 8)
	if dist > D.AttackBiteRange * 0.8 then
		local p = dog.world + flat.Unit * math.min(dist, D.AttackSpeed * dt)
		dog.world = solidStep(dog, Vector3.new(p.X, y, p.Z)) -- round walls, on the ground (boss 2026-12-13)
		dog.moving = true
		faceWorld(dog, flat)
	else
		dog.world = Vector3.new(dog.world.X, y, dog.world.Z)
		turnToward(dog, at)
	end
	if dist <= D.AttackBiteRange and math.abs(at.Y - dog.world.Y) <= 3 and now - dog.lastBite >= D.AttackCooldown then
		dog.lastBite = now
		attackBite(dog, owner, prey)
	end
	return true
end

local function stepTame(dog: Dog, dt: number, now: number)
	local owner = dog.owner :: Player
	if not owner.Parent or owner:GetAttribute("InLobby") == true then
		removeDog(dog)
		return
	end
	local root, hum = playerRoot(owner)
	if dog.state == "Attack" and root and hum then
		local feetY = root.Position.Y - root.Size.Y / 2 - hum.HipHeight
		if stepAttack(dog, owner, root, feetY, dt, now) then
			dog.model:PivotTo(worldOf(dog) * pose(dog, now))
			return
		end
	elseif dog.prey then
		dog.prey = nil
		dog.model:SetAttribute("Prey", nil)
	end
	if (dog.state == "Follow" or dog.state == "Attack") and root and hum then
		local index = table.find(ownedBy(owner), dog) or 1
		local side = if index % 2 == 0 then 1.6 else -1.6
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude < 1e-3 then
			flatLook = Vector3.new(0, 0, -1)
		end
		flatLook = flatLook.Unit
		local right = Vector3.new(-flatLook.Z, 0, flatLook.X)
		local feetY = root.Position.Y - root.Size.Y / 2 - hum.HipHeight
		local goal = root.Position - flatLook * D.FollowDistance + right * side
		local flat = Vector3.new(goal.X - dog.world.X, 0, goal.Z - dog.world.Z)
		local dist = flat.Magnitude
		if dist > D.CatchUpDistance then
			dog.world = Vector3.new(goal.X, feetY, goal.Z)
			faceWorld(dog, flatLook)
		elseif dist > 0.6 then
			local stepLen = math.min(dist, D.FollowSpeed * dt)
			local p = dog.world + flat.Unit * stepLen
			local y = dog.world.Y + (feetY - dog.world.Y) * math.min(1, dt * 8)
			dog.world = solidStep(dog, Vector3.new(p.X, y, p.Z)) -- round walls, on the ground (boss 2026-12-13)
			dog.moving = true
			faceWorld(dog, flat)
		else
			turnToward(dog, root.Position)
		end
	end
	dog.model:PivotTo(worldOf(dog) * pose(dog, now))
end

-- Groups (same wake/sleep rules as the iguanas) ----------------------------------------------------------------------

local function anyPlayerNear(centre: Vector3, range: number): boolean
	for _, player in Players:GetPlayers() do
		local root = playerRoot(player)
		if root and Vector3.new(root.Position.X - centre.X, 0, root.Position.Z - centre.Z).Magnitude <= range then
			return true
		end
	end
	return false
end

local function groupCount(group: Group): number
	local n = 0
	for _ in group.dogs do
		n += 1
	end
	return n
end

local function clearGroup(group: Group)
	for model in group.dogs do
		local dog = dogs[model]
		if dog then
			removeDog(dog)
		end
	end
end

local function tickGroup(group: Group, now: number)
	if #group.perches == 0 then
		return
	end
	local centre = group.centre
	local awake = true
	if centre then
		if anyPlayerNear(centre, D.WakeRange) then
			group.lastNear = now
		elseif now - group.lastNear > D.SleepSeconds and not anyPlayerNear(centre, D.SleepRange) then
			if next(group.dogs) then
				clearGroup(group)
			end
			awake = false
		else
			awake = next(group.dogs) ~= nil
		end
	end
	if awake and now >= group.nextSpawn and groupCount(group) < group.slots then
		-- homes (D.PetPlaces): a stray here is often somebody's lost pet, friendly from the start
		local petChance = group.place and D.PetPlaces[group.place]
		local kind = if petChance and rng:NextNumber() < petChance then "Pet" else nil
		spawnOn(group, group.perches[rng:NextInteger(1, #group.perches)], kind)
	end
end

local function makePlaceGroups(raft: Model)
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return
	end
	local origin = Places.TownOf(raft) or Vector3.new(x, 0, z) -- places sit round the town centre
	for _, entry in Places.List() do
		local slots = D.Places[entry.Name]
		local key = `{raft.Name}:{entry.Name}`
		if slots and not groups[key] then
			local perches = IguanaService.PlacePerches(entry, origin)
			if #perches > 0 then
				groups[key] = {
					key = key,
					place = entry.Name,
					centre = origin + Places.Offset(entry.Bearing, entry.Distance),
					perches = perches,
					slots = slots,
					dogs = {},
					nextSpawn = 0,
					lastNear = -math.huge,
					raft = raft,
				}
			end
		end
	end
end

local function dropRaftGroups(raft: Model)
	for key, group in groups do
		if group.raft == raft then
			clearGroup(group)
			groups[key] = nil
		end
	end
end

-- Requests -----------------------------------------------------------------------------------------------------------

local function onHit(player: Player, target: unknown)
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	if not gun and now - (lastHit[player] or 0) < D.HitCooldown then
		return
	end
	if not gun then
		lastHit[player] = now
	end
	local root = playerRoot(player)
	if not root then
		requestEvent:FireClient(player, "Hit", false, "dead")
		return
	end
	if typeof(target) ~= "Instance" then
		requestEvent:FireClient(player, "Hit", false, "no dog")
		return
	end
	local model: Instance = target
	if model:IsA("BasePart") and model.Parent then
		model = model.Parent
	end
	local dog = if model:IsA("Model") then dogs[model] else nil
	if not dog or dog.dead or dog.owner or dog.state == "Flee" then
		requestEvent:FireClient(player, "Hit", false, "no dog")
		return
	end
	if D.Kinds[dog.kind].Friendly then
		requestEvent:FireClient(player, "Hit", false, "friendly") -- a lost pet: feed it, don't hit it
		return
	end
	if not gun and (root.Position - dog.body.Position).Magnitude > D.HitRange then
		requestEvent:FireClient(player, "Hit", false, "too far")
		return
	end
	local dmg = GearService.Damage(player, D.HitBase)
	dog.health = math.max(0, dog.health - dmg)
	dog.model:SetAttribute("Health", dog.health)
	HitMarkerService.Show(player, (HitMarkerService.Contact(player, dog.model)), dmg) -- where the swing met it
	-- a shove away from the hitter (CombatFeelService; bigger on the combo finisher)
	local perch = dog.perch
	if perch then
		local mine = perch.cf:PointToObjectSpace(root.Position)
		local away = dog.pos - Vector2.new(mine.X, mine.Z)
		if away.Magnitude > 0.1 then
			local h = perch.half
			local p = dog.pos + away.Unit * CombatFeelService.ShoveDist(player)
			dog.pos = Vector2.new(math.clamp(p.X, -h.X, h.X), math.clamp(p.Y, -h.Y, h.Y))
		end
	end
	if dog.health <= 0 then
		flee(dog)
		requestEvent:FireClient(player, "Hit", true, "fled")
		return
	end
	if dog.state ~= "Chase" then
		dog.target = player
		setState(dog, "Chase") -- hit it and it fights back at once
	end
	requestEvent:FireClient(player, "Hit", true, "hit")
end

local function onCmd(player: Player, mode: unknown)
	local now = os.clock()
	if now - (lastCmd[player] or 0) < D.CmdCooldown then
		requestEvent:FireClient(player, "Cmd", false, "too fast")
		return
	end
	lastCmd[player] = now
	if typeof(mode) ~= "string" or not MODES[mode] then
		requestEvent:FireClient(player, "Cmd", false, "bad command")
		return
	end
	local mine = ownedBy(player)
	if #mine == 0 then
		requestEvent:FireClient(player, "Cmd", false, "no dog")
		return
	end
	player:SetAttribute("DogMode", mode)
	for _, dog in mine do
		setState(dog, mode :: string)
	end
	requestEvent:FireClient(player, "Cmd", true, mode)
end

local function onRequest(player: Player, action: unknown, arg: unknown)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action == "Hit" then
		onHit(player, arg)
	elseif action == "Cmd" then
		onCmd(player, arg)
	end
end

-- Studio-only test hook: ServerStorage.DogServiceDebug:Invoke("SpawnOn", part) | ("List") | ("Tame", { dog, player })
--   | ("Hand", { player, item }) (a meal into the hand)
local function makeStudioDebugHook()
	local hook = Instance.new("BindableFunction")
	hook.Name = "DogServiceDebug"
	hook.OnInvoke = function(command: string, arg: any): any
		if command == "SpawnOn" then -- arg = part, or { part, kind }
			if typeof(arg) == "table" then
				return DogService.SpawnOn(arg[1], arg[2])
			end
			return DogService.SpawnOn(arg)
		elseif command == "Tame" then -- arg = { dog model, player }: the feed prompt's path (checks + 1 fish)
			local dog = typeof(arg) == "table" and dogs[arg[1]]
			if dog and typeof(arg[2]) == "Instance" and arg[2]:IsA("Player") then
				onPrompt(dog, arg[2])
				return dog.owner == arg[2]
			end
			return false
		elseif command == "Hand" then -- arg = { player, item }: put a meal in that player's hand (FoodService)
			if typeof(arg) == "table" and typeof(arg[1]) == "Instance" and arg[1]:IsA("Player") and typeof(arg[2]) == "string" then
				return FoodService.ToHand(arg[1], arg[2], 30)
			end
			return false
		elseif command == "List" then
			local out = {}
			for _, dog in dogs do
				table.insert(out, { state = dog.state, health = dog.health, owner = dog.owner and dog.owner.Name, kind = dog.kind, pos = dog.body.Position })
			end
			return out
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

-- Public API -------------------------------------------------------------------------------------------------------

function DogService.SpawnOn(part: BasePart, kind: string?): Model?
	local top = part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
	local perch: Perch = {
		cf = CFrame.new(top.Position),
		half = Vector2.new(math.max(part.Size.X / 2 - 1, 0.5), math.max(part.Size.Z / 2 - 1, 0.5)),
		part = part,
	}
	local key = `Manual:{part:GetFullName()}`
	local group = groups[key]
	if not group then
		group = { key = key, centre = nil, perches = { perch }, slots = 0, dogs = {}, nextSpawn = 0, lastNear = 0, raft = nil }
		groups[key] = group
	end
	return spawnOn(group :: Group, perch, kind)
end

function DogService.Count(): number
	return count()
end

function DogService.Owned(player: Player): number
	return #ownedBy(player)
end

function DogService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Dogs"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "DogRequest"
	requestEvent.Parent = remotes
	-- Shooters (GunService): a shot that hits a wild dog lands like a swing (a tamed dog is never a target).
	ShotNow.Register("Dog", function(inst: Instance): Instance?
		local dog = if inst:IsA("Model") then dogs[inst] else nil
		return if dog and not dog.owner then inst else nil
	end, function(player: Player, target: Instance, _at: Vector3)
		if CanAct.Check(player) then
			onHit(player, target)
		end
	end)
end

local function loadMesh()
	if D.Mesh == "" then
		return
	end
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(D.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok or not result then
		warn("[Dog] mesh did not load, using blocks:", result)
		LookRetry.Later("Dog", loadMesh) -- try again later (a new asset can still be processing)
		return
	end
	local mesh = result :: MeshPart
	mesh.TextureID = D.Texture
	mesh.Size = D.MeshSize
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanTouch = false
	mesh.CanQuery = false
	mesh.Massless = true
	meshTemplate = mesh
end

function DogService.Start()
	task.spawn(loadMesh)
	requestEvent.OnServerEvent:Connect(onRequest)
	if RunService:IsStudio() then
		makeStudioDebugHook()
	end
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
		lastCmd[player] = nil
		for _, dog in ownedBy(player) do
			removeDog(dog)
		end
	end)

	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if raft:IsA("Model") then
			task.defer(makePlaceGroups, raft)
			raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
				makePlaceGroups(raft)
			end)
			raft.AncestryChanged:Connect(function()
				if not raft.Parent then
					dropRaftGroups(raft)
				end
			end)
		end
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, raft in rafts:GetChildren() do
		onRaft(raft)
	end

	local accumulated, groupClock = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulated += dt
		groupClock += dt
		if accumulated < D.TickSeconds then
			return
		end
		local stepDt = math.min(accumulated, 0.5)
		accumulated = 0
		local now = os.clock()
		if groupClock >= 1 then
			groupClock = 0
			for _, group in groups do
				tickGroup(group, now)
			end
		end
		local list = {}
		for _, dog in dogs do
			table.insert(list, dog)
		end
		for _, dog in list do
			if not dog.dead and dog.state ~= "Flee" then
				dog.moving = false
				local primary = dog.model.PrimaryPart
				local wMult, drownDmg = 1.0, 0
				if primary then
					wMult, drownDmg = WaterReaction.Step(dog.model, primary, stepDt, "Drown")
				end
				if drownDmg > 0 and not dog.owner then
					dog.health = math.max(1, dog.health - drownDmg)
					dog.model:SetAttribute("Health", dog.health)
				end
				if dog.owner then
					stepTame(dog, stepDt * wMult, now)
				else
					stepWild(dog, stepDt * wMult, now)
				end
			end
		end
	end)
end

return DogService
