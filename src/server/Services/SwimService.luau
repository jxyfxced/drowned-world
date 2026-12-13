--!strict
-- Better swimming, the server half (brother A 2026-12-11: "a better swimming type of mechanism to where it's easier
-- to fight underwater"). Config.SWIM. Swim.client does the moving (each player moves their own body); this decides:
--   * Remotes.Swim "Kick": the burst kick under water is also the dodge. Checked here: alive, not down, under water
--     (AirService's Underwater attribute), cooldown. Then player attribute Dodging = true for SWIM.DodgeSeconds (the
--     same attribute the land dodge sets; enemy services skip a player who is Dodging). Reply FireClient("Kick", ok).
--   * Air vents: bubble streams on the sea floor refill air (AirService.AddAir) while you are in them. Map parts
--     tagged AirVent (docs/map.md) and a few code-built burst pipes round each raft (story.md "Air vents"). The
--     distance is checked here every SWIM.VentTick; the client only sees the bubbles.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local SunkenTown = require(Shared:WaitForChild("SunkenTown")) :: any
local AirService = require(script.Parent:WaitForChild("AirService")) :: any

local SwimService = {}

local S = Config.SWIM
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local rng = Random.new()
local lastKick: { [Player]: number } = {}
local dodgeToken: { [Player]: number } = {}
local ventFolder: Folder
local raftVents: { [Model]: { Instance } } = {}

local function canKick(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.SeatPart ~= nil then
		return false
	end
	if player:GetAttribute("Downed") ~= nil or player:GetAttribute("InCutscene") ~= nil then
		return false
	end
	return player:GetAttribute("Underwater") == true
end

local function onKick(player: Player)
	local now = os.clock()
	if now - (lastKick[player] or 0) < S.KickCooldown - 0.15 or not canKick(player) then
		return false
	end
	lastKick[player] = now
	local token = (dodgeToken[player] or 0) + 1
	dodgeToken[player] = token
	player:SetAttribute("Dodging", true)
	task.delay(S.DodgeSeconds, function()
		-- only clear our own dodge (a newer kick keeps it on)
		if dodgeToken[player] == token and player.Parent then
			player:SetAttribute("Dodging", nil)
		end
	end)
	return true
end

-- Climb out (Config.CLIMB_OUT): the client found an edge and asks to climb onto `top`. Checked here: alive, not down,
-- not seated, not in a cutscene, in the water near the surface, the spot close enough and not too high, a real floor
-- under it (raycast), cooldown. The client then plays the pull-up (it moves its own body).
local C = Config.CLIMB_OUT
local lastClimb: { [Player]: number } = {}

local function onClimb(player: Player, top: any): boolean
	if typeof(top) ~= "Vector3" or top.X ~= top.X or top.Y ~= top.Y or top.Z ~= top.Z then
		return false
	end
	local now = os.clock()
	if now - (lastClimb[player] or 0) < C.Cooldown then
		return false
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = hum and hum.RootPart
	if not char or not hum or not root or hum.Health <= 0 or hum.SeatPart ~= nil then
		return false
	end
	if player:GetAttribute("Downed") ~= nil or player:GetAttribute("InCutscene") ~= nil then
		return false
	end
	local pos = root.Position
	if pos.Y > SURFACE + 2.5 or pos.Y < SURFACE - C.MaxDepth - 2 then
		return false -- not at the water line
	end
	local side = Vector3.new(top.X - pos.X, 0, top.Z - pos.Z).Magnitude
	if side > C.Reach + C.Inward + 2.5 or top.Y > SURFACE + C.MaxHeight + 0.6 or top.Y < SURFACE - 0.8 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local hit = workspace:Raycast(top + Vector3.new(0, 2, 0), Vector3.new(0, -3.5, 0), params)
	if not hit or hit.Normal.Y < 0.6 then
		return false -- no floor there
	end
	-- nothing solid between the body and the spot at chest / head height (2026-12-13 boss: "restrictions from
	-- going thru things"): no climbing through walls or invisible fences
	local flat = Vector3.new(top.X - pos.X, 0, top.Z - pos.Z)
	for _, up in { 2.2, 3.6 } do -- (over a low boat rail you climb across)
		if workspace:Raycast(Vector3.new(pos.X, top.Y + up, pos.Z), flat, params) then
			return false
		end
	end
	lastClimb[player] = now
	return true
end

-- Vents --------------------------------------------------------------------------------------------------------

-- Where a vent's bubbles come out: a BasePart itself, or a Model's pivot.
local function ventPoint(v: Instance): Vector3?
	if v:IsA("BasePart") then
		return v.Position
	elseif v:IsA("Model") then
		return v:GetPivot().Position
	end
	return nil
end

local function floorAt(x: number, z: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(x, SURFACE - 2, z), Vector3.new(0, -Config.LOOK_WATER_DEPTH - 20, 0), params)
	return if hit then hit.Position else Vector3.new(x, SunkenTown.Floor(), z)
end

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material,
	shape: Enum.PartType?): Part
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
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- A burst water-main pipe sticking out of the sand, bent up, with a bright cyan ring and bubbles pouring out.
local function buildVent(at: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "AirVent"
	local up = CFrame.Angles(0, 0, math.rad(90)) -- Cylinder along X: stand it up
	local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local base = CFrame.new(at) * yaw
	local rust = Color3.fromRGB(205, 110, 60)
	part(m, "Pipe", Vector3.new(3, 1.6, 1.6), base * CFrame.new(0, 1.3, 0) * up, rust, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	part(m, "Flange", Vector3.new(0.5, 2.3, 2.3), base * CFrame.new(0, 2.85, 0) * up, Color3.fromRGB(230, 150, 70), Enum.Material.Metal, Enum.PartType.Cylinder)
	part(m, "Elbow", Vector3.new(4, 1.4, 1.4), base * CFrame.new(1.6, 0.5, 0), rust, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
	local glow = part(m, "Glow", Vector3.new(0.3, 2.6, 2.6), base * CFrame.new(0, 3.1, 0) * up, Color3.fromRGB(90, 240, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
	glow.Transparency = 0.35
	local mouth = part(m, "Mouth", Vector3.new(1.2, 1.2, 1.2), base * CFrame.new(0, 3.2, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	mouth.Transparency = 1
	m.PrimaryPart = mouth
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Texture = "rbxasset://textures/particles/smoke_main.dds" -- soft round bubbles (ChestService uses it too)
	bubbles.Color = ColorSequence.new(Color3.fromRGB(225, 250, 255))
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.4) })
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(2.5, 4)
	bubbles.Rate = 22
	bubbles.Speed = NumberRange.new(7, 11)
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
	m:SetAttribute("CodeBuilt", true)
	return m
end

local function addRaftVents(raft: Model)
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return
	end
	local list: { Instance } = {}
	for i = 1, S.VentsPerRaft do
		-- spread round the raft so one is always near, whichever side you dive. A few tries for a spot deep enough
		-- (never a pipe poking out of a beach or the shallows); none found: this one is skipped.
		local at: Vector3? = nil
		for _ = 1, 4 do
			local a = (i / S.VentsPerRaft) * math.pi * 2 + rng:NextNumber(-0.5, 0.5)
			local d = rng:NextNumber(S.VentRing[1], S.VentRing[2])
			local floor = floorAt(ox + math.cos(a) * d, oz + math.sin(a) * d)
			if floor.Y <= SURFACE - S.VentMinDepth then
				at = floor
				break
			end
		end
		if at then
			local v = buildVent(at)
			v.Parent = ventFolder
			CollectionService:AddTag(v, "AirVent")
			table.insert(list, v)
		end
	end
	raftVents[raft] = list
end

local function dropRaftVents(raft: Model)
	for _, v in raftVents[raft] or {} do
		v:Destroy()
	end
	raftVents[raft] = nil
end

-- In the bubbles: close to the column sideways, between the vent and the surface.
local function inBubbles(pos: Vector3, vent: Vector3): boolean
	local side = Vector3.new(pos.X - vent.X, 0, pos.Z - vent.Z).Magnitude
	return side <= S.VentRadius and pos.Y >= vent.Y - 3 and pos.Y <= SURFACE
end

local function ventTick(dt: number)
	local vents = CollectionService:GetTagged("AirVent")
	if #vents == 0 then
		return
	end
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
		for _, v in vents do
			local at = ventPoint(v)
			if at and inBubbles(root.Position, at) then
				AirService.AddAir(player, S.VentRefill * dt)
				if player:GetAttribute("InBubbles") ~= true then
					player:SetAttribute("InBubbles", true) -- the client plays a gulp and a sparkle
					task.delay(1, function()
						player:SetAttribute("InBubbles", nil)
					end)
				end
				break
			end
		end
	end
end

function SwimService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local ev = Instance.new("RemoteEvent")
	ev.Name = "Swim"
	ev.Parent = remotes
	ev.OnServerEvent:Connect(function(player: Player, what: any, top: any)
		if what == "Kick" then
			ev:FireClient(player, "Kick", onKick(player))
		elseif what == "Climb" then
			ev:FireClient(player, "Climb", onClimb(player, top), top)
		end
	end)
	ventFolder = Instance.new("Folder")
	ventFolder.Name = "AirVents"
	ventFolder.Parent = workspace
	Players.PlayerRemoving:Connect(function(p)
		lastKick[p] = nil
		dodgeToken[p] = nil
		lastClimb[p] = nil
	end)
end

function SwimService.Start()
	task.spawn(function()
		local n = 0
		while true do
			local t0 = os.clock()
			task.wait(S.VentTick)
			n += 1
			if n % 8 == 0 then -- every ~2 s: rafts come and go
				for raft in raftVents do
					if not raft.Parent then
						dropRaftVents(raft)
					end
				end
				local rafts = workspace:FindFirstChild("Rafts")
				for _, raft in if rafts then rafts:GetChildren() else {} do
					if raft:IsA("Model") and not raftVents[raft] and raft:GetAttribute("OriginX") ~= nil then
						addRaftVents(raft)
					end
				end
			end
			ventTick(os.clock() - t0)
		end
	end)
end

return SwimService
