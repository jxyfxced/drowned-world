--!strict
-- BlenderSkin: puts a Blender-made skinned model (real bones) over a JointRig creature, on this client only
-- (2026-12-12, Config.BLENDER_MODELS). The server loads each model once into ReplicatedStorage.BlenderModels
-- (BlenderModels service). JointRig calls Attach when its creature has one; the skinned model is welded onto the rig's
-- body piece (so it rides every body bob, lunge and flop JointRig already does), sized to the same box, and its bones
-- are posed by BoneRig from the creature's state. The old part pieces are hidden on this client only; if the model
-- never loaded, nothing changes and the old look stays. Hit boxes, tags and weak spots are the server's and untouched.
--   BlenderSkin.For(rigKey): string?          -- the BLENDER_MODELS name covering this JointRig key, if loaded
--   BlenderSkin.Attach(name, bodyPart, bodyCF, rootCF, fit, rigKey?): Skin?  -- rigKey: the JointRig key (Crust)
--   BlenderSkin.Drive(skin, state, t, params, rootCF)  -- each JointRig.Pose
--   BlenderSkin.SetAngry(skin, on)            -- the Deepling's angry skin

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BoneRig = require(script.Parent:WaitForChild("BoneRig"))

local B = Config.BLENDER_MODELS

export type Skin = {
	model: Model,
	rig: BoneRig.Rig?,
	name: string,
	parts: { MeshPart },
	lastAttack: number?,
	lastHit: number?,
	angry: boolean,
	clips: { [string]: AnimationTrack }?, -- def.Clips: Blender clips (realism-6) in place of the BoneRig pose
	clipNow: string?,
}

local BlenderSkin = {}

local byRig: { [string]: string } = {}
for name, def in B :: any do
	if type(def) == "table" and def.Rig then
		for _, k in def.Rig do
			byRig[k] = name
		end
	end
end

local folder: Instance? = nil
local function template(name: string): Model?
	if not B.Enabled then
		return nil
	end
	folder = folder or ReplicatedStorage:FindFirstChild("BlenderModels")
	local f = folder
	if not f then
		return nil
	end
	local m = f:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

-- Per-creature look on a fresh clone (realism pass, a/realism-1): the rig model's attribute Variant (e.g. the dog's
-- Kind) picks def.Variants[Variant], another SurfaceAppearance in Shared.Looks (same maps, its own Color tint; maps
-- can't change at runtime, so each tint is its own instance). Plain pieces (def.Plain, the collar and tag) show only
-- when the rig model has attribute CollarColor, in that colour (the tag stays brass).
local looks: Instance? = nil
-- def.Crust = mesh-name prefixes (the crab's barnacles + algae, realism-4) shown only when def.CrustOn[rigKey] is set
-- (the bigger crabs), hidden on the rest.
local function dress(m: Model, def: any, holder: Instance?, rigKey: string?)
	if not def then
		return
	end
	local variant = holder and holder:GetAttribute("Variant")
	local vname = if type(variant) == "string" and def.Variants then def.Variants[variant] else nil
	looks = looks or (ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Looks"))
	local look = if vname and looks then looks:FindFirstChild(vname) else nil
	local collar = holder and holder:GetAttribute("CollarColor")
	for _, d in m:GetDescendants() do
		if not d:IsA("MeshPart") then
			continue
		end
		local crust = false
		for _, p in def.Crust or {} do
			if string.sub(d.Name, 1, #p) == p then
				crust = true
			end
		end
		if crust and not (def.CrustOn and rigKey and def.CrustOn[rigKey]) then
			d.Transparency = 1
		end
		local plain = false
		for _, p in def.Plain or {} do
			if string.sub(d.Name, 1, #p) == p then
				plain = true
			end
		end
		if plain then
			if typeof(collar) == "Color3" then
				local tag = string.find(d.Name, "Tag") ~= nil
				d.Color = if tag then Color3.fromRGB(214, 168, 72) else collar
				d.Material = if tag then Enum.Material.Metal else Enum.Material.Fabric
				d.Transparency = 0
			else
				d.Transparency = 1
			end
		elseif look and look:IsA("SurfaceAppearance") then
			for _, old in d:GetChildren() do
				if old:IsA("SurfaceAppearance") then
					old:Destroy()
				end
			end
			local sa = look:Clone()
			if string.find(d.Name, "Fur") or string.find(d.Name, "Fins") then
				sa.AlphaMode = Enum.AlphaMode.Transparency -- fur cards (realism-2)
			end
			sa.Parent = d
		end
	end
end

function BlenderSkin.For(rigKey: string): string?
	local name = byRig[rigKey]
	if name and template(name) then
		return name
	end
	return nil
end

-- def.Clips (realism-6): loads the Blender clips on the model's Animator; nil if none loaded. Also used by the skins
-- outside JointRig (IguanaSkin, MimicSkin, BirdRig): they keep { clips, clipNow } and call BlenderSkin.Play.
function BlenderSkin.LoadClips(m: Model, ids: { [string]: number }): { [string]: AnimationTrack }?
	local ac = m:FindFirstChildWhichIsA("AnimationController", true) or Instance.new("AnimationController")
	ac.Parent = ac.Parent or m
	local an = ac:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	an.Parent = ac
	local got: { [string]: AnimationTrack } = {}
	for clip, id in ids do
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. tostring(id)
		local ok, tr = pcall(function()
			return an:LoadAnimation(a)
		end)
		if ok and tr then
			tr.Looped = clip == "Idle" or clip == "Walk" or clip == "Fly"
			got[clip] = tr
		end
	end
	return if next(got) then got else nil
end

-- bodyCF = where the rig's body piece is this frame, rootCF = the creature's middle (facing -Z), fit = its box (studs)
function BlenderSkin.Attach(name: string, bodyPart: BasePart, bodyCF: CFrame, rootCF: CFrame, fit: Vector3, rigKey: string?): Skin?
	local t = template(name)
	if not t then
		return nil
	end
	local m = t:Clone()
	local _, size = m:GetBoundingBox()
	if size.X <= 0 or size.Y <= 0 or size.Z <= 0 then
		m:Destroy()
		return nil
	end
	-- same volume as the old look's box (proportions differ a bit between the two looks)
	local k = ((fit.X * fit.Y * fit.Z) / (size.X * size.Y * size.Z)) ^ (1 / 3)
	if k ~= k or k <= 0 then
		m:Destroy()
		return nil
	end
	m:ScaleTo(m:GetScale() * k)
	local box = CFrame.new(m:GetBoundingBox().Position) -- world-aligned: the template faces -Z
	-- the model's box middle goes on the creature's middle; both face -Z
	local toMid = rootCF -- the creature middle in the world
	local parts: { MeshPart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Massless = true
			-- def.Shadow: the believable (realism pass) models cast a shadow that grounds them; not in LiteMode
			d.CastShadow = (B :: any)[name].Shadow == true and workspace:GetAttribute("LiteMode") ~= true
			if d:IsA("MeshPart") then
				table.insert(parts, d)
			end
			local w = Instance.new("Weld")
			w.Part0 = bodyPart
			w.Part1 = d
			-- d's place relative to the box middle, put on the creature middle, then relative to the body piece
			w.C0 = bodyCF:ToObjectSpace(toMid * box:ToObjectSpace(d.CFrame))
			w.Parent = d
		end
	end
	m.Name = name .. "Skin"
	local def = (B :: any)[name]
	dress(m, def, bodyPart.Parent, rigKey)
	m.Parent = bodyPart.Parent
	-- def.Clips (realism-6): the Blender-made clips play on the skin's Animator instead of BoneRig's procedural pose
	local clips = if def and def.Clips then BlenderSkin.LoadClips(m, def.Clips) else nil
	local rig = if clips then nil else BoneRig.new(m, def and def.Profile)
	if rig then
		BoneRig.Track(rig)
	end
	return { model = m, rig = rig, name = name, parts = parts, angry = false, clips = clips }
end

-- BoneRig state -> clip (Run = Walk played faster, Tell = Roar, Beaten = Death, held on its last frame)
local CLIP_OF = { Idle = "Idle", Walk = "Walk", Run = "Walk", Attack = "Attack", Hit = "Hit", Tell = "Roar", Beaten = "Death" }
local function playClip(skin: any, s: string, restart: boolean)
	local tracks = skin.clips :: { [string]: AnimationTrack }
	local name = CLIP_OF[s] or s
	local tr = tracks[name]
	if not tr then
		return
	end
	if skin.clipNow == name and tr.IsPlaying and not restart then
		if tr.Looped then
			tr:AdjustSpeed(if s == "Run" then 1.8 else 1)
		end
		return
	end
	for n, t in tracks do
		if n ~= name and t.IsPlaying then
			t:Stop(0.15)
		end
	end
	tr:Play(0.15, 1, if s == "Run" then 1.8 else 1)
	if name == "Death" then
		task.spawn(function() -- hold the last frame (the length is 0 until the clip has loaded)
			local waited = 0
			while tr.Length <= 0 and waited < 3 do
				waited += task.wait(0.1)
			end
			task.wait(math.max(tr.Length - 0.05, 0.1))
			if skin.clipNow == "Death" and tr.IsPlaying then
				tr:AdjustSpeed(0)
			end
		end)
	end
	skin.clipNow = name
end

-- holder = { clips, clipNow }; s = a BoneRig state (Idle / Walk / Run / Attack / Hit / Tell / Beaten) or a clip name.
-- restart = a new bite or hit. A one-shot (Attack, Hit, Roar) plays through before Idle / Walk takes over again.
function BlenderSkin.Play(holder: any, s: string, restart: boolean?)
	local tracks = holder.clips :: { [string]: AnimationTrack }?
	if not tracks then
		return
	end
	local now = holder.clipNow
	local cur = now and tracks[now]
	if not restart and cur and cur.IsPlaying and not cur.Looped and now ~= "Death" and (s == "Idle" or s == "Walk" or s == "Run") then
		return
	end
	playClip(holder, s, restart == true)
end

local function lookTarget(rootCF: CFrame, yawDeg: number?): Vector3?
	if not yawDeg then
		return nil
	end
	return (rootCF * CFrame.Angles(0, math.rad(yawDeg), 0) * CFrame.new(0, 0, -20)).Position
end

-- Maps the JointRig state (+ its hit / attack times) to a BoneRig state.
function BlenderSkin.Drive(skin: Skin, state: string, t: number, params: any, rootCF: CFrame)
	local rig = skin.rig
	if not rig and not skin.clips then
		return
	end
	-- remake-shellback: the caller picks the clip itself (params.clip, a new params.clipKey restarts it, clipSpeed times
	-- the strike to the server's); a one-shot that ended while the key is unchanged breathes on in Idle.
	local tracks = skin.clips
	local want = params.clip
	if tracks and want and tracks[want] then
		local key = params.clipKey or want
		local tr = tracks[want]
		local s = skin :: any
		if key ~= s.clipKey then
			s.clipKey = key
			s.clipDone = false
			playClip(skin, want, not tr.Looped or want ~= skin.clipNow)
			tr:AdjustSpeed(params.clipSpeed or 1)
		elseif not s.clipDone and not tr.Looped and want ~= "Death" and tr.Length > 0 and not tr.IsPlaying then
			s.clipDone = true
			playClip(skin, "Idle", true)
		end
		return
	end
	local attackTime = if rig then rig.params.AttackTime else 0.6
	local attackAt = params.attackAt
	local hitAt = params.hitAt
	local s: string
	if state == "Beaten" then
		s = "Beaten"
	elseif hitAt and t - hitAt < 0.45 then
		s = "Hit"
	elseif (attackAt and t - attackAt < attackTime) or state == "Lunge" or state == "Latch" then
		s = "Attack"
	elseif state == "Tell" or state == "Roar" or state == "Taunt" then
		s = "Tell"
	elseif (params.speed or 0) > B.RunSpeed then
		s = "Run"
	elseif (params.speed or 0) > 0.6 or state == "Swim" or state == "Circle" then
		s = "Walk"
	else
		s = "Idle"
	end
	if skin.clips then
		local restart = false
		if s == "Attack" and attackAt ~= skin.lastAttack then
			skin.lastAttack, restart = attackAt, true
		elseif s == "Hit" and hitAt ~= skin.lastHit then
			skin.lastHit, restart = hitAt, true
		end
		BlenderSkin.Play(skin, s, restart)
		return
	end
	assert(rig, "rig")
	-- a new strike or hit restarts the move even if the state name is the same
	if s == "Attack" and attackAt ~= skin.lastAttack then
		skin.lastAttack = attackAt
		rig.stateT = 0
	elseif s == "Hit" and hitAt ~= skin.lastHit then
		skin.lastHit = hitAt
		rig.stateT = 0
	end
	BoneRig.SetState(rig, s)
	BoneRig.SetLook(rig, lookTarget(rootCF, params.lookYaw))
	BoneRig.SetSpeed(rig, params.speed or 0)
end

function BlenderSkin.SetAngry(skin: Skin, on: boolean)
	if skin.angry == on then
		return
	end
	skin.angry = on
	local def = (B :: any)[skin.name]
	-- realism-5: a PBR look (def.Surface) swaps its SurfaceAppearance for def.AngrySurface (the Deepling turns purple
	-- with red slit eyes); maps can't change at runtime, so each look is its own instance in Shared.Looks
	if def.Surface and def.AngrySurface then
		looks = looks or (ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Looks"))
		local look = looks and looks:FindFirstChild(if on then def.AngrySurface else def.Surface)
		if look then
			for _, p in skin.parts do
				local old = p:FindFirstChildWhichIsA("SurfaceAppearance")
				if old then
					local sa = look:Clone()
					sa.AlphaMode = old.AlphaMode
					sa.Color = old.Color -- keeps a tint the server or a mutation set
					old:Destroy()
					sa.Parent = p
				end
			end
		end
		return
	end
	local id = if on and def.Angry then def.Angry else def.Texture
	for _, p in skin.parts do
		p.TextureID = "rbxassetid://" .. tostring(id)
	end
end

return BlenderSkin
