--!strict
-- Big Yellow's look and the fight on this screen (BigYellowService; Config.BIG_YELLOW; story.md "Big Yellow"). Looks
-- only: the server decides every move and every hit. The look is the rigged Blender school-bus hermit crab
-- (BLENDER_MODELS.BigYellow; art/blender/scripts/real/bigyellow.py + ranim.py bus clips) welded to an anchor that
-- follows the server's hit box; until it has loaded (or if it never does) a simple block bus is drawn.
--   * clips per server State / Move: Sleep (tucked in, a little snore), Walk, Charge, Attack (Claw Grab: the front
--     door folds, the claw swings), Spin (STOP arm out), Hide (doors slam), Weak (back door open, belly out,
--     panting), Roar / Phase, Hit (a flinch on every hit), Death. The strike in each clip lands with the server's.
--   * headlights: on when awake, flash twice before a charge, red when angry; a soft pink glow on the open belly.
--   * honks (the boat horn pitched up), clang sparks on the metal, the shove, the loot pop.
-- Hit = V, the mobile Hit button (HudBus "BigYellowHit" from MobileHud) or a click / tap on the open belly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local Audio = require(script.Parent:WaitForChild("Audio")) :: any
local ItemPop = require(script.Parent:WaitForChild("ItemPop")) :: any
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local C = (Config :: any).BIG_YELLOW
if not C or not C.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BigYellow") :: RemoteEvent
local root = workspace:WaitForChild("BigYellows")

local LIGHT = Color3.fromRGB(255, 236, 170)
local ANGRY = Color3.fromRGB(255, 60, 40)
local PINK = Color3.fromRGB(255, 140, 150)
local DRAW_RANGE = 600
local BODY_OFFSET: Vector3 = C.BodyOffset
local HEADLIGHTS = { Vector3.new(-2.6, 4.5, -15.7), Vector3.new(2.6, 4.5, -15.7) }

local lookFolder = Instance.new("Folder")
lookFolder.Name = "BigYellowLooks"
lookFolder.Parent = workspace

local function serverNow(): number
	return workspace:GetServerTimeNow()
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
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function myRoot(): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

type Look = {
	model: Model, -- the server's BigYellow model
	holder: Model, -- this client's look
	anchor: Part,
	fallback: { [Part]: CFrame }, -- block-bus parts and their CFrame from home
	heads: { Part },
	lights: { SpotLight },
	glow: PointLight,
	skin: BlenderSkin.Skin?,
	skinTry: number,
	skinOffset: Vector3,
	home: CFrame?,
	clipWant: string?,
	clipEnded: boolean,
	health: number,
	hitAt: number,
	flashAt: number,
}

local looks: { [Model]: Look } = {}

local function build(m: Model): Look
	local holder = Instance.new("Model")
	holder.Name = "BigYellowLook"
	local raftName = m:GetAttribute("RaftName")
	if typeof(raftName) == "string" then
		holder:SetAttribute("RaftName", raftName)
		holder:SetAttribute("BossFightRaft", raftName)
	end
	local anchor = plain(holder, "Anchor", Vector3.new(1, 1, 1), LIGHT, Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	-- the block bus (until the Blender model loads)
	local fallback: { [Part]: CFrame } = {}
	local function fb(name: string, size: Vector3, at: CFrame, color: Color3, mat: Enum.Material?)
		local p = plain(holder, name, size, color, mat or Enum.Material.SmoothPlastic)
		fallback[p] = at
	end
	local YEL = Color3.fromRGB(246, 176, 18)
	fb("Box", Vector3.new(8.4, 6.8, 22.6), CFrame.new(0, 6.1, 1.8), YEL)
	fb("Hood", Vector3.new(7.2, 3.2, 5.6), CFrame.new(0, 4.3, -12.4), YEL)
	fb("WindowsL", Vector3.new(0.2, 2.4, 20), CFrame.new(-4.25, 7.6, 2), Color3.fromRGB(30, 36, 40), Enum.Material.Glass)
	fb("WindowsR", Vector3.new(0.2, 2.4, 20), CFrame.new(4.25, 7.6, 2), Color3.fromRGB(30, 36, 40), Enum.Material.Glass)
	fb("Stripe", Vector3.new(8.6, 0.35, 22.8), CFrame.new(0, 4.75, 1.8), Color3.fromRGB(25, 25, 25))
	fb("Claw", Vector3.new(2.4, 2.2, 5), CFrame.new(5.6, 5.4, -13.6), Color3.fromRGB(230, 90, 40))
	fb("Under", Vector3.new(7, 2.6, 24), CFrame.new(0, 1.6, 0), Color3.fromRGB(220, 110, 60))
	-- headlights (also on the Blender model: these parts are glass discs at its lamp holes)
	local heads, lights = {}, {}
	for i, at in HEADLIGHTS do
		local h = plain(holder, "Headlight" .. i, Vector3.new(0.3, 1.5, 1.5), LIGHT, Enum.Material.Neon, Enum.PartType.Cylinder)
		h.Transparency = 0.2
		fallback[h] = CFrame.new(at) * CFrame.Angles(0, math.rad(90), 0)
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Right
		s.Angle = 56
		s.Range = 64
		s.Brightness = 5
		s.Color = LIGHT
		s.Shadows = false
		s.Parent = h
		table.insert(heads, h)
		table.insert(lights, s)
	end
	local belly = m:FindFirstChild("Belly")
	local glow = Instance.new("PointLight")
	glow.Color = PINK
	glow.Range = 9
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = if belly then belly else anchor
	holder.Parent = lookFolder
	return {
		model = m, holder = holder, anchor = anchor, fallback = fallback, heads = heads, lights = lights, glow = glow,
		skin = nil, skinTry = 0, skinOffset = Vector3.zero, home = nil, clipWant = nil, clipEnded = false,
		health = num(m, "Health", 0), hitAt = -10, flashAt = -10,
	}
end

-- The Blender bus (Config.BIG_YELLOW.Look in BLENDER_MODELS): tried once a second until BlenderModels loaded it.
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
	if size.Y <= 0 or not (rootBone and rootBone:IsA("Bone")) then
		return
	end
	local cf = look.anchor.CFrame
	local scale = (C.BusLength or 30) / 30
	local skin = BlenderSkin.Attach(C.Look, look.anchor, cf, cf, size * scale, nil)
	if not skin then
		return
	end
	look.skinOffset = (mid.Position - rootBone.WorldPosition) * scale -- the template faces -Z; its Root bone is the home point
	if skin.clips then
		for _, n in { "Weak", "Sleep", "Charge", "Walk", "Idle" } do
			local tr = skin.clips[n]
			if tr then
				tr.Looped = true
			end
		end
	end
	look.skin = skin
	for p in look.fallback do
		if not string.find(p.Name, "Headlight") then
			p.Transparency = 1
		end
	end
	look.clipWant = nil
end

-- Server state -> the skin's clip.
local function skinClip(look: Look, now: number)
	local skin = look.skin
	local clips = skin and skin.clips
	if not (skin and clips) then
		return
	end
	local m = look.model
	local state = str(m, "State")
	local move = str(m, "Move")
	local t = serverNow()
	local mt = t - num(m, "MoveAt", 0)
	local tell = math.max(0.3, num(m, "MoveTell", 1))
	local want, speed, key = "Idle", 1, ""
	if state == "Won" or state == "Gone" then
		want = if move == "Walk" then "Walk" else "Death"
	elseif state == "Sleep" then
		want = if move == "Flinch" then "Hit" elseif move == "Walk" then "Walk" else "Sleep"
	elseif state == "Roam" then
		want = if move == "Walk" then "Walk" elseif move == "Roar" and mt < 2 then "Roar" else "Idle"
		speed = if want == "Walk" then 0.7 else 1
	elseif state == "Intro" then
		want = "Roar"
	elseif now - look.hitAt < 0.45 and move ~= "Hide" and move ~= "Hidden" then
		want, key = "Hit", tostring(look.hitAt)
	elseif move == "ChargeTell" then
		want, speed = "Roar", 1.2 / tell
	elseif move == "Charge" then
		want = "Charge"
	elseif move == "Weak" then
		want = "Weak"
	elseif move == "GrabTell" or (move == "Grab" and mt < 0.8) then
		want = "Attack" -- the claw strike sits about 0.55 into the clip: stretch the wind-up over the tell
		speed = if move == "GrabTell" then 0.55 / (tell + 0.05) else 1
	elseif move == "SpinTell" then
		want = "Idle"
	elseif move == "Spin" then
		want, speed = "Spin", 1.2 / math.max(0.4, tell)
	elseif move == "Hide" or move == "Hidden" then
		want = "Hide"
	elseif move == "Roar" then
		want = if clips.Phase then "Phase" else "Roar"
	elseif move == "Walk" then
		want = "Walk"
	end
	if not clips[want] then
		want = if clips.Idle then "Idle" else want
	end
	local tag = want .. key .. (if want == "Attack" then "" else tostring(num(m, "MoveAt", 0)))
	if tag ~= look.clipWant then
		local restart = look.clipWant == nil or string.sub(look.clipWant, 1, #want) ~= want or want == "Hit" or want == "Roar"
			or want == "Spin" or want == "Phase"
		look.clipWant = tag
		look.clipEnded = false
		BlenderSkin.Play(skin, want, restart)
		local tr = clips[want]
		if tr then
			tr:AdjustSpeed(speed)
		end
	else
		local tr = clips[want]
		if tr and want == "Hide" and tr.Length > 0 and tr.TimePosition >= tr.Length * 0.9 then
			tr:AdjustSpeed(0) -- hold the shut-in pose while it hides
		elseif not look.clipEnded and want ~= "Death" and tr and not tr.Looped and tr.Length > 0 and not tr.IsPlaying then
			look.clipEnded = true
			BlenderSkin.Play(skin, "Idle", true)
		end
	end
end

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

local outParts: { BasePart } = {}
local outCFs: { CFrame } = {}

local function poseLook(look: Look, dt: number, now: number)
	local m = look.model
	local body = m:FindFirstChild("Body")
	if not (body and body:IsA("BasePart")) then
		return
	end
	local target = body.CFrame * CFrame.new(-BODY_OFFSET)
	look.home = if look.home then (look.home :: CFrame):Lerp(target, math.min(1, dt * 14)) else target
	local home = look.home :: CFrame
	local state = str(m, "State")
	local hp = num(m, "Health", 0)
	if hp < look.health and state == "Fight" then
		look.hitAt = now
	end
	look.health = hp
	-- a small rock when hit, a slow breath asleep
	local h = now - look.hitAt
	local rock = if h < 0.5 then math.sin(h * 28) * 0.04 * (1 - h / 0.5) else 0
	local bodyCF = home * CFrame.Angles(0, 0, rock)
	trySkin(look, now)
	if look.skin then
		skinClip(look, now)
		table.insert(outParts, look.anchor)
		table.insert(outCFs, bodyCF * CFrame.new(look.skinOffset))
	end
	for p, rel in look.fallback do
		if look.skin == nil or string.find(p.Name, "Headlight") then
			table.insert(outParts, p)
			table.insert(outCFs, bodyCF * rel)
		end
	end
	-- headlights: on while awake, two flashes before a charge, red when angry
	local on = m:GetAttribute("Lights") == true and state ~= "Gone"
	local f = now - look.flashAt
	if f < 0.8 then
		on = (f % 0.4) < 0.2 -- flash, flash
	end
	local col = if m:GetAttribute("Angry") == true then ANGRY else LIGHT
	for i, hp2 in look.heads do
		hp2.Color = col
		hp2.Transparency = if on then 0.15 else 0.85
		look.lights[i].Enabled = on
		look.lights[i].Color = col
		look.lights[i].Brightness = if f < 0.8 then 6 else 3
	end
	-- the open belly: a soft pink glow (kept dim so it doesn't wash out the skin)
	local belly = m:FindFirstChild("Belly")
	local open = belly and belly:GetAttribute("Open") == true
	look.glow.Brightness = if open then 0.9 + math.sin(now * 6) * 0.3 else 0
end

local function track(m: Instance)
	if m:IsA("Model") and m.Name == "BigYellow" and not looks[m] then
		looks[m] = build(m)
	end
end

local function scan(lair: Instance)
	for _, c in lair:GetChildren() do
		track(c)
	end
	lair.ChildAdded:Connect(track)
end
for _, lair in root:GetChildren() do
	scan(lair)
end
root.ChildAdded:Connect(scan)

RunService.RenderStepped:Connect(function(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	table.clear(outParts)
	table.clear(outCFs)
	for m, look in looks do
		if not m.Parent then
			look.holder:Destroy()
			if look.skin then
				look.skin.model:Destroy()
			end
			looks[m] = nil
			continue
		end
		local body = m:FindFirstChild("Body")
		local drawn = body ~= nil and body:IsA("BasePart") and (body.Position - cam.CFrame.Position).Magnitude <= DRAW_RANGE
		if look.holder.Parent ~= (if drawn then lookFolder else nil) then
			look.holder.Parent = if drawn then lookFolder else nil
			if look.skin then
				look.skin.model.Parent = if drawn then lookFolder else nil
			end
		end
		if drawn then
			poseLook(look, dt, now)
		end
	end
	if #outParts > 0 then
		workspace:BulkMoveTo(outParts, outCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- Hitting ---------------------------------------------------------------------------------------------------------------

local function tryHit(): boolean
	local r = myRoot()
	if not r then
		return false
	end
	for m in looks do
		local body = m:FindFirstChild("Body")
		local state = str(m, "State")
		if body and body:IsA("BasePart") and (state == "Fight" or state == "Sleep") then
			local rel = body.CFrame:PointToObjectSpace(r.Position)
			local half = body.Size / 2 + Vector3.new(C.HitRange, C.HitRange, C.HitRange)
			if math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z then
				remote:FireServer("Hit")
				return true
			end
		end
	end
	return false
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V then
		tryHit()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local cam = workspace.CurrentCamera
		for m in looks do
			local belly = m:FindFirstChild("Belly")
			if cam and belly and belly:IsA("BasePart") and belly:GetAttribute("Open") == true then
				local s, on = cam:WorldToViewportPoint(belly.Position)
				if on and (Vector2.new(s.X, s.Y) - Vector2.new(input.Position.X, input.Position.Y)).Magnitude < 90 then
					tryHit()
					return
				end
			end
		end
	end
end)

HudBus.RegisterAction("BigYellowHit", function(down: boolean)
	if down then
		tryHit()
	end
end)

-- Server cues -----------------------------------------------------------------------------------------------------------

local function honk(at: Vector3, pitch: number, times: number?)
	for i = 1, times or 1 do
		task.delay((i - 1) * 0.45, function()
			Audio.Play("Horn", at, pitch)
		end)
	end
end

remote.OnClientEvent:Connect(function(action: string, a: any, b: any)
	if action == "Push" and typeof(a) == "Vector3" then
		local r = if Config.PLAYER_KNOCKBACK then myRoot() else nil -- hits never push you (Config.PLAYER_KNOCKBACK)
		if r then
			r.AssemblyLinearVelocity = a
		end
	elseif action == "Fx" and typeof(a) == "string" then
		local at = if typeof(b) == "Vector3" then b else nil
		if a == "Honk" then
			honk(at or Vector3.zero, 1.55)
		elseif a == "Toot" then
			honk(at or Vector3.zero, 2.1)
		elseif a == "Blare" then
			honk(at or Vector3.zero, 1.25, 2)
		elseif a == "Sad" then
			honk(at or Vector3.zero, 0.75)
		elseif a == "Flash" then
			for _, look in looks do
				look.flashAt = os.clock()
			end
		elseif a == "Clang" and at then
			sparks(at, Color3.fromRGB(255, 230, 120), 16)
			Audio.Play("Clang", at, 0.8 + math.random() * 0.2)
		elseif a == "Slam" and at then
			Audio.Play("HitMetal", at, 0.7)
		elseif a == "Thud" and at then
			Audio.Play("BossImpact", at)
		end
	elseif action == "Won" and typeof(a) == "table" and typeof(b) == "Vector3" then
		Audio.Play("Coin", b)
		local i = 0
		for item, n in a do
			if typeof(item) == "string" and typeof(n) == "number" then
				i += 1
				local at = b + Vector3.new(math.cos(i * 1.9) * 2.5, i * 0.4, math.sin(i * 1.9) * 2.5)
				task.delay(i * 0.25, function()
					ItemPop.Show(item, at, n)
				end)
			end
		end
	end
end)
