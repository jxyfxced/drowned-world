--!strict
-- The fire bosses' look and feel on this client (FireBossService; Config FIRE_BOSSES; story.md "The fire bosses").
--   * Look: the Blender model (BlenderSkin template Config.BLENDER_MODELS[def.Model], bones posed by BoneRig with the
--     boss's profile) welded on the server's invisible "Body" box; until that model is loaded, a stand-in built from
--     parts (a green lizard under a paper dragon head / a grey heron-wyvern) so the fight is always readable.
--   * Fire: flames out of the mouth on a Breath / Spit, a smoke-machine puff, fire on the tank in the last phase.
--   * Throws: beads or burning fuel arc from the boss to each warned circle and land when the hit happens.
--   * The switch: a white flash on the screen when the runway lights blaze (Scorchbill) / a hiss when the gas goes off.
--   * Hits: V, a weapon click (LastSwing) or the phone / controller Hit (HudBus "Swing") on your own crew's boss.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local HudBus = require(script.Parent:WaitForChild("HudBus"))
local ItemPop = require(script.Parent:WaitForChild("ItemPop"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))
local BoneRig = require(script.Parent:WaitForChild("BoneRig"))

local F = Config.FIRE_BOSSES
if not F.Enabled then
	return
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FireBoss") :: RemoteEvent
local rafts = workspace:WaitForChild("Rafts")

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function crewRaftName(): string?
	local leaderId = player:GetAttribute("CrewLeaderId")
	local raft = (if typeof(leaderId) == "number" then rafts:FindFirstChild(`Raft_{leaderId}`) else nil)
		or rafts:FindFirstChild(`Raft_{player.UserId}`)
	return raft and raft.Name
end

local function myRoot(): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Screen bits ------------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FireBoss"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local white = Instance.new("Frame")
white.Name = "Flash"
white.Size = UDim2.fromScale(1, 1)
white.BackgroundColor3 = Color3.fromRGB(255, 252, 230)
white.BackgroundTransparency = 1
white.BorderSizePixel = 0
white.Parent = gui

local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, Config.DAY_PILL_TOP + 110)
toast.Size = UDim2.fromOffset(520, 44)
toast.BackgroundTransparency = 1
toast.TextColor3 = Color3.fromRGB(255, 210, 140)
toast.TextStrokeTransparency = 0.2
toast.Font = Enum.Font.LuckiestGuy
toast.TextSize = 30
toast.Visible = false
toast.Parent = gui

local toastToken = 0
local function show(text: string, seconds: number)
	toastToken += 1
	local my = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(seconds, function()
		if toastToken == my then
			toast.Visible = false
		end
	end)
end

local function flash(strength: number)
	white.BackgroundTransparency = 1 - strength
	TweenService:Create(white, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
end

-- Little effects ---------------------------------------------------------------------------------------------------

local fxFolder = Instance.new("Folder")
fxFolder.Name = "FireBossFx"
fxFolder.Parent = workspace

local function fxPart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Neon
	if shape then
		p.Shape = shape
	end
	p.Parent = fxFolder
	return p
end

-- A burst of flame along a direction (a breath), from `from`, `length` long, lasting `seconds`.
local function flames(from: Vector3, dir: Vector3, length: number, seconds: number, teal: boolean?)
	local cf = CFrame.lookAt(from, from + dir)
	local holder = fxPart(Vector3.new(1, 1, 1), cf, Color3.new(1, 0.5, 0.1))
	holder.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = if teal -- Specimen X: teal lab plasma
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 255, 250)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(80, 230, 210)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 70, 90)),
		})
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 160)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 140, 40)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 40, 30)),
		})
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(length / 40, length / 32)
	e.Speed = NumberRange.new(34, 42)
	e.SpreadAngle = Vector2.new(18, 18)
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 160
	e.LightEmission = 0.8
	e.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = if teal then Color3.fromRGB(80, 230, 210) else Color3.fromRGB(255, 150, 60)
	light.Range = 24
	light.Brightness = 3
	light.Parent = holder
	Audio.Play("Whoosh", from, 0.7)
	task.delay(seconds, function()
		e.Enabled = false
		light.Enabled = false
		task.delay(1.5, function()
			holder:Destroy()
		end)
	end)
end

local function puff(at: Vector3, color: Color3, n: number)
	local holder = fxPart(Vector3.new(1, 1, 1), CFrame.new(at), color)
	holder.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Rate = 0
	e.Parent = holder
	e:Emit(n)
	task.delay(3, function()
		holder:Destroy()
	end)
end

-- Something thrown in an arc: beads (bright, bouncing) or a burning fuel blob.
local BEADS = { Color3.fromRGB(150, 60, 190), Color3.fromRGB(60, 180, 80), Color3.fromRGB(250, 200, 40) }
local function lob(from: Vector3, to: Vector3, landAt: number, kind: string)
	local fly = math.max(0.25, landAt - serverNow())
	local isBeads = kind == "Beads"
	local color = if isBeads then BEADS[math.random(1, #BEADS)] else Color3.fromRGB(255, 130, 30)
	local p = fxPart(Vector3.new(1.2, 1.2, 1.2), CFrame.new(from), color, Enum.Material.Neon, Enum.PartType.Ball)
	if not isBeads then
		local fire = Instance.new("Fire")
		fire.Size = 3
		fire.Heat = 6
		fire.Parent = p
	end
	local t0 = os.clock()
	local h = math.max(8, (to - from).Magnitude * 0.35)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / fly, 0, 1)
		local pos = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * h, 0)
		p.CFrame = CFrame.new(pos)
		if a >= 1 then
			conn:Disconnect()
			p:Destroy()
			if isBeads then
				Audio.Play("Clang", to, 1.5)
				for i = 1, 4 do -- a scatter of beads that stay a moment
					local b = fxPart(Vector3.new(0.4, 0.4, 0.4), CFrame.new(to + Vector3.new(math.random() * 3 - 1.5, 0.2, math.random() * 3 - 1.5)), BEADS[(i % 3) + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
					task.delay(4, function()
						b:Destroy()
					end)
				end
			else
				Audio.Play("Whoosh", to, 1.2)
				puff(to, Color3.fromRGB(80, 70, 66), 8)
			end
		end
	end)
end

-- The look ---------------------------------------------------------------------------------------------------------

type Look = {
	boss: Model,
	key: string,
	skin: BlenderSkin.Skin?,
	stand: Model?,
	head: BasePart?, -- where the mouth is (fire comes out here)
	shell: BasePart?, -- Big Mardi's paper head (tips up when the weak spot opens)
	wings: { BasePart },
	lastMove: number,
	tankFire: BasePart?,
	clips: { [string]: AnimationTrack }?,
	clipNow: string?,
}

local looks: { [Model]: Look } = {}

local function weldTo(body: BasePart, p: BasePart, cf: CFrame)
	p.Anchored = false
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Massless = true
	p.CFrame = cf
	local w = Instance.new("Weld")
	w.Part0 = body
	w.Part1 = p
	w.C0 = body.CFrame:ToObjectSpace(cf)
	w.Parent = p
end

local function standPart(m: Model, body: BasePart, name: string, size: Vector3, rel: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	weldTo(body, p, body.CFrame * rel)
	p.Parent = m
	return p
end

-- Stand-in looks (only until the Blender model is loaded). Body box sizes: Config FIRE_BOSSES[key].BodySize.
local function mardiStand(m: Model, body: BasePart, look: Look)
	local S = body.Size
	local OLIVE = Color3.fromRGB(84, 88, 52)
	local floor = -S.Y / 2
	-- the float deck with gold trim and wheels
	standPart(m, body, "Deck", Vector3.new(S.X, 1.2, S.Z), CFrame.new(0, floor + 1.4, 0), Color3.fromRGB(120, 50, 140), Enum.Material.SmoothPlastic)
	standPart(m, body, "Trim", Vector3.new(S.X + 0.3, 0.4, S.Z + 0.3), CFrame.new(0, floor + 2.1, 0), Color3.fromRGB(240, 190, 60), Enum.Material.Metal)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			standPart(m, body, "Wheel", Vector3.new(0.8, 2, 2), CFrame.new(x * S.X / 2, floor + 1, z * S.Z * 0.35), Color3.fromRGB(40, 40, 40), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		end
	end
	-- the monitor lizard lying on it
	standPart(m, body, "Lizard", Vector3.new(4.5, 3, 11), CFrame.new(0, floor + 3.6, 0), OLIVE, Enum.Material.Slate)
	standPart(m, body, "Tail", Vector3.new(1.6, 1.4, 10), CFrame.new(0, floor + 3, S.Z / 2 + 3), OLIVE, Enum.Material.Slate)
	look.head = standPart(m, body, "Head", Vector3.new(2.4, 1.8, 3.6), CFrame.new(0, floor + 4.4, -S.Z / 2 - 1), OLIVE, Enum.Material.Slate)
	-- the paper dragon head over it (the shell) and the propane tank behind
	look.shell = standPart(m, body, "Shell", Vector3.new(5.5, 4.5, 6), CFrame.new(0, floor + 6.5, -S.Z / 2 + 1), Color3.fromRGB(70, 170, 80), Enum.Material.Fabric)
	standPart(m, body, "Tank", Vector3.new(4, 2.2, 2.2), CFrame.new(0, floor + 5, S.Z / 2 - 3) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(230, 230, 225), Enum.Material.Metal, Enum.PartType.Cylinder)
end

local function scorchStand(m: Model, body: BasePart, look: Look)
	local S = body.Size
	local GREY = Color3.fromRGB(120, 132, 146)
	standPart(m, body, "Torso", Vector3.new(S.X * 0.6, S.Y * 0.5, S.Z * 0.8), CFrame.new(0, 0, 0), Color3.fromRGB(96, 110, 84), Enum.Material.Slate)
	standPart(m, body, "Chest", Vector3.new(S.X * 0.45, S.Y * 0.4, 1), CFrame.new(0, 0.5, -S.Z * 0.4), Color3.fromRGB(230, 226, 214), Enum.Material.Fabric)
	standPart(m, body, "Neck", Vector3.new(1, 4, 1), CFrame.new(0, S.Y * 0.35, -S.Z * 0.42) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(220, 220, 214), Enum.Material.Fabric)
	look.head = standPart(m, body, "Head", Vector3.new(1.3, 1.2, 1.8), CFrame.new(0, S.Y * 0.6, -S.Z * 0.5), Color3.fromRGB(240, 240, 236), Enum.Material.Fabric)
	standPart(m, body, "Bill", Vector3.new(0.5, 0.5, 3.2), CFrame.new(0, S.Y * 0.58, -S.Z * 0.5 - 2.4), Color3.fromRGB(230, 190, 60), Enum.Material.SmoothPlastic)
	for _, s in { -1, 1 } do
		local w = standPart(m, body, "Wing", Vector3.new(9, 0.3, 4), CFrame.new(s * (S.X * 0.3 + 4.5), 1, 0), GREY, Enum.Material.Fabric)
		table.insert(look.wings, w)
	end
	standPart(m, body, "Tail", Vector3.new(1, 1, 7), CFrame.new(0, -0.5, S.Z * 0.5 + 2.5), Color3.fromRGB(96, 110, 84), Enum.Material.Slate)
end

local function specStand(m: Model, body: BasePart, look: Look)
	-- grey-violet lab dragon: long body, neck and head, membrane wings, glowing teal throat
	local S = body.Size
	local SKIN = Color3.fromRGB(104, 98, 120)
	local TEAL = Color3.fromRGB(80, 230, 210)
	standPart(m, body, "Torso", Vector3.new(S.X * 0.6, S.Y * 0.5, S.Z * 0.55), CFrame.new(0, 0, 1), SKIN, Enum.Material.Slate)
	standPart(m, body, "Neck", Vector3.new(1.8, 1.8, 6), CFrame.new(0, S.Y * 0.25, -S.Z * 0.35) * CFrame.Angles(math.rad(25), 0, 0), SKIN, Enum.Material.Slate)
	look.head = standPart(m, body, "Head", Vector3.new(2.4, 2, 4), CFrame.new(0, S.Y * 0.42, -S.Z * 0.5), SKIN, Enum.Material.Slate)
	standPart(m, body, "Throat", Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, S.Y * 0.1, -S.Z * 0.42), TEAL, Enum.Material.Neon, Enum.PartType.Ball)
	for _, s in { -1, 1 } do
		standPart(m, body, "Eye", Vector3.new(0.4, 0.4, 0.4), CFrame.new(s * 0.9, S.Y * 0.48, -S.Z * 0.5 - 1.2), TEAL, Enum.Material.Neon, Enum.PartType.Ball)
		local w = standPart(m, body, "Wing", Vector3.new(10, 0.3, 6), CFrame.new(s * (S.X * 0.3 + 5), S.Y * 0.2, 0), Color3.fromRGB(130, 110, 140), Enum.Material.Fabric)
		table.insert(look.wings, w)
		for _, z in { -1, 1 } do
			standPart(m, body, "Leg", Vector3.new(1.2, S.Y * 0.5, 1.2), CFrame.new(s * S.X * 0.25, -S.Y * 0.25, z * S.Z * 0.2), SKIN, Enum.Material.Slate)
		end
	end
	standPart(m, body, "Tail", Vector3.new(1.4, 1.2, 9), CFrame.new(0, -0.5, S.Z * 0.5 + 3), SKIN, Enum.Material.Slate)
	standPart(m, body, "Collar", Vector3.new(2.6, 2.6, 0.5), CFrame.new(0, S.Y * 0.2, -S.Z * 0.3), Color3.fromRGB(190, 194, 200), Enum.Material.Metal)
end

-- The Blender clips (def.Clips): load them on the skin's Animator and stop the BoneRig waddle.
local function loadClips(look: Look, skin: any, ids: { [string]: number })
	local ac = skin.model:FindFirstChildWhichIsA("AnimationController", true)
	if not ac then
		ac = Instance.new("AnimationController")
		ac.Parent = skin.model
	end
	local an = ac:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	an.Parent = ac
	local tracks = {}
	for name, id in ids do
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. tostring(id)
		local ok, tr = pcall(function()
			return an:LoadAnimation(a)
		end)
		if ok and tr then
			tr.Looped = name == "Idle" or name == "Walk" or name == "Weak"
			tracks[name] = tr
		end
	end
	if next(tracks) == nil then
		return
	end
	if skin.rig then
		BoneRig.Untrack(skin.rig)
		BoneRig.Reset(skin.rig)
		skin.rig = nil
	end
	look.clips = tracks
end

local function playClip(look: Look, name: string, fade: number?, speed: number?)
	local tracks = look.clips
	local tr = tracks and tracks[name]
	if not (tracks and tr) then
		return
	end
	if look.clipNow == name and tr.IsPlaying and tr.Looped then
		return
	end
	for n, t in tracks do
		if n ~= name and t.IsPlaying then
			t:Stop(fade or 0.2)
		end
	end
	tr:Play(fade or 0.2, 1, speed or 1)
	look.clipNow = name
	if not tr.Looped then
		tr.Stopped:Once(function()
			if look.clipNow == name and look.boss:GetAttribute("State") ~= "Won" then
				playClip(look, "Idle", 0.3)
			end
		end)
	end
end

local function buildLook(boss: Model): Look?
	local key = boss:GetAttribute("Key")
	local body = boss:FindFirstChild("Body")
	if typeof(key) ~= "string" or not body or not body:IsA("BasePart") then
		return nil
	end
	local def = (F :: any)[key]
	if not def then
		return nil
	end
	local look: Look = { boss = boss, key = key, wings = {}, lastMove = 0 }
	local fit = Vector3.new(body.Size.X, body.Size.Y, def.LookLength)
	local skin = BlenderSkin.Attach(def.Model, body, body.CFrame, body.CFrame, fit, nil)
	if skin and def.Clips then
		loadClips(look, skin, def.Clips)
	end
	if skin then
		-- the bone profile for this boss (Config.BONE_RIG.Profiles[def.Profile])
		if skin.rig == nil and not look.clips then
			local rig = BoneRig.new(skin.model, def.Profile)
			if rig then
				BoneRig.Track(rig)
				skin.rig = rig
			end
		end
		look.skin = skin
		look.head = body
		if key == "BigMardi" then
			local aura = Instance.new("PointLight")
			aura.Color = Color3.fromRGB(255, 195, 70)
			aura.Range = 28
			aura.Brightness = 2.0
			aura.Shadows = false
			aura.Parent = body
		end
	else
		local m = Instance.new("Model")
		m.Name = key .. "Stand"
		if key == "BigMardi" then
			mardiStand(m, body, look)
		elseif key == "SpecimenX" then
			specStand(m, body, look)
		else
			scorchStand(m, body, look)
		end
		m.Parent = boss
		look.stand = m
	end
	return look
end

local function mouth(look: Look): (Vector3, Vector3)
	local body = look.boss:FindFirstChild("Body") :: BasePart?
	if not body then
		return Vector3.zero, -Vector3.zAxis
	end
	local def = (F :: any)[look.key]
	local at = (body.CFrame * CFrame.new(def.WeakOffset.X, def.WeakOffset.Y, def.WeakOffset.Z - 1.5)).Position
	if look.head and look.head ~= body then
		at = look.head.Position
	end
	return at, body.CFrame.LookVector
end

local CLIP_OF = { Breath = "Attack", Spit = "Attack", Beads = "Attack", Tail = "Sweep", Gust = "Sweep", Charge = "Walk",
	Dive = "Walk", Open = "Weak", Down = "Weak", Idle = "Idle" }

local function onMove(look: Look)
	local boss = look.boss
	local move = boss:GetAttribute("Move")
	if look.clips and typeof(move) == "string" and CLIP_OF[move] then
		playClip(look, CLIP_OF[move], 0.2, if move == "Charge" or move == "Dive" then 1.8 else 1)
	end
	local at = boss:GetAttribute("MoveAt")
	local tell = boss:GetAttribute("MoveTell")
	if typeof(move) ~= "string" or typeof(at) ~= "number" then
		return
	end
	look.lastMove = at
	local tellT = if typeof(tell) == "number" then tell else 0
	local mine = boss:GetAttribute("RaftName") == crewRaftName()
	if move == "Breath" then
		local def = (F :: any)[look.key].Breath
		task.delay(math.max(0, at + tellT - serverNow()), function()
			local from, dir = mouth(look)
			local to = boss:GetAttribute("MoveTo")
			if typeof(to) == "Vector3" then
				local d = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
				if d.Magnitude > 1 then
					dir = d.Unit
				end
			end
			flames(from, dir, def.Length, 0.9, look.key == "SpecimenX")
		end)
		-- the smoke machine puffs while it winds up
		local body = boss:FindFirstChild("Body") :: BasePart?
		if body then
			puff((body.CFrame * CFrame.new(0, body.Size.Y / 2, body.Size.Z / 3)).Position, Color3.fromRGB(200, 200, 210), 14)
		end
		if mine then
			show("🔥 Fire! Get to the side!", 1.4)
		end
	elseif move == "Dive" and mine then
		show("🦅 Dive! Step off the red!", 1.4)
	elseif move == "Charge" and mine then
		show("🎉 It's rolling! Move!", 1.2)
	elseif move == "Spit" then
		task.delay(math.max(0, at + tellT * 0.5 - serverNow()), function()
			local from, dir = mouth(look)
			flames(from, (dir - Vector3.new(0, 1.2, 0)).Unit, 14, 0.5, look.key == "SpecimenX")
		end)
	elseif move == "Down" then
		if look.key == "Scorchbill" then
			Audio.Play("Clang", boss:GetPivot().Position, 0.5)
		elseif look.key == "SpecimenX" then
			Audio.Play("Whoosh", boss:GetPivot().Position, 0.6) -- the coolant blasts out
			puff(boss:GetPivot().Position, Color3.fromRGB(200, 235, 255), 24)
		else
			Audio.Play("Whoosh", boss:GetPivot().Position, 0.5) -- the gas hisses out
		end
		if mine then
			show(if look.key == "Scorchbill" then "💥 She's down! Hit her chest!" elseif look.key == "SpecimenX" then "❄️ Frozen! Hit the glowing throat!" else "💥 Hit its head!", 2.5)
		end
	elseif move == "Open" and mine then
		show("✨ Hit the glow!", 1.2)
	end
end

local function stepLook(look: Look, t: number)
	local boss = look.boss
	local move = boss:GetAttribute("Move")
	local state = boss:GetAttribute("State")
	local up = boss:GetAttribute("Up") == true
	if look.skin and look.skin.rig then
		local s = "Idle"
		if state == "Won" then
			s = "Beaten"
		elseif state == "Sleep" then
			s = "Idle"
		elseif move == "Down" or move == "Open" then
			s = "Hit"
		elseif move == "Breath" or move == "Spit" or move == "Tail" or move == "Gust" or move == "Beads" then
			local at = boss:GetAttribute("MoveAt")
			local tell = boss:GetAttribute("MoveTell")
			if typeof(at) == "number" and typeof(tell) == "number" and serverNow() < at + tell then
				s = "Tell"
			else
				s = "Attack"
			end
		elseif move == "Charge" or move == "Dive" or up then
			s = "Run"
		end
		BoneRig.SetState(look.skin.rig, s)
		BoneRig.SetSpeed(look.skin.rig, if s == "Run" then 12 else 0)
	end
	-- stand-in: wings flap while she is up, the paper head tips up when the weak spot is open
	for i, w in look.wings do
		local weld = w:FindFirstChildOfClass("Weld")
		if weld then
			local side = if i == 1 then -1 else 1
			local flap = if up then math.sin(t * 9) * 0.6 else math.sin(t * 1.5) * 0.05 - 0.2
			local base = weld:GetAttribute("Base")
			if typeof(base) ~= "CFrame" then
				weld:SetAttribute("Base", weld.C0)
				base = weld.C0
			end
			weld.C0 = (base :: CFrame) * CFrame.new(-side * 4.5, 0, 0) * CFrame.Angles(0, 0, side * flap) * CFrame.new(side * 4.5, 0, 0)
		end
	end
	if look.shell then
		local weld = look.shell:FindFirstChildOfClass("Weld")
		local weak = boss:FindFirstChild("Weak")
		if weld and weak then
			local base = weld:GetAttribute("Base")
			if typeof(base) ~= "CFrame" then
				weld:SetAttribute("Base", weld.C0)
				base = weld.C0
			end
			local open = weak:GetAttribute("Open") == true
			weld.C0 = (base :: CFrame) * (if open then CFrame.new(0, 2.5, 1.5) * CFrame.Angles(math.rad(35), 0, 0) else CFrame.identity)
		end
	end
	-- the last phase: the fuel tank / propane tank burns (a fire on the arena's tank)
	local phase = boss:GetAttribute("Phase")
	local hot = state == "Fight" and typeof(phase) == "number" and phase >= #(F :: any)[look.key].Phases
	if hot and not look.tankFire then
		local arena = boss.Parent and boss.Parent:FindFirstChild("Arena")
		local tank = arena and (arena:FindFirstChild("FuelTank") or arena:FindFirstChild("GasPipe"))
		if tank and tank:IsA("BasePart") then
			local f = fxPart(Vector3.new(1, 1, 1), tank.CFrame + Vector3.new(0, tank.Size.X / 2, 0), Color3.new(1, 0.5, 0))
			f.Transparency = 1
			local fire = Instance.new("Fire")
			fire.Size = if look.key == "Scorchbill" then 16 else 6
			fire.Heat = 18
			fire.Parent = f
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 140, 60)
			light.Range = 40
			light.Brightness = 2
			light.Parent = f
			look.tankFire = f
		end
	elseif not hot and look.tankFire then
		look.tankFire:Destroy()
		look.tankFire = nil
	end
end

local function track(boss: Instance)
	if not boss:IsA("Model") or looks[boss] then
		return
	end
	task.spawn(function()
		local body = boss:WaitForChild("Body", 10)
		if not body or not boss.Parent then
			return
		end
		local look = buildLook(boss)
		if not look then
			return
		end
		looks[boss] = look
		boss:GetAttributeChangedSignal("MoveAt"):Connect(function()
			onMove(look)
		end)
		if look.clips then
			playClip(look, "Idle", 0)
			local lastHp = boss:GetAttribute("Health")
			boss:GetAttributeChangedSignal("Health"):Connect(function()
				local hp = boss:GetAttribute("Health")
				if typeof(hp) == "number" and typeof(lastHp) == "number" and hp < lastHp and look.clipNow ~= "Weak" then
					playClip(look, "Hit", 0.05)
				end
				lastHp = hp
			end)
			boss:GetAttributeChangedSignal("Phase"):Connect(function()
				if (boss:GetAttribute("Phase") or 1) > 1 then
					playClip(look, "Phase", 0.1)
				end
			end)
			boss:GetAttributeChangedSignal("State"):Connect(function()
				local st = boss:GetAttribute("State")
				if st == "Fight" then
					playClip(look, "Roar", 0.1)
				elseif st == "Won" then
					playClip(look, "Death", 0.1)
				elseif st == "Sleep" then
					playClip(look, "Idle", 0.3)
				end
			end)
		end
		boss:GetAttributeChangedSignal("Flash"):Connect(function()
			if boss:GetAttribute("RaftName") ~= crewRaftName() then
				return
			end
			local root = myRoot()
			local near = root and (root.Position - boss:GetPivot().Position).Magnitude < 120
			if near then
				flash(if look.key == "Scorchbill" then 0.8 else 0.25)
			end
		end)
		boss.AncestryChanged:Connect(function()
			if not boss:IsDescendantOf(workspace) then
				if look.skin then
					if look.skin.rig then
						BoneRig.Untrack(look.skin.rig)
					end
					look.skin.model:Destroy()
				end
				if look.tankFire then
					look.tankFire:Destroy()
				end
				looks[boss] = nil
			end
		end)
	end)
end

for _, b in CollectionService:GetTagged("FireBoss") do
	track(b)
end
CollectionService:GetInstanceAddedSignal("FireBoss"):Connect(track)

-- Specimen X's alien crew (server: FireBossService grunts, tag AlienGrunt): a slim grey alien in a silver work suit,
-- big dark eyes, a little ray gun. Bobs while it works, aims (gun glows) on ShootTell, zaps on Zap, flinches on HitAt,
-- tips over on Down.
local function gruntLook(g: Instance)
	if not g:IsA("Model") then
		return
	end
	local body = g:WaitForChild("Body", 5) :: BasePart?
	if not body then
		return
	end
	-- the Blender alien (Config BLENDER_MODELS.Alien, art/blender/scripts/real/alien.py) once it is uploaded
	local skin = BlenderSkin.Attach("Alien", body, body.CFrame, body.CFrame, body.Size, nil)
	if skin then
		g:GetAttributeChangedSignal("Down"):Connect(function()
			puff(body.Position, Color3.fromRGB(80, 230, 210), 10)
		end)
		-- the Blender clips (BLENDER_MODELS.Alien.Clips, ranim v2): idle chatter, walk, aim (Roar), hit, fall down
		if skin.clips then
			local lastPos = body.Position
			local hitAt = 0
			local conn: RBXScriptConnection
			conn = RunService.Heartbeat:Connect(function(dt)
				if not g.Parent or not skin.model.Parent then
					conn:Disconnect()
					return
				end
				local speed = (body.Position - lastPos).Magnitude / math.max(dt, 1e-3)
				lastPos = body.Position
				local h = (g:GetAttribute("HitAt") or 0) :: number
				if g:GetAttribute("Down") then
					BlenderSkin.Play(skin, "Beaten")
				elseif h ~= hitAt then
					hitAt = h
					BlenderSkin.Play(skin, "Hit", true)
				elseif serverNow() - ((g:GetAttribute("ShootTell") or 0) :: number) < 1 then
					BlenderSkin.Play(skin, "Attack")
				else
					BlenderSkin.Play(skin, if speed > 0.5 then "Walk" else "Idle")
				end
			end)
		end
		return
	end
	local m = Instance.new("Model")
	m.Name = "Look"
	local SKIN = Color3.fromRGB(168, 178, 176)
	local SUIT = Color3.fromRGB(196, 200, 210)
	standPart(m, body, "Legs", Vector3.new(1.1, 1.8, 0.7), CFrame.new(0, -1.4, 0), SUIT, Enum.Material.Fabric)
	standPart(m, body, "Torso", Vector3.new(1.3, 1.6, 0.8), CFrame.new(0, 0.2, 0), SUIT, Enum.Material.Fabric)
	standPart(m, body, "Belt", Vector3.new(1.35, 0.25, 0.85), CFrame.new(0, -0.5, 0), Color3.fromRGB(80, 230, 210), Enum.Material.Neon)
	local head = standPart(m, body, "Head", Vector3.new(1.5, 1.8, 1.5), CFrame.new(0, 1.9, 0), SKIN, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	for _, s in { -1, 1 } do
		standPart(m, body, "Eye", Vector3.new(0.45, 0.6, 0.2), CFrame.new(s * 0.32, 1.95, -0.66) * CFrame.Angles(0, 0, s * math.rad(20)), Color3.fromRGB(20, 22, 30), Enum.Material.Glass)
		standPart(m, body, "Arm", Vector3.new(0.3, 1.5, 0.3), CFrame.new(s * 0.8, 0.1, 0), SKIN, Enum.Material.SmoothPlastic)
	end
	local gun = standPart(m, body, "RayGun", Vector3.new(0.3, 0.3, 1), CFrame.new(0.8, -0.3, -0.6), Color3.fromRGB(120, 124, 130), Enum.Material.Metal)
	m.Parent = g
	local bob = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		if not g.Parent then
			conn:Disconnect()
			return
		end
		bob += dt
		local working = g:GetAttribute("Work") == true
		head.Color = if serverNow() - ((g:GetAttribute("HitAt") or 0) :: number) < 0.2 then Color3.fromRGB(255, 255, 255) else SKIN
		local aim = serverNow() - ((g:GetAttribute("ShootTell") or 0) :: number) < 1
		gun.Material = if aim then Enum.Material.Neon else Enum.Material.Metal
		gun.Color = if aim then Color3.fromRGB(80, 230, 210) else Color3.fromRGB(120, 124, 130)
		local _ = working
	end)
	g:GetAttributeChangedSignal("Zap"):Connect(function()
		local at = g:GetAttribute("Shoot")
		if typeof(at) == "Vector3" then
			local from = gun.Position
			local beam = fxPart(Vector3.new(0.3, 0.3, (at - from).Magnitude), CFrame.lookAt((from + at) / 2, at), Color3.fromRGB(80, 230, 210), Enum.Material.Neon)
			task.delay(0.15, function()
				beam:Destroy()
			end)
			Audio.Play("BossZap", at, 0.4)
		end
	end)
	g:GetAttributeChangedSignal("Down"):Connect(function()
		puff(body.Position, Color3.fromRGB(80, 230, 210), 10)
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") then
				d.Transparency = 0.5
			end
		end
	end)
end
for _, g in CollectionService:GetTagged("AlienGrunt") do
	task.spawn(gruntLook, g)
end
CollectionService:GetInstanceAddedSignal("AlienGrunt"):Connect(gruntLook)

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for _, look in looks do
		stepLook(look, t)
	end
end)

-- Hits ----------------------------------------------------------------------------------------------------------------

local lastAsk = 0
local function myBoss(): Model?
	local name = crewRaftName()
	local root = myRoot()
	if not name or not root then
		return nil
	end
	local best: Model? = nil
	local bestD = math.huge
	for boss in looks do
		if boss:GetAttribute("RaftName") == name and boss:GetAttribute("State") == "Fight" then
			local d = (boss:GetPivot().Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = boss, d
			end
		end
	end
	return best
end

local function tryHit()
	if player:GetAttribute("InCutscene") ~= nil or os.clock() - lastAsk < 0.3 then
		return
	end
	local boss = myBoss()
	local root = myRoot()
	if not boss or not root then
		return
	end
	local key = boss:GetAttribute("Key")
	local def = typeof(key) == "string" and (F :: any)[key]
	if not def then
		return
	end
	local weak = boss:FindFirstChild("Weak")
	local body = boss:FindFirstChild("Body")
	local near = (weak and weak:IsA("BasePart") and (weak.Position - root.Position).Magnitude <= def.HitRange)
		or (body and body:IsA("BasePart") and (body.Position - root.Position).Magnitude <= def.BonkRange)
	if near then
		lastAsk = os.clock()
		remote:FireServer("Hit", key)
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.V then
		tryHit()
	end
end)
player:GetAttributeChangedSignal("LastSwing"):Connect(tryHit)
HudBus.StateChanged:Connect(function(key: string)
	if key == "Swing" then
		tryHit()
	end
end)

-- Server messages --------------------------------------------------------------------------------------------------

remote.OnClientEvent:Connect(function(action: string, a: any, b: any, c: any, d: any, e: any)
	if action == "Push" and typeof(a) == "Vector3" then
		local r = if Config.PLAYER_KNOCKBACK then myRoot() else nil -- hits never push you (Config.PLAYER_KNOCKBACK)
		if r then
			r.AssemblyLinearVelocity = a
		end
	elseif action == "Hit" then
		if a ~= true and b == "closed" then
			show("Wait for the glow!", 1.2)
		elseif a ~= true and b == "too far" then
			show("Get closer!", 1.2)
		end
	elseif action == "Bonk" and typeof(a) == "Vector3" then
		Audio.Play("Clang", a, 0.9 + math.random() * 0.2)
		puff(a, Color3.fromRGB(230, 220, 200), 4)
	elseif action == "Throw" and typeof(b) == "Vector3" and typeof(c) == "table" and typeof(d) == "number" then
		local kind = if typeof(e) == "string" then e else "Beads"
		for _, spot in c do
			if typeof(spot) == "Vector3" then
				lob(b, spot, d, kind)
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
	elseif action == "Won" and typeof(a) == "string" then
		show(a, 4)
	elseif action == "Note" and typeof(a) == "string" then
		show(a, 1.6)
	elseif action == "Strike" and typeof(a) == "Vector3" then
		-- lightning on the airstrip tower: a bright bolt from the sky (far off; the storm's own bolts are StormNight's)
		local top = a + Vector3.new(0, 140, 0)
		local bolt = fxPart(Vector3.new(1.2, 1.2, 140), CFrame.lookAt((a + top) / 2, a), Color3.fromRGB(220, 230, 255))
		Audio.Play("Bolt", a)
		flash(0.3)
		task.delay(0.35, function()
			bolt:Destroy()
		end)
		puff(a, Color3.fromRGB(60, 56, 52), 20)
	end
end)
