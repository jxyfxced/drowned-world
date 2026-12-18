--!strict
-- Mutants (story.md "Mutants"; Config.MUTANTS; brother A 2026-12-09: "zombies from being mutated and animals that
-- are mutated and different evolutions"). Hollow water changed them: Soggies (people, Roblox bodies in torn clothes),
-- crabs and raccoons, each in 3 stages. A mutant a player stays near for EvolveSeconds without beating it glows and
-- grows into the next stage. Beaten people turn back into people and swim off; animals shrink back and scurry away.
-- The server runs them all on flat "areas" (a float's deck top); they never leave it, so you can always swim away.
-- Models in workspace.Mutants: PrimaryPart = the root, attributes Line, Stage, Title, State
-- ("Idle" | "Chase" | "Tell" | "Evolve" | "Beaten"), Health, MaxHealth, Group.
-- Tell: before it hits, a mutant stops and glows red for TellSeconds (a Highlight), so kids can step away.
-- Client request: Remotes.MutantRequest:FireServer("Hit", model, aim?) (aim = where the client's camera ray met it, for
-- the hit marker and the weak spot, checked by HitMarkerService); the server checks a live mutant, the player alive,
-- range (HitRange) and cooldown. Answers FireClient(player, "Hit", ok, reason).
-- Server API:
--   MutantService.Spawn(line, stage, area, group?, at?): Model?  -- area = { cf: CFrame (deck top centre, level),
--                                                                    half: Vector2 }; at = local X/Z spot (Vector2)
--   MutantService.Alive(group): number                            -- live mutants of that group
--   MutantService.Clear(group)                                    -- remove a group (its float went away)
--   MutantService.Beaten: RBXScriptSignal                         -- (group: string?, player: Player?)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local AssetService = game:GetService("AssetService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local HeldItem = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeldItem"))
local LinePicker = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LinePicker")) -- no line twice in a row
local ActorService = require(script.Parent:WaitForChild("ActorService"))
local SolidService = require(script.Parent:WaitForChild("SolidService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local HitMarkerService = require(script.Parent:WaitForChild("HitMarkerService"))
local ShotNow = require(script.Parent.Parent:WaitForChild("ShotNow"))
local SoggyBody = require(script.Parent.Parent:WaitForChild("SoggyBody")) -- realism-6: the real waterlogged-human body
local WaterReaction = require(script.Parent.Parent:WaitForChild("WaterReaction"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local MutationService = require(script.Parent:WaitForChild("MutationService"))

local MutantService = {}

local C = Config.MUTANTS
local beatenEvent = Instance.new("BindableEvent")
MutantService.Beaten = beatenEvent.Event

export type Area = { cf: CFrame, half: Vector2 }
type Mutant = {
	model: Model,
	root: BasePart,
	line: string,
	stage: number,
	def: any,
	area: Area,
	pos: Vector2,
	yaw: number,
	state: string,
	stateUntil: number,
	target: Player?,
	lastAttack: number,
	health: number,
	awake: number,
	group: string?,
	lift: number,
	person: boolean,
	anims: { [string]: AnimationTrack }, -- person bodies: slot (C.Anims comment) -> its loaded track
	strikeAt: number?,
	wanderTo: Vector2?,
	latched: Player?, -- a Biter hanging on this player's leg (state "Latch")
	biteWeld: Weld?,
	nextBite: number?,
	moving: boolean,
	bar: Frame?,
	nextDash: number?, -- os.clock() before which it won't Dash (C.Dash)
}

local folder: Folder
local requestEvent: RemoteEvent
local mutants: { [Model]: Mutant } = {}
local lastHit: { [Player]: number } = {}
local rng = Random.new()
local meshCache: { [string]: MeshPart } = {}

local GLOW = Color3.fromRGB(80, 255, 210)

local function stageDef(line: string, stage: number): any
	local l = C.Lines[line]
	return l and l.Stages[math.clamp(stage, 1, #l.Stages)]
end

-- Barnacle crusts and seaweed stuck on a Soggy (makeover round 2, 2026-12-10: the old round pink coral blobs broke
-- art rule "no round pink blobs"). Studio AI meshes (C.BarnacleMesh / C.SeaweedMesh); added before the model is
-- scaled. Every Soggy gets a little seaweed; later stages get more, plus barnacle crusts.
local loadMesh: (any) -> MeshPart?
local function coral(m: Model, count: number)
	local function stick(hostName: string, mesh: MeshPart?, size: Vector3, cf: (BasePart) -> CFrame)
		local host = m:FindFirstChild(hostName) :: BasePart?
		if not (host and mesh) then
			return
		end
		mesh.Name = "Coral"
		mesh.Size = size
		mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.Massless = false, false, false, true
		mesh.Anchored = false
		mesh.CFrame = cf(host)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = host, mesh
		w.Parent = mesh
		mesh.Parent = m
	end
	local weed, crust = C.SeaweedMesh, C.BarnacleMesh
	-- seaweed hanging off the head and shoulders (2 on every Soggy, more later)
	local weedSpots = { "Head", "LeftUpperArm", "RightUpperArm", "UpperTorso", "LeftUpperLeg" }
	for i = 1, math.min(#weedSpots, 2 + math.floor(count / 4)) do
		local s = rng:NextNumber(0.9, 1.25)
		stick(weedSpots[i], loadMesh(weed), (weed.Size or Vector3.new(1.05, 1.25, 1.05)) * s, function(host)
			local hs = host.Size / 2
			return host.CFrame * CFrame.new(rng:NextNumber(-hs.X, hs.X) * 0.6, hs.Y * 0.55, -hs.Z * 0.7) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		end)
	end
	-- barnacle crusts on the body, front and back
	local spots = { "UpperTorso", "LeftUpperArm", "RightUpperArm", "UpperTorso", "LowerTorso", "Head", "LeftUpperLeg", "RightLowerArm" }
	for i = 1, count do
		local front = i % 2 == 0
		local s = rng:NextNumber(0.6, 0.95)
		stick(spots[(i - 1) % #spots + 1], loadMesh(crust), (crust.Size or Vector3.new(1, 0.56, 0.99)) * s, function(host)
			local hs = host.Size / 2
			local z = if front then -hs.Z else hs.Z
			return host.CFrame * CFrame.new(rng:NextNumber(-hs.X, hs.X) * 0.7, rng:NextNumber(-hs.Y, hs.Y) * 0.6, z)
				* CFrame.Angles(math.rad(if front then -90 else 90), 0, rng:NextNumber(0, 6.28))
		end)
	end
end

-- def = { Mesh, Texture, Surface? }: Surface names a SurfaceAppearance in Shared.Looks (realism-5: the Blender
-- sargassum and barnacles); a "Fur" look (alpha cards) is cut out by its colour map's alpha.
local looks = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Looks")
function loadMesh(def: any): MeshPart?
	local id, tex = def.Model or def.Mesh, def.Texture
	local cached = meshCache[id]
	if not cached then
		local ok, result = pcall(function()
			if def.Model then
				-- an uploaded FBX model (realism-6 sargassum v2): its first MeshPart is the mesh
				local holder = game:GetService("InsertService"):LoadAsset(def.Model)
				local mp = holder:FindFirstChildWhichIsA("MeshPart", true)
				if mp then
					mp.Parent = nil
				end
				holder:Destroy()
				return mp
			end
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. id), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if not ok or not result then
			warn("[Mutant] mesh did not load:", result)
			return nil
		end
		cached = result :: MeshPart
		cached.TextureID = "rbxassetid://" .. tex
		local sa = def.Surface and looks and looks:FindFirstChild(def.Surface)
		if sa then
			local c = sa:Clone()
			if def.Cutout then
				c.AlphaMode = Enum.AlphaMode.Transparency
			end
			c.Parent = cached
		end
		meshCache[id] = cached
	end
	return cached:Clone()
end

-- The name + health bar over its head.
local function healthBar(m: Mutant)
	local b = Instance.new("BillboardGui")
	b.Name = "Bar"
	b.Size = UDim2.fromOffset(110, 30)
	b.StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0)
	b.MaxDistance = 90
	b.Adornee = m.model:FindFirstChild("Head") or m.root
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0.6, 0)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = if m.stage >= 3 then Color3.fromRGB(255, 120, 120) elseif m.stage == 2 then Color3.fromRGB(255, 200, 90) else Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	name.Text = m.def.Title .. string.rep("★", m.stage)
	name.Parent = b
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.1, 0.68)
	back.Size = UDim2.fromScale(0.8, 0.26)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BorderSizePixel = 0
	back.Parent = b
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(110, 230, 90)
	fill.BorderSizePixel = 0
	fill.Parent = back
	for _, f in { back, fill } do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	b.Parent = m.model
	m.bar = fill
end

local function updateBar(m: Mutant)
	if m.bar then
		m.bar.Size = UDim2.fromScale(math.clamp(m.health / m.def.Health, 0, 1), 1)
	end
	m.model:SetAttribute("Health", m.health)
end

-- The attack move (brother A 2026-12-10: "all enemies have attack animations"): while it glows red it leans back
-- and rises a little (the wind-up), then it lunges forward and dips its head when it strikes, and settles back.
local function attackPose(m: Mutant): CFrame
	local now = os.clock()
	if m.state == "Tell" then
		local k = math.clamp(1 - (m.stateUntil - now) / C.TellSeconds, 0, 1)
		local e = k * k * (3 - 2 * k)
		return CFrame.new(0, 0.3 * e, 0.6 * e) * CFrame.Angles(math.rad(14) * e, 0, 0)
	end
	local since = if m.strikeAt then now - m.strikeAt else math.huge
	if since < 0.45 then
		local k = if since < 0.1 then since / 0.1 else 1 - (since - 0.1) / 0.35 -- fast out, slower back
		local e = math.sin(k * math.pi / 2)
		return CFrame.new(0, -0.15 * e, -2.2 * e) * CFrame.Angles(-math.rad(22) * e, 0, 0)
	end
	return CFrame.identity
end

local function place(m: Mutant, bob: number?, tilt: number?)
	local cf = m.area.cf * CFrame.new(m.pos.X, m.lift + (bob or 0), m.pos.Y) * CFrame.Angles(0, m.yaw, 0)
	if tilt then
		cf *= CFrame.Angles(0, 0, tilt)
	end
	m.root.CFrame = cf * attackPose(m)
end

local function setState(m: Mutant, state: string, seconds: number?)
	m.state = state
	m.stateUntil = os.clock() + (seconds or 0)
	m.model:SetAttribute("State", state)
	-- Cute until it attacks (brother A 2026-12-10 "make aliens look cute then evil cute when attacking"): a stage with
	-- EvilMesh/EvilTexture (Studio AI re-texture of the same model) wears that look while chasing or about to bite.
	local def = m.def :: any
	if def.EvilTexture then
		local body = m.model:FindFirstChild("Body")
		if body and body:IsA("MeshPart") then
			local evil = state == "Chase" or state == "Tell" or state == "Latch" or state == "Crouch" or state == "Dash"
			if body:GetAttribute("Evil") ~= evil then
				body:SetAttribute("Evil", evil)
				local id = if evil then def.EvilMesh or def.Mesh else def.Mesh
				local tex = if evil then def.EvilTexture else def.Texture
				if id ~= (body:GetAttribute("MeshNow") or def.Mesh) then
					local template = loadMesh({ Mesh = id, Texture = tex })
					if template then
						local size = body.Size
						pcall(function()
							body:ApplyMesh(template)
						end)
						body.Size = size
						template:Destroy()
						body:SetAttribute("MeshNow", id)
					end
				end
				body.TextureID = "rbxassetid://" .. tex
			end
		end
	end
	local glow = m.model:FindFirstChild("Tell")
	local warn = state == "Tell" or state == "Crouch" -- the red glow: a strike or a dash is coming
	if warn and not glow then
		local h = Instance.new("Highlight")
		h.Name = "Tell"
		h.FillColor = Color3.fromRGB(255, 60, 60)
		h.FillTransparency = 0.45
		h.OutlineColor = Color3.fromRGB(255, 220, 220)
		h.Parent = m.model
	elseif not warn and glow then
		glow:Destroy()
	end
end

-- Person bodies get Studio AI moves (C.Anims): a shamble, an idle sway, a wind-up during the Tell, a strike, a
-- flinch, a dizzy sit when beaten and a "come here" taunt. Played on the server Animator, so every player sees them.
local ANIM_SLOTS = { "Walk", "Idle", "WindUp", "Attack", "Flinch", "Dizzy", "Taunt" }
-- Studio AI clip ids that did not load on this server: later spawns use their Old clip straight away (no 5 s freeze)
local deadClips: { [string]: boolean } = {}

local function animSpec(m: Mutant, slot: string): any
	local stageA = m.def.Anims
	local lineDef = C.Lines[m.line] :: any
	local lineA = lineDef and lineDef.Anims
	local name = (stageA and stageA[slot]) or (lineA and lineA[slot]) or (if slot == "Attack" then "Swipe" else slot)
	return (C.Anims :: any)[name]
end

-- Plays one slot's track (no-op if it is missing); speed defaults to the clip's Speed.
local function playAnim(m: Mutant, slot: string, fade: number?, speed: number?): AnimationTrack?
	local t = m.anims[slot]
	if not t then
		return nil
	end
	local spec = animSpec(m, slot)
	t:Play(fade or 0.1, 1, speed or (spec and spec.Speed) or 1)
	return t
end

local function stopAnim(m: Mutant, slot: string, fade: number?)
	local t = m.anims[slot]
	if t and t.IsPlaying then
		t:Stop(fade or 0.15)
	end
end

local function playAnims(m: Mutant)
	if not m.person then
		return
	end
	local h = m.model:FindFirstChildOfClass("Humanoid")
	local animator = h and (h:FindFirstChildOfClass("Animator") or Instance.new("Animator", h))
	if not animator then
		return
	end
	local function load(id: string, looped: boolean, priority: Enum.AnimationPriority): AnimationTrack?
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. id
		local ok, t = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if ok and t then
			t.Looped = looped
			t.Priority = priority
			return t
		end
		return nil
	end
	for _, slot in ANIM_SLOTS do
		local spec = animSpec(m, slot)
		if spec then
			local looped = slot == "Walk" or slot == "Idle"
			local priority = if slot == "Walk" then Enum.AnimationPriority.Movement elseif slot == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
			local useOld = spec.Old ~= nil and deadClips[spec.Id] == true
			local t = load(if useOld then spec.Old else spec.Id, looped, priority)
			if t then
				m.anims[slot] = t
				-- a clip that never loads (e.g. not shared with this game) has Length 0: use the free Roblox one instead
				if spec.Old and not useOld then
					task.delay(C.AnimCheckSeconds, function()
						if m.anims[slot] ~= t or t.Length > 0 or not m.model.Parent then
							return
						end
						deadClips[spec.Id] = true
						local old = load(spec.Old, looped, priority)
						if old then
							m.anims[slot] = old
							if t.IsPlaying then
								old:Play(0.2)
							end
						end
						t:Stop(0)
						t:Destroy()
					end)
				end
			end
		end
	end
	playAnim(m, "Idle")
end

-- A Soggy carries what the flood left in its hand (C.Weapons): pointing forward out of the fist like the players'
-- weapons, held near one end, so the slash animation swings it. Look only (no collision, no hits).
local function holdWeapon(m: Model, name: string?)
	local w = name and C.Weapons and C.Weapons[name]
	local hand = m:FindFirstChild("RightHand") or m:FindFirstChild("Right Arm")
	if not w or not hand or not hand:IsA("BasePart") then
		return
	end
	local mesh = loadMesh(w)
	if not mesh then
		return
	end
	local ms = mesh.MeshSize
	local lying = ms.Z > ms.Y -- made lying down: turn its long side up first
	local length = w.Length
	mesh.Size = ms * (length / math.max(if lying then ms.Z else ms.Y, 0.01))
	mesh.Name = "HeldWeapon"
	-- In the fist and following the hand (Shared.HeldItem): a limp arm drags it tip-down (Config.HELD_ITEMS Tilt).
	HeldItem.Attach(m, mesh, name, {
		Length = length,
		Grip = if w.Flip then 0.35 else -0.35,
		Flip = w.Flip == true,
		Upright = if lying then CFrame.Angles(math.rad(90), 0, 0) else nil,
	})
end

local function build(line: string, stage: number): (Model?, BasePart?, boolean)
	local def = stageDef(line, stage)
	local lineDef = C.Lines[line]
	if not def or not lineDef then
		return nil, nil, false
	end
	if lineDef.Body == "Person" then
		local m = ActorService.Get(def.Look)
		if not m then
			return nil, nil, true
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanTouch = false
			end
		end
		SoggyBody.Apply(m) -- the Blender body (no-op until its mesh is uploaded: Config.MUTANTS.SoggyBody.Model)
		coral(m, def.Coral or 0)
		holdWeapon(m, (def :: any).Weapon) -- before ScaleTo, which then grows it with the body
		-- Weak spot (WEAK_SPOTS): the head, with a glowing bulb on the forehead so kids see where to aim.
		local headPart = m:FindFirstChild("Head")
		if headPart and headPart:IsA("BasePart") then
			headPart:SetAttribute("WeakSpot", true)
			HitMarkerService.AddWeakGlow(headPart, CFrame.new(0, headPart.Size.Y * 0.2, -headPart.Size.Z / 2), 0.7 * C.WeakSpotScale, m, true)
		end
		local scale = (def.Scale or 1) * C.VisualScale
		if scale ~= 1 then
			pcall(function()
				m:ScaleTo(m:GetScale() * scale)
			end)
		end
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
		root.Anchored = true
		m.PrimaryPart = root
		local h = m:FindFirstChildOfClass("Humanoid")
		if h then
			h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		if stage >= 2 then
			local light = Instance.new("PointLight")
			light.Color = GLOW
			light.Range = 6 + stage * 2
			light.Brightness = 1.2
			light.Parent = root
		end
		return m, root, true
	end
	local mesh = loadMesh(def)
	if not mesh then
		return nil, nil, false
	end
	local m = Instance.new("Model")
	mesh.Name = "Body"
	local size = def.Size * C.VisualScale
	mesh.Size = size
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanTouch = false
	mesh.CanQuery = true
	mesh.Parent = m
	m.PrimaryPart = mesh
	local head = Instance.new("Part") -- where the bar sits: just over the body
	head.Name = "Head"
	head.Transparency = 1
	head.Size = Vector3.new(0.2, 0.2, 0.2)
	head.CanCollide, head.CanQuery, head.CanTouch = false, false, false
	head.CFrame = mesh.CFrame * CFrame.new(0, size.Y / 2 + 0.6, 0)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = mesh, head
	w.Parent = head
	head.Anchored = false
	head.Massless = true
	head.Parent = m
	-- Weak spot (WEAK_SPOTS): a glowing bulb on its back.
	HitMarkerService.AddWeakGlow(mesh, CFrame.new(0, size.Y / 2, 0), math.clamp(math.min(size.X, size.Z) * 0.3, 0.8, 2.2) * C.WeakSpotScale, m, true)
	if stage >= 2 then
		local light = Instance.new("PointLight")
		light.Color = GLOW
		light.Range = 5 + stage * 2
		light.Brightness = 1.2
		light.Parent = mesh
	end
	return m, mesh, false
end

function MutantService.Spawn(line: string, stage: number, area: Area, group: string?, at: Vector2?): Model?
	if not C.Enabled then
		return nil
	end
	local def = stageDef(line, stage)
	local model, root, person = build(line, stage)
	if not (def and model and root) then
		return nil
	end
	-- a mutated one (MutationService rolls; Config.MUTATIONS): its own copy of the stage, tougher
	local mut = MutationService.Apply(model, line, area.cf.Position)
	if mut and mut.Health then
		def = table.clone(def)
		def.Health = math.floor(def.Health * mut.Health + 0.5)
	end
	local m: Mutant = {
		model = model,
		root = root,
		line = line,
		stage = math.clamp(stage, 1, 3),
		def = def,
		area = area,
		pos = at or Vector2.new(rng:NextNumber(-area.half.X, area.half.X), rng:NextNumber(-area.half.Y, area.half.Y)),
		yaw = rng:NextNumber(0, math.pi * 2),
		state = "Idle",
		stateUntil = 0,
		target = nil,
		lastAttack = 0,
		health = def.Health,
		awake = 0,
		group = group,
		lift = 0,
		person = person,
		anims = {},
		moving = false,
	}
	model.Name = "Mutant"
	model:SetAttribute("Line", line)
	model:SetAttribute("Stage", m.stage)
	model:SetAttribute("Title", def.Title)
	model:SetAttribute("MaxHealth", def.Health)
	model:SetAttribute("Group", group)
	-- feet on the deck: how far the root sits above the model's lowest point
	-- feet on the deck: how far the root sits above the model's lowest point, measured where the model was built
	-- (all its parts agree there), then the whole model moves (moving only the anchored root would leave the limbs
	-- behind until the next physics step)
	local box, size = model:GetBoundingBox()
	m.lift = root.Position.Y - (box.Position.Y - size.Y / 2)
	local goal = m.area.cf * CFrame.new(m.pos.X, m.lift, m.pos.Y) * CFrame.Angles(0, m.yaw, 0)
	model:PivotTo(goal * root.CFrame:ToObjectSpace(model:GetPivot()))
	healthBar(m)
	updateBar(m)
	setState(m, "Idle")
	model.Parent = folder
	mutants[model] = m
	playAnims(m) -- after it is in workspace, or the animation never reaches the players
	return model
end

function MutantService.Alive(group: string): number
	local n = 0
	for _, m in mutants do
		if m.group == group and m.state ~= "Beaten" then
			n += 1
		end
	end
	return n
end

function MutantService.Clear(group: string)
	for model, m in mutants do
		if m.group == group then
			mutants[model] = nil
			model:Destroy()
		end
	end
end

local function say(model: Model, text: string)
	local b = Instance.new("BillboardGui")
	b.Name = "SayBubble" -- VoiceBubbles.client reads it out when the model has VoiceCast
	b.Size = UDim2.fromOffset(170, 40)
	b.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	b.Adornee = model:FindFirstChild("Head") or model.PrimaryPart
	b.MaxDistance = 80
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.new(1, 1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(40, 40, 50)
	t.Text = text
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.3, 0)
	c.Parent = t
	t.Parent = b
	b.Parent = model
end

-- Beaten: the Hollow lets go. People turn back (normal skin, a smile, "Huh?") and swim off; animals shrink away.
local function beat(m: Mutant, by: Player?)
	setState(m, "Beaten")
	local model = m.model
	local bar = model:FindFirstChild("Bar")
	if bar then
		bar:Destroy()
	end
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 0
	flash.OutlineTransparency = 1
	flash.Parent = model
	TweenService:Create(flash, TweenInfo.new(0.8), { FillTransparency = 1 }):Play()
	if by and C.CoinsPerStage > 0 then
		InventoryService.Add(by, "Coins", C.CoinsPerStage * m.stage)
		HitMarkerService.Show(by, m.root.Position + Vector3.new(0, 3, 0), `+{C.CoinsPerStage * m.stage} coins`)
	end
	MutationService.Beaten(model, by) -- a mutated one's extra loot
	beatenEvent:Fire(m.group, by)
	for _, d in model:GetDescendants() do
		if d.Name == "WeakGlow" then
			d:Destroy() -- turned back: no more weak spot
		end
	end
	task.spawn(function()
		if m.person then
			for _, d in model:GetDescendants() do
				if d.Name == "Coral" or d:IsA("PointLight") then
					d:Destroy()
				elseif d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Name ~= "Handle" and not d:FindFirstAncestorOfClass("Accessory") then
					d.Color = Color3.fromRGB(226, 180, 150)
				elseif d:IsA("Decal") and d.Name == "face" then
					d.Texture = "rbxasset://textures/face.png"
				end
			end
			-- dizzy: it wobbles and plops down to sit, then sits a moment before it gets up and goes
			for slot, t in m.anims do
				if slot ~= "Dizzy" and t.IsPlaying then
					t:Stop(0.15)
				end
			end
			local dizzy = m.anims.Dizzy
			if dizzy then
				dizzy:Play(0.15, 1, if dizzy.Length > 0 then dizzy.Length / C.DizzySeconds else 1)
			end
			model:SetAttribute("VoiceCast", "Townsfolk") -- a person again: spoken (Config.VOICES)
			say(model, LinePicker.Pick("mutants", "turnBack", C.TurnBackLines) or "Thanks, kid...")
			if dizzy and dizzy.Length > 0 then
				task.wait(C.DizzySeconds * 0.97)
				if dizzy.IsPlaying then
					dizzy:AdjustSpeed(0) -- hold the sitting pose
				end
				task.wait(C.DizzySitSeconds)
				dizzy:Stop(0.4)
			else
				playAnim(m, "Idle")
				task.wait(2.2)
			end
			if not model.Parent then
				mutants[model] = nil
				return
			end
			-- swims off: walks to the deck edge and sinks out of sight
			local away = m.pos.Unit
			if away ~= away or m.pos.Magnitude < 0.1 then
				away = Vector2.new(1, 0)
			end
			m.yaw = math.atan2(-away.X, -away.Y)
			playAnim(m, "Walk", 0.3)
			for _ = 1, 20 do
				m.pos += away * 0.5
				m.lift -= 0.12
				place(m)
				task.wait(0.06)
			end
		else
			local body = m.root
			TweenService:Create(body, TweenInfo.new(1.4), { Size = body.Size * 0.4, Transparency = 1 }):Play()
			for _ = 1, 20 do
				m.pos += Vector2.new(math.sin(m.yaw), math.cos(m.yaw)) * -0.4
				place(m)
				task.wait(0.07)
			end
		end
		mutants[model] = nil
		model:Destroy()
	end)
end

-- Evolve: it glows, shakes, and grows into the next stage in the same spot.
local function evolve(m: Mutant)
	setState(m, "Evolve", C.EvolveFlashSeconds)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = GLOW
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch = true, false, false, false
	ball.Size = Vector3.new(2, 2, 2)
	ball.Transparency = 0.3
	ball.CFrame = m.root.CFrame
	ball.Parent = folder
	TweenService:Create(ball, TweenInfo.new(C.EvolveFlashSeconds), { Size = Vector3.new(12, 12, 12), Transparency = 1 }):Play()
	task.delay(C.EvolveFlashSeconds, function()
		ball:Destroy()
		if mutants[m.model] ~= m or m.state ~= "Evolve" then
			return
		end
		local mutation = m.model:GetAttribute("Mutation")
		if typeof(mutation) == "string" then
			MutationService.Force(mutation) -- it keeps its mutation when it grows
		end
		local newer = MutantService.Spawn(m.line, m.stage + 1, m.area, m.group, m.pos)
		mutants[m.model] = nil
		m.model:Destroy()
		if newer then
			say(newer, "It evolved!")
			task.delay(2, function()
				for _, d in newer:GetChildren() do
					if d:IsA("BillboardGui") and d.Name ~= "Bar" then
						d:Destroy()
					end
				end
			end)
		end
	end)
end

-- On its own patch? (Config.MONSTER_PERIMETER_MARGIN)
local function onPatch(m: Mutant, at: Vector3): boolean
	local p = m.area.cf:PointToObjectSpace(at)
	local edge = Config.MONSTER_PERIMETER_MARGIN
	return math.abs(p.X) <= m.area.half.X + edge and math.abs(p.Z) <= m.area.half.Y + edge
end

local function nearestPlayer(m: Mutant): (Player?, number, Humanoid?)
	local best, bestD, bestH = nil, C.AggroRange, nil
	local here = m.root.Position
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local h = char and char:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 and p:GetAttribute("InLobby") ~= true and math.abs(r.Position.Y - m.area.cf.Position.Y) <= C.VerticalRange and onPatch(m, r.Position) then
			local d = (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(here.X, 0, here.Z)).Magnitude
			if d < bestD then
				best, bestD, bestH = p, d, h
			end
		end
	end
	return best, bestD, bestH
end

-- How close a player must be for it to hit: its own body size plus AttackRange.
local function reachOf(m: Mutant): number
	local body = if m.def.Size then math.max(m.def.Size.X, m.def.Size.Z) / 2 else (m.def.Scale or 1)
	body *= C.VisualScale
	return C.AttackRange + body
end

local function clampToArea(m: Mutant, v: Vector2): Vector2
	return Vector2.new(math.clamp(v.X, -m.area.half.X, m.area.half.X), math.clamp(v.Y, -m.area.half.Y, m.area.half.Y))
end

local function stepTo(m: Mutant, goal: Vector2, speed: number, dt: number)
	local d = goal - m.pos
	if d.Magnitude < 0.2 then
		m.moving = false
		return
	end
	local stepLen = math.min(d.Magnitude, speed * dt)
	local want = clampToArea(m, m.pos + d.Unit * stepLen)
	-- not through a crate, wall or cabin on its deck (boss 2026-12-13, SolidService): it slides along instead
	local from = (m.area.cf * CFrame.new(m.pos.X, 0, m.pos.Y)).Position
	local to = (m.area.cf * CFrame.new(want.X, 0, want.Y)).Position
	local slid = m.area.cf:PointToObjectSpace(SolidService.Slide(from, to, { ignore = { m.model } }))
	m.pos = clampToArea(m, Vector2.new(slid.X, slid.Z))
	m.yaw = math.atan2(-d.X, -d.Y)
	m.moving = true
end

-- Leg biters (brother A 2026-12-10: "some aliens bite the legs (animation they snap on and bite)"). A stage with
-- Biter = true that lands its strike snaps onto your leg instead: it is welded to the leg, chomps every
-- C.Bite.Every seconds for C.Bite.Damage, and lets go after C.Bite.Seconds or as soon as you hit it.
local latchedOn: { [Player]: Mutant } = {}

local function isBitten(p: Player): boolean
	local m = latchedOn[p]
	return m ~= nil and m.latched == p and m.model.Parent ~= nil
end

local function legOf(char: Model): BasePart?
	for _, name in { "RightLowerLeg", "Right Leg", "LeftLowerLeg", "Left Leg" } do
		local leg = char:FindFirstChild(name)
		if leg and leg:IsA("BasePart") then
			return leg
		end
	end
	return nil
end

local function biteC0(m: Mutant, chomp: number): CFrame
	-- beside the shin, facing it, snout on the leg; chomp 0..1 = jaw lunge and head dip
	local size = (m.def.Size :: Vector3) * C.VisualScale
	return CFrame.new(size.Z / 2 + 0.35, size.Y / 2 - 0.9, 0) -- feet near the floor, face at the knee * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 0, -0.35 * chomp)
		* CFrame.Angles(-math.rad(24) * chomp, 0, 0)
end

local function unlatch(m: Mutant)
	local p = m.latched
	if p and latchedOn[p] == m then
		latchedOn[p] = nil
	end
	m.latched = nil
	if m.biteWeld then
		m.biteWeld:Destroy()
		m.biteWeld = nil
	end
	m.model:SetAttribute("Latched", nil)
	local at = m.area.cf:PointToObjectSpace(m.root.Position)
	local a = rng:NextNumber(0, math.pi * 2)
	m.pos = clampToArea(m, Vector2.new(at.X, at.Z) + Vector2.new(math.cos(a), math.sin(a)) * 3) -- it drops off, a hop away
	m.root.Anchored = true
	m.lastAttack = os.clock()
	if m.state == "Latch" then
		setState(m, "Chase")
	end
end

local function latch(m: Mutant, player: Player, leg: BasePart)
	m.latched = player
	latchedOn[player] = m
	m.root.Anchored = false
	for _, d in m.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "BiteWeld"
	weld.Part0 = leg
	weld.Part1 = m.root
	weld.C0 = biteC0(m, 1)
	weld.Parent = m.root
	m.biteWeld = weld
	m.nextBite = os.clock() + C.Bite.Every
	m.model:SetAttribute("Latched", player.UserId)
	setState(m, "Latch", C.Bite.Seconds)
end

local function tickLatch(m: Mutant, now: number)
	local p = m.latched
	local char = p and p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local leg = char and legOf(char)
	if not (p and hum and leg and hum.Health > 0 and m.biteWeld and m.biteWeld.Part0 == leg) or now >= m.stateUntil then
		unlatch(m)
		return
	end
	local phase = ((m.nextBite or now) - now) / C.Bite.Every -- 1 -> 0 until the next chomp
	m.biteWeld.C0 = biteC0(m, if phase > 0.7 then 1 - (phase - 0.7) / 0.3 else phase / 0.7) -- snap shut, ease open
	if now >= (m.nextBite or 0) then
		m.nextBite = now + C.Bite.Every
		GearService.Hurt(hum, C.Bite.Damage)
		m.model:SetAttribute("Hits", (m.model:GetAttribute("Hits") or 0) + 1)
		m.model:SetAttribute("Strike", (m.model:GetAttribute("Strike") or 0) + 1) -- HitSounds: the snap
		m.biteWeld.C0 = biteC0(m, 1)
	end
end

local function tick(dt: number)
	local now = os.clock()
	for _, m in mutants do
		if m.state == "Beaten" or m.state == "Evolve" or not m.model.Parent then
			continue
		end
		local target, dist, hum = nearestPlayer(m)
		local primary = m.model.PrimaryPart
		local wMult, drownDmg = 1.0, 0
		if primary then
			wMult, drownDmg = WaterReaction.Step(m.model, primary, dt, "Drown")
		end
		if drownDmg > 0 then
			m.health = math.max(1, m.health - drownDmg)
			m.model:SetAttribute("Health", m.health)
		end
		local moveDt = dt * wMult
		m.moving = false
		if target then
			m.awake += dt
			if m.awake >= C.EvolveSeconds and m.stage < 3 and m.state ~= "Latch" then
				evolve(m)
				continue
			end
		end
		if m.state == "Latch" then
			tickLatch(m, now)
			continue
		end
		if m.state == "Tell" then
			if now >= m.stateUntil then
				local reach = reachOf(m) + 1.5
				local leg = target and target.Character and legOf(target.Character)
				if target and hum and dist <= reach and m.def.Biter and leg and not isBitten(target) then
					m.strikeAt = now
					m.model:SetAttribute("Strike", (m.model:GetAttribute("Strike") or 0) + 1)
					GearService.Hurt(hum, C.Bite.Damage)
					latch(m, target, leg) -- snaps on and keeps biting
					continue
				end
				if target and hum and dist <= reach then
					GearService.Hurt(hum, m.def.Damage)
					m.model:SetAttribute("Hits", (m.model:GetAttribute("Hits") or 0) + 1)
				end
				m.strikeAt = now
				m.model:SetAttribute("Strike", (m.model:GetAttribute("Strike") or 0) + 1) -- HitSounds: the whoosh
				stopAnim(m, "WindUp", 0.05)
				playAnim(m, "Attack", 0.05)
				m.lastAttack = now
				setState(m, if target then "Chase" else "Idle")
			end
		elseif target then
			local r = (target.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
			local goal = (m.area.cf:PointToObjectSpace(r.Position))
			local g = Vector2.new(goal.X, goal.Z)
			local reach = reachOf(m)
			local D = C.Dash
			local dashing = m.state == "Dash" and now < m.stateUntil
			if m.state == "Crouch" then
				-- the dash warning: it holds still, crouched and glowing, facing you; then it bursts
				local d = g - m.pos
				if d.Magnitude > 0.1 then
					m.yaw = math.atan2(-d.X, -d.Y)
				end
				if now >= m.stateUntil then
					setState(m, "Dash", D.Seconds)
				end
			elseif m.state ~= "Chase" and not dashing then
				if m.state == "Idle" then
					m.nextDash = now + D.SpotDelay -- let the "spotted you" pose play first
				end
				setState(m, "Chase")
			end
			if m.state == "Crouch" then
				-- (holding still)
			elseif (g - m.pos).Magnitude <= reach then
				local d = g - m.pos
				m.yaw = math.atan2(-d.X, -d.Y)
				if now - m.lastAttack >= C.AttackCooldown then
					setState(m, "Tell", C.TellSeconds)
					-- the wind-up: arm pulled back, leaning back, timed to end as it strikes
					stopAnim(m, "Taunt")
					stopAnim(m, "Flinch", 0.05)
					local w = m.anims.WindUp
					if w then
						playAnim(m, "WindUp", 0.08, if w.Length > 0 then w.Length / C.TellSeconds else 1)
					end
				end
			else
				local gap = (g - m.pos).Magnitude - reach
				if not dashing and gap >= D.MinGap and gap <= D.MaxGap and now >= (m.nextDash or 0) then
					setState(m, "Crouch", D.Warn)
					m.nextDash = now + D.Warn + D.Seconds + D.Cooldown
				else
					local speed = if dashing then math.min(m.def.Speed * D.Mul, D.Max) else math.min(m.def.Speed * C.ChaseMul, C.ChaseMax)
					stepTo(m, g, speed, dt)
				end
			end
		else
			if m.state ~= "Idle" then
				setState(m, "Idle")
			end
			if not m.wanderTo or (m.wanderTo - m.pos).Magnitude < 0.5 then
				if rng:NextNumber() < dt * 0.4 then
					m.wanderTo = Vector2.new(rng:NextNumber(-m.area.half.X, m.area.half.X), rng:NextNumber(-m.area.half.Y, m.area.half.Y))
				end
			else
				stepTo(m, m.wanderTo, C.WanderSpeed, dt)
			end
		end
		if m.person then
			local walk, idle = m.anims.Walk, m.anims.Idle
			if walk and idle then
				if m.moving and not walk.IsPlaying then
					walk:Play(0.2)
					idle:Stop(0.2)
					stopAnim(m, "Taunt")
				elseif not m.moving and walk.IsPlaying then
					walk:Stop(0.2)
					idle:Play(0.2)
				end
			end
			-- now and then, standing about with nobody close: a "come here" beckon
			local taunt = m.anims.Taunt
			if taunt and m.state == "Idle" and not m.moving and not taunt.IsPlaying and rng:NextNumber() < dt * C.TauntChance then
				playAnim(m, "Taunt", 0.2)
			end
			place(m)
		else
			local t = now * (if m.state == "Chase" then 18 else 9)
			local shake = if m.state == "Tell" then math.sin(now * 60) * 0.12 else 0
			place(m, if m.moving then math.abs(math.sin(t)) * 0.15 else 0, if m.moving then math.sin(t) * 0.12 else shake)
		end
	end
end

local function onRequest(player: Player, action: any, model: any, aim: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if action ~= "Hit" then
		return
	end
	local m = typeof(model) == "Instance" and mutants[model :: any]
	if not m or m.state == "Beaten" then
		requestEvent:FireClient(player, "Hit", false, "gone")
		return
	end
	local gun = ShotNow.Gun(player) -- a shooter's shot: GunService checked range, sight and its own cooldown
	local now = os.clock()
	if not gun and now - (lastHit[player] or 0) < C.HitCooldown then
		return
	end
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local h = char and char:FindFirstChildOfClass("Humanoid")
	if not (r and h and h.Health > 0) then
		return
	end
	if not gun and (r.Position - m.root.Position).Magnitude > C.HitRange + reachOf(m) - C.AttackRange then
		requestEvent:FireClient(player, "Hit", false, "too far")
		return
	end
	if not gun then
		lastHit[player] = now
	end
	-- where the swing met it (the hit marker pops there) and whether that was its weak spot (server-checked)
	local at, aimed = HitMarkerService.Contact(player, m.model, aim)
	local weak = aimed and HitMarkerService.WeakHit(m.model, at)
	local dmg = GearService.Damage(player, C.PlayerHitBase)
	if weak then
		dmg *= Config.WEAK_SPOTS.Multiplier
		HitMarkerService.WeakPulse(m.model)
	end
	m.health -= dmg
	if m.state == "Latch" then
		unlatch(m) -- one hit shakes a leg biter off
	end
	HitMarkerService.Show(player, at, math.floor(dmg + 0.5), nil, weak)
	-- a knock back, away from the player (bigger on the combo finisher, CombatFeelService)
	local mine = m.area.cf:PointToObjectSpace(r.Position)
	local push = m.pos - Vector2.new(mine.X, mine.Z)
	if push.Magnitude > 0.1 then
		local CombatFeelService = require(script.Parent:WaitForChild("CombatFeelService")) :: any
		m.pos = clampToArea(m, m.pos + push.Unit * (CombatFeelService.ShoveDist(player) * 0.35))
	end
	m.awake = math.max(0, m.awake - C.HitSlowsEvolve) -- fighting it keeps it from evolving
	updateBar(m)
	if m.health <= 0 then
		beat(m, player)
		requestEvent:FireClient(player, "Hit", true, "beaten")
	else
		if m.state ~= "Tell" and m.state ~= "Chase" then
			stopAnim(m, "Taunt", 0.05)
			playAnim(m, "Flinch", 0.05)
		end
		requestEvent:FireClient(player, "Hit", true, "hit")
	end
end

function MutantService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Mutants"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	requestEvent = Instance.new("RemoteEvent")
	requestEvent.Name = "MutantRequest"
	requestEvent.Parent = remotes
	requestEvent.OnServerEvent:Connect(onRequest)
	-- Shooters (GunService): a shot that hits a mutant lands like a swing (push = the gun's Push).
	ShotNow.Register("Mutant", function(inst: Instance): Instance?
		return if mutants[inst :: any] then inst else nil
	end, function(player: Player, target: Instance, at: Vector3)
		onRequest(player, "Hit", target, at)
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastHit[p] = nil
		latchedOn[p] = nil
	end)
end

local function spawnHouseSquatters(raft: Instance)
	if not raft:IsA("Model") then
		return
	end
	local ox, oz = raft:GetAttribute("OriginX"), raft:GetAttribute("OriginZ")
	local town = (Config :: any).COASTAL_TOWN
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" or not town or not town.Houses then
		return
	end
	local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places")) :: any
	local seaY = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
	local lines = { "Raccoon", "Crab", "Soggy" }
	for idx, h in town.Houses do
		local pos = Vector3.new(ox, seaY + 1.8, oz) + Places.EAST * h.E + Places.NORTH * h.N
		local yaw = math.rad(h.Yaw or 0)
		local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
		local half = Vector2.new(math.max(4, h.W * 0.28), math.max(4, h.D * 0.28))
		local line = lines[(idx % #lines) + 1]
		MutantService.Spawn(line, if idx % 3 == 0 then 2 else 1, { cf = cf, half = half }, `house_{raft.Name}_{h.Id}`)
	end
end

function MutantService.Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= C.TickSeconds then
			tick(acc)
			acc = 0
		end
	end)
	task.spawn(function()
		local rafts = workspace:WaitForChild("Rafts", 15)
		if not rafts then
			return
		end
		rafts.ChildAdded:Connect(function(r)
			task.delay(2, spawnHouseSquatters, r)
		end)
		for _, r in rafts:GetChildren() do
			task.spawn(spawnHouseSquatters, r)
		end
	end)
	-- Studio test hook: ServerStorage.MutantDebug:Invoke(line, stage, cframe) spawns one on a 20x20 area there.
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "MutantDebug"
		hook.OnInvoke = function(line: string, stage: number, cf: CFrame)
			return MutantService.Spawn(line, stage, { cf = cf, half = Vector2.new(9, 9) }, "debug")
		end
		hook.Parent = game:GetService("ServerStorage")
	end
end

return MutantService
