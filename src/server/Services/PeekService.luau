--!strict
-- Easter egg: Old Gus and the cookie (brother A 2026-12-11; docs/story.md "Old Gus", Config.PEEK).
-- Every crew town gets Old Gus on a roof far off to the EAST of the water tower (Config.PEEK.HomeBearing /
-- HomeDistance), sneaking cookies from his big cookie jar. The binoculars start out pointing at the town, so you have to turn and
-- look east to find him (brother A 2026-12-11: "the npc is further away you have to look east").
-- Watch him through the water tower's binoculars (Binoculars.client, zoomed view) and keep him in the middle of the
-- lens: the client asks ("Stare"), the server checks you really are at your tower's binoculars, then plays it out
-- (brother A 2026-12-11: "he moves his head locking on to binoculars first then boom running, avoids obstacles all the
-- way to you and have running animation"):
--   Busy (eating cookies from his big jar, side-on to you: reach in, cookie up, three chomps, belly rub; see eating()) -> Notice (stops, head looks left, right) -> turns round -> Locked (head snaps up onto you) ->
--   Mad (red eyes) -> Chase (runs with Roblox's run / swim moves, a path round things, a hop when stuck; pops up in
--   front of you after ChaseMax) -> Offer (a grin, "Here's a cookie!", the scene with a Take button on your screen)
--   -> taken: Happy, poof, home. Not taken: Follow (he follows you everywhere, "Cookie? 🍪" over his head, a
--   "Take 🍪" prompt only you see, keeps FollowGap away, pops up behind you if you sail off) until you take it
--   (brother A: "if you don't take the cookie he follows you throughout the game trying to give you the cookie").
-- He never hurts anyone. Once you have the cookie, never again this game (a surprise, not a farm).
-- NPC model: workspace.Peek.<RaftName> (tag "PeekGus"; attributes RaftName, State, Target = UserId while it's yours).
-- Remotes.Peek client -> server: ("Stare", npc) | ("Take", npc); server -> client: ("Caught", npc, line, name).
-- Public: none.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local PathfindingService = game:GetService("PathfindingService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActorService = require(script.Parent:WaitForChild("ActorService"))
local FoodService = require(script.Parent:WaitForChild("FoodService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places"))

local P = Config.PEEK

local PeekService = {}

local remote: RemoteEvent
local folder: Folder
type Gus = {
	npc: Model, raftName: string, home: CFrame, busy: boolean, anims: { [string]: AnimationTrack },
	neck: Instance?, neckBase: CFrame?, offerTo: Player?, taken: boolean,
}
local gusOf: { [string]: Gus } = {} -- raft name -> his
local done: { [number]: boolean } = {} -- user ids that got their cookie this game
local lastStare: { [Player]: number } = {}

local function waterY(): number
	return Config.RAFT_DECK_Y + Config.WATER_SURFACE_OFFSET
end

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

-- Nothing in the way where his home goes (brother A 2026-12-12, on the islet with 2 palms: "he wasn't stuck just
-- spawned there it look like"): no tree trunk, wall or prop inside the box his lean-to, stash and he stand in, and not
-- on a palm islet or a tree's leaves. `ground` is the roof/floor he stands on (it may touch the box).
local TREE_WORDS = { "tree", "palm", "trunk", "leaf", "leaves", "frond", "canopy", "bush" }
local function treeish(inst: Instance): boolean
	local at: Instance? = inst
	while at and at ~= workspace do
		local name = string.lower(at.Name)
		for _, w in TREE_WORDS do
			if string.find(name, w, 1, true) then
				return true
			end
		end
		if at.Name == "ChopIslets" then
			return true
		end
		at = at.Parent
	end
	return false
end

local function clearAt(home: CFrame, ground: Instance?): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { folder, workspace.Terrain }
	if ground then
		table.insert(skip, ground)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	-- his lean-to, crate, stash and him: x -8..+2.5, z -4..+6.5 (home space), up to 7 studs high
	local box = home * CFrame.new(-2.75, 3.8, 1.25)
	for _, hit in workspace:GetPartBoundsInBox(box, Vector3.new(P.HomeClear + 10.5, 7, P.HomeClear + 10.5), params) do
		if hit.Transparency < 0.95 or hit.CanCollide then
			return false
		end
	end
	-- and nothing tree-like close around (a palm's leaves reach over the next spot)
	local near = workspace:GetPartBoundsInRadius(home.Position, P.HomeClear + 8, params)
	for _, hit in near do
		if treeish(hit) then
			return false
		end
	end
	return true
end

-- His roof: the first flat, clear roof out that way (east of the tower) that the binoculars can see; else a little
-- plank platform on the water there (a roof just under the sea line), also at a clear spot.
-- He stands side-on to the tower (+X of his home faces it): through the binoculars you see him and his jar in profile.
local function findHome(tower: BasePart, eye: Vector3, toward: Vector3): (CFrame, Instance?)
	local flat = Vector3.new(toward.X, 0, toward.Z).Unit
	local side = flat:Cross(Vector3.yAxis)
	local params = RaycastParams.new()
	local skip: { Instance } = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, name in { "Landmarks", "Rafts" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	params.FilterDescendantsInstances = skip
	params.FilterType = Enum.RaycastFilterType.Exclude
	local base = tower.Position
	local function facing(spot: Vector3): CFrame
		return CFrame.lookAt(spot, spot + side)
	end
	for _, d in P.HomeDistance do
		for _, s in { 0, 26, -26 } do
			local at = base + flat * d + side * s
			local hit = workspace:Raycast(Vector3.new(at.X, waterY() + 160, at.Z), Vector3.new(0, -200, 0), params)
			if hit and hit.Instance:IsA("BasePart") and hit.Normal.Y > 0.9 and hit.Position.Y > waterY() + 4
				and hit.Material ~= Enum.Material.Water and hit.Instance.Size.X >= 8 and hit.Instance.Size.Z >= 8
				and not treeish(hit.Instance) then
				local spot = hit.Position + Vector3.new(0, 0.1, 0)
				local view = workspace:Raycast(eye, (spot + Vector3.new(0, 3, 0)) - eye, params)
				if (not view or (view.Position - spot).Magnitude < 6) and clearAt(facing(spot), hit.Instance) then
					return facing(spot), hit.Instance
				end
			end
		end
	end
	-- no roof: a plank deck on open water, at the first of these spots with nothing in the way
	for _, d in P.HomeDistance do
		for _, s in { 0, 30, -30, 60, -60 } do
			local at = base + flat * d + side * s
			local home = facing(Vector3.new(at.X, waterY() + 1.2, at.Z))
			if clearAt(home, nil) then
				return home, nil
			end
		end
	end
	local at = base + flat * P.HomeDistance[1]
	return facing(Vector3.new(at.X, waterY() + 1.2, at.Z)), nil
end

-- His bit of roof: a tarp lean-to, a crate, and his secret stash (an open crate and a cookie jar) (on a plank deck if there's no roof).
local function buildHome(raftName: string, home: CFrame): Model
	local m = Instance.new("Model")
	m.Name = `GusHome_{raftName}`
	local wood = Color3.fromRGB(150, 105, 65)
	if math.abs(home.Position.Y - (waterY() + 1.2)) < 0.2 then
		part("Deck", Vector3.new(16, 1, 16), home * CFrame.new(0, -0.6, 0), wood, Enum.Material.WoodPlanks, m)
		for _, c in { { -7, -7 }, { 7, -7 }, { -7, 7 }, { 7, 7 } } do
			part("Post", Vector3.new(1, 8, 1), home * CFrame.new(c[1], -4.5, c[2]), wood, Enum.Material.Wood, m)
		end
	end
	local tarp = part("Tarp", Vector3.new(9, 0.2, 7), home * CFrame.new(-3.5, 3.4, 4.5) * CFrame.Angles(math.rad(-22), 0, 0), Color3.fromRGB(50, 120, 200), Enum.Material.Fabric, m)
	tarp.CanCollide = false
	for _, x in { -7.5, 0.5 } do
		part("Pole", Vector3.new(0.4, 4.6, 0.4), home * CFrame.new(x, 2.3, 1.6), wood, Enum.Material.Wood, m)
	end
	part("Crate", Vector3.new(2.4, 2.4, 2.4), home * CFrame.new(-5, 1.2, 4), Color3.fromRGB(170, 125, 75), Enum.Material.WoodPlanks, m)
	-- his cookie stash right in front of him (toward the binoculars): an open crate with a BIG cookie jar on it, sized
	-- to read through the binoculars from far off (brother A 2026-12-12: "I can't really know what he's doing")
	part("StashCrate", Vector3.new(2.6, 2.2, 2.2), home * CFrame.new(0, 1.1, -2.1), Color3.fromRGB(165, 118, 70), Enum.Material.WoodPlanks, m)
	local lid = part("StashLid", Vector3.new(2.6, 0.25, 2.2), home * CFrame.new(0, 2.6, -0.8) * CFrame.Angles(math.rad(-70), 0, 0), Color3.fromRGB(185, 135, 85), Enum.Material.WoodPlanks, m)
	lid.CanCollide = false
	local jar = part("CookieJar", Vector3.new(2.3, 2, 2), home * CFrame.new(0.3, 3.35, -2.1) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(205, 235, 245), Enum.Material.Glass, m)
	jar.Shape = Enum.PartType.Cylinder
	jar.Transparency = 0.45
	jar.CanCollide = false
	local cap = part("JarLid", Vector3.new(0.35, 2.05, 2.05), home * CFrame.new(-1.6, 2.7, -2.1) * CFrame.Angles(0, 0, math.rad(70)), Color3.fromRGB(215, 60, 55), Enum.Material.SmoothPlastic, m)
	cap.Shape = Enum.PartType.Cylinder -- the red lid lies tipped off to the side: the jar is open
	cap.CanCollide = false
	for i, y in { -0.65, -0.15, 0.35 } do -- big cookies stacked inside
		local c = part("Cookie", Vector3.new(0.3, 1.5, 1.5), jar.CFrame * CFrame.new(y, 0, 0) * CFrame.Angles(math.rad(i * 25), 0, 0), Color3.fromRGB(196, 128, 62), Enum.Material.Sand, m)
		c.Shape = Enum.PartType.Cylinder
		c.CanCollide = false
	end
	-- a little sign on the crate so it reads as HIS jar
	local sign = part("JarTag", Vector3.new(0.1, 1.2, 1.6), home * CFrame.new(1.36, 1.2, -2.1), Color3.fromRGB(250, 240, 210), Enum.Material.SmoothPlastic, m)
	sign.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Right -- +X of his home faces the tower (findHome)
	gui.LightInfluence = 0.3
	gui.Parent = sign
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "🍪"
	t.TextScaled = true
	t.Parent = gui
	m.Parent = folder
	return m
end

-- His face for the moment: "Mad" = red glowing eyes and angry brows, "Happy" = ^ ^ eyes and a big grin (handing you
-- the cookie), nil = his own face back.
local function setFace(npc: Model, mood: string?)
	local head = npc:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local face = head:FindFirstChildOfClass("Decal")
	if face then
		face.Transparency = if mood then 1 else 0
	end
	local old = head:FindFirstChild("MoodFace")
	if old then
		old:Destroy()
	end
	if not mood then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "MoodFace"
	local z = -head.Size.Z / 2 - 0.02
	local function bit(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?)
		local p = part(name, size, head.CFrame * cf, color, material, holder)
		if shape then
			p.Shape = shape
		end
		p.Anchored = false
		p.CanCollide = false
		p.Massless = true
		p.CastShadow = false
		weld(head, p)
	end
	local ink = Color3.fromRGB(25, 20, 20)
	if mood == "Happy" then
		for _, x in { -0.22, 0.22 } do -- ^ ^
			bit("Eye", Vector3.new(0.17, 0.06, 0.06), CFrame.new(x - 0.06, 0.12, z) * CFrame.Angles(0, 0, math.rad(40)), ink, Enum.Material.SmoothPlastic)
			bit("Eye", Vector3.new(0.17, 0.06, 0.06), CFrame.new(x + 0.06, 0.12, z) * CFrame.Angles(0, 0, math.rad(-40)), ink, Enum.Material.SmoothPlastic)
		end
		for i = -3, 3 do -- a wide grin: little bits along a curve
			local a = i / 3 * 1.05
			bit("Grin", Vector3.new(0.1, 0.07, 0.06), CFrame.new(math.sin(a) * 0.3, -0.3 + (1 - math.cos(a)) * 0.22, z) * CFrame.Angles(0, 0, a), ink, Enum.Material.SmoothPlastic)
		end
		holder.Parent = head
		return
	end
	local red = Color3.fromRGB(255, 30, 30)
	for _, x in { -0.22, 0.22 } do
		bit("Eye", Vector3.new(0.26, 0.26, 0.26), CFrame.new(x, 0.1, z), red, Enum.Material.Neon, Enum.PartType.Ball)
		bit("Brow", Vector3.new(0.36, 0.07, 0.06), CFrame.new(x, 0.3, z) * CFrame.Angles(0, 0, math.rad(if x < 0 then -28 else 28)), ink, Enum.Material.SmoothPlastic)
	end
	bit("Frown", Vector3.new(0.42, 0.07, 0.06), CFrame.new(0, -0.27, z), ink, Enum.Material.SmoothPlastic)
	local glow = Instance.new("PointLight")
	glow.Color = red
	glow.Range = 6
	glow.Brightness = 2
	glow.Parent = holder:FindFirstChild("Eye")
	holder.Parent = head
end

local function rootOf(m: Model?): BasePart?
	return if m then m:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function humOf(g: Gus): Humanoid?
	return g.npc:FindFirstChildOfClass("Humanoid")
end

-- ===== His body: animations and the neck =====
-- Roblox's own R15 moves (free for every game): run, swim, float in water, stand.
local MOVES: { [string]: string } = {
	Run = "rbxassetid://913376220",
	Swim = "rbxassetid://913384386",
	SwimIdle = "rbxassetid://913389285",
	Idle = "rbxassetid://507766666",
}

local function track(g: Gus, name: string, id: string, priority: Enum.AnimationPriority): AnimationTrack?
	local have = g.anims[name]
	if have then
		return have
	end
	local hum = humOf(g)
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, t = pcall(function()
		return (animator :: Animator):LoadAnimation(a)
	end)
	if ok and t then
		t.Looped = true
		t.Priority = priority
		g.anims[name] = t
		return t
	end
	return nil
end

-- One movement loop at a time (nil = none); speed scales the run so his feet match the ground.
local function pose(g: Gus, name: string?, speed: number?)
	for n, t in g.anims do
		if n ~= name and n ~= "Hammer" and t.IsPlaying then
			t:Stop(0.2)
		end
	end
	if name then
		local t = track(g, name, MOVES[name], Enum.AnimationPriority.Movement)
		if t then
			if not t.IsPlaying then
				t:Play(0.15)
			end
			if speed then
				t:AdjustSpeed(speed)
			end
		end
	end
end

-- The pose that fits how he is moving right now.
local function movePose(g: Gus)
	local hum = humOf(g)
	local root = rootOf(g.npc)
	if not hum or not root then
		return
	end
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if hum:GetState() == Enum.HumanoidStateType.Swimming then
		pose(g, if speed > 1.5 then "Swim" else "SwimIdle")
	elseif speed > 1.5 then
		pose(g, "Run", math.clamp(speed / 16, 0.8, 1.7))
	else
		pose(g, "Idle")
	end
end

-- His hands busy in the crate (the craft move: hunched over, both hands working). Keyed "Hammer" so pose() leaves it.
local function hammering(g: Gus, on: boolean)
	local t = track(g, "Hammer", Config.ACTION_ANIMS.Craft, Enum.AnimationPriority.Action)
	if t then
		if on then
			t:Play(0.2)
		else
			t:Stop(0.15)
		end
	end
end

-- His neck: an R15 Motor6D (C0), or with the newer avatar joints the torso's NeckRigAttachment.
local function findNeck(npc: Model): (Instance?, CFrame?)
	local head = npc:FindFirstChild("Head")
	local m = head and head:FindFirstChild("Neck")
	if m and m:IsA("Motor6D") then
		return m, m.C0
	end
	local torso = npc:FindFirstChild("UpperTorso")
	local att = torso and torso:FindFirstChild("NeckRigAttachment")
	if att and att:IsA("Attachment") then
		return att, att.CFrame
	end
	return nil, nil
end

-- Turn his head to look at a point (nil = straight ahead) over `seconds`.
local function lookAt(g: Gus, at: Vector3?, seconds: number, style: Enum.EasingStyle?)
	local joint, base = g.neck, g.neckBase
	if not joint or not base then
		return
	end
	local goal = base
	local torso = g.npc:FindFirstChild("UpperTorso") :: BasePart?
	if at and torso then
		local rel = torso.CFrame:PointToObjectSpace(at)
		local yaw = math.clamp(math.atan2(-rel.X, -rel.Z), -1.2, 1.2)
		local pitch = math.clamp(math.atan2(rel.Y, Vector2.new(rel.X, rel.Z).Magnitude), -0.6, 0.6)
		goal = base * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	end
	local prop = if joint:IsA("Motor6D") then "C0" else "CFrame"
	TweenService:Create(joint, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { [prop] = goal }):Play()
end

-- "🍪?" over his head and the Take prompt, while he holds out the cookie.
local function offering(g: Gus, on: boolean)
	local bubble = g.npc:FindFirstChild("CookieBubble", true) :: BillboardGui?
	if bubble then
		bubble.Enabled = on
	end
	local prompt = g.npc:FindFirstChild("TakePrompt", true) :: ProximityPrompt?
	if prompt then
		prompt.Enabled = on
	end
end

local function puff(at: CFrame)
	local p = part("Puff", Vector3.new(1, 1, 1), at, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, workspace)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(2.2, 4)
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Parent = p
	e:Emit(24)
	Debris:AddItem(p, 2)
end

local function goHome(g: Gus)
	local root = rootOf(g.npc)
	if not root then
		return
	end
	puff(root.CFrame) -- a puff where he stood, then he's back on his roof
	setFace(g.npc, nil)
	offering(g, false)
	pose(g, nil)
	lookAt(g, nil, 0.01)
	local hum = humOf(g)
	if hum then
		hum:MoveTo(root.Position)
	end
	root.Anchored = true
	g.npc:PivotTo(g.home * CFrame.new(0, 3, 0))
	g.npc:SetAttribute("State", "Busy")
	g.npc:SetAttribute("Target", nil)
	g.offerTo = nil
	g.taken = false
	g.busy = false -- his cookie loop (eating) picks up again by itself
end

local function alive(player: Player): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return player.Parent == Players and hum ~= nil and hum.Health > 0 and player:GetAttribute("InLobby") ~= true
		and player:GetAttribute("Downed") == nil
end

-- ===== Getting to you: a path around things, a hop when stuck =====
-- Runs until `arrive` and he is within `stopAt` of you ("reached"), you are gone ("lost"), `keepGoing` says stop
-- ("stopped") or maxTime passes ("timeout"). Without `arrive` he just stays near you (following).
-- Where he lands after a hop or a pop-up (a/fixes-7: the new shoals and slopes): on top of whatever is there (a roof,
-- the sea floor of a dry spot, the sea itself), never inside a wall or hanging in the air.
local function landAt(npc: Model, at: Vector3, face: Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { npc }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = false -- the sea's top counts as where he lands (then he swims)
	local top = math.max(at.Y, waterY()) + 12
	local hit = workspace:Raycast(Vector3.new(at.X, top, at.Z), Vector3.new(0, -40, 0), params)
	local y = if hit then hit.Position.Y + 3 else waterY() + 2
	npc:PivotTo(CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(face.X, y, face.Z)))
	local root = rootOf(npc)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function travel(g: Gus, player: Player, speed: number, stopAt: number, arrive: boolean, maxTime: number?,
	keepGoing: () -> boolean, teleportFar: number?): string
	local npc = g.npc
	local root = rootOf(npc) :: BasePart
	local hum = humOf(g) :: Humanoid
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	hum.WalkSpeed = speed
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
		AgentCanClimb = true,
		WaypointSpacing = 6,
		Costs = { Water = 2 },
	})
	local wps: { PathWaypoint }? = nil
	local wi = 0
	local lastGoal = Vector3.new(math.huge, 0, 0)
	local lastPathAt = 0
	local started = os.clock()
	local lastCheck, lastPos = os.clock(), root.Position
	while true do
		task.wait(0.12)
		if not keepGoing() then
			return "stopped"
		end
		if not alive(player) or not npc.Parent then
			return "lost"
		end
		local you = rootOf(player.Character)
		if not you then
			return "lost"
		end
		movePose(g)
		local goal = you.Position
		local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
		local dist = flat.Magnitude
		local now = os.clock()
		if dist <= stopAt then
			if arrive then
				return "reached"
			end
			hum:MoveTo(root.Position) -- close enough: stand and face you
			root.CFrame = CFrame.lookAt(root.Position, Vector3.new(goal.X, root.Position.Y, goal.Z))
			wps = nil
			lastCheck, lastPos = now, root.Position
			continue
		end
		if maxTime and now - started > maxTime then
			return "timeout"
		end
		if teleportFar and dist > teleportFar then -- you sailed off: he pops up behind you
			local back = you.Position - you.CFrame.LookVector * (stopAt + 2)
			puff(root.CFrame)
			landAt(npc, back, goal)
			puff(rootOf(npc) and (rootOf(npc) :: BasePart).CFrame or CFrame.new(back))
			wps = nil
			lastCheck, lastPos = now, root.Position
			continue
		end
		-- a fresh path when you moved, every couple of seconds, or when the last one ran out
		if not wps or (goal - lastGoal).Magnitude > 8 or now - lastPathAt > 2 then
			lastGoal, lastPathAt = goal, now
			local ok = pcall(function()
				path:ComputeAsync(root.Position, goal)
			end)
			if ok and path.Status == Enum.PathStatus.Success then
				wps = path:GetWaypoints()
				wi = 2
			else
				wps = nil -- open water or no way round: straight at you
			end
		end
		local list = wps
		if list and list[wi] then
			local wp = list[wi]
			if Vector3.new(wp.Position.X - root.Position.X, 0, wp.Position.Z - root.Position.Z).Magnitude < 3.5 then
				wi += 1
				wp = list[wi]
			end
			if wp then
				if wp.Action == Enum.PathWaypointAction.Jump then
					hum.Jump = true
				end
				hum:MoveTo(wp.Position)
			else
				hum:MoveTo(goal)
			end
		else
			hum:MoveTo(goal)
		end
		-- stuck on something: a big hop toward you, then a new path
		if now - lastCheck > 1.5 then
			if (root.Position - lastPos).Magnitude < 2 then
				local step = math.min(24, dist - stopAt)
				local to = root.Position + flat.Unit * step
				landAt(npc, to, goal)
				wps = nil
			end
			lastCheck, lastPos = now, root.Position
		end
	end
end

-- You took it (the scene's button or his prompt): into your hand, then he goes home. Hand full: he keeps offering.
local function onTake(g: Gus, player: Player)
	if g.offerTo ~= player or g.taken then
		return
	end
	if FoodService.ToHand(player, "Cookie", P.Hunger) then
		g.taken = true
		done[player.UserId] = true
	end
end

-- ===== The whole bit, from "he noticed" to "back home" =====
local function play(g: Gus, player: Player)
	g.busy = true
	local npc = g.npc
	local root = rootOf(npc) :: BasePart
	local hum = humOf(g) :: Humanoid
	local function youAt(): Vector3?
		local c = player.Character
		local h = c and c:FindFirstChild("Head") :: BasePart?
		return h and h.Position
	end
	-- 1. Notice: the hammer stops; his head looks left, then right...
	hammering(g, false)
	npc:SetAttribute("State", "Notice")
	npc:SetAttribute("Target", player.UserId)
	task.wait(0.5)
	local torso = npc:FindFirstChild("UpperTorso") :: BasePart?
	if torso then
		lookAt(g, torso.Position + torso.CFrame.RightVector * -10 + torso.CFrame.LookVector * 6, 0.5)
		task.wait(0.8)
		lookAt(g, torso.Position + torso.CFrame.RightVector * 10 + torso.CFrame.LookVector * 6, 0.6)
		task.wait(0.9)
	end
	-- 2. ...he turns round, slowly, to face your tower...
	local at = youAt()
	if not at then
		goHome(g)
		return
	end
	lookAt(g, nil, 0.3)
	TweenService:Create(root, TweenInfo.new(0.9, Enum.EasingStyle.Sine), {
		CFrame = CFrame.lookAt(root.Position, Vector3.new(at.X, root.Position.Y, at.Z)),
	}):Play()
	task.wait(1)
	-- 3. ...and his head snaps up onto the binoculars. Locked on. Red eyes.
	at = youAt()
	if not at then
		goHome(g)
		return
	end
	lookAt(g, at, 0.18, Enum.EasingStyle.Back)
	npc:SetAttribute("State", "Locked")
	task.wait(0.45)
	setFace(npc, "Mad")
	npc:SetAttribute("State", "Mad")
	task.wait(P.LockSeconds)
	-- 4. BOOM: he runs. Around things, through the water, faster than you.
	lookAt(g, nil, 0.1)
	npc:SetAttribute("State", "Chase")
	local result = travel(g, player, P.ChaseSpeed, P.CatchRange, true, P.ChaseMax, function()
		return true
	end, nil)
	local you = rootOf(player.Character)
	if result == "lost" or not you then
		goHome(g)
		return
	end
	-- 5. Caught (or time up: he pops up right in front of you). A grin, the cookie held out.
	hum:MoveTo(root.Position)
	root.Anchored = true
	pose(g, "Idle")
	-- a spot 5 studs from you with floor under it (in front if it can be), so he never stands on air
	local fwd = Vector3.new(you.CFrame.LookVector.X, 0, you.CFrame.LookVector.Z).Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { npc, player.Character :: Instance }
	local spot = you.Position + fwd * 5
	for _, turn in { 0, 60, -60, 120, -120, 180 } do
		local dir = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(fwd)
		local try = you.Position + dir * 5
		local hit = workspace:Raycast(try + Vector3.new(0, 2, 0), Vector3.new(0, -7, 0), params)
		if hit then
			spot = Vector3.new(try.X, hit.Position.Y + (you.Position.Y - (you.Position.Y - 3)), try.Z)
			break
		end
	end
	npc:PivotTo(CFrame.lookAt(spot, Vector3.new(you.Position.X, spot.Y, you.Position.Z)))
	setFace(npc, "Happy")
	npc:SetAttribute("State", "Offer")
	g.offerTo = player
	g.taken = false
	offering(g, true)
	remote:FireClient(player, "Caught", npc, P.Line, P.Name)
	local t0 = os.clock()
	while not g.taken and os.clock() - t0 < P.OfferSeconds and alive(player) do
		task.wait(0.2)
	end
	-- 6. Not taken? He follows you with it, wherever you go, until you take it.
	if not g.taken and alive(player) then
		npc:SetAttribute("State", "Follow")
		travel(g, player, P.FollowSpeed, P.FollowGap, false, nil, function()
			return not g.taken
		end, P.FollowTeleport)
	end
	if g.taken then
		offering(g, false)
		npc:SetAttribute("State", "Happy")
		root.Anchored = true
		pose(g, "Idle")
		task.wait(1.6)
	end
	goHome(g)
end

-- What he's up to (brother A 2026-12-12: "whatever the animation you're doing needs to look understandable. Right now,
-- I can't really know what he's doing except looking around and ducking down"). One clear thing, big enough to read
-- through the binoculars: he is sneaking cookies from his big jar. A quick glance over his shoulder, he reaches into
-- the jar, a BIG cookie comes out in his hand, up to his mouth, three big chomps (crumbs fly, the cookie gets smaller,
-- a 😋 bubble), a happy belly rub, then the next one. He stands side-on to the tower, so you see it all in profile.
-- The punchline when he catches you watching: he hands you one of them. Stops the moment he notices you (g.busy).
local function findJoint(npc: Model, limb: string, motor: string, parentPart: string, att: string): (Instance?, CFrame?)
	local l = npc:FindFirstChild(limb)
	local m = l and l:FindFirstChild(motor)
	if m and m:IsA("Motor6D") then
		return m, m.C0
	end
	local p = npc:FindFirstChild(parentPart)
	local a = p and p:FindFirstChild(att)
	if a and a:IsA("Attachment") then
		return a, a.CFrame
	end
	return nil, nil
end

local function bend(joint: Instance?, base: CFrame?, cf: CFrame, seconds: number)
	if not joint or not base then
		return
	end
	local prop = if joint:IsA("Motor6D") then "C0" else "CFrame"
	TweenService:Create(joint, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { [prop] = base * cf }):Play()
end

local function eating(g: Gus)
	local npc = g.npc
	local root = rootOf(npc)
	local hand = npc:FindFirstChild("RightHand") :: BasePart?
	local head = npc:FindFirstChild("Head") :: BasePart?
	if not root then
		return
	end
	local stand = root.CFrame
	local shoulder, shoulderBase = findJoint(npc, "RightUpperArm", "RightShoulder", "UpperTorso", "RightShoulderRigAttachment")
	local elbow, elbowBase = findJoint(npc, "RightLowerArm", "RightElbow", "RightUpperArm", "RightElbowRigAttachment")
	-- the cookie in his hand (hidden until he takes one out)
	local COOKIE = Vector3.new(0.35, 1.7, 1.7)
	local cookie: Part? = nil
	local crumbs: ParticleEmitter? = nil
	if hand then
		local c = part("HandCookie", COOKIE, hand.CFrame * CFrame.new(0, -0.55, -0.35), Color3.fromRGB(196, 128, 62), Enum.Material.Sand, npc)
		c.Shape = Enum.PartType.Cylinder
		c.Anchored = false
		c.CanCollide = false
		c.CanQuery = false
		c.Massless = true
		c.Transparency = 1
		weld(hand, c)
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(Color3.fromRGB(150, 92, 42))
		e.Size = NumberSequence.new(0.25, 0.1)
		e.Lifetime = NumberRange.new(0.5, 0.8)
		e.Speed = NumberRange.new(3, 6)
		e.SpreadAngle = Vector2.new(60, 60)
		e.Acceleration = Vector3.new(0, -25, 0)
		e.Rate = 0
		e.Parent = c
		cookie, crumbs = c, e
	end
	local munch: Sound? = nil
	local bubble: BillboardGui? = nil
	if head then
		local eat = (Config.AUDIO_SFX :: any).Eat
		local snd = Instance.new("Sound")
		snd.Name = "Munch"
		snd.SoundId = if type(eat) == "table" then eat.Id else ""
		snd.Volume = 0.8
		snd.RollOffMaxDistance = 60
		snd.Parent = head
		munch = snd
		local b = Instance.new("BillboardGui")
		b.Name = "YumBubble"
		b.Size = UDim2.fromScale(4, 2.4) -- studs: grows with the binocular zoom, reads from far off
		b.StudsOffset = Vector3.new(0, 3.6, 0)
		b.MaxDistance = 700
		b.LightInfluence = 0
		b.Enabled = false
		b.Parent = head
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundColor3 = Color3.new(1, 1, 1)
		l.Text = "😋🍪"
		l.TextScaled = true
		l.Parent = b
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.45, 0)
		corner.Parent = l
		bubble = b
	end
	local happy = false
	local function still(): boolean
		return npc.Parent ~= nil and not g.busy and npc:GetAttribute("State") == "Busy"
	end
	local function hold(seconds: number): boolean -- wait, but give up at once if he's no longer at it
		local t = 0
		while t < seconds do
			if not still() then
				return false
			end
			t += task.wait(0.1)
		end
		return still()
	end
	local function arm(sh: CFrame, el: CFrame, seconds: number)
		bend(shoulder, shoulderBase, sh, seconds)
		bend(elbow, elbowBase, el, seconds)
	end
	local function putAway() -- straight back to standing: no cookie, arms down
		arm(CFrame.identity, CFrame.identity, 0.1)
		if cookie then
			cookie.Transparency = 1
			cookie.Size = COOKIE
		end
		if bubble then
			bubble.Enabled = false
		end
		if happy then
			happy = false
			setFace(npc, nil)
		end
	end
	local REACH = CFrame.Angles(math.rad(75), 0, 0) -- arm out and down into the jar in front of him
	local MOUTH = CFrame.Angles(0, math.rad(25), 0) * CFrame.Angles(math.rad(105), 0, 0) -- hand up in front of his face
	local BELLY = CFrame.Angles(0, math.rad(45), 0) * CFrame.Angles(math.rad(30), 0, 0)
	task.spawn(function()
		while npc.Parent do
			if not still() then
				putAway()
				root.CFrame = stand -- caught: stand straight up for the turn round
				repeat
					task.wait(0.3)
				until not npc.Parent or still()
				if not npc.Parent then
					return
				end
				stand = root.CFrame
			end
			local torso = npc:FindFirstChild("UpperTorso") :: BasePart?
			-- a quick, sneaky look over his shoulder (away from you): is anyone watching?
			local ok = hold(1.2 + math.random())
			if ok and torso then
				lookAt(g, torso.Position - torso.CFrame.RightVector * 10 - torso.CFrame.LookVector * 3, 0.3)
				ok = hold(0.8)
				lookAt(g, nil, 0.25)
			end
			-- reach into the jar...
			if ok then
				TweenService:Create(root, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CFrame = stand * CFrame.Angles(math.rad(-14), 0, 0) }):Play()
				arm(REACH, CFrame.Angles(math.rad(15), 0, 0), 0.35)
				ok = hold(0.7)
			end
			-- ...a big cookie comes out, up to his mouth...
			if ok then
				if cookie then
					cookie.Size = COOKIE
					cookie.Transparency = 0
				end
				TweenService:Create(root, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CFrame = stand }):Play()
				arm(MOUTH, CFrame.Angles(math.rad(80), 0, 0), 0.4)
				ok = hold(0.5)
			end
			-- ...three big chomps
			for bite = 1, 3 do
				if not ok then
					break
				end
				if bubble then
					bubble.Enabled = true
				end
				bend(g.neck, g.neckBase, CFrame.Angles(math.rad(-18), 0, 0), 0.12)
				task.wait(0.12)
				bend(g.neck, g.neckBase, CFrame.Angles(math.rad(8), 0, 0), 0.18)
				if crumbs then
					crumbs:Emit(10)
				end
				if munch then
					munch:Play()
				end
				if cookie then
					cookie.Size = COOKIE * Vector3.new(1, 1 - bite * 0.27, 1 - bite * 0.27)
					if bite == 3 then
						cookie.Transparency = 1
					end
				end
				ok = hold(0.45)
			end
			lookAt(g, nil, 0.2)
			-- yum: a happy belly rub
			if ok then
				if bubble then
					bubble.Enabled = false
				end
				happy = true
				setFace(npc, "Happy")
				for _ = 1, 2 do
					arm(BELLY, CFrame.Angles(math.rad(80), 0, 0), 0.25)
					ok = hold(0.3)
					if not ok then
						break
					end
					arm(BELLY * CFrame.Angles(0, math.rad(-15), 0), CFrame.Angles(math.rad(70), 0, 0), 0.25)
					ok = hold(0.3)
					if not ok then
						break
					end
				end
			end
			if ok then
				arm(CFrame.identity, CFrame.identity, 0.35)
				happy = false
				setFace(npc, nil)
				hold(0.8 + math.random())
			end
		end
	end)
end

local function makeGus(raftName: string, tower: BasePart, toward: Vector3)
	if gusOf[raftName] then
		return
	end
	local home, ground = findHome(tower, tower.Position + Vector3.new(0, 0.6, 0), toward)
	local npc = ActorService.Get(P.Name)
	if not npc then
		return
	end
	buildHome(raftName, home)
	npc.Name = raftName
	npc:SetAttribute("RaftName", raftName)
	npc:SetAttribute("State", "Busy")
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = P.Name
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		hum.NameDisplayDistance = 40
		hum.BreakJointsOnDeath = false
		hum.MaxHealth = math.huge
		hum.Health = math.huge
	end
	local root = rootOf(npc)
	if root then
		root.Anchored = true
	end
	-- what he says while he follows you, and his Take prompt (PeekScene's client shows it only to you)
	local head = npc:FindFirstChild("Head") :: BasePart?
	if head then
		local bubble = Instance.new("BillboardGui")
		bubble.Name = "CookieBubble"
		bubble.Size = UDim2.fromOffset(130, 52)
		bubble.StudsOffset = Vector3.new(0, 3.2, 0)
		bubble.MaxDistance = 120
		bubble.LightInfluence = 0
		bubble.Enabled = false
		bubble.Parent = head
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundColor3 = Color3.new(1, 1, 1)
		l.BackgroundTransparency = 0
		l.Text = "Cookie? 🍪"
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = Color3.fromRGB(60, 40, 30)
		l.Parent = bubble
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.4, 0)
		c.Parent = l
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.15, 0)
		pad.PaddingBottom = UDim.new(0.15, 0)
		pad.Parent = l
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TakePrompt"
	prompt.ActionText = "Take 🍪"
	prompt.ObjectText = P.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = root or npc
	npc:PivotTo(home * CFrame.new(0, 3, 0))
	CollectionService:AddTag(npc, "PeekGus")
	npc.Parent = folder
	local neck, neckBase = findNeck(npc)
	local g: Gus = {
		npc = npc, raftName = raftName, home = home, busy = false, anims = {}, neck = neck, neckBase = neckBase,
		offerTo = nil, taken = false,
	}
	gusOf[raftName] = g
	prompt.Triggered:Connect(function(player)
		onTake(g, player)
	end)
	eating(g)
	-- The palm islets and other props may be built a little after him: look again once; if something now stands in
	-- his spot, he and his home move to a clear one (between bites, never while he's after you).
	task.delay(P.RecheckSeconds, function()
		if gusOf[raftName] ~= g or not tower.Parent or clearAt(g.home, ground) then
			return
		end
		while g.busy and npc.Parent do
			task.wait(2)
		end
		if not npc.Parent then
			return
		end
		local newHome = findHome(tower, tower.Position + Vector3.new(0, 0.6, 0), toward)
		local old = folder:FindFirstChild(`GusHome_{raftName}`)
		if old then
			old:Destroy()
		end
		buildHome(raftName, newHome)
		g.home = newHome
		npc:SetAttribute("State", "Moving") -- his loop stands him up straight first
		task.wait(0.4)
		npc:PivotTo(newHome * CFrame.new(0, 3, 0))
		npc:SetAttribute("State", "Busy")
	end)
end

-- A crew town's landmarks were built (ExploreService): find its water tower's binoculars, put Gus out that way.
local function onLandmarks(m: Instance)
	task.spawn(function()
		local raftName = m:GetAttribute("RaftName")
		local tower = m:WaitForChild("WaterTower", 10)
		local bino = tower and tower:FindFirstChild("Binoculars", true) :: BasePart?
		local stand = tower and tower:FindFirstChild("BinocularStand", true) :: BasePart?
		if typeof(raftName) ~= "string" or not bino or not stand then
			return
		end
		makeGus(raftName, bino, Places.Offset(P.HomeBearing, 1)) -- east of the tower, not where the binoculars point
	end)
end

local function gusFor(player: Player, npc: any): Gus?
	if typeof(npc) ~= "Instance" or not npc:IsA("Model") or not CollectionService:HasTag(npc, "PeekGus") then
		return nil
	end
	for _, g in gusOf do
		if g.npc == npc then
			return g
		end
	end
	return nil
end

local function onStare(player: Player, npc: any)
	local now = os.clock()
	if now - (lastStare[player] or 0) < 1 then
		return
	end
	lastStare[player] = now
	if done[player.UserId] then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local g = gusFor(player, npc)
	if not g or not raft or g.raftName ~= raft.Name or g.busy or not alive(player) then
		return
	end
	-- you really are up at your own tower's binoculars
	local marks = workspace:FindFirstChild("Landmarks")
	local mine: Instance? = nil
	if marks then
		for _, m in marks:GetChildren() do
			if m:GetAttribute("RaftName") == g.raftName then
				mine = m
			end
		end
	end
	local bino = mine and mine:FindFirstChild("Binoculars", true) :: BasePart?
	local you = rootOf(player.Character)
	if not bino or not you or (you.Position - bino.Position).Magnitude > 14 then
		return
	end
	task.spawn(play, g, player)
end

function PeekService.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = Instance.new("RemoteEvent")
	remote.Name = "Peek"
	remote.Parent = remotes
	folder = Instance.new("Folder")
	folder.Name = "Peek"
	folder.Parent = workspace
end

function PeekService.Start()
	remote.OnServerEvent:Connect(function(player: Player, action: any, npc: any)
		if action == "Stare" then
			onStare(player, npc)
		elseif action == "Take" then
			local g = gusFor(player, npc)
			local you = rootOf(player.Character)
			local root = g and rootOf(g.npc)
			if g and you and root and (you.Position - root.Position).Magnitude < 25 then
				onTake(g, player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastStare[player] = nil
	end)
	task.spawn(function()
		local marks = workspace:WaitForChild("Landmarks")
		marks.ChildAdded:Connect(onLandmarks)
		for _, m in marks:GetChildren() do
			onLandmarks(m)
		end
	end)
	-- a crew's town went away (everyone left): his home and him go too
	task.spawn(function()
		while true do
			task.wait(5)
			for name, g in gusOf do
				local marks = workspace:FindFirstChild("Landmarks")
				local still = false
				if marks then
					for _, m in marks:GetChildren() do
						if m:GetAttribute("RaftName") == name then
							still = true
						end
					end
				end
				if not still and not g.busy then
					g.npc:Destroy()
					local home = folder:FindFirstChild(`GusHome_{name}`)
					if home then
						home:Destroy()
					end
					gusOf[name] = nil
				end
			end
		end
	end)
end

return PeekService
