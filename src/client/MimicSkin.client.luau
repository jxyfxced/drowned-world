--!strict
-- MimicSkin (a/blender-2, 2026-12-12; boss: enemies look rough next to something made in Blender). Looks only, this
-- client only. Once a mimic shows itself (attribute Revealed), the Blender crate mimic (Config.BLENDER_MODELS.
-- CrateMimic: plank crate, plank-lid mouth with teeth, tongue, glowing eyes, four purple legs, real bones) is welded
-- onto its Body and the old look (Studio AI crate mesh and the code-built eyes/teeth/lid) is hidden here. BoneRig
-- (profile BigLid: same bone names) chomps the lid, wags the tongue and walks the legs.
-- Kept as they are: the Body (hit box), the WeakGlow bulb (weak spot) and the health bar. Disguised mimics (a plank
-- or crate floating in the sea) are left alone. State from the server: Strike (a bite), WindUp (the tell), Health.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local BoneRig = require(script.Parent:WaitForChild("BoneRig"))
local BlenderSkin = require(script.Parent:WaitForChild("BlenderSkin"))

local B = Config.BLENDER_MODELS
local S = Config.MIMIC_SKIN

local KEEP: { [string]: boolean } = { Body = true, WeakGlow = true }

type Rec = {
	model: Model,
	body: BasePart,
	skin: Model,
	rig: BoneRig.Rig?,
	clips: { [string]: AnimationTrack }?, -- realism-6: CrateMimic.Clips (Blender) instead of BoneRig
	clipNow: string?,
	lastKick: number,
	last: Vector3,
	speed: number,
	strike: number,
	strikeAt: number,
	wind: number,
	windAt: number,
	health: number,
	hitAt: number,
}

local recs: { [Model]: Rec } = {}

local function template(): Model?
	local f = ReplicatedStorage:FindFirstChild("BlenderModels")
	local m = f and f:FindFirstChild("CrateMimic")
	return if m and m:IsA("Model") then m else nil
end

local function hide(d: Instance, skin: Model)
	if d:IsA("BasePart") and not KEEP[d.Name] and not d:IsDescendantOf(skin) then
		d.LocalTransparencyModifier = 1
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
	-- template origin = ground under the crate centre, facing -Z (Blender export); fit its height to the Body's
	local k = body.Size.Y * S.Height / mesh.Size.Y
	local offset = mesh.CFrame
	local skin = t:Clone()
	skin.Name = "CrateMimicSkin"
	skin:ScaleTo(skin:GetScale() * k)
	local part = skin:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
	local feet = body.CFrame * CFrame.new(0, -body.Size.Y / 2 + S.Lift, 0)
	local want = feet * CFrame.new(offset.Position * k) * offset.Rotation
	for _, d in skin:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Massless = true
		end
	end
	local w = Instance.new("Weld")
	w.Part0 = body
	w.Part1 = part
	w.C0 = body.CFrame:ToObjectSpace(want)
	w.Parent = part
	skin.Parent = model
	for _, d in model:GetDescendants() do
		hide(d, skin)
	end
	body.LocalTransparencyModifier = 1
	model.DescendantAdded:Connect(function(d)
		hide(d, skin)
	end)
	local ids = (B :: any).CrateMimic.Clips
	local clips = if ids then BlenderSkin.LoadClips(skin, ids) else nil
	local rig = if clips then nil else BoneRig.new(part, S.Profile)
	if rig then
		BoneRig.Track(rig)
	end
	recs[model] = {
		model = model,
		body = body,
		skin = skin,
		rig = rig,
		clips = clips,
		lastKick = -math.huge,
		last = body.Position,
		speed = 0,
		strike = (model:GetAttribute("Strike") :: number?) or 0,
		strikeAt = -math.huge,
		wind = (model:GetAttribute("WindUp") :: number?) or 0,
		windAt = -math.huge,
		health = (model:GetAttribute("Health") :: number?) or 0,
		hitAt = -math.huge,
	}
	return true
end

local function stateOf(rec: Rec, now: number): string
	local m = rec.model
	local s = (m:GetAttribute("Strike") :: number?) or 0
	if s ~= rec.strike then
		rec.strike = s
		rec.strikeAt = now
	end
	local w = (m:GetAttribute("WindUp") :: number?) or 0
	if w ~= rec.wind then
		rec.wind = w
		rec.windAt = now
	end
	local h = (m:GetAttribute("Health") :: number?) or rec.health
	if h < rec.health then
		rec.hitAt = now
	end
	rec.health = h
	if h <= 0 then
		return "Beaten"
	elseif now - rec.hitAt < 0.4 then
		return "Hit"
	elseif now - rec.strikeAt < 0.5 then
		return "Attack"
	elseif now - rec.windAt < 0.8 then
		return "Tell"
	elseif rec.speed > 9 then
		return "Run"
	elseif rec.speed > 0.6 then
		return "Walk"
	end
	return "Idle"
end

if B.Enabled and (B :: any).CrateMimic and S.Enabled then
	local folder = workspace:WaitForChild("Mimics")
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		local step = acc
		acc = 0
		local now = os.clock()
		local t = template()
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and not recs[m] and t and m:GetAttribute("Revealed") == true then
				attach(m)
			end
		end
		for m, rec in recs do
			if not m.Parent then
				recs[m] = nil
				continue
			end
			local p = rec.body.Position
			local v = Vector3.new(p.X - rec.last.X, 0, p.Z - rec.last.Z).Magnitude / step
			rec.speed += (v - rec.speed) * 0.5
			rec.last = p
			local rig = rec.rig
			if rec.clips then
				local s = stateOf(rec, now)
				local kick = if s == "Attack" then rec.strikeAt elseif s == "Hit" then rec.hitAt else nil
				local fresh = kick ~= nil and kick ~= rec.lastKick
				if fresh then
					rec.lastKick = kick :: number
				end
				BlenderSkin.Play(rec, s, fresh)
			elseif rig then
				BoneRig.SetState(rig, stateOf(rec, now))
			end
		end
	end)
end
