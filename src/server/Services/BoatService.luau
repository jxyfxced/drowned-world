--!strict
-- Boats (brother A 2026-12-10: "also transportation", then "couple different boats, add something they have in
-- Florida", "boat physics", "a better graphic boat 3d"). Places are 200-800 studs from the raft, so a crew can craft a
-- boat (Config.CRAFT_RECIPES): a Dinghy from the drowned marina, a Jet Ski (fast) or a Florida swamp Airboat (big fan,
-- 4 seats, slides in turns). While anyone on the crew has one in their bag, it is moored at the raft's east edge.
--  * "Drive" (crew only) seats you at the wheel; W/S or the stick = go/back, A/D = turn, jump = out. "Ride" = a seat.
--  * Arcade boat physics on the server (anchored, CFrame each Heartbeat from the VehicleSeat's Throttle/Steer):
--    momentum, sideways drift that the hull's Grip slowly stops, smooth turning, nose up with speed, lean in turns,
--    bob on the waves, a bounce back off land, buildings and rafts. It stays on open water.
--  * Looks: plain parts, or a Studio AI mesh when the place has one (MapTemplates model tagged "BoatLook", attribute
--    Kind = the boat, optional Yaw degrees to turn its bow to -Z); the plain parts then hide, the seats stay.
--  * Left empty far away for BOAT_RETURN_SECONDS, it drifts home to its mooring.
--  * Water: a wake behind, bow spray when fast or sliding, a big splash and a splash sound on a bump.
--  * Crash: a bump faster than BOAT_CRASH_FRACTION of top speed throws every rider off (Remotes.BoatCrash tells
--    their client to fly) and takes BOAT_CRASH_DAMAGE. Easy to avoid: the model's attribute SlowDown turns true
--    when you're that fast with something close ahead, and Boat.client shows "Slow down!".
-- Tunables: Config.BOATS, BOAT_ORDER, BOAT_RETURN_SECONDS, BOAT_BOUNCE, BOAT_CRASH_*, BOAT_WARN_SECONDS,
-- BOAT_SPRAY_FRACTION.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light"))
local DinghyLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DinghyLook"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))

local BoatService = {}

local SEA_Y = Config.RAFT_DECK_Y -- the terrain sea's top (it rounds up to the deck's middle)
local HULL_Y = SEA_Y + 0.35

type Boat = {
	raft: Model,
	kind: string,
	model: Model,
	seat: VehicleSeat,
	yaw: number,
	yawRate: number,
	pos: Vector3,
	vel: Vector3,
	home: CFrame,
	idleSince: number,
	bumpAt: number,
	blades: { { part: BasePart, offset: CFrame } },
}
local boats: { [Model]: { [string]: Boat } } = {}
local folder: Folder
local crashEvent: RemoteEvent

-- In a movie or just spawned: no harm (GearService.IsSafe; brother A 2026-12-11 "nothing should be able to harm you
-- 15s in"). Required lazily: GearService loads after this service.
local function safe(hum: Humanoid): boolean
	local player = Players:GetPlayerFromCharacter(hum.Parent)
	return player ~= nil and (require(script.Parent:WaitForChild("GearService")) :: any).IsSafe(player)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3)
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = Enum.Material.SmoothPlastic
	w.Parent = parent
end

-- Where a boat waits: off the raft's easternmost edge floor, bow out to sea; each kind a little further along.
local function mooring(raft: Model, kind: string): CFrame?
	local best: BasePart? = nil
	for _, p in Light.EdgePieces(raft) do
		if not best or p.Position.X > best.Position.X then
			best = p
		end
	end
	if not best then
		return nil
	end
	-- in a row along the edge, bow to stern with a 2-stud gap, centred on that floor
	local total = 0
	for _, k in Config.BOAT_ORDER do
		total += Config.BOATS[k].Size.Z + 2
	end
	local z = best.Position.Z - total / 2
	for _, k in Config.BOAT_ORDER do
		local len = Config.BOATS[k].Size.Z
		if k == kind then
			z += len / 2
			break
		end
		z += len + 2
	end
	local at = Vector3.new(best.Position.X + best.Size.X / 2 + Config.BOATS[kind].Size.X / 2 + 1, HULL_Y, z)
	return CFrame.lookAt(at, at + Vector3.new(0, 0, -1))
end

local function seatOf(m: Model, name: string, cf: CFrame, size: Vector3, driver: boolean): Seat | VehicleSeat
	local seat: any = Instance.new(if driver then "VehicleSeat" else "Seat")
	seat.Name = name
	seat.Anchored = true
	seat.Size = size
	seat.CFrame = cf
	seat.Transparency = 1
	seat.CanTouch = false -- no sitting by bumping into it: the prompts seat you
	if driver then
		seat.HeadsUpDisplay = false
	end
	seat.Parent = m
	return seat
end

-- The plain-parts look of each boat, built at the origin facing -Z. Returns the driver seat.
local WHITE = Color3.fromRGB(245, 245, 240)
local RED = Color3.fromRGB(220, 60, 50)
local WOOD = Color3.fromRGB(150, 104, 64)
local DARK = Color3.fromRGB(40, 44, 52)
local LOOKS: { [string]: (Model) -> () } = {
	Dinghy = function(m: Model)
		local o = CFrame.new()
		m.PrimaryPart = part(m, "Hull", Vector3.new(4.4, 1.2, 7), o, WHITE)
		part(m, "Stripe", Vector3.new(4.5, 0.3, 7.05), o * CFrame.new(0, 0.3, 0), RED)
		part(m, "Floor", Vector3.new(3.6, 0.1, 6.4), o * CFrame.new(0, 0.62, 0), WOOD, Enum.Material.WoodPlanks)
		wedge(m, "Bow", Vector3.new(4.4, 1.2, 2.4), o * CFrame.new(0, 0, -4.7) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.pi), WHITE)
		for _, x in { -2.15, 2.15 } do
			part(m, "Rail", Vector3.new(0.3, 0.4, 7), o * CFrame.new(x, 0.75, 0), WHITE)
		end
		part(m, "Bench", Vector3.new(3.6, 0.3, 1), o * CFrame.new(0, 0.9, -1.6), WOOD, Enum.Material.Wood)
		part(m, "BackBench", Vector3.new(2, 0.3, 1.4), o * CFrame.new(0, 0.9, 1.9), WOOD, Enum.Material.Wood)
		seatOf(m, "DriverSeat", o * CFrame.new(0, 0.95, 1.9), Vector3.new(2, 0.4, 1.6), true)
		seatOf(m, "Seat1", o * CFrame.new(0, 0.95, -1.6), Vector3.new(2, 0.4, 1.4), false)
		part(m, "Motor", Vector3.new(1, 1.4, 1), o * CFrame.new(0, 1.1, 3.8), DARK, Enum.Material.Metal)
		part(m, "MotorCap", Vector3.new(1.1, 0.4, 1.1), o * CFrame.new(0, 1.9, 3.8), RED)
		part(m, "Prop", Vector3.new(0.3, 1.4, 0.3), o * CFrame.new(0, -0.2, 3.8), Color3.fromRGB(70, 74, 80), Enum.Material.Metal)
	end,
	JetSki = function(m: Model)
		local o = CFrame.new()
		local YELLOW = Color3.fromRGB(255, 205, 40)
		local BLUE = Color3.fromRGB(30, 120, 220)
		m.PrimaryPart = part(m, "Hull", Vector3.new(2.8, 1.1, 5), o, YELLOW)
		wedge(m, "Bow", Vector3.new(2.8, 1.1, 2), o * CFrame.new(0, 0, -3.5) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.pi), YELLOW)
		part(m, "Stripe", Vector3.new(2.85, 0.3, 5.05), o * CFrame.new(0, -0.2, 0), BLUE)
		part(m, "Saddle", Vector3.new(1.4, 0.6, 3.2), o * CFrame.new(0, 0.85, 0.6), DARK)
		part(m, "Dash", Vector3.new(2, 0.8, 1), o * CFrame.new(0, 0.9, -1.6), BLUE)
		part(m, "Bars", Vector3.new(2.4, 0.25, 0.25), o * CFrame.new(0, 1.55, -1.3), DARK, Enum.Material.Metal)
		part(m, "Rear", Vector3.new(2.4, 0.3, 0.6), o * CFrame.new(0, 0.6, 2.4), BLUE)
		seatOf(m, "DriverSeat", o * CFrame.new(0, 1.15, -0.1), Vector3.new(1.4, 0.4, 1.4), true)
		seatOf(m, "Seat1", o * CFrame.new(0, 1.15, 1.5), Vector3.new(1.4, 0.4, 1.2), false)
		part(m, "Prop", Vector3.new(0.6, 0.6, 0.4), o * CFrame.new(0, -0.3, 2.6), DARK, Enum.Material.Metal)
	end,
	Airboat = function(m: Model)
		local o = CFrame.new()
		local TEAL = Color3.fromRGB(30, 170, 160)
		local ORANGE = Color3.fromRGB(255, 140, 40)
		m.PrimaryPart = part(m, "Hull", Vector3.new(6.5, 1, 10), o, TEAL)
		wedge(m, "Bow", Vector3.new(6.5, 1, 2), o * CFrame.new(0, 0.35, -5.9) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.pi), TEAL)
		part(m, "Deck", Vector3.new(6.1, 0.1, 9.6), o * CFrame.new(0, 0.52, 0), Color3.fromRGB(110, 110, 104), Enum.Material.DiamondPlate)
		for _, x in { -3.15, 3.15 } do
			part(m, "Rail", Vector3.new(0.3, 0.5, 10), o * CFrame.new(x, 0.75, 0), ORANGE)
		end
		part(m, "Bench", Vector3.new(5, 0.5, 1.2), o * CFrame.new(0, 1, -2.4), WOOD, Enum.Material.Wood)
		part(m, "Tower", Vector3.new(1.6, 2.6, 1.6), o * CFrame.new(0, 1.8, 1.8), Color3.fromRGB(80, 84, 90), Enum.Material.Metal)
		part(m, "Chair", Vector3.new(1.8, 0.4, 1.8), o * CFrame.new(0, 3.2, 1.8), WOOD, Enum.Material.Wood)
		seatOf(m, "DriverSeat", o * CFrame.new(0, 3.45, 1.8), Vector3.new(1.6, 0.4, 1.6), true)
		for i, x in { -1.6, 0, 1.6 } do
			seatOf(m, `Seat{i}`, o * CFrame.new(x, 1.35, -2.4), Vector3.new(1.4, 0.4, 1.1), false)
		end
		local cage = part(m, "Cage", Vector3.new(0.4, 6, 6), o * CFrame.new(0, 3.8, 4.4) * CFrame.Angles(0, math.rad(90), 0), ORANGE, Enum.Material.Metal)
		cage.Shape = Enum.PartType.Cylinder
		cage.Transparency = 0.55
		part(m, "Engine", Vector3.new(1.6, 1.6, 1.4), o * CFrame.new(0, 3.8, 3.5), DARK, Enum.Material.Metal)
		for b = 0, 1 do
			part(m, "Blade", Vector3.new(0.6, 5.2, 0.2), o * CFrame.new(0, 3.8, 4.15) * CFrame.Angles(0, 0, b * math.pi / 2), Color3.fromRGB(240, 240, 240))
		end
		part(m, "Prop", Vector3.new(0.4, 0.4, 0.4), o * CFrame.new(0, 3.8, 4.6), DARK)
	end,
}

-- A Studio AI mesh for this boat, if the shared place has one (MapService moved Workspace.Map to MapTemplates).
local function meshLook(kind: string): Instance?
	for _, t in CollectionService:GetTagged("BoatLook") do
		if t:GetAttribute("Kind") == kind and t:IsDescendantOf(game:GetService("ReplicatedStorage")) then
			return t
		end
	end
	return nil
end

local function build(raft: Model, kind: string, home: CFrame): (Model, VehicleSeat)
	local info = Config.BOATS[kind]
	local m = Instance.new("Model")
	m.Name = kind
	m:SetAttribute("Raft", raft.Name)
	m:SetAttribute("Boat", kind)
	LOOKS[kind](m)
	local hull = m.PrimaryPart :: BasePart
	local seat = m:FindFirstChild("DriverSeat") :: VehicleSeat
	seat.MaxSpeed = info.Speed
	local look = meshLook(kind)
	if look then
		-- The mesh is the look: scale it to the boat's length, sit it on the hull; the plain parts hide (seats stay).
		local clone = look:Clone()
		for _, d in clone:GetDescendants() do
			if d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		CollectionService:RemoveTag(clone, "BoatLook")
		local cf, size
		if clone:IsA("Model") then
			cf, size = clone:GetBoundingBox()
		else
			cf, size = (clone :: BasePart).CFrame, (clone :: BasePart).Size
		end
		local yaw = math.rad(tonumber(look:GetAttribute("Yaw")) or 0)
		local turned = math.abs(math.sin(yaw)) > 0.7 -- turned a quarter: its length is along X
		local long = if turned then size.X else size.Z
		local scale = info.Size.Z / math.max(long, 0.1)
		if clone:IsA("Model") then
			clone:ScaleTo(clone:GetScale() * scale)
			cf, size = clone:GetBoundingBox()
			clone:PivotTo(CFrame.new(0, size.Y / 2 - 0.6, 0) * CFrame.Angles(0, yaw, 0) * (cf:Inverse() * clone:GetPivot()))
		elseif clone:IsA("BasePart") then
			clone.Size *= scale
			clone.CFrame = CFrame.new(0, clone.Size.Y / 2 - 0.6, 0) * CFrame.Angles(0, yaw, 0) * (cf.Rotation)
		end
		clone.Name = "Look"
		clone.Parent = m
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and not d:IsA("Seat") and not d:IsA("VehicleSeat") then
				d.Transparency = 1
			end
		end
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = p == hull or p.Name == "Floor" or p.Name == "Deck" or p.Name == "Rail"
			p.CanTouch = false
			p.Massless = true
		end
	end
	-- prompts: Drive (driver seat) and Ride (every other seat)
	local drive = Instance.new("ProximityPrompt")
	drive.Name = "DrivePrompt"
	drive.ActionText = "Drive"
	drive.ObjectText = `{info.Icon} {info.Title}`
	drive.HoldDuration = 0
	drive.MaxActivationDistance = 12
	drive.RequiresLineOfSight = false
	drive.Parent = seat
	for _, s in m:GetChildren() do
		if s:IsA("Seat") then
			local ride = drive:Clone()
			ride.Name = "RidePrompt"
			ride.ActionText = "Ride"
			ride.KeyboardKeyCode = Enum.KeyCode.R
			ride.Parent = s
		end
	end
	-- water: the wake behind the motor, spray off both sides of the bow, a splash burst at the nose
	local function water(name: string, at: CFrame, size: number, speed: NumberRange, life: NumberRange, spread: number, fall: number)
		local holder = Instance.new("Attachment")
		holder.Name = name .. "At"
		holder.CFrame = at
		holder.Parent = hull
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 240, 255))
		e.LightEmission = 0.25
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size * 1.6) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = life
		e.Speed = speed
		e.SpreadAngle = Vector2.new(spread, spread)
		e.Acceleration = Vector3.new(0, -fall, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.Rate = 0
		e.Parent = holder
		return e
	end
	local half = info.Size / 2
	water("Wake", CFrame.new(0, -0.3, half.Z - 0.5), 2, NumberRange.new(1, 3), NumberRange.new(0.8, 1.4), 10, 0)
	-- the spray leans out to its side and up (an attachment emits along its own +Y)
	water("SprayL", CFrame.new(-half.X, -0.2, -half.Z + 1.2) * CFrame.Angles(0, 0, math.rad(55)), 1, NumberRange.new(9, 15), NumberRange.new(0.4, 0.7), 18, 45)
	water("SprayR", CFrame.new(half.X, -0.2, -half.Z + 1.2) * CFrame.Angles(0, 0, math.rad(-55)), 1, NumberRange.new(9, 15), NumberRange.new(0.4, 0.7), 18, 45)
	water("Splash", CFrame.new(0, -0.2, -half.Z), 2.2, NumberRange.new(16, 30), NumberRange.new(0.7, 1.1), 55, 60)
	local plop = Instance.new("Sound")
	plop.Name = "SplashSound"
	plop.SoundId = "rbxasset://sounds/impact_water.mp3"
	plop.RollOffMaxDistance = 120
	plop.Parent = hull
	m:PivotTo(home)
	m.Parent = folder
	if kind == "Dinghy" and not look then
		DinghyLook.Dress(m) -- B-AI: Studio AI mesh skin (Config.BOAT_LOOK) when the place has no DinghyLook template
	end
	return m, seat
end

local function owns(raft: Model, kind: string): boolean
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft and ((p:GetAttribute(`Item_{kind}`) :: number?) or 0) > 0 then
			return true
		end
	end
	return false
end

local function sitIn(player: Player, seat: Seat | VehicleSeat, b: Boat)
	if RaftService.GetPlayRaft(player) ~= b.raft then
		return -- only the crew uses the crew's boat
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and not seat.Occupant and not hum.SeatPart then
		seat:Sit(hum)
	end
end

local function make(raft: Model, kind: string)
	local home = mooring(raft, kind)
	if not home then
		return
	end
	local model, seat = build(raft, kind, home)
	local _, yaw, _ = home:ToOrientation()
	local b: Boat = { raft = raft, kind = kind, model = model, seat = seat, yaw = yaw, yawRate = 0, pos = home.Position, vel = Vector3.zero, home = home, idleSince = os.clock(), bumpAt = 0, blades = {} }
	local pivot = model:GetPivot()
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Blade" then
			table.insert(b.blades, { part = d, offset = pivot:ToObjectSpace(d.CFrame) })
		end
	end
	boats[raft] = boats[raft] or {}
	boats[raft][kind] = b
	for _, s in model:GetChildren() do
		local prompt = (s:FindFirstChild("DrivePrompt") or s:FindFirstChild("RidePrompt")) :: ProximityPrompt?
		if prompt and (s:IsA("Seat") or s:IsA("VehicleSeat")) then
			local sitPart = s :: Seat
			prompt.Triggered:Connect(function(player)
				sitIn(player, sitPart, b)
			end)
			sitPart:GetPropertyChangedSignal("Occupant"):Connect(function()
				prompt.Enabled = sitPart.Occupant == nil
				if sitPart == (seat :: any) and seat.Occupant == nil then
					b.idleSince = os.clock()
				end
			end)
		end
	end
end

local function remove(raft: Model, kind: string)
	local list = boats[raft]
	local b = list and list[kind]
	if b then
		b.model:Destroy()
		list[kind] = nil
	end
end

-- Is this spot open water (terrain water at the surface, not land) with nothing solid just ahead?
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local function openWater(at: Vector3): boolean
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(at.X, SEA_Y + 12, at.Z), Vector3.new(0, -24, 0), params)
	return hit ~= nil and hit.Material == Enum.Material.Water
end
local ahead = RaycastParams.new()
ahead.FilterType = Enum.RaycastFilterType.Exclude
local function blocked(b: Boat, from: Vector3, dir: Vector3, dist: number): boolean
	local skip: { Instance } = { b.model, folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local sea = workspace:FindFirstChild("SeaLoot")
	if sea then
		table.insert(skip, sea)
	end
	ahead.IgnoreWater = true
	for _ = 1, 4 do -- look past see-through bits (nets, signs, meshes) to what is solid
		ahead.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(from + Vector3.new(0, 1.2, 0), dir * dist, ahead)
		if not hit then
			return false
		elseif hit.Instance.CanCollide then
			return true
		end
		table.insert(skip, hit.Instance)
	end
	return false
end

-- Every rider flies off the boat (up and over the bow) and takes a little damage.
local function crash(b: Boat, forward: Vector3)
	local f = Config.BOAT_CRASH_FLING
	local fling = Vector3.new(0, f.Y, 0) + forward * -f.Z
	for _, s in b.model:GetChildren() do
		if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then
			local hum = s.Occupant :: Humanoid
			local weld = s:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
			hum.Sit = false
			if not safe(hum) then
				hum:TakeDamage(Config.BOAT_CRASH_DAMAGE)
			end
			local player = Players:GetPlayerFromCharacter(hum.Parent)
			if player then
				crashEvent:FireClient(player, fling)
			end
		end
	end
end

local function splash(b: Boat, speedFrac: number)
	local burst = b.model:FindFirstChild("Splash", true) :: ParticleEmitter?
	if burst then
		burst:Emit(math.floor(8 + 32 * speedFrac))
	end
	local plop = b.model:FindFirstChild("SplashSound", true) :: Sound?
	if plop then
		plop.Volume = 0.3 + 0.7 * speedFrac
		plop.PlaybackSpeed = 1.15 - 0.3 * speedFrac
		plop:Play()
	end
end

local function stepBoat(b: Boat, dt: number, now: number)
	local info = Config.BOATS[b.kind]
	local seat = b.seat
	local driving = seat.Occupant ~= nil
	local throttle = if driving then seat.ThrottleFloat else 0
	local steer = if driving then seat.SteerFloat else 0
	local look = Vector3.new(-math.sin(b.yaw), 0, -math.cos(b.yaw))
	local right = Vector3.new(-look.Z, 0, look.X)
	local fwd = b.vel:Dot(look)
	local side = b.vel:Dot(right)
	-- thrust toward the wanted speed (backing up is slow); with no throttle the boat glides to a stop
	local target = throttle * (if throttle < 0 then info.Speed * 0.4 else info.Speed)
	local accel = if throttle ~= 0 and math.abs(target) > math.abs(fwd) then info.Accel else info.Accel * 0.6
	fwd += math.clamp(target - fwd, -accel * dt, accel * dt)
	side *= math.exp(-info.Grip * dt) -- the hull grips the water: sliding stops slowly (drift in turns)
	-- turning eases in and out, works best when moving (a little on the spot so you can line up)
	local speedFrac = math.clamp(math.abs(fwd) / info.Speed, 0, 1)
	local wantRate = -steer * info.Turn * (0.3 + 0.7 * speedFrac) * (if fwd < -0.5 then -1 else 1)
	b.yawRate += (wantRate - b.yawRate) * math.min(1, dt * 5)
	b.yaw += b.yawRate * dt
	b.vel = look * fwd + right * side
	local move = b.vel * dt
	if move.Magnitude > 1e-3 then
		local dir = move.Unit
		local nose = b.pos + dir * (info.Size.Z / 2)
		if blocked(b, nose, dir, move.Magnitude + 1.2) or not openWater(b.pos + move + dir * (info.Size.Z / 2)) then
			if now - b.bumpAt > 0.3 then
				splash(b, speedFrac)
				if math.abs(fwd) >= info.Speed * Config.BOAT_CRASH_FRACTION then
					crash(b, look * (if fwd >= 0 then 1 else -1)) -- too fast: everyone flies off
				end
			end
			b.vel = -b.vel * Config.BOAT_BOUNCE -- bump: bounce back off land, buildings and rafts
			b.bumpAt = now
		else
			b.pos += move
		end
	end
	-- empty and far from home for a while: drift back to the mooring
	if not driving and (b.pos - b.home.Position).Magnitude > 30 and now - b.idleSince > Config.BOAT_RETURN_SECONDS then
		local _, yaw, _ = b.home:ToOrientation()
		b.pos, b.yaw, b.vel, b.yawRate = b.home.Position, yaw, Vector3.zero, 0
		b.idleSince = now
	end
	-- the look: bob on the waves, nose up when fast, lean into turns, a shake after a bump
	local bob = math.sin(now * 1.8 + b.pos.X * 0.05) * 0.14 + speedFrac * 0.25
	local shake = if now - b.bumpAt < 0.4 then math.sin(now * 60) * 0.05 * (1 - (now - b.bumpAt) / 0.4) else 0
	local pitch = speedFrac * 0.09 * (if fwd >= 0 then 1 else -1) + math.sin(now * 1.1 + b.pos.Z * 0.04) * 0.02 + shake
	local roll = math.sin(now * 1.3) * 0.03 + b.yawRate * speedFrac * 0.12 + side / info.Speed * 0.15
	local cf = CFrame.new(b.pos.X, HULL_Y + bob, b.pos.Z) * CFrame.Angles(0, b.yaw, 0) * CFrame.Angles(pitch, 0, roll)
	b.model:PivotTo(cf)
	if #b.blades > 0 then -- the airboat's fan spins with the throttle
		local spin = now * (6 + math.abs(throttle) * 30)
		for i, bl in b.blades do
			bl.part.CFrame = cf * bl.offset * CFrame.Angles(0, 0, spin + i)
		end
	end
	-- water: wake with speed, bow spray when fast, more spray on the side the boat slides toward
	local hull = b.model.PrimaryPart
	if hull then
		local wake = hull:FindFirstChild("Wake", true) :: ParticleEmitter?
		if wake then
			wake.Rate = b.vel.Magnitude * 1.5
		end
		local fast = math.max(0, speedFrac - Config.BOAT_SPRAY_FRACTION) / (1 - Config.BOAT_SPRAY_FRACTION)
		local slide = math.clamp(math.abs(side) / 6, 0, 1)
		local sprayL = hull:FindFirstChild("SprayL", true) :: ParticleEmitter?
		local sprayR = hull:FindFirstChild("SprayR", true) :: ParticleEmitter?
		if sprayL and sprayR then
			sprayL.Rate = fast * 45 + (if side < 0 then slide * 60 else 0)
			sprayR.Rate = fast * 45 + (if side > 0 then slide * 60 else 0)
		end
	end
	-- warn the driver while a crash is coming (fast, and land or a wall close ahead)
	local danger = false
	if driving and fwd >= info.Speed * Config.BOAT_CRASH_FRACTION then
		local reach = fwd * Config.BOAT_WARN_SECONDS
		local nose = b.pos + look * (info.Size.Z / 2)
		danger = blocked(b, nose, look, reach) or not openWater(nose + look * reach) or not openWater(nose + look * reach * 0.5)
	end
	if b.model:GetAttribute("SlowDown") ~= danger then
		b.model:SetAttribute("SlowDown", danger)
	end
end

local function step(dt: number)
	local now = os.clock()
	for _, list in boats do
		for _, b in list do
			stepBoat(b, dt, now)
		end
	end
end

-- The crew's boat of a kind (nil if they have none moored).
function BoatService.Get(raft: Model, kind: string?): Model?
	local list = boats[raft]
	local b = list and list[kind or "Dinghy"]
	return b and b.model
end

function BoatService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Boats"
	folder.Parent = workspace
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	crashEvent = Instance.new("RemoteEvent")
	crashEvent.Name = "BoatCrash" -- server -> rider: you crashed, fly with this velocity
	crashEvent.Parent = remotes
end

function BoatService.Start()
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			local rafts = workspace:FindFirstChild("Rafts")
			for raft, list in boats do
				for kind in list do
					if not raft.Parent or not owns(raft, kind) then
						remove(raft, kind)
					end
				end
				if not raft.Parent then
					boats[raft] = nil
				end
			end
			for _, raft in if rafts then rafts:GetChildren() else {} do
				if raft:IsA("Model") and raft:GetAttribute("OriginX") ~= nil then
					for _, kind in Config.BOAT_ORDER do
						if not (boats[raft] and boats[raft][kind]) and owns(raft, kind) then
							local ok, err = pcall(make, raft, kind)
							if not ok then
								warn("BoatService:", err)
							end
						end
					end
				end
			end
			task.wait(2)
		end
	end)
end

return BoatService
