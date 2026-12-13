--!strict
-- SaucerLook (a/blender-2, 2026-12-12; boss: "the UFOs look very bad"). Looks only, this client only.
-- Draws the Blender toy UFO (Config.BLENDER_MODELS.Saucer: pearl hull, purple belly, spinning teal rim with 12 round
-- lights, glass dome with a little green pilot, beacon, hatch) over every saucer ("DeepLight") and the mothership in
-- workspace.Aliens. The server's old Body mesh is hidden here (LocalTransparencyModifier); the Core (the glowing ball
-- you hit) and the Beam stay as they are. Everything is welded to the server's Body, so it follows every rise, dip,
-- bob and tip the server and BossLife do.
--   Rim + lights spin (faster on the tell / a roar), the lights chase in the Core's colour (cyan calm, red on the
--   tell), the hatch swings open while it dips low or is beaten, the pilot bobs and ducks when it is hit.
-- If the model never loaded, nothing changes and the old look stays.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local B = Config.BLENDER_MODELS
local S = Config.SAUCER_LOOK

type Spin = { part: BasePart, weld: Weld, base: CFrame } -- base = place in the saucer-centre frame
type Rec = {
	model: Model,
	body: BasePart,
	core: BasePart?,
	skin: Model,
	centre: CFrame, -- saucer centre in the Body's frame
	spins: { Spin },
	lights: { BasePart },
	beacon: BasePart?,
	hatch: Spin?,
	pilot: Spin?,
	legs: { Spin }, -- realism-7 landing legs
	deploy: number, -- 0 folded .. 1 let down
	k: number, -- template units -> studs
	angle: number,
	open: number,
	health: number,
	hitAt: number,
	mother: boolean,
	spot: SpotLight?,
}

local recs: { [Model]: Rec } = {}
local tried: { [Model]: number } = {}

local function template(): Model?
	local f = ReplicatedStorage:FindFirstChild("BlenderModels")
	local m = f and f:FindFirstChild("Saucer")
	return if m and m:IsA("Model") then m else nil
end

local function attach(model: Model): boolean
	local t = template()
	local body = model:FindFirstChild("Body")
	if not t or not body or not body:IsA("BasePart") then
		return false
	end
	local mother = model.Name == "Mothership"
	local core = model:FindFirstChild("Core")
	local skin = t:Clone()
	skin.Name = "SaucerSkin"
	local _, size = skin:GetBoundingBox()
	local width = if mother then body.Size.X * S.MotherWidth else S.Width
	local k = width / math.max(size.X, 0.01)
	-- template parts are placed round the template origin (the saucer centre); keep those places, scaled
	local places: { [BasePart]: CFrame } = {}
	for _, d in skin:GetDescendants() do
		if d:IsA("BasePart") then
			places[d] = d.CFrame
		end
	end
	skin:ScaleTo(skin:GetScale() * k)
	-- where the saucer centre goes, in the Body's frame
	local centre: CFrame
	if core and core:IsA("BasePart") and not mother then
		local c = body.CFrame:PointToObjectSpace(core.Position)
		centre = CFrame.new(0, c.Y + core.Size.Y * 0.2 + S.HatchBelow * k, 0)
	else
		centre = CFrame.new(0, -body.Size.Y * S.MotherDrop, 0)
	end
	local rec: Rec = {
		model = model,
		body = body,
		core = if core and core:IsA("BasePart") then core else nil,
		skin = skin,
		centre = centre,
		spins = {},
		lights = {},
		beacon = nil,
		hatch = nil,
		pilot = nil,
		legs = {},
		deploy = 0,
		k = k,
		angle = 0,
		open = 0,
		health = (model:GetAttribute("Health") :: number?) or 0,
		hitAt = -math.huge,
		mother = mother,
		spot = nil,
	}
	for part, at in places do
		local base = CFrame.new(at.Position * k) * at.Rotation
		part.Anchored = false
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Massless = true
		part.CastShadow = false
		local w = Instance.new("Weld")
		w.Part0 = body
		w.Part1 = part
		w.C0 = centre * base
		w.Parent = part
		local n = part.Name
		if string.sub(n, 1, 5) == "Light" then
			part.Material = Enum.Material.Neon
			table.insert(rec.lights, part)
			table.insert(rec.spins, { part = part, weld = w, base = base })
		elseif n == "Rim" then
			table.insert(rec.spins, { part = part, weld = w, base = base })
		elseif n == "Beacon" then
			part.Material = Enum.Material.Neon
			part.Color = S.Calm
			rec.beacon = part
		elseif n == "Dome" then
			part.Transparency = S.DomeGlass
			part.Material = Enum.Material.Glass
		elseif n == "Hatch" then
			rec.hatch = { part = part, weld = w, base = base }
		elseif n == "Pilot" then
			rec.pilot = { part = part, weld = w, base = base }
		elseif string.sub(n, 1, 3) == "Leg" then
			table.insert(rec.legs, { part = part, weld = w, base = base })
		end
	end
	table.sort(rec.lights, function(a, b)
		return a.Name < b.Name
	end)
	-- The server's Core light sits right under the hull and washed the whole saucer out to white. Here it is turned
	-- off and a spotlight under the hull shines down on the deck instead (same colour, same reach); a small light in
	-- the dome shows the pilot at night.
	for part in places do
		if part.Name == "Hull" then
			local core2 = rec.core
			if core2 then
				for _, l in core2:GetChildren() do
					if l:IsA("PointLight") then
						l.Enabled = false
					end
				end
				local spot = Instance.new("SpotLight")
				spot.Name = "DownGlow"
				spot.Face = Enum.NormalId.Bottom
				spot.Angle = 110
				spot.Range = S.DownGlowRange
				spot.Brightness = S.DownGlowBrightness
				spot.Color = core2.Color
				spot.Parent = part
				rec.spot = spot
			end
		elseif part.Name == "Pilot" then
			local l = Instance.new("PointLight")
			l.Range = 6 * k
			l.Brightness = 1
			l.Color = Color3.fromRGB(200, 255, 220)
			l.Parent = part
		end
	end
	skin.Parent = model
	body.LocalTransparencyModifier = 1
	recs[model] = rec
	return true
end

local function step(rec: Rec, dt: number, now: number)
	local m = rec.model
	local state = m:GetAttribute("State")
	local mood = m:GetAttribute("Mood")
	local h = (m:GetAttribute("Health") :: number?) or rec.health
	if h < rec.health then
		rec.hitAt = now
	end
	rec.health = h
	local spin = S.Spin.Idle
	if rec.mother then
		spin = S.Spin.Mother
	elseif state == "Beaten" or state == "Leave" then
		spin = S.Spin.Slow
	elseif mood == "Roar" then
		spin = S.Spin.Roar
	elseif state == "Tell" then
		spin = S.Spin.Tell
	end
	rec.angle = (rec.angle + spin * dt) % (math.pi * 2)
	local turn = CFrame.Angles(0, rec.angle, 0)
	for _, s in rec.spins do
		s.weld.C0 = rec.centre * turn * s.base
	end
	-- lights chase round in the core's colour (cyan calm, red on the tell)
	local core = rec.core
	local on = if core then core.Color else S.Calm
	local n = #rec.lights
	if n > 0 then
		local head = (now * S.ChaseHz) % n
		for i, l in rec.lights do
			local d = (head - (i - 1)) % n
			local a = math.clamp(1 - d / S.Tail, 0, 1)
			l.Color = S.Dim:Lerp(on, 0.35 + 0.65 * a)
		end
	end
	local spot = rec.spot
	if spot then
		spot.Color = on
	end
	local beacon = rec.beacon
	if beacon then
		beacon.Color = S.Dim:Lerp(on, 0.5 + 0.5 * math.abs(math.sin(now * 3)))
	end
	-- hatch: open while it dips low or is beaten
	local hatch = rec.hatch
	if hatch then
		local want = if state == "Dip" or state == "Beaten" then 1 else 0
		rec.open += (want - rec.open) * math.min(1, dt * 5)
		hatch.weld.C0 = rec.centre * hatch.base * CFrame.Angles(math.rad(-S.HatchOpen * rec.open), 0, 0) -- negative = swings down
	end
	-- landing legs: folded flat against the belly; let down while it dips low or is beaten (each turns on its hinge)
	local L = (S :: any).Legs
	if L and #rec.legs > 0 then
		local want = if not rec.mother and (state == "Dip" or state == "Beaten") then 1 else 0
		rec.deploy += (want - rec.deploy) * math.min(1, dt * L.Speed)
		local e = rec.deploy * rec.deploy * (3 - 2 * rec.deploy)
		for _, s in rec.legs do
			local p = s.base.Position
			local d = Vector3.new(p.X, 0, p.Z)
			d = if d.Magnitude > 1e-3 then d.Unit else Vector3.xAxis
			local hinge = d * L.HingeOut * rec.k + Vector3.yAxis * L.HingeY * rec.k
			-- a turn of +a round (up x out) swings the foot down and out, so folding up is a negative turn
			local fold = CFrame.fromAxisAngle(Vector3.yAxis:Cross(d), -math.rad(L.Fold) * (1 - e))
			s.weld.C0 = rec.centre * CFrame.new(hinge) * fold * CFrame.new(-hinge) * s.base
		end
	end
	-- pilot: bobs and looks round; ducks and shakes when the saucer is hit
	local pilot = rec.pilot
	if pilot then
		local since = now - rec.hitAt
		local duck = if since < 0.6 then (1 - since / 0.6) else 0
		local shake = duck * math.sin(now * 50) * 0.15
		pilot.weld.C0 = rec.centre * pilot.base
			* CFrame.new(0, math.sin(now * 2.2) * 0.08 - duck * 0.5, 0)
			* CFrame.Angles(0, math.sin(now * 0.7) * 0.6 + shake, shake)
	end
end

if B.Enabled and (B :: any).Saucer and S.Enabled then
	local aliens = workspace:WaitForChild("Aliens")
	local cam = workspace.CurrentCamera
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		for _, m in aliens:GetChildren() do
			if m:IsA("Model") and (m.Name == "DeepLight" or m.Name == "Mothership") and not recs[m]
				and now >= (tried[m] or 0) then
				tried[m] = now + 5
				local ok, err = pcall(attach, m)
				if not ok then
					warn("[SaucerLook] " .. tostring(err))
				end
			end
		end
		local camPos = (cam or workspace.CurrentCamera).CFrame.Position
		for m, rec in recs do
			if not m.Parent then
				recs[m] = nil
				tried[m] = nil
				continue
			end
			if (rec.body.Position - camPos).Magnitude < (if rec.mother then S.MotherRange else S.Range) then
				step(rec, dt, now)
			end
		end
		for m in tried do
			if not m.Parent then
				tried[m] = nil
			end
		end
	end)
end
