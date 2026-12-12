--!strict
-- Glowjaw, the night hunter (Config.NIGHT_HUNTER; story.md §4d). At night one comes to every raft somebody plays on,
-- picks a crewmate standing in the dark (outside every light circle, shared Light.luau) and follows them; it cannot
-- enter light (Light.PushOut). In reach its lure turns red for TellSeconds, then it bites (GearService.Hurt). Hit it
-- (Remotes.NightHunter "Hit") to take your weapon's Power off its health; at 0 it goes under for UnderSeconds and
-- the hitter gets a few coins. It leaves when day comes.
-- The server moves one invisible part per hunter in workspace.NightHunters (attributes RaftName, State =
-- "Hunt"|"Tell"|"Under", Health, MaxHealth, TargetId); NightHunter.client draws it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Light = require(Shared:WaitForChild("Light"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local NightHunterService = {}

local H = Config.NIGHT_HUNTER
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

type Hunter = { part: BasePart, raft: Model, health: number, target: Player?, tellAt: number?, lastBite: number, underUntil: number, returns: number }

local folder: Folder
local remote: RemoteEvent
local hunters: { [Model]: Hunter } = {}
local lastHit: { [Player]: number } = {}
local nightSince = 0
local rng = Random.new()

local function rootOf(p: Player): BasePart?
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Only crew out at sea: someone back on the Dock (InLobby) still has a raft but is safe there (brother A 2026-12-10,
-- phone: "monsters in lobby at night").
local function crewOf(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft and p:GetAttribute("InLobby") ~= true then
			table.insert(list, p)
		end
	end
	return list
end

-- The crewmate in the dark closest to where the hunter is (or anyone in the dark when it has no spot yet).
local function pickTarget(h: Hunter, circles: { Light.Circle }): Player?
	local best, bestD = nil, math.huge
	for _, p in crewOf(h.raft) do
		local root = rootOf(p)
		if root and not Light.IsLit(h.raft, root.Position, circles) then
			local d = (root.Position - h.part.Position).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

local function setState(h: Hunter, state: string)
	if h.part:GetAttribute("State") ~= state then
		h.part:SetAttribute("State", state)
	end
end

local function spawnNear(h: Hunter, at: Vector3)
	local a = rng:NextNumber(0, math.pi * 2)
	h.part.CFrame = CFrame.new(at.X + math.cos(a) * 45, SURFACE + 0.5, at.Z + math.sin(a) * 45)
end

local function make(raft: Model): Hunter
	local p = Instance.new("Part")
	p.Name = "Glowjaw"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.Transparency = 1
	p.Size = Vector3.new(4, 3, 10)
	p:SetAttribute("RaftName", raft.Name)
	p:SetAttribute("Health", H.Health)
	p:SetAttribute("MaxHealth", H.Health)
	p:SetAttribute("State", "Under")
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = folder
	local h: Hunter = { part = p, raft = raft, health = H.Health, target = nil, tellAt = nil, lastBite = 0, underUntil = 0, returns = 0 }
	hunters[raft] = h
	return h
end

local function remove(raft: Model)
	local h = hunters[raft]
	if h then
		h.part:Destroy()
		hunters[raft] = nil
	end
end

local function step(dt: number)
	local now = os.clock()
	for raft, h in hunters do
		if not raft.Parent then
			remove(raft)
			continue
		end
		if now < h.underUntil then
			setState(h, "Under")
			h.part.CFrame = CFrame.new(h.part.Position.X, SURFACE - 30, h.part.Position.Z)
			continue
		end
		local circles = Light.Circles(raft)
		local target = h.target
		local root = target and rootOf(target)
		if not root or RaftService.GetPlayRaft(target :: Player) ~= raft or (target :: Player):GetAttribute("InLobby") == true
			or Light.IsLit(raft, root.Position, circles) then
			-- Lost them (back in the light, gone, dead): find someone else in the dark.
			target = pickTarget(h, circles)
			root = target and rootOf(target)
			h.target = target
			h.tellAt = nil
			if root and h.part.Position.Y < SURFACE - 10 then
				spawnNear(h, root.Position)
			end
		end
		h.part:SetAttribute("TargetId", if target then target.UserId else 0)
		if not root then
			-- Nobody in the dark: wait out at sea, lure bobbing at the edge of the light.
			setState(h, "Wait")
			continue
		end
		local here = h.part.Position
		local goal = root.Position
		local flat = Vector3.new(goal.X - here.X, 0, goal.Z - here.Z)
		local dist = flat.Magnitude
		if h.tellAt then
			-- Lure is red: hold still, then bite if they are still in reach and in the dark.
			setState(h, "Tell")
			if now - h.tellAt >= H.TellSeconds then
				h.tellAt = nil
				h.lastBite = now
				local hum = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
				if hum and (goal - here).Magnitude <= H.Reach + 2 and not Light.IsLit(raft, goal, circles) then
					GearService.Hurt(hum, H.Damage)
					h.part:SetAttribute("Bite", now)
				end
			end
			continue
		end
		setState(h, "Hunt")
		if (goal - here).Magnitude <= H.Reach and now - h.lastBite >= H.BiteCooldown then
			h.tellAt = now
			continue
		end
		local speed = H.Speed * (1 + h.returns * H.AngrierPerReturn)
		local move = if dist > H.Reach - 2 then flat.Unit * math.min(dist - (H.Reach - 2), speed * dt) else Vector3.zero -- stops at biting distance, never on top of you
		-- A sea creature: it swims at the surface and never climbs onto the floors (brother A 2026-12-10: "no random
		-- monsters get on base"), so it only reaches you near a dark edge.
		local y = SURFACE + 0.5
		local nextPos = Vector3.new(here.X + move.X, here.Y + (y - here.Y) * math.min(1, dt * 3), here.Z + move.Z)
		-- It cannot come into the light: stop at the edge.
		local pushed = Light.PushOut(raft, nextPos, 1, circles)
		if pushed then
			nextPos = Vector3.new(pushed.X, nextPos.Y, pushed.Z)
		end
		nextPos = Light.OffFloors(raft, nextPos, 1.5)
		local face = if dist > 0.1 then Vector3.new(goal.X, nextPos.Y, goal.Z) else nextPos + h.part.CFrame.LookVector
		h.part.CFrame = CFrame.lookAt(nextPos, face)
	end
end

local function keepUp()
	local night = workspace:GetAttribute("IsNight") == true
	if not night or not H.Enabled then
		nightSince = 0
		for raft in hunters do
			remove(raft)
		end
		return
	end
	if nightSince == 0 then
		nightSince = os.clock()
	end
	if os.clock() - nightSince < H.StartDelay then
		return
	end
	local seen = {}
	for _, p in Players:GetPlayers() do
		local raft = RaftService.GetPlayRaft(p)
		if raft and raft.Parent and p:GetAttribute("InLobby") ~= true then
			seen[raft] = true
			if not hunters[raft] then
				make(raft)
			end
		end
	end
	for raft in hunters do
		if not seen[raft] then
			remove(raft)
		end
	end
end

local function onRequest(player: Player, action: any, target: any)
	if action ~= "Hit" or typeof(target) ~= "Instance" then
		return
	end
	local now = os.clock()
	if now - (lastHit[player] or 0) < H.HitCooldown then
		return
	end
	lastHit[player] = now
	local raft = RaftService.GetPlayRaft(player)
	local h = raft and hunters[raft]
	local root = rootOf(player)
	if not h or h.part ~= target or not root or now < h.underUntil then
		return
	end
	if (root.Position - h.part.Position).Magnitude > H.HitRange then
		remote:FireClient(player, "Hit", false, "too far")
		return
	end
	h.health -= GearService.WeaponOf(player).Power * GearService.FoeMult(player, "Glowjaw") * CombatFeelService.CountHit(player)
	CombatFeelService.Landed(player, h.part.Position) -- hit-stop + spark on your screen
	h.tellAt = nil -- a hit stops a bite
	h.part:SetAttribute("Health", math.max(0, h.health))
	if h.health <= 0 then
		h.underUntil = now + H.UnderSeconds
		h.returns += 1
		h.health = H.Health
		h.part:SetAttribute("Health", H.Health)
		h.target = nil
		InventoryService.Add(player, "Coins", H.Coins)
		remote:FireClient(player, "Hit", true, "under")
	else
		remote:FireClient(player, "Hit", true, "hit")
	end
end

function NightHunterService.Init()
	folder = Instance.new("Folder")
	folder.Name = "NightHunters"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "NightHunter"
	remote.Parent = remotes
end

function NightHunterService.Start()
	remote.OnServerEvent:Connect(onRequest)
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
		task.wait(1)
		keepUp()
	end
end

return NightHunterService
