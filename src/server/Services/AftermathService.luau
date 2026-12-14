--!strict
-- What the fights leave behind (A-AI 2026-12-11; story.md "Fallen Light" and "What the bosses left behind";
-- tunables Config.AFTERMATH; display: Aftermath.client). Brother A: "everything you missed like this relay": things
-- that APPEAR or OPEN because the crew won a fight. Nothing is locked before: every place and boss stays as it was.
--
-- 1. Fallen Light. On an alien night (AlienService, read only) a saucer's State turns "Beaten" when the crew beats it.
--    When the crew beats all Config.ALIENS.Trio.Count saucers of one night, the last one does not fly home: it falls
--    burning into the bay (a clone of it, animated by the clients; the original is removed) and the next morning
--    (Crash.AppearDelay after dawn) its crash site is there: a scorched crater, the broken saucer (Studio AI saucer
--    pieces from Rigs.CreatureParts), smoke, glowing bits to walk into (Crash.BitLoot = Scrap + coins) and a clue to
--    "Look" at (a paper note, Remotes.Explore "Note"). Three looks in order: a sandbar, a drowned house roof, a car
--    park roof. The third clue points at Deepwell Rig 7 (a cyan beam + a 👽 map pin): where the mothership lives.
--    One site per crew; the next crash replaces it. No AlienService edit: it watches workspace.Aliens.
-- 2. Big Sal beaten (raft attribute "Beat_BigSal", set by HoodBossService.win): the aid-crate shed by the
--    Courts rolls its door up: crates inside, Sal's map on the wall, and a 📦 pin + one last aid crate floating by the
--    Causeway (Aid.NextPlace).
-- 3. Shellback beaten (raft attribute "Beat_Boss1", set by BossService.endFight): the stadium gate in town opens and
--    the crew walks into the dry team room behind it (crates + the storm shelter log). A new run (Beat_ cleared)
--    closes the doors and refills the crates.
-- No hook in the fight code: the Beat_<BossId> attributes ARE the win signal (TrophyService and RunGoals use them too).
--
-- World: workspace.Aftermath
--   Model "CrashSite" (tag CrashSite) attributes RaftName, Look ("Sandbar"|"Roof"|"Lot"), Number; parts with attribute
--     Bit = phase (glowing bits; clients bob them), Part "Clue" (prompt "Look"), Part "Pin" (tag MapPin, Icon, RaftName).
--   Model "Falling" attributes RaftName, FallTo (Vector3), FallStart (server time), FallSeconds: clients move it.
--   Model "AidRoom" / "StadiumGate" (tag AftermathRoom) attributes RaftName, Kind ("Aid"|"Stadium"), Open (bool);
--     Part "Gate" (rolls up), Models "Crate" (part "Base" has the prompt, "Lid", attribute Opened), Part "Board".
--   Model "AidDrop" (the last aid crate by the Causeway) attributes RaftName; Part "Pin".
-- Remotes.Aftermath server -> client: ("Loot", { {item, amount} }, at) | ("Impact", at) | ("Opened", kind, at)
-- Studio test hook: ServerStorage.AftermathDebug:Invoke("Crash" | "Fall" | "Sal" | "Stadium" | "Reset")

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Places = require(Shared:WaitForChild("Places"))
local CreatureParts = require(Shared:WaitForChild("Rigs"):WaitForChild("CreatureParts")) :: any
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local ShipsLogService = require(script.Parent:WaitForChild("ShipsLogService"))
local RaiderNestService = require(script.Parent:WaitForChild("RaiderNestService"))

local C = Config.AFTERMATH
local A = Config.ALIENS

local AftermathService = {}

local SEA = Config.RAFT_DECK_Y
local rng = Random.new()

local CYAN = Color3.fromRGB(90, 235, 255)
local SCORCH = Color3.fromRGB(52, 44, 42)
local SAND = Color3.fromRGB(240, 214, 150)
local AID_ORANGE = Color3.fromRGB(255, 140, 30)
local WHITE = Color3.fromRGB(245, 245, 240)
local CONCRETE = Color3.fromRGB(196, 190, 178)
local METAL = Color3.fromRGB(150, 156, 164)
local STAIN = Color3.fromRGB(96, 120, 84)

type Loot = { item: string, amount: number }
type CrateDef = { Look: string, Loot: { [string]: number } }
local AID_CRATES: { CrateDef } = (C.Aid.Crates :: any)
local STADIUM_CRATES: { CrateDef } = (C.Stadium.Crates :: any)
local AID_NEXT: { [string]: number } = (C.Aid.NextLoot :: any)
local BIT_LOOT: { [string]: number } = (C.Crash.BitLoot :: any)
type Crate = { model: Model, base: BasePart, lid: BasePart, lidClosed: CFrame, prompt: ProximityPrompt, loot: { [string]: number }, opened: boolean, key: string? }
type Room = {
	raft: Model,
	kind: string,
	model: Model,
	gate: BasePart?,
	gateClosed: CFrame,
	gateSize: Vector3,
	chain: { BasePart },
	crates: { Crate },
	board: BasePart?,
	open: boolean,
	at: Vector3,
	pin: BasePart?,
}
type Site = { raft: Model, model: Model, n: number, bits: { BasePart }, read: boolean, gone: boolean }
type Drop = { raft: Model, model: Model, crate: Crate }

local folder: Folder
local remote: RemoteEvent
local noteRemote: RemoteEvent? = nil
local sites: { [Model]: Site } = {}
local crashes: { [Model]: number } = {} -- crash sites this crew has had (1, 2, 3 ... picks the look and clue)
local pending: { [Model]: Vector3 } = {} -- a saucer fell here tonight: its site appears at dawn
local beatenTonight: { [string]: number } = {} -- raft name -> saucers beaten this night
local rooms: { [Model]: { [string]: Room } } = {}
local drops: { [Model]: Drop } = {}
local rigPins: { [Model]: BasePart } = {}
local lastPick: { [Player]: number } = {}
local taken: { [Model]: { [string]: boolean } } = {} -- raft -> crates opened this run ("Aid1", "Stadium2", "Drop")

-- Helpers ----------------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function coreOf(raft: Model): Vector3?
	local x, z = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	if typeof(x) == "number" and typeof(z) == "number" then
		return Vector3.new(x, SEA, z)
	end
	return nil
end

local function crewOf(raft: Model): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft then
			table.insert(list, p)
		end
	end
	return list
end

local function outAtSea(raft: Model): boolean
	for _, p in crewOf(raft) do
		if p:GetAttribute("InLobby") ~= true then
			return true
		end
	end
	return false
end

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function log(raft: Model, text: string)
	for _, p in crewOf(raft) do
		ShipsLogService.AddEntry(p, text)
	end
end

local function raftNamed(name: any): Model?
	local rafts = workspace:FindFirstChild("Rafts")
	local r = if typeof(name) == "string" and rafts then rafts:FindFirstChild(name) else nil
	return if r and r:IsA("Model") then r else nil
end

-- Builder ----------------------------------------------------------------------------------------------------------

type Builder = { model: Model, cf: CFrame }

local function part(b: Builder, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = b.cf * at
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = collide == true
	p.CastShadow = size.Magnitude > 10
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = b.model
	return p
end

local function wedge(b: Builder, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, collide: boolean?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = b.cf * at
	w.Color = color
	w.Material = material
	w.Anchored = true
	w.CanCollide = collide == true
	w.CanTouch = false
	w.CanQuery = collide == true
	w.CastShadow = size.Magnitude > 10
	w.Parent = b.model
	return w
end

local function cyl(b: Builder, name: string, diameter: number, height: number, at: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	-- a flat round thing (Roblox cylinders run along X: turn it to stand up)
	local p = part(b, name, Vector3.new(height, diameter, diameter), at * CFrame.Angles(0, 0, math.rad(90)), color, material, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- One Studio AI saucer piece (Rigs.CreatureParts.Saucer) as a Part with a SpecialMesh, `k` x its generation size.
local function saucerPiece(b: Builder, name: string, k: number, at: CFrame): BasePart?
	local body = CreatureParts.Saucer
	if not body then
		return nil
	end
	for _, piece in body.Parts do
		if piece.Name == name then
			local p = part(b, "Saucer_" .. name, piece.Size * k, at, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			p.CastShadow = true
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.FileMesh
			m.MeshId = piece.Mesh
			m.TextureId = piece.Tex
			m.Scale = Vector3.one * k
			m.Parent = p
			return p
		end
	end
	return nil
end

local function smoke(at: BasePart, rate: number, big: boolean)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(80, 76, 84), Color3.fromRGB(160, 160, 170))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, if big then 4 else 2), NumberSequenceKeypoint.new(1, if big then 20 else 9) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(7, 10)
	e.Speed = NumberRange.new(6, 9)
	e.Acceleration = Vector3.new(1, 0.4, 0)
	e.SpreadAngle = Vector2.new(8, 8)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-15, 15)
	e.LightInfluence = 0.6
	e.Rate = rate
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = at
end

local function sparks(at: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparks"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(CYAN, Color3.fromRGB(200, 255, 255))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Speed = NumberRange.new(6, 12)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, -20, 0)
	e.Rate = 6
	e.Parent = at
end

local function glow(at: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = at
end

local function pin(b: Builder, raft: Model, icon: string, at: Vector3): Part
	local p = part(b, "Pin", Vector3.new(1, 1, 1), CFrame.new(at), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CastShadow = false
	p:SetAttribute("Icon", icon)
	p:SetAttribute("RaftName", raft.Name)
	CollectionService:AddTag(p, "MapPin")
	return p
end

local function prompt(parent: BasePart, action: string, hold: number): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = ""
	pr.HoldDuration = hold
	pr.MaxActivationDistance = C.PromptDistance
	pr.RequiresLineOfSight = false
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.Parent = parent
	return pr
end

-- A crate that opens once (lid flips back). Looks: "Aid" (orange, white parachute cloth), "Cooler" (red and white),
-- "Aidkit" (white with a red cross), "Locker" (blue team bag box).
local function crate(b: Builder, at: CFrame, look: string, loot: { [string]: number }): Crate
	local cm = Instance.new("Model")
	cm.Name = "Crate"
	cm:SetAttribute("Look", look)
	cm:SetAttribute("Opened", false)
	cm.Parent = b.model
	local cb: Builder = { model = cm, cf = b.cf * at }
	local body = if look == "Cooler" then Color3.fromRGB(220, 50, 50) elseif look == "Aidkit" then WHITE elseif look == "Locker" then Color3.fromRGB(40, 90, 200) else AID_ORANGE
	local top = if look == "Cooler" or look == "Aidkit" then WHITE elseif look == "Locker" then Color3.fromRGB(250, 200, 40) else Color3.fromRGB(240, 120, 20)
	local base = part(cb, "Base", Vector3.new(4, 2.4, 2.8), CFrame.new(0, 1.2, 0), body, Enum.Material.SmoothPlastic, true)
	local lid = part(cb, "Lid", Vector3.new(4.1, 0.7, 2.9), CFrame.new(0, 2.75, 0), top, Enum.Material.SmoothPlastic)
	if look == "Aidkit" then
		part(cb, "Cross", Vector3.new(1.6, 0.5, 0.1), CFrame.new(0, 1.3, -1.43), Color3.fromRGB(230, 40, 40), Enum.Material.SmoothPlastic)
		part(cb, "Cross", Vector3.new(0.5, 1.6, 0.1), CFrame.new(0, 1.3, -1.43), Color3.fromRGB(230, 40, 40), Enum.Material.SmoothPlastic)
	elseif look == "Aid" then
		part(cb, "Band", Vector3.new(0.5, 2.45, 2.85), CFrame.new(0, 1.2, 0), WHITE, Enum.Material.SmoothPlastic)
		local cloth = part(cb, "Chute", Vector3.new(3.2, 0.25, 3.4), CFrame.new(-1.6, 2.4, 0.2) * CFrame.Angles(0, 0.3, math.rad(-28)), WHITE, Enum.Material.Fabric)
		cloth.CastShadow = false
	elseif look == "Locker" then
		part(cb, "Stripe", Vector3.new(4.05, 0.4, 2.85), CFrame.new(0, 1.6, 0), Color3.fromRGB(250, 200, 40), Enum.Material.SmoothPlastic)
	end
	local pr = prompt(base, "Open", C.OpenHold)
	pr.Enabled = false
	return { model = cm, base = base, lid = lid, lidClosed = lid.CFrame, prompt = pr, loot = loot, opened = false, key = nil }
end

local function give(player: Player, raft: Model, loot: { [string]: number }, at: Vector3)
	local got: { Loot } = {}
	for item, amount in loot do
		if amount > 0 then
			local added = InventoryService.Add(player, item, amount)
			if added > 0 then
				table.insert(got, { item = item, amount = added })
			end
			if added < amount then -- no room: it lies here to pick up
				CarryService.Spawn(raft, item, amount - added, at + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)))
			end
		end
	end
	remote:FireClient(player, "Loot", got, at)
end

local function near(player: Player, at: Vector3, range: number): boolean
	local root = aliveRoot(player)
	return root ~= nil and (root.Position - at).Magnitude <= range
end

local function lidOpen(c: Crate): CFrame
	local hinge = c.lidClosed * CFrame.new(0, -0.35, 1.45) -- the back edge
	return hinge * CFrame.Angles(math.rad(110), 0, 0) * hinge:ToObjectSpace(c.lidClosed)
end

local function markOpened(c: Crate)
	c.opened = true
	c.prompt.Enabled = false
	c.model:SetAttribute("Opened", true)
end

local function openCrate(player: Player, raft: Model, c: Crate): boolean
	if c.opened or RaftService.GetPlayRaft(player) ~= raft or not near(player, c.base.Position, C.PromptDistance + 5) then
		return false
	end
	markOpened(c)
	if c.key then
		local t = taken[raft]
		if not t then
			t = {}
			taken[raft] = t
		end
		t[c.key] = true
	end
	TweenService:Create(c.lid, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = lidOpen(c) }):Play()
	give(player, raft, c.loot, c.base.Position + Vector3.new(0, 2.5, 0))
	return true
end

local function resetCrate(c: Crate)
	c.opened = false
	c.lid.CFrame = c.lidClosed
	c.model:SetAttribute("Opened", false)
end

local function note(player: Player, n: any)
	if noteRemote and typeof(n) == "table" then
		noteRemote:FireClient(player, "Note", n.Title, n.Text)
	end
end

-- 1. Fallen Light --------------------------------------------------------------------------------------------------

-- The glowing bits round a site: small cyan shards on the ground (or floating) to walk into.
local function bits(b: Builder, spots: { Vector3 }, list: { BasePart })
	for i, at in spots do
		local s = part(b, "Bit", Vector3.new(1.1, 1.6, 1.1), CFrame.new(at + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0.4, i, 0.3), CYAN, Enum.Material.Neon)
		s.CastShadow = false
		s:SetAttribute("Bit", i * 1.7)
		table.insert(list, s)
	end
end

-- Where the bits lie: n spots on a ring round `c` (local), at height `y`.
local function ringSpots(n: number, r1: number, r2: number, y: number): { Vector3 }
	local list = {}
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(r1, r2)
		table.insert(list, Vector3.new(math.cos(a) * r, y, math.sin(a) * r))
	end
	return list
end

local function crater(b: Builder, at: Vector3, d: number)
	cyl(b, "Crater", d, 0.3, CFrame.new(at), SCORCH, Enum.Material.Slate)
	for i = 0, 5 do -- the thrown-up rim
		local a = i / 6 * math.pi * 2 + 0.3
		local p = at + Vector3.new(math.cos(a) * d * 0.5, 0.4, math.sin(a) * d * 0.5)
		part(b, "Rim", Vector3.new(d * 0.42, 1.4, 2.2), CFrame.new(p) * CFrame.Angles(0, -a + math.pi / 2, math.rad(rng:NextNumber(-12, 12))), Color3.fromRGB(110, 92, 80), Enum.Material.Slate, true)
	end
end

-- The broken saucer: the hull dug in at `cf`, the dome thrown off to `domeAt`, the hatch lying open; smoke and a glow.
local function brokenSaucer(b: Builder, cf: CFrame, domeAt: CFrame, k: number)
	local hull = saucerPiece(b, "hull", k, cf)
	local rim = saucerPiece(b, "rim", k, cf * CFrame.new(0, 0.7 * k, 0) * CFrame.Angles(0.08, 0, -0.1))
	saucerPiece(b, "dome", k, domeAt)
	saucerPiece(b, "hatch", k, cf * CFrame.new(6 * k, -1 * k, 2 * k) * CFrame.Angles(0.6, 0.4, 1.2))
	local core = part(b, "Core", Vector3.one * 2.6 * k / 1.5, cf * CFrame.new(0, -0.6 * k, 0), CYAN, Enum.Material.Neon)
	core.Shape = Enum.PartType.Ball
	core.CastShadow = false
	glow(core, CYAN, 26, 2.5)
	if not hull then -- no CreatureParts saucer: a plain tilted disc
		local disc = cyl(b, "Saucer_hull", 22, 3, cf, Color3.fromRGB(170, 190, 200), Enum.Material.Metal)
		disc.CastShadow = true
	end
	if not rim then
		cyl(b, "Saucer_rim", 23, 0.6, cf * CFrame.new(0, 1, 0), CYAN, Enum.Material.Neon)
	end
	local from = part(b, "SmokeFrom", Vector3.one, cf * CFrame.new(0, 3, 0), Color3.new(), Enum.Material.SmoothPlastic)
	from.Transparency = 1
	smoke(from, 4, true)
	sparks(from)
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Color = Color3.fromRGB(80, 200, 255) -- alien fire burns blue
	fire.SecondaryColor = Color3.fromRGB(220, 255, 255)
	fire.Parent = from
end

local function clueBox(b: Builder, n: number, at: CFrame): Part
	local p: Part
	if n == 1 then -- the Deepwell sample case: yellow and black
		p = part(b, "Clue", Vector3.new(2.6, 1.4, 1.8), at * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0.5, 0.15), Color3.fromRGB(250, 200, 30), Enum.Material.SmoothPlastic, true)
		part(b, "Stripe", Vector3.new(2.65, 0.35, 1.85), at * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0.5, 0.15), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
	elseif n == 2 then -- the coast guard radio: orange with a stubby antenna
		p = part(b, "Clue", Vector3.new(1.6, 2.2, 1), at * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0.8, 0), Color3.fromRGB(255, 110, 30), Enum.Material.SmoothPlastic, true)
		part(b, "Antenna", Vector3.new(0.2, 1.6, 0.2), at * CFrame.new(0.4, 2.9, 0) * CFrame.Angles(0, 0.8, 0.2), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
	else -- the saucer's own glowing map screen, broken off
		p = part(b, "Clue", Vector3.new(4, 2.6, 0.3), at * CFrame.new(0, 1.6, 0) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(40, 210, 240), Enum.Material.Neon, true)
	end
	p:SetAttribute("Clue", n)
	local l = Instance.new("PointLight")
	l.Color = if n == 3 then CYAN else Color3.fromRGB(255, 220, 140)
	l.Range = 8
	l.Brightness = 1.5
	l.Parent = p
	return p
end

-- Builds crash site number `n` (look = ((n - 1) % 3) + 1) at `center` (sea line) for a crew raft.
local function buildSite(raft: Model, center: Vector3, n: number): (Model, { BasePart }, Part)
	local model = Instance.new("Model")
	model.Name = "CrashSite"
	local core = coreOf(raft) or center
	local toward = flat(core - center)
	local yaw = if toward.Magnitude > 1 then math.atan2(-toward.X, -toward.Z) else 0 -- -Z faces the raft
	local b: Builder = { model = model, cf = CFrame.new(center.X, SEA, center.Z) * CFrame.Angles(0, yaw, 0) }
	local list: { BasePart } = {}
	local look = ((n - 1) % 3) + 1
	local count = math.min(C.Crash.BitsMax, C.Crash.Bits + C.Crash.BitsPer * (n - 1))
	local clue: Part
	local top: number
	if look == 1 then
		-- a sandbar: a low, wide hump of sand with a scorched crater; the saucer dug in nose first
		top = 1.2
		cyl(b, "Sand", 50, 3, CFrame.new(0, top - 1.5, 0), SAND, Enum.Material.Sand, true)
		cyl(b, "Sand", 30, 3, CFrame.new(14, top - 1.1, 10), SAND, Enum.Material.Sand, true)
		cyl(b, "Wet", 54, 1, CFrame.new(0, top - 2.6, 0), Color3.fromRGB(205, 180, 125), Enum.Material.Sand)
		crater(b, Vector3.new(-2, top + 0.15, 4), 20)
		brokenSaucer(b, CFrame.new(-2, top + 1.6, 4) * CFrame.Angles(math.rad(24), 0.6, math.rad(-12)), CFrame.new(13, top + 1.6, -6) * CFrame.Angles(math.rad(170), 0, math.rad(10)), 1.5)
		part(b, "Driftwood", Vector3.new(0.9, 0.9, 9), CFrame.new(-15, top + 0.4, -10) * CFrame.Angles(0, 0.7, 0), Color3.fromRGB(150, 120, 90), Enum.Material.Wood)
		cyl(b, "Buoy", 2.4, 3, CFrame.new(19, top + 1, -14) * CFrame.Angles(0.4, 0, 0.3), Color3.fromRGB(230, 60, 40), Enum.Material.SmoothPlastic)
		clue = clueBox(b, 1, CFrame.new(5, top, -8))
		bits(b, ringSpots(count, 12, 20, top), list)
	elseif look == 2 then
		-- a drowned house roof: the saucer smashed through it; shingles float round it; a flat porch roof to stand on
		top = 1.5
		local shingle = Color3.fromRGB(150, 80, 60)
		part(b, "Porch", Vector3.new(26, 1, 12), CFrame.new(0, top - 0.5, -10), Color3.fromRGB(120, 116, 110), Enum.Material.Concrete, true)
		wedge(b, "Roof", Vector3.new(26, 8, 10), CFrame.new(0, top + 4, -1), shingle, Enum.Material.Slate, true)
		wedge(b, "Roof", Vector3.new(26, 8, 10), CFrame.new(0, top + 4, 9) * CFrame.Angles(0, math.pi, 0), shingle, Enum.Material.Slate, true)
		part(b, "Ridge", Vector3.new(26.4, 0.8, 1), CFrame.new(0, top + 8, 4), Color3.fromRGB(110, 60, 45), Enum.Material.Wood)
		part(b, "Wall", Vector3.new(25, 3, 20), CFrame.new(0, top - 1.5, 4), Color3.fromRGB(245, 225, 170), Enum.Material.SmoothPlastic, true)
		part(b, "Chimney", Vector3.new(2.6, 6, 2.6), CFrame.new(-8, top + 7, 8), Color3.fromRGB(170, 80, 60), Enum.Material.Brick, true)
		part(b, "Gutter", Vector3.new(26, 0.5, 0.6), CFrame.new(0, top + 0.1, -6.2), WHITE, Enum.Material.SmoothPlastic)
		-- the smashed hole: dark broken boards round where it went in
		part(b, "Hole", Vector3.new(9, 2.5, 7), CFrame.new(5, top + 5.2, 6) * CFrame.Angles(0.3, 0.2, 0.1), SCORCH, Enum.Material.Slate)
		for i = 1, 4 do
			local a = i * 1.6
			part(b, "Plank", Vector3.new(0.5, 0.4, 4), CFrame.new(5 + math.cos(a) * 5, top + 6.4, 6 + math.sin(a) * 4) * CFrame.Angles(0.5, a, 0.4), Color3.fromRGB(140, 100, 70), Enum.Material.Wood)
		end
		brokenSaucer(b, CFrame.new(5, top + 6.5, 6) * CFrame.Angles(math.rad(38), -0.4, math.rad(14)), CFrame.new(-6, top + 1.2, -12) * CFrame.Angles(math.rad(165), 0.5, 0), 1.35)
		for i = 1, 6 do
			local p = part(b, "Shingle", Vector3.new(2.2, 0.3, 1.4), CFrame.new(rng:NextNumber(-22, 22), SEA + 0.1, rng:NextNumber(-24, 26)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), shingle, Enum.Material.Slate)
			p:SetAttribute("Bob", i * 1.3)
		end
		clue = clueBox(b, 2, CFrame.new(8, top, -11))
		local spots = ringSpots(count, 4, 11, top) -- on the porch roof
		for i, s in spots do
			spots[i] = Vector3.new(math.clamp(s.X, -11, 11), top, -10 + math.clamp(s.Z * 0.4, -4.5, 4.5))
		end
		bits(b, spots, list)
	else
		-- a car park roof: concrete deck with parking lines, a ramp down into the water, a lamp post, a crushed car
		-- under a long skid; the saucer on its side, its map screen broken off and pointing at the rig
		top = 3
		part(b, "Deck", Vector3.new(46, 2, 40), CFrame.new(0, top - 1, 0), CONCRETE, Enum.Material.Concrete, true)
		part(b, "Stain", Vector3.new(46.2, 1.2, 40.2), CFrame.new(0, top - 2.2, 0), STAIN, Enum.Material.Concrete)
		wedge(b, "Ramp", Vector3.new(10, 5, 14), CFrame.new(-14, top - 2.5, -27), CONCRETE, Enum.Material.Concrete, true)
		for i = -2, 2 do
			part(b, "Line", Vector3.new(0.4, 0.1, 9), CFrame.new(i * 8, top + 0.05, 14), WHITE, Enum.Material.SmoothPlastic)
		end
		part(b, "Pole", Vector3.new(0.6, 12, 0.6), CFrame.new(20, top + 6, -16), METAL, Enum.Material.Metal)
		part(b, "Lamp", Vector3.new(3, 0.6, 1.2), CFrame.new(18.8, top + 12, -16), METAL, Enum.Material.Metal)
		part(b, "Skid", Vector3.new(5, 0.15, 24), CFrame.new(-4, top + 0.05, 2) * CFrame.Angles(0, 0.2, 0), SCORCH, Enum.Material.Slate)
		part(b, "Car", Vector3.new(6, 2.2, 10), CFrame.new(8, top + 1.1, 12) * CFrame.Angles(0, 0.3, math.rad(8)), Color3.fromRGB(60, 160, 220), Enum.Material.SmoothPlastic, true)
		part(b, "CarTop", Vector3.new(5, 1, 5), CFrame.new(8, top + 2.4, 12) * CFrame.Angles(0, 0.3, math.rad(16)), Color3.fromRGB(50, 140, 200), Enum.Material.SmoothPlastic)
		crater(b, Vector3.new(-6, top + 0.15, -9), 14)
		brokenSaucer(b, CFrame.new(-6, top + 6, -9) * CFrame.Angles(math.rad(70), 0.3, 0), CFrame.new(10, top + 1.4, -4) * CFrame.Angles(math.rad(175), 0, math.rad(8)), 1.4)
		clue = clueBox(b, 3, CFrame.new(4, top, -14))
		bits(b, ringSpots(count, 6, 16, top), list)
	end
	-- site 3 (the car park look): a cyan beam from the wreck pointing at Deepwell Rig 7 (where the mothership lives)
	-- and a 👽 pin there
	if look == 3 then
		local town = Places.TownOf(raft) or core
		local rig = Places.Get("DeepwellRig")
		local rigAt = flat(town) + (if rig then Places.Offset(rig.Bearing, rig.Distance) else Places.Offset(C.Crash.RigBearing, C.Crash.RigDistance * Config.MAP_SPREAD))
		local dir = flat(rigAt - center)
		if dir.Magnitude > 1 then
			local from = Vector3.new(center.X, SEA + top + 3, center.Z)
			local to = from + dir.Unit * 70 + Vector3.new(0, 22, 0)
			local beam = Instance.new("Part")
			beam.Name = "Beam"
			beam.Size = Vector3.new(0.8, 0.8, (to - from).Magnitude)
			beam.CFrame = CFrame.lookAt((from + to) / 2, to)
			beam.Material = Enum.Material.Neon
			beam.Color = CYAN
			beam.Transparency = 0.35
			beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = true, false, false, false, false
			beam:SetAttribute("Pulse", true)
			beam.Parent = model
		end
		local old = rigPins[raft]
		if old then
			old:Destroy()
		end
		local rb: Builder = { model = model, cf = CFrame.identity }
		local rp = pin(rb, raft, "👽", Vector3.new(rigAt.X, SEA + 60, rigAt.Z))
		rp.Name = "RigPin"
		rp.Parent = folder -- outlives the site
		rigPins[raft] = rp
	end
	pin(b, raft, "☄️", Vector3.new(0, top + 18, 0))
	local spot = part(b, "Center", Vector3.one, CFrame.new(0, 0, 0), Color3.new(), Enum.Material.SmoothPlastic)
	spot.Transparency = 1
	model.PrimaryPart = spot
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("Look", if look == 1 then "Sandbar" elseif look == 2 then "Roof" else "Lot")
	model:SetAttribute("Number", n)
	model:SetAttribute("OriginX", center.X)
	model:SetAttribute("OriginZ", center.Z)
	return model, list, clue
end

local function removeSite(s: Site)
	if s.gone then
		return
	end
	s.gone = true
	if sites[s.raft] == s then
		sites[s.raft] = nil
	end
	s.model:Destroy()
end

local function spawnSite(raft: Model, center: Vector3)
	if not raft.Parent then
		return
	end
	local old = sites[raft]
	if old then
		removeSite(old)
	end
	local n = (crashes[raft] or 0) + 1
	crashes[raft] = n
	local ok, model, list, clue = pcall(buildSite, raft, center, n)
	if not ok then
		warn("[AftermathService] crash site build failed:", model)
		return
	end
	model.Parent = folder
	CollectionService:AddTag(model, "CrashSite")
	local s: Site = { raft = raft, model = model, n = n, bits = list, read = false, gone = false }
	sites[raft] = s
	local pr = prompt(clue, "Look", 0)
	pr.Triggered:Connect(function(player: Player)
		if s.gone or RaftService.GetPlayRaft(player) ~= raft or not near(player, clue.Position, C.PromptDistance + 5) then
			return
		end
		local look = ((n - 1) % 3) + 1
		note(player, C.Crash.Clues[look])
		if not s.read then
			s.read = true
			if look == 3 then
				log(raft, "The saucer's map points at Deepwell Rig 7. The mothership lives there.")
			end
		end
	end)
	-- The Alien Blaster (a/guns-2; C.Crash.Blaster): a cracked glowing pod by the clue with a living blaster inside.
	-- Each crewmate without one may take one (the pod stays for the rest of the crew).
	local B = (C.Crash :: any).Blaster
	if B then
		local ground = clue.Position.Y - clue.Size.Y / 2
		local at = CFrame.new(clue.Position.X, ground, clue.Position.Z) * (clue.CFrame - clue.Position) * CFrame.new(B.Offset)
		local function podPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
			local p = Instance.new("Part")
			p.Name = name
			p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, false, false, false
			p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
			if shape then
				p.Shape = shape
			end
			p.Parent = model
			return p
		end
		local shell = podPart("BlasterPod", Vector3.new(3.4, 2.6, 3.4), at * CFrame.new(0, 1.1, 0), Color3.fromRGB(70, 80, 110), Enum.Material.Metal, Enum.PartType.Ball)
		shell.CanQuery = true
		podPart("PodGlow", Vector3.new(2.6, 2.2, 2.6), at * CFrame.new(0, 1.5, 0), Color3.fromRGB(90, 255, 170), Enum.Material.Neon, Enum.PartType.Ball).Transparency = 0.35
		local inside = podPart("PodBlaster", Vector3.new(1.0, 0.9, 1.5), at * CFrame.new(0, 2.7, 0) * CFrame.Angles(0, 0.6, 0.2), Color3.fromRGB(40, 210, 200), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(90, 255, 170)
		glow.Range = 14
		glow.Brightness = 2
		glow.Parent = inside
		local pr = prompt(shell, "Take", B.Hold)
		pr.ObjectText = "Blorp Blaster"
		pr.Triggered:Connect(function(player: Player)
			if s.gone or RaftService.GetPlayRaft(player) ~= raft or not near(player, shell.Position, C.PromptDistance + 5) then
				return
			end
			if InventoryService.Get(player, B.Item) >= 1 or not InventoryService.HasRoom(player, B.Item) then
				return
			end
			InventoryService.Add(player, B.Item, 1)
			remote:FireClient(player, "Loot", { { item = B.Item, amount = 1 } }, shell.Position)
		end)
	end
	local logs = C.Crash.Logs
	log(raft, logs[if n <= #logs then n else 1])
end

-- The beaten saucer falls burning toward `to`: a clone of it (the original goes) that the clients move.
local function fall(raft: Model, saucer: Model?, to: Vector3)
	local from: CFrame
	local look: Model
	if saucer and saucer.Parent then
		from = saucer:GetPivot()
		look = saucer:Clone()
		saucer:Destroy() -- AlienService's flight home is guarded by m.Parent; nothing else holds it
		for _, d in look:GetDescendants() do
			if d.Name == "Beam" or d:IsA("Sound") then
				d:Destroy()
			elseif d:IsA("BasePart") and d.Name == "Core" then
				d.Color = Color3.fromRGB(255, 70, 60)
			end
		end
	else
		local c = coreOf(raft) or to
		from = CFrame.new(c + Vector3.new(rng:NextNumber(-40, 40), A.Height + 30, rng:NextNumber(-40, 40)))
		look = Instance.new("Model")
		local b: Builder = { model = look, cf = from }
		saucerPiece(b, "hull", 1.45, CFrame.identity)
		saucerPiece(b, "dome", 1.45, CFrame.new(0, 2.658 * 1.45, 0))
		local core = part(b, "Core", Vector3.one * 3.4, CFrame.new(0, -2.6, 0), Color3.fromRGB(255, 70, 60), Enum.Material.Neon)
		core.Shape = Enum.PartType.Ball
		look.PrimaryPart = core
	end
	look.Name = "Falling"
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	local trail = look.PrimaryPart or look:FindFirstChildWhichIsA("BasePart")
	if trail then
		smoke(trail, 30, false)
		local fire = Instance.new("Fire")
		fire.Size = 8
		fire.Heat = 0
		fire.Color = Color3.fromRGB(255, 150, 40)
		fire.SecondaryColor = Color3.fromRGB(255, 230, 120)
		fire.Parent = trail
	end
	look:PivotTo(from)
	look:SetAttribute("RaftName", raft.Name)
	look:SetAttribute("FallTo", to + Vector3.new(0, 2, 0))
	look:SetAttribute("FallStart", workspace:GetServerTimeNow())
	look:SetAttribute("FallSeconds", C.Crash.FallSeconds)
	look.Parent = folder
	task.delay(C.Crash.FallSeconds, function()
		look:Destroy()
		for _, p in Players:GetPlayers() do
			remote:FireClient(p, "Impact", to, raft.Name)
		end
	end)
end

-- The crew beat the night's last saucer: pick its crash spot, let it fall; the site comes at dawn.
local function lastSaucer(raft: Model, saucer: Model?)
	local core = coreOf(raft)
	if not core then
		return
	end
	local ok, spot = pcall(RaiderNestService.FindOpenSea, raft, C.Crash.Size, C.Crash.MinDistance, C.Crash.MaxDistance)
	local at: Vector3 = if ok and typeof(spot) == "Vector3" then spot else core + Places.Offset(rng:NextNumber(0, 360), C.Crash.MinDistance + 60)
	at = Vector3.new(at.X, SEA, at.Z)
	pending[raft] = at
	fall(raft, saucer, at)
	if workspace:GetAttribute("IsNight") ~= true then -- (debug, or the fight ran into the morning) appear soon
		task.delay(C.Crash.FallSeconds + C.Crash.AppearDelay * 0.5, function()
			if pending[raft] == at then
				pending[raft] = nil
				spawnSite(raft, at)
			end
		end)
	end
end

local function watchSaucer(m: Instance)
	if not m:IsA("Model") or m.Name ~= "DeepLight" then
		return
	end
	m:GetAttributeChangedSignal("State"):Connect(function()
		if m:GetAttribute("State") ~= "Beaten" or m:GetAttribute("Counted") == true then
			return
		end
		m:SetAttribute("Counted", true)
		local name = m:GetAttribute("RaftName")
		if typeof(name) ~= "string" then
			return
		end
		local count = (beatenTonight[name] or 0) + 1
		beatenTonight[name] = count
		local raft = raftNamed(name)
		if raft and count == A.Trio.Count then
			task.defer(lastSaucer, raft, m) -- after AlienService.leave has finished with it
		end
	end)
end

local function pickBits()
	for raft, s in sites do
		if s.gone then
			continue
		end
		if not raft.Parent then
			removeSite(s)
			continue
		end
		if #s.bits == 0 then
			continue
		end
		for _, p in crewOf(raft) do
			local root = aliveRoot(p)
			if not root or os.clock() - (lastPick[p] or 0) < 0.15 then
				continue
			end
			for i = #s.bits, 1, -1 do
				local bit = s.bits[i]
				if (bit.Position - root.Position).Magnitude <= C.Crash.PickRange then
					table.remove(s.bits, i)
					lastPick[p] = os.clock()
					local loot = table.clone(BIT_LOOT)
					loot.Coins = (loot.Coins or 0) + rng:NextInteger(C.Crash.BitCoins[1], C.Crash.BitCoins[2])
					give(p, raft, loot, bit.Position)
					bit:Destroy()
					if #s.bits == 0 then -- every bit taken: the fire dies down
						for _, d in s.model:GetDescendants() do
							if d:IsA("Fire") then
								d.Enabled = false
							elseif d:IsA("ParticleEmitter") then
								d.Rate *= 0.3
							end
						end
					end
					break
				end
			end
		end
	end
end

-- 2 + 3. Rooms that open when a boss is beaten ---------------------------------------------------------------------

local KINDS = { Aid = "BigSal", Stadium = "Boss1" } -- room kind -> the BossId whose Beat_ opens it

-- A template room from the shared place (tag AftermathRoom, attribute Kind), if one was built: cloned and pivoted.
local function templateRoom(kind: string): Model?
	for _, inst in CollectionService:GetTagged("AftermathRoom") do
		if inst:IsA("Model") and inst:GetAttribute("Kind") == kind and not inst:IsDescendantOf(workspace) then
			return inst
		end
	end
	return nil
end

-- Code-built aid room: a cinder-block storage shed on a roof, a roll-up door with a chain, crates and Sal's map.
local function buildAidRoom(b: Builder, raft: Model, withRoof: boolean): (BasePart, { BasePart }, { Crate }, BasePart)
	local wall = Color3.fromRGB(215, 205, 185)
	if withRoof then -- no Courts model here (test place): a flat apartment roof to stand on, a ramp from the water
		part(b, "RoofDeck", Vector3.new(30, 2, 26), CFrame.new(0, -1, 2), Color3.fromRGB(150, 146, 140), Enum.Material.Concrete, true)
		part(b, "Stain", Vector3.new(30.2, 4, 26.2), CFrame.new(0, -4, 2), STAIN, Enum.Material.Concrete, true)
		wedge(b, "Ramp", Vector3.new(8, 6, 12), CFrame.new(0, -3, -16.9), Color3.fromRGB(150, 120, 90), Enum.Material.WoodPlanks, true)
	end
	part(b, "Floor", Vector3.new(14, 0.4, 11), CFrame.new(0, 0.2, 6), Color3.fromRGB(120, 120, 120), Enum.Material.Concrete, true)
	part(b, "Wall", Vector3.new(14, 8, 1), CFrame.new(0, 4, 11.5), wall, Enum.Material.Brick, true)
	part(b, "Wall", Vector3.new(1, 8, 11), CFrame.new(-7.5, 4, 6), wall, Enum.Material.Brick, true)
	part(b, "Wall", Vector3.new(1, 8, 11), CFrame.new(7.5, 4, 6), wall, Enum.Material.Brick, true)
	part(b, "Lintel", Vector3.new(16, 2, 1.2), CFrame.new(0, 7.2, 0.4), wall, Enum.Material.Brick, true)
	part(b, "Pillar", Vector3.new(2, 6.2, 1.2), CFrame.new(-7, 3.1, 0.4), wall, Enum.Material.Brick, true)
	part(b, "Pillar", Vector3.new(2, 6.2, 1.2), CFrame.new(7, 3.1, 0.4), wall, Enum.Material.Brick, true)
	part(b, "Roof", Vector3.new(16, 0.8, 13), CFrame.new(0, 8.6, 6), Color3.fromRGB(110, 110, 115), Enum.Material.Concrete, true)
	-- the aid stencil over the door: an orange square with a white cross-band (no words)
	part(b, "Sign", Vector3.new(3, 1.6, 0.2), CFrame.new(0, 7.2, -0.25), AID_ORANGE, Enum.Material.SmoothPlastic)
	part(b, "Sign", Vector3.new(0.5, 1.6, 0.25), CFrame.new(0, 7.2, -0.27), WHITE, Enum.Material.SmoothPlastic)
	local gate = part(b, "Gate", Vector3.new(12, 6.2, 0.4), CFrame.new(0, 3.1, 0), Color3.fromRGB(160, 170, 175), Enum.Material.DiamondPlate, true)
	local chain = {
		part(b, "Chain", Vector3.new(0.3, 0.3, 5), CFrame.new(0, 1.6, -0.5) * CFrame.Angles(0, math.rad(90), math.rad(25)), Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate),
		part(b, "Lock", Vector3.new(0.9, 1.1, 0.5), CFrame.new(0, 1.1, -0.6), Color3.fromRGB(230, 190, 40), Enum.Material.Metal),
	}
	local crates: { Crate } = {}
	for i, c in AID_CRATES do
		table.insert(crates, crate(b, CFrame.new((i - 2) * 4.3, 0.4, 8.6) * CFrame.Angles(0, math.rad((i - 2) * -8), 0), c.Look, c.Loot))
	end
	local board = part(b, "Board", Vector3.new(4, 3, 0.2), CFrame.new(-6.9, 4, 5) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(245, 235, 200), Enum.Material.SmoothPlastic, true)
	local boardAt = CFrame.new(-6.9, 4, 5) * CFrame.Angles(0, math.rad(-90), 0)
	for _, tilt in { 0.8, -0.8 } do -- the red X where the last crates fell
		part(b, "X", Vector3.new(0.25, 1.4, 0.05), boardAt * CFrame.new(0.9, 0.3, -0.13) * CFrame.Angles(0, 0, tilt), Color3.fromRGB(220, 40, 40), Enum.Material.SmoothPlastic)
	end
	part(b, "Arrow", Vector3.new(1.8, 0.2, 0.05), boardAt * CFrame.new(-0.6, -0.6, -0.13), Color3.fromRGB(40, 80, 200), Enum.Material.SmoothPlastic)
	local lamp = part(b, "Lamp", Vector3.new(2, 0.3, 0.6), CFrame.new(0, 8.05, 6), Color3.fromRGB(90, 90, 90), Enum.Material.SmoothPlastic)
	lamp:SetAttribute("Lamp", true)
	return gate, chain, crates, board
end

-- Code-built stadium gate: the drowned stadium's main entrance with its top rows, two floodlight towers and the EMPTY
-- scoreboard frame (Shellback wore the board as its shell). A grille gate with a chain; behind it the team room.
local function buildStadium(b: Builder): (BasePart, { BasePart }, { Crate }, BasePart)
	local blue = Color3.fromRGB(40, 110, 210)
	local seat = Color3.fromRGB(250, 250, 250)
	-- the landing in front of the gate, a ramp up from the water
	part(b, "Landing", Vector3.new(34, 2, 12), CFrame.new(0, 1, -6), CONCRETE, Enum.Material.Concrete, true)
	wedge(b, "Ramp", Vector3.new(12, 3, 10), CFrame.new(0, 0.5, -17), CONCRETE, Enum.Material.Concrete, true)
	part(b, "Stain", Vector3.new(34.2, 2, 12.2), CFrame.new(0, -1, -6), STAIN, Enum.Material.Concrete)
	-- the facade: two wall blocks either side, a lintel with the team stripe
	part(b, "Facade", Vector3.new(12, 22, 3), CFrame.new(-11, 11, 1.5), CONCRETE, Enum.Material.Concrete, true)
	part(b, "Facade", Vector3.new(12, 22, 3), CFrame.new(11, 11, 1.5), CONCRETE, Enum.Material.Concrete, true)
	part(b, "Lintel", Vector3.new(10, 12, 3), CFrame.new(0, 16, 1.5), CONCRETE, Enum.Material.Concrete, true)
	part(b, "Stripe", Vector3.new(34.2, 2.4, 3.2), CFrame.new(0, 19, 1.5), blue, Enum.Material.SmoothPlastic)
	part(b, "Stripe", Vector3.new(34.2, 0.8, 3.2), CFrame.new(0, 17.4, 1.5), Color3.fromRGB(250, 200, 40), Enum.Material.SmoothPlastic)
	part(b, "MudLine", Vector3.new(34.2, 3, 3.2), CFrame.new(0, 3.5, 1.5), STAIN, Enum.Material.Concrete, true)
	local sign = part(b, "Sign", Vector3.new(14, 3, 0.4), CFrame.new(0, 13, -0.3), Color3.fromRGB(30, 60, 140), Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.3
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.fromRGB(255, 220, 60)
	t.Text = "SUNNY BAY GULLS"
	t.Parent = gui
	gui.Parent = sign
	-- the team room behind the gate
	part(b, "Floor", Vector3.new(14, 2, 14), CFrame.new(0, 1, 10), Color3.fromRGB(150, 140, 120), Enum.Material.Concrete, true)
	part(b, "Wall", Vector3.new(1, 10, 14), CFrame.new(-7.5, 7, 10), CONCRETE, Enum.Material.Concrete, true)
	part(b, "Wall", Vector3.new(1, 10, 14), CFrame.new(7.5, 7, 10), CONCRETE, Enum.Material.Concrete, true)
	part(b, "Wall", Vector3.new(16, 10, 1), CFrame.new(0, 7, 17.5), blue, Enum.Material.SmoothPlastic, true)
	part(b, "Ceiling", Vector3.new(16, 1, 15), CFrame.new(0, 12.5, 10), CONCRETE, Enum.Material.Concrete, true)
	local lamp = part(b, "Lamp", Vector3.new(6, 0.3, 0.8), CFrame.new(0, 11.85, 10), Color3.fromRGB(90, 90, 90), Enum.Material.SmoothPlastic)
	lamp:SetAttribute("Lamp", true)
	-- the stands above and behind: three rows of seats, two floodlight towers, the empty scoreboard frame
	for i = 0, 2 do
		local y, z = 23 + i * 3, 6 + i * 4
		part(b, "Row", Vector3.new(60 - i * 2, 3, 4), CFrame.new(0, y, z), CONCRETE, Enum.Material.Concrete)
		part(b, "Seats", Vector3.new(58 - i * 2, 0.8, 1.6), CFrame.new(0, y + 1.9, z + 0.6), if i % 2 == 0 then seat else blue, Enum.Material.SmoothPlastic)
	end
	for _, x in { -34, 34 } do
		part(b, "Tower", Vector3.new(1.4, 40, 1.4), CFrame.new(x, 20, 12), METAL, Enum.Material.Metal)
		local head = part(b, "Flood", Vector3.new(7, 4, 1), CFrame.new(x, 41, 11) * CFrame.Angles(math.rad(-15), 0, 0), Color3.fromRGB(235, 235, 225), Enum.Material.SmoothPlastic)
		head:SetAttribute("Lamp", true)
	end
	for _, s in {
		{ Vector3.new(30, 1.6, 1.6), Vector3.new(0, 48, 26) },
		{ Vector3.new(30, 1.6, 1.6), Vector3.new(0, 34, 26) },
		{ Vector3.new(1.6, 16, 1.6), Vector3.new(-14.2, 41, 26) },
		{ Vector3.new(1.6, 16, 1.6), Vector3.new(14.2, 41, 26) },
	} do
		part(b, "BoardFrame", s[1], CFrame.new(s[2]), Color3.fromRGB(230, 90, 50), Enum.Material.Metal)
	end
	part(b, "BoardPost", Vector3.new(1.6, 20, 1.6), CFrame.new(-8, 24, 26), METAL, Enum.Material.Metal)
	part(b, "BoardPost", Vector3.new(1.6, 20, 1.6), CFrame.new(8, 24, 26), METAL, Enum.Material.Metal)
	-- the grille gate and its chain
	local gate = part(b, "Gate", Vector3.new(10, 8, 0.4), CFrame.new(0, 6, 0), Color3.fromRGB(150, 160, 170), Enum.Material.DiamondPlate, true)
	gate.Transparency = 0.15
	local chain = {
		part(b, "Chain", Vector3.new(0.3, 0.3, 6), CFrame.new(0, 4.4, -0.5) * CFrame.Angles(0, math.rad(90), math.rad(-20)), Color3.fromRGB(90, 90, 95), Enum.Material.DiamondPlate),
		part(b, "Lock", Vector3.new(1, 1.2, 0.5), CFrame.new(0, 3.8, -0.6), Color3.fromRGB(230, 190, 40), Enum.Material.Metal),
	}
	local crates: { Crate } = {}
	for i, c in STADIUM_CRATES do
		table.insert(crates, crate(b, CFrame.new((i - 2) * 4.5, 2, 14.5), c.Look, c.Loot))
	end
	local board = part(b, "Board", Vector3.new(0.2, 3, 4.5), CFrame.new(-6.9, 6, 8), WHITE, Enum.Material.SmoothPlastic, true)
	return gate, chain, crates, board
end

-- Where a room goes for a raft, and which way it faces (-Z = toward the raft). Nil if the raft has no spot yet.
local function roomSpot(raft: Model, kind: string): (CFrame?, boolean)
	local core = coreOf(raft)
	local town = Places.TownOf(raft)
	if not core or not town then
		return nil, false
	end
	if kind == "Aid" then
		local e = Places.Get(C.Aid.Place)
		if not e then
			return nil, false
		end
		local centre = town + Places.Offset(e.Bearing, e.Distance)
		local toward = flat(core - centre)
		toward = if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis
		-- Sal's dry roof (HoodBossService/SalLair): the shed sits on the lower roof of the next block over, beside his
		-- lair, facing the raft like his deck (the old AidRoom mark is under the sea line since the place sinks 15).
		local lairs = workspace:FindFirstChild("SalLairs")
		local lair = lairs and lairs:FindFirstChild(raft.Name)
		local home = lair and lair:GetAttribute("Home")
		local nx = C.Aid.NextToLair
		if typeof(home) == "CFrame" and nx then
			local at = home * CFrame.new(nx.X, 0, nx.Z)
			return CFrame.new(at.X, SEA + 2, at.Z) * home.Rotation, true
		end
		local mark = Places.PointOf(e, "AidRoom")
		if mark then
			local at = centre + mark.Position
			return CFrame.lookAt(at, at + toward), false
		end
		-- no AidRoom mark: the shed on its own little roof just outside the Courts, on the raft side. (Not on Sal's
		-- roof: a walled shed there would block walking round him in his fight and could hang off the roof edge.)
		-- No Courts model at all (test place): Radius is 0 and the roof sits by the place's centre.
		local r = 0
		local okR, got = pcall(Places.Radius, e)
		if okR and typeof(got) == "number" and got > 0 then
			r = got + 24 -- the roof reaches 15 studs back toward the Courts
		end
		local at = Vector3.new(centre.X, SEA + 2, centre.Z) + toward * math.max(20, r)
		return CFrame.lookAt(at, at + toward), true
	end
	local at = town + Places.Offset(C.Stadium.Bearing, C.Stadium.Distance * Config.MAP_SPREAD)
	at = Vector3.new(at.X, SEA, at.Z)
	local toward = flat(town - at)
	return CFrame.lookAt(at, at + (if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis)), false
end

local function lampsOn(room: Room, on: boolean)
	for _, d in room.model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Lamp") == true then
			d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			d.Color = if on then Color3.fromRGB(255, 240, 200) else Color3.fromRGB(90, 90, 90)
			local l = d:FindFirstChildOfClass("PointLight")
			if on and not l then
				glow(d, Color3.fromRGB(255, 230, 180), 18, 1.6)
			elseif l then
				l.Enabled = on
			end
		end
	end
end

local function refreshPrompts(room: Room)
	local left = 0
	for _, c in room.crates do
		c.prompt.Enabled = room.open and not c.opened
		if not c.opened then
			left += 1
		end
	end
	room.model:SetAttribute("Open", room.open)
	-- a 🎁 pin (map + floating badge) while the open room still has crates in it
	local want = room.open and left > 0
	if want and not room.pin then
		room.pin = pin({ model = room.model, cf = CFrame.identity }, room.raft, "🎁", room.at + Vector3.new(0, 22, 0))
	elseif not want and room.pin then
		room.pin:Destroy()
		room.pin = nil
	end
end

local function removeDrop(raft: Model)
	local d = drops[raft]
	if d then
		drops[raft] = nil
		d.model:Destroy()
	end
end

-- The last aid crate, floating on its pallet with a parachute by the Causeway (where Sal's map's red X is).
local function spawnDrop(raft: Model)
	removeDrop(raft)
	local town = Places.TownOf(raft)
	local core = coreOf(raft)
	local e = Places.Get(C.Aid.NextPlace)
	if not town or not core or not e then
		return
	end
	local centre = town + Places.Offset(e.Bearing, e.Distance)
	local r = 40
	local okR, got = pcall(Places.Radius, e)
	if okR and typeof(got) == "number" and got > 0 then
		r = got
	end
	local toward = flat(core - centre)
	toward = if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis
	local at = Vector3.new(centre.X, SEA, centre.Z) + toward * (r + 10)
	local model = Instance.new("Model")
	model.Name = "AidDrop"
	local b: Builder = { model = model, cf = CFrame.lookAt(at, at + toward) }
	local pallet = part(b, "Pallet", Vector3.new(7, 1, 7), CFrame.new(0, 0.2, 0), Color3.fromRGB(180, 140, 90), Enum.Material.WoodPlanks, true)
	part(b, "Chute", Vector3.new(9, 0.3, 7), CFrame.new(3.5, 0.5, 2) * CFrame.Angles(0, 0.5, math.rad(-8)), WHITE, Enum.Material.Fabric)
	local c = crate(b, CFrame.new(0, 0.7, 0), "Aid", AID_NEXT)
	c.key = "Drop"
	pin(b, raft, "📦", Vector3.new(0, 16, 0))
	model.PrimaryPart = pallet
	model:SetAttribute("RaftName", raft.Name)
	model.Parent = folder
	local d: Drop = { raft = raft, model = model, crate = c }
	drops[raft] = d
	c.prompt.Enabled = true
	c.prompt.Triggered:Connect(function(player: Player)
		if openCrate(player, raft, c) then
			task.delay(4, function()
				if drops[raft] == d then
					removeDrop(raft)
				end
			end)
		end
	end)
end

local function setOpen(room: Room, open: boolean, announce: boolean)
	if room.open == open then
		return
	end
	room.open = open
	local gate = room.gate
	if gate then
		-- it rolls up into a coil at the top of the doorway
		local h = room.gateSize.Y
		local to = if open then room.gateClosed * CFrame.new(0, (h - 1) / 2, 0) else room.gateClosed
		local size = if open then Vector3.new(room.gateSize.X, 1, room.gateSize.Z + 0.6) else room.gateSize
		if announce then
			TweenService:Create(gate, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = to, Size = size }):Play()
		else
			gate.CFrame = to
			gate.Size = size
		end
		gate.CanCollide = not open
	end
	for _, c in room.chain do
		c.Transparency = if open then 1 else 0
	end
	lampsOn(room, open)
	if not open then
		for _, c in room.crates do
			resetCrate(c)
		end
		local t = taken[room.raft]
		if t then
			for key in t do
				if string.sub(key, 1, #room.kind) == room.kind or (room.kind == "Aid" and key == "Drop") then
					t[key] = nil
				end
			end
		end
	end
	refreshPrompts(room)
	if open and announce then
		for _, p in crewOf(room.raft) do
			remote:FireClient(p, "Opened", room.kind, room.at)
		end
		log(room.raft, if room.kind == "Aid" then C.Aid.Log else C.Stadium.Log)
	end
	if room.kind == "Aid" then
		if open then
			local t = taken[room.raft]
			if not drops[room.raft] and not (t and t.Drop) then
				spawnDrop(room.raft)
			end
		else
			removeDrop(room.raft)
		end
	end
end

local function removeRooms(raft: Model)
	local list = rooms[raft]
	if list then
		for _, room in list do
			room.model:Destroy()
		end
		rooms[raft] = nil
	end
end

local function buildRoom(raft: Model, kind: string): Room?
	local cf, withRoof = roomSpot(raft, kind)
	if not cf then
		return nil
	end
	local model: Model
	local gate: BasePart? = nil
	local chain: { BasePart } = {}
	local crates: { Crate } = {}
	local board: BasePart? = nil
	local t = templateRoom(kind)
	if t then
		model = t:Clone()
		model:PivotTo(cf)
		local g = model:FindFirstChild("Gate", true)
		gate = if g and g:IsA("BasePart") then g else nil
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Chain" then
				table.insert(chain, d)
			elseif d:IsA("BasePart") and d.Name == "Board" then
				board = d
			end
		end
		local spots = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and CollectionService:HasTag(d, "RewardSpot") then
				table.insert(spots, d)
			end
		end
		table.sort(spots, function(x, y)
			return ((x:GetAttribute("Index") :: number?) or 0) < ((y:GetAttribute("Index") :: number?) or 0)
		end)
		local list = if kind == "Aid" then AID_CRATES else STADIUM_CRATES
		local b: Builder = { model = model, cf = CFrame.identity }
		for i, c in list do
			local s = spots[i]
			if s then
				table.insert(crates, crate(b, CFrame.new(s.Position + Vector3.new(0, s.Size.Y / 2, 0)) * s.CFrame.Rotation, c.Look, c.Loot))
			end
		end
	else
		model = Instance.new("Model")
		local b: Builder = { model = model, cf = cf }
		if kind == "Aid" then
			gate, chain, crates, board = buildAidRoom(b, raft, withRoof)
		else
			gate, chain, crates, board = buildStadium(b)
		end
		local spot = part(b, "Anchor", Vector3.one, CFrame.identity, Color3.new(), Enum.Material.SmoothPlastic)
		spot.Transparency = 1
		model.PrimaryPart = spot
	end
	model.Name = if kind == "Aid" then "AidRoom" else "StadiumGate"
	model:SetAttribute("RaftName", raft.Name)
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Open", false)
	model.Parent = folder
	CollectionService:AddTag(model, "AftermathRoom")
	local room: Room = {
		raft = raft,
		kind = kind,
		model = model,
		gate = gate,
		gateClosed = if gate then gate.CFrame else CFrame.identity,
		gateSize = if gate then gate.Size else Vector3.one,
		chain = chain,
		crates = crates,
		board = board,
		open = false,
		at = (cf * CFrame.new(0, 3, 4)).Position,
		pin = nil,
	}
	lampsOn(room, false)
	local done = taken[raft]
	for i, c in crates do
		c.key = kind .. i
		if done and done[kind .. i] then -- opened earlier this run (the room was built again): stays empty
			markOpened(c)
			c.lid.CFrame = lidOpen(c)
		end
	end
	for _, c in crates do
		c.prompt.Triggered:Connect(function(player: Player)
			if room.open and openCrate(player, raft, c) then
				refreshPrompts(room)
			end
		end)
	end
	if board then
		local pr = prompt(board, "Look", 0)
		pr.Enabled = true
		pr.Triggered:Connect(function(player: Player)
			if RaftService.GetPlayRaft(player) == raft and room.open and near(player, (board :: BasePart).Position, C.PromptDistance + 5) then
				note(player, if kind == "Aid" then C.Aid.Note else C.Stadium.Note)
			end
		end)
		-- the board is read only inside, once the room is open (the client hides it while shut)
		pr:SetAttribute("NeedsOpen", true)
	end
	return room
end

local function ensureRooms(raft: Model)
	if not raft.Parent or not outAtSea(raft) then
		return
	end
	local list = rooms[raft]
	if not list then
		list = {}
		rooms[raft] = list
	end
	for kind, bossId in KINDS do
		if not list[kind] then
			local ok, room = pcall(buildRoom, raft, kind)
			if ok and room then
				list[kind] = room
				setOpen(room, raft:GetAttribute("Beat_" .. bossId) == true, false)
			elseif not ok then
				warn("[AftermathService] room build failed:", kind, room)
			end
		end
	end
end

local function rebuildRooms(raft: Model)
	removeRooms(raft)
	removeDrop(raft)
	ensureRooms(raft)
end

local function watchRaft(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local raft: Model = inst
	task.defer(ensureRooms, raft)
	local moving = false
	local function moved()
		if moving then
			return
		end
		moving = true
		task.delay(1, function() -- TownX/TownZ/OriginX/OriginZ change together
			moving = false
			if raft.Parent then
				rebuildRooms(raft)
			end
		end)
	end
	for _, a in { "TownX", "TownZ", "OriginX", "OriginZ" } do
		raft:GetAttributeChangedSignal(a):Connect(moved)
	end
	for kind, bossId in KINDS do
		raft:GetAttributeChangedSignal("Beat_" .. bossId):Connect(function()
			ensureRooms(raft)
			local room = rooms[raft] and rooms[raft][kind]
			if room then
				setOpen(room, raft:GetAttribute("Beat_" .. bossId) == true, true)
			end
		end)
	end
end

-- Setup ------------------------------------------------------------------------------------------------------------

function AftermathService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Aftermath"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Aftermath"
	remote.Parent = remotes
end

function AftermathService.Start()
	if not C.Enabled then
		return
	end
	task.spawn(function()
		local r = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Explore", 30)
		noteRemote = if r and r:IsA("RemoteEvent") then r else nil
	end)

	-- Fallen Light: count the saucers each crew beats tonight (AlienService puts them in workspace.Aliens)
	task.spawn(function()
		local aliens = workspace:WaitForChild("Aliens", 60)
		if not aliens then
			return
		end
		for _, m in aliens:GetChildren() do
			watchSaucer(m)
		end
		aliens.ChildAdded:Connect(watchSaucer)
	end)
	workspace:GetAttributeChangedSignal("IsNight"):Connect(function()
		if workspace:GetAttribute("IsNight") == true then
			table.clear(beatenTonight)
			return
		end
		-- dawn: every saucer that fell tonight leaves its crash site
		local list = {}
		for raft, at in pending do
			table.insert(list, { raft = raft, at = at })
		end
		table.clear(pending)
		task.delay(C.Crash.AppearDelay, function()
			for _, x in list do
				spawnSite(x.raft, x.at)
			end
		end)
	end)

	-- rooms for every crew raft out at sea; built again when its town moves
	local rafts = workspace:WaitForChild("Rafts")
	for _, r in rafts:GetChildren() do
		watchRaft(r)
	end
	rafts.ChildAdded:Connect(watchRaft)
	rafts.ChildRemoved:Connect(function(r)
		if r:IsA("Model") then
			removeRooms(r)
			removeDrop(r)
			local s = sites[r]
			if s then
				removeSite(s)
			end
			local rp = rigPins[r]
			if rp then
				rp:Destroy()
				rigPins[r] = nil
			end
			crashes[r] = nil
			pending[r] = nil
			taken[r] = nil
		end
	end)
	-- a crew that sails out of the Dock gets its rooms
	local function watchPlayer(p: Player)
		p:GetAttributeChangedSignal("InLobby"):Connect(function()
			if p:GetAttribute("InLobby") ~= true then
				local raft = RaftService.GetPlayRaft(p)
				if raft then
					task.defer(ensureRooms, raft)
				end
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(p)
		lastPick[p] = nil
	end)

	-- walk-into pickup of glowing bits (4 times a second)
	-- and every 5 s: rooms for crews that came out to sea (no InLobby change in a place without the Dock)
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(0.25)
			pickBits()
			tick += 1
			if tick % 20 == 0 then
				for _, r in rafts:GetChildren() do
					if r:IsA("Model") then
						ensureRooms(r) -- only builds what is missing
					end
				end
			end
		end
	end)

	-- Studio-only test hook: ServerStorage.AftermathDebug:Invoke("Crash" | "Fall" | "Sal" | "Stadium" | "Reset")
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "AftermathDebug"
		hook.OnInvoke = function(command: string): any
			local seen: { [Model]: boolean } = {}
			local n = 0
			for _, p in Players:GetPlayers() do
				local raft = RaftService.GetPlayRaft(p)
				if raft and not seen[raft] then
					seen[raft] = true
					n += 1
					if command == "Crash" then
						local core = coreOf(raft)
						local ok, spot = pcall(RaiderNestService.FindOpenSea, raft, C.Crash.Size, C.Crash.MinDistance, C.Crash.MaxDistance)
						local at = if ok and typeof(spot) == "Vector3" then spot elseif core then core + Places.Offset(0, 220) else nil
						if at then
							spawnSite(raft, Vector3.new(at.X, SEA, at.Z))
						end
					elseif command == "Fall" then
						lastSaucer(raft, nil)
					elseif command == "Sal" then
						raft:SetAttribute("Beat_BigSal", true)
					elseif command == "Stadium" then
						raft:SetAttribute("Beat_Boss1", true)
					elseif command == "Reset" then
						raft:SetAttribute("Beat_BigSal", nil)
						raft:SetAttribute("Beat_Boss1", nil)
					end
				end
			end
			return n
		end
		hook.Parent = ServerStorage
	end
end

return AftermathService
