--!strict
-- IguanaSkin (a/blender-2, 2026-12-12; boss: "lizards look like they have no limbs"). Looks only, this client only.
-- Puts the Blender iguana (Config.BLENDER_MODELS.Iguana: four legs, 5-bone tail, real bones) over every iguana in
-- workspace.Iguanas and hides the old look (blocks + Studio AI mesh) with LocalTransparencyModifier. The skin is welded
-- to the server's Body, so it rides every move, waddle and flop the server already does; BoneRig walks its legs and
-- swings its tail. State from the server's attributes: State (Idle / Chase / Hiss / Flop), Nips (a bite landed).
-- If the model never loaded, nothing changes and the old look stays. Hit box (Body) and every decision stay the server's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BoneRig = require(script.Parent:WaitForChild("BoneRig"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local B = Config.BLENDER_MODELS
local S = Config.IGUANA_SKIN

type Rec = {
	model: Model,
	body: BasePart,
	skin: Model,
	rig: BoneRig.Rig?,
	last: Vector3,
	speed: number,
	nips: number,
	nipAt: number,
	clips: { [string]: AnimationTrack }?, -- realism-6: the Blender clips (Iguana.Clips) instead of BoneRig
	clipNow: string?,
	lastNip: number,
}

local recs: { [Model]: Rec } = {}
local pending: { [Model]: boolean } = {}

local function template(): Model?
	local f = ReplicatedStorage:FindFirstChild("BlenderModels")
	local m = f and f:FindFirstChild("Iguana")
	return if m and m:IsA("Model") then m else nil
end

local function hideOld(model: Model, skin: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not d:IsDescendantOf(skin) then
			d.LocalTransparencyModifier = 1
		end
	end
end

local function attach(model: Model): boolean
	local t = template()
	local body = model:FindFirstChild("Body")
	if not t or not body or not body:IsA("BasePart") then
		return false
	end
	local mesh = t:FindFirstChildWhichIsA("MeshPart", true)
	if not mesh then
		return false
	end
	-- the template sits with its origin on the ground under the belly (Blender export), facing -Z
	local k = S.Length / mesh.Size.Z
	local offset = mesh.CFrame -- relative to the template origin
	local skin = t:Clone()
	skin.Name = "IguanaSkin"
	skin:ScaleTo(skin:GetScale() * k)
	local feet = model:GetPivot() -- the server puts the pivot at its feet, facing -Z
	local part = skin:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
	local want = feet * CFrame.new(offset.Position * k + Vector3.new(0, S.Lift, 0)) * offset.Rotation
	for _, d in skin:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Massless = true
			d.CastShadow = true
		end
	end
	local w = Instance.new("Weld")
	w.Part0 = body
	w.Part1 = part
	w.C0 = body.CFrame:ToObjectSpace(want)
	w.Parent = part
	skin.Parent = model
	hideOld(model, skin)
	model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and not d:IsDescendantOf(skin) then
			d.LocalTransparencyModifier = 1
		end
	end)
	local ids = (B :: any).Iguana.Clips
	local clips = if ids then BlenderSkin.LoadClips(skin, ids) else nil
	local rig = if clips then nil else BoneRig.new(part, (B :: any).Iguana.Profile)
	if rig then
		BoneRig.Track(rig)
	end
	recs[model] = {
		model = model,
		body = body,
		skin = skin,
		rig = rig,
		last = body.Position,
		speed = 0,
		nips = (model:GetAttribute("Nips") :: number?) or 0,
		nipAt = -math.huge,
		clips = clips,
		lastNip = -math.huge,
	}
	return true
end

local function stateOf(rec: Rec, now: number): string
	local st = rec.model:GetAttribute("State")
	local nips = (rec.model:GetAttribute("Nips") :: number?) or 0
	if nips ~= rec.nips then
		rec.nips = nips
		rec.nipAt = now
	end
	if st == "Flop" then
		return "Beaten"
	elseif now - rec.nipAt < 0.5 then
		return "Attack"
	elseif st == "Hiss" then
		return "Tell"
	elseif rec.speed > S.RunSpeed then
		return "Run"
	elseif rec.speed > 0.4 or st == "Chase" then
		return "Walk"
	end
	return "Idle"
end

local function consider(inst: Instance)
	if inst:IsA("Model") and not recs[inst] then
		pending[inst] = true
	end
end

if B.Enabled and (B :: any).Iguana and S.Enabled then
	local folder = workspace:WaitForChild("Iguanas")
	folder.ChildAdded:Connect(consider)
	folder.ChildRemoved:Connect(function(c)
		recs[c :: Model] = nil
		pending[c :: Model] = nil
	end)
	for _, c in folder:GetChildren() do
		consider(c)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		local step = acc
		acc = 0
		local now = os.clock()
		if next(pending) and template() then
			for m in pending do
				if not m.Parent then
					pending[m] = nil
				elseif attach(m) then
					pending[m] = nil
				end
			end
		end
		for m, rec in recs do
			if not m.Parent then
				recs[m] = nil
				continue
			end
			local p = rec.body.Position
			local v = Vector3.new(p.X - rec.last.X, 0, p.Z - rec.last.Z).Magnitude / step
			rec.speed = rec.speed + (v - rec.speed) * 0.5
			rec.last = p
			local rig = rec.rig
			if rec.clips then
				local s = stateOf(rec, now)
				local fresh = s == "Attack" and rec.nipAt ~= rec.lastNip
				if fresh then
					rec.lastNip = rec.nipAt
				end
				BlenderSkin.Play(rec, s, fresh)
			elseif rig then
				BoneRig.SetState(rig, stateOf(rec, now))
				BoneRig.SetSpeed(rig, rec.speed) -- stride matches ground speed (no foot sliding)
			end
		end
	end)
end
