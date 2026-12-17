--!strict
-- Big Lid's look and the fight on this screen (BigLidService; Config BIG_LID; story.md §4b). Looks only: the server
-- decides every hit and every move. One RenderStepped loop poses every Big Lid near the camera (Rigs.CreatureParts
-- BigLid: chest body, lid on a hinge, tongue; plus glowing eyes in the gap) with one workspace:BulkMoveTo.
--
-- Asleep it is a plain chest: nothing moves. Awake it breathes with the lid cracked and eyes peeking, then follows the
-- server's Move (Snap = lid winds up and lunges at the circle, Coins = leans back and spits, Slam = crouch, hop, land,
-- Tongue = tongue out, then the sweep, Open = lid wide, tongue lolling, panting: hit the keyhole) and Mood between
-- attacks (Peek, Burp coins, Sulk, Roar at a new phase). Wobbles when hit, dizzy stars when beaten.
-- remake-bigLid: the look is the rigged Blender pay chest (Config.BIG_LID.Look = BLENDER_MODELS key; art/blender/
-- scripts/real/biglid.py + ranim.py chest clips) welded to an anchor that rides the same pose: the lid (its jaw) is set
-- every frame from the pose below (the Lid bone, after the Animator), the clips move the legs, the eyes on their stalks
-- and the tongue per Move / Mood (crouch and spring on a Snap or Slam, the tongue lash, panting with the tongue over the
-- front in the Open window, a flinch on every hit, legs giving way when beaten). Until that model has loaded (or if it
-- never does), the old CreatureParts pieces below are drawn.
-- Also: the red tell circles fill up; coins fly and bounce; a bonk sparks and clunks; the hose-style shove; the
-- loot pop. Hit = V, the mobile Hit button (HudBus "BigLidHit" from MobileHud) or a click/tap on the keyhole.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Shape = require(Shared:WaitForChild("BigLidShape"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local ItemPop = require(script.Parent:WaitForChild("ItemPop")) :: any
local EdgeWarn = require(script.Parent:WaitForChild("EdgeWarn")) :: any
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local C = Config.BIG_LID
if not C.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BigLid") :: RemoteEvent
local root = workspace:WaitForChild("BigLids")
local rafts = workspace:WaitForChild("Rafts")

local GOLD = Color3.fromRGB(255, 205, 50)
local RED = Color3.fromRGB(255, 50, 40)
local EYE = Color3.fromRGB(255, 250, 200)
local EYE_ANGRY = Color3.fromRGB(255, 90, 70)

local lookFolder = Instance.new("Folder")
lookFolder.Name = "BigLidLooks"
lookFolder.Parent = workspace

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function num(m: Instance, name: string, default: number): number
	local v = m:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function str(m: Instance, name: string): string
	local v = m:GetAttribute(name)
	return if typeof(v) == "string" then v else ""
end

local function plain(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function meshPiece(parent: Instance, piece: Shape.Piece): (Part, SpecialMesh)
	local p = plain(parent, piece.Name, piece.Size * Shape.Scale, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	p.CastShadow = true
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.FileMesh
	m.MeshId = piece.Mesh
	m.TextureId = piece.Tex
	m.Scale = Vector3.one * Shape.Scale
	m.Parent = p
	return p, m
end

-- One Big Lid look ----------------------------------------------------------------------------------------------------

type Look = {
	model: Model,
	folder: Folder,
	body: Part,
	lid: Part,
	tongue: Part,
	tongueMesh: SpecialMesh,
	eyes: { Part },
	pupils: { Part },
	stars: { Part },
	keyhole: BasePart?,
	lidAngle: number,
	yaw: number,
	lastHp: number,
	wobbleAt: number,
	state: string,
	stateAt: number,
	moveAt: number,
	moodAt: number,
	phase: number,
	anchor: Part, -- the Blender skin rides on this (moved with the body pose)
	skin: BlenderSkin.Skin?,
	skinTry: number,
	skinOffset: Vector3, -- the skin's box middle from its Root bone (the home point), template space
	lidBone: Bone?,
	bodyBone: Bone?,
	keyOffset: CFrame, -- the keyhole from the Body bone (so it rides the clips too)
	clipWant: string?,
	clipEnded: boolean,
	hitAt: number,
}

local looks: { [Model]: Look } = {}
local fills: { [BasePart]: boolean } = {}

local REST_BODY = Shape.Rest(Shape.Body)
local REST_LID = Shape.Rest(Shape.Lid)
local TONGUE_OFF = Shape.Rest(Shape.Tongue).Position - Shape.Mouth
local HINGE = CFrame.new(Shape.Hinge)
local HINGE_INV = HINGE:Inverse()

local function makeLook(model: Model)
	if looks[model] then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = model:GetAttribute("RaftName") and tostring(model:GetAttribute("RaftName")) or "BigLid"
	local body = meshPiece(folder, Shape.Body)
	local lid = meshPiece(folder, Shape.Lid)
	local tongue, tongueMesh = meshPiece(folder, Shape.Tongue)
	local eyes: { Part }, pupils: { Part }, stars: { Part } = {}, {}, {}
	for i = 1, 2 do
		local e = plain(folder, "Eye", Vector3.one * 1.4, EYE, Enum.Material.Neon, Enum.PartType.Ball)
		e.Transparency = 1
		eyes[i] = e
		local p = plain(folder, "Pupil", Vector3.one * 0.6, Color3.fromRGB(30, 20, 40), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		p.Transparency = 1
		pupils[i] = p
	end
	for i = 1, 3 do
		local s = plain(folder, "Star", Vector3.new(0.3, 1.1, 1.1), GOLD, Enum.Material.Neon, Enum.PartType.Cylinder)
		s.Transparency = 1
		stars[i] = s
	end
	local anchor = plain(folder, "SkinAnchor", Vector3.one, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	folder.Parent = lookFolder
	local key = model:FindFirstChild("Keyhole")
	local look: Look = {
		model = model,
		folder = folder,
		body = body,
		lid = lid,
		tongue = tongue,
		tongueMesh = tongueMesh,
		eyes = eyes,
		pupils = pupils,
		stars = stars,
		keyhole = if key and key:IsA("BasePart") then key else nil,
		lidAngle = 0,
		yaw = 0,
		lastHp = num(model, "Health", 0),
		wobbleAt = -10,
		state = str(model, "State"),
		stateAt = serverNow(),
		moveAt = num(model, "MoveAt", 0),
		moodAt = num(model, "MoodAt", 0),
		phase = num(model, "Phase", 1),
		anchor = anchor,
		skin = nil,
		skinTry = 0,
		skinOffset = Vector3.zero,
		lidBone = nil,
		bodyBone = nil,
		keyOffset = CFrame.new(),
		clipWant = nil,
		clipEnded = false,
		hitAt = -10,
	}
	looks[model] = look
	model.Destroying:Once(function()
		looks[model] = nil
		folder:Destroy()
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) and looks[model] then
			looks[model] = nil
			folder:Destroy()
		end
	end)
end

local function watch(d: Instance)
	if d:IsA("Model") and d.Name == "BigLid" then
		local model: Model = d
		if model:GetAttribute("Home") ~= nil then
			makeLook(model)
		else
			model:GetAttributeChangedSignal("Home"):Once(function()
				makeLook(model)
			end)
		end
	elseif d:IsA("BasePart") and d.Name == "TellFill" then
		fills[d] = true
		d.Destroying:Once(function()
			fills[d] = nil
		end)
	end
end
for _, d in root:GetDescendants() do
	watch(d)
end
root.DescendantAdded:Connect(watch)

-- My crew's Big Lid --------------------------------------------------------------------------------------------------

local function crewRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return raft and raft.Name
end

local function myLid(): Model?
	local name = crewRaftName()
	local f = name and root:FindFirstChild(name)
	local m = f and f:FindFirstChild("BigLid")
	return if m and m:IsA("Model") then m else nil
end

local function myRoot(): BasePart?
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Sound + sparks ------------------------------------------------------------------------------------------------------

local function sparks(at: Vector3, color: Color3, count: number)
	local a = plain(lookFolder, "Spark", Vector3.one * 0.2, color, Enum.Material.Neon)
	a.Transparency = 1
	a.Position = at
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.9
	e.Size = NumberSequence.new(0.7, 0)
	e.Lifetime = NumberRange.new(0.25, 0.5)
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Rate = 0
	e.Parent = a
	e:Emit(count)
	task.delay(0.8, function()
		a:Destroy()
	end)
end

-- Flying coins (spat or burped): a parabola to the spot, two little bounces, then gone.
type Coin = { part: Part, from: Vector3, to: Vector3, t0: number, fly: number, spin: number }
local coins: { Coin } = {}
local function throwCoin(from: Vector3, to: Vector3, startAt: number, fly: number)
	local p = plain(lookFolder, "Coin", Vector3.new(0.3, 1.4, 1.4), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
	p.Reflectance = 0.25
	p.Position = from
	p.Transparency = if serverNow() < startAt then 1 else 0
	table.insert(coins, { part = p, from = from, to = to, t0 = startAt, fly = fly, spin = math.random() * 6 })
end

local function stepCoins(t: number)
	for i = #coins, 1, -1 do
		local c = coins[i]
		local k = (t - c.t0) / c.fly
		if k < 0 then
			c.part.Transparency = 1
		elseif k <= 1 then
			c.part.Transparency = 0
			local pos = c.from:Lerp(c.to, k) + Vector3.new(0, math.sin(k * math.pi) * 9, 0)
			c.part.CFrame = CFrame.new(pos) * CFrame.Angles(t * 12 + c.spin, 0, math.rad(80))
		else
			local b = t - c.t0 - c.fly -- bounces after landing
			local hop = if b < 0.3 then math.sin(b / 0.3 * math.pi) * 1.6 elseif b < 0.5 then math.sin((b - 0.3) / 0.2 * math.pi) * 0.6 else 0
			c.part.CFrame = CFrame.new(c.to + Vector3.new(0, 0.25 + hop, 0)) * CFrame.Angles(0, c.spin, math.rad(if b < 0.5 then 80 else 90))
			c.part.Transparency = math.clamp((b - 0.7) / 0.4, 0, 1)
			if b > 1.1 then
				c.part:Destroy()
				table.remove(coins, i)
			end
		end
	end
end

-- The Blender chest (Config.BIG_LID.Look in BLENDER_MODELS): tried once a second until BlenderModels has loaded it.
-- Built in the home space at play size: its Root bone is the home point (bottom middle of the chest box).
local function trySkin(look: Look, now: number)
	if look.skin or now < look.skinTry or not C.Look then
		return
	end
	look.skinTry = now + 1
	local models = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = models and models:FindFirstChild(C.Look)
	if not (t and t:IsA("Model")) then
		return
	end
	local mid, size = t:GetBoundingBox()
	local rootBone = t:FindFirstChild("Root", true)
	local bodyT = t:FindFirstChild("Body", true)
	if size.Y <= 0 or not (rootBone and rootBone:IsA("Bone")) or not (bodyT and bodyT:IsA("Bone")) then
		return
	end
	local cf = look.anchor.CFrame
	local scale = (C.Scale or 1.7) / 1.7
	local skin = BlenderSkin.Attach(C.Look, look.anchor, cf, cf, size * scale, nil)
	if not skin then
		return
	end
	look.skinOffset = (mid.Position - rootBone.WorldPosition) * scale -- the template faces -Z, world-aligned like the home
	look.keyOffset = bodyT.WorldCFrame:ToObjectSpace(CFrame.new(rootBone.WorldPosition) * CFrame.new(Shape.Keyhole))
	local lb = skin.model:FindFirstChild("Lid", true)
	local bb = skin.model:FindFirstChild("Body", true)
	look.lidBone = if lb and lb:IsA("Bone") then lb else nil
	look.bodyBone = if bb and bb:IsA("Bone") then bb else nil
	if skin.clips then
		for _, n in { "Weak", "Sleep" } do
			local tr = skin.clips[n]
			if tr then
				tr.Looped = true
			end
		end
	end
	look.skin = skin
	for _, part in { look.body, look.lid, look.tongue } do
		part.Transparency = 1
	end
	for i, e in look.eyes do
		e.Transparency = 1
		look.pupils[i].Transparency = 1
	end
	look.clipWant = nil
end

-- Server state -> the skin's clip (ranim.py chest clips), timed so the strike in the clip lands with the server's.
local function skinClip(look: Look, t: number, now: number)
	local skin = look.skin
	local clips = skin and skin.clips
	if not (skin and clips) then
		return
	end
	local m = look.model
	local state = look.state
	local move = str(m, "Move")
	local mt = t - num(m, "MoveAt", 0)
	local tell = math.max(0.3, num(m, "MoveTell", 1))
	local mood = str(m, "Mood")
	local md = t - num(m, "MoodAt", 0)
	local want, speed, key = "Idle", 1, ""
	if state == "Won" then
		want = "Death"
	elseif state ~= "Fight" then
		want = if clips.Sleep then "Sleep" else "Idle" -- asleep: legs tucked under, sitting on the deck ("just a chest")
	elseif now - look.hitAt < 0.45 then
		want, key = "Hit", tostring(look.hitAt)
	elseif move == "Snap" and mt < tell + C.Snap.Lunge + 0.3 then
		want, speed = "Attack", 0.63 / (tell + 0.1) -- the spring (0.45..0.6 of 1.4 s) as the lid snaps
	elseif move == "Slam" and mt < tell + 0.4 then
		want, speed = "Attack", 0.63 / math.max(0.3, tell - 0.45) -- springs up as it hops
	elseif move == "Tongue" and mt < tell + 0.7 then
		want, speed = "Sweep", 0.63 / (tell + 0.17) -- the whip across as the sweep goes
	elseif move == "Coins" and mt < tell + 0.3 then
		want, speed = "Roar", 0.8 / tell
	elseif move == "Open" then
		want = "Weak"
	elseif move == "Idle" and mood == "Roar" and md < 1.8 then
		want = "Phase"
	elseif move == "Idle" and mood == "Burp" and md < 0.9 then
		want = "Hit"
	elseif move == "Idle" and mood == "Sulk" and md < 3 then
		want, speed = "Walk", 0.6
	end
	local tag = want .. key .. tostring(num(m, "MoveAt", 0))
	if tag ~= look.clipWant then
		local restart = look.clipWant == nil or string.sub(look.clipWant, 1, #want) ~= want or want == "Hit"
			or want == "Attack" or want == "Sweep" or want == "Roar"
		look.clipWant = tag
		look.clipEnded = false
		BlenderSkin.Play(skin, want, restart)
		local tr = clips[want]
		if tr then
			tr:AdjustSpeed(speed)
		end
	elseif not look.clipEnded and want ~= "Death" then
		local tr = clips[want]
		if tr and not tr.Looped and tr.Length > 0 and not tr.IsPlaying then
			look.clipEnded = true -- a one-shot ended while the server is still in that move: breathe on
			BlenderSkin.Play(skin, "Idle", true)
		end
	end
end

-- The pose of one look ----------------------------------------------------------------------------------------------

local function damp(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

local function onNewMove(look: Look, move: string, tell: number, home: CFrame)
	local at = home.Position
	if move == "Snap" then
		Audio.Play("Chest", at, 0.8)
		task.delay(tell, function()
			Audio.Play("HitBig", at, 0.7)
		end)
	elseif move == "Coins" then
		Audio.Play("Chest", at, 1.1)
		task.delay(math.max(0, tell - C.Coins.Fly), function()
			Audio.Play("Coin", at)
		end)
	elseif move == "Slam" then
		Audio.Play("Creak", at, 0.7)
		task.delay(tell, function()
			Audio.Play("HitBig", at, 0.5)
			Audio.Play("Splash", at, 0.8)
			sparks(at + Vector3.new(0, 0.5, 0), Color3.fromRGB(220, 200, 170), 30)
		end)
	elseif move == "Tongue" then
		Audio.Play("Growl", at, 1.3)
		task.delay(tell, function()
			Audio.Play("Swoosh", at, 0.8)
		end)
	end
end

local function onNewMood(look: Look, mood: string, home: CFrame)
	local mouth = (home * CFrame.new(Shape.Mouth)).Position
	if mood == "Burp" then
		task.delay(0.35, function()
			Audio.Play("GruntBig", mouth, 0.6)
			Audio.Play("Coin", mouth)
			local t0 = serverNow()
			for _ = 1, 4 do
				local a = math.rad(math.random(-70, 70))
				local d = 4 + math.random() * 5
				throwCoin(mouth, (home * CFrame.new(math.sin(a) * d, 0, -math.cos(a) * d - Shape.BodySize.Z / 2)).Position, t0, 0.5)
			end
		end)
	elseif mood == "Roar" then
		Audio.Play("Growl", mouth, 0.7)
		Audio.Play("Chest", mouth, 0.6)
	elseif mood == "Sulk" then
		Audio.Play("Creak", mouth, 1.2)
	elseif mood == "Peek" then
		Audio.Play("Chest", mouth, 1.4)
	end
end

type Pose = { lid: number, hop: number, tilt: number, roll: number, yaw: number?, shuffle: number, lunge: Vector3, tongue: number, tongueYaw: number, tongueHang: boolean, eyes: boolean, look: number }

-- One Pose table reused every frame (no per-frame tables on phones).
local p: Pose = { lid = 0, hop = 0, tilt = 0, roll = 0, yaw = 0, shuffle = 0, lunge = Vector3.zero, tongue = 0, tongueYaw = 0, tongueHang = false, eyes = false, look = 0 }

-- Turn toward a home-space point (the move's target).
local function faceTo(toLocal: Vector3)
	local v = Vector3.new(toLocal.X, 0, toLocal.Z)
	if v.Magnitude > 1 then
		p.yaw = math.atan2(-v.X, -v.Z)
	end
end

local function pose(look: Look, home: CFrame, t: number, clock: number): Pose
	local m = look.model
	p.lid, p.hop, p.tilt, p.roll, p.yaw, p.shuffle = 0, 0, 0, 0, 0, 0
	p.lunge, p.tongue, p.tongueYaw, p.tongueHang, p.eyes, p.look = Vector3.zero, 0, 0, false, false, 0
	local state = look.state
	if state == "Won" then
		local w = t - look.stateAt
		p.lid = if w < 14 then 48 + math.sin(clock * 2) * 6 else 20
		p.roll = if w < 14 then math.sin(clock * 3) * 7 else 0
		p.tongueHang = true
		p.eyes = w < 14
		p.look = math.sin(clock * 6)
		return p
	elseif state ~= "Fight" then
		return p -- asleep: just a chest
	end
	p.eyes = true
	p.lid = 14 + math.sin(clock * 2.2) * 4
	p.look = math.sin(clock * 0.9) * 0.6
	local move = str(m, "Move")
	local mt = t - num(m, "MoveAt", 0)
	local tell = num(m, "MoveTell", 1)
	local to = m:GetAttribute("MoveTo")
	local toLocal = if typeof(to) == "Vector3" then home:PointToObjectSpace(to) else Vector3.new(0, 0, -10)
	if move == "Idle" then
		local mood = str(m, "Mood")
		local md = t - num(m, "MoodAt", 0)
		if mood == "Roar" and md < 1.8 then
			p.lid = 75 + math.sin(clock * 30) * 5
			p.tongue = 0.35 + math.sin(clock * 14) * 0.15
			p.roll = math.sin(clock * 40) * 3 * (1 - md / 1.8)
			p.tilt = 6
		elseif mood == "Peek" and md < 2.4 then
			p.lid = if md < 1.8 then 6 + 16 * math.clamp(md / 0.8, 0, 1) else 4
			p.look = math.sin(md * 5)
		elseif mood == "Burp" and md < 1.4 then
			if md > 0.3 and md < 0.8 then
				local k = (md - 0.3) / 0.5
				p.lid = 55
				p.hop = math.sin(k * math.pi) * 0.8
				p.tilt = 8 * math.sin(k * math.pi)
			end
		elseif mood == "Sulk" and md < 3 then
			p.lid = 5
			p.shuffle = math.sin(md * 7) * 0.6
			p.yaw = math.rad(18) * math.clamp(md / 0.5, 0, 1)
			p.look = -1
		end
	elseif move == "Snap" then
		faceTo(toLocal)
		local lunge = C.Snap.Lunge
		local reach = math.max(0, math.min(Vector3.new(toLocal.X, 0, toLocal.Z).Magnitude - 4, C.Snap.Reach))
		if mt < tell - 0.12 then
			local k = math.clamp(mt / 0.4, 0, 1)
			p.lid = 40 + 32 * k
			p.tilt = 9 * k
			p.roll = math.sin(clock * 25) * 1.5 * k -- shaking with greed
		elseif mt < tell + lunge then
			local k = (mt - (tell - 0.12)) / (0.12 + lunge)
			local dir = Vector3.new(toLocal.X, 0, toLocal.Z)
			dir = if dir.Magnitude > 0.5 then dir.Unit else Vector3.new(0, 0, -1)
			p.lunge = dir * math.sin(k * math.pi) * reach -- home space: straight at the circle
			p.hop = math.sin(k * math.pi) * 2.5
			p.lid = if k < 0.45 then 78 else 0
			p.tilt = -6
		else
			p.lid = 0
		end
	elseif move == "Coins" then
		local k = math.clamp(mt / tell, 0, 1)
		p.lid = 50 + 20 * k
		p.tilt = 12 * k
		p.roll = math.sin(clock * 30) * 2 * k
		if mt > tell - C.Coins.Fly and mt < tell then
			p.tilt = -4
			p.lid = 80
		end
	elseif move == "Slam" then
		local up = 0.55
		if mt < tell - up then
			p.hop = -0.6 * math.clamp(mt / 0.3, 0, 1)
			p.lid = 3
			p.roll = math.sin(clock * 35) * 1.5
		elseif mt < tell then
			local k = (mt - (tell - up)) / up
			p.hop = 4 * k * (1 - k) * 8
			p.lid = 30
			p.tilt = math.sin(k * math.pi * 2) * 6
		elseif mt < tell + 0.25 then
			p.hop = -0.5 * (1 - (mt - tell) / 0.25) -- squash on landing
			p.lid = 0
		end
	elseif move == "Tongue" then
		faceTo(toLocal)
		local half = math.rad(C.Tongue.Arc / 2)
		p.lid = 68
		if mt < tell then
			p.tongue = math.clamp(mt / tell, 0, 1) * 0.6
			p.tongueYaw = -half * math.clamp(mt / 0.5, 0, 1) -- winds to one side
		elseif mt < tell + 0.35 then
			local k = (mt - tell) / 0.35
			p.tongue = 1
			p.tongueYaw = -half + 2 * half * k
		elseif mt < tell + 0.7 then
			p.tongue = 1 - (mt - tell - 0.35) / 0.35
			p.tongueYaw = half
		end
	elseif move == "Open" then
		p.lid = 64 + math.sin(clock * 6) * 3
		p.tongueHang = true
		p.tilt = -4
		p.hop = math.abs(math.sin(clock * 8)) * 0.15 -- panting
		p.look = math.sin(clock * 3) * 0.3
	end
	return p
end

-- One look's parts and CFrames for this frame.
local outParts: { BasePart } = {}
local outCFs: { CFrame } = {}

-- dizzy stars after the win
local function placeStars(look: Look, bodyCF: CFrame, clock: number)
	local dizzy = look.state == "Won" and serverNow() - look.stateAt < 14
	for i, s in look.stars do
		s.Transparency = if dizzy then 0 else 1
		local a = clock * 3 + i * math.pi * 2 / 3
		table.insert(outParts, s)
		table.insert(outCFs, bodyCF * CFrame.new(math.cos(a) * 3.2, Shape.Height + 1.2 + math.sin(clock * 5 + i) * 0.3, math.sin(a) * 3.2) * CFrame.Angles(0, -a, 0))
	end
end

local function place(look: Look, home: CFrame, t: number, clock: number, dt: number)
	local m = look.model
	-- state / move / mood / health changes
	local state = str(m, "State")
	if state ~= look.state then
		look.state = state
		look.stateAt = t
		if state == "Won" then
			Audio.Play("Sparkle", home.Position)
		end
	end
	local moveAt = num(m, "MoveAt", 0)
	if moveAt ~= look.moveAt then
		look.moveAt = moveAt
		if state == "Fight" then
			onNewMove(look, str(m, "Move"), num(m, "MoveTell", 1), home)
		end
	end
	local moodAt = num(m, "MoodAt", 0)
	if moodAt ~= look.moodAt then
		look.moodAt = moodAt
		if state == "Fight" then
			onNewMood(look, str(m, "Mood"), home)
		end
	end
	local hp = num(m, "Health", 0)
	if hp < look.lastHp then
		look.wobbleAt = t
		look.hitAt = os.clock()
	end
	look.lastHp = hp
	local phase = num(m, "Phase", 1)
	if phase > look.phase and m == myLid() then
		EdgeWarn.Pulse(RED, 2)
	end
	look.phase = phase

	local p = pose(look, home, t, clock)
	look.lidAngle = damp(look.lidAngle, p.lid, if p.lid < look.lidAngle then 26 else 14, dt)
	look.yaw = damp(look.yaw, p.yaw or 0, 8, dt)
	local w = t - look.wobbleAt
	local wobble = if w < 0.6 then math.sin(w * 30) * 7 * (1 - w / 0.6) else 0
	local bodyCF = home
		* CFrame.new(p.shuffle + p.lunge.X, p.hop, p.lunge.Z)
		* CFrame.Angles(0, look.yaw, 0)
		* CFrame.Angles(math.rad(p.tilt), 0, math.rad(p.roll + wobble))
	trySkin(look, clock)
	if look.skin then
		skinClip(look, t, clock)
		table.insert(outParts, look.anchor)
		table.insert(outCFs, bodyCF * CFrame.new(look.skinOffset))
		placeStars(look, bodyCF, clock)
		return
	end
	table.insert(outParts, look.body)
	table.insert(outCFs, bodyCF * REST_BODY)
	local open = look.lidAngle
	table.insert(outParts, look.lid)
	table.insert(outCFs, bodyCF * HINGE * CFrame.Angles(math.rad(open - C.LidRest), 0, 0) * HINGE_INV * REST_LID)
	-- tongue: hidden while the lid is low; hangs out when wide open; points forward and stretches for the lash
	local showTongue = open > 20 or p.tongue > 0.02
	look.tongue.Transparency = if showTongue then 0 else 1
	local stretch = 1 + 0.9 * p.tongue
	look.tongueMesh.Scale = Vector3.one * (Shape.Scale * stretch)
	local hang = if p.tongueHang then math.sin(clock * 4) * 0.12 else 0
	table.insert(outParts, look.tongue)
	table.insert(outCFs, bodyCF * CFrame.new(Shape.Mouth) * CFrame.Angles(0, p.tongueYaw, 0) * CFrame.Angles(math.rad(85) * p.tongue + hang, 0, 0) * CFrame.new(TONGUE_OFF * stretch))
	-- eyes in the gap under the lid
	local angry = look.phase >= 3
	for i, e in look.eyes do
		local side = if i == 1 then -1 else 1
		local on = p.eyes and open > 5
		e.Transparency = if on then 0 else 1
		e.Color = if angry then EYE_ANGRY else EYE
		look.pupils[i].Transparency = e.Transparency
		local eyeCF = bodyCF * CFrame.new(Shape.Mouth + Vector3.new(side * Shape.BodySize.X * 0.2, 0.6, 1.2))
		table.insert(outParts, e)
		table.insert(outCFs, eyeCF)
		table.insert(outParts, look.pupils[i])
		table.insert(outCFs, eyeCF * CFrame.new(p.look * 0.3, 0, -0.5))
	end
	placeStars(look, bodyCF, clock)
	-- the server's keyhole rides along with the body here (the server keeps it at the rest pose)
	local key = look.keyhole
	if key and key.Parent then
		table.insert(outParts, key)
		table.insert(outCFs, bodyCF * CFrame.new(Shape.Keyhole))
	end
end

local function stepFills(t: number)
	for f in fills do
		if not f.Parent then
			fills[f] = nil
			continue
		end
		local k = math.clamp((t - num(f, "Start", t)) / math.max(0.05, num(f, "Length", 1)), 0, 1)
		local full = f:GetAttribute("FullSize")
		if typeof(full) ~= "Vector3" then
			continue
		end
		if f:GetAttribute("Grow") == "Strip" then
			local base = f:GetAttribute("Base")
			local len = math.max(0.2, full.Z * k)
			f.Size = Vector3.new(full.X, full.Y, len)
			if typeof(base) == "CFrame" then
				f.CFrame = base * CFrame.new(0, 0, -len / 2)
			end
		else
			local d = math.max(0.4, full.Y * k)
			f.Size = Vector3.new(full.X, d, d)
		end
		f.Transparency = if k > 0.85 then 0.1 + math.abs(math.sin(t * 20)) * 0.3 else 0.35 -- flashes just before it lands
	end
end

local frame = 0
RunService.RenderStepped:Connect(function(dt: number)
	frame += 1
	local t = serverNow()
	stepCoins(t)
	stepFills(t)
	local lite = workspace:GetAttribute("LiteMode") == true
	if lite and frame % C.LiteEvery ~= 0 then
		return
	end
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local clock = os.clock()
	table.clear(outParts)
	table.clear(outCFs)
	for _, look in looks do
		local home = look.model:GetAttribute("Home")
		if typeof(home) == "CFrame" and (home.Position - camPos).Magnitude <= C.DrawRange then
			place(look, home, t, clock, if lite then dt * C.LiteEvery else dt)
		end
	end
	if #outParts > 0 then
		workspace:BulkMoveTo(outParts, outCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- After the Animator has posed the skin this frame: the lid (jaw) from the pose, and the keyhole rides the Body bone.
local LID_SIGN = (C :: any).LookLidSign or -1
local LID_REST = (C :: any).LookRestOpen or 20
RunService.Heartbeat:Connect(function()
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	for model, look in looks do
		local home = model:GetAttribute("Home")
		if not look.skin or typeof(home) ~= "CFrame" or (home.Position - camPos).Magnitude > C.DrawRange then
			continue
		end
		local lb = look.lidBone
		if lb then
			lb.Transform = CFrame.Angles(LID_SIGN * math.rad(look.lidAngle - LID_REST), 0, 0)
		end
		local key = look.keyhole
		if not (key and key.Parent) then
			local k = model:FindFirstChild("Keyhole") -- (streamed in after the look was made)
			key = if k and k:IsA("BasePart") then k else nil
			look.keyhole = key
		end
		local bb = look.bodyBone
		if key and bb then
			key.CFrame = bb.TransformedWorldCFrame * look.keyOffset
			-- the server's keyhole light, softer on this screen: full strength it washes the wood chest out to pink
			local light = key:FindFirstChildWhichIsA("PointLight")
			if light and light.Range > 9 then
				light.Range, light.Brightness = 9, 1.4
			end
		end
	end
end)

-- Hitting -------------------------------------------------------------------------------------------------------------

local function tryHit(): boolean
	local lid = myLid()
	local r = myRoot()
	local body = lid and lid:FindFirstChild("Body")
	if not lid or not r or not body or not body:IsA("BasePart") or lid:GetAttribute("State") ~= "Fight" then
		return false
	end
	if (r.Position - body.Position).Magnitude > C.BonkRange + 3 then
		return false
	end
	remote:FireServer("Hit")
	return true
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		tryHit()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		-- a click/tap right on the glowing keyhole hits it too
		local lid = myLid()
		local key = lid and lid:FindFirstChild("Keyhole")
		local cam = workspace.CurrentCamera
		if key and key:IsA("BasePart") and cam and key:GetAttribute("Open") == true then
			local s, on = cam:WorldToViewportPoint(key.Position)
			if on and (Vector2.new(s.X, s.Y) - Vector2.new(input.Position.X, input.Position.Y)).Magnitude < 80 then
				tryHit()
			end
		end
	end
end)

HudBus.RegisterAction("BigLidHit", function(down: boolean)
	if down then
		tryHit()
	end
end)

-- Server cues -----------------------------------------------------------------------------------------------------------

remote.OnClientEvent:Connect(function(action: string, a: any, b: any, c: any)
	if action == "Push" and typeof(a) == "Vector3" then
		local r = if Config.PLAYER_KNOCKBACK then myRoot() else nil -- hits never push you (Config.PLAYER_KNOCKBACK)
		if r then
			r.AssemblyLinearVelocity = a
		end
	elseif action == "Bonk" and typeof(a) == "Vector3" then
		sparks(a, Color3.fromRGB(255, 230, 120), 16)
		Audio.Play("Clang", a, 0.85 + math.random() * 0.2)
		local lid = myLid()
		local look = lid and looks[lid]
		if look then
			look.wobbleAt = serverNow() - 0.35 -- a small shiver, not the big hurt wobble
		end
	elseif action == "Coins" and typeof(a) == "Vector3" and typeof(b) == "table" and typeof(c) == "number" then
		local fly = C.Coins.Fly
		for _, spot in b do
			if typeof(spot) == "Vector3" then
				for _ = 1, 3 do
					local jitter = Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1) * 1.5
					throwCoin(a, spot + jitter, c - fly + math.random() * 0.08, fly)
				end
			end
		end
	elseif action == "Loot" and typeof(a) == "Vector3" and typeof(b) == "table" then
		Audio.Play("Coin", a)
		local i = 0
		for item, n in b do
			if typeof(item) == "string" and typeof(n) == "number" then
				i += 1
				local at = a + Vector3.new(math.cos(i * 1.9) * 2.5, i * 0.4, math.sin(i * 1.9) * 2.5)
				task.delay(i * 0.25, function()
					ItemPop.Show(item, at, n)
				end)
			end
		end
	end
end)
