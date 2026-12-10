--!strict
-- Creature hurt move (row 14 "characters move": hurt). Looks only, on each client: when the server lowers a creature's
-- "Health" attribute, the creature flashes white and fades back, and a little burst of sparks pops where it is. A last
-- hit (Health 0) pops a bigger burst. The server still decides every hit; this script only watches the attribute.
-- No CFrame changes here, so CreatureLife's wobble is never disturbed. Tunables: Config.CREATURE_HURT.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.CREATURE_HURT
local camera = workspace.CurrentCamera

local function where(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function sparks(at: Vector3, count: number)
	if count <= 0 then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = "HurtSparks"
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local p = Instance.new("ParticleEmitter")
	p.Enabled = false
	p.Color = ColorSequence.new(C.SparkColor)
	p.LightEmission = 0.8
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	p.Lifetime = NumberRange.new(0.3, 0.55)
	p.Speed = NumberRange.new(12, 22)
	p.SpreadAngle = Vector2.new(180, 180)
	p.Drag = 6
	p.Acceleration = Vector3.new(0, -20, 0)
	p.Parent = a
	p:Emit(count)
	task.delay(1.2, function()
		a:Destroy()
	end)
end

local function flash(inst: Instance)
	local h = Instance.new("Highlight")
	h.Name = "HurtFlash"
	h.FillColor = C.FlashColor
	h.OutlineColor = C.FlashColor
	h.FillTransparency = 0.1
	h.OutlineTransparency = 0.3
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = inst
	h.Parent = inst
	local t = TweenService:Create(h, TweenInfo.new(C.FlashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	})
	t.Completed:Once(function()
		h:Destroy()
	end)
	t:Play()
end

local watched: { [Instance]: boolean } = {}

local function watch(inst: Instance)
	if watched[inst] or not (inst:IsA("Model") or inst:IsA("BasePart")) then
		return
	end
	watched[inst] = true
	local last = inst:GetAttribute("Health")
	inst:GetAttributeChangedSignal("Health"):Connect(function()
		local now = inst:GetAttribute("Health")
		local was = last
		last = now
		if type(now) ~= "number" or type(was) ~= "number" or now >= was then
			return -- first value, a heal or a reset: no hurt move
		end
		local at = where(inst)
		if not at or (at - camera.CFrame.Position).Magnitude > C.Range then
			return
		end
		flash(inst)
		sparks(at, if now <= 0 then C.BigHitSparks else C.Sparks)
	end)
	inst.AncestryChanged:Connect(function(_, parent)
		if not parent then
			watched[inst] = nil
		end
	end)
end

local function watchFolder(folder: Instance)
	folder.ChildAdded:Connect(watch)
	for _, child in folder:GetChildren() do
		watch(child)
	end
end

for _, name in C.Folders do
	task.spawn(function()
		local folder = workspace:WaitForChild(name, math.huge)
		if folder then
			watchFolder(folder)
		end
	end)
end
