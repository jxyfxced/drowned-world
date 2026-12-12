--!strict
-- BlenderSkin: puts a Blender-made skinned model (real bones) over a JointRig creature, on this client only
-- (2026-12-12, Config.BLENDER_MODELS). The server loads each model once into ReplicatedStorage.BlenderModels
-- (BlenderModels service). JointRig calls Attach when its creature has one; the skinned model is welded onto the rig's
-- body piece (so it rides every body bob, lunge and flop JointRig already does), sized to the same box, and its bones
-- are posed by BoneRig from the creature's state. The old part pieces are hidden on this client only; if the model
-- never loaded, nothing changes and the old look stays. Hit boxes, tags and weak spots are the server's and untouched.
--   BlenderSkin.For(rigKey): string?          -- the BLENDER_MODELS name covering this JointRig key, if loaded
--   BlenderSkin.Attach(name, bodyPart, bodyCF, rootCF, fit): Skin?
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

function BlenderSkin.For(rigKey: string): string?
	local name = byRig[rigKey]
	if name and template(name) then
		return name
	end
	return nil
end

-- bodyCF = where the rig's body piece is this frame, rootCF = the creature's middle (facing -Z), fit = its box (studs)
function BlenderSkin.Attach(name: string, bodyPart: BasePart, bodyCF: CFrame, rootCF: CFrame, fit: Vector3): Skin?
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
			d.CastShadow = false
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
	m.Parent = bodyPart.Parent
	local def = (B :: any)[name]
	local rig = BoneRig.new(m, def and def.Profile)
	if rig then
		BoneRig.Track(rig)
	end
	return { model = m, rig = rig, name = name, parts = parts, angry = false }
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
	if not rig then
		return
	end
	local P = rig.params
	local attackAt = params.attackAt
	local hitAt = params.hitAt
	local s: string
	if state == "Beaten" then
		s = "Beaten"
	elseif hitAt and t - hitAt < 0.45 then
		s = "Hit"
	elseif (attackAt and t - attackAt < P.AttackTime) or state == "Lunge" or state == "Latch" then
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
end

function BlenderSkin.SetAngry(skin: Skin, on: boolean)
	if skin.angry == on then
		return
	end
	skin.angry = on
	local def = (B :: any)[skin.name]
	local id = if on and def.Angry then def.Angry else def.Texture
	for _, p in skin.parts do
		p.TextureID = "rbxassetid://" .. tostring(id)
	end
end

return BlenderSkin
