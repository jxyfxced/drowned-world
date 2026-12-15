--!strict
-- Every chest and thing to use has a way in (boss 2026-12-13: "where chest and things to interact in closed spaces
-- always have a way to access better break in etc"). Tunables: Config.BREAK_IN.
--
-- 1. Break-ins: any BasePart tagged "BreakIn" (attribute Kind = "Boards" | "Glass" | "Door") is a barrier you smash:
--    hold its prompt (E / tap / the pad button) close by. Each try shakes it and thuds; the last one breaks it: the
--    pieces fly (planks for boards, shards for glass, two door halves and splinters for a door) and fade, and the
--    gap stays open. The server checks: alive, within Range of the barrier, Cooldown per player, not broken yet.
--    Map builders tag boards/windows/doors in the place (docs/map.md); code calls BreakInService.Make.
-- 2. Way-in check: every ProximityPrompt in the world (now and later) is checked once with a few rays. One shut in on
--    every side and above gets its nearest door-sized wall panel turned into a break-in (glass stays glass, wood
--    becomes boards, anything else a door). One with no such panel is warned in the output, path included.
--    Prompts that are meant to be shut away until something happens (a reward room before its boss is beaten) set
--    attribute "WayInLater" = true on the prompt or a parent and are skipped.
--
-- Server API:
--   BreakInService.Make(part, kind)        -- tag `part` as a break-in barrier of that kind
--   BreakInService.Hit(player, part, n?)   -- one smash try worth n (axe), same checks; true if it broke open
--   BreakInService.Audit(): { string }     -- the paths of prompts still shut in with no way in (tests)
-- World: workspace.BreakDebris (the flying pieces, cleaned up after PieceSeconds).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local B = Config.BREAK_IN
local TAG = "BreakIn"
local DEBRIS_GROUP = "BreakDebris"

local BreakInService = {}

local debrisFolder: Folder
local lastTry: { [Player]: number } = {}
local hits: { [BasePart]: number } = {}
local rng = Random.new()

local VERB = { Boards = "Smash", Glass = "Break", Door = "Kick" }
local SOUND = { Boards = "WoodBreak", Glass = "GlassBreak", Door = "WoodBreak" }

local function sound(at: BasePart, name: string, volumeMult: number, pitch: number?)
	local info = (Config.AUDIO_SFX :: any)[name]
	if not info then
		return
	end
	local s = Instance.new("Sound")
	local ids = info.Ids
	s.SoundId = if ids then ids[rng:NextInteger(1, #ids)] else info.Id
	s.Volume = info.Volume * volumeMult
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 120
	s.Parent = at
	s:Play()
	Debris:AddItem(s, 4)
end

local function kindOf(part: BasePart): string
	local k = part:GetAttribute("Kind")
	return if typeof(k) == "string" and VERB[k] then k else "Boards"
end

-- The barrier's nearest point to `p` (box clamp in its own space).
local function distTo(part: BasePart, p: Vector3): number
	local l = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	local c = Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z))
	return (l - c).Magnitude
end

-- Pieces that look like the thing they came from, flying away from the player and fading.
local function piece(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number, push: Vector3, wedge: boolean)
	local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = "Piece"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CollisionGroup = DEBRIS_GROUP
	p.Anchored = false
	p.Parent = debrisFolder
	p.AssemblyLinearVelocity = push
	p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
	pcall(function()
		p:SetNetworkOwner(nil)
	end)
	task.delay(B.PieceSeconds * 0.45, function()
		if p.Parent then
			TweenService:Create(p, TweenInfo.new(B.PieceSeconds * 0.55), { Transparency = 1 }):Play()
		end
	end)
	Debris:AddItem(p, B.PieceSeconds + 0.2)
end

local function burst(part: BasePart, kind: string, from: Vector3)
	local cf, size = part.CFrame, part.Size
	-- the barrier's thin axis = the way through; pieces fly away from the player along it
	local away = cf.Position - from
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 1e-3 then away.Unit else cf.LookVector
	local color, material = part.Color, part.Material
	if kind == "Glass" then
		for _ = 1, 12 do
			local s = rng:NextNumber(0.4, 1.1)
			local at = cf * CFrame.new(rng:NextNumber(-0.45, 0.45) * size.X, rng:NextNumber(-0.45, 0.45) * size.Y, 0)
			local push = away * rng:NextNumber(10, 22) + Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(4, 12), rng:NextNumber(-5, 5))
			piece(Vector3.new(0.1, s, s * 0.8), at * CFrame.Angles(0, math.pi / 2, rng:NextNumber(0, 6)), color, Enum.Material.Glass, math.max(part.Transparency, 0.35), push, true)
		end
	elseif kind == "Door" then
		-- the long side is the door's height
		local w = math.max(size.X, size.Z)
		local thin = math.max(math.min(size.X, size.Z), 0.3)
		local alongX = size.X >= size.Z
		for i = -1, 1, 2 do
			local off = if alongX then CFrame.new(i * w / 4, 0, 0) else CFrame.new(0, 0, i * w / 4)
			local halfSize = if alongX then Vector3.new(w / 2 - 0.1, size.Y, thin) else Vector3.new(thin, size.Y, w / 2 - 0.1)
			local push = away * rng:NextNumber(14, 22) + Vector3.new(0, rng:NextNumber(4, 9), 0)
			piece(halfSize, cf * off * CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2)), color, material, part.Transparency, push, false)
		end
		for _ = 1, 4 do
			local at = cf * CFrame.new(rng:NextNumber(-0.4, 0.4) * size.X, rng:NextNumber(-0.4, 0.4) * size.Y, rng:NextNumber(-0.4, 0.4) * size.Z)
			piece(Vector3.new(0.3, rng:NextNumber(1, 2.2), 0.3), at * CFrame.Angles(rng:NextNumber(0, 6), 0, rng:NextNumber(0, 6)), color, Enum.Material.Wood, 0, away * 18 + Vector3.new(0, 10, 0), false)
		end
	else -- Boards: one plank per board across the opening, plus splinters
		local alongX = size.X >= size.Z
		local w = math.max(size.X, size.Z)
		local thin = math.max(math.min(size.X, size.Z), 0.3)
		local n = math.clamp(math.floor(size.Y / 1.4), 2, 6)
		local h = size.Y / n
		for i = 1, n do
			local y = -size.Y / 2 + h * (i - 0.5)
			local plank = if alongX then Vector3.new(w * rng:NextNumber(0.55, 0.95), h * 0.8, thin) else Vector3.new(thin, h * 0.8, w * rng:NextNumber(0.55, 0.95))
			local push = away * rng:NextNumber(12, 24) + Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(5, 12), rng:NextNumber(-4, 4))
			piece(plank, cf * CFrame.new(0, y, 0) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.25, 0.25)), color, Enum.Material.WoodPlanks, 0, push, false)
		end
		for _ = 1, 4 do
			local at = cf * CFrame.new(rng:NextNumber(-0.4, 0.4) * size.X, rng:NextNumber(-0.4, 0.4) * size.Y, 0)
			piece(Vector3.new(0.25, rng:NextNumber(0.6, 1.6), 0.25), at * CFrame.Angles(rng:NextNumber(0, 6), 0, rng:NextNumber(0, 6)), color, Enum.Material.Wood, 0, away * 15 + Vector3.new(0, 9, 0), false)
		end
	end
end

local function shake(part: BasePart)
	local home = part.CFrame
	local jolt = home * CFrame.new(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)) * CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05))
	part.CFrame = jolt
	TweenService:Create(part, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = home }):Play()
end

local function floodCurrent(part: BasePart)
	local current = B.FloodCurrent
	local model = part:FindFirstAncestorOfClass("Model")
	local customIn = part:GetAttribute("FloodIn")
	local towardRoom = if typeof(customIn) == "Vector3" then customIn else if model then model:GetPivot().Position - part.Position else part.CFrame.LookVector
	towardRoom = Vector3.new(towardRoom.X, 0, towardRoom.Z)
	if towardRoom.Magnitude < 0.1 then
		local look = part.CFrame.LookVector
		towardRoom = Vector3.new(look.X, 0, look.Z)
	end
	if towardRoom.Magnitude < 0.1 then
		return
	end
	towardRoom = towardRoom.Unit
	task.spawn(function()
		local untilTime = os.clock() + current.Seconds
		while part.Parent and os.clock() < untilTime do
			for _, player in Players:GetPlayers() do
				if player:GetAttribute("Underwater") ~= true then
					continue
				end
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not root or not hum or hum.Health <= 0 then
					continue
				end
				local offset = Vector3.new(root.Position.X - part.Position.X, 0, root.Position.Z - part.Position.Z)
				if offset.Magnitude > current.Radius or offset:Dot(towardRoom) > current.MaxInterior then
					continue
				end
				local towardDoor = if offset.Magnitude > 0.1 then -offset.Unit else towardRoom
				local flow = (towardDoor + towardRoom * 1.2).Unit
				root:ApplyImpulse(flow * root.AssemblyMass * current.Acceleration * current.Tick)
			end
			task.wait(current.Tick)
		end
	end)
end

local function breakOpen(part: BasePart, from: Vector3)
	local kind = kindOf(part)
	part:SetAttribute("Broken", true)
	local prompt = part:FindFirstChild("BreakInPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = false
	end
	sound(part, SOUND[kind], 1.3)
	burst(part, kind, from)
	-- the gap stays open: the barrier itself is gone (kept in place, invisible, so a reset could bring it back)
	part:SetAttribute("WasTransparency", part.Transparency)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	if kind == "Door" then
		floodCurrent(part)
	end
	for _, d in part:GetChildren() do
		if d:IsA("SurfaceGui") then
			d.Enabled = false
		elseif d:IsA("Decal") then -- (a Texture is a Decal too)
			d.Transparency = 1
		end
	end
	if B.ReopenSeconds > 0 then
		task.delay(B.ReopenSeconds, function()
			if part.Parent then
				part.Transparency = (part:GetAttribute("WasTransparency") :: number?) or 0
				part.CanCollide = true
				part.CanQuery = true
				part:SetAttribute("Broken", nil)
				hits[part] = nil
				if prompt and prompt:IsA("ProximityPrompt") then
					prompt.Enabled = true
				end
			end
		end)
	end
end

local function try(player: Player, part: BasePart, amount: number?): boolean
	if part:GetAttribute("Broken") or not part:IsDescendantOf(workspace) then
		return false
	end
	local now = os.clock()
	if now - (lastTry[player] or 0) < B.Cooldown then
		return false
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (hum and root) or hum.Health <= 0 then
		return false
	end
	if distTo(part, root.Position) > B.Range then
		return false
	end
	lastTry[player] = now
	local kind = kindOf(part)
	local need = (part:GetAttribute("Hits") :: number?) or (B.Hits :: any)[kind] or 2
	hits[part] = (hits[part] or 0) + (amount or 1) -- the axe counts as CHOP.BreakHits tries
	part:SetAttribute("BreakHits", hits[part]) -- clients: a crack/flash on each try
	if hits[part] >= need then
		breakOpen(part, root.Position)
		return true
	end
	sound(part, SOUND[kind], 0.5, 0.75)
	shake(part)
	return false
end

local function setup(inst: Instance)
	if not inst:IsA("BasePart") or inst:FindFirstChild("BreakInPrompt") then
		return
	end
	local part = inst :: BasePart
	local kind = kindOf(part)
	part:SetAttribute("Kind", kind)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BreakInPrompt"
	prompt.ActionText = VERB[kind] -- one word; the icon (PromptLook) and the boards/glass themselves show the rest
	prompt.ObjectText = ""
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = B.HoldSeconds
	prompt.MaxActivationDistance = B.Range
	prompt.RequiresLineOfSight = false
	prompt.Enabled = part:GetAttribute("Broken") ~= true
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		try(player, part)
	end)
end

-- One smash try by `player` (same checks as the prompt): for tools that hit things (an axe) and tests. `amount`
-- tries at once (the axe: CHOP.BreakHits). Returns true when this try broke it open.
function BreakInService.Hit(player: Player, part: BasePart, amount: number?): boolean
	return try(player, part, amount)
end

function BreakInService.Make(part: BasePart, kind: string)
	part:SetAttribute("Kind", kind)
	CollectionService:AddTag(part, TAG)
end

-- Way-in check ------------------------------------------------------------------------------------------------------

local auditParams = RaycastParams.new()
auditParams.FilterType = Enum.RaycastFilterType.Exclude
auditParams.IgnoreWater = true
auditParams.RespectCanCollide = true

local checked: { [ProximityPrompt]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local stuck: { [ProximityPrompt]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function promptAt(prompt: ProximityPrompt): (Vector3?, Instance?)
	local p = prompt.Parent
	if not p then
		return nil, nil
	end
	local owner: Instance = p
	-- the whole thing it sits on (a chest model) is not a wall round itself
	local m = p:FindFirstAncestorOfClass("Model")
	if m and m.Parent ~= workspace then
		owner = m
	end
	if p:IsA("Attachment") then
		return p.WorldPosition, owner
	elseif p:IsA("BasePart") then
		return p.Position, owner
	elseif p:IsA("Model") then
		return p:GetPivot().Position, p
	end
	return nil, nil
end

local function laterOK(prompt: ProximityPrompt): boolean
	local i: Instance? = prompt
	while i and i ~= workspace do
		if i:GetAttribute("WayInLater") == true then
			return true
		end
		i = i.Parent
	end
	return false
end

-- A wall panel that is door- or window-sized: thin, big enough to walk through once gone, not a whole wall.
local function doorSized(part: BasePart): boolean
	local s = part.Size
	local dims = { s.X, s.Y, s.Z }
	table.sort(dims)
	return dims[1] <= 3 and dims[2] >= 3 and dims[3] >= 4.5 and dims[2] <= 10 and dims[3] <= 12 and part.Anchored
end

local function kindFor(part: BasePart): string
	local m = part.Material
	if m == Enum.Material.Glass or m == Enum.Material.ForceField or part.Transparency > 0.2 then
		return "Glass"
	elseif m == Enum.Material.Wood or m == Enum.Material.WoodPlanks then
		return "Boards"
	end
	return "Door"
end

local DIRS = 24
local REACH = 40

local check: (ProximityPrompt) -> ()
function check(prompt: ProximityPrompt)
	if checked[prompt] or not prompt:IsDescendantOf(workspace) or prompt.Name == "BreakInPrompt" or laterOK(prompt) then
		return
	end
	if not prompt.Enabled then
		-- not usable yet (a reward room before its boss is beaten): look again a moment after it switches on, when
		-- its door has had time to open
		local c: RBXScriptConnection
		c = prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
			if prompt.Enabled then
				c:Disconnect()
				task.delay(3, check, prompt)
			end
		end)
		return
	end
	checked[prompt] = true
	-- player-built rafts and bases are the crew's own business (their walls never turn breakable)
	for _, name in { "Rafts", "Camps" } do
		local f = workspace:FindFirstChild(name)
		if f and prompt:IsDescendantOf(f) then
			return
		end
	end
	local at, owner = promptAt(prompt)
	if not at then
		return
	end
	local filter: { Instance } = { debrisFolder }
	if owner then
		table.insert(filter, owner)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(filter, pl.Character)
		end
	end
	auditParams.FilterDescendantsInstances = filter
	local origin = at + Vector3.new(0, 1.5, 0)
	if not workspace:Raycast(origin, Vector3.new(0, REACH, 0), auditParams) then
		return -- open to the sky: you can climb or drop in
	end
	local best: BasePart?, bestD = nil, math.huge
	for i = 0, DIRS - 1 do
		local a = i / DIRS * math.pi * 2
		local hit = workspace:Raycast(origin, Vector3.new(math.cos(a), 0, math.sin(a)) * REACH, auditParams)
		if not hit then
			return -- a way out on this side: walkable or swimmable
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") and not inst:IsA("Terrain") then
			if CollectionService:HasTag(inst, TAG) then
				return -- already has a break-in on this side
			end
			if doorSized(inst) then
				-- the most door-like panel: a small face, wood or glass first, then the nearest
				local s = inst.Size
				local face = s.X * s.Y * s.Z / math.max(math.min(s.X, s.Y, s.Z), 0.1)
				local m = inst.Material
				local soft = m == Enum.Material.Wood or m == Enum.Material.WoodPlanks or m == Enum.Material.Glass
				local score = face * (if soft then 0.5 else 1) + hit.Distance * 2
				if score < bestD then
					best, bestD = inst, score
				end
			end
		end
	end
	if best then
		BreakInService.Make(best, kindFor(best))
		best:SetAttribute("MadeFor", prompt:GetFullName())
	else
		stuck[prompt] = true
		warn("[BreakIn] shut in with no way in: " .. prompt:GetFullName())
	end
end

function BreakInService.Audit(): { string }
	local out = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			checked[d] = nil
			stuck[d] = nil
			check(d)
		end
	end
	for p in stuck do
		if p.Parent then
			table.insert(out, p:GetFullName())
		end
	end
	return out
end

function BreakInService.Init()
	debrisFolder = Instance.new("Folder")
	debrisFolder.Name = "BreakDebris"
	debrisFolder.Parent = workspace
	pcall(function()
		PhysicsService:RegisterCollisionGroup(DEBRIS_GROUP)
	end)
	pcall(function()
		-- pieces bounce on the world but never trip a player or a creature
		PhysicsService:CollisionGroupSetCollidable(DEBRIS_GROUP, DEBRIS_GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(DEBRIS_GROUP, "Creatures", false)
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastTry[p] = nil
	end)
end

function BreakInService.Start()
	for _, inst in CollectionService:GetTagged(TAG) do
		setup(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(setup)
	-- players' own characters don't collide with debris either (a set per character part would touch player code:
	-- debris has no CanTouch and fades in ~2 s, so a bump is harmless)
	task.delay(8, function() -- after the services have built their things
		BreakInService.Audit()
		workspace.DescendantAdded:Connect(function(d)
			if d:IsA("ProximityPrompt") then
				task.delay(1, check, d) -- after its model is finished
			end
		end)
	end)
end

return BreakInService
