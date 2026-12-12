--!strict
-- Boats (brother A 2026-12-10: "also transportation", then "couple different boats, add something they have in
-- Florida", "boat physics", "a better graphic boat 3d"). Places are 200-800 studs from the raft, so a crew can craft a
-- boat (Config.CRAFT_RECIPES): a Dinghy from the drowned marina, a Jet Ski (fast) or a Florida swamp Airboat (big fan,
-- 4 seats, slides in turns). While anyone on the crew has one in their bag, it is moored at the raft's east edge.
--  * "Drive" (crew only) seats you at the wheel; W/S or the stick = go/back, A/D = turn, jump = out. "Ride" = a seat.
--  * Arcade boat physics (Shared.BoatSim, rework 2026-12-11 "everything is slop rn"): momentum, throttle and steering
--    that ease in, hard braking, drift in turns, nose up with speed, lean in turns, bob on the waves, a bounce back
--    off land, buildings and rafts. It stays on open water.
--  * Smooth on every screen: the driver's client runs BoatSim from its own stick at once (no wait for the server)
--    and sends its boat here 20 times a second (Remotes.BoatDrive); this server checks it (that player drives this
--    boat, not too fast, not too far from where the server thinks it is, open water, nothing solid in between) and
--    takes it, else keeps its own. Between messages the server runs BoatSim itself (also when nobody drives).
--    It sends every boat to every client (Remotes.BoatState, unreliable, 20 a second); BoatView.client glides the
--    boats between those and sets their look each frame. The server moves its own copy 10 times a second.
--  * Looks: plain parts, or a Studio AI mesh when the place has one (MapTemplates model tagged "BoatLook", attribute
--    Kind = the boat, optional Yaw degrees to turn its bow to -Z); the plain parts then hide, the seats stay.
--  * Coming home (Config.BOAT_RETURN, brother A 2026-12-12): never while anyone sits in it. It fades out, splashes
--    and fades back in at its mooring when an owner (has it in their bag) stands at the raft and it is away, or when it
--    sat empty further than FarStuds for BOAT_RETURN_SECONDS, or StolenSeconds after a thief left it. A crewmate
--    standing by it keeps it where it is. Model attributes FadeOutAt / FadeInAt (server time) let clients fade it.
--  * Crew + markers: model attribute CrewId = the crew whose raft it is (BoatMarks.client shows the owner the boat's
--    icon over it, crewmates an arrow, everyone else nothing; it also hides Drive / Ride from other crews).
--  * Theft (Config.BOAT_THEFT): "PickPrompt" on the wheel, shown only to other crews holding a Lock Pick. Server
--    checks crew, pick, distance, the hold time, the cooldown. First try: model attribute WarnAt (a beep). Next try
--    within WarnMemory: AlarmUntil (siren, lights, 🚨 for everyone near, 🚨 + arrow for the crew), the pick is used and
--    the thief takes the wheel. A stolen boat comes home by the return rules once the thief gets off.
--  * Water: a wake behind, bow spray when fast or sliding, a big splash and a splash sound on a bump.
--  * Crash: a bump faster than BOAT_CRASH_FRACTION of top speed throws every rider off (Remotes.BoatCrash tells
--    their client to fly) and takes BOAT_CRASH_DAMAGE. Easy to avoid: the model's attribute SlowDown turns true
--    when you're that fast with something close ahead, and Boat.client shows "Slow down!".
--  * Boost (boats with BOATS Boost = true): Remotes.BoatBoost asks; onBoost checks the driver and the cooldown and
--    sets BoostUntil / BoostReady on the model; BoatSim runs faster until then (onDrive allows the higher speed).
--  * Seat swap (Remotes.BoatSeat, Config.BOAT_SEAT_SWAP): a rider moves to another free seat of the same boat.
--  * Propellers: addProp builds a small spinning prop (Config.BOAT_PROPS) over the mesh look; BoatView spins it.
-- Tunables: Config.BOATS, BOAT_ORDER, BOAT_RETURN_SECONDS, BOAT_BOUNCE, BOAT_CRASH_*, BOAT_WARN_SECONDS,
-- BOAT_SPRAY_FRACTION, BOAT_BOOST, BOAT_PROPS.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CanAct = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CanAct"))
local WaterLook = require(ReplicatedStorage.Shared:WaitForChild("WaterLook"))
local Light = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Light"))
local DinghyLook = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DinghyLook"))
local BoatSim = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BoatSim"))
local RaftService = require(script.Parent:WaitForChild("RaftService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local BoatService = {}

local SEA_Y = Config.RAFT_DECK_Y -- the terrain sea's top (it rounds up to the deck's middle)
local HULL_Y = SEA_Y + 0.35

type Boat = {
	raft: Model,
	kind: string,
	model: Model,
	seat: VehicleSeat,
	sim: BoatSim.State,
	home: CFrame,
	idleSince: number,
	sentAt: number,
	posedAt: number,
	free: BoatSim.Free,
	driveT: number, -- the driver's last accepted message (its server-time stamp)
	driveAt: number, -- when it came (os.clock)
	drivePos: Vector3, -- where it put the boat
	boostUntil: number, -- server time the current boost ends (Config.BOAT_BOOST)
	boostReady: number, -- server time the next boost is allowed
	returning: boolean, -- fading out on its way home (Config.BOAT_RETURN)
	checkedAt: number, -- os.clock of the last return check
	ownerAtSince: number, -- os.clock an owner started standing at the raft while the boat was away (0 = not)
	thief: Player?, -- a player of another crew who picked the lock and sits at the wheel
	stolenLeftAt: number, -- os.clock the thief got off (0 = not stolen)
	warned: { [Player]: number }, -- os.clock of each player's first (warning) try
}
local boats: { [Model]: { [string]: Boat } } = {}
local forced: { [Model]: { [string]: boolean } } = {} -- Studio tests: a boat kept without an owner (BoatDebug)
local holdStart: { [Player]: number } = {} -- os.clock a Pick hold began (the server times it too)
local lastTry: { [Player]: number } = {}
local byModel: { [Model]: Boat } = {}
local folder: Folder
local crashEvent: RemoteEvent
local stateEvent: UnreliableRemoteEvent
local driveEvent: UnreliableRemoteEvent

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
		-- seats sit on the Studio AI skiff's driver seat and front bench (2026-12-11 mesh, measured by raycasts)
		seatOf(m, "DriverSeat", o * CFrame.new(0, 1.5, 2.5), Vector3.new(2, 0.4, 1.6), true)
		seatOf(m, "Seat1", o * CFrame.new(0, 1.85, -2.2), Vector3.new(2, 0.4, 1.4), false)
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
		seatOf(m, "DriverSeat", o * CFrame.new(0, 1.0, 0.7), Vector3.new(1.4, 0.4, 1.4), true) -- on the saddle, bars ahead
		seatOf(m, "Seat1", o * CFrame.new(0, 1.4, 2.0), Vector3.new(1.4, 0.4, 1.2), false)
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
		-- the Studio AI airboat (2026-12-11): driver on the deck just ahead of the fan, three on the front bench
		seatOf(m, "DriverSeat", o * CFrame.new(0, 0.9, -1.8), Vector3.new(1.6, 0.4, 1.6), true)
		for i, x in { -1.6, 0, 1.6 } do
			seatOf(m, `Seat{i}`, o * CFrame.new(x, 2.0, -4.4), Vector3.new(1.4, 0.4, 1.1), false)
		end
		local cage = part(m, "Cage", Vector3.new(0.4, 6, 6), o * CFrame.new(0, 3.8, 4.4) * CFrame.Angles(0, math.rad(90), 0), ORANGE, Enum.Material.Metal)
		cage.Shape = Enum.PartType.Cylinder
		cage.Transparency = 0.55
		part(m, "Engine", Vector3.new(1.6, 1.6, 1.4), o * CFrame.new(0, 3.8, 3.5), DARK, Enum.Material.Metal)
		-- the fan itself is the spinning propeller (addProp, Config.BOAT_PROPS)
	end,
}

-- The boat's own spinning propeller (brother A 2026-12-11: "propeller on boats needs to spin"), kept visible over the
-- one-piece mesh looks: a hub, a few twisted blades and a faint blur disc (BoatView spins the blades and the hub round
-- the model attribute PropAt and fades the disc in with speed). Plain shapes, smooth, coloured to match the boat.
local function addProp(m: Model, kind: string)
	local spec = Config.BOAT_PROPS[kind]
	if not spec then
		return
	end
	local axis = CFrame.new(spec.At) -- spins round its own Z (along the boat)
	m:SetAttribute("PropAt", spec.At)
	m:SetAttribute("PropSpin", spec.Spin)
	local r = spec.Radius
	local function bit(name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = part(m, name, size, cf, color, Enum.Material.SmoothPlastic)
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		return p
	end
	-- the hub: a short rounded cylinder along the spin axis, a cap in front
	bit("PropHub", Vector3.new(r * 0.55, r * 0.38, r * 0.38), axis * CFrame.Angles(0, math.rad(90), 0), spec.Hub, Enum.PartType.Cylinder)
	bit("PropHub", Vector3.new(r * 0.3, r * 0.3, r * 0.3), axis * CFrame.new(0, 0, r * 0.28), spec.Hub, Enum.PartType.Ball)
	-- the blades: each reaches out from the hub, twisted a little like a real prop
	for i = 1, spec.Blades do
		local a = (i - 1) * 2 * math.pi / spec.Blades
		local blade = bit("Blade", Vector3.new(r * 0.42, r, r * 0.07), axis * CFrame.Angles(0, 0, a) * CFrame.new(0, r * 0.55, 0) * CFrame.Angles(0, spec.Pitch, 0), spec.Blade)
		local round = Instance.new("SpecialMesh") -- rounded blade tips instead of a plank
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = blade
	end
	-- the blur: fades in as it spins fast (BoatView), so a fast prop reads as a disc like in the cartoons
	local blur = bit("PropBlur", Vector3.new(0.05, r * 2.2, r * 2.2), axis * CFrame.Angles(0, math.rad(90), 0), spec.Blade, Enum.PartType.Cylinder)
	blur.Transparency = 1
end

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
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the whole boat arrives at once (its propeller with it)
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
	addProp(m, kind) -- after the mesh hid the plain parts: the propeller stays visible
	m:SetAttribute("BoostUntil", 0)
	m:SetAttribute("BoostReady", 0)
	-- prompts: Drive (driver seat) and Ride (every other seat)
	local drive = Instance.new("ProximityPrompt")
	drive.Name = "DrivePrompt"
	drive.ActionText = "Drive"
	drive.ObjectText = `{info.Icon} {info.Title}`
	drive.HoldDuration = 0
	drive.MaxActivationDistance = 12
	drive.RequiresLineOfSight = false
	drive.Parent = seat
	-- Pick (another crew's Lock Pick; BoatMarks.client shows it only to them): a hold, longer on better boats
	local pick = Instance.new("ProximityPrompt")
	pick.Name = "PickPrompt"
	pick.ActionText = "Pick"
	pick.ObjectText = "🔓"
	pick.HoldDuration = Config.BOAT_THEFT.Hold[kind] or 2
	pick.MaxActivationDistance = Config.BOAT_THEFT.PromptStuds
	pick.RequiresLineOfSight = false
	pick.Enabled = true -- while the wheel is free; each screen hides it unless it may pick (BoatMarks.client)
	pick.Parent = seat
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
	-- crisp water only (brother A: no blurred mist): drops that point the way they fly, flat foam for the wake
	local PIC = Config.WATER_FX.Pictures
	local function water(name: string, at: CFrame, size: number, speed: NumberRange, life: NumberRange, spread: number, fall: number)
		local holder = Instance.new("Attachment")
		holder.Name = name .. "At"
		holder.CFrame = at
		holder.Parent = hull
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		local wake = name == "Wake"
		if wake then
			e.Texture = PIC.Foam
			e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 242, 255))
			e.LightEmission = 0.1
		else
			WaterLook.Spray(e) -- real-looking water beads with a streak, not a blurry mist (brother A 2026-12-12)
		end
		e.Size = if wake
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.6), NumberSequenceKeypoint.new(1, size * 1.5) })
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22 + size * 0.12), NumberSequenceKeypoint.new(1, 0.08) })
		e.Transparency = if wake
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = life
		e.Speed = speed
		e.SpreadAngle = Vector2.new(spread, spread)
		e.Acceleration = Vector3.new(0, -fall, 0)
		e.Rotation = if wake then NumberRange.new(0, 360) else NumberRange.new(0)
		e.Rate = 0
		e.Parent = holder
		return e
	end
	local half = info.Size / 2
	-- the foam is left lying on the sea behind the boat (almost no speed: it must not float up as flat sheets)
	water("Wake", CFrame.new(0, -0.2, half.Z - 0.5), 2, NumberRange.new(0.05), NumberRange.new(0.8, 1.4), 0, 0)
	-- the spray leans out to its side and up (an attachment emits along its own +Y)
	water("SprayL", CFrame.new(-half.X, -0.2, -half.Z + 1.2) * CFrame.Angles(0, 0, math.rad(55)), 1, NumberRange.new(9, 15), NumberRange.new(0.4, 0.7), 18, 45)
	water("SprayR", CFrame.new(half.X, -0.2, -half.Z + 1.2) * CFrame.Angles(0, 0, math.rad(-55)), 1, NumberRange.new(9, 15), NumberRange.new(0.4, 0.7), 18, 45)
	water("Splash", CFrame.new(0, -0.2, -half.Z), 2.2, NumberRange.new(16, 30), NumberRange.new(0.7, 1.1), 55, 60)
	-- a light haze of fine spray (brother A 2026-12-12: "slight blur/mist from boat"; thin, never a white cloud)
	local function mist(name: string, at: CFrame, size: number, speed: NumberRange, spread: number)
		local holder = Instance.new("Attachment")
		holder.Name = name .. "At"
		holder.CFrame = at
		holder.Parent = hull
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		WaterLook.Mist(e)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size * 1.6) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.4, 0.65), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.6, 1.0)
		e.Speed = speed
		e.Drag = 2.5 -- a mist hangs in the air and slows down quickly
		e.SpreadAngle = Vector2.new(spread, spread)
		e.Acceleration = Vector3.new(0, -2, 0)
		e.Rate = 0
		e.Parent = holder
		return e
	end
	mist("MistL", CFrame.new(-half.X, 0, -half.Z + 1.2) * CFrame.Angles(0, 0, math.rad(60)), 2.2, NumberRange.new(5, 8), 25)
	mist("MistR", CFrame.new(half.X, 0, -half.Z + 1.2) * CFrame.Angles(0, 0, math.rad(-60)), 2.2, NumberRange.new(5, 8), 25)
	-- water pushed out the back (brother A: "if the type of boat squirts water back out add it"): a jet ski pumps a
	-- jet of water out of its stern (a rooster tail); an airboat's fan blows a haze of spray off the water behind it.
	-- The dinghy's small outboard only churns the wake, which it already has.
	if kind == "JetSki" then
		-- the jet: up and back from the stern (an attachment emits along its +Y; the stern is +Z)
		-- locked to the boat so the jet trails behind it like a real rooster tail (world particles are left behind at once)
		local jet = water("Jet", CFrame.new(0, -0.1, half.Z - 0.2) * CFrame.Angles(math.rad(48), 0, 0), 1.4, NumberRange.new(17, 24), NumberRange.new(0.55, 0.85), 7, 48)
		jet.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 0.15) })
		jet.LightEmission = 0
		jet.LockedToPart = true
		local jm = mist("JetMist", CFrame.new(0, 0, half.Z) * CFrame.Angles(math.rad(48), 0, 0), 3.2, NumberRange.new(12, 18), 10)
		jm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 1) })
		jm.LockedToPart = true
	elseif kind == "Airboat" then
		local fm = mist("FanMist", CFrame.new(0, -0.1, half.Z + 0.5) * CFrame.Angles(math.rad(80), 0, 0), 3.2, NumberRange.new(10, 16), 30)
		fm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 1) })
		fm.LockedToPart = true
	end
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
	if forced[raft] and forced[raft][kind] then
		return true
	end
	for _, p in Players:GetPlayers() do
		if RaftService.GetPlayRaft(p) == raft and ((p:GetAttribute(`Item_{kind}`) :: number?) or 0) > 0 then
			return true
		end
	end
	return false
end

local function sitIn(player: Player, seat: Seat | VehicleSeat, b: Boat)
	if RaftService.GetPlayRaft(player) ~= b.raft or b.returning then
		return -- only the crew uses the crew's boat (another crew needs a Lock Pick: tryPick)
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and not seat.Occupant and not hum.SeatPart then
		seat:Sit(hum)
	end
end

local function anyAboard(b: Boat): boolean
	for _, s in b.model:GetChildren() do
		if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant ~= nil then
			return true
		end
	end
	return false
end

local tryPick: (Player, Boat) -> () -- below
local checkReturn: (Boat, number) -> ()

local function make(raft: Model, kind: string, at: CFrame?): Boat?
	local home = at or mooring(raft, kind)
	if not home then
		return nil
	end
	local model, seat = build(raft, kind, home)
	local _, yaw, _ = home:ToOrientation()
	local b: Boat = { raft = raft, kind = kind, model = model, seat = seat, sim = BoatSim.New(home.Position, yaw), home = home, idleSince = os.clock(), sentAt = 0, posedAt = 0, free = BoatSim.Free(model, SEA_Y), driveT = 0, driveAt = 0, drivePos = home.Position, boostUntil = 0, boostReady = 0, returning = false, checkedAt = 0, ownerAtSince = 0, thief = nil, stolenLeftAt = 0, warned = {} }
	boats[raft] = boats[raft] or {}
	boats[raft][kind] = b
	byModel[model] = b
	for _, s in model:GetChildren() do
		local prompt = (s:FindFirstChild("DrivePrompt") or s:FindFirstChild("RidePrompt")) :: ProximityPrompt?
		if prompt and (s:IsA("Seat") or s:IsA("VehicleSeat")) then
			local sitPart = s :: Seat
			prompt.Triggered:Connect(function(player)
				sitIn(player, sitPart, b)
			end)
			sitPart:GetPropertyChangedSignal("Occupant"):Connect(function()
				prompt.Enabled = sitPart.Occupant == nil
				if not anyAboard(b) then
					b.idleSince = os.clock() -- empty from now (Config.BOAT_RETURN.EmptySeconds)
				end
				if sitPart == (seat :: any) then
					local pickPrompt = seat:FindFirstChild("PickPrompt") :: ProximityPrompt?
					if pickPrompt then
						pickPrompt.Enabled = seat.Occupant == nil
					end
					b.driveT, b.driveAt = 0, 0 -- a new driver starts fresh
					if b.boostUntil > workspace:GetServerTimeNow() then
						b.boostUntil = 0 -- a boost ends when its driver gets out (the cooldown stays)
						model:SetAttribute("BoostUntil", 0)
					end
					if seat.Occupant == nil then
						b.idleSince = os.clock()
					end
					local thief = b.thief
					if thief and not (seat.Occupant and seat.Occupant.Parent == thief.Character) then
						b.thief = nil -- the thief got off: it goes home (StolenSeconds)
						b.stolenLeftAt = os.clock()
						model:SetAttribute("Thief", nil)
					end
				end
			end)
		end
	end
	local pick = seat:FindFirstChild("PickPrompt") :: ProximityPrompt?
	if pick then
		pick.PromptButtonHoldBegan:Connect(function(player)
			holdStart[player] = os.clock()
		end)
		pick.Triggered:Connect(function(player)
			tryPick(player, b)
		end)
	end
	return b
end

local function remove(raft: Model, kind: string)
	local list = boats[raft]
	local b = list and list[kind]
	if b then
		byModel[b.model] = nil
		b.model:Destroy()
		if forced[raft] then
			forced[raft][kind] = nil
		end
		list[kind] = nil
	end
end

local function openWater(at: Vector3): boolean
	return BoatSim.OpenWater(at, SEA_Y)
end
local function blocked(b: Boat, from: Vector3, dir: Vector3, dist: number): boolean
	return BoatSim.Blocked(b.model, from, dir, dist) ~= nil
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

-- Home: fade out with a splash, then back at the mooring and fade in (clients fade on FadeOutAt / FadeInAt). Nothing on
-- it is lost: nobody is aboard (checked again right before the move) and the boat is the same model.
local function goHome(b: Boat)
	if b.returning then
		return
	end
	b.returning = true
	b.ownerAtSince = 0
	b.model:SetAttribute("FadeOutAt", workspace:GetServerTimeNow())
	splash(b, 0.5)
	task.delay(Config.BOAT_RETURN.FadeSeconds, function()
		b.returning = false
		if not b.model.Parent then
			return
		end
		if anyAboard(b) then
			b.model:SetAttribute("FadeInAt", workspace:GetServerTimeNow()) -- someone got on just now: it stays
			return
		end
		local _, yaw, _ = b.home:ToOrientation()
		b.sim = BoatSim.New(b.home.Position, yaw)
		b.idleSince = os.clock()
		b.thief, b.stolenLeftAt = nil, 0
		b.model:SetAttribute("Thief", nil)
		local serverNow = workspace:GetServerTimeNow()
		b.model:PivotTo(BoatSim.Pose(b.sim, Config.BOATS[b.kind], serverNow, HULL_Y))
		b.posedAt = os.clock()
		b.sentAt = 0 -- tell every screen right away
		b.model:SetAttribute("FadeInAt", serverNow)
		splash(b, 0.5)
	end)
end

local function rootOf(p: Player): BasePart?
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

checkReturn = function(b: Boat, now: number)
	if b.returning then
		return
	end
	local R = Config.BOAT_RETURN
	local home = b.home.Position
	local pos = b.sim.pos
	local away = Vector3.new(pos.X - home.X, 0, pos.Z - home.Z).Magnitude
	if anyAboard(b) or away <= R.NearStuds then
		b.ownerAtSince = 0
		if away <= R.NearStuds then
			b.stolenLeftAt = 0 -- back home by hand: not stolen any more
		end
		return
	end
	local crewNear, ownerAt = false, false
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root and RaftService.GetPlayRaft(p) == b.raft then
			if (root.Position - pos).Magnitude <= R.CrewNearStuds then
				crewNear = true
			end
			if ((p:GetAttribute(`Item_{b.kind}`) :: number?) or 0) > 0 and (root.Position - home).Magnitude <= R.OwnerAtRaftStuds then
				ownerAt = true
			end
		end
	end
	if crewNear then
		b.ownerAtSince = 0
		return -- a crewmate is right by it (about to get back on)
	end
	if b.stolenLeftAt > 0 and now - b.stolenLeftAt >= R.StolenSeconds then
		goHome(b)
		return
	end
	if ownerAt then
		if b.ownerAtSince == 0 then
			b.ownerAtSince = now
		end
		if now - b.ownerAtSince >= R.OwnerAtRaftSeconds and now - b.idleSince >= R.EmptySeconds then
			goHome(b)
			return
		end
	else
		b.ownerAtSince = 0
	end
	if away > R.FarStuds and now - b.idleSince >= Config.BOAT_RETURN_SECONDS then
		goHome(b)
	end
end

-- Another crew's player holds "Pick" on the wheel (Config.BOAT_THEFT). The server checks everything again.
tryPick = function(player: Player, b: Boat)
	local T = Config.BOAT_THEFT
	local now = os.clock()
	local began = holdStart[player]
	holdStart[player] = nil
	if not CanAct.Check(player) or b.returning or not b.model.Parent then
		return
	end
	if RaftService.GetPlayRaft(player) == b.raft then
		return -- your own crew's boat: just Drive
	end
	if InventoryService.Get(player, "LockPick") <= 0 then
		return
	end
	if now - (lastTry[player] or 0) < T.TryCooldown then
		return
	end
	local hold = T.Hold[b.kind] or 2
	if not began or now - began < hold * 0.8 or now - began > hold + 10 then
		return -- held long enough (a made-up trigger without the hold does nothing)
	end
	local root = rootOf(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or hum.SeatPart or (root.Position - b.seat.Position).Magnitude > T.PromptStuds + 4 then
		return
	end
	if b.seat.Occupant then
		return
	end
	lastTry[player] = now
	local serverNow = workspace:GetServerTimeNow()
	local first = b.warned[player]
	if not first or now - first > T.WarnMemory then
		b.warned[player] = now -- the first try: a warning beep, nothing opens
		b.model:SetAttribute("WarnAt", serverNow)
		return
	end
	-- tried again: the alarm goes off and the lock gives
	b.warned[player] = nil
	InventoryService.Remove(player, "LockPick", 1)
	b.model:SetAttribute("AlarmUntil", serverNow + T.AlarmSeconds)
	b.model:SetAttribute("Thief", player.UserId)
	b.thief = player
	b.stolenLeftAt = 0
	b.seat:Sit(hum)
end

local function stepBoat(b: Boat, dt: number, now: number, serverNow: number)
	local info = Config.BOATS[b.kind]
	local seat = b.seat
	local sim = b.sim
	local driving = seat.Occupant ~= nil
	local throttle = if driving then seat.ThrottleFloat else 0
	local steer = if driving then seat.SteerFloat else 0
	local fwd0 = sim.vel:Dot(BoatSim.Look(sim.yaw))
	local boost = if driving and serverNow < b.boostUntil then Config.BOAT_BOOST.SpeedMult else 1
	local speedFrac, fwd, _side, impact = BoatSim.Step(sim, info, throttle, steer, dt, b.free, boost)
	local look = BoatSim.Look(sim.yaw)
	if impact > 0 and serverNow - sim.bumpAt > 0.3 then
		splash(b, math.clamp(impact / info.Speed, 0, 1))
		if impact >= info.Speed * Config.BOAT_CRASH_FRACTION then
			crash(b, look * (if fwd0 >= 0 then 1 else -1)) -- hit a wall too fast: everyone flies off
		end
		sim.bumpAt = serverNow
	end
	-- coming home (Config.BOAT_RETURN), checked twice a second
	if now - b.checkedAt >= 0.5 then
		b.checkedAt = now
		checkReturn(b, now)
		sim = b.sim
	end
	-- the alarm rings on while the thief is at the wheel
	local thief = b.thief
	if thief and seat.Occupant and seat.Occupant.Parent == thief.Character then
		local alarm = b.model:GetAttribute("AlarmUntil")
		if typeof(alarm) ~= "number" or alarm - serverNow < 2 then
			b.model:SetAttribute("AlarmUntil", serverNow + 4)
		end
	end
	-- tell every screen where it is (they glide between these); a resting boat only twice a second
	local H = Config.BOAT_HANDLING
	local moving = sim.vel.Magnitude > 0.05 or math.abs(sim.yawRate) > 0.01 or driving
	if now - b.sentAt >= (if moving then 1 / H.SendHz else 0.5) then
		b.sentAt = now
		stateEvent:FireAllClients(b.model, sim.pos, sim.yaw, sim.vel, sim.yawRate, sim.thr, sim.steer, sim.bumpAt, serverNow)
	end
	-- warn the driver while a crash is coming (fast, and land or a wall close ahead)
	local danger = false
	if driving and fwd >= info.Speed * Config.BOAT_CRASH_FRACTION then
		local reach = fwd * Config.BOAT_WARN_SECONDS
		local nose = sim.pos + look * (info.Size.Z / 2)
		danger = blocked(b, nose, look, reach) or not openWater(nose + look * reach) or not openWater(nose + look * reach * 0.5)
	end
	if b.model:GetAttribute("SlowDown") ~= danger then
		b.model:SetAttribute("SlowDown", danger)
	end
	-- the server's own copy (prompts, distance checks, riders on the server) moves 10 times a second; each client
	-- sets the look, spins the airboat fan and runs the wake and spray every frame itself (BoatView.client)
	if now - b.posedAt >= (if moving then 0.1 else 2) then
		b.posedAt = now
		b.model:PivotTo(BoatSim.Pose(sim, info, serverNow, HULL_Y))
	end
end

local function step(dt: number)
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	for _, list in boats do
		for _, b in list do
			stepBoat(b, dt, now, serverNow)
		end
	end
end

-- The driver's client says where its boat is. Take it only if it makes sense; else the server keeps its own.
local function finite(n: any): boolean
	return typeof(n) == "number" and n == n and math.abs(n) < 1e6
end
local function finiteV(v: any): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
end
local function onDrive(player: Player, model: any, pos: any, yaw: any, vel: any, yawRate: any, t: any)
	local b = typeof(model) == "Instance" and byModel[model :: Model]
	if not b or not finiteV(pos) or not finite(yaw) or not finiteV(vel) or not finite(yawRate) then
		return
	end
	if typeof(t) ~= "number" or t ~= t or t <= 0 then
		return -- t is the driver's server-time stamp (seconds since 1970)
	end
	local serverNow = workspace:GetServerTimeNow()
	if t <= b.driveT or t > serverNow + 1 then
		return -- an old message that came late (unreliable messages can swap order), or a made-up time
	end
	local hum = b.seat.Occupant
	if not hum or hum.Parent ~= player.Character then
		return -- only the one at the wheel
	end
	local info = Config.BOATS[b.kind]
	local H = Config.BOAT_HANDLING
	-- during a boost (and while it glides back down after) the boat may go faster
	local top = info.Speed * (if serverNow < b.boostUntil + Config.BOAT_BOOST.Grace then Config.BOAT_BOOST.SpeedMult else 1)
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local look, right = BoatSim.Look(yaw)
	if math.abs(flatVel:Dot(look)) > top * 1.1 or math.abs(flatVel:Dot(right)) > info.Speed * H.MaxSlide + 1
		or math.abs(yawRate) > info.Turn * 1.5 then
		return -- faster than the boat goes (forward and sliding are checked apart: a hard drift is legal)
	end
	local now = os.clock()
	local sim = b.sim
	local flatPos = Vector3.new(pos.X, sim.pos.Y, pos.Z)
	if b.driveAt > 0 then
		-- no further than the boat could go since the last message (no teleports, however many are sent). Timed by
		-- the driver's own stamps (messages that arrive bunched together still pass), but never more time than
		-- really went by here.
		local since = math.clamp(t - b.driveT, 0, (now - b.driveAt) + 0.25)
		if (flatPos - b.drivePos).Magnitude > top * 1.2 * math.max(since, 1 / H.SendHz) + 2.5 then
			return
		end
	end
	local gap = flatPos - sim.pos
	if gap.Magnitude > 10 + top * 0.35 then
		return -- too far from where the server has it: the client snaps back to the server's boat
	end
	if gap.Magnitude > 0.05 and (blocked(b, sim.pos, gap.Unit, gap.Magnitude) or not openWater(flatPos)) then
		return
	end
	b.driveT, b.driveAt, b.drivePos = t, now, flatPos
	sim.pos, sim.yaw, sim.vel, sim.yawRate = flatPos, yaw, flatVel, yawRate
end

-- The driver asks for a boost (Config.BOAT_BOOST): only the one at the wheel, only boats that have one, only once the
-- cooldown is over. The model's BoostUntil / BoostReady (server times) tell every screen (spray, fan, the gauge).
local function onBoost(player: Player, model: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	local b = typeof(model) == "Instance" and byModel[model :: Model]
	if not b or not Config.BOATS[b.kind].Boost then
		return
	end
	local hum = b.seat.Occupant
	if not hum or hum.Parent ~= player.Character or hum.Health <= 0 then
		return
	end
	local serverNow = workspace:GetServerTimeNow()
	if serverNow < b.boostReady then
		return -- still cooling down
	end
	local B = Config.BOAT_BOOST
	b.boostUntil = serverNow + B.Seconds
	b.boostReady = b.boostUntil + B.Cooldown
	b.model:SetAttribute("BoostUntil", b.boostUntil)
	b.model:SetAttribute("BoostReady", b.boostReady)
end

-- A boat's seats in a fixed order: 1 = the wheel (DriverSeat), then Seat1, Seat2, ... (BoatSeat remote numbers them).
local function seatList(m: Model): { Seat | VehicleSeat }
	local list: { Seat | VehicleSeat } = {}
	local driver = m:FindFirstChild("DriverSeat")
	if driver and driver:IsA("VehicleSeat") then
		table.insert(list, driver)
	end
	local i = 1
	while true do
		local s = m:FindFirstChild(`Seat{i}`)
		if not (s and s:IsA("Seat")) then
			break
		end
		table.insert(list, s)
		i += 1
	end
	return list
end

-- A rider asks to move to another seat of the boat they sit in (Config.BOAT_SEAT_SWAP). The client sends only a seat
-- number; the boat is the one the server sees them sitting in. Alive, same boat, the seat free, not too often.
local lastSwap: { [Player]: number } = {}
local function onSeat(player: Player, index: any)
	if not CanAct.Check(player) then
		return -- down or dead: hands off (CanAct)
	end
	if typeof(index) ~= "number" or index ~= index or index % 1 ~= 0 or index < 1 or index > 8 then
		return
	end
	local now = os.clock()
	if now - (lastSwap[player] or 0) < Config.BOAT_SEAT_SWAP.Cooldown then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local from = hum.SeatPart
	local m = from and from.Parent
	local b = if m and m:IsA("Model") then byModel[m :: Model] else nil
	if not b or not from or RaftService.GetPlayRaft(player) ~= b.raft then
		return -- not sitting in a crew boat
	end
	local to = seatList(b.model)[index]
	if not to or to == from or to.Occupant ~= nil then
		return
	end
	lastSwap[player] = now
	local weld = from:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy() -- off the old seat (its Occupant clears: the boat's driver handler resets as on any exit)
	end
	to:Sit(hum)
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
	stateEvent = Instance.new("UnreliableRemoteEvent")
	stateEvent.Name = "BoatState" -- server -> all: (model, pos, yaw, vel, yawRate, thr, steer, bumpAt, serverTime)
	stateEvent.Parent = remotes
	driveEvent = Instance.new("UnreliableRemoteEvent")
	driveEvent.Name = "BoatDrive" -- driver -> server: (model, pos, yaw, vel, yawRate, serverTime), checked in onDrive
	driveEvent.Parent = remotes
	driveEvent.OnServerEvent:Connect(onDrive)
	local boostEvent = Instance.new("RemoteEvent")
	boostEvent.Name = "BoatBoost" -- driver -> server: (model) boost now, checked in onBoost
	boostEvent.Parent = remotes
	boostEvent.OnServerEvent:Connect(onBoost)
	local seatEvent = Instance.new("RemoteEvent")
	seatEvent.Name = "BoatSeat" -- rider -> server: (seat number) move me there, checked in onSeat
	seatEvent.Parent = remotes
	seatEvent.OnServerEvent:Connect(onSeat)
	Players.PlayerRemoving:Connect(function(p)
		lastSwap[p] = nil
		holdStart[p] = nil
		lastTry[p] = nil
		for _, list in boats do
			for _, b in list do
				b.warned[p] = nil
			end
		end
	end)
	-- Studio tests only: ServerStorage.BoatDebug (BOAT_THEFT / BOAT_RETURN with one player).
	--   ("Fake", position, kind) -> boat model of a made-up other crew (CrewId "FAKE") at that spot
	--   ("Force", raft, kind, on) keeps a boat on a raft without an owner; ("Make", raft, kind) builds it now
	--   ("Home", model) sends it home; ("Move", model, position, idleSeconds); ("Alarm", model, seconds); ("State", model)
	if RunService:IsStudio() then
		local debug = Instance.new("BindableFunction")
		debug.Name = "BoatDebug"
		debug.OnInvoke = function(command: string, a: any, b2: any, c: any): any
			if command == "Fake" then
				local raft = Instance.new("Model")
				raft.Name = "Raft_Fake"
				raft:SetAttribute("CrewId", "FAKE")
				local floor = part(raft, "0,0", Vector3.new(8, 1, 8), CFrame.new(a.X, SEA_Y - 0.4, a.Z), WOOD, Enum.Material.WoodPlanks)
				floor:SetAttribute("GridX", 0)
				floor:SetAttribute("GridZ", 0)
				raft.Parent = workspace
				forced[raft] = { [b2] = true }
				local made = make(raft, b2) :: Boat
				made.model:SetAttribute("CrewId", "FAKE")
				return made.model
			elseif command == "Force" then
				forced[a] = forced[a] or {}
				forced[a][b2] = if c then true else nil
				return true
			elseif command == "Make" then
				forced[a] = forced[a] or {}
				forced[a][b2] = true
				if not (boats[a] and boats[a][b2]) then
					make(a, b2)
				end
				return boats[a][b2].model
			end
			local boat = byModel[a]
			if not boat then
				return nil
			end
			if command == "Move" then -- (model, position): drop it there, empty, as if left there
				boat.sim.pos = Vector3.new(b2.X, boat.sim.pos.Y, b2.Z)
				boat.sim.vel = Vector3.zero
				boat.idleSince = os.clock() - (c or 0)
				boat.posedAt = 0
				boat.sentAt = 0
				return true
			elseif command == "Home" then
				goHome(boat)
				return true
			elseif command == "Alarm" then
				boat.model:SetAttribute("AlarmUntil", workspace:GetServerTimeNow() + (b2 or 10))
				return true
			elseif command == "State" then
				return { returning = boat.returning, thief = boat.thief and boat.thief.Name, stolenLeftAt = boat.stolenLeftAt, idle = os.clock() - boat.idleSince, away = (boat.sim.pos - boat.home.Position).Magnitude, ownerAtSince = boat.ownerAtSince }
			end
			return nil
		end
		debug.Parent = game:GetService("ServerStorage")
	end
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
			-- each boat knows its crew (BoatMarks.client: icon for owners, arrow for crewmates, nothing for others)
			for raft, list in boats do
				local ownerId = raft:GetAttribute("OwnerUserId")
				local owner = if typeof(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
				local crewId = if owner then owner:GetAttribute("CrewId") else raft:GetAttribute("CrewId")
				for _, b in list do
					if b.model:GetAttribute("CrewId") ~= crewId then
						b.model:SetAttribute("CrewId", crewId)
					end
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
