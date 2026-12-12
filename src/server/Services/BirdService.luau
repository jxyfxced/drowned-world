--!strict
-- Sky birds (Config.BIRD_*; brother A 2026-12-09). By day BIRD_PER_RAFT birds (gull, cormorant, pelican) circle each
-- raft somebody plays on and swoop low now and then. Hit one in reach (Remotes.BirdRequest "Hit", bird) and it takes
-- your weapon's Power in damage; at 0 it falls and leaves a 🍗 Drumstick (a loose thing, CarryService): pick it up to
-- eat it. Birds fly off at night. The server moves one invisible part per bird ("Bird", attributes Kind, Health,
-- MaxHealth, Swoop); Bird.client draws and flaps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))

local BirdService = {}

type Bird = { part: BasePart, raft: Model, kind: string, health: number, angle: number, radius: number, height: number, speed: number, nextSwoop: number, swoopAt: number? }

local folder: Folder
local requestEvent: RemoteEvent
local birds: { [BasePart]: Bird } = {}
local nextSpawn: { [Model]: number } = {}
local lastHit: { [Player]: number } = {}
local rng = Random.new()

local function deck(): number
	return Config.RAFT_DECK_Y + 1
end

local function coreOf(raft: Model): Vector3?
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) ~= "number" or typeof(z) ~= "number" then
		return nil
	end
	return Vector3.new(x, deck(), z)
end

local function pickKind(): string
	local total = 0
	for _, k in Config.BIRD_KINDS do
		total += k.Weight
	end
	local roll = rng:NextNumber(0, total)
	for name, k in Config.BIRD_KINDS do
		roll -= k.Weight
		if roll <= 0 then
			return name
		end
	end
	return "Gull"
end

local function spawn(raft: Model)
	local kind = pickKind()
	local info = Config.BIRD_KINDS[kind]
	local p = Instance.new("Part")
	p.Name = "Bird"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.Transparency = 1
	p.Size = Vector3.new(3, 1.5, 3) * info.Size
	p:SetAttribute("Kind", kind)
	p:SetAttribute("Health", info.Health)
	p:SetAttribute("MaxHealth", info.Health)
	p:SetAttribute("RaftName", raft.Name)
	local b: Bird = {
		part = p,
		raft = raft,
		kind = kind,
		health = info.Health,
		angle = rng:NextNumber(0, math.pi * 2),
		radius = rng:NextNumber(Config.BIRD_RING[1], Config.BIRD_RING[2]),
		height = rng:NextNumber(Config.BIRD_HIGH[1], Config.BIRD_HIGH[2]),
		speed = rng:NextNumber(0.25, 0.45) * (if rng:NextNumber() < 0.5 then -1 else 1),
		nextSwoop = os.clock() + rng:NextNumber(Config.BIRD_SWOOP_EVERY[1], Config.BIRD_SWOOP_EVERY[2]),
		swoopAt = nil,
	}
	local core = coreOf(raft)
	if core then
		p.CFrame = CFrame.new(core + Vector3.new(math.cos(b.angle) * 120, b.height + 20, math.sin(b.angle) * 120))
	end
	-- a mutated bird (MutationService; Config.MUTATIONS): tougher, extra loot
	local MutationService = require(script.Parent:WaitForChild("MutationService")) :: any
	local mut = MutationService.Apply(p, "Bird", p.Position)
	if mut and mut.Health then
		b.health = math.ceil(info.Health * mut.Health)
		p:SetAttribute("Health", b.health)
		p:SetAttribute("MaxHealth", b.health)
	end
	p.Parent = folder
	birds[p] = b
end

local function remove(b: Bird)
	birds[b.part] = nil
	b.part:Destroy()
end

local function step(dt: number)
	local now = os.clock()
	for _, b in birds do
		local core = coreOf(b.raft)
		if not core or not b.raft.Parent then
			remove(b)
			continue
		end
		b.angle += b.speed * dt
		local h = b.height
		if not b.swoopAt and now >= b.nextSwoop then
			b.swoopAt = now
			b.part:SetAttribute("Swoop", true)
		end
		if b.swoopAt then
			local t = (now - b.swoopAt) / Config.BIRD_SWOOP_SECONDS
			if t >= 1 then
				b.swoopAt = nil
				b.part:SetAttribute("Swoop", false)
				b.nextSwoop = now + rng:NextNumber(Config.BIRD_SWOOP_EVERY[1], Config.BIRD_SWOOP_EVERY[2])
			else
				-- Down to BIRD_LOW and back up: a smooth dip.
				h = b.height - (b.height - Config.BIRD_LOW) * math.sin(t * math.pi)
			end
		end
		local target = core + Vector3.new(math.cos(b.angle) * b.radius, h, math.sin(b.angle) * b.radius)
		local here = b.part.Position
		local pos = here:Lerp(target, math.min(1, dt * 2))
		local dir = target - here
		b.part.CFrame = if dir.Magnitude > 0.05 then CFrame.lookAt(pos, pos + Vector3.new(dir.X, 0, dir.Z) + Vector3.new(0, dir.Y * 0.3, 0)) else CFrame.new(pos)
	end
end

local function playRafts(): { Model }
	local seen, list = {}, {}
	for _, p in Players:GetPlayers() do
		local r = RaftService.GetPlayRaft(p)
		if r and r.Parent and not seen[r] then
			seen[r] = true
			table.insert(list, r)
		end
	end
	return list
end

local function keepUp()
	local night = workspace:GetAttribute("IsNight") == true
	if night then
		for _, b in birds do
			remove(b)
		end
		return
	end
	local count: { [Model]: number } = {}
	for _, b in birds do
		count[b.raft] = (count[b.raft] or 0) + 1
	end
	local now = os.clock()
	for _, raft in playRafts() do
		if (count[raft] or 0) < Config.BIRD_PER_RAFT and now >= (nextSpawn[raft] or 0) then
			spawn(raft)
			nextSpawn[raft] = now + Config.BIRD_RESPAWN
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
	local now = os.clock()
	if now - (lastHit[player] or 0) < Config.BIRD_HIT_COOLDOWN then
		return
	end
	lastHit[player] = now
	local b = birds[target :: any]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not b or not root then
		return
	end
	local d = (root.Position - b.part.Position).Magnitude
	local sling = player:GetAttribute("Item_Slingshot")
	local hasSling = typeof(sling) == "number" and sling > 0
	if d > (if hasSling then Config.SLINGSHOT.Range else Config.BIRD_HIT_RANGE) then
		requestEvent:FireClient(player, "Hit", false, "too far")
		return
	end
	-- close: your weapon; far: a slingshot pebble
	b.health -= if d > Config.BIRD_HIT_RANGE then Config.SLINGSHOT.Power else GearService.WeaponOf(player).Power
	if d <= Config.BIRD_HIT_RANGE then
		CombatFeelService.CountHit(player) -- keeps the combo going (birds have hit-count health: no extra damage)
		CombatFeelService.Landed(player, b.part.Position)
	end
	b.part:SetAttribute("Health", math.max(0, b.health))
	requestEvent:FireClient(player, "Hit", true, if b.health <= 0 then "down" else "hit")
	if b.health <= 0 then
		local info = Config.BIRD_KINDS[b.kind]
		local at = b.part.Position
		local MutationService = require(script.Parent:WaitForChild("MutationService")) :: any
		MutationService.Beaten(b.part, player) -- a mutated one's extra loot
		remove(b)
		-- It drops: a drumstick lands where the bird fell (deck or water).
		local raft = RaftService.GetPlayRaft(player)
		if raft then
			local stick = CarryService.Spawn(raft, "Drumstick", info.Food, Vector3.new(at.X, deck(), at.Z))
			stick:SetAttribute("Eat", info.Food)
		end
	end
end

function BirdService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Birds"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "BirdRequest"
	requestEvent.Parent = remotes
end

function BirdService.Start()
	requestEvent.OnServerEvent:Connect(onRequest)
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
		task.wait(2)
		keepUp()
	end
end

return BirdService
