--!strict
-- DolphinLook: one bottlenose dolphin to look at, on this client only (a/dolphins 2026-12-13, the boss: "better
-- animations on the dolphins"). Used by SurfaceLife.client (the pods round the rafts) and CutsceneSets (Iggy Rex's
-- arrival). The look is the rigged Blender dolphin (Config.BLENDER_MODELS.Dolphin, art/blender/scripts/real/dolphin.py,
-- ranim.py dolphin clips: the body bends up and down from the tail) welded onto an invisible anchor part; move the
-- anchor (its front is -Z) and the dolphin follows. Until the model has loaded, or if it never does, the old Studio AI
-- mesh (Config.SURFACE_LIFE.Dolphin) is welded on instead and the clip calls do nothing.
--   DolphinLook.new(parent, length): Look         -- length = nose to fluke tips, studs
--   look.anchor                                   -- the part to move (anchored, invisible)
--   DolphinLook.Base(look, clip, speed?)          -- the looping clip: Idle / Swim / FastSwim / Curious
--   DolphinLook.Once(look, clip, speed?)          -- a one-shot over it: Leap / Spin / Breathe / TailSlap / Chatter
--   DolphinLook.Turn(look, k)                     -- -1..1: lean into a turn (+ = to its left), blended by weight
--   DolphinLook.LookAt(look, at?)                 -- the eyes turn to look at `at` (nil: straight ahead again)
--   DolphinLook.Puff(look)                        -- a misty blow out of the blowhole (Breathe plays it by itself)
--   DolphinLook.Tail(look): Vector3               -- where the flukes are now (for a tail-slap splash)
--   DolphinLook.Destroy(look)

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local L = Config.SURFACE_LIFE
local LOOK_NAME = (L :: any).DolphinLook or "Dolphin"

export type Look = {
	anchor: BasePart,
	length: number,
	skin: BlenderSkin.Skin?,
	fallback: BasePart?,
	base: string?,
	eyes: { { bone: Bone, rest: Vector3 } },
	blowhole: Bone?,
	dead: boolean,
}

local DolphinLook = {}

-- the old Studio AI mesh: the fallback look (loaded once)
local oldMesh: MeshPart? = nil
local oldTried = false
local function fallbackPart(): BasePart
	if not oldTried then
		oldTried = true
		local look = L.Dolphin
		if look.Mesh ~= "" then
			local ok, m = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(look.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if ok and m then
				m.TextureID = look.Texture
				oldMesh = m
			end
		end
	end
	local p: BasePart
	if oldMesh then
		p = oldMesh:Clone()
	else
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Color = Color3.fromRGB(120, 150, 180)
		p = part
	end
	p.Size = L.Dolphin.Size * (1 / 4.2) -- scaled to the length below
	p.Anchored = false
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
	return p
end

-- the blow: one shared mist emitter, moved to each blowhole and burst (no new parts per breath)
local puffAt: Attachment? = nil
local puffFx: ParticleEmitter? = nil
local function puffEmitter(): (Attachment, ParticleEmitter)
	if puffAt and puffFx and puffAt.Parent then
		return puffAt, puffFx
	end
	local a = Instance.new("Attachment")
	a.Name = "DolphinBlow"
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(240, 246, 250))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.4, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.9) })
	e.Lifetime = NumberRange.new(0.7, 1.2)
	e.Speed = NumberRange.new(7, 11)
	e.SpreadAngle = Vector2.new(10, 10)
	e.Acceleration = Vector3.new(0, -9, 0)
	e.Drag = 2.2
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.EmissionDirection = Enum.NormalId.Top
	e.LightEmission = 0.1
	e.Rate = 0
	e.Parent = a
	puffAt, puffFx = a, e
	return a, e
end

-- the skin, tried until BlenderModels has loaded it (then the fallback mesh comes off)
local function trySkin(look: Look): boolean
	if look.skin then
		return true
	end
	local folder = ReplicatedStorage:FindFirstChild("BlenderModels")
	local t = folder and folder:FindFirstChild(LOOK_NAME)
	if not (t and t:IsA("Model")) then
		return false
	end
	local _, size = t:GetBoundingBox()
	if size.Z <= 0 then
		return false
	end
	local cf = look.anchor.CFrame
	local skin = BlenderSkin.Attach(LOOK_NAME, look.anchor, cf, cf, size * (look.length / size.Z), nil)
	if not skin then
		return false
	end
	look.skin = skin
	if skin.clips then
		for name, tr in skin.clips do
			tr.Looped = name == "Idle" or name == "Swim" or name == "FastSwim" or name == "Curious" or name == "TurnL" or name == "TurnR"
		end
	end
	-- the eyes: not in any clip, so they are ours to turn. Rest look = outward and a little forward, in the bone's space.
	for _, n in { "Eye_L", "Eye_R" } do
		local b = skin.model:FindFirstChild(n, true)
		if b and b:IsA("Bone") then
			local side = (b.WorldPosition - cf.Position):Dot(cf.RightVector)
			local out = (cf.RightVector * (if side >= 0 then 1 else -1) + cf.LookVector * 0.3).Unit
			table.insert(look.eyes, { bone = b, rest = b.WorldCFrame:VectorToObjectSpace(out) })
		end
	end
	local bh = skin.model:FindFirstChild("Blowhole", true)
	look.blowhole = if bh and bh:IsA("Bone") then bh else nil
	if look.fallback then
		look.fallback:Destroy()
		look.fallback = nil
	end
	if look.base then
		local b = look.base
		look.base = nil
		DolphinLook.Base(look, b)
	end
	return true
end

function DolphinLook.new(parent: Instance, length: number): Look
	local anchor = Instance.new("Part")
	anchor.Name = "Dolphin"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = false, false, false, false
	anchor.Parent = parent
	local look: Look = { anchor = anchor, length = length, eyes = {}, dead = false }
	if not trySkin(look) then
		local f = fallbackPart()
		f.Size *= length
		f.CFrame = anchor.CFrame
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = anchor, f
		w.Parent = f
		f.Parent = anchor
		look.fallback = f
		task.spawn(function() -- the model may still be loading: put it on as soon as it is there
			for i = 1, 60 do -- every second for 30 s, then every 5 s for 2.5 min more (the server retries a failed load)
				task.wait(if i <= 30 then 1 else 5)
				if look.dead or trySkin(look) then
					return
				end
			end
		end)
	end
	return look
end

local function track(look: Look, clip: string): AnimationTrack?
	local skin = look.skin
	local clips = skin and skin.clips
	return clips and clips[clip]
end

function DolphinLook.Base(look: Look, clip: string, speed: number?)
	local tr = track(look, clip)
	if not tr then
		look.base = clip
		return
	end
	if look.base == clip and tr.IsPlaying then
		if speed then
			tr:AdjustSpeed(speed)
		end
		return
	end
	local old = look.base and track(look, look.base)
	if old and old ~= tr then
		old:Stop(0.35)
	end
	tr:Play(0.35, 1, speed or 1)
	look.base = clip
end

function DolphinLook.Once(look: Look, clip: string, speed: number?)
	local tr = track(look, clip)
	if not tr then
		return
	end
	tr:Play(0.12, 1, speed or 1)
	if clip == "Breathe" then -- the blow comes as the blowhole opens (ranim Breathe: u ~0.28)
		task.delay(2.0 * 0.28 / (speed or 1), function()
			if not look.dead then
				DolphinLook.Puff(look)
			end
		end)
	end
end

function DolphinLook.Turn(look: Look, k: number)
	local l, r = track(look, "TurnL"), track(look, "TurnR")
	if not (l and r) then
		return
	end
	for _, pair in { { l, math.max(k, 0) }, { r, math.max(-k, 0) } } do
		local tr, w = pair[1], math.min(pair[2], 1)
		if w > 0.04 then
			if not tr.IsPlaying then
				tr:Play(0.25, w)
			else
				tr:AdjustWeight(w, 0.2)
			end
		elseif tr.IsPlaying then
			tr:Stop(0.3)
		end
	end
end

local MAX_EYE = math.rad(40)
function DolphinLook.LookAt(look: Look, at: Vector3?)
	for _, e in look.eyes do
		local b = e.bone
		if not b.Parent then
			continue
		end
		local want = CFrame.identity
		if at then
			local restCF = b.WorldCFrame * b.Transform:Inverse()
			local d = restCF:VectorToObjectSpace(at - b.WorldPosition)
			if d.Magnitude > 0.01 then
				d = d.Unit
				local ang = math.acos(math.clamp(e.rest:Dot(d), -1, 1))
				if ang < math.rad(100) then -- only an eye on your side looks at you
					local axis = e.rest:Cross(d)
					if axis.Magnitude > 1e-4 then
						want = CFrame.fromAxisAngle(axis.Unit, math.min(ang, MAX_EYE))
					end
				end
			end
		end
		b.Transform = b.Transform:Lerp(want, 0.25)
	end
end

function DolphinLook.Puff(look: Look)
	local at = if look.blowhole and look.blowhole.Parent
		then look.blowhole.WorldPosition
		else (look.anchor.CFrame * CFrame.new(0, look.length * 0.09, -look.length * 0.2)).Position
	local a, e = puffEmitter()
	a.WorldPosition = at
	e:Emit(14)
end

function DolphinLook.Tail(look: Look): Vector3
	return (look.anchor.CFrame * CFrame.new(0, 0, look.length * 0.42)).Position
end

function DolphinLook.Destroy(look: Look)
	look.dead = true
	if look.skin then
		look.skin.model:Destroy()
	end
	look.anchor:Destroy()
end

return DolphinLook
