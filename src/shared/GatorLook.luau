--!strict
-- GatorLook: the Act I alligator's model and moves (Config.GATOR_LOOK). The server moves one whole body (whole-body
-- CFrame poses like the iguana). Used by HunterService (A-AI); server-side. On each client AnimalRigs.client hides the
-- one-piece mesh and draws a jointed gator (JointRig: jaw, tail, legs) on the hit box, driven by State + StateAt.
--
--   local model = GatorLook.Build()                 -- Model "Gator", PrimaryPart "Body" (hit box), pivot = waterline;
--                                                   -- tagged Config.CREATURE_RIGS.GatorTag for the clients
--   GatorLook.SetState(model, state)                -- call when the state changes (the clients' jaw, tail and legs)
--   model:PivotTo(base * GatorLook.Pose(state, t))  -- each step; base = where it is on the water, facing its way
--   GatorLook.SetEyes(model, true)                  -- red eyes = the tell; false = calm yellow
--
-- States for Pose: "Float" (a log: bobbing, eyes above water), "Swim" (wiggling forward), "Lunge" (t = seconds since the
-- snap began; rears up and thrusts), "Bonked" (t = seconds since the bonk; rolls and dips under), anything else = Float.
-- Parts: "Body" (invisible hit box), "Look" (mesh), "EyeL"/"EyeR" (neon), "Nose" (invisible, for bonk checks).

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent:WaitForChild("Config"))
local LookRetry = require(script.Parent:WaitForChild("LookRetry"))

local GatorLook = {}

local LOOK = Config.GATOR_LOOK
local GREEN = Color3.fromRGB(92, 128, 52)
local BELLY = Color3.fromRGB(222, 196, 120)

local template: MeshPart? = nil
local triedLoad = false

-- Loads the mesh once (yields the first time). Called by Build; HunterService may call it in Start to warm up.
function GatorLook.Load()
	if triedLoad then
		return
	end
	triedLoad = true
	if LOOK.Mesh == "" then
		return
	end
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(LOOK.Mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok or not result then
		warn("[GatorLook] mesh did not load, using blocks:", result)
		LookRetry.Later("Gator", function() -- let a later Build try again (a new asset can still be processing)
			triedLoad = false
		end)
		return
	end
	local mesh = result :: MeshPart
	mesh.TextureID = LOOK.Texture
	mesh.Size = LOOK.Size
	template = mesh
end

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

-- Fallback blocks (snout, head, body, tail, 4 legs), only when the mesh can't load.
local function blocks(model: Model, centre: CFrame)
	local s = LOOK.Size
	local w, h, l = s.X, s.Y, s.Z
	part(model, "BlockBody", Vector3.new(w * 0.8, h * 0.6, l * 0.38), centre * CFrame.new(0, 0, -l * 0.02), GREEN)
	part(model, "BlockHead", Vector3.new(w * 0.6, h * 0.55, l * 0.14), centre * CFrame.new(0, h * 0.02, -l * 0.27), GREEN)
	part(model, "BlockSnout", Vector3.new(w * 0.42, h * 0.3, l * 0.16), centre * CFrame.new(0, -h * 0.08, -l * 0.42), GREEN)
	part(model, "BlockBelly", Vector3.new(w * 0.7, h * 0.12, l * 0.36), centre * CFrame.new(0, -h * 0.32, -l * 0.02), BELLY)
	part(model, "BlockTail", Vector3.new(w * 0.4, h * 0.36, l * 0.36), centre * CFrame.new(0, -h * 0.05, l * 0.33), GREEN)
	for _, sx in { -1, 1 } do
		for _, z in { -0.15, 0.12 } do
			part(model, "BlockLeg", Vector3.new(w * 0.25, h * 0.3, l * 0.07), centre * CFrame.new(sx * w * 0.5, -h * 0.25, l * z), GREEN)
		end
	end
end

function GatorLook.Build(): Model
	GatorLook.Load()
	local model = Instance.new("Model")
	model.Name = "Gator"
	local centre = CFrame.new(0, -LOOK.FloatDepth, 0)

	local body = part(model, "Body", LOOK.Size, centre, GREEN)
	body.Transparency = 1
	body.CanQuery = true
	model.PrimaryPart = body

	local mesh = template
	if mesh then
		local look = mesh:Clone()
		look.Name = "Look"
		look.CFrame = centre
		look.Anchored = true
		look.CanCollide = false
		look.CanTouch = false
		look.CanQuery = false
		look.Parent = model
	else
		blocks(model, centre)
	end

	for _, sx in { -1, 1 } do
		local o = LOOK.EyeOffset
		local eye = part(model, if sx < 0 then "EyeL" else "EyeR", Vector3.one * LOOK.EyeSize, centre * CFrame.new(sx * o.X, o.Y, o.Z), LOOK.EyeCalm)
		eye.Shape = Enum.PartType.Ball
		eye.Material = Enum.Material.Neon
	end

	local nose = part(model, "Nose", Vector3.new(LOOK.Size.X * 0.45, LOOK.Size.Y * 0.4, LOOK.Size.Z * 0.18), centre * CFrame.new(0, 0, -LOOK.Size.Z * 0.42), GREEN)
	nose.Transparency = 1
	nose.CanQuery = true

	model.WorldPivot = CFrame.new()
	model:SetAttribute("Angry", false)
	model:SetAttribute("State", "Float")
	model:SetAttribute("StateAt", workspace:GetServerTimeNow())
	CollectionService:AddTag(model, Config.CREATURE_RIGS.GatorTag)
	return model
end

-- "Float" | "Swim" | "Lunge" | "Bonked". StateAt (server time) lets each client time the lunge's jaw snap.
function GatorLook.SetState(model: Model, state: string)
	if model:GetAttribute("State") == state then
		return
	end
	model:SetAttribute("State", state)
	model:SetAttribute("StateAt", workspace:GetServerTimeNow())
end

function GatorLook.SetEyes(model: Model, angry: boolean)
	if model:GetAttribute("Angry") == angry then
		return
	end
	model:SetAttribute("Angry", angry)
	local color = if angry then LOOK.EyeAngry else LOOK.EyeCalm
	for _, name in { "EyeL", "EyeR" } do
		local eye = model:FindFirstChild(name)
		if eye and eye:IsA("BasePart") then
			eye.Color = color
			eye.Size = Vector3.one * (if angry then LOOK.EyeSize * 1.25 else LOOK.EyeSize)
		end
	end
end

-- Offset from the gator's place on the water (multiply after base). t: a running clock for Float/Swim, seconds since
-- the move began for Lunge/Bonked.
function GatorLook.Pose(state: string, t: number): CFrame
	if state == "Swim" then
		local yaw = math.rad(LOOK.SwimWiggleDegrees) * math.sin(t * 2 * math.pi / LOOK.SwimWiggleSeconds)
		return CFrame.new(0, LOOK.Bob * 0.5 * math.sin(t * 4), 0) * CFrame.Angles(0, yaw, 0)
	elseif state == "Lunge" then
		local a = math.clamp(t / LOOK.LungeSeconds, 0, 1)
		local up = math.sin(a * math.pi) -- rises and falls back
		local fwd = 1 - (1 - a) * (1 - a) -- fast start
		-- pitch around the tail end so the head comes up out of the water
		local tail = CFrame.new(0, 0, LOOK.Size.Z * 0.4)
		return CFrame.new(0, LOOK.LungeRise * up, -LOOK.LungeForward * fwd)
			* tail
			* CFrame.Angles(math.rad(LOOK.LungePitchDegrees) * up, 0, 0)
			* tail:Inverse()
	elseif state == "Bonked" then
		local a = math.clamp(t / LOOK.BonkedSeconds, 0, 1)
		local dip = math.sin(a * math.pi)
		local roll = math.rad(LOOK.BonkedRollDegrees) * math.sin(math.min(a * 2, 1) * math.pi)
		return CFrame.new(0, -LOOK.BonkedDip * dip, LOOK.Size.Z * 0.15 * a) * CFrame.Angles(0, 0, roll)
	end
	return CFrame.new(0, LOOK.Bob * math.sin(t * 2 * math.pi / LOOK.BobSeconds), 0)
end

return GatorLook
