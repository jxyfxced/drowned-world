--!strict
-- Glowjaw, the night hunter (NightHunterService; story.md §4d). Draws each server part as a long dark eel-fish with a
-- glowing lure on a stalk: yellow while it hunts, red when it is about to bite (the tell). Its body follows the head
-- like a snake. V / the mobile Hit button hits it when in reach. A health bar shows over it. When it is after YOU:
-- two glowing eyes at the screen edge on its side (EdgeWarn), a red pulse and a growl from where it is, and a fire
-- cue pointing to the nearest light (brother A 2026-12-11: no big "Glowjaw sees you!" banner in the middle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("NightHunter") :: RemoteEvent

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("NightHunters")
local H = Config.NIGHT_HUNTER
local LIFE = Config.CREATURE_LIFE.Glowjaw

local looks = Instance.new("Folder")
looks.Name = "NightHunterLooks"
looks.Parent = workspace

local SEGMENTS = 7
local GAP = 2.2
local BODY = Color3.fromRGB(53, 53, 59)
local BELLY = Color3.fromRGB(90, 110, 140)
local LURE_HUNT = Color3.fromRGB(255, 230, 120)
local LURE_TELL = Color3.fromRGB(255, 60, 50)

type Look = { model: Model, head: BasePart, jaw: BasePart, segs: { BasePart }, trail: { Vector3 }, stalk: BasePart, lure: BasePart, light: PointLight, bar: Frame, gui: BillboardGui, anchor: BasePart }
local views: { [BasePart]: Look } = {}

local function part(m: Model, size: Vector3, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = m
	return p
end

-- Makeover (brother A 2026-12-10: "all bosses and monsters need complete make over"): a Studio AI head mesh
-- (Config.NIGHT_HUNTER_HEAD) replaces the ball head, jaw, teeth and eyes; the body segments and lure stay.
local headTemplate: MeshPart? = nil
task.spawn(function()
	local look = Config.NIGHT_HUNTER_HEAD
	if not look or look.Mesh == "" then
		return
	end
	for _ = 1, 4 do -- a failed load is tried again 30 s later (a new asset can still be processing)
		local ok, mesh = pcall(function()
			return game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and mesh then
			mesh.TextureID = look.Texture
			mesh.Size = look.Size
			mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.CastShadow = true, false, false, false, false
			mesh.Name = "HeadMesh"
			headTemplate = mesh
			return
		end
		task.wait(30)
	end
end)

-- Polish pass (A-AI 2026-12-11, user: "better graphics on enemies"): the body segments wear one reused eel-body mesh
-- (Config.NIGHT_HUNTER_BODY: navy, glowing cyan dots) instead of plain balls. Same 7 parts, so no extra cost.
local segTemplate: MeshPart? = nil
task.spawn(function()
	local look = (Config :: any).NIGHT_HUNTER_BODY
	if not look or look.Mesh == "" then
		return
	end
	for _ = 1, 4 do -- a failed load is tried again 30 s later (a new asset can still be processing)
		local ok, mesh = pcall(function()
			return game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and mesh then
			mesh.TextureID = look.Texture
			mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.CastShadow = true, false, false, false, false
			segTemplate = mesh
			return
		end
		task.wait(30)
	end
end)

local function build(src: BasePart): Look
	local m = Instance.new("Model")
	m.Name = "Glowjaw"
	local head = part(m, Vector3.new(4, 3, 5), BODY, nil, Enum.PartType.Ball)
	local jaw = part(m, Vector3.new(3.6, 1.2, 4), BELLY)
	-- Teeth: a white row along the jaw (blocky, friendly-scary).
	for i = -2, 2 do
		local t = part(m, Vector3.new(0.4, 0.6, 0.4), Color3.new(1, 1, 1))
		t.Name = "Tooth" .. i
	end
	for _, x in { -1, 1 } do
		local eye = part(m, Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(255, 240, 160), Enum.Material.Neon, Enum.PartType.Ball)
		eye.Name = if x < 0 then "EyeL" else "EyeR"
	end
	local stalk = part(m, Vector3.new(0.3, 3, 0.3), BODY)
	local lure = part(m, Vector3.new(1.4, 1.4, 1.4), LURE_HUNT, Enum.Material.Neon, Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Range = 22 * ((Config :: any).NIGHT_HUNTER_LOOK.RangeK or 1)
	light.Brightness = 3 * ((Config :: any).NIGHT_HUNTER_LOOK.LightK or 1)
	light.Color = LURE_HUNT
	light.Parent = lure
	local segs: { BasePart } = {}
	for i = 1, SEGMENTS do
		local s = 3.4 - i * 0.35
		if segTemplate then
			local seg = segTemplate:Clone()
			seg.Size = Vector3.new(s, s * 0.8, 3)
			seg.Parent = m
			table.insert(segs, seg)
		else
			table.insert(segs, part(m, Vector3.new(s, s * 0.8, 3), BODY:Lerp(BELLY, i / SEGMENTS * 0.3), nil, Enum.PartType.Ball))
		end
	end
	local tail = part(m, Vector3.new(0.3, 2.4, 2), if segTemplate then Color3.fromRGB(40, 60, 150) else BODY)
	tail.Name = "Tail"
	if headTemplate then
		local hm = headTemplate:Clone()
		hm.Parent = m
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and (d == head or d == jaw or string.match(d.Name, "^Tooth") or string.match(d.Name, "^Eye")) then
				d.Transparency = 1
			end
		end
	end
	-- white hit flash (alive fight 2026-12-11)
	local flash = Instance.new("Highlight")
	flash.Name = "HitFlash"
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 0.35
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Enabled = false
	flash.Parent = m
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 14)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 20, 30)
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(0.5, 0)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = Color3.fromRGB(255, 90, 70)
	bar.Parent = back
	Instance.new("UICorner", bar).CornerRadius = UDim.new(0.5, 0)
	gui.Parent = head
	-- remake-glowjaw: the Blender skin (GlowjawLook) is welded to this invisible anchor, moved under the head each frame
	local anchor = part(m, Vector3.new(1, 1, 1), BODY)
	anchor.Name = "SkinAnchor"
	anchor.Transparency = 1
	m.Parent = looks
	local trail = {}
	for i = 1, SEGMENTS + 1 do
		trail[i] = src.Position
	end
	return { model = m, head = head, jaw = jaw, segs = segs, trail = trail, stalk = stalk, lure = lure, light = light, bar = bar, gui = gui, anchor = anchor }
end

local gui = Instance.new("ScreenGui")
gui.Name = "NightHunter"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- When it hunts you (within NIGHT_HUNTER_EDGE.Banner studs): its eyes at the edge, and the way to the nearest light.
local rafts = workspace:WaitForChild("Rafts")
local function lightSpot(src: BasePart): () -> Vector3?
	local cached: Vector3? = nil
	local checked = -math.huge
	return function(): Vector3?
		local now = os.clock()
		if now - checked < 0.5 then
			return cached
		end
		checked = now
		cached = nil
		local name = src:GetAttribute("RaftName")
		local raftInst = if typeof(name) == "string" then rafts:FindFirstChild(name) else nil
		local rootInst = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not raftInst or not raftInst:IsA("Model") or not rootInst or not rootInst:IsA("BasePart") then
			return nil
		end
		local raft = raftInst :: Model
		local root = rootInst :: BasePart
		local me = Vector3.new(root.Position.X, 0, root.Position.Z)
		local best: Vector3? = nil
		local bestGap = math.huge
		for _, c in Light.Circles(raft) do
			local centre = Vector3.new(c.centre.X, 0, c.centre.Z)
			local off = me - centre
			local gap = off.Magnitude - c.radius
			if gap < bestGap then
				bestGap = gap
				best = centre + (if off.Magnitude > 0.1 then off.Unit else Vector3.zAxis) * c.radius * 0.5
			end
		end
		if best then
			if bestGap > 0 then -- (already in the light: nothing to point at)
				cached = Vector3.new(best.X, root.Position.Y, best.Z)
			end
		else
			-- no light at all (the fire is out): point at the campfire to light it again
			for _, p in raft:GetChildren() do
				if p:IsA("BasePart") and p:GetAttribute("PieceType") == "Hearth" then
					cached = p.Position
					break
				end
			end
		end
		return cached
	end
end
local shownHunter: BasePart? = nil
local function setHunted(src: BasePart?)
	if src == shownHunter then
		return
	end
	shownHunter = src
	if src then
		local hunter: BasePart = src
		EdgeWarn.Show("Glowjaw", {
			look = "Eyes",
			color = Color3.fromRGB(255, 200, 70),
			at = function(): Vector3?
				return if hunter.Parent then hunter.Position else nil
			end,
			sound = "Growl",
			pitch = 0.6,
			pulse = Color3.fromRGB(200, 20, 30),
		})
		EdgeWarn.Show("GlowjawLight", { guide = true, icon = "🔥", color = Color3.fromRGB(255, 170, 60), at = lightSpot(hunter) })
	else
		EdgeWarn.Hide("Glowjaw")
		EdgeWarn.Hide("GlowjawLight")
	end
end

-- Danger edges (brother A 2026-12-10: "clearer vignette ... don't give it to the players until the monster's close"):
-- four soft red-black edges that fade in only while Glowjaw hunts YOU and is within NIGHT_HUNTER_EDGE.Far, full at
-- .Near, and throb while it is about to bite. The edge eyes above show only inside .Banner studs.
local EDGE = Config.NIGHT_HUNTER_EDGE
local edges: { Frame } = {}
for _, side in { "Top", "Bottom", "Left", "Right" } do
	local f = Instance.new("Frame")
	f.Name = "DangerEdge" .. side
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.fromRGB(150, 0, 15)
	f.BackgroundTransparency = 1
	local vertical = side == "Top" or side == "Bottom"
	f.Size = if vertical then UDim2.fromScale(1, EDGE.Thick) else UDim2.fromScale(EDGE.Thick * 0.6, 1)
	f.AnchorPoint = if side == "Bottom" then Vector2.new(0, 1) elseif side == "Right" then Vector2.new(1, 0) else Vector2.zero
	f.Position = if side == "Bottom" then UDim2.fromScale(0, 1) elseif side == "Right" then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 0)
	local g = Instance.new("UIGradient")
	g.Rotation = if side == "Top" then 90 elseif side == "Bottom" then -90 elseif side == "Left" then 0 else 180
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.6), NumberSequenceKeypoint.new(1, 1) })
	g.Color = ColorSequence.new(Color3.fromRGB(70, 0, 8), Color3.fromRGB(200, 20, 30))
	g.Parent = f
	f.Parent = gui
	table.insert(edges, f)
end
local edgeShown = 0
local function setEdges(strength: number, dt: number)
	edgeShown += (strength - edgeShown) * math.min(1, dt * 6)
	for _, f in edges do
		f.BackgroundTransparency = 1 - edgeShown * EDGE.MaxOpacity
		f.Visible = edgeShown > 0.02
	end
end

-- A small green reward line when it is driven off (a reward, not a warning).
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 116)
toast.Size = UDim2.fromOffset(340, 40)
toast.BackgroundColor3 = Color3.fromRGB(30, 110, 60)
toast.BackgroundTransparency = 0.15
toast.TextColor3 = Color3.new(1, 1, 1)
toast.Font = Enum.Font.FredokaOne
toast.TextScaled = true
toast.Visible = false
toast.Parent = gui
Instance.new("UICorner", toast).CornerRadius = UDim.new(0.3, 0)
local toastToken = 0
local function showToast(text: string)
	toastToken += 1
	local mine = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(2, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

local function nearest(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	for _, h in folder:GetChildren() do
		if h:IsA("BasePart") and h:GetAttribute("State") ~= "Under" and (h.Position - root.Position).Magnitude <= H.HitRange then
			return h
		end
	end
	return nil
end

local function hit()
	local h = nearest()
	if h then
		require(script.Parent:WaitForChild("ActionAnims")).Swing()
		remote:FireServer("Hit", h)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		hit()
	end
end)
HudBus.RegisterAction("HunterHit", function(down: boolean)
	if down then
		hit()
	end
end)

remote.OnClientEvent:Connect(function(action: string, ok: boolean, reason: string)
	if action == "Hit" and ok and reason == "under" then
		showToast(`🌊 Glowjaw swam away! +{H.Coins} 💰`)
	end
end)

-- The jointed head (2026-12-12, brother A "enemies as well as bosses"; Config.BOSS_RIGS, JointRig "Glowjaw"): head,
-- jaw, lure and fins on their own joints over the posed head. The old head hides; the glowing lure ball and its light
-- ride on the jointed lure's tip. Pieces that don't load = the old head stays.
local JointRig = require(script.Parent:WaitForChild("JointRig"))
local CreatureParts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rigs"):WaitForChild("CreatureParts"))
local rigParams: JointRig.Params = { speed = 0 }
local function rigOf(v: Look, vv: any): JointRig.Rig?
	if vv.rig ~= nil or vv.noRig then
		return vv.rig
	end
	local R = Config.BOSS_RIGS
	if not (R and R.Enabled) then
		vv.noRig = true
		return nil
	end
	local ready = JointRig.Ready("Glowjaw")
	if ready == nil then
		return nil
	end
	local body = CreatureParts.Glowjaw
	if ready == false or not body then
		vv.noRig = true
		return nil
	end
	local r = Config.NIGHT_HUNTER_HEAD.Size / body.Size
	local rig = JointRig.Build("Glowjaw", (r.X * r.Y * r.Z) ^ (1 / 3) * R.Glowjaw.Scale, nil, true)
	if not rig then
		vv.noRig = true
		return nil
	end
	rig.model.Parent = v.model
	for _, d in v.model:GetChildren() do
		if d:IsA("BasePart") and (d == v.head or d == v.jaw or d == v.stalk or d.Name == "HeadMesh" or string.match(d.Name, "^Tooth") or string.match(d.Name, "^Eye")) then
			d.Transparency = 1
		end
	end
	vv.rig = rig
	return rig
end

-- remake-glowjaw (2026-12-13): the realistic rigged Blender eel (Config.NIGHT_HUNTER_LOOK, GlowjawLook) in place of the
-- head mesh, jointed head and body balls; tried once a second until BlenderModels has it (never loaded = the old look).
-- Its clips follow the fight: Idle / Walk (hunting), Taunt (circling you, lure teasing), Bait (the tell: lure red, jaw wide),
-- Attack (the bite / lunge), Sweep (the tail splash), Hit, Roar (a new stage), Weak (stunned; this script rolls it).
local GlowjawLook = require(script.Parent:WaitForChild("GlowjawLook"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))
local LOOK = (Config :: any).NIGHT_HUNTER_LOOK
local function trySkin(v: Look, vv: any, scale: number)
	if vv.gj or not LOOK or os.clock() < (vv.gjTry or 0) then
		return
	end
	vv.gjTry = os.clock() + 1
	v.anchor.CFrame = v.head.CFrame
	local gj = GlowjawLook.Attach(v.anchor, LOOK.Length * scale) -- scale: Glowjaw's small helpers (server attribute Scale, glowjaw-scale)
	if not gj then
		return
	end
	vv.gj = gj
	if vv.rig then -- a jointed head built before the skin loaded
		vv.rig.model:Destroy()
		vv.rig = nil
	end
	vv.noRig = true
	for _, d in v.model:GetChildren() do
		if d:IsA("BasePart") and d ~= v.lure and d ~= v.anchor then
			d.Transparency = 1
		end
	end
	v.lure.Size = Vector3.one * LOOK.BulbSize * gj.scale
	-- Bioluminescent cyan flank/eye glow so Glowjaw reads vividly in dark water like the thumbnails
	local bodyGlow = Instance.new("PointLight")
	bodyGlow.Color = Color3.fromRGB(70, 225, 255)
	bodyGlow.Range = 22
	bodyGlow.Brightness = 1.6
	bodyGlow.Shadows = false
	bodyGlow.Parent = v.anchor
	vv.clip = nil
end

-- the clip for this frame (BlenderSkin.Play: a one-shot plays through before Idle / Walk take over again)
local function skinClip(vv: any, state: any, t: number, since: number, move: any)
	local skin = vv.gj.skin
	if not skin.clips then
		return
	end
	local want, restart = "Idle", false
	local hurtFresh = vv.hurtAt and t - vv.hurtAt < 0.45
	if state == "Stagger" then
		want = "Weak"
	elseif state == "Roar" then
		want = "Roar"
	elseif since < 0.6 then
		want = if move == "Splash" or move == "Wave" then "Sweep" else "Attack" -- Wave: the big tail wave (night 20+)
		restart = vv.clipBite ~= vv.biteAt
		vv.clipBite = vv.biteAt
	elseif hurtFresh then
		want = "Hit"
		restart = vv.clipHurt ~= vv.hurtAt
		vv.clipHurt = vv.hurtAt
	elseif state == "Tell" then
		want = "Bait" -- the ranim "Tell" clip (named Bait: BlenderSkin.Play turns "Tell" into Roar)
	elseif state == "Circle" then
		want = "Taunt"
	elseif (vv.skinSpeed or 0) > 6 then
		want = "Walk"
	end
	if want ~= vv.clip or restart then
		vv.clip = want
		BlenderSkin.Play(skin, want, restart or want == "Roar" or want == "Weak" or want == "Bait" or want == "Taunt")
		local tr = skin.clips[want]
		if want == "Sweep" and restart and tr then
			tr.TimePosition = 0.45 * tr.Length -- the slap lands now (the wind-up was the server's tell)
		end
	else
		BlenderSkin.Play(skin, want, false)
	end
end

local wasNear = false
local t = 0
RunService.RenderStepped:Connect(function(dt)
	t += dt
	for src, v in views do
		if not src.Parent then
			v.model:Destroy()
			views[src] = nil
		end
	end
	local huntingMe: BasePart? = nil
	local danger = 0
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camPos = workspace.CurrentCamera.CFrame.Position
	local lifeRange = 150 * (if workspace:GetAttribute("LiteMode") == true then Config.CREATURE_LIFE.LiteRange else 1)
	for _, src in folder:GetChildren() do
		if src:IsA("BasePart") and not views[src] then
			views[src] = build(src)
		end
	end
	for src, v in views do
		local state = src:GetAttribute("State")
		local under = state == "Under" or src.Position.Y < Config.RAFT_DECK_Y - 34
		v.model.Parent = if under then nil else looks
		if under then
			continue
		end
		if src:GetAttribute("TargetId") == player.UserId and state ~= "Wait" and myRoot then
			local d = (src.Position - myRoot.Position).Magnitude
			-- a little slack once shown, so it doesn't growl and pulse again each time it wobbles across the line
			if d <= (if shownHunter == src then EDGE.Banner + 8 else EDGE.Banner) then
				huntingMe = src
			end
			local k = math.clamp((EDGE.Far - d) / (EDGE.Far - EDGE.Near), 0, 1)
			if state == "Tell" then
				k = math.max(k, 0.75) + math.sin(t * 18) * 0.2
			end
			danger = math.max(danger, k)
		end
		local vv = v :: any
		-- hit: its Health dropped (creature life pass 2026-12-11), knocked back with a jerk of the head
		local hp0 = src:GetAttribute("Health")
		if typeof(hp0) == "number" then
			if typeof(vv.lastHp) == "number" and hp0 < vv.lastHp then
				vv.hurtAt = t
			end
			vv.lastHp = hp0
		end
		-- too far to see the wiggle (phones): no sway or flinch, but the look still follows the server (never frozen)
		local lively = (src.Position - camPos).Magnitude <= lifeRange
		-- Head follows the server part; the body follows the head's path (a snake).
		local base = (vv.base or v.head.CFrame):Lerp(src.CFrame, math.min(1, dt * 8))
		vv.base = base
		local bob = math.sin(t * 2) * 0.3
		-- it swims: the head swings side to side (the body copies the path, so the whole eel S-waves)
		if not vv.phase then
			vv.phase = math.random() * 6
		end
		trySkin(v, vv, tonumber(src:GetAttribute("Scale")) or 1)
		-- (the skin swims with its own body wave, so only the old look sways its head)
		local sway = if lively and not vv.gj then math.sin(t * 2.6 + vv.phase) else 0
		local cf = CFrame.new(base.Position + Vector3.new(0, bob, 0)) * base.Rotation
			* CFrame.new(sway * 0.5, 0, 0) * CFrame.Angles(0, sway * math.rad(LIFE.Sway), math.rad(4) * sway)
		local hurt = if vv.hurtAt and lively then (t - vv.hurtAt) / LIFE.Seconds else 1
		if hurt < 1 then
			local k = math.sin((if hurt < 0.2 then hurt / 0.2 else 1 - (hurt - 0.2) / 0.8) * math.pi / 2)
			cf = cf * CFrame.new(0, 0.8 * k, LIFE.Back * k) * CFrame.Angles(math.rad(18) * k, math.sin(hurt * 30) * 0.15 * (1 - hurt), 0)
		end
		-- Alive fight (2026-12-11, Config.BOSS_LIFE): a new stage = it rears out of the water and thrashes (Roar);
		-- 3 hits in a row = stunned, rolled on its side, wobbling (Stagger); a white flash on every hit.
		if state ~= vv.lastState then
			if (state == "Roar" or state == "Stagger") and lively then
				Audio.Play(if state == "Roar" then "BossRoar" else "BossStagger", src.Position, if state == "Roar" then 1.4 else nil)
			end
			vv.lastState = state
			vv.stateAt = t
		end
		local inState = t - (vv.stateAt or t)
		if state == "Roar" then
			local k = math.sin(math.clamp(inState / Config.BOSS_LIFE.RoarSeconds, 0, 1) * math.pi)
			cf = cf * CFrame.new(0, 2.5 * k, 0) * CFrame.Angles(math.rad(35) * k, math.sin(t * 22) * 0.35 * k, math.sin(t * 29) * 0.25 * k)
		elseif state == "Stagger" then
			local k = math.min(1, inState / 0.25)
			cf = cf * CFrame.new(0, -0.5 * k, 0) * CFrame.Angles(math.sin(t * 9) * 0.15, 0, math.rad(110) * k + math.sin(t * 7) * 0.2)
		end
		local hitFlash = v.model:FindFirstChild("HitFlash") :: Highlight?
		if hitFlash then
			local on = vv.hurtAt ~= nil and t - vv.hurtAt < Config.BOSS_LIFE.FlashSeconds
			if hitFlash.Enabled ~= on then
				hitFlash.Enabled = on
			end
		end
		local tell = state == "Tell"
		-- The attack (brother A 2026-12-10: "all enemies have attack animations"): it rears up and back while the
		-- lure is red, then snaps forward with its jaw shut when it bites.
		if tell then
			vv.tellT = math.min(1, (vv.tellT or 0) + dt / Config.NIGHT_HUNTER.TellSeconds)
		else
			vv.tellT = math.max(0, (vv.tellT or 0) - dt * 4)
		end
		local bite = src:GetAttribute("Bite")
		if bite ~= vv.lastBite then
			if vv.lastBite ~= nil then
				vv.biteAt = t
			end
			vv.lastBite = bite
		end
		local since = if vv.biteAt then t - vv.biteAt else math.huge
		local snap = 0
		if since < 0.45 then
			local k = if since < 0.1 then since / 0.1 else 1 - (since - 0.1) / 0.35
			snap = math.sin(k * math.pi / 2)
		end
		local rear = vv.tellT * vv.tellT * (3 - 2 * vv.tellT)
		cf = cf * CFrame.new(0, 2.2 * rear - 0.6 * snap, 1.6 * rear - 3.5 * snap) * CFrame.Angles(math.rad(25) * rear - math.rad(20) * snap, 0, 0)
		v.head.CFrame = cf
		local hm = v.model:FindFirstChild("HeadMesh") :: BasePart?
		if hm then
			local o = Config.NIGHT_HUNTER_HEAD.Offset
			-- a little rear-back while it tells, so the head itself shows the bite is coming
			hm.CFrame = cf * CFrame.new(o) * CFrame.Angles(if tell then math.rad(-8) + math.sin(t * 20) * 0.05 else 0, 0, 0)
		end
		local open = if snap > 0.05 then 0.02 elseif tell then 0.45 + math.sin(t * 20) * 0.1 else 0.12
		v.jaw.CFrame = cf * CFrame.new(0, -1.1, -0.6) * CFrame.Angles(open, 0, 0) * CFrame.new(0, 0, -0.8)
		for i = -2, 2 do
			local tooth = v.model:FindFirstChild("Tooth" .. i) :: BasePart?
			if tooth then
				tooth.CFrame = v.jaw.CFrame * CFrame.new(i * 0.7, 0.8, -1.6)
			end
		end
		for _, x in { -1, 1 } do
			local eye = v.model:FindFirstChild(if x < 0 then "EyeL" else "EyeR") :: BasePart?
			if eye then
				eye.CFrame = cf * CFrame.new(x * 1.3, 0.8, -1.6)
				eye.Color = if tell then LURE_TELL else Color3.fromRGB(255, 240, 160)
			end
		end
		v.stalk.CFrame = cf * CFrame.new(0, 2.2, -1) * CFrame.Angles(math.rad(-30), 0, 0)
		-- circling you (its taunt): the lure wiggles side to side, teasing
		local wiggle = if state == "Circle" then math.sin(t * 9) * 1.1 else 0
		v.lure.CFrame = cf * CFrame.new(wiggle, 3.6 + math.sin(t * 3) * 0.3 + math.abs(wiggle) * 0.3, -2.4)
		local col = if tell then LURE_TELL else LURE_HUNT
		v.lure.Color = col
		v.light.Color = col
		v.light.Brightness = (if tell then 5 + math.sin(t * 25) * 2 else 3) * LOOK.LightK
		local gj = vv.gj
		if gj then
			local lift = if src:GetAttribute("Submerged") == true then 0 else (LOOK.Lift or 0)
			local acf = GlowjawLook.AnchorCF(gj, cf * CFrame.new(0, lift, 0)) -- lift only when breaching at surface
			local lastA: Vector3 = vv.skinLast or acf.Position
			vv.skinLast = acf.Position
			vv.skinSpeed = (vv.skinSpeed or 0) + ((acf.Position - lastA).Magnitude / math.max(dt, 1 / 240) - (vv.skinSpeed or 0)) * math.min(1, dt * 6)
			v.anchor.CFrame = acf
			if lively then
				skinClip(vv, state, t, since, src:GetAttribute("Move"))
			end
			local bcf = GlowjawLook.BulbCF(gj)
			if bcf then
				v.lure.CFrame = bcf
			end
			-- a softer light than the old ball's: a strong one right over the head washes the new skin out
			v.light.Brightness = (if tell then 2.6 + math.sin(t * 25) * 0.8 else 1.4) * LOOK.LightK
			v.light.Range = 18 * (LOOK.RangeK or 1)
		end
		local rig = if gj then nil else rigOf(v, vv)
		if rig then
			local root = cf * CFrame.new(Config.NIGHT_HUNTER_HEAD.Offset)
			local last: Vector3 = vv.rigLast or root.Position
			vv.rigLast = root.Position
			vv.rigSpeed = (vv.rigSpeed or 0) + ((root.Position - last).Magnitude / math.max(dt, 1 / 240) - (vv.rigSpeed or 0)) * math.min(1, dt * 6)
			if lively then
				local clk = os.clock()
				local off = clk - t -- this loop counts its own t: JointRig gets os.clock times
				rigParams.speed = math.min(vv.rigSpeed, 40)
				rigParams.attackAt = if vv.biteAt then vv.biteAt + off else -100
				rigParams.hitAt = if vv.hurtAt then vv.hurtAt + off else -100
				rigParams.stateAt = (vv.stateAt or t) + off
				JointRig.Pose(rig, root, if typeof(state) == "string" then state else "Hunt", clk, dt, rigParams)
			else
				JointRig.Follow(rig, root)
			end
			workspace:BulkMoveTo(rig.parts, rig.cframes, Enum.BulkMoveMode.FireCFrameChanged)
			local lcf, lsize = JointRig.PieceCF(rig, "lure")
			if lcf and lsize then -- the glowing ball at the jointed lure's tip
				v.lure.CFrame = lcf * CFrame.new(0, lsize.Y * 0.42, -lsize.Z * 0.2)
			end
		end
		-- Body trail (the old look only).
		if gj then
			-- (nothing: the skin's body follows its own bones)
		elseif (v.trail[1] - cf.Position).Magnitude > GAP * 0.5 then
			table.insert(v.trail, 1, cf.Position)
			v.trail[SEGMENTS + 2] = nil
		end
		for i, seg in v.segs do
			local a = v.trail[i] or cf.Position
			local b = v.trail[i + 1] or a
			local pos = a:Lerp(b, 0.5) + Vector3.new(0, math.sin(t * 4 + i) * 0.25, 0)
			seg.CFrame = if (a - b).Magnitude > 0.05 then CFrame.lookAt(pos, a) else CFrame.new(pos) * cf.Rotation
		end
		local last = v.segs[#v.segs]
		local tailPart = v.model:FindFirstChild("Tail") :: BasePart?
		if tailPart then
			-- a tail splash (server attribute Move = "Splash"): one big slap up and down
			local slap = if snap > 0 and (src:GetAttribute("Move") == "Splash" or src:GetAttribute("Move") == "Wave") then snap else 0
			tailPart.CFrame = last.CFrame * CFrame.new(0, 0, 1.8) * CFrame.Angles(math.rad(-70) * slap, math.sin(t * 6) * 0.5, 0)
		end
		local hp, max = src:GetAttribute("Health"), src:GetAttribute("MaxHealth")
		if typeof(hp) == "number" and typeof(max) == "number" and max > 0 then
			v.bar.Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1)
			v.gui.Enabled = hp < max
		end
	end
	setHunted(huntingMe)
	setEdges(if player:GetAttribute("InCutscene") ~= nil then 0 else danger, dt)
	local near = nearest() ~= nil
	if near ~= wasNear then
		wasNear = near
		HudBus.SetState("HunterNear", near)
	end
end)
