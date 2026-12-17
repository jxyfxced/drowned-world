--!strict
-- Props and actors for cutscene shots (Cutscenes Shot.Set; the opening movie, Config.STORY_OPENING). Client only,
-- looks only: Cutscene.client calls Build(name, folder, anchor, at, seconds) when a shot starts and destroys the folder
-- when it ends. Actors are a copy of YOUR character playing a Studio AI animation (Config.CUTSCENE_ANIMS), so the
-- movie is about you. Everything else is simple parts, moved with tweens over the shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LookRetry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookRetry"))
local TownWide = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownWide"))
local DolphinLook = require(script.Parent:WaitForChild("DolphinLook"))
local TreeLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TreeLook"))
local JointUtil = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("JointUtil"))

local player = Players.LocalPlayer
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local V = Vector3.new

local Sets = {}

-- stage: the scene's frame in world space (x right, y up, -z out to sea); marks: seconds into the scene each shot
-- starts, so a set can time what happens to the cuts.
-- t0 = os.clock() when the scene started (after() times things from it, so a slow build doesn't make them late).
type Ctx = { folder: Folder, anchor: CFrame, at: Vector3, seconds: number, stage: CFrame, marks: { number }, t0: number, wide: boolean? }

local function alive(c: Ctx): boolean
	return c.folder.Parent ~= nil
end

-- What the opening's tsunami does to a part when it reaches it (CineOpening "What the wave hits"): the builders below
-- set the kind while they build a thing (Palm, Tree, Pole, House, Strong, Fixed), part() stamps it with a group id.
local waveKind: string? = nil
local waveId = 0
local function waveTag(kind: string?)
	waveKind = kind
	if kind then
		waveId += 1
	end
end
local function part(c: Ctx, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	if waveKind then
		p:SetAttribute("WaveKind", waveKind)
		p:SetAttribute("WaveId", waveId)
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = true -- the movie camera's focus ray finds it (cinema); nothing else queries the set
	p.CanTouch = false
	local big = math.max(size.X, size.Y, size.Z)
	p.CastShadow = big >= 1.2 and big <= 300 -- real shadows from houses, cars, people (not the ground or the sea)
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = c.folder
	return p
end

local function tween(inst: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, dir or Enum.EasingDirection.InOut), goal):Play()
end

-- Top of whatever is under `pos` (not water), or the sea surface if that is higher.
local function ground(c: Ctx, pos: Vector3): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = { c.folder }
	if player.Character then
		table.insert(ex, player.Character)
	end
	rp.FilterDescendantsInstances = ex
	rp.IgnoreWater = true
	local hit = workspace:Raycast(pos + V(0, 120, 0), V(0, -260, 0), rp)
	return math.max(if hit then hit.Position.Y else SURFACE, SURFACE)
end

-- Hide or show your real character on this screen (the actor stands in your spot).
local function hideMe(c: Ctx)
	local char = player.Character
	if not char then
		return
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		end
	end
	c.folder.Destroying:Once(function()
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = 0
			end
		end
	end)
end

-- Actors -------------------------------------------------------------------------------------------------------------

-- Play Config.CUTSCENE_ANIMS[anim] on an actor, stopping what it played before.
local function play(model: Model, anim: string, looped: boolean?, speed: number?)
	local h = model:FindFirstChildOfClass("Humanoid")
	local id = (Config.CUTSCENE_ANIMS :: any)[anim]
	if not h or not id then
		return
	end
	local animator = h:FindFirstChildOfClass("Animator") or Instance.new("Animator", h)
	for _, t in (animator :: Animator):GetPlayingAnimationTracks() do
		t:Stop(0.25)
	end
	local a = Instance.new("Animation")
	a.AnimationId = "rbxassetid://" .. id
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(a)
	end)
	if ok and track then
		track.Looped = if looped == nil then true else looped
		-- loops start at a random point and run at a slightly different speed, so a crowd never moves in step
		local loop = track.Looped
		track:Play(0.25, 1, speed or (if loop then 0.9 + math.random() * 0.2 else 1))
		if loop then
			task.defer(function()
				if track.Length > 0 then
					track.TimePosition = math.random() * track.Length
				end
			end)
		end
	end
end

local function upOf(model: Model): number
	local h = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local r = model:FindFirstChild("HumanoidRootPart") :: BasePart
	return h.HipHeight + r.Size.Y / 2
end

-- Stand an actor with its feet at `feet`, facing the point `face` (world); `drop` lowers it (sitting).
local function put(model: Model, feet: Vector3, face: Vector3, drop: number?)
	local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if r then
		local y = feet.Y + upOf(model) - (drop or 0)
		local want = CFrame.lookAt(V(feet.X, y, feet.Z), V(face.X, y, face.Z))
		-- Move the whole model, not only the root: code-built hats and props are held by WeldConstraints, which keep
		-- the gap they had when the model enters the world (moving only the root left them behind).
		model:PivotTo(want * r.CFrame:ToObjectSpace(model:GetPivot()))
		r.CFrame = want
	end
end

-- A copy of your character (you play yourself), standing at `feet` facing `face`, playing `anim`.
local function actor(c: Ctx, feet: Vector3, face: Vector3, anim: string?): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and hum and root) then
		return nil
	end
	char.Archivable = true
	local ok, copy = pcall(function()
		return char:Clone()
	end)
	if not ok or not copy then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ForceField") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.LocalTransparencyModifier = 0
		end
	end
	for _, d in copy:GetChildren() do -- tools and held gear stay out of the movie
		if d:IsA("Tool") or d:GetAttribute("GearLook") ~= nil or d.Name == "JobOutfit" then
			d:Destroy()
		end
	end
	local h = copy:FindFirstChildOfClass("Humanoid") :: Humanoid
	local r = copy:FindFirstChild("HumanoidRootPart") :: BasePart
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.PlatformStand = true
	r.Anchored = true
	copy.Name = "Actor"
	put(copy, feet, face)
	copy.Parent = c.folder
	if anim then
		play(copy, anim, anim ~= "Wake")
	end
	return copy
end

-- A townsperson: a copy of you with other colours and no accessories (no outside models needed).
local function npc(c: Ctx, feet: Vector3, face: Vector3, skin: Color3, shirt: Color3, pants: Color3, anim: string?, hat: Color3?): Model?
	local m = actor(c, feet, face, anim)
	if not m then
		return nil
	end
	m.Name = "Townsperson"
	for _, d in m:GetChildren() do
		if d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") then
			d:Destroy()
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Parent == m then
			local n = d.Name
			d.Color = if n == "Head" or string.find(n, "Hand") or string.find(n, "Arm") then skin
				elseif string.find(n, "Torso") then shirt
				else pants
			d.Material = Enum.Material.SmoothPlastic
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
		end
	end
	local head = m:FindFirstChild("Head") :: BasePart?
	if head and not head:FindFirstChildOfClass("Decal") then -- the head lost its painted face with its texture
		local f = Instance.new("Decal")
		f.Name = "face"
		f.Texture = "rbxasset://textures/face.png"
		f.Face = Enum.NormalId.Front
		f.Parent = head
	end
	if head and hat then
		local cap = Instance.new("Part")
		cap.Size = V(1.3, 0.5, 1.3)
		cap.Color = hat
		cap.CanCollide = false
		cap.Massless = true
		cap.CFrame = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.15, 0)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = head, cap
		w.Parent = cap
		cap.Parent = m
	end
	return m
end

-- Something held in an actor's right hand.
local function hold(model: Model?, size: Vector3, color: Color3, mat: Enum.Material?): Part?
	local hand = model and model:FindFirstChild("RightHand") :: BasePart?
	if not (model and hand) then
		return nil
	end
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.Massless = true
	p.CFrame = hand.CFrame * CFrame.new(0, -size.Y / 2, 0)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = hand, p
	w.Parent = p
	p.Parent = model
	return p
end

local function sign(c: Ctx, size: Vector3, cf: CFrame, color: Color3, text: string, textColor: Color3)
	local p = part(c, size, cf, color)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.Parent = p
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = textColor
		t.Parent = g
	end
	return p
end

-- A Studio AI mesh (id + texture), loaded once and cloned.
local meshCache: { [string]: MeshPart | false } = {}
local function mesh(id: string, tex: string): MeshPart?
	if meshCache[id] == nil then
		local ok, m = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. id), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and m then
			m.TextureContent = Content.fromUri("rbxassetid://" .. tex)
			m.Anchored = true
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			meshCache[id] = m
		else
			meshCache[id] = false
			LookRetry.Later("Set" .. id, function() -- try again later (a new asset can still be processing)
				if meshCache[id] == false then
					meshCache[id] = nil
				end
			end)
		end
	end
	local m = meshCache[id]
	return if m then m:Clone() else nil
end

-- Run fn `seconds` into the scene (counted from its start, not from now).
local function after(c: Ctx, seconds: number, fn: () -> ())
	task.delay(math.max(seconds - (os.clock() - c.t0), 0), function()
		if alive(c) then
			fn()
		end
	end)
end

-- Stage space -> world. In the Town set (c.wide) x is spread to the wide street (TownWide).
local function S(c: Ctx, x: number, y: number, z: number): Vector3
	if c.wide then
		x = TownWide.X(x, z)
	end
	return c.stage * V(x, y, z)
end

-- Stage space CFrame (x, y, z); same widening as S.
local function SC(c: Ctx, x: number, y: number, z: number): CFrame
	if c.wide then
		x = TownWide.X(x, z)
	end
	return c.stage * CFrame.new(x, y, z)
end

local function mark(c: Ctx, i: number): number
	return c.marks[i] or 0
end

local function seaY(c: Ctx): number
	return SURFACE - c.stage.Position.Y
end

-- A part in stage space (centre x, y, z), turned `ry` radians round its up axis.
local function box(c: Ctx, size: Vector3, x: number, y: number, z: number, color: Color3, mat: Enum.Material?, ry: number?, shape: Enum.PartType?): Part
	if c.wide then
		if size.X >= 4 and (ry or 0) == 0 and not shape then
			-- a road, sidewalk or wall strip: stretch its edges with the street
			local a, b = TownWide.X(x - size.X / 2, z), TownWide.X(x + size.X / 2, z)
			size = V(b - a, size.Y, size.Z)
			x = (a + b) / 2
		else
			x = TownWide.X(x, z)
		end
	end
	return part(c, size, c.stage * CFrame.new(x, y, z) * CFrame.Angles(0, ry or 0, 0), color, mat, shape)
end

-- The Deepwell rig out at sea at `base` (world, on the water): the Studio AI rig (Config.CUTSCENE_RIG_MESH), plain
-- parts if it can't load, the DEEPWELL sign and a gas flare. Returns the flare.
local function rig(c: Ctx, base: Vector3): BasePart
	local yellow, red, white = Color3.fromRGB(250, 200, 40), Color3.fromRGB(220, 60, 50), Color3.fromRGB(240, 240, 240)
	local toShore = V(c.stage.Position.X - base.X, 0, c.stage.Position.Z - base.Z).Unit
	local look = Config.CUTSCENE_RIG_MESH
	local body = mesh(look[1], look[2])
	if body and alive(c) then
		body.Size = look[3]
		body.CFrame = CFrame.lookAt(base + V(0, look[3].Y / 2 - 3, 0), base + V(0, look[3].Y / 2 - 3, 0) + toShore)
		body.Parent = c.folder
	else
		for _, x in { -9, 9 } do
			for _, z in { -9, 9 } do
				part(c, V(26, 3, 3), CFrame.new(base + V(x, 3, z)) * CFrame.Angles(0, 0, math.rad(90)), yellow, Enum.Material.Metal, Enum.PartType.Cylinder)
			end
		end
		part(c, V(26, 2, 26), CFrame.new(base + V(0, 16, 0)), Color3.fromRGB(110, 115, 125), Enum.Material.DiamondPlate)
		for i = 0, 5 do
			part(c, V(4 - i * 0.4, 4, 4 - i * 0.4), CFrame.new(base + V(0, 19 + i * 4, 0)), if i % 2 == 0 then red else white, Enum.Material.Metal)
		end
	end
	sign(c, V(12, 3, 0.4), CFrame.lookAt(base + V(0, 23.5, 0) + toShore * 14.6, base + V(0, 23.5, 0) + toShore * 20), Color3.fromRGB(30, 60, 120), "DEEPWELL", Color3.fromRGB(255, 220, 80))
	part(c, V(14, 0.8, 0.8), CFrame.new(base + V(17, 18, 0)), yellow, Enum.Material.Metal)
	local flame = part(c, V(2.4, 3.4, 2.4), CFrame.new(base + V(24.5, 19.5, 0)), Color3.fromRGB(255, 150, 40), Enum.Material.Neon, Enum.PartType.Ball)
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 12
	fire.Parent = flame
	return flame
end

-- The quake out at sea: the rig's flare bursts and the sea boils round it.
local function burst(c: Ctx, base: Vector3, flame: BasePart)
	local boom = part(c, V(4, 4, 4), CFrame.new(base + V(0, 10, 0)), Color3.fromRGB(255, 170, 60), Enum.Material.Neon, Enum.PartType.Ball)
	tween(boom, 1.2, { Size = V(60, 60, 60), Transparency = 1 }, Enum.EasingStyle.Quad)
	flame.Size = V(8, 10, 8)
	local foam = part(c, V(1, 10, 10), CFrame.new(base + V(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 250, 255), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	tween(foam, 3, { Size = V(1, 120, 120) }, Enum.EasingStyle.Quad)
	local boil = Instance.new("ParticleEmitter")
	boil.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255))
	boil.Rate = 80
	boil.Lifetime = NumberRange.new(1, 2)
	boil.Speed = NumberRange.new(10, 22)
	boil.SpreadAngle = Vector2.new(40, 40)
	boil.Size = NumberSequence.new(3, 7)
	boil.Transparency = NumberSequence.new(0.2, 1)
	boil.Parent = foam
end

-- Town pieces (stage space; street level y = 0) ------------------------------------------------------------------------

local WHITE = Color3.fromRGB(245, 245, 240)
local GLASS = Color3.fromRGB(150, 205, 235)
local PHONE = Color3.fromRGB(30, 30, 36)
local BALLOONS = { Color3.fromRGB(255, 80, 90), Color3.fromRGB(255, 210, 60), Color3.fromRGB(80, 200, 255), Color3.fromRGB(120, 230, 120), Color3.fromRGB(200, 120, 255) }
-- Townspeople's colours: skin, shirt, trousers.
local LOOKS = {
	{ Color3.fromRGB(234, 192, 160), Color3.fromRGB(240, 90, 90), Color3.fromRGB(60, 70, 120) },
	{ Color3.fromRGB(150, 100, 70), Color3.fromRGB(255, 200, 60), Color3.fromRGB(240, 240, 240) },
	{ Color3.fromRGB(196, 140, 100), Color3.fromRGB(80, 180, 230), Color3.fromRGB(70, 60, 50) },
	{ Color3.fromRGB(120, 80, 56), Color3.fromRGB(120, 210, 120), Color3.fromRGB(40, 80, 140) },
	{ Color3.fromRGB(226, 180, 150), Color3.fromRGB(255, 150, 200), Color3.fromRGB(90, 90, 100) },
	{ Color3.fromRGB(170, 120, 90), Color3.fromRGB(255, 140, 50), Color3.fromRGB(50, 50, 60) },
}

-- A real actor for a cast name: a Model with that name in ReplicatedStorage.CutsceneActors (Humanoid +
-- HumanoidRootPart): ActorService builds them from NpcLooks (Roblox bodies in catalog clothes, hair and faces).
local function realActor(c: Ctx, name: string, feet: Vector3, face: Vector3, anim: string?): Model?
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("CutsceneActors")
	local src = folder and folder:FindFirstChild(name)
	if not (src and src:IsA("Model") and src:FindFirstChildOfClass("Humanoid") and src:FindFirstChild("HumanoidRootPart")) then
		return nil
	end
	local m = (src :: Model):Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	local h = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.PlatformStand = true
	local r = m:FindFirstChild("HumanoidRootPart") :: BasePart
	r.Anchored = true
	put(m, feet, face)
	m.Parent = c.folder
	if anim then
		play(m, anim, true)
	end
	return m
end

-- The look of a helper you meet later at sea (Config.CAMP.Helpers), so the townspeople in the movie are the same
-- people you find again.
local function helperLook(name: string): any
	for _, h in (Config.CAMP :: any).Helpers do
		if h.Name == name then
			return h
		end
	end
	return nil
end

-- A townsperson in stage space with feet at (x, y, z), facing (fx, fz); isKid = a smaller child. `name` = a cast name:
-- a real actor model if there is one, else a helper's colours, else LOOKS[look].
local function townie(c: Ctx, x: number, y: number, z: number, fx: number, fz: number, look: number, anim: string?, isKid: boolean?, name: string?): Model?
	local feet, at = S(c, x, y, z), S(c, fx, y, fz)
	-- Never the same person twice in one shot (brother A 2026-12-10: "there shouldn't be 2 of the same female,
	-- always 1 of the same person"): a name already standing here is skipped, and townspeople take the next unused
	-- look; when all six are out, nobody extra is added.
	local used = (c :: any).usedPeople
	if not used then
		used = {}
		;(c :: any).usedPeople = used
	end
	if name and used[name] then
		return nil
	end
	local m = if name then realActor(c, name, feet, at, anim) else nil
	local sized = m ~= nil and name ~= nil -- a named actor already has its own size (NpcLooks Scale)
	if m and name then
		used[name] = true
	end
	if not m then
		-- no named actor: a dressed townsperson (NpcLooks Townie1..6, built by ActorService), each only once
		local pick: string? = nil
		for i = 0, 5 do
			local t = "Townie" .. ((look - 1 + i) % 6 + 1)
			if not used[t] then
				pick = t
				break
			end
		end
		if not pick then
			return nil
		end
		m = realActor(c, pick, feet, at, anim)
		if m then
			used[pick] = true
		end
	end
	if not m then
		local h = if name then helperLook(name) else nil
		if h then
			m = npc(c, feet, at, h.Skin, h.Shirt, h.Pants, anim, h.HatColor)
		else
			local l = LOOKS[(look - 1) % #LOOKS + 1]
			m = npc(c, feet, at, l[1], l[2], l[3], anim)
		end
	end
	if m and name then
		m.Name = name
	end
	if m and isKid and not sized then
		pcall(function()
			m:ScaleTo(0.65)
		end)
		put(m, S(c, x, y, z), S(c, fx, y, fz))
	end
	return m
end

-- Walk / run an actor to stage (x, y, z) over `seconds`; returns the tween (Cancel stops it where it is). A new
-- move or face() stops the actor's last move first, so a late tween never turns it back.
local moving: { [Model]: Tween } = {}
local function move(c: Ctx, m: Model?, x: number, y: number, z: number, seconds: number, anim: string, speed: number?): Tween?
	local r = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (m and r) then
		return nil
	end
	if moving[m] then
		moving[m]:Cancel()
	end
	local feet = S(c, x, y, z)
	local goal = V(feet.X, feet.Y + upOf(m), feet.Z)
	local flat = V(goal.X - r.Position.X, 0, goal.Z - r.Position.Z)
	if flat.Magnitude > 0.1 then
		r.CFrame = CFrame.lookAt(r.Position, r.Position + flat)
	end
	play(m, anim, true, speed or 1)
	local ahead = if flat.Magnitude > 0.1 then flat else r.CFrame.LookVector
	local t = TweenService:Create(r, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(goal, goal + ahead) })
	t:Play()
	moving[m] = t
	t.Completed:Once(function()
		if moving[m] == t then
			moving[m] = nil
		end
	end)
	return t
end

-- Turn an actor where it stands to face stage point (fx, fz).
local function face(c: Ctx, m: Model?, fx: number, fz: number)
	local r = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if m and moving[m] then
		moving[m]:Cancel()
		moving[m] = nil
	end
	if r then
		local p = S(c, fx, 0, fz)
		r.CFrame = CFrame.lookAt(r.Position, V(p.X, r.Position.Y, p.Z))
	end
end

-- A balloon on a string. While tied, the string runs from tie() (a hand) up to the balloon, which bobs a little;
-- set b.free = true (someone let go) and it floats away, the string hanging under it. Never a free balloon for no reason.
type Balloon = { free: boolean, kick: Vector3?, rise: number? }
local function balloon(c: Ctx, color: Color3, tie: () -> Vector3?, lift: Vector3): Balloon
	local b: Balloon = { free = false }
	local ball = part(c, V(1.5, 1.8, 1.5), CFrame.new(), color, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	local str = part(c, V(0.05, 0.05, 1), CFrame.new(), WHITE)
	ball.Transparency, str.Transparency = 1, 1
	local pos: Vector3? = nil
	local seed = math.random() * 10
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		if not alive(c) then
			conn:Disconnect()
			return
		end
		local t = os.clock() + seed
		local low: Vector3
		if b.free and pos then
			-- a fling (kick) shoots it off fast and fades; then it drifts up at its own speed
			local kick = b.kick or Vector3.zero
			pos += (V(math.sin(t) * 0.8, b.rise or 5, math.cos(t * 0.7) * 0.8) + kick) * dt
			if b.kick then
				b.kick = kick * math.exp(-dt * 2.4)
			end
			low = (pos :: Vector3) - V(math.sin(t * 2) * 0.4, lift.Y, 0)
		else
			local p = tie()
			if not p then
				return
			end
			low = p
			local goal = p + lift + V(math.sin(t * 1.3) * 0.25, math.sin(t * 0.9) * 0.15, math.cos(t * 1.1) * 0.25)
			pos = if pos then pos:Lerp(goal, math.min(dt * 6, 1)) else goal
		end
		local at = pos :: Vector3
		ball.CFrame = CFrame.new(at)
		ball.Transparency, str.Transparency = 0, 0
		local bottom = at - V(0, 0.9, 0)
		local len = math.max((bottom - low).Magnitude, 0.1)
		str.Size = V(0.05, 0.05, len)
		str.CFrame = CFrame.lookAt((bottom + low) / 2, bottom)
	end)
	return b
end

local function handOf(m: Model?): () -> Vector3?
	local hand = m and m:FindFirstChild("RightHand") :: BasePart?
	return function()
		return if hand and hand.Parent then hand.Position - V(0, 0.2, 0) else nil
	end
end

-- A detailed smartphone in an actor's hand (dark metallic body + glowing screen + camera bezel, zero plain white block).
local phones: { [Model]: BasePart } = {}
local function phone(m: Model?)
	local p = hold(m, V(0.42, 0.78, 0.08), Color3.fromRGB(32, 36, 44))
	if m and p then
		p.Material = Enum.Material.Metal
		local scr = Instance.new("Part")
		scr.Name = "Screen"
		scr.Size = V(0.36, 0.68, 0.02)
		scr.Color = Color3.fromRGB(140, 210, 255)
		scr.Material = Enum.Material.Neon
		scr.Anchored, scr.CanCollide, scr.CanTouch, scr.CanQuery, scr.Massless = false, false, false, false, true
		scr.CFrame = p.CFrame * CFrame.new(0, 0, -0.045)
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = p, scr, CFrame.new(0, 0, -0.045)
		w.Parent = scr
		scr.Parent = p
		phones[m] = p
	end
end

-- A car as one Model (pivot on the road, front = -z); place it with carAt.
local function car(c: Ctx, color: Color3, kind: number?): Model
	local m = Instance.new("Model")
	m.Name = "Car"
	m:SetAttribute("WaveKind", "Car")
	local look = Config.CUTSCENE_CARS[((kind or 1) - 1) % #Config.CUTSCENE_CARS + 1]
	local body = look and mesh(look.Mesh, look.Texture)
	if body then -- a Studio AI car (front = -z, wheels on the ground)
		body.Size = look.Size
		body.CastShadow = true
		body.CanQuery = true
		body.CFrame = CFrame.new(0, look.Size.Y / 2, 0) * CFrame.Angles(0, look.Yaw, 0)
		body.Parent = m
		m.WorldPivot = CFrame.new()
		m.Parent = c.folder
		return m
	end
	local function add(size: Vector3, pos: Vector3, col: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
		local p = part(c, size, CFrame.new(pos), col, mat, shape)
		p.Parent = m
		return p
	end
	add(V(4.6, 1.5, 9), V(0, 1.35, 0), color)
	add(V(4.2, 1.4, 4.8), V(0, 2.8, 0.5), color)
	add(V(4.3, 0.9, 4.9), V(0, 2.9, 0.5), GLASS, Enum.Material.Glass)
	for _, x in { -2.15, 2.15 } do
		for _, z in { -2.9, 2.9 } do
			add(V(0.7, 1.7, 1.7), V(x, 0.85, z), Color3.fromRGB(35, 35, 40), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		end
		add(V(0.9, 0.5, 0.2), V(x * 0.75, 1.5, -4.55), Color3.fromRGB(255, 250, 220), Enum.Material.Neon) -- headlights
		add(V(0.9, 0.5, 0.2), V(x * 0.75, 1.5, 4.55), Color3.fromRGB(200, 40, 40), Enum.Material.Neon) -- tail lights
	end
	m.WorldPivot = CFrame.new()
	m.Parent = c.folder
	return m
end

local function carAt(c: Ctx, m: Model, x: number, z: number, ry: number)
	m:PivotTo(SC(c, x, 0.1, z) * CFrame.Angles(0, ry, 0))
end

-- A leafy Blender tree (TreeLook) as loose parts in the set, tagged like part() does (the wave bends / snaps it).
-- False when the model isn't there: the caller builds its old parts.
local function leafy(c: Ctx, kind: string, cf: CFrame, height: number): boolean
	if not (Config :: any).TREE_USE.Cutscene then
		return false
	end
	local m = TreeLook.Place(kind, cf, height, nil, 2)
	if not m then
		return false
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			if waveKind then
				p:SetAttribute("WaveKind", waveKind)
				p:SetAttribute("WaveId", waveId)
			end
			p.CanQuery = true -- the movie camera's focus ray finds it
			p.Parent = c.folder
		end
	end
	m:Destroy()
	return true
end

local function palm(c: Ctx, x: number, y: number, z: number, seed: number)
	waveTag("Palm")
	local rng = Random.new(seed)
	local base = SC(c, x, y, z) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), rng:NextNumber(0, 6.28), rng:NextNumber(-0.08, 0.08))
	if leafy(c, "Palm", base, 17) then
		waveTag(nil)
		return
	end
	part(c, V(0.9, 13, 0.9), base * CFrame.new(0, 6.5, 0), Color3.fromRGB(150, 110, 70), Enum.Material.Wood)
	local crown = base * CFrame.new(0, 13, 0)
	for i = 1, 7 do
		part(c, V(1.5, 0.2, 6.5), crown * CFrame.Angles(0, i / 7 * math.pi * 2, 0) * CFrame.Angles(-0.4, 0, 0) * CFrame.new(0, 0, -3), Color3.fromRGB(70, 175, 70))
	end
	for i = 1, 3 do
		part(c, V(0.8, 0.8, 0.8), crown * CFrame.Angles(0, i * 2.1, 0) * CFrame.new(0, -0.5, -0.6), Color3.fromRGB(120, 85, 45), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
	waveTag(nil)
end

local function lamp(c: Ctx, x: number, y: number, z: number, armX: number)
	waveTag("Pole")
	local metal = Color3.fromRGB(70, 90, 110)
	box(c, V(0.4, 12, 0.4), x, y + 6, z, metal, Enum.Material.Metal)
	box(c, V(math.abs(armX), 0.3, 0.3), x + armX / 2, y + 12, z, metal, Enum.Material.Metal)
	box(c, V(1.4, 0.6, 0.9), x + armX, y + 11.7, z, Color3.fromRGB(255, 245, 210))
	waveTag(nil)
end

-- A shop on Palm Street: side = 1 (right of the street) or -1, its front on the sidewalk (|x| = 12).
local FLOWERS = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 210, 60), Color3.fromRGB(250, 250, 250), Color3.fromRGB(200, 110, 255) }
-- A box of flowers at (x, y, z), length `len` along z.
local function planter(c: Ctx, x: number, y: number, z: number, len: number)
	box(c, V(1.1, 0.8, len), x, y + 0.4, z, Color3.fromRGB(150, 100, 70), Enum.Material.WoodPlanks)
	box(c, V(0.9, 0.3, len - 0.2), x, y + 0.85, z, Color3.fromRGB(70, 150, 60), Enum.Material.LeafyGrass)
	for i = 0, math.floor(len / 0.7) - 1 do
		box(c, V(0.45, 0.45, 0.45), x + (i % 2 - 0.5) * 0.4, y + 1.15, z - len / 2 + 0.45 + i * 0.7, FLOWERS[i % #FLOWERS + 1], Enum.Material.SmoothPlastic, nil, Enum.PartType.Ball)
	end
end

-- A shop at the bottom of Palm Street (side = 1 right, -1 left), its front to the street: plaster walls on a brick
-- base, a framed shop window, a glass door, a striped awning, its sign, a cornice and a flower box; plus what that
-- shop has outside (surfboards, a giant cone, an OPEN light, a fish sign).
local function shop(c: Ctx, side: number, z: number, wall: Color3, awning: Color3, name: string)
	waveTag("Strong")
	local fx = side * 11.9 -- the front wall
	local out = -side -- towards the street
	box(c, V(16, 20, 16), side * 20, 10, z, wall, Enum.Material.Plaster) -- two storeys: the shop, a flat above
	box(c, V(16.8, 0.9, 16.8), side * 20, 20.45, z, awning) -- cornice
	box(c, V(0.3, 0.5, 16.2), fx + out * 0.1, 12.4, z, WHITE) -- floor band between the storeys
	for _, dz in { -4.5, 0, 4.5 } do -- the flat's windows, with sills
		box(c, V(0.3, 3.6, 2.6), fx, 16, z + dz, GLASS, Enum.Material.Glass)
		box(c, V(0.6, 0.3, 3), fx + out * 0.2, 14.1, z + dz, WHITE)
	end
	box(c, V(0.4, 1.4, 16), fx + out * 0.15, 1.2, z, Color3.fromRGB(170, 95, 75), Enum.Material.Brick) -- brick base
	box(c, V(0.3, 5, 8), fx, 4.2, z + 2.5, GLASS, Enum.Material.Glass) -- shop window
	for _, dz in { -4.1, 0, 4.1 } do
		box(c, V(0.4, 5.2, 0.3), fx + out * 0.1, 4.2, z + 2.5 + dz, WHITE)
	end
	for _, y in { 1.55, 6.85 } do
		box(c, V(0.5, 0.3, 8.6), fx + out * 0.12, y, z + 2.5, WHITE)
	end
	box(c, V(0.3, 7, 3.2), fx, 3.5, z - 4.5, Color3.fromRGB(110, 80, 60), Enum.Material.Wood) -- door
	box(c, V(0.35, 3.6, 2), fx + out * 0.03, 4.4, z - 4.5, GLASS, Enum.Material.Glass)
	box(c, V(0.4, 0.3, 0.5), fx + out * 0.2, 3.4, z - 3.4, Color3.fromRGB(230, 190, 60), Enum.Material.Metal) -- handle
	box(c, V(0.5, 0.5, 0.5), fx + out * 0.4, 7.6, z - 4.5, Color3.fromRGB(255, 240, 200), Enum.Material.Neon, nil, Enum.PartType.Ball) -- porch light
	local tilt = SC(c, side * 10.5, 8.6, z) * CFrame.Angles(0, 0, side * math.rad(18))
	for i = 0, 7 do -- striped awning
		part(c, V(3.2, 0.3, 2), tilt * CFrame.new(0, 0, -7 + i * 2), if i % 2 == 0 then awning else WHITE, Enum.Material.Fabric)
	end
	part(c, V(0.2, 0.6, 16), tilt * CFrame.new(side * -1.6, -0.35, 0), awning, Enum.Material.Fabric) -- valance
	sign(c, V(12, 2.4, 0.4), CFrame.lookAt(S(c, fx + out * 0.2, 10.5, z), S(c, 0, 10.5, z)), WHITE, name, awning)
	planter(c, fx + out * 0.8, 0.5, z + 2.5, 7.4)
	if name == "SURF SHOP" then
		for i, col in { Color3.fromRGB(255, 120, 60), Color3.fromRGB(60, 190, 230), Color3.fromRGB(255, 220, 60) } do
			part(c, V(0.25, 6, 1.5), SC(c, fx + out * 0.6, 3.4, z + 8.6 + (i - 2) * 1.7) * CFrame.Angles(0, 0, side * math.rad(8)), col, Enum.Material.SmoothPlastic)
		end
	elseif name == "ICE CREAM" then
		part(c, V(4, 2.2, 2.2), SC(c, side * 20, 22.6, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(225, 175, 105), Enum.Material.Wood, Enum.PartType.Cylinder)
		box(c, V(3.4, 3.4, 3.4), side * 20, 25.4, z, Color3.fromRGB(255, 160, 200), Enum.Material.SmoothPlastic, nil, Enum.PartType.Ball)
		box(c, V(0.8, 0.8, 0.8), side * 20, 27.3, z, Color3.fromRGB(220, 30, 50), Enum.Material.SmoothPlastic, nil, Enum.PartType.Ball)
	elseif name == "DINER" then
		box(c, V(0.2, 1, 3), fx + out * 0.2, 5.2, z + 4.5, Color3.fromRGB(255, 70, 90), Enum.Material.Neon) -- OPEN light
		for _, dz in { -1.5, 1.5 } do
			box(c, V(1.4, 0.9, 1.4), fx + out * 1.6, 0.95, z + 12 + dz, Color3.fromRGB(200, 50, 50), Enum.Material.SmoothPlastic) -- cafe tables
		end
	elseif name == "BAIT & TACKLE" then
		box(c, V(1.6, 1.2, 2.2), fx + out * 1.2, 1.1, z + 9, Color3.fromRGB(240, 240, 235), Enum.Material.Plastic) -- cooler
	end
	waveTag(nil)
end

-- A house on Palm Street (side = 1 right, -1 left): front door to the street, porch, path; hedges (or a white picket
-- fence) along the sidewalk with a gap at the path.
local function house(c: Ctx, side: number, z: number, wall: Color3, roofCol: Color3, picket: boolean?)
	waveTag(if picket then "Strong" else "House") -- your home stands (Mom is on its porch); the rest wash away
	local cx = side * 25
	local out = -side
	box(c, V(14, 10, 14), cx, 5, z, wall, Enum.Material.Plaster)
	box(c, V(14.3, 0.8, 14.3), cx, 0.4, z, Color3.fromRGB(190, 185, 175), Enum.Material.Concrete) -- foundation
	part(c, V(10.6, 10.6, 15.2), SC(c, cx, 10, z) * CFrame.Angles(0, 0, math.rad(45)), roofCol, Enum.Material.ClayRoofTiles)
	box(c, V(1.6, 4, 1.6), cx - side * 3, 15, z + 4.5, Color3.fromRGB(170, 95, 75), Enum.Material.Brick) -- chimney
	box(c, V(0.3, 7, 3.4), side * 17.9, 3.6, z, WHITE, Enum.Material.Wood)
	box(c, V(0.4, 0.4, 0.4), side * 17.9 + out * 0.25, 3.4, z + 1.1, Color3.fromRGB(230, 190, 60), Enum.Material.Metal, nil, Enum.PartType.Ball)
	for _, dz in { -4.5, 4.5 } do
		box(c, V(0.3, 3, 3), side * 17.9, 5.5, z + dz, GLASS, Enum.Material.Glass)
		box(c, V(0.4, 3.2, 0.25), side * 17.9 + out * 0.05, 5.5, z + dz, WHITE) -- window cross
		box(c, V(0.4, 0.25, 3.2), side * 17.9 + out * 0.05, 5.5, z + dz, WHITE)
		for _, sz in { -1.9, 1.9 } do -- shutters
			box(c, V(0.25, 3.2, 0.9), side * 17.95 + out * 0.1, 5.5, z + dz + sz, roofCol, Enum.Material.WoodPlanks)
		end
		planter(c, side * 17.9 + out * 0.6, 3.1, z + dz, 3)
	end
	box(c, V(2.6, 0.6, 8), side * 16.6, 0.3, z, Color3.fromRGB(190, 150, 110), Enum.Material.WoodPlanks) -- porch
	part(c, V(3, 0.3, 8.6), SC(c, side * 16.5, 8, z) * CFrame.Angles(0, 0, side * math.rad(-12)), roofCol, Enum.Material.Slate) -- porch roof
	for _, dz in { -3.9, 3.9 } do
		box(c, V(0.3, 7.7, 0.3), side * 15.5, 4.2, z + dz, WHITE)
	end
	box(c, V(3.2, 0.12, 2.4), side * 13.7, 0.06, z, Color3.fromRGB(205, 200, 190), Enum.Material.Concrete) -- path
	for _, s in { -1, 1 } do
		local from, to = z + s * 1.7, z + s * 12
		local len, mid = math.abs(to - from), (from + to) / 2
		if picket then
			box(c, V(0.2, 0.3, len), side * 12.4, 2.2, mid, WHITE)
			box(c, V(0.2, 0.3, len), side * 12.4, 1.1, mid, WHITE)
			for pz = math.min(from, to), math.max(from, to), 1.1 do
				box(c, V(0.3, 2.8, 0.5), side * 12.4, 1.4, pz, WHITE)
			end
		else
			box(c, V(1.4, 2.4, len), side * 12.6, 1.2, mid, Color3.fromRGB(60, 140, 60), Enum.Material.Grass)
		end
	end
	waveTag(nil)
end

-- A plain cottage on a back street (front door to -z, toward the sea).
local function cottage(c: Ctx, x: number, z: number, wall: Color3, roofCol: Color3)
	waveTag("House")
	box(c, V(12, 9, 11), x, 4.5, z, wall, Enum.Material.Plaster)
	box(c, V(1.4, 3.5, 1.4), x + 3, 13.5, z + 2, Color3.fromRGB(170, 95, 75), Enum.Material.Brick) -- chimney
	part(c, V(9.2, 9.2, 11.8), SC(c, x, 9, z) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.rad(45)), roofCol, Enum.Material.RoofShingles)
	box(c, V(3, 6.5, 0.3), x, 3.25, z - 5.6, WHITE, Enum.Material.Wood)
	for _, dx in { -3.6, 3.6 } do
		box(c, V(2.6, 2.6, 0.3), x + dx, 5, z - 5.6, GLASS, Enum.Material.Glass)
	end
	waveTag(nil)
end

local function tree(c: Ctx, x: number, z: number, size: number)
	waveTag("Tree")
	if leafy(c, "Oak", SC(c, x, 0, z) * CFrame.Angles(0, (x * 1.7 + z) % 6.28, 0), size * 1.15) then
		waveTag(nil)
		return
	end
	box(c, V(1, size * 0.8, 1), x, size * 0.4, z, Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
	box(c, V(size, size * 0.85, size), x, size * 0.95, z, Color3.fromRGB(80, 165, 75), Enum.Material.Grass, nil, Enum.PartType.Ball)
	waveTag(nil)
end

-- Sunny Bay before the flood: Palm Street running down to the beach walk, the beach and the sea (stage -z); shops at
-- the bottom, houses further up, palms, lamps, parked cars, the Deepwell rig far out at sea. Returns the sea height.
local function town(c: Ctx): number
	local sea = -3
	box(c, V(1400, 2, 1000), 0, -1, 488, Color3.fromRGB(110, 190, 90), Enum.Material.Grass)
	box(c, V(1400, 4, 40), 0, -3.2, -55, Color3.fromRGB(240, 220, 160), Enum.Material.Sand) -- dry sand, top -1.2
	box(c, V(1400, 4, 30), 0, -3.6, -88, Color3.fromRGB(205, 185, 135), Enum.Material.Sand) -- wet sand at the water
	for x = -2048, 2048, 2048 do -- the sea (parts stop at 2048 studs, so tiles)
		for _, z in { -1100, -3148 } do
			box(c, V(2048, 4, 2048), x, sea - 2, z, Color3.fromRGB(40, 150, 200), Enum.Material.Glass)
		end
	end
	box(c, V(1400, 3, 12), 0, -1, -28, Color3.fromRGB(232, 222, 200), Enum.Material.Concrete) -- beach walk, top 0.5
	box(c, V(1400, 0.2, 10), 0, 0.05, -17, Color3.fromRGB(62, 64, 70), Enum.Material.Asphalt) -- Shore Drive
	box(c, V(14, 0.2, 1000), 0, 0.05, 488, Color3.fromRGB(62, 64, 70), Enum.Material.Asphalt) -- Palm Street
	for _, sx in { -1, 1 } do
		box(c, V(5, 1, 1000), sx * 9.5, 0, 488, Color3.fromRGB(215, 212, 205), Enum.Material.Pavement) -- sidewalks, top 0.5
		box(c, V(0.5, 1.02, 1000), sx * 7.25, 0, 488, Color3.fromRGB(175, 172, 168), Enum.Material.Concrete) -- curb
	end
	-- street furniture: a fire hydrant, trash cans, a street sign and a stop sign at the corner, a bus stop
	local function hydrant(x: number, z: number)
		local red, brass = Color3.fromRGB(220, 44, 36), Color3.fromRGB(218, 178, 74)
		box(c, V(0.24, 1.4, 1.4), x, 0.52, z, red, Enum.Material.Metal, nil, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
		box(c, V(1.65, 0.9, 0.9), x, 1.35, z, red, Enum.Material.Metal, nil, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
		box(c, V(0.2, 1.15, 1.15), x, 2.2, z, red, Enum.Material.Metal, nil, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
		box(c, V(0.9, 0.7, 0.9), x, 2.4, z, red, Enum.Material.Metal, nil, Enum.PartType.Ball)
		box(c, V(0.26, 0.24, 0.26), x, 2.8, z, brass, Enum.Material.Metal)
		box(c, V(1.45, 0.38, 0.38), x, 1.6, z, red, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
		box(c, V(1.56, 0.44, 0.44), x, 1.6, z, brass, Enum.Material.Metal, nil, Enum.PartType.Cylinder)
	end
	hydrant(-7.9, 34)
	hydrant(7.9, 74)
	for _, at in { { 8.2, 27 }, { -8.2, 44 }, { 8.2, 90 } } do
		box(c, V(2, 1.3, 1.3), at[1], 1.5, at[2], Color3.fromRGB(60, 120, 80), Enum.Material.Metal, nil, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
		box(c, V(0.25, 1.45, 1.45), at[1], 2.6, at[2], Color3.fromRGB(45, 95, 60), Enum.Material.Metal, nil, Enum.PartType.Cylinder).Orientation = Vector3.new(0, 0, 90)
	end
	-- one pole on the left corner (the camera walks the right sidewalk): stop sign, street names on top
	box(c, V(0.25, 9, 0.25), -8, 5, -11.6, Color3.fromRGB(120, 125, 130), Enum.Material.Metal)
	sign(c, V(3.4, 0.6, 0.1), CFrame.lookAt(S(c, -8, 9.2, -11.6), S(c, -20, 9.2, -11.6)), Color3.fromRGB(30, 120, 60), "PALM ST", WHITE)
	sign(c, V(3.4, 0.6, 0.1), CFrame.lookAt(S(c, -8, 8.5, -11.6), S(c, -8, 8.5, -30)), Color3.fromRGB(30, 120, 60), "SHORE DR", WHITE)
	sign(c, V(2, 2, 0.12), CFrame.lookAt(S(c, -8, 6.6, -11.6), S(c, -8, 6.6, 0)), Color3.fromRGB(210, 30, 40), "STOP", WHITE)
	-- the bus stop on the right sidewalk: a bench under a little roof
	for _, dz in { -2.2, 2.2 } do
		box(c, V(0.25, 5, 0.25), 11.4, 3, 60 + dz, Color3.fromRGB(120, 125, 130), Enum.Material.Metal)
	end
	box(c, V(2.2, 0.25, 5.2), 10.6, 5.6, 60, Color3.fromRGB(40, 120, 200), Enum.Material.Metal)
	box(c, V(1, 0.3, 4), 11, 1.4, 60, Color3.fromRGB(150, 100, 70), Enum.Material.WoodPlanks)
	sign(c, V(1.6, 1.6, 0.12), CFrame.lookAt(S(c, 11.4, 6.5, 62.6), S(c, 11.4, 6.5, 0)), Color3.fromRGB(40, 120, 200), "BUS", WHITE)
	for x = -120, 120, 10 do
		if math.abs(x) > 8 then
			box(c, V(4, 0.06, 0.4), x, 0.18, -17, Color3.fromRGB(250, 210, 60))
		end
	end
	for z = -8, 260, 10 do
		box(c, V(0.4, 0.06, 4), 0, 0.18, z, Color3.fromRGB(250, 210, 60))
	end
	for x = -6.5, 6.5, 1 do -- crosswalk from Palm Street to the beach walk (spread over the wide street)
		box(c, V(1.1, 0.06, 9), x, 0.18, -17, WHITE)
	end
	-- Weathered coastal timber seawall railing along the beach walk (replacing raw smooth white blocks)
	local railWood = Color3.fromRGB(168, 134, 96)
	local postWood = Color3.fromRGB(112, 82, 54)
	for x = -60, 60, 6 do
		box(c, V(0.45, 3.2, 0.45), x, 2.0, -33.6, postWood, Enum.Material.Wood)
	end
	box(c, V(122, 0.35, 0.42), 0, 3.45, -33.6, railWood, Enum.Material.WoodPlanks)
	for _, x in { -48, -34, 20, 34, 48 } do -- benches facing the sea
		box(c, V(5, 0.3, 1.4), x, 1.6, -31.8, Color3.fromRGB(150, 100, 70), Enum.Material.WoodPlanks)
		box(c, V(5, 1.2, 0.25), x, 2.5, -31.1, Color3.fromRGB(150, 100, 70), Enum.Material.WoodPlanks)
		for _, dx in { -2, 2 } do
			box(c, V(0.3, 1.1, 1.4), x + dx, 1, -31.8, Color3.fromRGB(70, 75, 80), Enum.Material.Metal)
		end
	end
	box(c, V(122, 0.24, 0.26), 0, 2.1, -33.6, railWood, Enum.Material.WoodPlanks)
	box(c, V(4, 0.6, 1.2), 70, -0.3, -35, Color3.fromRGB(232, 222, 200), Enum.Material.Concrete)
	-- the fun day banner over the beach walk (story clue: Deepwell's party that day)
	for _, x in { -13.5, 13.5 } do
		box(c, V(0.5, 14, 0.5), x, 7.5, -23, Color3.fromRGB(70, 90, 110), Enum.Material.Metal)
	end
	sign(c, V(26.5, 2.6, 0.2), CFrame.lookAt(S(c, 0, 13, -23), S(c, 0, 13, 0)), Color3.fromRGB(40, 110, 220), "DEEPWELL FAMILY FUN DAY · MARCH 14", Color3.fromRGB(255, 230, 90))
	-- shops at the bottom of Palm Street, houses further up (yours: the yellow one with the white fence, right, z 100)
	shop(c, -1, -2, Color3.fromRGB(255, 205, 220), Color3.fromRGB(230, 70, 120), "ICE CREAM")
	shop(c, -1, 16, Color3.fromRGB(190, 225, 240), Color3.fromRGB(40, 110, 170), "BAIT & TACKLE")
	shop(c, 1, -2, Color3.fromRGB(255, 225, 160), Color3.fromRGB(240, 120, 40), "SURF SHOP")
	shop(c, 1, 16, Color3.fromRGB(235, 240, 235), Color3.fromRGB(200, 50, 50), "DINER")
	local SHORE_NAMES = { "CAFE", "GIFTS", "HOTEL", "TACOS", "ARCADE", "PIZZA", "SWIM SHOP", "FUDGE" }
	local walls = { Color3.fromRGB(170, 220, 230), Color3.fromRGB(255, 200, 170), Color3.fromRGB(200, 230, 180), Color3.fromRGB(240, 210, 240), Color3.fromRGB(250, 240, 220) }
	local roofs = { Color3.fromRGB(190, 90, 70), Color3.fromRGB(70, 110, 160), Color3.fromRGB(120, 90, 70) }
	local n = 0
	for z = 52, 196, 24 do
		for _, side in { -1, 1 } do
			n += 1
			if side == 1 and z == 100 then
				house(c, 1, 100, Color3.fromRGB(255, 225, 110), Color3.fromRGB(190, 90, 70), true) -- your home
			else
				house(c, side, z, walls[n % #walls + 1], roofs[n % #roofs + 1])
			end
		end
	end
	-- the shore road: a row of beach shops, cafes and a hotel facing the sea on both sides of Palm Street
	local rng = Random.new(14)
	local fronts = { Color3.fromRGB(255, 220, 180), Color3.fromRGB(180, 225, 235), Color3.fromRGB(255, 240, 200), Color3.fromRGB(240, 200, 220), Color3.fromRGB(210, 235, 200) }
	local trims = { Color3.fromRGB(230, 90, 70), Color3.fromRGB(40, 120, 190), Color3.fromRGB(250, 170, 40) }
	for _, side in { -1, 1 } do
		for i, x in { 40, 62, 84, 106, 128, 150, 172, 194 } do
			local h = if i == 3 and side == -1 then 38 else rng:NextNumber(16, 26) -- 2-3 storeys
			waveTag("Strong") -- concrete shore buildings stand; the sea bursts through their windows
			box(c, V(19, h, 14), side * x, h / 2, -3, fronts[rng:NextInteger(1, #fronts)], Enum.Material.Plaster)
			box(c, V(19.4, 0.6, 14.4), side * x, h + 0.3, -3, trims[rng:NextInteger(1, #trims)])
			for y = 3.5, h - 3, 5 do
				box(c, V(15, 2.4, 0.3), side * x, y, -10.05, GLASS, Enum.Material.Glass)
			end
			local awn = trims[rng:NextInteger(1, #trims)]
			for k = 0, 7 do -- striped awning
				part(c, V(2.125, 0.3, 3.2), SC(c, side * x - 7.44 + k * 2.125, 8.2, -11.4) * CFrame.Angles(math.rad(-15), 0, 0), if k % 2 == 0 then awn else WHITE, Enum.Material.Fabric)
			end
			local label = SHORE_NAMES[(i - 1 + (if side == 1 then 0 else 4)) % #SHORE_NAMES + 1]
			sign(c, V(11, 1.8, 0.3), CFrame.lookAt(S(c, side * x, 10, -10.4), S(c, side * x, 10, -40)), WHITE, label, awn)
		end
	end
	waveTag(nil)
	box(c, V(1400, 1, 3), 0, 0, -10.5, Color3.fromRGB(215, 212, 205), Enum.Material.Concrete) -- the shore road's sidewalk
	-- back streets: rows of cottages and garden trees behind Palm Street
	for _, side in { -1, 1 } do
		for _, x in { 55, 85, 115, 145 } do
			for z = 44, 260, 26 do
				cottage(c, side * x, z, fronts[rng:NextInteger(1, #fronts)], ({ Color3.fromRGB(190, 90, 70), Color3.fromRGB(70, 110, 160), Color3.fromRGB(120, 90, 70) })[rng:NextInteger(1, 3)])
				if rng:NextNumber() < 0.6 then
					tree(c, side * (x + rng:NextNumber(-4, 4)), z + 13, rng:NextNumber(6, 9)) -- in the garden between two cottages
				end
			end
		end
		box(c, V(10, 0.2, 1000), side * 70, 0.05, 488, Color3.fromRGB(62, 64, 70), Enum.Material.Asphalt) -- back street
	end
	for i, z in { 30, 64, 88, 136, 160, 184 } do
		palm(c, (if i % 2 == 0 then -1 else 1) * 11, 0.5, z, i)
	end
	for i, x in { -40, -24, 24, 40, 56 } do
		palm(c, x, 0.5, -24, 20 + i)
	end
	for _, z in { 8, 48, 112 } do
		lamp(c, 7.6, 0.5, z, -1.6)
		lamp(c, -7.6, 0.5, z + 20, 1.6)
	end
	-- parked cars at the curbs (front = -z; turned round on the other side)
	carAt(c, car(c, Color3.fromRGB(80, 130, 220), 2), 5.2, 38, 0)
	carAt(c, car(c, Color3.fromRGB(240, 240, 240), 4), -5.2, 60, math.pi) -- Mo's ice cream truck, up the street: clear of Hank's rolling car
	carAt(c, car(c, Color3.fromRGB(230, 70, 60), 1), -5.2, 128, math.pi)
	carAt(c, car(c, Color3.fromRGB(230, 70, 60), 2), 5.2, 150, 0)
	-- the beach: an umbrella and a towel, a lifeguard tower, a sandcastle
	box(c, V(0.3, 7, 0.3), -22, 2.3, -50, WHITE)
	part(c, V(0.4, 8, 8), SC(c, -22, 5.8, -50) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 120, 80), Enum.Material.Fabric, Enum.PartType.Cylinder)
	box(c, V(3, 0.1, 5), -19, -1.15, -50, Color3.fromRGB(80, 160, 230), Enum.Material.Fabric)
	for _, x in { -1.5, 1.5 } do
		for _, z in { -1.5, 1.5 } do
			box(c, V(0.4, 6, 0.4), 34 + x, 1.8, -58 + z, WHITE, Enum.Material.Wood)
		end
	end
	box(c, V(5, 3.5, 5), 34, 6.5, -58, Color3.fromRGB(230, 60, 50), Enum.Material.Wood)
	box(c, V(5.6, 0.4, 5.6), 34, 8.4, -58, WHITE)
	for i, at in { { -40, -48 }, { 14, -52 }, { 52, -47 }, { -62, -55 } } do -- more umbrellas and towels
		local col = BALLOONS[i % #BALLOONS + 1]
		box(c, V(0.3, 7, 0.3), at[1], 2.3, at[2], WHITE)
		part(c, V(0.4, 8, 8), SC(c, at[1], 5.8, at[2]) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Fabric, Enum.PartType.Cylinder)
		box(c, V(3, 0.1, 5), at[1] + 3, -1.15, at[2], BALLOONS[(i + 2) % #BALLOONS + 1], Enum.Material.Fabric)
	end
	box(c, V(1.6, 1.6, 1.6), 20, -0.4, -60, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, nil, Enum.PartType.Ball) -- beach ball
	-- the fishing pier: wooden deck on posts out over the water
	waveTag("Fixed")
	box(c, V(8, 0.6, 90), 95, 1.2, -95, Color3.fromRGB(170, 125, 85), Enum.Material.WoodPlanks)
	for z = -55, -135, -10 do
		for _, dx in { -3.6, 3.6 } do
			box(c, V(0.8, 9, 0.8), 95 + dx, -3, z, Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
			box(c, V(0.25, 2.4, 0.25), 95 + dx, 2.7, z, WHITE)
		end
	end
	for _, dx in { -3.6, 3.6 } do
		box(c, V(0.25, 0.25, 90), 95 + dx, 3.8, -95, WHITE)
	end
	waveTag(nil)
	box(c, V(2, 1.2, 2), -12, -0.6, -60, Color3.fromRGB(230, 205, 140), Enum.Material.Sand)
	box(c, V(0.9, 1, 0.9), -12, 0.5, -60, Color3.fromRGB(230, 205, 140), Enum.Material.Sand)
	-- out at sea: a sailboat
	box(c, V(4, 1.5, 12), 70, sea + 0.5, -170, WHITE)
	box(c, V(0.3, 14, 0.3), 70, sea + 8, -170, WHITE)
	box(c, V(0.2, 11, 5), 70, sea + 8, -167.5, Color3.fromRGB(255, 250, 240), Enum.Material.Fabric)
	-- inland: hills and the water tower behind the town
	for i, x in { -260, -80, 120, 300 } do
		box(c, V(260, 150, 260), x, -40, 620 + (i % 2) * 90, Color3.fromRGB(100, 175, 95), Enum.Material.Grass, nil, Enum.PartType.Ball)
	end
	for _, x in { -3, 3 } do
		for _, z in { -3, 3 } do
			box(c, V(0.6, 26, 0.6), 70 + x, 13, 300 + z, Color3.fromRGB(150, 160, 170), Enum.Material.Metal)
		end
	end
	part(c, V(12, 11, 11), SC(c, 70, 31, 300) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 200, 230), Enum.Material.Metal, Enum.PartType.Cylinder)
	sign(c, V(9, 2.4, 0.2), CFrame.lookAt(S(c, 70, 31, 294.3), S(c, 70, 31, 0)), Color3.fromRGB(120, 200, 230), "SUNNY BAY", WHITE)
	return sea
end

-- The movie look ("HD", brother A 2026-12-09): while a set lives, the camera auto-focuses on what is in the middle of
-- the frame (the rest goes soft), colours get a little richer and shadows sharper. Everything goes back afterwards.
local function cinema(c: Ctx)
	local Lighting = game:GetService("Lighting")
	local cfg = Config.CUTSCENE_CINEMA
	local farBlur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local hadBlur = farBlur and farBlur.Enabled
	if farBlur then
		farBlur.Enabled = false
	end
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "CineFocus"
	dof.NearIntensity = cfg.NearBlur
	dof.FarIntensity = cfg.FarBlur
	dof.InFocusRadius = cfg.FocusRadius
	dof.FocusDistance = 30
	dof.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "CineGrade"
	grade.Contrast = cfg.Contrast
	grade.Saturation = cfg.Saturation
	grade.Parent = Lighting
	local softness, specular, diffuse = Lighting.ShadowSoftness, Lighting.EnvironmentSpecularScale, Lighting.EnvironmentDiffuseScale
	Lighting.ShadowSoftness = cfg.ShadowSoftness
	Lighting.EnvironmentSpecularScale = cfg.Specular
	Lighting.EnvironmentDiffuseScale = cfg.Diffuse
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { c.folder }
	local focus = 30
	local step = RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local pull = c.folder:GetAttribute("FocusPull") -- a set pulling focus itself (CineOpening), in studs
		local want
		if typeof(pull) == "number" then
			want = pull
		else
			local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 400, params)
			want = if hit then math.clamp(hit.Distance, 6, 300) else 120
		end
		focus += (want - focus) * math.min(1, dt * (if typeof(pull) == "number" then 7 else 4))
		dof.FocusDistance = focus
	end)
	c.folder.Destroying:Once(function()
		step:Disconnect()
		dof:Destroy()
		grade:Destroy()
		if farBlur and farBlur.Parent then
			farBlur.Enabled = hadBlur :: boolean
		end
		Lighting.ShadowSoftness, Lighting.EnvironmentSpecularScale, Lighting.EnvironmentDiffuseScale = softness, specular, diffuse
	end)
end

-- Scenes (Config.STORY_OPENING) ---------------------------------------------------------------------------------------

local builders: { [string]: (Ctx) -> () } = {}

-- The day of the flood, one continuous set over 9 shots (marks 1..9): a normal afternoon; 2:14 the quake; 2:15 the
-- alert; everyone runs home; the sea comes up Palm Street when you are almost at your gate. Everyone stands where
-- what they do makes sense: the vendor behind her cart, the kid by her mom, the man at the rail, people on sidewalks.
builders.Town = function(c)
	c.wide = true -- wide Palm Street (TownWide)
	hideMe(c)
	-- It is 2 pm in the story: hold the sun there on this screen while the set lives (the server's clock wins after).
	local Lighting = game:GetService("Lighting")
	local sun = RunService.RenderStepped:Connect(function()
		Lighting.ClockTime = 14
	end)
	local sun2 = RunService.Stepped:Connect(function()
		Lighting.ClockTime = 14
	end)
	c.folder.Destroying:Once(function()
		sun:Disconnect()
		sun2:Disconnect()
	end)
	cinema(c)
	local sea = town(c)
	local walkY, roadY, sandY = 0.5, 0.1, -1.2
	local m3, m4, m5 = mark(c, 3), mark(c, 4), mark(c, 5)
	local mPush, m6, m7, m8 = mark(c, 6), mark(c, 7), mark(c, 8), mark(c, 9)
	local m9 = mark(c, 10) -- the rescue boat takes Mom (Mom's story); 0 if the scene has no such shot
	local endRun = if m9 > m8 then m9 else c.seconds -- the porch shot ends here
	-- You: looking in the surf shop window, then walking home up the right sidewalk.
	local me = actor(c, S(c, 9.5, walkY, -9), S(c, 20, walkY, -9), "Idle")
	-- Mom on the path in front of your porch (out from under the porch roof, so her waving arm is free), your
	-- little brother beside her.
	local mom = townie(c, 13.8, walkY, 98.5, 0, 98.5, 5, "Cheer", false, "Mom")
	local bro = townie(c, 13.8, walkY, 101.4, 0, 101.4, 3, "Idle", true, "Brother")
	-- The balloon cart on the beach walk: the vendor behind it holds the bunch; a mom and her girl buying one.
	box(c, V(4, 2.4, 2.2), -6, 1.7, -27, Color3.fromRGB(240, 70, 80))
	box(c, V(4.2, 0.3, 2.4), -6, 3.05, -27, WHITE)
	for _, x in { -7.5, -4.5 } do
		box(c, V(0.4, 1.2, 1.2), x, 0.9, -25.9, Color3.fromRGB(40, 40, 45), Enum.Material.SmoothPlastic, 0, Enum.PartType.Cylinder)
	end
	local vendor = townie(c, -6, walkY, -29.2, -6, -20, 6, "Talk", false, "Rosa") -- Rosa sells balloons on fun day
	local mother = townie(c, -7.2, walkY, -24.6, -6.5, -30, 1, "Talk", false, "Lily's Mom")
	local girl = townie(c, -5.2, walkY, -24.6, -5.5, -30, 2, "Idle", true, "Lily")
	local bunch: { Balloon } = {}
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2
		table.insert(bunch, balloon(c, BALLOONS[(i - 1) % #BALLOONS + 1], handOf(vendor), V(math.cos(a) * 1.2, 3.8 + (i % 3) * 0.6, math.sin(a) * 1.2)))
	end
	balloon(c, BALLOONS[3], handOf(girl), V(0.3, 3.6, 0)) -- her own: she keeps hold of it
	-- The beach walk: a man leans on the rail looking at the sea. On the sand: a jogger by the water, a sunbather, a kid
	-- at her sandcastle.
	local leaner = townie(c, 6, walkY, -32.6, -40, -380, 3, "Photo", false, "Grandpa Joe") -- filming the rig out at sea
	phone(leaner)
	local jogger = townie(c, 80, -1.6, -80, -10, -80, 4, "Run", false, "Coach Dale") -- on his beach run
	local jogTween = move(c, jogger, -10, -1.6, -80, m4 - (os.clock() - c.t0), "Run", 0.8)
	local sunbather = townie(c, -19, sandY, -50, -19, -80, 2, "Sit", false, "Nurse June") -- her day off
	if sunbather then
		put(sunbather, S(c, -19, sandY, -50), S(c, -19, sandY, -80), 1.4)
	end
	local digger = townie(c, -13.6, sandY, -60, -12, -60, 6, "Sit", true)
	if digger then
		put(digger, S(c, -13.6, sandY, -60), S(c, -12, sandY, -60), 0.9)
	end
	-- Two friends with ice creams outside the ice cream shop, chatting.
	local f1 = townie(c, -10, walkY, -4, -10, -1, 4, "Talk")
	local f2 = townie(c, -10, walkY, -1, -10, -4, 1, "Laugh")
	local cone = hold(f1, V(0.4, 0.8, 0.4), Color3.fromRGB(230, 190, 120))
	hold(f2, V(0.4, 0.8, 0.4), Color3.fromRGB(230, 190, 120))
	-- Mo in the door of his ice cream shop, chatting with them.
	local mo = townie(c, -11.3, walkY, -6.5, -10, -2.5, 1, "Talk", false, "Mo")
	-- Little Max on the sidewalk by the bait shop with his red balloon.
	local maxKid = townie(c, -9.5, walkY, 24, -6, 24, 4, "Idle", true, "Max")
	local maxHead = maxKid and maxKid:FindFirstChild("Head")
	if maxHead then -- his name over his head, so you know who Coach Dale saves
		local tag = Instance.new("BillboardGui")
		tag.Name = "NameTag"
		tag.Size = UDim2.fromOffset(110, 40)
		tag.StudsOffset = Vector3.new(0, 2.2, 0)
		tag.AlwaysOnTop = true
		tag.Parent = maxHead
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "Max"
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = Color3.fromRGB(255, 230, 90)
		t.TextStrokeTransparency = 0.2
		t.Parent = tag
		after(c, mark(c, 8), function()
			tag:Destroy()
		end)
	end
	local maxBalloon = balloon(c, BALLOONS[1], handOf(maxKid), V(0.3, 3.6, 0))
	-- Everyone has their own way of passing the time (their personality), until the quake stops it all.
	local calm = true
	local function routine(m: Model?, steps: { { any } })
		if not m then
			return
		end
		task.spawn(function()
			task.wait(math.random() * 1.5)
			local i = 1
			while alive(c) and calm do
				play(m, steps[i][1], true)
				local stop = os.clock() + steps[i][2]
				while alive(c) and calm and os.clock() < stop do
					task.wait(0.1)
				end
				i = i % #steps + 1
			end
		end)
	end
	routine(vendor, { { "Talk", 2.8 }, { "Cheer", 1.6 }, { "Laugh", 1.6 } }) -- Rosa: chatty, waves at everyone
	routine(mother, { { "Talk", 2.6 }, { "Point", 1.4 }, { "Laugh", 1.8 } })
	routine(girl, { { "Idle", 1.2 }, { "Dance", 2.2 } }) -- can't stand still: she got a balloon
	routine(leaner, { { "Photo", 4 }, { "Lean", 3.5 }, { "Point", 1.5 } }) -- Grandpa Joe: films the rig, tells stories
	routine(f1, { { "Talk", 2.4 }, { "Laugh", 1.6 } })
	routine(f2, { { "Laugh", 1.8 }, { "Talk", 2.2 }, { "Point", 1 } })
	routine(mo, { { "Talk", 2.5 }, { "Clap", 1.5 }, { "Laugh", 1.8 } }) -- Mo: loud and happy
	routine(maxKid, { { "Idle", 1.5 }, { "Dance", 2 }, { "Point", 1.2 } }) -- Max shows off his balloon
	routine(mom, { { "Cheer", 3 }, { "Idle", 1.4 } })
	routine(bro, { { "Idle", 1.2 }, { "Dance", 2.4 } })
	-- Traffic: a car along Shore Drive; another coming down Palm Street that stops dead at the quake.
	local passer = car(c, Color3.fromRGB(255, 200, 60), 1)
	local downCar = car(c, Color3.fromRGB(90, 200, 150), 3) -- Hank's pickup
	local zStop = 150 - m4 * 8 -- where Hank's car stops at the quake
	task.spawn(function()
		while alive(c) do
			local t = os.clock() - c.t0
			carAt(c, passer, -150 + math.min(t, m4) * 22, -14.5, -math.pi / 2)
			-- at the quake Hank swerves across and stops, then jumps out; the aftershock rolls his empty car down
			-- Palm Street at the push (shot 6), through the spot where Max stood
			local z = 150 - math.min(t, m4) * 8
			if t > mPush + 0.6 then
				local k = math.clamp((t - mPush - 0.6) / 2.4, 0, 1)
				z = zStop - (zStop - 6) * k * k * (3 - 2 * k)
			end
			carAt(c, downCar, if t < m4 then 3.5 else -4.2, z, if t < m4 then 0 else 0.3)
			task.wait()
		end
	end)
	local hank: Model? = nil
	after(c, m4 + 0.5, function()
		hank = townie(c, -7.4, roadY, zStop + 0.5, -7.4, zStop - 10, 1, "Scared", false, "Hank")
	end)
	-- Out at sea: the Deepwell rig, drilling.
	local rigBase = S(c, -60, sea, -380)
	local flame: BasePart? = nil
	task.spawn(function()
		flame = rig(c, rigBase)
	end)

	-- Shot 3 (2:10): you walk home up the right sidewalk; Mom waves from the porch.
	after(c, m3, function()
		move(c, me, 9.5, walkY, 26, m4 - m3, "Walk", 0.9)
	end)
	-- Shot 4 (2:14): the quake. Everyone stops and ducks; the rig bursts out at sea; the car stops dead.
	after(c, m4, function()
		calm = false
		if jogTween then
			jogTween:Cancel()
		end
		-- Grandpa Joe keeps filming; everyone else ducks. Dale's ice cream friend drops her cone.
		for _, m in { me, vendor, mother, girl, jogger, f1, f2, bro, mo, maxKid, mom } do
			if m then
				play(m, "Scared", true)
			end
		end
		for _, m in { sunbather, digger } do
			local r = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if m and r then
				r.CFrame += V(0, if m == digger then 0.9 else 1.4, 0)
				play(m, "Scared", true)
			end
		end
	end)
	after(c, m4 + 0.3, function()
		if cone and cone.Parent then
			for _, w in cone:GetChildren() do
				if w:IsA("WeldConstraint") then
					w:Destroy()
				end
			end
			cone.Anchored = true
			tween(cone, 0.45, { CFrame = CFrame.new(S(c, -10.3, walkY + 0.25, -3.6)) * CFrame.Angles(math.rad(80), 0, 0.4) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
	after(c, m4 + 1.2, function()
		if flame then
			burst(c, rigBase, flame)
		end
	end)
	after(c, m4 + 1.5, function() -- the rig bursts: Joe and Dale point out to sea
		for _, m in { leaner, jogger } do
			if m then
				play(m, "Point", true)
			end
		end
	end)
	-- Shot 5 (2:15): every phone buzzes. The vendor lets go of her balloons to grab hers.
	after(c, m5, function()
		for _, m in { me, mother, f1, f2 } do
			phone(m)
			if m then
				play(m, "Photo", true)
			end
		end
	end)
	after(c, m5 + 1, function()
		for _, b in bunch do
			b.free = true
		end
		phone(vendor)
		if vendor then
			play(vendor, "Photo", true)
		end
	end)
	-- Then everyone runs inland, home to their families: a mom takes her girl's hand, the beach empties.
	after(c, m5 + 0.6, function()
		move(c, mother, 4.4, roadY, 300, 325 / 11, "Run")
		move(c, girl, 5.9, roadY, 300, 325 / 11, "Run", 1.3)
	end)
	after(c, m5 + 1.6, function()
		move(c, vendor, 1.5, roadY, 300, 330 / 10.5, "Run")
		move(c, leaner, 2.5, roadY, 300, 333 / 11.5, "Run", 0.8) -- Joe is slower
		move(c, f1, -9.5, walkY, 300, 304 / 10, "Run")
		move(c, f2, -8.5, walkY, 300, 301 / 10.5, "Run")
		move(c, sunbather, 3, roadY, 300, 350 / 7, "Run", 0.7)
		move(c, digger, 0, roadY, 300, 360 / 11, "Run", 1.3)
		move(c, mo, -10.3, walkY, 300, 307 / 9.5, "Run")
		move(c, hank, -8.5, walkY, 300, (300 - zStop) / 10, "Run")
	end)
	-- Shot 6 (2:16, aftershock): Max froze in the road; Hank's empty car rolls down at him; Coach Dale runs in and
	-- shoves him clear. Max tumbles onto the sidewalk; his balloon zips off fast, then slowly rises over the town.
	after(c, mPush, function()
		if maxKid then
			put(maxKid, S(c, -3.6, roadY, 18.5), S(c, -3.6, roadY, 40))
			play(maxKid, "Scared", true)
		end
		if jogger then
			put(jogger, S(c, 8, walkY, 6), S(c, -3, walkY, 18))
		end
		move(c, jogger, -2.3, roadY, 17.8, 1, "Run", 1.4)
	end)
	after(c, mPush + 1, function()
		if jogger then
			play(jogger, "Throw", false, 1.8) -- the shove
		end
		maxBalloon.free = true
		maxBalloon.kick = c.stage:VectorToWorldSpace(V(-9, 13, -5))
		maxBalloon.rise = 1.8
		local r = maxKid and maxKid:FindFirstChild("HumanoidRootPart") :: BasePart?
		if maxKid and r then
			local up = upOf(maxKid)
			local turn = CFrame.lookAt(Vector3.zero, c.stage:VectorToWorldSpace(V(-1, 0, 0.2))).Rotation
			local mid, land = S(c, -6.6, walkY + 1.8, 17.6), S(c, -9.2, walkY, 16.6)
			local a = TweenService:Create(r, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ CFrame = CFrame.new(mid + V(0, up, 0)) * turn * CFrame.Angles(0, 0, math.rad(45)) })
			a:Play()
			a.Completed:Once(function()
				if r.Parent then
					tween(r, 0.22, { CFrame = CFrame.new(land + V(0, 0.45, 0)) * turn * CFrame.Angles(0, 0, math.rad(85)) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end)
		end
	end)
	after(c, mPush + 1.3, function() -- Dale stumbles onto the sidewalk and watches the car go by
		move(c, jogger, -8.4, walkY, 20.5, 0.45, "Run", 1)
	end)
	after(c, mPush + 1.8, function()
		face(c, jogger, -4.2, 8)
		if jogger then
			play(jogger, "Scared", true)
		end
	end)
	after(c, mPush + 2.4, function() -- Max sits up; Dale checks on him and waves him along: run!
		if maxKid then
			put(maxKid, S(c, -9.2, walkY, 16.6), S(c, -9.2, walkY, 40))
			play(maxKid, "Scared", true)
		end
		face(c, jogger, -9.2, 16.6)
		if jogger then
			play(jogger, "Point", true)
		end
	end)
	after(c, mPush + 3.3, function()
		move(c, jogger, -8.4, walkY, 300, 280 / 11, "Run", 1.2)
		move(c, maxKid, -9.8, walkY, 300, 283 / 8, "Run", 1.3)
	end)
	-- Shot 6 (2:16): you put the phone away and run up Palm Street toward home.
	after(c, m6, function()
		if me and phones[me] then
			phones[me]:Destroy()
		end
		move(c, me, 9.5, walkY, 70, m7 - m6, "Run", 0.8)
	end)
	-- Shot 7 (2:17): you stop and look back: the sea rises over the beach.
	after(c, m7, function()
		face(c, me, 9.5, -100)
		if me then
			play(me, "Scared", true)
		end
	end)
	-- Shot 8: you run for your gate; Mom reaches out; the water comes up the street behind you.
	after(c, m8, function()
		move(c, me, 11.4, walkY, 98, (endRun - m8) * 0.95, "Run", 0.9)
		face(c, mom, 9, 90)
		if mom then
			play(mom, "Point", true) -- reaching out to you
		end
	end)
	-- Shot 9 (2:18, Mom's story; docs/story.md): the wave took you. The beach lifeguards' RESCUE boat rides the flood
	-- up Palm Street, away from the sea, with Mom and your brother on board; Mom points back to where you were.
	if m9 > m8 then
		after(c, m9, function()
			if me then
				me:Destroy()
			end
			local orange = Color3.fromRGB(255, 120, 40)
			local boat = Instance.new("Model")
			boat.Name = "MomBoat"
			local function add(size: Vector3, pos: Vector3, col: Color3, mat: Enum.Material?)
				part(c, size, CFrame.new(pos), col, mat).Parent = boat
			end
			add(V(5.5, 2.2, 11), V(0, 0, 0), WHITE) -- hull (front = -z)
			add(V(5.6, 0.5, 11.1), V(0, 0.6, 0), orange)
			add(V(5, 0.3, 10.5), V(0, 1.1, 0), Color3.fromRGB(150, 155, 160), Enum.Material.DiamondPlate) -- deck, top 1.25
			add(V(2.4, 1.8, 1.2), V(-0.8, 2.15, -1.5), WHITE) -- steering console
			for _, sx in { 1, -1 } do
				local label = sign(c, V(4.5, 0.9, 0.2), CFrame.new(sx * 2.85, 0, 0) * CFrame.Angles(0, -sx * math.pi / 2, 0), orange, "RESCUE", WHITE)
				label.Parent = boat
			end
			boat.WorldPivot = CFrame.new()
			boat.Parent = c.folder
			local driver = townie(c, 8, walkY, 96, 8, 80, 4, "Idle", false, "Lifeguard")
			face(c, mom, 11, 90)
			face(c, bro, 11, 90)
			if mom then
				play(mom, "Point", true) -- reaching back to where you were
			end
			if bro then
				play(bro, "Scared", true)
			end
			-- deck spots (boat space): Mom at the back rail looking back, your brother beside her, the driver at the wheel
			local riders: { { m: Model?, at: Vector3, back: boolean } } = {
				{ m = mom, at = V(0.6, 1.25, 3.2), back = true },
				{ m = bro, at = V(-1.3, 1.25, 2.2), back = true },
				{ m = driver, at = V(-0.8, 1.25, 0), back = false },
			}
			local from, to = V(8, 0, 96), V(2, 0, 118)
			local dur = math.max(c.seconds - m9, 0.5)
			local level = sea + 9.6 -- the flood (the wave below), boat's waterline
			while alive(c) do
				local k = math.clamp((os.clock() - c.t0 - m9) / dur, 0, 1)
				local p = from:Lerp(to, k)
				local pos, ahead = S(c, p.X, level, p.Z), S(c, p.X + (to.X - from.X) * 0.5, level, p.Z + (to.Z - from.Z) * 0.5)
				local cf = CFrame.lookAt(pos, ahead) * CFrame.Angles(math.sin(os.clock() * 3) * 0.03, 0, math.sin(os.clock() * 2.2) * 0.04)
				boat:PivotTo(cf)
				for _, r in riders do
					local m = r.m
					local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
					if m and root then
						local feet = cf * r.at
						local look = if r.back then -cf.LookVector else cf.LookVector
						local at = feet + V(0, upOf(m), 0)
						root.CFrame = CFrame.lookAt(at, at + V(look.X, 0, look.Z))
					end
				end
				task.wait()
			end
		end)
	end
	-- The wave: a wall of water with a foam crest rolls in from the sea (shot 7), up the beach and Palm Street
	-- (shot 8), the flood water rising behind it. It stops just short of your gate as the screen goes black.
	after(c, m7, function()
		local wall = part(c, V(800, 1, 14), CFrame.new(), Color3.fromRGB(30, 120, 170), Enum.Material.SmoothPlastic)
		wall.Transparency = 0.12
		wall.Reflectance = 0.15
		local crest = part(c, V(800, 4, 7), CFrame.new(), Color3.fromRGB(240, 252, 255))
		local skirt = part(c, V(800, 2.2, 3), CFrame.new(), Color3.fromRGB(235, 248, 255)) -- foam where it hits the ground
		local flood = part(c, V(800, 1, 1), CFrame.new(), Color3.fromRGB(60, 140, 165), Enum.Material.Glass)
		flood.Transparency = 0.1
		local spray = Instance.new("ParticleEmitter")
		spray.Color = ColorSequence.new(Color3.fromRGB(240, 252, 255))
		spray.Rate = 160
		spray.Lifetime = NumberRange.new(1, 2)
		spray.Speed = NumberRange.new(6, 14)
		spray.Size = NumberSequence.new(3, 8)
		spray.Transparency = NumberSequence.new(0.2, 1)
		spray.Parent = crest
		local t1, t2 = m8 - m7, endRun - m8
		local t3 = math.max(c.seconds - endRun, 0.1)
		local t0 = os.clock()
		while alive(c) do
			local t = os.clock() - t0
			local front, h, level
			if t < t1 then
				local k = math.sin(t / t1 * math.pi / 2)
				front, h, level = -420 + k * 350, 4 + k * 20, sea - 0.5
			elseif t >= t1 + t2 and m9 > m8 then
				-- the rescue boat shot: the wave rolls on past your gate and floods the porch
				local k = math.clamp((t - t1 - t2) / t3, 0, 1)
				front, h, level = 88 + k * 90, 13 - k * 6, sea + 9 + k
			else
				local k = math.clamp((t - t1) / t2, 0, 1)
				local e = 1 - (1 - k) * (1 - k) -- rushes in fast, slows near your gate: seen in the short shot 8
				front, h, level = -70 + e * 158, 24 - k * 11, sea - 0.5 + e * 9.5
			end
			wall.Size = V(800, h, 14)
			wall.CFrame = SC(c, 0, sea + h / 2, front - 7)
			crest.CFrame = SC(c, 0, sea + h - 0.5, front - 3)
			local floor = if front < -73 then sea elseif front < -34 then -1.2 else 0.5 -- sea, sand, street
			skirt.CFrame = SC(c, 0, math.max(level, floor) + 0.6, front + 0.5)
			local back, bottom = -600, sea - 6
			flood.Size = V(800, level - bottom, front - back)
			flood.CFrame = SC(c, 0, (level + bottom) / 2, (front + back) / 2)
			task.wait()
		end
	end)
end

-- Black between the flood and a year later (under the letterbox and captions).
builders.Black = function(c)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CutsceneBlack"
	gui.DisplayOrder = 49 -- the cutscene's bars and captions (50) stay on top
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	c.folder.Destroying:Once(function()
		gui:Destroy()
	end)
end

-- One year later, your raft: a Coast Guard rescue boat (the Dock's boats) brings you alongside; you walk over a
-- plank onto your raft and stop on your spawn spot facing east, where the game starts. Stage = your spawn spot.
-- Out cold (the boss 2026-12-12: "limbs moved like the avatar is unconscious"): every joint but the hips becomes a loose
-- ball socket, so arms, legs and head flop, trail a beat behind the body and settle where they land. The body (root)
-- is still steered by the scene; only the limbs fall with physics (client only, ~15 parts: fine on a phone).
local function limp(m: Model?)
	if not m then
		return
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = true
		local an = hum:FindFirstChildOfClass("Animator")
		if an then
			for _, t in (an :: Animator):GetPlayingAnimationTracks() do
				t:Stop(0)
			end
		end
	end
	local parts: { BasePart } = {}
	for _, d in m:GetDescendants() do
		local j = d :: any -- a Motor6D or (cloned upgraded avatar) an AnimationConstraint: C0/C1/Part0/Part1 read on both
		if JointUtil.IsJoint(d) and d.Name ~= "Root" and d.Name ~= "RootJoint" and j.Part0 and j.Part1 then
			local a0 = Instance.new("Attachment")
			a0.CFrame = j.C0
			a0.Parent = j.Part0
			local a1 = Instance.new("Attachment")
			a1.CFrame = j.C1
			a1.Parent = j.Part1
			local b = Instance.new("BallSocketConstraint")
			b.Attachment0, b.Attachment1 = a0, a1
			b.LimitsEnabled = true
			b.UpperAngle = if d.Name == "Neck" then 50 elseif d.Name == "Waist" then 25 else 80
			b.TwistLimitsEnabled = true
			b.TwistLowerAngle, b.TwistUpperAngle = -30, 30
			b.Parent = j.Part1
			j.Enabled = false
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "HumanoidRootPart" then
				d.Anchored = true -- the scene steers the body; the limbs hang off it
			else
				d.Anchored = false
				d.CanCollide = d.Parent == m and d.Name ~= "LowerTorso"
				d.Massless = false
				table.insert(parts, d)
			end
		end
	end
	-- the limbs touch the deck, not each other
	for i = 1, #parts do
		for j = i + 1, #parts do
			local n = Instance.new("NoCollisionConstraint")
			n.Part0, n.Part1 = parts[i], parts[j]
			n.Parent = parts[i]
		end
	end
end

builders.Raft = function(c)
	hideMe(c)
	local CineSound = require(script.Parent:WaitForChild("CineSound")) :: any
	CineSound.Begin()
	CineSound.Space("Sea")
	CineSound.Loop("Lap", 1, 1)
	CineSound.Loop("Engine", 0.8, 1)
	c.folder.Destroying:Once(function()
		CineSound.End(1)
	end)
	local sea = seaY(c)
	local deck = ground(c, S(c, 0, 0, 0)) - c.stage.Position.Y
	-- Which side you come aboard from: the first way out from your spot with nothing in the way (the bench, the
	-- fire), and how far the raft's edge is that way. Rafts are built differently, so look instead of guessing.
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = { c.folder }
	if player.Character then
		table.insert(ex, player.Character)
	end
	rp.FilterDescendantsInstances = ex
	rp.IgnoreWater = true
	local side, edge = V(1, 0, 0), 18
	local r2 = math.sqrt(0.5)
	for _, d in { V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1), V(r2, 0, r2), V(-r2, 0, r2), V(r2, 0, -r2), V(-r2, 0, -r2) } do
		local e = 40
		for k = 2, 40, 1.5 do
			local hit = workspace:Raycast(S(c, d.X * k, deck + 12, d.Z * k), c.stage:VectorToWorldSpace(V(0, -30, 0)), rp)
			if not hit or hit.Position.Y - c.stage.Position.Y < deck - 1.5 then
				e = k
				break
			end
		end
		local w = c.stage:VectorToWorldSpace(d) * (e + 1)
		if not workspace:Raycast(S(c, 0, deck + 1, 0), w, rp) and not workspace:Raycast(S(c, 0, deck + 2.6, 0), w, rp) then
			side, edge = d, e
			break
		end
	end
	local fwd = V(-side.Z, 0, side.X) -- the boat lies alongside, its right (+x) side to the raft
	local stop = side * (edge + 3.6) + V(0, sea, 0)
	local boat = Instance.new("Model")
	boat.Name = "RescueBoat"
	local function add(size: Vector3, pos: Vector3, col: Color3, mat: Enum.Material?, ry: number?): Part
		local p = part(c, size, CFrame.new(pos) * CFrame.Angles(0, ry or 0, 0), col, mat)
		p.Parent = boat
		return p
	end
	local orange = Color3.fromRGB(255, 120, 40)
	add(V(6.5, 2.4, 13), V(0, 0.2, 0.5), WHITE) -- hull (front = -z)
	add(V(4.6, 2.4, 4.6), V(0, 0.2, -6), WHITE, nil, math.rad(45)) -- pointed bow
	add(V(6.6, 0.5, 13.1), V(0, 0.8, 0.5), orange)
	add(V(6, 0.3, 12.5), V(0, 1.35, 0.5), Color3.fromRGB(150, 155, 160), Enum.Material.DiamondPlate) -- deck, top 1.5
	add(V(3, 2.2, 1.4), V(-0.8, 2.6, 2.2), WHITE) -- steering console; the driver stands behind it
	part(c, V(3, 1.2, 0.15), CFrame.new(-0.8, 4.2, 1.6) * CFrame.Angles(math.rad(-20), 0, 0), GLASS, Enum.Material.Glass).Parent = boat
	local label = sign(c, V(5, 0.9, 0.2), CFrame.new(3.32, 0.3, 1) * CFrame.Angles(0, -math.pi / 2, 0), orange, "RESCUE", WHITE)
	label.Parent = boat
	boat.WorldPivot = CFrame.new()
	boat.Parent = c.folder
	-- Where the boat is (stage space): it comes in from behind along the raft and stops beside it.
	local pos = Instance.new("CFrameValue")
	pos.Value = CFrame.lookAt(stop - fwd * 110, stop)
	pos.Parent = c.folder
	-- You are knocked out (brother A 2026-12-10: "a person on the boat throws avatar on raft while unconscious, then
	-- the black screen saying survive, then wake up"): you lie on the boat's back deck; the rescuer picks you up and
	-- tosses you onto your raft, where you land on your spot, still out cold. The wake-up (WakeBlink) starts there.
	local me = actor(c, S(c, stop.X, sea + 1.5, stop.Z), S(c, 0, sea, 0), nil)
	-- The rescuer is Captain Lou (brother A 2026-12-11: actors from the story): you meet him again at his swap boat.
	local driver = townie(c, stop.X, sea + 1.5, stop.Z, 0, 0, 6, "Idle", false, "Captain Lou")
	local LIE = CFrame.Angles(math.rad(-90), 0, 0) -- on your back, face to the sky
	local function stopAnims(m: Model?)
		local h = m and m:FindFirstChildOfClass("Humanoid")
		local an = h and h:FindFirstChildOfClass("Animator")
		if an then
			for _, t in (an :: Animator):GetPlayingAnimationTracks() do
				t:Stop(0)
			end
		end
	end
	stopAnims(me)
	local function onBoat(m: Model?, at: Vector3, look: Vector3, lying: boolean?)
		local r = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if m and r then
			local p = c.stage * (pos.Value * at) + V(0, if lying then 0.6 else upOf(m), 0)
			r.CFrame = CFrame.lookAt(p, p + look) * (if lying then LIE else CFrame.identity)
		end
	end
	-- the throw starts with the title card (the shot before the last); the radio call before it can be any number of shots
	local throwAt = mark(c, math.max(1, #c.marks - 1))
	local phase = "Lying" -- Lying (on the deck) -> Carried (in the rescuer's arms) -> Flying -> Landed
	local driverAt = V(-0.8, 1.5, 3.8)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not alive(c) then
			conn:Disconnect()
			return
		end
		local cf = c.stage * pos.Value
		boat:PivotTo(cf)
		onBoat(driver, driverAt, cf.LookVector)
		if phase == "Lying" then
			onBoat(me, V(1.4, 1.5, 4.6), cf.LookVector, true)
		elseif phase == "Carried" then
			-- held across the rescuer's arms, chest high, beside the raft rail
			local dr = driver and driver:FindFirstChild("HumanoidRootPart") :: BasePart?
			local mr = me and me:FindFirstChild("HumanoidRootPart") :: BasePart?
			if dr and mr then
				mr.CFrame = dr.CFrame * CFrame.new(0, 1.2, -1.6) * CFrame.Angles(0, math.rad(90), 0) * LIE
			end
		end
	end)
	TweenService:Create(pos, TweenInfo.new(math.max(mark(c, 2) - 0.3, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = CFrame.lookAt(stop, stop + fwd) }):Play()
	-- Glowjaw glimpse (the boss 2026-12-13: "add the glow jaw in water too in intro"): shown, not told. No caption, no
	-- name: its red lure and dark shape slide under the surface between your raft and Lou's boat, then sink away
	-- (Config.STORY_GLOWJAW_GLIMPSE). Film only: nothing in gameplay starts, nothing can hurt you.
	local GJ = Config.STORY_GLOWJAW_GLIMPSE
	local gjHead: MeshPart?, gjSeg: MeshPart? = nil, nil
	task.spawn(function()
		local AS = game:GetService("AssetService")
		for i, look in { Config.NIGHT_HUNTER_HEAD, (Config :: any).NIGHT_HUNTER_BODY } do
			if look and look.Mesh ~= "" then
				local ok, mesh = pcall(function()
					return AS:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
				end)
				if ok and mesh then
					mesh.TextureID = look.Texture
					mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.CastShadow = true, false, false, false, false
					if i == 1 then
						mesh.Size = look.Size
						gjHead = mesh
					else
						gjSeg = mesh
					end
				end
			end
		end
	end)
	local function glimpse()
		if not alive(c) or not GJ then
			return
		end
		local m = Instance.new("Model")
		m.Name = "GlowjawGlimpse"
		local function bit(template: MeshPart?, size: Vector3, col: Color3): BasePart
			local b: BasePart = if template then template:Clone() else part(c, size, CFrame.new(), col)
			if not template then
				(b :: Part).Shape = Enum.PartType.Ball
			end
			b.Size = size
			b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
			b.Parent = m
			return b
		end
		local navy = Color3.fromRGB(25, 35, 80)
		local head = bit(gjHead, Config.NIGHT_HUNTER_HEAD.Size, navy)
		local segs: { BasePart } = {}
		for i = 1, GJ.Segments do
			local w = 3.4 - i * 0.35
			table.insert(segs, bit(gjSeg, V(w, w * 0.8, 3), navy))
		end
		local lure = part(c, V(GJ.LureSize, GJ.LureSize, GJ.LureSize), CFrame.new(), GJ.LureColor, Enum.Material.Neon)
		lure.Shape = Enum.PartType.Ball
		lure.Parent = m
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = GJ.LureColor, 24, 6
		light.Parent = lure
		-- remake-glowjaw: the realistic Blender eel (GlowjawLook) swims past instead of the head mesh and body balls,
		-- when it has loaded; else the old pieces
		local GlowjawLook = require(script.Parent:WaitForChild("GlowjawLook")) :: any
		local LOOK = (Config :: any).NIGHT_HUNTER_LOOK
		local anchor = part(c, V(1, 1, 1), CFrame.new(), navy)
		anchor.Transparency, anchor.CanQuery, anchor.CastShadow = 1, false, false
		anchor.Parent = m
		local gj = if LOOK then GlowjawLook.Attach(anchor, LOOK.Length) else nil
		if gj then
			head.Transparency = 1
			for _, sg in segs do
				sg.Transparency = 1
			end
			lure.Size = Vector3.one * math.max(GJ.LureSize * 0.6, LOOK.BulbSize * gj.scale)
		end
		m.Parent = c.folder
		if gj then
			require(script.Parent:WaitForChild("BlenderSkin")).Play(gj.skin, "Walk", true)
		end
		-- the path, in stage space: across the open water between your raft and Lou's boat, where your eyes are turning
		-- (so the raft's fire and rails never hide it)
		local boatFlat = V(pos.Value.X, 0, pos.Value.Z)
		local dir = if boatFlat.Magnitude > 1 then boatFlat.Unit else side
		local mid = dir * math.max(boatFlat.Magnitude * GJ.Toward, edge + GJ.Out)
		local across = V(-dir.Z, 0, dir.X)
		local a = mid - across * GJ.Length * GJ.Back
		local b = mid + across * GJ.Length * (1 - GJ.Back)
		local t0 = os.clock()
		CineSound.Play("Drips", 0.4, 0.6)
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local e = os.clock() - t0
			if not alive(c) or e > GJ.Seconds then
				conn:Disconnect()
				m:Destroy()
				return
			end
			local k = e / GJ.Seconds
			local sink = math.clamp((k - 0.65) / 0.35, 0, 1) -- the last third: it sinks away
			local depth = GJ.Depth + sink * sink * 8
			local function at(t: number): CFrame
				local p = a:Lerp(b, math.clamp(t, 0, 1)) + dir * math.sin(t * 9) * 1.2 + V(0, sea - depth, 0)
				local q = a:Lerp(b, math.clamp(t + 0.01, 0, 1)) + dir * math.sin((t + 0.01) * 9) * 1.2 + V(0, sea - depth, 0)
				return c.stage * CFrame.lookAt(p, q + (b - a).Unit * 0.01)
			end
			local hcf = at(k)
			head.CFrame = hcf * CFrame.new(Config.NIGHT_HUNTER_HEAD.Offset)
			local step = 2.6 / (b - a).Magnitude
			for i, sg in segs do
				sg.CFrame = at(k - i * step)
			end
			lure.CFrame = hcf * CFrame.new(0, 2.6, -1.8)
			if gj then
				anchor.CFrame = GlowjawLook.AnchorCF(gj, hcf)
				local bcf = GlowjawLook.BulbCF(gj)
				if bcf then
					lure.CFrame = bcf
				end
			end
			local fade = 1 - sink
			lure.Transparency = 1 - fade * (0.75 + math.sin(e * 12) * 0.25)
			light.Brightness = 6 * fade
		end)
	end
	-- Shot 2: the rescuer walks back, lifts you, swings and throws you over onto your raft.
	after(c, throwAt, function()
		local d0 = driverAt
		local walkTo = V(1.4, 1.5, 3.2)
		local t0 = os.clock()
		if driver then
			play(driver, "Walk", true)
		end
		local w: RBXScriptConnection
		w = RunService.RenderStepped:Connect(function()
			local a = math.min(1, (os.clock() - t0) / 0.8)
			driverAt = d0:Lerp(walkTo, a)
			if a >= 1 then
				w:Disconnect()
			end
		end)
		-- From the moment Lou picks you up, the film is YOUR eyes (the boss 2026-12-13: "when the dude throws the person
		-- on the raft, he isn't able to see his body doing the animation as he leaves"): his face as he lifts you, the
		-- sky tumbling as you fly, the jolt of the planks, then your head lolls toward his boat leaving. Your body is
		-- never on screen while it goes limp, flies or flops.
		local landAt: number? = nil
		local land = S(c, 0, deck + 0.6, 0)
		local function startPov()
			local camV = c.folder:FindFirstChild("CineCam") :: CFrameValue? or Instance.new("CFrameValue")
			camV.Name = "CineCam"
			camV.Parent = c.folder
			local fovV = c.folder:FindFirstChild("CineFov") :: NumberValue? or Instance.new("NumberValue")
			fovV.Name = "CineFov"
			fovV.Value = 70
			fovV.Parent = c.folder
			local head = me and me:FindFirstChild("Head") :: BasePart?
			if not head then
				return
			end
			local up = c.stage.UpVector
			local look = head.CFrame.LookVector
			local t0 = os.clock()
			local pov: RBXScriptConnection
			pov = RunService.RenderStepped:Connect(function()
				if not alive(c) or not head.Parent then
					pov:Disconnect()
					return
				end
				for _, d in (me :: Model):GetDescendants() do
					if d:IsA("BasePart") or d:IsA("Decal") then
						(d :: any).LocalTransparencyModifier = 1 -- your own body never shows in your eyes
					end
				end
				local eye = head.Position + up * 0.4
				local want: Vector3
				local roll = 0
				if phase == "Carried" then
					-- held across his arms: looking up past his chin at the storm-washed sky
					local dh = driver and driver:FindFirstChild("Head") :: BasePart?
					want = if dh then (dh.Position + up * 3 - eye).Unit else up
					roll = math.sin((os.clock() - t0) * 3) * 0.04
				elseif phase == "Flying" then
					-- thrown: the sky wheels over, the raft swings up under you
					local k = math.clamp((os.clock() - t0 - 1.3) / 1.05, 0, 1)
					want = up:Lerp((land - eye).Unit, k * k)
					roll = math.sin(k * math.pi) * 0.9
				else
					-- landed on your back: a hard jolt, a moment of sky, then your head rolls toward his boat leaving
					local e = os.clock() - (landAt or os.clock())
					-- then you prop up on your elbows, so your eyes clear the deck and see the sea (and what's in it)
					local s = math.clamp((e - 0.9) / 1.2, 0, 1)
					eye += up * 2.6 * s * s * (3 - 2 * s)
					local boatAt = (c.stage * pos.Value).Position + up * 2
					local toBoat = (boatAt - eye).Unit
					local w = math.clamp((e - 0.7) / 1.3, 0, 1)
					want = up:Lerp(toBoat, w * w * (3 - 2 * w))
					local jolt = math.exp(-e * 7) * 0.12
					roll = math.sin(e * 31) * jolt
					fovV.Value = 68 - math.min(e, 3) * 3
				end
				look = look:Lerp(want, 0.25)
				if look.Magnitude < 1e-3 then
					look = up
				end
				camV.Value = CFrame.lookAt(eye, eye + look) * CFrame.Angles(0, 0, roll)
			end)
			c.folder:SetAttribute("CineCamOn", true)
		end
		after(c, throwAt + 0.9, function()
			phase = "Carried"
			limp(me) -- out cold: arms and head hang over his arms
			startPov()
			if driver then
				play(driver, "Idle", true)
			end
			CineSound.Play("Cloth", 0.7)
			CineSound.Play("Drips", 0.5)
		end)
		after(c, throwAt + 1.9, function()
			if driver then
				play(driver, "Throw", false, 1.2)
				local head = driver:FindFirstChild("Head")
				if head then
					CineSound.PlayAt("GruntBig", head, 1, 0.8) -- Lou heaves
				end
			end
			CineSound.Loop("Engine", 0.3, 0.6)
		end)
		after(c, throwAt + 2.2, function()
			phase = "Flying"
			local mr = me and me:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not mr then
				return
			end
			local from = mr.CFrame
			local look = c.stage:VectorToWorldSpace(V(0, 0, -1))
			local endCf = CFrame.lookAt(land, land + look) * LIE
			local tf = os.clock()
			local fly = 1.05
			CineSound.Play("Cloth", 1, 0.9)
			local f: RBXScriptConnection
			f = RunService.RenderStepped:Connect(function()
				if not alive(c) then
					f:Disconnect()
					return
				end
				local a = math.min(1, (os.clock() - tf) / fly)
				local p = from.Position:Lerp(land, a) + V(0, math.sin(a * math.pi) * 7, 0)
				local spin = CFrame.Angles(math.sin(a * math.pi) * 1.2, 0, math.sin(a * math.pi) * 0.6)
				mr.CFrame = from.Rotation:Lerp(endCf.Rotation, a) * spin + p
				if a >= 1 then
					f:Disconnect()
					mr.CFrame = endCf
					phase = "Landed"
					landAt = os.clock()
					require(script.Parent:WaitForChild("Audio")).Play("Hammer", land, 0.35) -- wood
					CineSound.Play("WetFall", 1)
					CineSound.Play("Thunk", 0.5, 1.3)
					CineSound.Loop("Drips", 0.6, 0.3)
					task.delay(0.9, CineSound.Play, "BreathCalm", 0.35, 0.8) -- one slow breath out: alive, out cold
					task.delay(if GJ then GJ.After else 1.9, glimpse) -- as your head rolls toward Lou's boat, something glows under the water
				end
			end)
		end)
	end)
	-- The boat heads back to the Dock.
	after(c, throwAt + 3.6, function()
		TweenService:Create(pos, TweenInfo.new(6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = CFrame.lookAt(stop + fwd * 160, stop + fwd * 161) }):Play()
	end)
end

-- Shellback's arrival (story.md Act I "Arrival", brother A 2026-12-10: "it attacks a dolphin mid air on its way to
-- you"). Two dolphins leap across in front of the crab; the giant claw (the live fight's Arms.Arm2, swung on this
-- screen only and put back after) swats the first one out of the air. It tumbles, splashes, pops up and swims off fast:
-- scared, not hurt. Anchor space: +Z = toward the crab (body at z 98), the claw's foot at about (0, -5, 93).
local CollectionService = game:GetService("CollectionService")
local function splashAt(c: Ctx, at: Vector3, size: number)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch = true, false, false, false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(235, 250, 255)
	ring.Transparency = 0.15
	ring.Size = V(0.3, 2, 2)
	ring.CFrame = CFrame.new(V(at.X, SURFACE + 0.1, at.Z)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = c.folder
	tween(ring, 0.7, { Size = V(0.3, size * 2.4, size * 2.4), Transparency = 1 })
	local spray = Instance.new("Part")
	spray.Anchored, spray.CanCollide, spray.CanQuery, spray.CanTouch = true, false, false, false
	spray.Material = Enum.Material.Neon
	spray.Color = Color3.fromRGB(220, 245, 255)
	spray.Transparency = 0.3
	spray.Shape = Enum.PartType.Ball
	spray.Size = V(size, size * 0.6, size)
	spray.CFrame = CFrame.new(V(at.X, SURFACE, at.Z))
	spray.Parent = c.folder
	tween(spray, 0.55, { Size = V(size * 1.2, size * 2.2, size * 1.2), Transparency = 1, CFrame = spray.CFrame + V(0, size * 0.8, 0) })
	local sfx = Instance.new("Sound")
	sfx.SoundId = Config.AUDIO_SFX.Splash.Id
	sfx.Volume = 0.8
	sfx.Parent = ring
	sfx:Play()
end

-- Moves `p` along an arc from a to b (peak `height` above the straight line), nose along the path; spin = extra roll.
local function arc(c: Ctx, p: BasePart, a: Vector3, b: Vector3, height: number, seconds: number, spin: number?)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.min((os.clock() - t0) / seconds, 1)
		if not alive(c) or not p.Parent then
			conn:Disconnect()
			return
		end
		local function at(t: number): Vector3
			return a:Lerp(b, t) + V(0, math.sin(t * math.pi) * height, 0)
		end
		local here, ahead = at(k), at(math.min(k + 0.02, 1))
		local dir = if (ahead - here).Magnitude > 1e-3 then ahead else here + (b - a)
		p.CFrame = CFrame.lookAt(here, dir) * CFrame.Angles(0, 0, (spin or 0) * k)
		if k >= 1 then
			conn:Disconnect()
		end
	end)
end

builders.DolphinSnap = function(c)
	-- the rigged Blender dolphin (DolphinLook; the old mesh if it has not loaded): arc() flies its anchor, the Leap
	-- clip bends the body (kick out, stretch, nose down)
	local looks: { [BasePart]: any } = {}
	local function dolphin(): BasePart?
		local lk = DolphinLook.new(c.folder, Config.SURFACE_LIFE.Dolphin.Size.Z * 3)
		DolphinLook.Base(lk, "Swim")
		looks[lk.anchor] = lk
		return lk.anchor
	end
	local function leapClip(d: BasePart, seconds: number, clip: string?)
		local lk = looks[d]
		if lk then
			DolphinLook.Once(lk, clip or "Leap", 1.6 / seconds)
		end
	end
	local function gone(d: BasePart)
		local lk = looks[d]
		if lk then
			DolphinLook.Destroy(lk)
		else
			d:Destroy()
		end
	end
	local function A(x: number, y: number, z: number): Vector3
		local p = c.anchor * V(x, 0, z)
		return V(p.X, SURFACE + y, p.Z)
	end
	-- the claw: the live fight landmark (BossService tags it BossBar while the fight is on). It drifts in from far
	-- away just before this shot, so ask for it to load and wait a moment for it.
	local hitAt = mark(c, 1) + 1.6
	-- the dolphin is hit at the top of its leap, beside the crab: the claw swings out sideways across the sky
	local hitPoint = A(-55, 40, 64)
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(c.anchor * V(0, 30, 93), 3)
		end)
	end)
	local arm: Model? = nil
	local waitUntil = os.clock() + math.max(hitAt - 1.3 - (os.clock() - c.t0), 0)
	repeat
		for _, lm in CollectionService:GetTagged("BossBar") do
			local arms = lm:FindFirstChild("Arms")
			local a2 = arms and arms:FindFirstChild("Arm2")
			if a2 and a2:IsA("Model") and lm:GetAttribute("BossState") ~= nil and #a2:GetDescendants() > 0 then
				arm = a2
			end
		end
		if not arm then
			task.wait(0.1)
		end
	until arm or os.clock() >= waitUntil or not alive(c)
	if arm then
		local parts: { [BasePart]: CFrame } = {}
		for _, d in arm:GetDescendants() do
			if d:IsA("BasePart") then
				parts[d] = d.CFrame
			end
		end
		local box, size = arm:GetBoundingBox()
		local pivotPos = box.Position - V(0, size.Y / 2, 0)
		local dir = (hitPoint - pivotPos).Unit
		local up = V(0, 1, 0)
		local axis = up:Cross(dir)
		axis = if axis.Magnitude > 1e-3 then axis.Unit else V(1, 0, 0)
		local hitAngle = math.acos(math.clamp(up:Dot(dir), -1, 1))
		local swing = Instance.new("NumberValue")
		swing.Parent = c.folder
		local conn = RunService.RenderStepped:Connect(function()
			local turn = CFrame.new(pivotPos) * CFrame.fromAxisAngle(axis, hitAngle * swing.Value) * CFrame.new(-pivotPos)
			for p, cf in parts do
				p.CFrame = turn * cf
			end
		end)
		c.folder.Destroying:Once(function()
			conn:Disconnect()
			for p, cf in parts do
				if p.Parent then
					p.CFrame = cf
				end
			end
		end)
		after(c, hitAt - 0.9, function() -- wind up: lean the other way a little
			tween(swing, 0.55, { Value = -0.15 }, Enum.EasingStyle.Sine)
		end)
		after(c, hitAt - 0.35, function() -- SWAT
			tween(swing, 0.35, { Value = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		after(c, hitAt + 0.5, function() -- and back up
			tween(swing, 1.4, { Value = 0 }, Enum.EasingStyle.Sine)
		end)
	end
	-- the one that gets swatted: leaps up out of the sea and is hit at the top of its leap
	local d1 = dolphin()
	if d1 then
		local from = A(-85, 0, 62)
		after(c, hitAt - 0.9, function()
			splashAt(c, from, 3)
			leapClip(d1, 0.9)
			arc(c, d1, from, hitPoint, 12, 0.9)
		end)
		after(c, hitAt, function()
			-- knocked away, tumbling, into the sea beside the raft
			local land = A(-42, 0, 14)
			leapClip(d1, 0.9, "Spin") -- tumbling
			arc(c, d1, hitPoint, land, 8, 0.9, math.rad(720))
			task.delay(0.9, function()
				if alive(c) then
					splashAt(c, land, 6)
				end
			end)
			task.delay(1.5, function() -- pops up, fine, and dives away
				if alive(c) and d1.Parent then
					leapClip(d1, 0.8)
					arc(c, d1, land, A(-52, -6, -4), 5, 0.8)
				end
			end)
			task.delay(2.3, function()
				if alive(c) and d1.Parent then
					splashAt(c, A(-52, 0, -4), 3)
					gone(d1)
				end
			end)
		end)
	end
	-- its buddy leaps through just behind and gets away
	local d2 = dolphin()
	if d2 then
		local from = A(-95, 0, 66)
		after(c, hitAt - 0.6, function()
			splashAt(c, from, 3)
			leapClip(d2, 1.0)
			arc(c, d2, from, A(-62, 0, 64), 26, 1.0)
		end)
		after(c, hitAt + 0.4, function()
			splashAt(c, A(-62, 0, 64), 3)
			leapClip(d2, 1.0)
			arc(c, d2, A(-62, 0, 64), A(-28, 0, 58), 20, 1.0)
		end)
		after(c, hitAt + 1.4, function()
			splashAt(c, A(-28, 0, 58), 3)
			gone(d2)
		end)
	end
end

-- Your crew in the movie (story.md §6, brother A 2026-12-10: "some cut scenes can include players' crew avatars
-- too"): every crewmate on this screen (same CrewId, close to the shot, up to 6, you in the middle) is copied, posed in
-- a row on the deck and the real ones are hidden for the shot, so nobody is seen twice.
local function crewNear(at: Vector3): { Player }
	local mine = player:GetAttribute("CrewId")
	local list: { Player } = { player }
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if p ~= player and mine ~= nil and p:GetAttribute("CrewId") == mine and root and (root.Position - at).Magnitude < 80 then
			table.insert(list, p)
		end
	end
	while #list > 6 do
		table.remove(list)
	end
	return list
end

local function copyOf(c: Ctx, who: Player): Model?
	local char = who.Character
	if not (char and char:FindFirstChildOfClass("Humanoid") and char:FindFirstChild("HumanoidRootPart")) then
		return nil
	end
	char.Archivable = true
	local ok, copy = pcall(function()
		return char:Clone()
	end)
	if not ok or not copy then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ForceField") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.LocalTransparencyModifier = 0
		end
	end
	for _, d in copy:GetChildren() do -- tools and held gear stay out of the movie
		if d:IsA("Tool") or d:GetAttribute("GearLook") ~= nil or d.Name == "JobOutfit" then
			d:Destroy()
		end
	end
	local h = copy:FindFirstChildOfClass("Humanoid") :: Humanoid
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.PlatformStand = true
	;(copy:FindFirstChild("HumanoidRootPart") :: BasePart).Anchored = true
	copy.Name = "CrewActor"
	-- hide the real one on this screen for the shot
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		end
	end
	c.folder.Destroying:Once(function()
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = 0
			end
		end
	end)
	return copy
end

-- The deck under `pos`: the first thing below that is not a player or the movie itself, else the sea.
local function deckAt(c: Ctx, pos: Vector3): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = { c.folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	rp.FilterDescendantsInstances = ex
	rp.IgnoreWater = true
	local hit = workspace:Raycast(pos + V(0, 8, 0), V(0, -24, 0), rp)
	return math.max(if hit then hit.Position.Y else SURFACE, SURFACE)
end

-- Row of the crew round c.at (along the anchor's x), all facing `face` (world), playing `anims` (one each, in turn).
local function crewRow(c: Ctx, face: (Vector3) -> Vector3, anims: { string })
	local crew = crewNear(c.at)
	local n = #crew
	-- you stand in the middle: order the row so the local player is at the centre spot
	local order: { Player } = {}
	for i = 2, n do
		table.insert(order, crew[i])
	end
	table.insert(order, math.ceil(n / 2), player)
	local right = c.anchor.RightVector
	for i, who in order do
		local copy = copyOf(c, who)
		if copy then
			local p = c.at + right * ((i - (n + 1) / 2) * 3.6)
			local feet = V(p.X, deckAt(c, p), p.Z)
			put(copy, feet, face(feet))
			copy.Parent = c.folder
			play(copy, anims[(i - 1) % #anims + 1], true)
		end
	end
end

-- Boss intro: the crew looks up at the boss (the anchor's +Z side), the middle one points.
builders.CrewReady = function(c)
	local boss = c.anchor * V(0, 0, 100)
	crewRow(c, function()
		return boss
	end, { "Idle", "Point", "Idle" })
end
-- Alien drop: the crew backs off from the raft's middle, scared.
builders.CrewScared = function(c)
	local mid = c.anchor.Position
	crewRow(c, function()
		return mid
	end, { "Scared", "Point", "Scared" })
end
-- Boss beaten: the crew cheers, facing the camera side (the anchor's -Z).
-- Iggy Rex beaten (Cutscenes BossWinIggy): Rex the pipe man sits at the set's spot, facing the camera side (-Z),
-- a little green iguana and a red crab scurry off to the sea beside him.
builders.RexSits = function(c)
	hideMe(c) -- he sits where you may be standing
	local face = c.anchor * V(0, 0, -40)
	realActor(c, "Rex", c.at, face, "Sit")
	local look = CFrame.lookAt(c.at, Vector3.new(face.X, c.at.Y, face.Z))
	local lizard = part(c, Vector3.new(1.2, 0.8, 3), look * CFrame.new(3, 0.4, 0), Color3.fromRGB(90, 190, 70))
	local crab = part(c, Vector3.new(1.6, 0.7, 1.2), look * CFrame.new(-3, 0.35, 0.5), Color3.fromRGB(230, 70, 50))
	task.spawn(function()
		local t = 0
		while alive(c) and t < c.seconds do
			t += task.wait()
			lizard.CFrame = look * CFrame.new(3 + t * 4, 0.4, t * 1.5)
			crab.CFrame = look * CFrame.new(-3 - t * 4, 0.35, 0.5 + t)
		end
	end)
end
builders.CrewCheer = function(c)
	local front = c.anchor * V(0, 0, -40)
	crewRow(c, function()
		return front
	end, { "Cheer", "Dance", "Cheer", "Clap" })
end

-- Under the sea after the win (story.md §6 "Underwater shots"): the Deepwell badge from the crab's shell floats up
-- from the deep past the camera toward the light, trailing bubbles. The real badge on the sinking shell is hidden.
builders.BadgeRise = function(c)
	for _, lm in CollectionService:GetTagged("BossBar") do
		local b = lm:FindFirstChild("CrewBadge", true)
		if b and b:IsA("BasePart") then
			b.LocalTransparencyModifier = 1
			c.folder.Destroying:Once(function()
				if b.Parent then
					b.LocalTransparencyModifier = 0
				end
			end)
		end
	end
	local function A(x: number, y: number, z: number): Vector3
		return c.anchor * V(x, y, z)
	end
	local badge = Instance.new("Part")
	badge.Name = "Badge"
	badge.Shape = Enum.PartType.Cylinder
	badge.Size = V(0.5, 3.4, 3.4)
	badge.Color = Color3.fromRGB(255, 200, 60)
	badge.Material = Enum.Material.Metal
	badge.Anchored, badge.CanCollide, badge.CanQuery, badge.CanTouch = true, false, false, false
	badge.Parent = c.folder
	local face = Instance.new("Part")
	face.Name = "BadgeStar"
	face.Shape = Enum.PartType.Cylinder
	face.Size = V(0.56, 1.6, 1.6)
	face.Color = Color3.fromRGB(255, 245, 190)
	face.Material = Enum.Material.Neon
	face.Anchored, face.CanCollide, face.CanQuery, face.CanTouch = true, false, false, false
	face.Parent = c.folder
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 120)
	glow.Range = 14
	glow.Brightness = 2
	glow.Parent = badge
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255))
	bubbles.Size = NumberSequence.new(0.35, 0.1)
	bubbles.Lifetime = NumberRange.new(1, 1.6)
	bubbles.Rate = 18
	bubbles.Speed = NumberRange.new(3, 5)
	bubbles.SpreadAngle = Vector2.new(25, 25)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = badge
	local from, to = A(-18, -34, 94), A(-38, -4, 60)
	local t0 = os.clock()
	local seconds = math.max(c.seconds - 0.3, 1)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not alive(c) then
			conn:Disconnect()
			return
		end
		local k = math.min((os.clock() - t0) / seconds, 1)
		local e = 1 - (1 - k) * (1 - k) -- eases out as it nears the light
		local pos = from:Lerp(to, e) + V(math.sin(k * 7) * 0.8, 0, 0)
		local cf = CFrame.new(pos) * CFrame.Angles(0, k * 5, 0) -- a coin standing up, turning
		badge.CFrame = cf
		face.CFrame = cf
	end)
end

-- The set-building kit, for set modules kept in their own file (CineOpening adds "Flood" with Sets.Add).
Sets.Kit = {
	alive = alive, part = part, tween = tween, ground = ground, hideMe = hideMe, play = play, upOf = upOf, put = put,
	actor = actor, townie = townie, hold = hold, sign = sign, after = after, S = S, SC = SC, mark = mark, seaY = seaY,
	box = box, rig = rig, burst = burst, move = move, face = face, balloon = balloon, handOf = handOf, phone = phone,
	phones = phones, car = car, carAt = carAt, town = town, cinema = cinema, splashAt = splashAt, realActor = realActor, arc = arc,
	WHITE = WHITE, GLASS = GLASS, BALLOONS = BALLOONS, SURFACE = SURFACE,
}
function Sets.Add(name: string, builder: (any) -> ())
	builders[name] = builder
end

-- Builds set `name` into `folder`. anchor = the cutscene's anchor; at = the scene's spot (world); stage = the scene's
-- frame (world; x right, y up, -z out to sea); marks = seconds into the scene each shot starts.
function Sets.Build(name: string, folder: Folder, anchor: CFrame, at: Vector3, seconds: number, stage: CFrame?, marks: { number }?)
	local b = builders[name]
	if not b then
		return
	end
	-- The game's own helper camps stay out of the movie (they sit at random places, maybe right on a set).
	local camps = workspace:FindFirstChild("Camps")
	if camps then
		local hidden, off = {}, {}
		for _, d in camps:GetDescendants() do
			if d:IsA("BasePart") and d.LocalTransparencyModifier < 1 then
				d.LocalTransparencyModifier = 1
				table.insert(hidden, d)
			elseif (d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("Fire") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Smoke")) and (d :: any).Enabled then
				(d :: any).Enabled = false
				table.insert(off, d)
			end
		end
		folder.Destroying:Once(function()
			for _, d in hidden do
				d.LocalTransparencyModifier = 0
			end
			for _, d in off do
				(d :: any).Enabled = true
			end
		end)
	end
	local ctx: Ctx = { folder = folder, anchor = anchor, at = at, seconds = seconds, stage = stage or CFrame.lookAt(at, at + anchor.LookVector), marks = marks or { 0 }, t0 = os.clock() }
	local ok, err = pcall(b, ctx)
	if not ok then
		warn("[CutsceneSets]", name, err)
	end
end

return Sets
