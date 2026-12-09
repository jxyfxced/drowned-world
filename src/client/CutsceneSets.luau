--!strict
-- Props and actors for cutscene shots (Cutscenes Shot.Set; the opening movie, Config.STORY_OPENING). Client only,
-- looks only: Cutscene.client calls Build(name, folder, anchor, at, seconds) when a shot starts and destroys the folder
-- when it ends. Actors are a copy of YOUR character playing a Studio AI animation (Config.CUTSCENE_ANIMS), so the
-- movie is about you. Everything else is simple parts, moved with tweens over the shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local SURFACE = Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
local V = Vector3.new

local Sets = {}

type Ctx = { folder: Folder, anchor: CFrame, at: Vector3, seconds: number }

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

local function tween(inst: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), goal):Play()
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

-- A copy of your character standing at `feet`, facing `face` (world), playing Config.CUTSCENE_ANIMS[anim].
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
	-- Tools and held gear stay out of the movie.
	for _, d in copy:GetChildren() do
		if d:IsA("Tool") or d:GetAttribute("GearLook") ~= nil then
			d:Destroy()
		end
	end
	local h = copy:FindFirstChildOfClass("Humanoid") :: Humanoid
	local r = copy:FindFirstChild("HumanoidRootPart") :: BasePart
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.PlatformStand = true
	r.Anchored = true
	local up = h.HipHeight + r.Size.Y / 2
	local flat = V(face.X, feet.Y + up, face.Z)
	r.CFrame = CFrame.lookAt(feet + V(0, up, 0), flat)
	copy.Name = "Actor"
	copy.Parent = c.folder
	local id = anim and (Config.CUTSCENE_ANIMS :: any)[anim]
	if id then
		local animator = h:FindFirstChildOfClass("Animator") or Instance.new("Animator", h)
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. id
		local okLoad, track = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if okLoad and track then
			track.Looped = anim ~= "Wake"
			track:Play(0.1)
		end
	end
	return copy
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

local BALLOONS = { Color3.fromRGB(255, 80, 90), Color3.fromRGB(255, 210, 60), Color3.fromRGB(80, 200, 255), Color3.fromRGB(120, 230, 120), Color3.fromRGB(200, 120, 255) }

-- Shots --------------------------------------------------------------------------------------------------------------

local builders: { [string]: (Ctx) -> () } = {}

builders.Party = function(c)
	local y = ground(c, c.at)
	local feet = V(c.at.X, y, c.at.Z)
	local toCam = dir(c, V(-0.2, 0, 1))
	actor(c, feet, feet + toCam, "Cheer")
	-- Banner behind you.
	local back = feet - toCam * 6
	local side = dir(c, V(1, 0, 0))
	for _, s in { -1, 1 } do
		part(c, V(0.6, 10, 0.6), CFrame.new(back + side * s * 9 + V(0, 5, 0)), Color3.fromRGB(240, 240, 240))
	end
	sign(c, V(18, 3.4, 0.3), CFrame.lookAt(back + V(0, 8.5, 0), back + V(0, 8.5, 0) + toCam), Color3.fromRGB(40, 110, 220), "DEEPWELL FAMILY FUN DAY!", Color3.fromRGB(255, 230, 90))
	-- Balloons that float up over the shot.
	local rng = Random.new(7)
	for i = 1, 12 do
		local start = feet + side * rng:NextNumber(-14, 14) - toCam * rng:NextNumber(-4, 8) + V(0, rng:NextNumber(1, 4), 0)
		local b = part(c, V(1.6, 2, 1.6), CFrame.new(start), BALLOONS[(i - 1) % #BALLOONS + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		local str = part(c, V(0.08, 3, 0.08), CFrame.new(start - V(0, 2.4, 0)), Color3.new(1, 1, 1))
		local rise = V(rng:NextNumber(-3, 3), rng:NextNumber(18, 30), rng:NextNumber(-3, 3))
		tween(b, c.seconds, { CFrame = CFrame.new(start + rise) }, Enum.EasingStyle.Linear)
		tween(str, c.seconds, { CFrame = CFrame.new(start + rise - V(0, 2.4, 0)) }, Enum.EasingStyle.Linear)
	end
	-- Confetti.
	local emitterPart = part(c, V(20, 1, 6), CFrame.new(feet + V(0, 14, 0)), Color3.new(1, 1, 1))
	emitterPart.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, BALLOONS[1]), ColorSequenceKeypoint.new(0.5, BALLOONS[2]), ColorSequenceKeypoint.new(1, BALLOONS[3]) })
	e.Rate = 60
	e.Lifetime = NumberRange.new(2, 3)
	e.Speed = NumberRange.new(2, 5)
	e.Acceleration = V(0, -6, 0)
	e.Size = NumberSequence.new(0.4)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Parent = emitterPart
end

-- The Deepwell rig out at sea: legs, deck, tower, a turning drill and a flare flame.
local function rig(c: Ctx): (Vector3, BasePart)
	local base = V(c.at.X, SURFACE, c.at.Z)
	local yellow, red, white = Color3.fromRGB(250, 200, 40), Color3.fromRGB(220, 60, 50), Color3.fromRGB(240, 240, 240)
	for _, x in { -9, 9 } do
		for _, z in { -9, 9 } do
			local leg = part(c, V(26, 3, 3), CFrame.new(base + V(x, 3, z)) * CFrame.Angles(0, 0, math.rad(90)), yellow, Enum.Material.Metal, Enum.PartType.Cylinder)
			leg.Name = "Leg"
		end
	end
	part(c, V(26, 2, 26), CFrame.new(base + V(0, 16, 0)), Color3.fromRGB(110, 115, 125), Enum.Material.DiamondPlate)
	for i = 0, 5 do
		part(c, V(4 - i * 0.4, 4, 4 - i * 0.4), CFrame.new(base + V(0, 19 + i * 4, 0)), if i % 2 == 0 then red else white, Enum.Material.Metal)
	end
	sign(c, V(12, 3, 0.4), CFrame.lookAt(base + V(0, 20, 13.3), base + V(0, 20, 30)), Color3.fromRGB(30, 60, 120), "DEEPWELL", Color3.fromRGB(255, 220, 80))
	local drill = part(c, V(1.4, 30, 1.4), CFrame.new(base + V(0, 2, 0)), Color3.fromRGB(70, 70, 80), Enum.Material.Metal)
	task.spawn(function()
		local a = 0
		while alive(c) do
			a += 0.25
			drill.CFrame = CFrame.new(base + V(0, 2, 0)) * CFrame.Angles(0, a, 0)
			task.wait()
		end
	end)
	-- Flare boom with a flame.
	part(c, V(14, 0.8, 0.8), CFrame.new(base + V(17, 18, 0)), yellow, Enum.Material.Metal)
	local flame = part(c, V(2.4, 3.4, 2.4), CFrame.new(base + V(24.5, 19.5, 0)), Color3.fromRGB(255, 150, 40), Enum.Material.Neon, Enum.PartType.Ball)
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 12
	fire.Parent = flame
	return base, drill
end

builders.Rig = function(c)
	rig(c)
end

builders.Quake = function(c)
	local y = ground(c, c.at)
	local feet = V(c.at.X, y, c.at.Z)
	local toCam = dir(c, V(0.8, 0, 0.6))
	actor(c, feet, feet + toCam, "Scared")
	-- Crates and a lamp tip over round you; dust puffs up.
	local rng = Random.new(3)
	for i = 1, 5 do
		local at = feet + dir(c, V(rng:NextNumber(-10, 10), 0, rng:NextNumber(-8, 4))) + V(0, 1.5, 0)
		local box = part(c, V(3, 3, 3), CFrame.new(at), Color3.fromRGB(196, 140, 80), Enum.Material.WoodPlanks)
		task.delay(0.4 + i * 0.35, function()
			if alive(c) then
				tween(box, 0.6, { CFrame = CFrame.new(at - V(0, 0.5, 0)) * CFrame.Angles(math.rad(rng:NextNumber(30, 80)), rng:NextNumber(0, 3), 0) }, Enum.EasingStyle.Bounce)
			end
		end)
	end
	local dustPart = part(c, V(24, 1, 24), CFrame.new(feet), Color3.new(1, 1, 1))
	dustPart.Transparency = 1
	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(Color3.fromRGB(200, 180, 150))
	dust.Transparency = NumberSequence.new(0.4, 1)
	dust.Size = NumberSequence.new(2, 6)
	dust.Rate = 25
	dust.Lifetime = NumberRange.new(1.5, 2.5)
	dust.Speed = NumberRange.new(2, 6)
	dust.Parent = dustPart
end

builders.Wave = function(c)
	-- A huge wave rolls in from the east (-Z) over the town.
	local fromZ, toZ = -650, -40
	local function at(z: number): CFrame
		return c.anchor * CFrame.new(0, 0, z)
	end
	local base = c.anchor.Position
	local h = 55
	local wall = part(c, V(1100, h, 60), at(fromZ) + V(0, SURFACE - base.Y + h / 2, 0), Color3.fromRGB(40, 150, 200), Enum.Material.Glass)
	wall.Transparency = 0.15
	wall.Transparency = 0.05
	local foam = part(c, V(1100, 6, 20), at(fromZ + 22) + V(0, SURFACE - base.Y + h + 1, 0), Color3.fromRGB(240, 250, 255), Enum.Material.SmoothPlastic)
	tween(wall, c.seconds, { CFrame = at(toZ) + V(0, SURFACE - base.Y + h / 2, 0) }, Enum.EasingStyle.Quad)
	tween(foam, c.seconds, { CFrame = at(toZ + 22) + V(0, SURFACE - base.Y + h + 1, 0) }, Enum.EasingStyle.Quad)
end

builders.Rise = function(c)
	local y = ground(c, c.at)
	local slab = part(c, V(260, 1, 260), CFrame.new(c.at.X, y - 8, c.at.Z), Color3.fromRGB(50, 160, 210), Enum.Material.Glass)
	slab.Transparency = 0.3
	tween(slab, c.seconds, { CFrame = CFrame.new(c.at.X, y + 12, c.at.Z) }, Enum.EasingStyle.Linear)
end

builders.Mimic = function(c)
	-- A crate bobs on the water... opens its eyes... and swims off against the current.
	local start = V(c.at.X, SURFACE + 0.6, c.at.Z)
	local box = part(c, V(3, 3, 3), CFrame.new(start), Color3.fromRGB(196, 140, 80), Enum.Material.WoodPlanks)
	local lid = part(c, V(3.2, 0.5, 3.2), CFrame.new(start + V(0, 1.6, 0)), Color3.fromRGB(170, 115, 60), Enum.Material.WoodPlanks)
	local eyes = {}
	for _, x in { -0.6, 0.6 } do
		local e = part(c, V(0.1, 0.1, 0.1), CFrame.new(start), Color3.fromRGB(255, 230, 90), Enum.Material.Neon, Enum.PartType.Ball)
		table.insert(eyes, { e, x })
	end
	local cam = workspace.CurrentCamera.CFrame.Position
	local toCam = V(cam.X - start.X, 0, cam.Z - start.Z).Unit
	task.spawn(function()
		local t0 = os.clock()
		while alive(c) do
			local t = (os.clock() - t0) / c.seconds
			local swim = math.max(0, t - 0.6) / 0.4
			local pos = start + V(0, math.sin(os.clock() * 2) * 0.3, 0) - toCam * swim * 14
			local face = CFrame.lookAt(pos, pos + toCam)
			box.CFrame = face * CFrame.Angles(0, 0, math.sin(os.clock() * 1.5) * 0.08)
			local open = math.clamp((t - 0.3) / 0.1, 0, 1)
			lid.CFrame = face * CFrame.new(0, 1.6, 1.4) * CFrame.Angles(math.rad(-25 * open), 0, 0) * CFrame.new(0, 0, -1.4)
			for _, pair in eyes do
				local e, x = pair[1], pair[2]
				e.Size = V(0.7, 0.7, 0.7) * open + V(0.05, 0.05, 0.05)
				e.CFrame = face * CFrame.new(x, 1.2, -1.55)
			end
			task.wait()
		end
	end)
end

builders.Lure = function(c)
	-- Dark water, one warm light bobbing... it turns red, and two eyes open under it.
	local at = V(c.at.X, SURFACE, c.at.Z)
	local lure = part(c, V(1.4, 1.4, 1.4), CFrame.new(at + V(0, 3, 0)), Color3.fromRGB(255, 230, 120), Enum.Material.Neon, Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Brightness = 4
	light.Color = lure.Color
	light.Parent = lure
	local stalk = part(c, V(0.3, 3, 0.3), CFrame.new(at + V(0, 1.4, 0.6)), Color3.fromRGB(30, 40, 60))
	local head = part(c, V(7, 4, 8), CFrame.new(at + V(0, -2.4, 1)), Color3.fromRGB(30, 40, 60), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	local eyes = {}
	for _, x in { -1.6, 1.6 } do
		table.insert(eyes, { part(c, V(0.1, 0.1, 0.1), CFrame.new(at), Color3.fromRGB(255, 70, 60), Enum.Material.Neon, Enum.PartType.Ball), x })
	end
	task.spawn(function()
		local t0 = os.clock()
		while alive(c) do
			local t = (os.clock() - t0) / c.seconds
			local bob = math.sin(os.clock() * 2.5) * 0.4
			local rise = math.clamp((t - 0.65) / 0.25, 0, 1)
			lure.CFrame = CFrame.new(at + V(0, 3 + bob + rise * 1.5, 0))
			stalk.CFrame = CFrame.new(at + V(0, 1.4 + bob * 0.5 + rise, 0.6))
			local hp = at + V(0, -2.4 + rise * 2.2, 1)
			local cam = workspace.CurrentCamera.CFrame.Position
			head.CFrame = CFrame.lookAt(hp, V(cam.X, hp.Y, cam.Z))
			local red = if t > 0.65 then 1 else 0
			lure.Color = Color3.fromRGB(255, 230, 120):Lerp(Color3.fromRGB(255, 60, 50), red)
			light.Color = lure.Color
			for _, pair in eyes do
				local e, x = pair[1], pair[2]
				e.Size = V(1.1, 1.1, 1.1) * rise + V(0.05, 0.05, 0.05)
				e.CFrame = head.CFrame * CFrame.new(x, 1.2, -3.2)
			end
			task.wait()
		end
	end)
end

builders.Radio = function(c)
	hideMe(c)
	local y = ground(c, c.at)
	local feet = V(c.at.X, y, c.at.Z)
	local east = dir(c, V(0, 0, -1))
	local me = actor(c, feet, feet + east, "Radio")
	if me then
		local hand = me:FindFirstChild("RightHand") :: BasePart?
		if hand then
			local radio = Instance.new("Part")
			radio.Size = V(0.7, 1.1, 0.4)
			radio.Color = Color3.fromRGB(230, 70, 50)
			radio.CanCollide = false
			radio.Massless = true
			radio.CFrame = hand.CFrame * CFrame.new(0, -0.3, 0)
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = hand, radio
			w.Parent = radio
			radio.Parent = me
		end
	end
	-- The Last City far to the east: a row of towers with a warm glow and a light beam.
	local city = c.anchor * CFrame.new(0, 0, -700)
	local rng = Random.new(11)
	for i = -6, 6 do
		local hgt = rng:NextNumber(30, 90)
		part(c, V(16, hgt, 16), city * CFrame.new(i * 20, SURFACE - c.anchor.Position.Y + hgt / 2, rng:NextNumber(-20, 20)), Color3.fromRGB(255, 210, 140), Enum.Material.Neon).Transparency = 0.35
	end
	local beam = part(c, V(6, 400, 6), city * CFrame.new(0, 200, 0), Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
	beam.Transparency = 0.6
end

builders.Wake = function(c)
	hideMe(c)
	local y = ground(c, c.at)
	local feet = V(c.at.X, y, c.at.Z)
	actor(c, feet, feet + dir(c, V(0, 0, 1)), "Wake")
end

-- Builds set `name` into `folder` (anchor = the cutscene's anchor, at = the shot's spot in world space).
function Sets.Build(name: string, folder: Folder, anchor: CFrame, at: Vector3, seconds: number)
	local b = builders[name]
	if not b then
		return
	end
	local ok, err = pcall(b, { folder = folder, anchor = anchor, at = at, seconds = seconds })
	if not ok then
		warn("[CutsceneSets]", name, err)
	end
end

return Sets
