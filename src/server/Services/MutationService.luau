--!strict
-- Mutations (Config.MUTATIONS; story.md "Mutations"; brother A 2026-12-12: "everything that's in the game ... some type
-- of mutation ... so enemies look cool"). Deepwell gunk glues bits of drowned things onto the creatures that live in
-- the flood: a mimic chest on crab legs, a gull in a barnacle shell, a lizard with fish fins, a jelly lamp on a Soggy.
-- The server decides: when a creature service makes a creature it calls Apply; we roll (more often far from the
-- crew's town and at night, never locked) and mark it with attribute "Mutation" = the id. Mutations.client draws the
-- look on top of whatever model the creature has. The calling service multiplies the creature's health (Health x)
-- and speed (Speed x); when it is beaten the service calls Beaten and the beater gets the Drop.
-- Moves run here for every live mutated creature with a Move:
--   Spit  a red circle (BossKit.Tell) under the nearest player in Range, then a glob flies there and hurts whoever
--         is still inside (step out to dodge; dodge-rolling or "safe" players are never hurt: GearService.Hurt).
--   Zap   a red ring round it when a player is within Range, then a zap hurts whoever is still inside.
-- Seen: a player within SeenRange (SeenRangeSky for birds) of one sees it: player attribute "Saw_<id>" + saved Progress
-- stat "Saw_<id>" (its notebook card unlocks), and Remotes.Mutation FireClient(player, "Seen", id) (a toast).
-- Server API:
--   MutationService.Apply(target, host, pos): any?  -- target = the creature's Model (or Part for birds); returns the
--                                                   def (Config.MUTATIONS.List entry) or nil. host: see Config.
--   MutationService.Force(id)                       -- the next Apply for that id's host always gives this one (tests)
--   MutationService.Beaten(target, player?)         -- give the Drop (no-op when not mutated)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))
local BossKit = require(script.Parent.Parent:WaitForChild("BossKit"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))

local C = Config.MUTATIONS
local MutationService = {}

type Live = { target: Instance, id: string, def: any, host: string, nextMove: number }

local live: { [Instance]: Live } = {}
local forced: { [string]: string } = {} -- host -> id (tests)
local rng = Random.new()
local remote: RemoteEvent
local fx: Folder

local function lazy(name: string): any
	return require(script.Parent:WaitForChild(name)) :: any
end

-- 0 at the nearest crew town, 1 at FarStuds or further.
local function farShare(pos: Vector3): number
	local RaftService = lazy("RaftService")
	local best = math.huge
	for _, p in Players:GetPlayers() do
		local raft = RaftService.GetPlayRaft(p)
		local town = raft and Places.TownOf(raft)
		if town then
			best = math.min(best, (Vector3.new(pos.X, 0, pos.Z) - town).Magnitude)
		end
	end
	if best == math.huge then
		return 0
	end
	return math.clamp(best / C.FarStuds, 0, 1)
end

local function chance(pos: Vector3): number
	local c = C.Chance + C.FarChance * farShare(pos)
	if workspace:GetAttribute("IsNight") == true then
		c += C.NightChance
	end
	return math.min(c, C.MaxChance)
end

local function idsFor(host: string): { string }
	local out = {}
	for _, id in C.Order do
		local def = C.List[id]
		if def and def.Host == host and def.Off ~= true then -- Off: the Blender look of that creature wins (boss 2026-12-14)
			table.insert(out, id)
		end
	end
	return out
end

function MutationService.Apply(target: Instance, host: string, pos: Vector3): any?
	if not C.Enabled then
		return nil
	end
	local id = forced[host]
	if id then
		forced[host] = nil
	else
		local ids = idsFor(host)
		if #ids == 0 or rng:NextNumber() >= chance(pos) then
			return nil
		end
		id = ids[rng:NextInteger(1, #ids)]
	end
	local def = C.List[id]
	target:SetAttribute("Mutation", id)
	local moveDef = def.Move and C.Moves[def.Move]
	live[target] = {
		target = target,
		id = id,
		def = def,
		host = host,
		nextMove = os.clock() + (if moveDef then rng:NextNumber(moveDef.Every[1], moveDef.Every[2]) else math.huge),
	}
	target.Destroying:Once(function()
		live[target] = nil
	end)
	return def
end

function MutationService.Force(id: string)
	local def = C.List[id]
	if def then
		forced[def.Host] = id
	end
end

function MutationService.Beaten(target: Instance, player: Player?)
	local l = live[target]
	if not l then
		return
	end
	live[target] = nil
	if not player then
		return
	end
	local parts = {}
	for item, amount in (l.def.Drop or {}) :: { [string]: number } do
		InventoryService.Add(player, item, amount)
		table.insert(parts, `+{amount} {item}`)
	end
	local at = if target:IsA("Model") then target:GetPivot().Position elseif target:IsA("BasePart") then target.Position else nil
	if at and #parts > 0 then
		HitMarkerService.Show(player, at + Vector3.new(0, 4, 0), `{l.def.Icon} {table.concat(parts, " ")}`)
	end
end

-- Where the creature is (nil = gone), and whether it can act now.
local function where(l: Live): Vector3?
	local t = l.target
	if not t.Parent then
		return nil
	end
	if t:IsA("Model") then
		local pp = t.PrimaryPart
		return if pp then pp.Position else nil
	elseif t:IsA("BasePart") then
		return t.Position
	end
	return nil
end

local function awake(l: Live): boolean
	local t = l.target
	if l.host == "Mimic" then
		return t:GetAttribute("Revealed") == true and (t:GetAttribute("Health") or 1) > 0
	end
	local state = t:GetAttribute("State")
	if state == "Beaten" or state == "Evolve" or state == "Flop" or t:GetAttribute("Cold") == true then
		return false
	end
	return true
end

local function aliveHumanoid(p: Player): (BasePart?, Humanoid?)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and hum and hum.Health > 0 then
		return root, hum
	end
	return nil, nil
end

local function nearestPlayer(from: Vector3, range: number): (BasePart?, Humanoid?)
	local best, bestHum, bestD = nil, nil, range
	for _, p in Players:GetPlayers() do
		local root, hum = aliveHumanoid(p)
		if root and hum and math.abs(root.Position.Y - from.Y) < 12 then
			local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
			if d <= bestD then
				best, bestHum, bestD = root, hum, d
			end
		end
	end
	return best, bestHum
end

-- A flat red disc on the floor that fills up (BossLife.client draws the fill and plays the sounds).
local function disc(at: Vector3, radius: number, seconds: number): (Part, number)
	local p = Instance.new("Part")
	p.Name = "MutationTell"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.15, radius * 2, radius * 2)
	p.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 60, 50)
	p.Transparency = 0.6
	p.Parent = fx
	return p, BossKit.Tell(p, seconds)
end

local function hurtInside(centre: Vector3, radius: number, damage: number)
	for _, p in Players:GetPlayers() do
		local root, hum = aliveHumanoid(p)
		if root and hum and math.abs(root.Position.Y - centre.Y) < 7 then
			local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(centre.X, 0, centre.Z)).Magnitude
			if d <= radius and BossKit.CanHurt(hum) then
				GearService.Hurt(hum, damage)
			end
		end
	end
end

local function spit(l: Live, from: Vector3)
	local m = C.Moves.Spit
	local root = nearestPlayer(from, m.Range)
	if not root then
		l.nextMove = os.clock() + 1.5
		return
	end
	l.nextMove = os.clock() + rng:NextNumber(m.Every[1], m.Every[2])
	local floor = root.Position - Vector3.new(0, 2.9, 0)
	local tell, seconds = disc(floor, m.Radius, m.Tell)
	l.target:SetAttribute("MutMove", "Spit")
	l.target:SetAttribute("MutMoveAt", workspace:GetServerTimeNow())
	task.delay(seconds, function()
		local now = where(l)
		if not (now and live[l.target] and awake(l)) then
			tell:Destroy()
			return
		end
		-- the glob: an arc from its mouth to the circle (looks only), then the hit
		local glob = Instance.new("Part")
		glob.Name = "MutationGlob"
		glob.Shape = Enum.PartType.Ball
		glob.Size = Vector3.one * 1.3
		glob.Material = Enum.Material.Neon
		glob.Color = l.def.SpitColor or Color3.fromRGB(140, 220, 90)
		glob.Anchored, glob.CanCollide, glob.CanTouch, glob.CanQuery = true, false, false, false
		local a, b = now + Vector3.new(0, 1.5, 0), floor + Vector3.new(0, 0.6, 0)
		glob.CFrame = CFrame.new(a)
		glob.Parent = fx
		local steps = 6
		for i = 1, steps do
			local k = i / steps
			local p = a:Lerp(b, k) + Vector3.new(0, math.sin(k * math.pi) * m.Height, 0)
			TweenService:Create(glob, TweenInfo.new(m.Fly / steps, Enum.EasingStyle.Linear), { CFrame = CFrame.new(p) }):Play()
			task.wait(m.Fly / steps)
		end
		TweenService:Create(glob, TweenInfo.new(0.35), { Size = Vector3.new(m.Radius * 1.6, 0.3, m.Radius * 1.6), Transparency = 1 }):Play()
		tell:Destroy()
		hurtInside(floor, m.Radius, m.Damage)
		task.delay(0.4, function()
			glob:Destroy()
		end)
	end)
end

local function zap(l: Live, from: Vector3)
	local m = C.Moves.Zap
	if not nearestPlayer(from, m.Range) then
		l.nextMove = os.clock() + 1
		return
	end
	l.nextMove = os.clock() + rng:NextNumber(m.Every[1], m.Every[2])
	local floor = from - Vector3.new(0, (if l.target:IsA("Model") then l.target:GetExtentsSize().Y / 2 else 1), 0)
	local tell, seconds = disc(floor, m.Radius, m.Tell)
	tell:SetAttribute("TellSound", "BossZap")
	l.target:SetAttribute("MutMove", "Zap")
	l.target:SetAttribute("MutMoveAt", workspace:GetServerTimeNow())
	task.delay(seconds, function()
		local now = where(l)
		tell:Destroy()
		if not (now and live[l.target] and awake(l)) then
			return
		end
		local ring = Instance.new("Part")
		ring.Name = "MutationZap"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.3, 2, 2)
		ring.CFrame = CFrame.new(floor + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(140, 230, 255)
		ring.Transparency = 0.2
		ring.Anchored, ring.CanCollide, ring.CanTouch, ring.CanQuery = true, false, false, false
		ring.Parent = fx
		TweenService:Create(ring, TweenInfo.new(0.4), { Size = Vector3.new(0.3, m.Radius * 2, m.Radius * 2), Transparency = 1 }):Play()
		hurtInside(floor, m.Radius, m.Damage)
		task.delay(0.5, function()
			ring:Destroy()
		end)
	end)
end

local function seen(l: Live, at: Vector3)
	local range = if l.host == "Bird" then C.SeenRangeSky else C.SeenRange
	local key = "Saw_" .. l.id
	for _, p in Players:GetPlayers() do
		if p:GetAttribute(key) ~= true then
			local root = aliveHumanoid(p)
			if root and (root.Position - at).Magnitude <= range then
				p:SetAttribute(key, true)
				remote:FireClient(p, "Seen", l.id)
				task.spawn(function()
					pcall(function()
						lazy("ProgressService").Add(p, key, 1)
					end)
				end)
			end
		end
	end
end

-- A returning player: their saved cards (Progress stats "Saw_<id>") as attributes.
local function loadSeen(p: Player)
	task.spawn(function()
		local SaveService = lazy("SaveService")
		for _ = 1, 30 do
			local pr = SaveService.GetProgress and SaveService.GetProgress(p)
			if pr and pr.Stats then
				for _, id in C.Order do
					if (pr.Stats["Saw_" .. id] or 0) > 0 then
						p:SetAttribute("Saw_" .. id, true)
					end
				end
				return
			end
			task.wait(2)
		end
	end)
end

function MutationService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Mutation"
	remote.Parent = remotes
	fx = Instance.new("Folder")
	fx.Name = "MutationFx"
	fx.Parent = workspace
end

function MutationService.Start()
	Players.PlayerAdded:Connect(loadSeen)
	for _, p in Players:GetPlayers() do
		loadSeen(p)
	end
	local seenTick = 0
	RunService.Heartbeat:Connect(function(dt)
		seenTick += dt
		local checkSeen = seenTick >= 0.5
		if checkSeen then
			seenTick = 0
		end
		local now = os.clock()
		for target, l in live do
			local at = where(l)
			if not at then
				if not target.Parent then
					live[target] = nil
				end
				continue
			end
			if not awake(l) then
				continue
			end
			if checkSeen then
				seen(l, at)
			end
			if now >= l.nextMove then
				if l.def.Move == "Spit" then
					spit(l, at)
				elseif l.def.Move == "Zap" then
					zap(l, at)
				else
					l.nextMove = math.huge
				end
			end
		end
	end)
	-- Studio-only test hook: ServerStorage.MutationDebug:Invoke("Force", id) | ("Mark", id, creature)
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "MutationDebug"
		hook.OnInvoke = function(action: string, id: string?, target: any)
			if action == "Force" and id then
				MutationService.Force(id)
				return true
			elseif action == "Mark" and id then -- ("Mark", id, target): mutate a creature that already exists (look tests)
				local def = C.List[id]
				if def and typeof(target) == "Instance" then
					MutationService.Force(id)
					return MutationService.Apply(target, def.Host, Vector3.zero) ~= nil
				end
			end
			return false
		end
		hook.Parent = game:GetService("ServerStorage")
	end
end

return MutationService
