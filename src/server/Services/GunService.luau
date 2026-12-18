--!strict
-- Shooters (A-AI 2026-12-12, brother A: "Send all five"; Config.GUNS). Harpoon Gun, Nail Gun, Flare Gun, Water Cannon,
-- Pipe Blaster. The client (Gun.client) aims and asks; this server decides every shot:
--   owns it (Item_<Name>), holds it ("Hold"), alive (CanAct), its cooldown, under water only the harpoon, Scrap from the
--   bag (one Scrap every ShotsPerScrap shots), then its OWN ray from your head toward your aim, out to the gun's Range,
--   through characters: the first thing it meets is what you hit (line of sight).
-- What the ray hit is handed to the enemy service that owns it (ShotNow.Register: mimics, mutants, iguanas, wild dogs,
-- Glowjaw, the bosses' open weak spots, Big Sal's valve, Big Lid's keyhole, Neon's top; the harpoon also pulls floating
-- debris in), which lands it like a swing: damage = the gun's Power (no combos; weak spots x WEAK_SPOTS.Multiplier),
-- hit marker at the real hit point, push = the gun's Push, a mimic knocked off the raft by a KnockOff gun.
-- Flare Gun: a flare burns where the shot ends (workspace.Flares, attribute Raft): light for the raft (Light.luau) and
-- Glowjaw dives away (NightHunterService). Harpoon into the sea: now and then a fish (GUNS.FishChance).
--
-- Remotes.Gun:
--   client -> server: ("Hold", name: string?) show that gun in your hand / put it away; ("Shoot", name, aim: Vector3)
--   server -> all:    ("Shot", shooter: Player, name, from: Vector3, to: Vector3, what: "hit" | "thing" | "miss",
--                      reel: harpoon only, nil | "Loot" (pulled in) | "Fish" | "Enemy" (held a moment) | "Zip" (pulls you))
--   server -> you:    ("Empty") no Scrap: the click and the Scrap icon (Gun.client); ("Hot") the Alien Blaster is too hot
-- a/guns-2: Pump Shotgun (Pellets rays in a SpreadDegrees cone; each target hit once; "Shot" carries the pellet ends as
-- an 8th value), Scoped Rifle (zoom is the client's), Alien Blaster (NoAmmo: heat instead of Scrap, Config.GUNS.Overheat;
-- player attributes BlasterHeat 0..1, BlasterHot true while too hot, BlasterShotAt = server time of the last shot:
-- AlienBlasterFace.client draws its faces from them).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CanAct = require(Shared:WaitForChild("CanAct"))
local GunLook = require(Shared:WaitForChild("GunLook"))
local HeldItem = require(Shared:WaitForChild("HeldItem"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))
local HeldPbr = require(script.Parent.Parent:WaitForChild("HeldPbr"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local G = Config.GUNS
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET

local GunService = {}

local GUNS: { [string]: any } = {}
for _, g in G.List do
	GUNS[g.Name] = g
end

local remote: RemoteEvent
local flares: Folder
local held: { [Player]: string } = {}
local lastShot: { [Player]: { [string]: number } } = {}
local shotsLeft: { [Player]: { [string]: number } } = {} -- shots paid for by the last Scrap
local lastFish: { [Player]: number } = {}
local flareOf: { [Player]: BasePart } = {}
local heat: { [Player]: number } = {} -- Alien Blaster shots of heat
local hotUntil: { [Player]: number } = {}
local lastGlob: { [Player]: number } = {}
local lastHold: { [Player]: number } = {}
local OH = G.Overheat

local function isFiniteVec3(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6
end

local function owns(player: Player, name: string): boolean
	local v = player:GetAttribute("Item_" .. name)
	return typeof(v) == "number" and v >= 1
end

-- The gun in your hand (or none): built from GunLook, welded to the fist, named "HeldTool" like the axe and the net
-- (one thing in your hand at a time; GearService.ShowInHand clears whatever was there).
-- Uploaded mesh looks (GUNS entry Model = FBX asset, Texture): loaded once, cloned onto the part-built gun; the body
-- parts go invisible, the Bolt* parts and the Muzzle stay as they are. Load fails -> the parts look stays.
local meshCache: { [string]: MeshPart | false } = {}
local loadMesh: (def: any) -> MeshPart?
local function meshOf(name: string): MeshPart?
	local cached = meshCache[name]
	if cached ~= nil then
		return if cached then cached else nil
	end
	meshCache[name] = false
	local pbr = HeldPbr.Mesh(name) -- the baked PBR look first (Config.HELD_PBR: Harpoon, Nail Gun)
	if pbr then
		meshCache[name] = pbr
		return pbr
	end
	local mp = loadMesh(GUNS[name])
	if mp then
		meshCache[name] = mp
	end
	return mp
end

-- Loads one uploaded FBX (def.Model) with its look (def.Texture, + NormalMap / RoughMap = a SurfaceAppearance). Nil on fail.
loadMesh = function(def: any): MeshPart?
	if not def or typeof(def.Model) ~= "number" then
		return nil
	end
	local ok, mp = pcall(function(): MeshPart?
		local holder = game:GetService("InsertService"):LoadAsset(def.Model)
		local found = holder:FindFirstChildWhichIsA("MeshPart", true)
		if found then
			found.Parent = nil
		end
		holder:Destroy()
		return found
	end)
	if not ok or not mp then
		return nil
	end
	if typeof(def.Texture) == "string" then
		mp.TextureID = def.Texture
		if typeof(def.NormalMap) == "string" then -- guns2: baked colour + normal + roughness (a/guns-2)
			-- Scripts may not set SurfaceAppearance maps at runtime: clone the Rojo-built Shared.Looks.GunTex<colourId>
			-- (python tools/gunlooks-wire.py). Missing = the plain TextureID look.
			local looks = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):FindFirstChild("Looks")
			local sa = looks and looks:FindFirstChild("GunTex" .. (string.match(def.Texture, "%d+$") or ""))
			if sa and sa:IsA("SurfaceAppearance") then
				sa:Clone().Parent = mp
			end
		end
	end
	return mp
end

-- The Blorp Blaster's 5 mood heads + 2 eyeballs (Config GUNS AlienBlaster Heads / Eye), loaded once.
local blasterParts: { heads: { [string]: MeshPart }, eye: MeshPart? }? = nil
local function blasterLook(def: any): { heads: { [string]: MeshPart }, eye: MeshPart? }
	if blasterParts then
		return blasterParts
	end
	local got = { heads = {}, eye = nil :: MeshPart? }
	blasterParts = got
	for mood, h in def.Heads do
		got.heads[mood] = loadMesh(h)
	end
	got.eye = loadMesh(def.Eye)
	return got
end

local function weldOn(look: BasePart, m: BasePart, at: CFrame, name: string): Weld
	m.Anchored, m.Massless = false, true
	m.CanCollide, m.CanTouch, m.CanQuery, m.CastShadow = false, false, false, false
	m.CFrame = look.CFrame * at
	local w = Instance.new("Weld")
	w.Name = name
	w.Part0, w.Part1 = look, m
	w.C0 = at
	w.Parent = m
	m.Parent = look
	return w
end

-- Heads named Head_<Mood> (only Idle shows; AlienBlasterFace swaps them), eyeballs Eye1 / Eye2 with an "EyeWeld"
-- the client moves to each mood's sockets and turns to look around.
local function dressBlasterHeads(look: BasePart, def: any)
	local parts = blasterLook(def)
	local idle = def.Heads.Idle
	if not parts.heads.Idle then
		return
	end
	for mood, mp in parts.heads do
		local m = mp:Clone()
		m.Name = "Head_" .. mood
		m.Transparency = if mood == "Idle" then 0 else 1
		m.Material = Enum.Material.SmoothPlastic
		m.Reflectance = 0.04
		m.Color = Color3.fromRGB(24, 150, 152)
		local sa = m:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			pcall(function()
				(sa :: any).Color = Color3.fromRGB(108, 175, 175)
			end)
		end
		m:SetAttribute("KeepOnMesh", true)
		local scale = def.AppearanceScale or 1
		m.Size *= scale
		weldOn(look, m, CFrame.new(def.Heads[mood].At * scale), "Weld")
	end
	if parts.eye and idle.Eyes then
		for i, e in idle.Eyes do
			local m = parts.eye:Clone()
			m.Name = "Eye" .. i
			local scale = def.AppearanceScale or 1
			m.Size = Vector3.one * (e[2] * 2 * scale)
			m:SetAttribute("KeepOnMesh", true)
			weldOn(look, m, CFrame.new(e[1] * scale), "EyeWeld")
		end
	end
	local face = look:FindFirstChild("Face") -- the old drawn face stays hidden under the sculpted head
	if face and face:IsA("BasePart") then
		face.Transparency = 1
	end
end

local function dressMesh(look: BasePart, name: string)
	local mp = meshOf(name)
	if not mp then
		return
	end
	local m = mp:Clone()
	m.Name = "GunMesh"
	m.Anchored, m.Massless = false, true
	m.CanCollide, m.CanTouch, m.CanQuery, m.CastShadow = false, false, false, false
	if name == "AlienBlaster" then
		m.Material = Enum.Material.SmoothPlastic
		m.Reflectance = 0.04
		m.Color = Color3.fromRGB(172, 146, 168)
		local sa = m:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			pcall(function()
				(sa :: any).Color = Color3.fromRGB(175, 148, 170)
			end)
		end
	end
	m.CFrame = look.CFrame
	local w = Instance.new("Weld") -- identity offset: the FBX grip sits at its origin
	w.Part0, w.Part1 = look, m
	local def = GUNS[name]
	if def and typeof(def.AppearanceScale) == "number" then
		m.Size *= def.AppearanceScale
	end
	if HeldPbr.Has(name) then -- heldpbr.json centre: the FBX grip sits at its origin
		w.C0 = CFrame.new(HeldPbr.Offset(name))
	elseif def and typeof(def.MeshOffset) == "Vector3" then -- Roblox centres an imported mesh: put its box centre back (guns2.json centre)
		w.C0 = CFrame.new(def.MeshOffset * (def.AppearanceScale or 1))
	end
	w.Parent = m
	m.Parent = look
	look.Transparency = 1
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") and d ~= m and string.sub(d.Name, 1, 4) ~= "Bolt" and d:GetAttribute("KeepOnMesh") ~= true then
			d.Transparency = 1
		end
	end
	if def and typeof(def.Heads) == "table" then
		dressBlasterHeads(look, def)
	end
end

local function showInHand(player: Player, name: string?)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HeldTool")
	if name == nil then
		if old and old:GetAttribute("Tool") == "Gun" then
			old:Destroy()
		end
		return
	end
	if old and old:GetAttribute("Tool") == "Gun" and old:GetAttribute("Gun") == name then
		return
	end
	GearService.ShowInHand(player, nil) -- the axe / net away
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local look = GunLook.Build(name)
	dressMesh(look, name)
	-- dressMesh can yield via InsertService:LoadAsset on first equip; verify player still wants this gun
	if player.Character ~= char or held[player] ~= name then
		look:Destroy()
		return
	end
	look:SetAttribute("Tool", "Gun")
	look:SetAttribute("Gun", name)
	-- In the fist, pointing forward when the arm is raised (Gun.client plays the hold pose: arm out front); long guns
	-- get the left hand under the barrel (Config.HELD_ITEMS OffHand, an IKControl on the left arm).
	local muzzle = look:FindFirstChild("Muzzle") :: Attachment?
	local frac = HeldItem.Grip(name).OffHand
	local def = G.List[name]
	-- the left hand under the forend (Config OffHandAt, from the Blender "OffHand" empty), else a share of the barrel
	local at = if def and typeof(def.OffHandAt) == "Vector3" then CFrame.new(def.OffHandAt)
		elseif muzzle and frac then CFrame.new(muzzle.Position.X, muzzle.Position.Y - 0.25, muzzle.Position.Z * frac)
		else nil
	-- the right fist wraps the grip right behind the trigger guard (Config HandAt, from the Blender "Grip" empty)
	local handAt = if def and typeof(def.HandAt) == "Vector3" then def.HandAt else nil
	local tool = look
	-- If another tool replaced HeldTool (or it was cleared), reset held[player] cleanly on removal
	tool.AncestryChanged:Connect(function(_, newParent)
		if newParent == nil and held[player] == name then
			held[player] = nil
		end
	end)
	HeldItem.Attach(char, look, name, { Grip = 0, OffHandAt = at, HandAt = handAt })
end

-- A harpooned enemy is held on the line for a moment (G.Harpoon.HoldSeconds): it stops walking, then goes on.
local holding: { [Humanoid]: boolean } = {}
local function holdEnemy(target: Instance)
	local model = if target:IsA("Model") then target else target:FindFirstAncestorWhichIsA("Model")
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	if not hum or holding[hum] or Players:GetPlayerFromCharacter(model) then
		return
	end
	holding[hum] = true
	local speed = hum.WalkSpeed
	hum.WalkSpeed = 0
	task.delay(G.Harpoon.HoldSeconds, function()
		holding[hum] = nil
		if hum.Parent and hum.WalkSpeed == 0 then
			hum.WalkSpeed = speed
		end
	end)
end

-- Takes the Scrap for this shot when it is due. false = no Scrap.
local function pay(player: Player, gun: any): boolean
	if player:GetAttribute("OwnerInfiniteAmmo") == true then
		return true
	end
	local left = shotsLeft[player] or {}
	shotsLeft[player] = left
	if (left[gun.Name] or 0) <= 0 then
		if not InventoryService.Remove(player, "Scrap", 1) then
			return false
		end
		left[gun.Name] = gun.ShotsPerScrap
	end
	left[gun.Name] -= 1
	return true
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- The server's own ray: the first real thing between `from` and `to` (see-through, unowned parts are passed through).
local function cast(from: Vector3, to: Vector3): RaycastResult?
	local skip: { Instance } = { flares }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local origin = from
	for _ = 1, 5 do
		rayParams.FilterDescendantsInstances = skip
		local dir = to - origin
		if dir.Magnitude < 0.05 then
			return nil
		end
		local hit = workspace:Raycast(origin, dir, rayParams)
		if not hit then
			return nil
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") and inst.Transparency >= 0.98 and not ShotNow.Find(inst) then
			table.insert(skip, inst) -- an invisible zone / trigger box: fly on through
			origin = hit.Position
		else
			return hit
		end
	end
	return nil
end

-- An open boss weak spot right next to where the shot ended (the boss's body around it took the ray).
local function nearWeakSpot(at: Vector3): BasePart?
	for _, p in CollectionService:GetTagged("BossWeakSpot") do
		if p:IsA("BasePart") and p:GetAttribute("Open") == true and (p.Position - at).Magnitude <= math.max(3, p.Size.Magnitude / 2 + 1.5) then
			return p
		end
	end
	return nil
end

local function makeFlare(player: Player, at: Vector3)
	local old = flareOf[player]
	if old then
		old:Destroy()
	end
	local raft = RaftService.GetPlayRaft(player)
	local f = Instance.new("Part")
	f.Name = "Flare"
	f.Shape = Enum.PartType.Ball
	f.Size = Vector3.new(1.6, 1.6, 1.6)
	f.Material = Enum.Material.Neon
	f.Color = Color3.fromRGB(255, 70, 50)
	f.Anchored, f.CanCollide, f.CanTouch, f.CanQuery = true, false, false, false
	f.CastShadow = false
	f.Position = Vector3.new(at.X, math.max(at.Y, SURFACE + 2) + 8, at.Z) -- hangs up high so the light spreads
	f:SetAttribute("Raft", if raft then raft.Name else "")
	f:SetAttribute("Until", os.clock() + G.FlareSeconds)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 90)
	light.Range = 60 -- the most a PointLight reaches
	light.Brightness = 8
	light.Shadows = false
	light.Parent = f
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 60, 40))
	sparks.Size = NumberSequence.new(1, 0)
	sparks.Lifetime = NumberRange.new(0.5, 0.9)
	sparks.Rate = 18
	sparks.Speed = NumberRange.new(1, 3)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -6, 0)
	sparks.LightEmission = 1
	sparks.Parent = f
	f.Parent = flares
	flareOf[player] = f
end

local function onGlob(player: Player, aim: any)
	local glob = G.Glob
	local gun = GUNS.AlienBlaster
	if not glob or not gun or not isFiniteVec3(aim) or not owns(player, "AlienBlaster")
		or held[player] ~= "AlienBlaster" or not CanAct.Check(player) then
		return
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil or player:GetAttribute("Underwater") == true then
		return
	end
	local now = os.clock()
	if now - (lastGlob[player] or -math.huge) < glob.Cooldown then
		return
	end
	if (hotUntil[player] or 0) > now then
		remote:FireClient(player, "Hot")
		return
	end
	local char = player.Character
	local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
	if not head or not head:IsA("BasePart") then
		return
	end
	local heldTool = char:FindFirstChild("HeldTool")
	local muzzle = heldTool and heldTool:FindFirstChild("Muzzle")
	local from = if muzzle and muzzle:IsA("Attachment") then muzzle.WorldPosition else head.Position
	local direction = aim - from
	if direction.Magnitude < 0.1 then
		direction = head.CFrame.LookVector
	end
	if direction.Magnitude > glob.Range * 4 then
		direction = direction.Unit
	end
	local to = from + direction.Unit * glob.Range
	lastGlob[player] = now

	local hit: RaycastResult? = nil
	local previous = from
	for step = 1, 16 do
		local t = step / 16
		local point = from:Lerp(to, t) + Vector3.yAxis * (glob.ArcHeight * 4 * t * (1 - t))
		hit = cast(previous, point)
		if hit then
			break
		end
		previous = point
	end
	local impact = if hit then hit.Position else to
	if hit then
		local handler, target = ShotNow.Find(hit.Instance)
		local weakSpot = if hit.Instance:IsA("BasePart") and hit.Instance:GetAttribute("Open") == true then hit.Instance else nil
		if not handler then
			weakSpot = weakSpot or nearWeakSpot(impact)
			if weakSpot then
				handler, target = ShotNow.Find(weakSpot)
			end
		end
		if handler and target then
			local shot = table.clone(gun)
			shot.Power = glob.Power * (if weakSpot then glob.WeakSpotMultiplier else 1)
			shot.Push = glob.Push
			shot.KnockOff = true
			ShotNow.Run(player, shot, impact, function()
				handler.hit(player, target, impact)
			end)
			local model = if target:IsA("Model") then target else target:FindFirstAncestorOfClass("Model")
			local root = if model then model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") and not root.Anchored then
				root:ApplyImpulse((direction.Unit * glob.LaunchSpeed + Vector3.yAxis * glob.LaunchUp) * root.AssemblyMass)
			end
		end
	end
	remote:FireAllClients("GlobShot", player, from, impact, if hit then "hit" else "miss")
end

local function onShoot(player: Player, name: any, aim: any)
	if typeof(name) ~= "string" or not isFiniteVec3(aim) then
		return
	end
	local gun = GUNS[name]
	if not gun or not owns(player, name) or held[player] ~= name or not CanAct.Check(player) then
		return
	end
	if player:GetAttribute("InLobby") == true or player:GetAttribute("InCutscene") ~= nil then
		return
	end
	if player:GetAttribute("Underwater") == true and not gun.Underwater then
		return -- only the harpoon works under water (Gun.client says so with a bubble)
	end
	local now = os.clock()
	local last = lastShot[player] or {}
	lastShot[player] = last
	if now - (last[name] or -math.huge) < gun.Cooldown * G.CooldownSlack then
		return
	end
	local char = player.Character
	local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
	if not head or not head:IsA("BasePart") then
		return
	end
	if gun.NoAmmo then
		if (hotUntil[player] or 0) > now then
			remote:FireClient(player, "Hot")
			return
		end
		local h = (heat[player] or 0) + 1
		heat[player] = h
		if h >= OH.Shots then
			hotUntil[player] = now + OH.CoolSeconds
			player:SetAttribute("BlasterHot", true)
		end
		player:SetAttribute("BlasterHeat", math.clamp(h / OH.Shots, 0, 1))
		player:SetAttribute("BlasterShotAt", workspace:GetServerTimeNow())
	elseif not pay(player, gun) then
		remote:FireClient(player, "Empty")
		return
	end
	last[name] = now
	local heldTool = char:FindFirstChild("HeldTool")
	local muzzle = heldTool and heldTool:FindFirstChild("Muzzle")
	local from = if name == "AlienBlaster" and muzzle and muzzle:IsA("Attachment") then muzzle.WorldPosition else head.Position
	local dir = aim - from
	if dir.Magnitude < 0.1 then
		dir = head.CFrame.LookVector
	end
	local to = from + dir.Unit * gun.Range
	-- Pump Shotgun: the other pellets fan out round the aim; each enemy they meet is hit once (the middle ray below
	-- hits as usual and is skipped here if it meets the same one).
	local pelletEnds: { Vector3 }? = nil
	local pelletHit: { [Instance]: boolean } = {}
	if gun.Pellets and gun.Pellets > 1 then
		pelletEnds = {}
		local mid = cast(from, to)
		if mid then
			local _, t = ShotNow.Find(mid.Instance)
			if t then
				pelletHit[t] = true
			end
		end
		local look = CFrame.lookAt(from, to)
		for i = 1, gun.Pellets - 1 do
			local a = (i / (gun.Pellets - 1)) * math.pi * 2
			local spread = math.rad(gun.SpreadDegrees or 6) * (0.6 + 0.4 * ((i % 2) == 0 and 1 or 0))
			local d = (look * CFrame.Angles(math.sin(a) * spread, math.cos(a) * spread, 0)).LookVector
			local pTo = from + d * gun.Range
			local ph = cast(from, pTo)
			table.insert(pelletEnds :: { Vector3 }, if ph then ph.Position else pTo)
			if ph then
				local handler, target = ShotNow.Find(ph.Instance)
				if handler and target and not pelletHit[target] then
					pelletHit[target] = true
					local h, tgt, pat = handler, target, ph.Position
					ShotNow.Run(player, gun, pat, function()
						h.hit(player, tgt, pat)
					end)
				end
			end
		end
	end
	local hit = cast(from, to)
	local endAt = if hit then hit.Position else to
	local what = "miss"
	local reel: string? = nil -- harpoon only: what the line does after it sticks (Gun.client draws it)
	if hit then
		what = "thing"
		local handler, target = ShotNow.Find(hit.Instance)
		if not handler then
			local spot = nearWeakSpot(hit.Position)
			if spot then
				handler, target = ShotNow.Find(spot)
			end
		end
		if handler and target then
			what = "hit"
			local h = handler
			local tgt = target
			local at = hit.Position
			ShotNow.Run(player, gun, at, function()
				h.hit(player, tgt, at)
			end)
			if gun.Pull then
				reel = if h.name == "Debris" then "Loot" else "Enemy"
				if reel == "Enemy" then
					holdEnemy(tgt)
				end
			end
		elseif gun.Pull and player:GetAttribute("Underwater") ~= true and (endAt - from).Magnitude >= G.Harpoon.ZipMin
			and endAt.Y > SURFACE + 0.5 then
			local inst = hit.Instance
			if inst:IsA("BasePart") and (inst.Anchored or inst.AssemblyMass >= G.Harpoon.HeavyMass) then
				reel = "Zip" -- a wall, a boat, big debris: the line pulls YOU over (the shooter's client moves its own body, gently)
			end
		end
	end
	-- Harpoon into the sea (or shot under water): now and then a fish comes back on the line.
	if gun.FishChance and what ~= "hit" then
		local under = player:GetAttribute("Underwater") == true
		local wet: Vector3? = nil
		if under then
			wet = endAt
		elseif from.Y > SURFACE and endAt.Y <= SURFACE + 0.5 then
			local t = (from.Y - SURFACE) / math.max(0.01, from.Y - endAt.Y)
			wet = from:Lerp(endAt, math.clamp(t, 0, 1))
		end
		if wet then
			endAt = wet
			if now - (lastFish[player] or -math.huge) >= G.FishCooldown and math.random() < gun.FishChance then
				lastFish[player] = now
				InventoryService.Add(player, G.FishItem, 1)
				HitMarkerService.Show(player, wet, "🐟")
				what = "hit"
				reel = "Fish"
			end
		end
	end
	if gun.Flare then
		makeFlare(player, endAt)
	end
	remote:FireAllClients("Shot", player, name, from, endAt, what, reel, pelletEnds)
end

function GunService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "Gun"
	remote.Parent = remotes
	flares = Instance.new("Folder")
	flares.Name = "Flares"
	flares.Parent = workspace
end

function GunService.Start()
	remote.OnServerEvent:Connect(function(player: Player, action: any, a: any, b: any)
		if typeof(action) ~= "string" then
			return
		end
		if action == "Shoot" then
			onShoot(player, a, b)
		elseif action == "Glob" then
			onGlob(player, a)
		elseif action == "Hold" then
			local canHold = player:GetAttribute("InLobby") ~= true and CanAct.Check(player)
			local name: string? = if typeof(a) == "string" and GUNS[a] and owns(player, a) and canHold then a else nil
			local char = player.Character
			local curTool = char and char:FindFirstChild("HeldTool")
			local actuallyHolding = curTool ~= nil and curTool:GetAttribute("Tool") == "Gun" and curTool:GetAttribute("Gun") == name
			if held[player] == name and (name == nil or actuallyHolding) then
				return
			end
			if name ~= nil and actuallyHolding then
				local now = os.clock()
				if now - (lastHold[player] or -math.huge) < 0.08 then
					return
				end
				lastHold[player] = now
			end
			held[player] = name
			showInHand(player, name)
		end
	end)
	local function watch(p: Player)
		local starter = G.Starting
		if typeof(starter) ~= "string" or not GUNS[starter] then
			return
		end
		local itemKey = "Item_" .. starter
		local function ensureStarter()
			local count = p:GetAttribute(itemKey)
			if typeof(count) ~= "number" or count < 1 then
				p:SetAttribute(itemKey, 1)
			end
		end
		local function equipStarter(character: Model)
			ensureStarter()
			if p:GetAttribute("InLobby") == true then
				return
			end
			held[p] = starter
			task.spawn(function()
				local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
				if not hand then
					hand = character:WaitForChild("RightHand", 8) or character:WaitForChild("Right Arm", 8)
				end
				if hand and p.Character == character and held[p] == starter and p:GetAttribute("InLobby") ~= true and not character:FindFirstChild("HeldTool") then
					showInHand(p, starter)
				end
			end)
		end
		ensureStarter()
		p:GetAttributeChangedSignal(itemKey):Connect(ensureStarter)
		p.CharacterAdded:Connect(function(character)
			equipStarter(character)
		end)
		if p.Character then
			equipStarter(p.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		held[p], lastShot[p], shotsLeft[p], lastFish[p], heat[p], hotUntil[p], lastGlob[p], lastHold[p] = nil, nil, nil, nil, nil, nil, nil, nil
		local f = flareOf[p]
		if f then
			f:Destroy()
			flareOf[p] = nil
		end
	end)
	-- Flares sink slowly while they burn, then go out.
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		-- the Alien Blaster cools while you don't shoot; too hot = no shots until CoolSeconds are up
		for p, h in heat do
			local hotT = hotUntil[p]
			if hotT and now >= hotT then
				hotUntil[p] = nil
				heat[p] = 0
				p:SetAttribute("BlasterHot", nil)
				p:SetAttribute("BlasterHeat", 0)
			elseif not hotT and now - ((lastShot[p] or {}).AlienBlaster or 0) > 0.4 and h > 0 then
				local nh = math.max(0, h - OH.CoolPerSecond * dt)
				heat[p] = nh
				local frac = math.floor(nh / OH.Shots * 20 + 0.5) / 20 -- attribute changes only in 5 % steps
				if p:GetAttribute("BlasterHeat") ~= frac then
					p:SetAttribute("BlasterHeat", frac)
				end
			end
		end
		for p, f in flareOf do
			local untilT = f:GetAttribute("Until")
			if not f.Parent or typeof(untilT) ~= "number" or now >= untilT then
				f:Destroy()
				flareOf[p] = nil
			elseif f.Position.Y > SURFACE + 1.5 then
				f.Position -= Vector3.new(0, G.FlareFall * dt, 0)
			end
		end
	end)
end

return GunService
