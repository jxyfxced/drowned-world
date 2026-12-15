--!strict
-- Raft defenses salvaged from Sunny Bay (a/city-defense, A-AI 2026-12-14; Config.DECK_DEFENSE). Replaces the Water
-- Cannon (boss: "This is a city theme base... something that can attach to the floor like a cannon, but for a city").
-- Both are FLOOR_ADDONS (RaftService places them, X takes them back, the run save keeps them); this service dresses the
-- floor with the look and a prompt and decides every use:
--   Deck Pump Hose ("Spray", hold E / the phone button): while held, a water jet every Pump.Cooldown from the brass
--     nozzle. The nozzle turns to the nearest enemy within Range and Cone of where you face; up to MaxTargets are hit
--     through ShotNow with Power 0 (only a push) and KnockOff (a mimic on the raft goes into the sea). Fire patches in
--     reach go out (FireBossService reads the "Out" attribute).
--   Flare Launcher ("Fire flare"): a red flare shoots up over the raft into workspace.Flares (attributes Raft, Radius,
--     Scare): Light.luau counts it as a light circle (mimics stay out), NightHunterService makes Glowjaw dive away.
--     Then it reloads for Flare.Cooldown seconds.
-- Server checks: your play raft is this raft, CanAct, not in a cutscene, within Use studs, the cooldowns.
-- Remotes.DeckDefense (server -> all): ("Spray", from: Vector3, to: Vector3) | ("Flare", from: Vector3)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LookRetry = require(Shared:WaitForChild("LookRetry"))
local CanAct = require(Shared:WaitForChild("CanAct"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local D = Config.DECK_DEFENSE
local P = D.Pump
local F = D.Flare
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
-- where enemies live (the same folders the gun aim ring reads)
local ENEMY_FOLDERS = { "Mimics", "Mutants", "Iguanas", "Dogs", "NightHunters", "HoodBosses" }

local DeckDefenseService = {}

local remote: RemoteEvent
local readyAt: { [BasePart]: number } = {} -- per placed device
local spraying: { [Player]: BasePart } = {}
local flares: { [BasePart]: number } = {} -- burning flare -> os.clock() it goes out
local meshes: { [string]: MeshPart | false } = {}

local RED = Color3.fromRGB(200, 30, 30)
local BLACK = Color3.fromRGB(28, 28, 30)
local CHROME = Color3.fromRGB(205, 210, 215)
local BRASS = Color3.fromRGB(215, 165, 60)
local HOSE = Color3.fromRGB(225, 205, 160)
local STEEL = Color3.fromRGB(120, 126, 132)
local ORANGE = Color3.fromRGB(240, 110, 30)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local CYL = Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X: this stands it up

-- The code-built look (until the Blender mesh is uploaded): front = -Z of `base` (base = the floor top centre).
local function buildPumpParts(folder: Instance, base: CFrame)
	part(folder, "Skid", Vector3.new(3.2, 0.18, 2.4), base * CFrame.new(0, 0.09, 0), BLACK)
	part(folder, "Body", Vector3.new(2.2, 1.2, 1.5), base * CFrame.new(0, 0.78, 0.1), RED)
	part(folder, "Cover", Vector3.new(2.0, 0.25, 1.3), base * CFrame.new(0, 1.5, 0.1), Color3.fromRGB(130, 18, 18))
	part(folder, "Volute", Vector3.new(0.7, 0.7, 1.2), base * CFrame.new(-1.25, 0.6, 0.1), Color3.fromRGB(130, 18, 18))
	part(folder, "Gauge", Vector3.new(0.06, 0.5, 0.5), base * CFrame.new(0.6, 1.0, -0.66) * CFrame.Angles(0, math.pi / 2, 0), CHROME, nil, CYL)
	part(folder, "Reel", Vector3.new(0.6, 1.1, 1.1), base * CFrame.new(1.7, 1.0, 0.1), HOSE, Enum.Material.Fabric, CYL)
	for _, x in { 1.42, 1.98 } do
		part(folder, "ReelSide", Vector3.new(0.1, 1.2, 1.2), base * CFrame.new(x, 1.0, 0.1), RED, nil, CYL)
	end
	for _, x in { -1.15, 1.15 } do
		for _, z in { -0.75, 0.95 } do
			part(folder, "Bar", Vector3.new(1.9, 0.14, 0.14), base * CFrame.new(x, 1.0, z) * UPRIGHT, CHROME, Enum.Material.Metal, CYL)
		end
	end
	part(folder, "Post", Vector3.new(0.5, 0.32, 0.32), base * CFrame.new(0, 1.9, 0.1) * UPRIGHT, STEEL, Enum.Material.Metal, CYL)
end

local function buildFlareParts(folder: Instance, base: CFrame)
	part(folder, "Plate", Vector3.new(2, 0.16, 2), base * CFrame.new(0, 0.08, 0), STEEL, Enum.Material.Metal)
	part(folder, "Hinge", Vector3.new(0.5, 0.5, 0.6), base * CFrame.new(0, 0.4, 0.2), BLACK)
	local tilt = CFrame.Angles(-0.35, 0, 0) -- leans forward (-Z) a little
	local tube = base * CFrame.new(0, 0.55, 0.2) * tilt
	part(folder, "Tube", Vector3.new(2.6, 0.64, 0.64), tube * CFrame.new(0, 1.3, 0) * UPRIGHT, ORANGE, nil, CYL)
	part(folder, "Muzzle", Vector3.new(0.2, 0.72, 0.72), tube * CFrame.new(0, 2.55, 0) * UPRIGHT, BLACK, nil, CYL)
	part(folder, "Cap", Vector3.new(0.2, 0.72, 0.72), tube * CFrame.new(0, 0.35, 0) * UPRIGHT, RED, nil, CYL)
	part(folder, "Box", Vector3.new(0.6, 0.4, 0.45), base * CFrame.new(0.62, 0.36, 0.55), STEEL, Enum.Material.Metal)
	part(folder, "Lid", Vector3.new(0.62, 0.06, 0.47), base * CFrame.new(0.62, 0.58, 0.55), RED)
end

-- The Blender mesh for a device (cached; false = none / failed: keep the parts).
local function meshOf(def: any, key: string): MeshPart?
	local cached = meshes[key]
	if cached ~= nil then
		return if cached then cached else nil
	end
	meshes[key] = false
	if (typeof(def.Mesh) ~= "string" or def.Mesh == "") and typeof(def.Model) ~= "number" then
		return nil
	end
	local ok, mp = pcall(function(): MeshPart?
		-- def.Model = an uploaded FBX Model asset (number): its first MeshPart is the look (mesh id inside the model)
		if typeof(def.Model) == "number" and def.Model > 0 then
			local holder = game:GetService("InsertService"):LoadAsset(def.Model)
			local found = holder:FindFirstChildWhichIsA("MeshPart", true)
			if found then
				found.Parent = nil
			end
			holder:Destroy()
			return found
		end
		return AssetService:CreateMeshPartAsync(Content.fromUri(def.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if ok and mp then
		if typeof(def.Texture) == "string" and def.Texture ~= "" then
			mp.TextureID = def.Texture
		end
		meshes[key] = mp
		return mp
	end
	warn("[DeckDefense] mesh failed for " .. key .. ": " .. tostring(mp))
	LookRetry.Later("Deck" .. key, function() -- try again later (a new asset can still be processing)
		if meshes[key] == false then
			meshes[key] = nil
		end
	end)
	return nil
end

local function muzzleOf(piece: BasePart): Vector3?
	local m = piece:FindFirstChild("DeckDefense")
	local tip = m and m:FindFirstChild("FlareTip")
	return if tip and tip:IsA("Attachment") then tip.WorldPosition else nil
end

local use: (Player, BasePart, string) -> ()

local function dress(piece: BasePart, kind: string)
	local old = piece:FindFirstChild("DeckDefense")
	if old then
		old:Destroy()
	end
	local def = if kind == "Pump" then P else F
	local model = Instance.new("Model")
	model.Name = "DeckDefense"
	model:SetAttribute("Kind", kind)
	local top = piece.Position.Y + piece.Size.Y / 2
	local base = CFrame.new(piece.Position.X, top, piece.Position.Z) * piece.CFrame.Rotation
	local look = Instance.new("Folder")
	look.Name = "Look"
	look.Parent = model
	if kind == "Pump" then
		buildPumpParts(look, base)
		local nozzle = part(model, "Nozzle", Vector3.new(1.4, 0.3, 0.3), base * CFrame.new(0, P.NozzleY, -0.4) * CFrame.Angles(0, math.pi / 2, 0), BRASS, Enum.Material.Metal, CYL)
		nozzle:SetAttribute("Home", P.NozzleY)
	else
		buildFlareParts(look, base)
		local tip = Instance.new("Attachment")
		tip.Name = "FlareTip"
		tip.CFrame = CFrame.new(0, 0.55 + math.cos(0.35) * 2.7, 0.2 - math.sin(0.35) * 2.7)
		local anchor = part(model, "TipBase", Vector3.new(0.2, 0.2, 0.2), base, BLACK)
		anchor.Transparency = 1
		tip.Parent = anchor
	end
	-- the prompt lives on an invisible box round the device
	local size = def.MeshSize :: Vector3
	local hit = part(model, "Hit", size, base * CFrame.new(0, size.Y / 2, 0), BLACK)
	hit.Transparency = 1
	hit.CanQuery = false
	model.PrimaryPart = hit
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "DeckDefensePrompt"
	pp.ActionText = if kind == "Pump" then "Spray" else "Fire flare"
	pp.ObjectText = ""
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = def.Use
	pp.RequiresLineOfSight = false
	pp.Parent = hit
	pp.Triggered:Connect(function(player: Player)
		use(player, piece, kind)
	end)
	pp.TriggerEnded:Connect(function(player: Player)
		if spraying[player] == piece then
			spraying[player] = nil
		end
	end)
	model.Parent = piece
	-- the Blender look, once uploaded: the mesh stands on the floor in place of the parts (the nozzle stays a part)
	task.spawn(function()
		local mp = meshOf(def, kind)
		if not mp or not model.Parent then
			return
		end
		local m = mp:Clone()
		m.Name = "Mesh"
		m.Anchored, m.CanCollide, m.CanTouch, m.CastShadow = true, false, false, true
		m.Size = size
		m.CFrame = base * CFrame.new(0, size.Y / 2, 0)
		m.Parent = model
		look:Destroy()
	end)
end

local function undress(piece: BasePart)
	local old = piece:FindFirstChild("DeckDefense")
	if old then
		old:Destroy()
	end
	readyAt[piece] = nil
end

local function onAddon(piece: BasePart)
	local kind = piece:GetAttribute("Addon")
	local info = if typeof(kind) == "string" then (Config.FLOOR_ADDONS :: any)[kind] else nil
	local defense = info and info.Defense
	if defense == "Pump" or defense == "Flare" then
		local m = piece:FindFirstChild("DeckDefense")
		if not (m and m:GetAttribute("Kind") == defense) then
			dress(piece, defense)
		end
	elseif piece:FindFirstChild("DeckDefense") then
		undress(piece)
	end
end

-- The raft a device floor belongs to (upper floors live in the raft's "Levels" folder, RAFT_LEVELS).
local function raftOf(piece: BasePart): Instance?
	local parent = piece.Parent
	if parent and parent.Name == "Levels" and parent:IsA("Folder") then
		return parent.Parent
	end
	return parent
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Can this player use this device right now?
local function allowed(player: Player, piece: BasePart, def: any): boolean
	if not piece.Parent or not CanAct.Check(player) or player:GetAttribute("InCutscene") ~= nil then
		return false
	end
	if RaftService.GetPlayRaft(player) ~= raftOf(piece) then
		return false
	end
	local r = rootOf(player)
	return r ~= nil and (r.Position - piece.Position).Magnitude <= def.Use + 6 -- a little slack for lag
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

-- One blast of the jet. Returns false when the player can't keep spraying.
local function sprayOnce(player: Player, piece: BasePart): boolean
	if not allowed(player, piece, P) then
		return false
	end
	local now = os.clock()
	if now < (readyAt[piece] or 0) then
		return true -- still pumping: try again next beat
	end
	readyAt[piece] = now + P.Cooldown
	local model = piece:FindFirstChild("DeckDefense")
	local nozzle = model and model:FindFirstChild("Nozzle")
	local r = rootOf(player)
	if not nozzle or not nozzle:IsA("BasePart") or not r then
		return false
	end
	local top = piece.Position.Y + piece.Size.Y / 2
	local pivot = Vector3.new(piece.Position.X, top + P.NozzleY, piece.Position.Z)
	local face = flat(r.CFrame.LookVector)
	face = if face.Magnitude > 0.01 then face.Unit else Vector3.new(0, 0, -1)
	-- enemies in reach and in front of you, nearest first
	local include: { Instance } = {}
	for _, name in ENEMY_FOLDERS do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(include, f)
		end
	end
	local found: { { handler: any, target: Instance, at: Vector3, dist: number } } = {}
	if #include > 0 then
		overlap.FilterDescendantsInstances = include
		local seen: { [Instance]: boolean } = {}
		local minDot = math.cos(math.rad(P.Cone))
		for _, p in workspace:GetPartBoundsInRadius(pivot, P.Range, overlap) do
			local handler, target = ShotNow.Find(p)
			if handler and target and not seen[target] then
				local d = flat(p.Position - pivot)
				if d.Magnitude < 0.5 or d.Unit:Dot(face) >= minDot then
					seen[target] = true
					table.insert(found, { handler = handler, target = target, at = p.Position, dist = d.Magnitude })
				end
			end
		end
		table.sort(found, function(a, b)
			return a.dist < b.dist
		end)
	end
	local aimAt = if found[1] then found[1].at else pivot + face * P.Range * 0.6 - Vector3.new(0, 3, 0)
	local dir = aimAt - pivot
	dir = if dir.Magnitude > 0.1 then dir.Unit else face
	nozzle.CFrame = CFrame.lookAt(pivot + dir * 0.7, pivot + dir * 2) * CFrame.Angles(0, math.pi / 2, 0)
	local from = pivot + dir * 1.4
	for i = 1, math.min(#found, P.MaxTargets) do
		local f = found[i]
		local h, tgt, at = f.handler, f.target, f.at
		ShotNow.Run(player, P, at, function()
			h.hit(player, tgt, at)
		end)
	end
	-- fire patches in reach of the jet go out
	local fires = workspace:FindFirstChild("FireBosses")
	if fires then
		overlap.FilterDescendantsInstances = { fires }
		for _, p in workspace:GetPartBoundsInRadius(pivot, P.Range, overlap) do
			if p.Name == "Burning" and flat(p.Position - pivot).Unit:Dot(face) >= 0.3 then
				p:SetAttribute("Out", true)
			end
		end
	end
	local to = if found[1] then found[1].at else pivot + dir * P.Range
	remote:FireAllClients("Spray", from, to)
	return true
end

local function launchFlare(player: Player, piece: BasePart)
	if not allowed(player, piece, F) then
		return
	end
	local now = os.clock()
	if now < (readyAt[piece] or 0) then
		return
	end
	readyAt[piece] = now + F.Cooldown
	local raft = raftOf(piece)
	if not raft then
		return
	end
	local from = muzzleOf(piece) or (piece.Position + Vector3.new(0, 3, 0))
	local folder = workspace:FindFirstChild("Flares")
	if not folder then
		return
	end
	local f = Instance.new("Part")
	f.Name = "Flare"
	f.Shape = Enum.PartType.Ball
	f.Size = Vector3.new(2, 2, 2)
	f.Material = Enum.Material.Neon
	f.Color = Color3.fromRGB(255, 60, 45)
	f.Anchored, f.CanCollide, f.CanTouch, f.CanQuery = true, false, false, false
	f.CastShadow = false
	f.Position = Vector3.new(piece.Position.X, math.max(from.Y, SURFACE) + F.High, piece.Position.Z)
	f:SetAttribute("Raft", raft.Name)
	f:SetAttribute("Radius", F.Radius)
	f:SetAttribute("Scare", F.Scare)
	f:SetAttribute("Until", now + F.Seconds)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 110, 80)
	light.Range = 60
	light.Brightness = 10
	light.Shadows = false
	light.Parent = f
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 210, 140), Color3.fromRGB(255, 50, 40))
	sparks.Size = NumberSequence.new(1.4, 0)
	sparks.Lifetime = NumberRange.new(0.6, 1.1)
	sparks.Rate = 16
	sparks.Speed = NumberRange.new(1, 3)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -8, 0)
	sparks.LightEmission = 1
	sparks.Parent = f
	f.Parent = folder
	flares[f] = now + F.Seconds
	remote:FireAllClients("Flare", from, f.Position)
	-- the prompt shows it is loading again
	local model = piece:FindFirstChild("DeckDefense")
	local hit = model and model:FindFirstChild("Hit")
	local prompt = hit and hit:FindFirstChild("DeckDefensePrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = false
		task.delay(F.Cooldown, function()
			if prompt.Parent then
				prompt.Enabled = true
			end
		end)
	end
end

use = function(player: Player, piece: BasePart, kind: string)
	if kind == "Flare" then
		launchFlare(player, piece)
		return
	end
	if spraying[player] then
		spraying[player] = piece
		return
	end
	spraying[player] = piece
	task.spawn(function()
		local started = os.clock()
		while spraying[player] == piece and os.clock() - started < 8 do
			if not sprayOnce(player, piece) then
				break
			end
			task.wait(0.1)
		end
		if spraying[player] == piece then
			spraying[player] = nil
		end
	end)
end

local function watchRaft(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local function onChild(child: Instance)
		if child:IsA("Folder") and child.Name == "Levels" then
			child.ChildAdded:Connect(onChild) -- upper floors (RAFT_LEVELS): no PieceType, a Level attribute
			for _, c in child:GetChildren() do
				onChild(c)
			end
			return
		end
		if child:IsA("BasePart") and (child:GetAttribute("PieceType") ~= nil or child:GetAttribute("Level") ~= nil) then
			child:GetAttributeChangedSignal("Addon"):Connect(function()
				onAddon(child)
			end)
			task.defer(onAddon, child)
		end
	end
	raft.ChildAdded:Connect(onChild)
	for _, c in raft:GetChildren() do
		onChild(c)
	end
	raft.ChildRemoved:Connect(function(c)
		if c:IsA("BasePart") then
			readyAt[c] = nil
		end
	end)
end

function DeckDefenseService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "DeckDefense"
	remote.Parent = remotes
end

function DeckDefenseService.Start()
	task.spawn(function()
		local rafts = workspace:WaitForChild("Rafts")
		rafts.ChildAdded:Connect(watchRaft)
		for _, raft in rafts:GetChildren() do
			watchRaft(raft)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		spraying[p] = nil
	end)
	-- flares hang, sink slowly, then go out
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for f, untilT in flares do
			if not f.Parent or now >= untilT then
				f:Destroy()
				flares[f] = nil
			elseif f.Position.Y > SURFACE + 6 then
				f.Position -= Vector3.new(0, Config.GUNS.FlareFall * dt, 0)
			end
		end
	end)
end

return DeckDefenseService
