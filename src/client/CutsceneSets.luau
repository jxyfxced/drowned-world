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

local player = Players.LocalPlayer
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local V = Vector3.new

local Sets = {}

-- stage: the scene's frame in world space (x right, y up, -z out to sea); marks: seconds into the scene each shot
-- starts, so a set can time what happens to the cuts.
type Ctx = { folder: Folder, anchor: CFrame, at: Vector3, seconds: number, stage: CFrame, marks: { number } }

local function alive(c: Ctx): boolean
	return c.folder.Parent ~= nil
end

local function part(c: Ctx, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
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

-- Anchor-space direction to world.
local function dir(c: Ctx, v: Vector3): Vector3
	return c.anchor:VectorToWorldSpace(v)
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
		r.CFrame = CFrame.lookAt(V(feet.X, y, feet.Z), V(face.X, y, face.Z))
	end
end

-- Walk / run an actor to `feet` over `seconds` (root tweened, legs animated).
local function go(model: Model, feet: Vector3, seconds: number, anim: string?)
	local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return
	end
	play(model, anim or "Run", true)
	local y = feet.Y + upOf(model)
	local goal = V(feet.X, y, feet.Z)
	local from = r.Position
	local flat = V(goal.X - from.X, 0, goal.Z - from.Z)
	local look = if flat.Magnitude > 0.1 then goal + flat.Unit else goal + r.CFrame.LookVector
	r.CFrame = CFrame.lookAt(from, V(look.X, from.Y, look.Z))
	tween(r, seconds, { CFrame = CFrame.lookAt(goal, V(look.X, y, look.Z)) }, Enum.EasingStyle.Linear)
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
		if d:IsA("Tool") or d:GetAttribute("GearLook") ~= nil then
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

-- Gully, your gull (the Studio AI gull mesh, Config.BIRD_LOOKS.Gull). Move it by setting / tweening g.target
-- (a CFrameValue: where it is, looking where it faces); g.flap = 1 flying, 0 standing (wings folded).
type Gull = { target: CFrameValue, flap: number }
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
		end
	end
	local m = meshCache[id]
	return if m then m:Clone() else nil
end

local function gull(c: Ctx, cf: CFrame, flap: number?): Gull
	local g: Gull = { target = Instance.new("CFrameValue"), flap = flap or 1 }
	g.target.Value = cf
	g.target.Parent = c.folder
	task.spawn(function()
		local look = (Config.BIRD_LOOKS :: any).Gull
		local k = look.Scale * 0.75
		local body = mesh(look.Body[1], look.Body[2])
		local wl = mesh(look.L[1], look.L[2])
		local wr = mesh(look.R[1], look.R[2])
		if not (body and wl and wr) or not alive(c) then
			return
		end
		body.Size = look.Body[3] * k
		body.Parent = c.folder
		local wings = {}
		for i, w in { wl, wr } do
			local info = if i == 1 then look.L else look.R
			w.Size = info[3] * k
			w.Parent = c.folder
			local off = info[4] * k
			local side = if i == 1 then -1 else 1
			local h = V(off.X - side * w.Size.X / 2, off.Y - w.Size.Y / 2, off.Z)
			table.insert(wings, { w, CFrame.new(h), CFrame.new(off - h), side })
		end
		local turn = CFrame.Angles(0, math.pi, 0)
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if not alive(c) then
				conn:Disconnect()
				return
			end
			local cf2 = g.target.Value * turn
			body.CFrame = cf2
			local f = math.sin(os.clock() * 12) * 0.7 * g.flap
			local r = 1 - g.flap -- standing: wings folded back along its body
			for _, w in wings do
				w[1].CFrame = cf2 * w[2] * CFrame.Angles(1.1 * r, 0, 0) * CFrame.Angles(0, w[4] * -1.35 * r, 0) * CFrame.Angles(0, 0, w[4] * f) * w[3]
			end
		end)
	end)
	return g
end

local function after(c: Ctx, seconds: number, fn: () -> ())
	task.delay(math.max(seconds, 0), function()
		if alive(c) then
			fn()
		end
	end)
end

-- Stage space -> world.
local function S(c: Ctx, x: number, y: number, z: number): Vector3
	return c.stage * V(x, y, z)
end

local function mark(c: Ctx, i: number): number
	return c.marks[i] or 0
end

-- Height of the ground under the stage, in stage space (pier deck, else the sea).
local function floorY(c: Ctx): number
	return ground(c, c.at) - c.stage.Position.Y
end

local function seaY(c: Ctx): number
	return SURFACE - c.stage.Position.Y
end

-- The pier before the flood (the real one is drowned now): a dry boardwalk on posts under the flashback scenes.
local function boardwalk(c: Ctx, y: number)
	local wood = Color3.fromRGB(160, 112, 70)
	part(c, V(12, 1, 70), CFrame.new(S(c, 0, y - 0.55, 8)) * c.stage.Rotation, wood, Enum.Material.WoodPlanks)
	for _, x in { -5.5, 5.5 } do
		part(c, V(0.3, 0.3, 70), CFrame.new(S(c, x, y + 2.6, 8)) * c.stage.Rotation, Color3.fromRGB(240, 236, 226)) -- rail
		for z = -24, 40, 8 do
			part(c, V(0.3, 2.6, 0.3), CFrame.new(S(c, x, y + 1.3, z)), Color3.fromRGB(240, 236, 226))
			part(c, V(1.2, 30, 1.2), CFrame.new(S(c, x, y - 16, z)), Color3.fromRGB(110, 80, 52), Enum.Material.Wood) -- posts
		end
	end
end

local BALLOONS = { Color3.fromRGB(255, 80, 90), Color3.fromRGB(255, 210, 60), Color3.fromRGB(80, 200, 255), Color3.fromRGB(120, 230, 120), Color3.fromRGB(200, 120, 255) }
local CROWD = {
	{ Color3.fromRGB(234, 192, 160), Color3.fromRGB(240, 90, 90), Color3.fromRGB(60, 70, 120) },
	{ Color3.fromRGB(150, 100, 70), Color3.fromRGB(255, 200, 60), Color3.fromRGB(240, 240, 240) },
	{ Color3.fromRGB(196, 140, 100), Color3.fromRGB(80, 180, 230), Color3.fromRGB(70, 60, 50) },
	{ Color3.fromRGB(120, 80, 56), Color3.fromRGB(120, 210, 120), Color3.fromRGB(40, 80, 140) },
}

local function balloons(c: Ctx, centre: Vector3, count: number, rise: number, seconds: number)
	local rng = Random.new(7)
	local side, out = c.stage.RightVector, c.stage.LookVector
	for i = 1, count do
		local start = centre + side * rng:NextNumber(-12, 12) + out * rng:NextNumber(-2, 8) + V(0, rng:NextNumber(4, 8), 0)
		local b = part(c, V(1.6, 2, 1.6), CFrame.new(start), BALLOONS[(i - 1) % #BALLOONS + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		local str = part(c, V(0.08, 3, 0.08), CFrame.new(start - V(0, 2.4, 0)), Color3.new(1, 1, 1))
		local up = V(rng:NextNumber(-3, 3), rise * rng:NextNumber(0.7, 1.2), rng:NextNumber(-3, 3))
		tween(b, seconds, { CFrame = CFrame.new(start + up) }, Enum.EasingStyle.Linear)
		tween(str, seconds, { CFrame = CFrame.new(start + up - V(0, 2.4, 0)) }, Enum.EasingStyle.Linear)
	end
end

local function confetti(c: Ctx, where: Vector3)
	local p = part(c, V(20, 1, 6), CFrame.new(where), Color3.new(1, 1, 1))
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, BALLOONS[1]), ColorSequenceKeypoint.new(0.5, BALLOONS[2]), ColorSequenceKeypoint.new(1, BALLOONS[3]) })
	e.Rate = 50
	e.Lifetime = NumberRange.new(2, 3)
	e.Speed = NumberRange.new(2, 5)
	e.Acceleration = V(0, -6, 0)
	e.Size = NumberSequence.new(0.4)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Parent = p
end

-- The Deepwell rig out at sea at `base` (world, on the water): legs, deck, tower, a drill that goes down, a flare.
local function rig(c: Ctx, base: Vector3): BasePart
	local yellow, red, white = Color3.fromRGB(250, 200, 40), Color3.fromRGB(220, 60, 50), Color3.fromRGB(240, 240, 240)
	local toShore = V(c.stage.Position.X - base.X, 0, c.stage.Position.Z - base.Z).Unit
	-- The Studio AI rig (Config.CUTSCENE_RIG_MESH: legs, deck, striped tower, cabin, helipad); plain parts if it
	-- can't load.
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
	local drill = part(c, V(1.4, 30, 1.4), CFrame.new(base + V(0, 2, 0)), Color3.fromRGB(70, 70, 80), Enum.Material.Metal)
	task.spawn(function()
		local a, t0 = 0, os.clock()
		while alive(c) do
			a += 0.25
			local down = math.min(os.clock() - t0, 10) * 0.6 -- down, down, down
			drill.CFrame = CFrame.new(base + V(0, 2 - down, 0)) * CFrame.Angles(0, a, 0)
			task.wait()
		end
	end)
	part(c, V(14, 0.8, 0.8), CFrame.new(base + V(17, 18, 0)), yellow, Enum.Material.Metal)
	local flame = part(c, V(2.4, 3.4, 2.4), CFrame.new(base + V(24.5, 19.5, 0)), Color3.fromRGB(255, 150, 40), Enum.Material.Neon, Enum.PartType.Ball)
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 12
	fire.Parent = flame
	return flame
end

-- A flat-roofed house sticking out of the flood (Palm Street), roof top at stage height `top`; the water sheet
-- rises from `waterFrom` to `waterTo` over the scene. Neighbours' roofs and junk around it.
local function roof(c: Ctx, top: number, waterFrom: number, waterTo: number, night: boolean?)
	-- Clear the real town's bits (lamp posts, wires) that stand where this roof is, just for the movie.
	-- (Scan by position: many map parts can't be found by a box query.)
	local hidden = {}
	local centre = c.stage.Position
	local root = workspace:FindFirstChild("Map") or workspace
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and not p:IsDescendantOf(c.folder) and p.LocalTransparencyModifier < 1 then
			local d = Vector2.new(p.Position.X - centre.X, p.Position.Z - centre.Z).Magnitude
			if d < 19 + math.min(p.Size.Magnitude / 2, 12) and p.Position.Y + p.Size.Y / 2 > centre.Y + top - 3 then
				p.LocalTransparencyModifier = 1
				table.insert(hidden, p)
			end
		end
	end
	c.folder.Destroying:Once(function()
		for _, p in hidden do
			p.LocalTransparencyModifier = 0
		end
	end)
	local wall = Color3.fromRGB(245, 215, 170)
	part(c, V(20, 12, 16), CFrame.new(S(c, 0, top - 6.5, 0)) * c.stage.Rotation, wall, Enum.Material.Concrete)
	part(c, V(21, 1, 17), CFrame.new(S(c, 0, top - 0.5, 0)) * c.stage.Rotation, Color3.fromRGB(190, 90, 70), Enum.Material.Slate)
	part(c, V(2, 4, 2), CFrame.new(S(c, -7, top + 2, -5)) * c.stage.Rotation, Color3.fromRGB(160, 80, 60), Enum.Material.Brick) -- chimney
	part(c, V(0.2, 7, 0.2), CFrame.new(S(c, 7, top + 3.5, -5)), Color3.fromRGB(120, 120, 130), Enum.Material.Metal) -- TV aerial
	part(c, V(3, 0.2, 0.2), CFrame.new(S(c, 7, top + 6.5, -5)) * c.stage.Rotation, Color3.fromRGB(120, 120, 130), Enum.Material.Metal)
	local rng = Random.new(5)
	for i = 1, 7 do
		local a = (i / 7) * math.pi * 2
		local d = rng:NextNumber(38, 70)
		local h = rng:NextNumber(-1, 3)
		local p = S(c, math.cos(a) * d, waterTo + h - 4, math.sin(a) * d - 10)
		part(c, V(rng:NextNumber(14, 22), 8, rng:NextNumber(12, 18)), CFrame.new(p) * CFrame.Angles(0, a, 0), wall:Lerp(Color3.fromRGB(200, 170, 140), rng:NextNumber()), Enum.Material.Concrete)
		part(c, V(16, 1, 14), CFrame.new(p + V(0, 4.5, 0)) * CFrame.Angles(0, a, 0), Color3.fromRGB(170, 80, 60), Enum.Material.Slate)
	end
	local water = part(c, V(400, 1, 400), CFrame.new(S(c, 0, waterFrom, 0)), if night then Color3.fromRGB(20, 50, 80) else Color3.fromRGB(50, 150, 190), Enum.Material.Glass)
	water.Transparency = 0.15
	tween(water, c.seconds, { CFrame = CFrame.new(S(c, 0, waterTo, 0)) }, Enum.EasingStyle.Linear)
	for _ = 1, 6 do
		local p = S(c, rng:NextNumber(-30, 30), waterTo + 0.3, rng:NextNumber(-40, -12))
		local junk = part(c, V(rng:NextNumber(2, 5), 0.6, rng:NextNumber(1, 2)), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks)
		tween(junk, c.seconds, { CFrame = CFrame.new(p + c.stage.RightVector * 8) * CFrame.Angles(0, rng:NextNumber(0, 3), 0) }, Enum.EasingStyle.Linear)
	end
end

local function radio(c: Ctx, where: Vector3, face: Vector3)
	part(c, V(1.6, 1, 0.7), CFrame.lookAt(where + V(0, 0.5, 0), face + V(0, 0.5, 0)), Color3.fromRGB(230, 70, 50))
	part(c, V(0.1, 1.6, 0.1), CFrame.new(where + V(0.6, 1.6, 0)), Color3.fromRGB(180, 180, 190), Enum.Material.Metal)
end

-- Scenes (Config.STORY_OPENING) ---------------------------------------------------------------------------------------

local builders: { [string]: (Ctx) -> () } = {}

-- 1. The party on the pier; then you sit with fries, a gull lands, you share, it's your friend.
builders.Party = function(c)
	hideMe(c)
	local y = math.max(floorY(c), seaY(c) + 2.5) -- before the flood the pier stood above the sea
	boardwalk(c, y)
	local me = actor(c, S(c, 0, y, 0), S(c, -2, y, 30), "Laugh")
	-- The town at the party, each doing their own thing (no one stands and waves at the camera):
	-- Grandpa Joe leans on the rail looking at the sea, a kid dances by the balloons, two friends chat and laugh.
	local PARTY = {
		{ x = -5.0, z = -3, face = V(-20, 0, -3), anim = "Lean" },
		{ x = 4.4, z = -4, face = V(2, 0, -6.5), anim = "Talk" },
		{ x = -2.5, z = -7, face = V(-0.7, 0, 20), anim = "Dance" },
		{ x = 2, z = -6.5, face = V(4.4, 0, -4), anim = "Laugh" },
	}
	for i, look in CROWD do
		local r = PARTY[i]
		local m = npc(c, S(c, r.x, y, r.z), S(c, r.face.X, y, r.face.Z), look[1], look[2], look[3], r.anim)
		if r.anim == "Talk" then
			hold(m, V(0.5, 0.8, 0.5), Color3.fromRGB(240, 80, 70)) -- a party cup
		end
	end
	for _, sx in { -5.6, 5.6 } do
		part(c, V(0.6, 11, 0.6), CFrame.new(S(c, sx, y + 5.5, -9)), Color3.fromRGB(240, 240, 240))
	end
	sign(c, V(11.5, 3.4, 0.3), CFrame.lookAt(S(c, 0, y + 9.5, -9), S(c, 0, y + 9.5, -4)), Color3.fromRGB(40, 110, 220), "DEEPWELL FAMILY FUN DAY!", Color3.fromRGB(255, 230, 90))
	balloons(c, S(c, 0, y, -4), 10, 3, c.seconds)
	confetti(c, S(c, 0, y + 14, -2))
	-- Shot 2: you sit on a crate with your fries; a gull flies in and lands next to you.
	part(c, V(2.4, 1.6, 2.4), CFrame.new(S(c, 3, y + 0.8, 0.6)) * c.stage.Rotation, Color3.fromRGB(176, 130, 80), Enum.Material.WoodPlanks)
	local fries = part(c, V(0.8, 1, 0.5), CFrame.new(S(c, 4.3, y + 2.1, 0.8)) * c.stage.Rotation, Color3.fromRGB(220, 50, 40))
	local tops = part(c, V(0.6, 0.5, 0.3), CFrame.new(S(c, 4.3, y + 2.8, 0.8)) * c.stage.Rotation, Color3.fromRGB(255, 215, 70))
	fries.Transparency, tops.Transparency = 1, 1
	local g = gull(c, CFrame.lookAt(S(c, 30, y + 30, -40), S(c, 6.2, y + 1, 1.2)))
	after(c, mark(c, 2) - 0.2, function()
		if me then
			put(me, S(c, 3, y + 1.6, 0.6), S(c, 3, y, 10), 1.6)
			play(me, "Sit", true)
		end
		fries.Transparency, tops.Transparency = 0, 0
		local land = CFrame.lookAt(S(c, 6.4, y + 0.6, 1.4), S(c, 4.3, y + 0.6, 0.8))
		g.target.Value = CFrame.lookAt(S(c, 16, y + 12, -10), land.Position)
		TweenService:Create(g.target, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = land }):Play()
		after(c, 2.2, function()
			g.flap = 0
		end)
	end)
	-- Shot 3: you throw it a fry; it gulps it down and hops up close to you.
	after(c, mark(c, 3) + 0.3, function()
		if me then
			play(me, "Throw", false)
		end
		local from = S(c, 3.8, y + 3, 0.8)
		local to = S(c, 6.4, y + 1, 1.4)
		local fry = part(c, V(0.2, 0.2, 0.7), CFrame.new(from), Color3.fromRGB(255, 215, 70))
		task.spawn(function()
			local t0 = os.clock()
			while alive(c) and os.clock() - t0 < 0.6 do
				local k = (os.clock() - t0) / 0.6
				fry.CFrame = CFrame.new(from:Lerp(to, k) + V(0, math.sin(k * math.pi) * 2, 0)) * CFrame.Angles(k * 9, k * 5, 0)
				task.wait()
			end
			fry:Destroy()
			local base = g.target.Value
			for _ = 1, 3 do -- gulp
				g.target.Value = base * CFrame.new(0, 0, -0.25) * CFrame.Angles(math.rad(-25), 0, 0)
				task.wait(0.12)
				g.target.Value = base
				task.wait(0.12)
			end
			task.wait(0.5)
			if alive(c) then
				TweenService:Create(g.target, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Value = CFrame.lookAt(S(c, 5, y + 1.9, 0.9), S(c, 3, y + 3, 0.6)) }):Play()
			end
		end)
		after(c, 1.2, function()
			if me then
				play(me, "Sit", true)
			end
		end)
	end)
end

-- 2. Mr. Garrison on his stage, the rig out at sea behind him; then the drill going down.
builders.Stage = function(c)
	local y = math.max(floorY(c), seaY(c) + 2.5) -- before the flood the pier stood above the sea
	boardwalk(c, y)
	part(c, V(8, 1.6, 6), CFrame.new(S(c, 0, y + 0.8, -1)) * c.stage.Rotation, Color3.fromRGB(40, 70, 130))
	sign(c, V(8, 1.4, 0.3), CFrame.lookAt(S(c, 0, y + 0.8, 2.2), S(c, 0, y + 0.8, 10)), Color3.fromRGB(30, 60, 120), "DEEPWELL", Color3.fromRGB(255, 220, 80))
	local boss = npc(c, S(c, 0, y + 1.6, 0), S(c, 0, y + 1.6, 10), Color3.fromRGB(226, 180, 150), Color3.fromRGB(50, 55, 70), Color3.fromRGB(40, 44, 55), "Speech", Color3.fromRGB(250, 200, 40))
	hold(boss, V(0.3, 0.9, 0.3), Color3.fromRGB(40, 40, 45)) -- the microphone
	for i, look in CROWD do -- the crowd in front of the stage: clapping, a phone photo, pointing out at the rig
		local x = ({ -3.4, 3.4, -3.2, 3.2 })[i]
		local z = ({ 2.6, 3, 5.6, 6 })[i]
		local m = npc(c, S(c, x, y, z), S(c, 0, y, 0), look[1], look[2], look[3], ({ "Clap", "Photo", "Point", "Clap" })[i])
		if i == 2 then
			hold(m, V(0.5, 0.9, 0.12), Color3.fromRGB(30, 30, 36)) -- the phone
		end
	end
	rig(c, S(c, 0, seaY(c), -200))
end

-- 3. 2:14 pm: the pier shakes, you cover your head, the crowd runs, the balloons fly off; out at sea the rig bursts.
builders.Quake = function(c)
	hideMe(c)
	local y = math.max(floorY(c), seaY(c) + 2.5) -- before the flood the pier stood above the sea
	boardwalk(c, y)
	actor(c, S(c, 0, y, 0), S(c, -4, y, 20), "Scared")
	for i, look in CROWD do
		local from = S(c, -7.5 + i * 3, y, -4 - i)
		local m = npc(c, from, from + c.stage.RightVector, look[1], look[2], look[3], "Scared")
		if m then
			after(c, 0.8 + i * 0.3, function()
				go(m, S(c, -7.5 + i * 3, y, 40), 4)
			end)
		end
	end
	balloons(c, S(c, 0, y, -3), 10, 60, 4)
	local rng = Random.new(3)
	for i = 1, 6 do
		local p = S(c, rng:NextNumber(-4.5, 4.5), y + 1.5, rng:NextNumber(-8, 4))
		local box = part(c, V(3, 3, 3), CFrame.new(p), Color3.fromRGB(196, 140, 80), Enum.Material.WoodPlanks)
		local spin = rng:NextNumber(0, 3)
		local tip = math.rad(rng:NextNumber(30, 80))
		after(c, 0.3 + i * 0.3, function()
			tween(box, 0.6, { CFrame = CFrame.new(p - V(0, 0.5, 0)) * CFrame.Angles(tip, spin, 0) }, Enum.EasingStyle.Bounce)
		end)
	end
	local dustPart = part(c, V(24, 1, 24), CFrame.new(S(c, 0, y, 0)), Color3.new(1, 1, 1))
	dustPart.Transparency = 1
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(Color3.fromRGB(200, 180, 150))
	dust.Rate = 25
	dust.Lifetime = NumberRange.new(1.5, 2.5)
	dust.Speed = NumberRange.new(2, 4)
	dust.Size = NumberSequence.new(2, 5)
	dust.Transparency = NumberSequence.new(0.4, 1)
	dust.Parent = dustPart
	-- Out at sea: the rig's flare bursts and the sea boils round it.
	local base = S(c, 0, seaY(c), -200)
	local flame = rig(c, base)
	after(c, mark(c, 2) + 0.6, function()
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
	end)
end

-- The wave rolls in from the sea; you run down the pier toward town, your gull flying above you.
-- Run (the cold open): the wave stays behind you. Hit (the climax): it catches up and crashes over the pier.
local function runScene(c: Ctx, waveEnd: number)
	hideMe(c)
	local y = math.max(floorY(c), seaY(c) + 2.5)
	part(c, V(9, 1, 110), CFrame.new(S(c, 0, y - 0.5, 0)) * c.stage.Rotation, Color3.fromRGB(150, 105, 65), Enum.Material.WoodPlanks) -- boardwalk
	local me = actor(c, S(c, 0, y, -34), S(c, 0, y, 0), "Run")
	if me then
		go(me, S(c, 0, y, 22), c.seconds, "Run")
	end
	local g = gull(c, CFrame.lookAt(S(c, 2, y + 9, -38), S(c, 2, y + 9, 0)))
	TweenService:Create(g.target, TweenInfo.new(c.seconds, Enum.EasingStyle.Linear), { Value = CFrame.lookAt(S(c, 2, y + 9, 26), S(c, 2, y + 9, 60)) }):Play()
	for i, look in CROWD do
		local x = ({ -3, 3, -2, 2.5 })[i]
		local m = npc(c, S(c, x, y, -26 + i * 4), S(c, x, y, 60), look[1], look[2], look[3], "Run")
		if m then
			go(m, S(c, x, y, 14 + i), c.seconds, "Run")
		end
	end
	-- The wave: a tall wall of water rolling in from the sea, foam on its front.
	local wy = seaY(c)
	local wave = part(c, V(600, 40, 50), CFrame.new(S(c, 0, wy + 18, -170)) * c.stage.Rotation, Color3.fromRGB(30, 140, 170), Enum.Material.Glass)
	wave.Transparency = 0.1
	local foam = part(c, V(600, 6, 8), CFrame.new(S(c, 0, wy + 37, -146)) * c.stage.Rotation, Color3.fromRGB(240, 252, 255))
	tween(wave, c.seconds, { CFrame = CFrame.new(S(c, 0, wy + 18, waveEnd)) * c.stage.Rotation }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(foam, c.seconds, { CFrame = CFrame.new(S(c, 0, wy + 37, waveEnd + 24)) * c.stage.Rotation }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local spray = Instance.new("ParticleEmitter")
	spray.Color = ColorSequence.new(Color3.fromRGB(240, 252, 255))
	spray.Rate = 120
	spray.Lifetime = NumberRange.new(1, 2)
	spray.Speed = NumberRange.new(6, 14)
	spray.Size = NumberSequence.new(3, 8)
	spray.Transparency = NumberSequence.new(0.2, 1)
	spray.Parent = foam
end
builders.Run = function(c)
	runScene(c, -75)
end
builders.Hit = function(c)
	runScene(c, 10)
end

-- 5. Flood day 40: you sit on your roof with a radio and your gull; the water creeps up.
builders.Roof = function(c)
	hideMe(c)
	local top = 5
	roof(c, top, -2, 1)
	local me = actor(c, S(c, 0, top, 0), S(c, 0, top, 10), "Sit")
	if me then
		put(me, S(c, 0, top, 0), S(c, 0, top, 10), 1.6)
	end
	radio(c, S(c, 1.6, top, 0.8), S(c, 1.6, top, 10))
	gull(c, CFrame.lookAt(S(c, -1.8, top + 0.6, 0.4), S(c, 0, top + 0.6, 5)), 0)
	-- They have been up here for weeks: a blanket and a bag.
	part(c, V(3, 0.3, 2), CFrame.new(S(c, -3, top + 0.15, -2)) * c.stage.Rotation, Color3.fromRGB(90, 140, 200), Enum.Material.Fabric)
	part(c, V(1.2, 1.4, 0.8), CFrame.new(S(c, 3.5, top + 0.7, -1.5)) * c.stage.Rotation, Color3.fromRGB(200, 120, 50), Enum.Material.Fabric)
end

-- 6. Night, flood day 90: a crate drifts up... opens an eye... you lift your lantern and it backs off.
builders.Night = function(c)
	hideMe(c)
	local top = 5
	roof(c, top, 1, 1.5, true)
	local wy = 1.6
	local me = actor(c, S(c, 0, top, -1), S(c, 0, top, -20), "Idle")
	local lantern = hold(me, V(0.8, 1.1, 0.8), Color3.fromRGB(255, 210, 120), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Range = 12
	light.Brightness = 2
	light.Shadows = true
	light.Parent = lantern or c.folder
	gull(c, CFrame.lookAt(S(c, 1.6, top + 0.6, 1.5), S(c, 1.6, top + 0.6, 10)), 0)
	local box = part(c, V(3, 3, 3), CFrame.new(S(c, 0, wy, -40)), Color3.fromRGB(176, 128, 76), Enum.Material.WoodPlanks)
	local eye = part(c, V(0.1, 0.1, 0.1), CFrame.new(S(c, 0, wy, -40)), Color3.fromRGB(255, 230, 90), Enum.Material.Neon, Enum.PartType.Ball)
	local pupil = part(c, V(0.05, 0.05, 0.05), CFrame.new(S(c, 0, wy, -40)), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	task.spawn(function()
		local t0 = os.clock()
		while alive(c) do
			local t = os.clock() - t0
			local z, open
			if t < mark(c, 2) then
				z = -40 + math.min(t / 3.2, 1) * 28 -- drifts in
				open = math.clamp((t - 3.4) / 0.4, 0, 1)
			else
				local k = math.clamp((t - mark(c, 2) - 0.8) / 2.5, 0, 1)
				z = -12 - k * 24 -- backs off from the light
				open = 1 - k * 0.6
			end
			local pos = S(c, 0, wy + math.sin(t * 2) * 0.25, z)
			local face = CFrame.lookAt(pos, S(c, 0, wy, 10))
			box.CFrame = face * CFrame.Angles(0, 0, math.sin(t * 1.5) * 0.08)
			eye.Size = V(1.1, 1.1 * open + 0.05, 0.4)
			eye.CFrame = face * CFrame.new(0, 0.5, -1.55)
			pupil.Size = V(0.45, 0.45 * open + 0.02, 0.3)
			pupil.CFrame = face * CFrame.new(0, 0.5, -1.72)
			task.wait()
		end
	end)
	-- Shot 2: you hold the lantern up high; its light grows and the thing backs away.
	after(c, mark(c, 2), function()
		if me then
			play(me, if (Config.CUTSCENE_ANIMS :: any).Lantern then "Lantern" else "Cheer", false, 0.6)
		end
		tween(light, 1.2, { Range = 30, Brightness = 4 })
	end)
end

-- 7. Day 366: the radio crackles, Juno's voice; you stand and point east at the far towers.
builders.Voice = function(c)
	hideMe(c)
	local top = 5
	roof(c, top, 0.5, 0.5)
	local me = actor(c, S(c, 0, top, 0), S(c, 0, top, -20), "Radio")
	hold(me, V(0.7, 1.1, 0.4), Color3.fromRGB(230, 70, 50))
	gull(c, CFrame.lookAt(S(c, 1.8, top + 0.6, 0.6), S(c, 1.8, top + 0.6, -10)), 0)
	-- The Last City, far out: towers and a seawall in the haze (no beacon).
	local rng = Random.new(11)
	local sea = seaY(c)
	for i = -6, 6 do
		local hgt = rng:NextNumber(30, 90)
		local p = part(c, V(16, hgt, 16), CFrame.new(S(c, i * 22, sea + hgt / 2, -620 + rng:NextNumber(-20, 20))), Color3.fromRGB(240, 220, 190))
		p.Transparency = 0.25
	end
	part(c, V(300, 6, 10), CFrame.new(S(c, 0, sea + 3, -590)) * c.stage.Rotation, Color3.fromRGB(200, 200, 205), Enum.Material.Concrete)
end

-- 8. Next morning at the marina: you hammer planks onto barrels; the raft takes shape.
builders.Build = function(c)
	hideMe(c)
	local wy = seaY(c)
	for _, x in { -4, 4 } do
		for _, z in { -4, 4 } do
			part(c, V(4, 3, 3), CFrame.new(S(c, x, wy, z)) * c.stage.Rotation * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(46, 92, 150), Enum.Material.Plastic, Enum.PartType.Cylinder)
		end
	end
	local deckY = wy + 1.8
	local me = actor(c, S(c, 0, deckY + 0.25, 2), S(c, 0, deckY, -3), "Hammer")
	hold(me, V(0.3, 1.2, 0.3), Color3.fromRGB(110, 80, 50))
	for i = 1, 6 do
		local goal = CFrame.new(S(c, 0, deckY, -5 + (i - 1) * 2)) * c.stage.Rotation
		local plank = part(c, V(11, 0.5, 1.8), goal + V(0, 4, 0), Color3.fromRGB(170, 120, 72), Enum.Material.WoodPlanks)
		plank.Transparency = 1
		after(c, 0.3 + (i - 1) * 0.5, function()
			plank.Transparency = 0
			tween(plank, 0.35, { CFrame = goal }, Enum.EasingStyle.Bounce)
		end)
	end
	gull(c, CFrame.lookAt(S(c, 4, deckY + 0.6, -4), S(c, 0, deckY, 0)), 0)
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
	local ctx: Ctx = { folder = folder, anchor = anchor, at = at, seconds = seconds, stage = stage or CFrame.lookAt(at, at + anchor.LookVector), marks = marks or { 0 } }
	local ok, err = pcall(b, ctx)
	if not ok then
		warn("[CutsceneSets]", name, err)
	end
end

return Sets
