--!strict
-- Easter egg: Old Gus and the cookie (brother A 2026-12-11; docs/story.md "Old Gus", Config.PEEK).
-- Every crew town gets Old Gus on a roof between the water tower and the town middle, nailing down a loose board.
-- Watch him through the water tower's binoculars (Binoculars.client, zoomed view) and keep him in the middle of the
-- lens: the client asks ("Stare"), the server checks you really are at your tower's binoculars, then plays it out:
--   Busy -> Notice (stops, looks around) -> Mad (turns to you: red eyes, mad brows) -> Chase (runs, swims, never
--   gives up; hops ahead if stuck; pops up behind you after ChaseMax) -> Caught (a little scene on your screen, a
--   smile, "Here's a cookie!", a 🍪 into your hand) -> poof, back home, hammering again.
-- He never hurts anyone. Once per player per game (a surprise, not a farm).
-- NPC model: workspace.Peek.<RaftName> (tag "PeekGus"; attributes RaftName, State, Target = UserId while chasing).
-- Remotes.Peek client -> server: ("Stare", npc) | server -> client: ("Caught", npc, line, name).
-- Public: none.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ActorService = require(script.Parent:WaitForChild("ActorService"))
local FoodService = require(script.Parent:WaitForChild("FoodService"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local P = Config.PEEK

local PeekService = {}

local remote: RemoteEvent
local folder: Folder
type Gus = { npc: Model, raftName: string, home: CFrame, busy: boolean, hammer: AnimationTrack? }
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

-- His roof: the first flat roof between the tower and the town middle that the binoculars can see; else a little
-- plank platform on the water there (a roof just under the sea line).
local function findHome(tower: BasePart, eye: Vector3, toward: Vector3): CFrame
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
	for _, d in P.HomeDistance do
		for _, s in { 0, 26, -26 } do
			local at = base + flat * d + side * s
			local hit = workspace:Raycast(Vector3.new(at.X, waterY() + 160, at.Z), Vector3.new(0, -200, 0), params)
			if hit and hit.Instance:IsA("BasePart") and hit.Normal.Y > 0.9 and hit.Position.Y > waterY() + 4
				and hit.Material ~= Enum.Material.Water and hit.Instance.Size.X >= 8 and hit.Instance.Size.Z >= 8 then
				local spot = hit.Position + Vector3.new(0, 0.1, 0)
				local view = workspace:Raycast(eye, (spot + Vector3.new(0, 3, 0)) - eye, params)
				if not view or (view.Position - spot).Magnitude < 6 then
					return CFrame.lookAt(spot, spot - flat) -- he faces away from the tower (back to you at first)
				end
			end
		end
	end
	local at = base + flat * P.HomeDistance[1]
	return CFrame.lookAt(Vector3.new(at.X, waterY() + 1.2, at.Z), Vector3.new(at.X, waterY() + 1.2, at.Z) - flat)
end

-- His bit of roof: a tarp lean-to, a crate, and the board he keeps nailing down (on a plank deck if there's no roof).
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
	part("Board", Vector3.new(5, 0.4, 1.2), home * CFrame.new(0, 0.2, -2.2), Color3.fromRGB(190, 145, 95), Enum.Material.WoodPlanks, m)
	m.Parent = folder
	return m
end

-- A hammer in his right hand.
local function giveHammer(npc: Model)
	local hand = npc:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return
	end
	local handle = part("HammerHandle", Vector3.new(0.18, 1.2, 0.18), hand.CFrame * CFrame.new(0, -0.5, -0.1), Color3.fromRGB(120, 80, 45), Enum.Material.Wood, npc)
	local head = part("HammerHead", Vector3.new(0.5, 0.25, 0.25), handle.CFrame * CFrame.new(0, -0.55, 0), Color3.fromRGB(90, 95, 105), Enum.Material.Metal, npc)
	for _, p in { handle, head } do
		p.Anchored = false
		p.CanCollide = false
		p.Massless = true
	end
	weld(hand, handle)
	weld(handle, head)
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

local function startHammering(g: Gus)
	local hum = g.npc:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	if not g.hammer then
		local a = Instance.new("Animation")
		a.AnimationId = Config.ACTION_ANIMS.Hammer
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(a)
		end)
		if ok and track then
			track.Looped = true
			g.hammer = track
		end
	end
	if g.hammer then
		g.hammer:Play(0.2)
	end
end

local function goHome(g: Gus)
	local root = rootOf(g.npc)
	if not root then
		return
	end
	-- a puff where he stood, then he's back on his roof
	local puff = part("Puff", Vector3.new(1, 1, 1), root.CFrame, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, workspace)
	puff.Transparency = 1
	puff.CanCollide = false
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(2.2, 4)
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Parent = puff
	e:Emit(24)
	game:GetService("Debris"):AddItem(puff, 2)
	setFace(g.npc, nil)
	local hum = g.npc:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:MoveTo(root.Position)
	end
	root.Anchored = true
	g.npc:PivotTo(g.home * CFrame.new(0, 3, 0))
	g.npc:SetAttribute("State", "Busy")
	g.npc:SetAttribute("Target", nil)
	g.busy = false
	startHammering(g)
end

local function alive(player: Player): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return player.Parent == Players and hum ~= nil and hum.Health > 0 and player:GetAttribute("InLobby") ~= true
		and player:GetAttribute("Downed") == nil
end

-- The whole bit, from "he noticed" to "back home".
local function play(g: Gus, player: Player)
	g.busy = true
	local npc = g.npc
	local root = rootOf(npc) :: BasePart
	local hum = npc:FindFirstChildOfClass("Humanoid") :: Humanoid
	if g.hammer then
		g.hammer:Stop(0.2)
	end
	-- Notice: he stops and looks around (left, right), then turns to you.
	npc:SetAttribute("State", "Notice")
	local at = root.CFrame
	for _, yaw in { 55, -55, 0 } do
		local t = TweenService:Create(root, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { CFrame = at * CFrame.Angles(0, math.rad(yaw), 0) })
		t:Play()
		task.wait(0.75)
	end
	local you = rootOf(player.Character)
	if not you then
		goHome(g)
		return
	end
	local flatYou = Vector3.new(you.Position.X, root.Position.Y, you.Position.Z)
	TweenService:Create(root, TweenInfo.new(0.5, Enum.EasingStyle.Back), { CFrame = CFrame.lookAt(root.Position, flatYou) }):Play()
	task.wait(1)
	-- Mad: red eyes, locked on.
	setFace(npc, "Mad")
	npc:SetAttribute("State", "Mad")
	npc:SetAttribute("Target", player.UserId)
	task.wait(1.3)
	-- Chase: runs (and swims) at you, faster than you; hops ahead when stuck; pops up behind you at the end.
	npc:SetAttribute("State", "Chase")
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	hum.WalkSpeed = P.ChaseSpeed
	local started = os.clock()
	local lastCheck, lastDist = os.clock(), math.huge
	while true do
		task.wait(0.2)
		if not alive(player) or not npc.Parent then
			goHome(g)
			return
		end
		you = rootOf(player.Character)
		if not you then
			goHome(g)
			return
		end
		local d = Vector3.new(you.Position.X - root.Position.X, 0, you.Position.Z - root.Position.Z)
		local dist = d.Magnitude
		if dist <= P.CatchRange then
			break
		end
		if os.clock() - started > P.ChaseMax then
			npc:PivotTo(CFrame.lookAt(you.Position - you.CFrame.LookVector * 6, you.Position))
			break
		end
		hum:MoveTo(you.Position)
		if os.clock() - lastCheck > 2 then
			if lastDist - dist < 3 then -- stuck on something: a big hop toward you
				local step = math.min(24, dist - P.CatchRange)
				local to = root.Position + d.Unit * step
				npc:PivotTo(CFrame.lookAt(Vector3.new(to.X, math.max(to.Y, waterY() + 2) + 2, to.Z), Vector3.new(you.Position.X, to.Y, you.Position.Z)))
			end
			lastCheck, lastDist = os.clock(), dist
		end
	end
	-- Caught: he stands in front of you, smiles, the scene plays on your screen, the cookie goes in your hand.
	you = rootOf(player.Character)
	if not you then
		goHome(g)
		return
	end
	hum:MoveTo(root.Position)
	root.Anchored = true
	local front = you.Position + Vector3.new(you.CFrame.LookVector.X, 0, you.CFrame.LookVector.Z).Unit * 5
	npc:PivotTo(CFrame.lookAt(Vector3.new(front.X, you.Position.Y, front.Z), Vector3.new(you.Position.X, you.Position.Y, you.Position.Z)))
	setFace(npc, "Happy")
	npc:SetAttribute("State", "Happy")
	done[player.UserId] = true
	remote:FireClient(player, "Caught", npc, P.Line, P.Name)
	task.wait(3)
	if player.Parent == Players then
		FoodService.ToHand(player, "Cookie", P.Hunger)
	end
	task.wait(2.2)
	goHome(g)
end

local function makeGus(raftName: string, tower: BasePart, toward: Vector3)
	if gusOf[raftName] then
		return
	end
	local home = findHome(tower, tower.Position + Vector3.new(0, 0.6, 0), toward)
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
	giveHammer(npc)
	npc:PivotTo(home * CFrame.new(0, 3, 0))
	CollectionService:AddTag(npc, "PeekGus")
	npc.Parent = folder
	local g: Gus = { npc = npc, raftName = raftName, home = home, busy = false, hammer = nil }
	gusOf[raftName] = g
	startHammering(g)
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
		local look = bino:GetAttribute("Look")
		local toward = if typeof(look) == "Vector3" then look else Vector3.new(0, 0, -1)
		makeGus(raftName, bino, toward)
	end)
end

local function onStare(player: Player, npc: any)
	local now = os.clock()
	if now - (lastStare[player] or 0) < 1 then
		return
	end
	lastStare[player] = now
	if done[player.UserId] or typeof(npc) ~= "Instance" or not npc:IsA("Model") or not CollectionService:HasTag(npc, "PeekGus") then
		return
	end
	local raft = RaftService.GetPlayRaft(player)
	local g = raft and gusOf[raft.Name]
	if not g or g.npc ~= npc or g.busy or not alive(player) then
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
	-- a crew's raft went away (everyone left): his home and him go too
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
