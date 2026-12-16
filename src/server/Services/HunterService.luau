--!strict
-- Florida Canal Alligators (HunterService; story.md §4c; Config.HUNTER_GATOR & Config.GATOR_LOOK).
-- Lurks like a log in canals & shallow water around town places, never attacking rafts or players in boats.
-- Red eyes flash before snapping at swimmers; holding a fish in hand calms/feeds it; bonking/shooting scatters it for Coins.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CanAct = require(Shared:WaitForChild("CanAct"))
local Places = require(Shared:WaitForChild("Places"))
local GatorLook = require(Shared:WaitForChild("GatorLook"))
local BoatSim = require(Shared:WaitForChild("BoatSim"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local FoodService = require(script.Parent:WaitForChild("FoodService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))

local HunterService = {}

local G = Config.HUNTER_GATOR
local GL = Config.GATOR_LOOK
local SEA_Y = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local CANAL_PLACES = { "MiniGolf", "PalmettoCourts", "Clinic", "Gardens", "Suburbs", "GasStation" }
local CALM_FISH: { string } = { "GrilledFish" }
for _, ft in Config.FISH_TYPES do
	table.insert(CALM_FISH, ft.Name)
end

type Gator = {
	model: Model,
	body: BasePart,
	home: Vector3,
	pos: Vector3,
	yaw: number,
	raft: Model,
	health: number,
	state: string, -- "Float" | "Tell" | "Swim" | "Lunge" | "Bonked"
	stateAt: number,
	poseClock: number,
	wanderTo: Vector3?,
	target: Player?,
	lastBite: number,
	calmUntil: number,
	dead: boolean,
}

local folder: Folder
local remote: RemoteEvent
local gators: { [Model]: Gator } = {}
local spawnedTowns: { [string]: boolean } = {}
local lastHit: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()

local function isInWaterTarget(player: Player): (boolean, BasePart?, Humanoid?)
	if not CanAct.Check(player) or player:GetAttribute("InLobby") == true or player:GetAttribute("InSubmarine") == true then
		return false, nil, nil
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return false, nil, nil
	end
	if hum.SeatPart ~= nil then
		return false, nil, nil -- safe inside any boat or seat
	end
	local y = root.Position.Y
	if y > SEA_Y + 3.5 or y < SEA_Y - 14 then
		return false, nil, nil -- only hunts swimmers & shallow divers
	end
	return true, root, hum
end

local function clearOfRaft(raft: Model, pos: Vector3): boolean
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) == "number" and typeof(oz) == "number" then
		local d = Vector2.new(pos.X - ox, pos.Z - oz).Magnitude
		if d < G.RaftKeepClear then
			return false
		end
	end
	return true
end

local function pickCanalSpot(raft: Model, index: number): Vector3?
	local town = Places.TownOf(raft)
	if not town then
		return nil
	end
	local placeName = CANAL_PLACES[((index - 1) % #CANAL_PLACES) + 1]
	local entry = Places.Get(placeName)
	local anchor = if entry then town + Places.Offset(entry.Bearing, entry.Distance) else town
	local baseRadius = if entry then math.max(Places.Radius(entry) + 16, 55) else 80
	for _ = 1, 18 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(baseRadius, baseRadius + 65)
		local candidate = Vector3.new(anchor.X + math.cos(a) * r, SEA_Y, anchor.Z + math.sin(a) * r)
		if clearOfRaft(raft, candidate) and BoatSim.OpenWater(candidate, SEA_Y) then
			return candidate
		end
	end
	-- Fallback open water ring outside raft safe-zone
	for _ = 1, 12 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(G.RaftKeepClear + 24, G.RaftKeepClear + 120)
		local candidate = Vector3.new(town.X + math.cos(a) * r, SEA_Y, town.Z + math.sin(a) * r)
		if clearOfRaft(raft, candidate) and BoatSim.OpenWater(candidate, SEA_Y) then
			return candidate
		end
	end
	return nil
end

local function spawnGator(raft: Model, home: Vector3): Gator?
	local model = GatorLook.Build()
	local body = model.PrimaryPart
	if not body then
		model:Destroy()
		return nil
	end
	local yaw = rng:NextNumber(0, math.pi * 2)
	model:SetAttribute("Health", G.Health)
	model:SetAttribute("MaxHealth", G.Health)
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("Bites", 0)
	model:PivotTo(CFrame.new(home.X, SEA_Y, home.Z) * CFrame.Angles(0, yaw, 0))
	model.Parent = folder
	local g: Gator = {
		model = model,
		body = body,
		home = home,
		pos = Vector3.new(home.X, SEA_Y, home.Z),
		yaw = yaw,
		raft = raft,
		health = G.Health,
		state = "Float",
		stateAt = os.clock(),
		poseClock = rng:NextNumber(0, 10),
		wanderTo = nil,
		target = nil,
		lastBite = 0,
		calmUntil = 0,
		dead = false,
	}
	gators[model] = g
	return g
end

local function scatterGator(g: Gator, killer: Player?)
	if g.dead then
		return
	end
	g.dead = true
	g.state = "Bonked"
	g.stateAt = os.clock()
	GatorLook.SetEyes(g.model, false)
	GatorLook.SetState(g.model, "Bonked")
	g.model:SetAttribute("Dead", true)
	g.model:SetAttribute("Health", 0)
	if killer and killer.Parent then
		local coins = G.Coins
		local fb = tonumber(killer:GetAttribute("FriendBonus")) or 1
		if fb > 1 then
			coins = math.max(coins, math.round(coins * fb))
		end
		InventoryService.Add(killer, "Coins", coins)
		HitMarkerService.Show(killer, g.pos + Vector3.new(0, 2.5, 0), `🐊 Bonked! +{coins} Coins`)
	end
	local model, raft, home = g.model, g.raft, g.home
	task.delay(GL.BonkedSeconds + 0.25, function()
		gators[model] = nil
		if model.Parent then
			model:Destroy()
		end
		task.delay(G.RespawnSeconds, function()
			if raft.Parent and G.Enabled then
				spawnGator(raft, home)
			end
		end)
	end)
end

local function onHit(player: Player, target: any)
	if not CanAct.Check(player) then
		return
	end
	if typeof(target) ~= "Instance" or not target:IsA("Model") then
		return
	end
	local g = gators[target]
	if not g or g.dead or g.state == "Bonked" then
		return
	end
	local gun = ShotNow.Gun(player)
	local now = os.clock()
	if not gun and now - (lastHit[player] or 0) < 0.45 then
		return
	end
	if not gun then
		lastHit[player] = now
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	if not gun and (root.Position - g.pos).Magnitude > 13 then
		remote:FireClient(player, "Hit", false, "too far")
		return
	end
	local baseDmg = if gun then 18 else 16
	local dmg = GearService.Damage(player, baseDmg, "Gator") * CombatFeelService.CountHit(player)
	if dmg <= 0 then
		dmg = 1
	end
	-- Nose bonk (melee from in front of snout while telling/lunging) deals 2x stagger damage
	local fwd = Vector3.new(-math.sin(g.yaw), 0, -math.cos(g.yaw))
	local toAttacker = Vector3.new(root.Position.X - g.pos.X, 0, root.Position.Z - g.pos.Z)
	local frontHit = toAttacker.Magnitude > 0.1 and fwd:Dot(toAttacker.Unit) > 0.55
	if not gun and frontHit then
		dmg *= 1.5
	end
	g.health = math.max(0, g.health - dmg)
	g.model:SetAttribute("Health", g.health)
	local hitAt = ShotNow.At(player) or (g.pos + Vector3.new(0, 1, 0))
	HitMarkerService.Show(player, hitAt, math.max(1, math.floor(dmg + 0.5)))
	CombatFeelService.Landed(player, hitAt)
	if g.health <= 0 or (not gun and frontHit and (g.state == "Tell" or g.state == "Lunge")) then
		scatterGator(g, player)
		remote:FireClient(player, "Hit", true, "bonked")
	else
		-- Cancel active lunge wind-up so skilled players can interrupt bites
		if g.state == "Tell" then
			g.state = "Swim"
			g.stateAt = now
			GatorLook.SetState(g.model, "Swim")
		end
		remote:FireClient(player, "Hit", true, "hit")
	end
end

local function stepGator(g: Gator, dt: number, now: number)
	if g.dead then
		local t = now - g.stateAt
		g.model:PivotTo(CFrame.new(g.pos.X, SEA_Y, g.pos.Z) * CFrame.Angles(0, g.yaw, 0) * GatorLook.Pose("Bonked", t))
		return
	end
	g.poseClock += dt
	if not g.raft.Parent then
		gators[g.model] = nil
		g.model:Destroy()
		return
	end

	-- Find nearest swimmer in NoticeRange (unless calmed)
	local bestPlayer: Player? = nil
	local bestRoot: BasePart? = nil
	local bestHum: Humanoid? = nil
	local bestDist = G.NoticeRange
	if now >= g.calmUntil then
		for _, p in Players:GetPlayers() do
			if RaftService.GetPlayRaft(p) ~= g.raft then
				continue
			end
			local ok, root, hum = isInWaterTarget(p)
			if ok and root and hum then
				local d = Vector2.new(root.Position.X - g.pos.X, root.Position.Z - g.pos.Z).Magnitude
				if d < bestDist and clearOfRaft(g.raft, root.Position) then
					-- Check if player is holding fish to calm the gator
					local fish = FoodService.HandHas(p, CALM_FISH)
					if fish and d <= 14 then
						FoodService.TakeFromHand(p, CALM_FISH)
						g.calmUntil = now + G.CalmSeconds
						g.target = nil
						g.state = "Float"
						g.stateAt = now
						GatorLook.SetEyes(g.model, false)
						GatorLook.SetState(g.model, "Float")
						HitMarkerService.Show(p, g.pos + Vector3.new(0, 2.5, 0), "🐊 Fed! Gator calmed")
						bestPlayer = nil
						break
					end
					bestDist, bestPlayer, bestRoot, bestHum = d, p, root, hum
				end
			end
		end
	end

	local poseState = "Float"
	local poseTime = g.poseClock

	if g.state == "Lunge" then
		local elapsed = now - g.stateAt
		poseState = "Lunge"
		poseTime = elapsed
		if elapsed >= GL.LungeSeconds then
			g.state = "Float"
			g.stateAt = now
			GatorLook.SetState(g.model, "Float")
		end
	elseif bestPlayer and bestRoot and bestHum then
		g.target = bestPlayer
		local toTarget = Vector3.new(bestRoot.Position.X - g.pos.X, 0, bestRoot.Position.Z - g.pos.Z)
		local dist = toTarget.Magnitude
		if dist > 0.1 then
			local targetYaw = math.atan2(-toTarget.X, -toTarget.Z)
			local delta = ((targetYaw - g.yaw + math.pi) % (2 * math.pi)) - math.pi
			g.yaw += delta * math.min(1, dt * 6)
		end

		if g.state == "Float" then
			g.state = "Tell"
			g.stateAt = now
			GatorLook.SetEyes(g.model, true)
			GatorLook.SetState(g.model, "Float")
		elseif g.state == "Tell" then
			GatorLook.SetEyes(g.model, true)
			if now - g.stateAt >= G.TellSeconds then
				g.state = "Swim"
				g.stateAt = now
				GatorLook.SetState(g.model, "Swim")
			end
		elseif g.state == "Swim" then
			GatorLook.SetEyes(g.model, true)
			poseState = "Swim"
			if dist <= G.AttackRange and now - g.lastBite >= G.BiteCooldown then
				g.lastBite = now
				g.state = "Lunge"
				g.stateAt = now
				GatorLook.SetState(g.model, "Lunge")
				g.model:SetAttribute("Bites", ((g.model:GetAttribute("Bites") :: number?) or 0) + 1)
				GearService.Hurt(bestHum, G.BiteDamage)
				poseState = "Lunge"
				poseTime = 0
			elseif dist > 1 then
				local step = math.min(G.ChaseSpeed * dt, dist - G.AttackRange * 0.6)
				if step > 0 then
					local nextPos = g.pos + toTarget.Unit * step
					if clearOfRaft(g.raft, nextPos) and BoatSim.OpenWater(nextPos, SEA_Y) then
						g.pos = nextPos
					end
				end
			end
		end
	else
		g.target = nil
		GatorLook.SetEyes(g.model, false)
		if g.state ~= "Float" then
			g.state = "Float"
			g.stateAt = now
			GatorLook.SetState(g.model, "Float")
		end
		-- Gentle log-like drift around home spot
		local wt = g.wanderTo
		if not wt or (wt - g.pos).Magnitude < 3 or rng:NextNumber() < 0.01 then
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(8, 28)
			local cand = Vector3.new(g.home.X + math.cos(a) * r, SEA_Y, g.home.Z + math.sin(a) * r)
			if clearOfRaft(g.raft, cand) and BoatSim.OpenWater(cand, SEA_Y) then
				wt = cand
				g.wanderTo = wt
			end
		end
		if wt then
			local toW = Vector3.new(wt.X - g.pos.X, 0, wt.Z - g.pos.Z)
			local d = toW.Magnitude
			if d > 1 then
				local targetYaw = math.atan2(-toW.X, -toW.Z)
				local delta = ((targetYaw - g.yaw + math.pi) % (2 * math.pi)) - math.pi
				g.yaw += delta * math.min(1, dt * 2.5)
				local nextPos = g.pos + toW.Unit * math.min(G.FloatSpeed * dt, d)
				if clearOfRaft(g.raft, nextPos) and BoatSim.OpenWater(nextPos, SEA_Y) then
					g.pos = nextPos
					poseState = "Swim"
				end
			end
		end
	end

	g.model:PivotTo(CFrame.new(g.pos.X, SEA_Y, g.pos.Z) * CFrame.Angles(0, g.yaw, 0) * GatorLook.Pose(poseState, poseTime))
end

local function populateTown(raft: Model)
	if not G.Enabled then
		return
	end
	local tx, tz = raft:GetAttribute("TownX") or raft:GetAttribute("OriginX"), raft:GetAttribute("TownZ") or raft:GetAttribute("OriginZ")
	if typeof(tx) ~= "number" or typeof(tz) ~= "number" then
		return
	end
	local key = `{math.round(tx)},{math.round(tz)}`
	if spawnedTowns[key] then
		return
	end
	spawnedTowns[key] = true
	task.spawn(function()
		-- Wait until SeaService finishes filling Terrain water (up to 180s in large dev worlds)
		for _ = 1, 180 do
			if not raft.Parent then
				return
			end
			if workspace:GetAttribute("LookWaterReady") == true then
				break
			end
			task.wait(1)
		end
		local spawned = 0
		for i = 1, G.MaxPerTown do
			if not raft.Parent then
				return
			end
			local spot = pickCanalSpot(raft, i)
			if spot and spawnGator(raft, spot) then
				spawned += 1
			end
			task.wait(0.1)
		end
		if spawned == 0 and raft.Parent then
			spawnedTowns[key] = nil
		end
	end)
end

function HunterService.Count(): number
	local n = 0
	for _ in gators do
		n += 1
	end
	return n
end

function HunterService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Gators"
	folder.Parent = workspace

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "HunterRequest"
	remote.Parent = remotes

	ShotNow.Register("HunterGator", function(inst: Instance): Instance?
		return if inst:IsA("Model") and gators[inst] then inst else nil
	end, function(player: Player, target: Instance, _at: Vector3)
		onHit(player, target)
	end)

	if RunService:IsStudio() then
		local dbg = Instance.new("BindableFunction")
		dbg.Name = "HunterDebug"
		dbg.OnInvoke = function(action: string, arg: any, pos: any): any
			if action == "Spawn" and typeof(arg) == "Instance" and arg:IsA("Model") then
				local at = if typeof(pos) == "Vector3" then pos else (pickCanalSpot(arg, 1) or arg:GetPivot().Position + Vector3.new(55, 0, 0))
				local g = spawnGator(arg, Vector3.new(at.X, SEA_Y, at.Z))
				return if g then g.model else nil
			elseif action == "Count" then
				return HunterService.Count()
			end
			return nil
		end
		dbg.Parent = ServerStorage
	end
end

function HunterService.Start()
	if not G.Enabled then
		return
	end
	task.spawn(GatorLook.Load)
	remote.OnServerEvent:Connect(function(player: Player, action: any, target: any)
		if action == "Hit" then
			onHit(player, target)
		end
	end)

	local function watchZones(inst: Instance)
		if inst:IsA("BasePart") then
			local rafts = workspace:FindFirstChild("Rafts")
			local bestRaft: Model? = nil
			local bestDist = math.huge
			if rafts then
				for _, r in rafts:GetChildren() do
					if r:IsA("Model") then
						local ox, oz = r:GetAttribute("OriginX"), r:GetAttribute("OriginZ")
						if typeof(ox) == "number" and typeof(oz) == "number" then
							local d = Vector2.new(inst.Position.X - ox, inst.Position.Z - oz).Magnitude
							if d < bestDist then
								bestDist, bestRaft = d, r
							end
						end
					end
				end
			end
			if bestRaft then
				spawnGator(bestRaft, Vector3.new(inst.Position.X, SEA_Y, inst.Position.Z))
			end
		end
	end
	CollectionService:GetInstanceAddedSignal("HunterZone"):Connect(watchZones)

	local rafts = workspace:WaitForChild("Rafts")
	local function onRaft(raft: Instance)
		if raft:IsA("Model") then
			task.defer(populateTown, raft)
			raft:GetAttributeChangedSignal("OriginZ"):Connect(function()
				populateTown(raft)
			end)
		end
	end
	rafts.ChildAdded:Connect(onRaft)
	for _, r in rafts:GetChildren() do
		onRaft(r)
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.08 then
			return
		end
		local stepDt = math.min(acc, 0.25)
		acc = 0
		local now = os.clock()
		for _, g in gators do
			stepGator(g, stepDt, now)
		end
	end)
end

return HunterService
