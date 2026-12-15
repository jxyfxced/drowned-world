--!strict
-- One ready-made bird whose own wings flap (brother A 2026-12-10: "actual wings flap, not added ones ... if there's
-- already birds that are plug in play that flap use those"). The mesh is the free Creator Store "Realistic Animated
-- Bird" (asset 122845179554687, AnthonyPixel2886; a skinned red-tail hawk mesh, docs/assets.md). Its wings bend on
-- bones, so we load the mesh by id, rebuild its 19 bones by name (that is how a skinned mesh finds them), and turn the
-- wing bones each frame. Its own animation and scripts are not used. Looks only (clients).
--
-- BirdRig.Build(kind) -> Rig? (yields once per game to load the mesh). Config.BIRD_RIG[kind]: Scale, and either
--   Color (plain colour, no feathers: the white gull) or Tint (feather texture tinted).
-- BirdRig.Pose(rig, flap) flap -1..1: + = wings down, - = wings up.

local AssetService = game:GetService("AssetService")
local Config = require(script.Parent:WaitForChild("Config"))
local LookRetry = require(script.Parent:WaitForChild("LookRetry"))

local MESH = "rbxassetid://5355675841"
local TEXTURE = "rbxassetid://5355675854"

-- name, parent ("" = the mesh part), CFrame in its parent: copied from the asset's own bones.
local BONES: { { any } } = {
	{ "Root", "", CFrame.new(0, 0.3984, -0.4548) },
	{ "Body", "Root", CFrame.new(0, 0.0601, 0.0989) },
	{ "LeftArm1_LoResClavical", "Body", CFrame.new(-0.2990, 0.0762, -0.5082) },
	{ "LeftArm1_LoResUpperArm", "LeftArm1_LoResClavical", CFrame.new(-0.0992, 0, 0, 0.9952, 0.0406, 0.0886, -0.0432, 0.9987, 0.0281, -0.0873, -0.0318, 0.9957) },
	{ "LeftArm1_LoResLowerArm", "LeftArm1_LoResUpperArm", CFrame.new(-0.5636, 0, 0, 0.9978, 0, -0.0666, 0, 1, 0, 0.0666, 0, 0.9978) },
	{ "LeftArm1_LoResHand", "LeftArm1_LoResLowerArm", CFrame.new(-1.7890, 0, 0) },
	{ "LeftLeg1_LoResUpperLeg", "Body", CFrame.new(-0.2688, -0.1837, 0.4838, 0.0917, 0.9902, -0.1055, 0.8396, -0.1338, -0.5264, -0.5353, -0.0403, -0.8437) },
	{ "LeftLeg1_LoResLowerLeg", "LeftLeg1_LoResUpperLeg", CFrame.new(-0.5012, 0, 0, 0.7535, 0, 0.6574, 0, 1, 0, -0.6574, 0, 0.7535) },
	{ "LeftLeg1_LoResFoot", "LeftLeg1_LoResLowerLeg", CFrame.new(-0.3591, 0, 0, 0.9469, -0.0265, -0.3205, 0.0139, -0.9923, 0.1230, -0.3213, -0.1209, -0.9392) },
	{ "RightArm1_LoResClavical", "Body", CFrame.new(0.2990, 0.0762, -0.5082, 1, 0, 0, 0, -1, 0, 0, 0, -1) },
	{ "RightArm1_LoResUpperArm", "RightArm1_LoResClavical", CFrame.new(0.0992, 0, 0, 0.9952, 0.0406, 0.0886, -0.0432, 0.9987, 0.0281, -0.0873, -0.0318, 0.9957) },
	{ "RightArm1_LoResLowerArm", "RightArm1_LoResUpperArm", CFrame.new(0.5636, 0, 0, 0.9978, 0, -0.0666, 0, 1, 0, 0.0666, 0, 0.9978) },
	{ "RightArm1_LoResHand", "RightArm1_LoResLowerArm", CFrame.new(1.7890, 0, 0) },
	{ "RightLeg1_LoResUpperLeg", "Body", CFrame.new(0.2688, -0.1837, 0.4838, 0.0917, 0.9902, -0.1055, -0.8396, 0.1338, 0.5264, 0.5353, 0.0403, 0.8437) },
	{ "RightLeg1_LoResLowerLeg", "RightLeg1_LoResUpperLeg", CFrame.new(0.5012, 0, 0, 0.7535, 0, 0.6574, 0, 1, 0, -0.6574, 0, 0.7535) },
	{ "RightLeg1_LoResFoot", "RightLeg1_LoResLowerLeg", CFrame.new(0.3591, 0, 0, 0.9469, -0.0265, -0.3205, 0.0139, -0.9923, 0.1230, -0.3213, -0.1209, -0.9392) },
	{ "Neck", "Body", CFrame.new(0, 0.0417, -0.8315, 1, 0, 0, 0, 0.9936, -0.1131, 0, 0.1131, 0.9936) },
	{ "Head", "Neck", CFrame.new(0, 0, -0.2418) },
	{ "Tail", "Body", CFrame.new(0, -0.0297, 1.1011) },
}

export type Rig = {
	model: Model,
	body: MeshPart,
	clav: { Bone }, -- left, right shoulder
	lower: { Bone }, -- left, right forearm
	tail: Bone?,
	axis: { Vector3 }?, -- Blender birds: each wing bone's flap axis (the body's forward line, in that bone's space)
	sign: { number }?, -- and which way round is "down"
	hands: { Bone }?, -- realism-2: wing tips that trail the beat
	handAx: { Vector3 }?,
	tailAx: Vector3?,
	lag: number?,
}

local BirdRig = {}

local template: MeshPart | false | nil = nil
local function base(): MeshPart?
	if template == nil then
		local ok, p = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(MESH), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and p then
			p.Name = "Body"
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.TextureContent = Content.fromUri(TEXTURE)
			local made: { [string]: Instance } = {}
			for _, b in BONES do
				local bone = Instance.new("Bone")
				bone.Name = b[1]
				bone.CFrame = b[3]
				bone.Parent = if b[2] == "" then p else made[b[2]]
				made[b[1]] = bone
			end
			template = p
		else
			template = false
			LookRetry.Later("BirdRig", function() -- try again later (a new asset can still be processing)
				if template == false then
					template = nil
				end
			end)
		end
	end
	return if template then template else nil
end

-- Blender birds (realism pass a/realism-1): Config.BIRD_RIG[kind].Blender = a model in ReplicatedStorage.BlenderModels
-- (loaded by BlenderModels, PBR SurfaceAppearance on) with the same bone names. Its bones point along the wings, so
-- the flap turns each wing bone round the body's forward line, worked out once here; "down" is found by trying it.
local blenderMissing: { [string]: boolean } = {}
local function buildBlender(look: any): Rig?
	if blenderMissing[look.Blender] then
		return nil
	end
	-- the server loads it at start: wait a little the first time, then never again
	local f = game:GetService("ReplicatedStorage"):WaitForChild("BlenderModels", 8)
	local src = f and f:WaitForChild(look.Blender, 8)
	local mesh = src and src:FindFirstChildWhichIsA("MeshPart", true)
	if not mesh then
		blenderMissing[look.Blender] = true
	end
	if not mesh then
		return nil
	end
	local p = mesh:Clone()
	p.Name = "Body"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = CFrame.new()
	local m = Instance.new("Model")
	m.Name = "Bird"
	p.Parent = m
	m.PrimaryPart = p
	if (look.Scale or 1) ~= 1 then
		m:ScaleTo(look.Scale)
	end
	local function bone(name: string): Bone
		return p:FindFirstChild(name, true) :: Bone
	end
	local clav = { bone("LeftArm1_LoResClavical"), bone("RightArm1_LoResClavical") }
	local lower = { bone("LeftArm1_LoResLowerArm"), bone("RightArm1_LoResLowerArm") }
	local hands = { bone("LeftArm1_LoResHand"), bone("RightArm1_LoResHand") }
	if not (clav[1] and clav[2] and lower[1] and lower[2] and hands[1] and hands[2]) then
		return nil
	end
	local fwd = p.CFrame.LookVector
	local axis, sign = {}, {}
	for i = 1, 2 do
		for k, b in { clav[i], lower[i] } do
			local ax = b.WorldCFrame:VectorToObjectSpace(fwd)
			local y0 = hands[i].TransformedWorldCFrame.Position.Y
			b.Transform = CFrame.fromAxisAngle(ax, 0.3)
			local y1 = hands[i].TransformedWorldCFrame.Position.Y
			b.Transform = CFrame.identity
			axis[(i - 1) * 2 + k] = ax
			sign[(i - 1) * 2 + k] = if y1 < y0 then 1 else -1
		end
	end
	-- realism-2 secondary motion: the hands (wing tips) and the tail flex behind the beat
	local tail = bone("Tail")
	local handAx = { hands[1].WorldCFrame:VectorToObjectSpace(fwd), hands[2].WorldCFrame:VectorToObjectSpace(fwd) }
	local tailAx = tail and tail.WorldCFrame:VectorToObjectSpace(p.CFrame.RightVector) or nil
	-- realism-7: Blender clips (look.Clips: Fly = one wing beat, Glide). Pose scrubs Fly from the flap value and blends
	-- Glide in when the beat gets small; until a clip has loaded, the turns above are used. The clips load the first
	-- time the bird is posed in the world (an Animator out of the world never loads them).
	return { model = m, body = p, clav = clav, lower = lower, tail = tail, axis = axis, sign = sign, hands = hands,
		handAx = handAx, tailAx = tailAx, lag = 0, clipIds = look.Clips }
end

function BirdRig.Build(kind: string): Rig?
	local look = (Config :: any).BIRD_RIG and (Config :: any).BIRD_RIG[kind] or (Config :: any).BIRD_RIG and (Config :: any).BIRD_RIG.Gull
	if look and look.Blender then
		local r = buildBlender(look)
		if r then
			return r
		end
		look = { Scale = look.FallbackScale or 0.4, Color = look.Color }
	end
	local t = base()
	if not (t and look) then
		return nil
	end
	local p = t:Clone()
	if look.Color then
		p.TextureContent = Content.fromUri("")
		p.Color = look.Color
		p.Material = Enum.Material.SmoothPlastic
	elseif look.Tint then
		p.Color = look.Tint -- multiplies the feather texture
	end
	local m = Instance.new("Model")
	m.Name = "Bird"
	p.Parent = m
	m.PrimaryPart = p
	if look.Scale ~= 1 then
		m:ScaleTo(look.Scale) -- scales the bones with the mesh
	end
	local function bone(name: string): Bone
		return p:FindFirstChild(name, true) :: Bone
	end
	-- legs folded back, as birds fly
	for _, n in { "LeftLeg1_LoResUpperLeg", "RightLeg1_LoResUpperLeg" } do
		bone(n).Transform = CFrame.Angles(0, 0, 1.3)
	end
	return {
		model = m,
		body = p,
		clav = { bone("LeftArm1_LoResClavical"), bone("RightArm1_LoResClavical") },
		lower = { bone("LeftArm1_LoResLowerArm"), bone("RightArm1_LoResLowerArm") },
		tail = bone("Tail"),
	}
end

-- flap -1..1: + = wings down, - = wings up. The forearm trails a little so the wing bends like a real one.
-- noClips: the pet gull (PetLook turns its own head and holds its wings while it sits): the turns only, no clips.
function BirdRig.Pose(rig: Rig, flap: number, noClips: boolean?)
	local r0 = rig :: any
	local ids = r0.clipIds
	if ids and ids.Fly and not noClips and rig.model:IsDescendantOf(workspace) then
		r0.clipIds = nil
		local ac = Instance.new("AnimationController")
		ac.Parent = rig.model
		local an = Instance.new("Animator")
		an.Parent = ac
		local function load(id: number?): AnimationTrack?
			if not id then
				return nil
			end
			local a = Instance.new("Animation")
			a.AnimationId = "rbxassetid://" .. tostring(id)
			local ok, tr = pcall(function()
				return an:LoadAnimation(a)
			end)
			if ok and tr then
				tr.Looped = true
				return tr
			end
			return nil
		end
		r0.fly, r0.glide = load(ids.Fly), load(ids.Glide)
	end
	local fly: AnimationTrack? = r0.fly
	if fly and noClips and fly.IsPlaying then
		fly:Stop(0)
		if r0.glide then
			r0.glide:Stop(0)
		end
	end
	if fly and not noClips and fly.Length > 0 and rig.model.Parent then
		-- the clip's own beat: f = sin(2 pi u), + = wings down. The flap's recent range gives the beat's middle and size,
		-- its direction says which half of the beat it is in.
		r0.hi = math.max(flap, (r0.hi or flap) - 0.01)
		r0.lo = math.min(flap, (r0.lo or flap) + 0.01)
		local amp = (r0.hi - r0.lo) / 2
		local s = if amp > 0.04 then math.clamp((flap - (r0.hi + r0.lo) / 2) / amp, -1, 1) else 0
		local rising = flap >= (r0.last or flap)
		r0.last = flap
		local th = math.asin(s)
		if not rising then
			th = math.pi - th
		end
		local glide: AnimationTrack? = r0.glide
		if not fly.IsPlaying then
			fly:Play(0, 1, 0)
			if glide then
				glide:Play(0, 0.01, 1)
			end
		end
		fly.TimePosition = ((th / (2 * math.pi)) % 1) * fly.Length
		local wgt = math.clamp(amp / 0.45, 0, 1)
		fly:AdjustWeight(math.max(wgt, 0.01), 0)
		if glide then
			glide:AdjustWeight(math.max(1 - wgt, 0.01), 0)
		end
		return
	end
	local a = flap * 0.75
	local ax, sg = rig.axis, rig.sign
	if ax and sg then
		for i = 1, 2 do
			rig.clav[i].Transform = CFrame.fromAxisAngle(ax[(i - 1) * 2 + 1], sg[(i - 1) * 2 + 1] * a)
			rig.lower[i].Transform = CFrame.fromAxisAngle(ax[(i - 1) * 2 + 2], -sg[(i - 1) * 2 + 2] * flap * 0.35)
		end
		-- follow-through: the tips and tail trail the beat (lag = a smoothed flap), so they flex as the wing turns
		local r = rig :: any
		if r.hands then
			r.lag += (flap - r.lag) * 0.2
			local bend = math.clamp(flap - r.lag, -0.6, 0.6)
			for i = 1, 2 do
				r.hands[i].Transform = CFrame.fromAxisAngle(r.handAx[i], -sg[(i - 1) * 2 + 2] * bend * 0.8)
			end
			if r.tail and r.tailAx then
				r.tail.Transform = CFrame.fromAxisAngle(r.tailAx, bend * 0.25)
			end
		end
		return
	end
	local fore = CFrame.Angles(0, 0, -flap * 0.35)
	for i = 1, 2 do
		rig.clav[i].Transform = CFrame.Angles(0, 0, a)
		rig.lower[i].Transform = fore
	end
end

return BirdRig
